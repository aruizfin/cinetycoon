--!strict
-- Photos: catch a star on camera (D-103, Andres's pick of 2026-12-27;
-- docs/36-STAR-PHOTOS.md). [Release]
--
-- A star doesn't walk straight to the ticket line. A red carpet stands on
-- the street in front of the cinema (shared/RedCarpet), the star stops on it
-- and makes its moves, and its owner has three photos to catch its best
-- moment (Logic/PhotoStop). The best photo goes in their save and hangs on
-- their Star Wall (Logic/Photos). Then the star buys its ticket like every
-- guest, whether anybody took a photo or not.
--
-- Who does what:
--   BoxOffice   asks for a stop as a star comes (`begin`), brings it back to
--               the line when it is over (`onOver`), and counts who came
--               (`visited`: a ticket sold)
--   GuestNpcs   walks the star to its mark and back (`places`, `onMark`)
--   this        keeps the stop's clock, plays the star's moves, scores every
--               photo, keeps the album and publishes it
--
-- A Rare or an Epic has no stop: its owner taps it anywhere in the cinema
-- ("tap"), it does its thing, and the small photo is theirs. Once each, and
-- only once a star has come.
--
-- Player attribute (for every client: whose photos hang where):
--   Photos   the album as one line of text (Logic/Photos.encode)
--
-- PhotoRequest (client -> server) only asks: the server checks whose star it
-- is, how many photos are left and what the network could have held up, and
-- scores the photo itself. No photo pays money.
--
-- PhotoModels in ReplicatedStorage holds one creature of each species a photo
-- can show: the meshes load on the server only (Creatures), so the clients
-- draw their photos with copies of these.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local RedCarpet = require(Shared:WaitForChild("RedCarpet"))
local CarpetShow = require(Logic:WaitForChild("CarpetShow"))
local CreaturePose = require(Logic:WaitForChild("CreaturePose"))
local IslandLayout = require(Logic:WaitForChild("IslandLayout"))
local PhotoMoments = require(Logic:WaitForChild("PhotoMoments"))
local Album = require(Logic:WaitForChild("Photos"))
local PhotoStop = require(Logic:WaitForChild("PhotoStop"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))
local Rarity = require(Logic:WaitForChild("Rarity"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Greybox = require(Systems:WaitForChild("Greybox"))
local Plots = require(Systems:WaitForChild("Plots"))
local Build = require(Systems:WaitForChild("Build"))

local ATTRIBUTE = "Photos"
local REQUEST_COOLDOWN_SECONDS = 0.15
local MODELS_NAME = "PhotoModels"
local MODEL_WAIT_SECONDS = 20 -- a species' mesh gets this long to load for its photos
local GUESTS_FOLDER = "Guests" -- GuestNpcs' folder in a plot, a model a guest: "Guest<id>"
-- The carpet stays this long after its star has left it: every screen puts it
-- away in its own time (RedCarpetController), a slow connection included.
local CLOSING_SECONDS = CarpetShow.DOWN_SECONDS + 1
local FOCUS_STUDS = 150 -- an owner farther away than this gets the carpet's surroundings streamed in

local Photos = {}

-- Where a star stops in front of a cinema, in the world.
export type Places = {
	comes: { Vector3 }, -- its way in: it appears at the first point, the last is its mark
	mark: CFrame, -- where it stands (on the ground), looking at the camera
	goes: { Vector3 }, -- its way on: down the carpet, to the sidewalk by the door, in the door
	camera: Vector3,
}

type Stop = {
	state: PhotoStop.State,
	guestId: number,
	species: string,
	rarity: string,
	moment: PhotoMoments.Moment,
	model: Model?, -- the star, once it stands on its mark
	carpet: Model,
	places: Places,
	closed: number?, -- os.clock() when the star left: the carpet goes a moment later
}

local stops: { [Player]: Stop } = {}
local limiter = RateLimiter.new(REQUEST_COOLDOWN_SECONDS)
local random = Random.new()
local overCallbacks: { (Player, number, number) -> () } = {}
local changedCallbacks: { (Player) -> () } = {}

local function roll(): number
	return random:NextNumber()
end

local function albumOf(player: Player): Album.Album?
	local profile = PlayerData.get(player)
	return if profile then profile.photos else nil
end

local function isStar(rarity: string): boolean
	local tier = Rarity.find(Config.RarityTiers, rarity)
	return tier ~= nil and tier.announce == true
end

local function isStarSpecies(species: string): boolean
	local info = Creatures.getSpecies(species)
	return info ~= nil and isStar(info.rarity)
end

local function tell(player: Player, news: { [string]: any })
	Remotes.get("PhotoNews"):FireClient(player, news)
end

-- THE MODELS IN THE PHOTOS --------------------------------------------------

local modelsFolder: Folder? = nil
local building: { [string]: boolean } = {}

-- Loads one of `species` for the clients to copy: no Humanoid (nothing to
-- simulate), no creature tag (no controller moves it). Waits for its mesh.
local function loadModel(species: string)
	local folder = modelsFolder
	if folder == nil or building[species] or folder:FindFirstChild(species) then
		return
	end
	building[species] = true
	local model = Creatures.build(species, MODEL_WAIT_SECONDS)
	building[species] = nil
	if model == nil then
		return
	end
	CollectionService:RemoveTag(model, Creatures.TAG)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
	model.Name = species
	model.Parent = folder
end

-- The same without waiting, for a creature that is needed now. One whose
-- mesh failed to load as the server started gets another try here.
local function ensureModel(species: string)
	task.spawn(loadModel, species)
end

-- Every creature a photo can show, one after another: a Star Wall shows the
-- shape of the ones nobody has met yet.
local function loadModels()
	local names: { string } = {}
	for species in PhotoMoments.all() do
		table.insert(names, species)
	end
	table.sort(names)
	for _, species in names do
		loadModel(species)
	end
end

-- THE ALBUM ------------------------------------------------------------------

local function publish(player: Player)
	local album = albumOf(player)
	if album == nil then
		return
	end
	for species, photo in album do
		if photo.stars > 0 then
			ensureModel(species)
		end
	end
	local text = Album.encode(album)
	if player:GetAttribute(ATTRIBUTE) ~= text then
		player:SetAttribute(ATTRIBUTE, text)
		for _, callback in changedCallbacks do
			task.spawn(callback, player)
		end
	end
end

-- Whether a Star Wall stands in the cinema of this save.
local function wallStands(profile: ProfileSchema.Profile): boolean
	for _, entry in profile.layout do
		local def = BuildCatalog.byId[entry.itemId]
		if def and def.photos then
			return true
		end
	end
	return false
end

-- A photo goes in the album (or doesn't), and its owner sees the card.
local function keep(player: Player, species: string, rarity: string, shot: Album.Shot, stars: number)
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	local album = profile.photos
	local before = Album.appeal(album, Config.Photos)
	local outcome = Album.keep(album, species, shot)
	publish(player)
	tell(player, {
		kind = "kept",
		species = species,
		rarity = rarity,
		outcome = outcome,
		-- This photo: the one on the wall may be a better one.
		stars = stars,
		action = shot.action,
		at = shot.at,
		photo = table.clone(album[species]),
		appeal = Album.appeal(album, Config.Photos) - before, -- what it adds while the wall stands
		hangs = wallStands(profile),
	})
end

-- PUBLIC API: THE ALBUM ------------------------------------------------------

-- A creature bought a ticket: it came (Logic/Photos rule 5). Its frame may
-- turn silver or gold with it.
function Photos.visited(player: Player, species: string?)
	local album = albumOf(player)
	local info = if species then Creatures.getSpecies(species) else nil
	if album == nil or species == nil or info == nil then
		return
	end
	local rules = Config.Photos
	local known = album[species]
	local before = if known and known.stars > 0 then Album.frame(known, info.rarity, rules) else nil
	local photo = Album.visit(album, species)
	local now = Album.frame(photo, info.rarity, rules)
	publish(player)
	if before and now ~= before then
		tell(
			player,
			{ kind = "frame", species = species, rarity = info.rarity, frame = now, visits = photo.visits }
		)
	end
end

-- What the player's photos add to their cinema's appeal while a Star Wall
-- stands in it (Systems/Appeal).
function Photos.appeal(player: Player): number
	local album = albumOf(player)
	return if album then Album.appeal(album, Config.Photos) else 0
end

-- Whether the player has a photo to hang: what the Star Wall is won with.
function Photos.any(player: Player): boolean
	local album = albumOf(player)
	return album ~= nil and Album.count(album) > 0
end

-- Runs `callback(player)` when a player's photos changed.
function Photos.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

-- Reads the album again after the save was replaced (/resetdata).
function Photos.refresh(player: Player)
	local profile = PlayerData.get(player)
	if profile then
		profile.photos = Album.clean(profile.photos)
		publish(player)
	end
end

-- For the /photo dev command: a perfect photo of every creature ("all"), of
-- none ("none"), or `visits` more visits of every star.
function Photos.setForTesting(player: Player, action: string, visits: number?)
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	if action == "none" then
		profile.photos = {}
	else
		for species, moment in PhotoMoments.all() do
			local info = Creatures.getSpecies(species)
			if info == nil then
				continue
			end
			if action == "visits" then
				for _ = 1, visits or 1 do
					Album.visit(profile.photos, species)
				end
			else
				local shot: Album.Shot =
					{ stars = if isStar(info.rarity) then 3 else 1, action = moment.action, at = moment.best }
				Album.keep(profile.photos, species, shot)
			end
		end
	end
	publish(player)
end

-- THE STOP -------------------------------------------------------------------

local function lastOf(points: { Vector3 }): Vector3
	return points[#points]
end

-- Where the carpet goes in front of this player's cinema (IslandLayout), and
-- the star's way in and on. Nil for a plot without a street.
local function placesFor(player: Player): Places?
	local plot = Plots.getPlot(player)
	local base = if plot then plot.PrimaryPart else nil
	local doors = Build.doors(player)
	local way = if doors then doors.waysIn[1] else nil
	if base == nil or doors == nil or way == nil then
		return nil
	end
	local set = IslandLayout.photoSet(Greybox.islandParams())
	local threshold = lastOf(way) -- in the doorway
	local curb = threshold.Y
	local road = curb - RedCarpet.KERB
	-- The lot's frame, as Greybox puts the guests' ways in it: 0 at the
	-- middle of the plot's front edge, the street in front of it at -Z.
	local front = base.CFrame * CFrame.new(0, 0, -base.Size.Z / 2)
	local function at(point: IslandLayout.Point, y: number): Vector3
		local spot = front * Vector3.new(point.x, 0, point.z)
		return Vector3.new(spot.X, y, spot.Z)
	end
	local comes: { Vector3 } = {}
	for index, point in set.comes do
		table.insert(comes, at(point, if index == 1 then curb else road))
	end
	local goes: { Vector3 } = {}
	for _, point in set.goes do
		table.insert(goes, at(point, road))
	end
	table.insert(goes, threshold)
	table.insert(goes, doors.entrance)
	local mark, camera = at(set.mark, road), at(set.camera, road)
	return {
		comes = comes,
		mark = CFrame.lookAt(mark, camera),
		goes = goes,
		camera = camera + Vector3.new(0, RedCarpet.CAMERA_HEIGHT, 0),
	}
end

-- How long the star walks from its mark to the ticket booth, in seconds.
local function walkOn(player: Player, places: Places): number
	local from = places.mark.Position
	local studs = 0
	local function step(to: Vector3)
		studs += ((to - from) * Vector3.new(1, 0, 1)).Magnitude
		from = to
	end
	for _, point in places.goes do
		step(point)
	end
	local booth = Build.lineSpots(player, "TicketCounter")[1]
	if booth then
		step(booth)
	end
	return studs / Config.GUEST_WALK_SPEED
end

local function focusOn(player: Player, target: BasePart?)
	pcall(function()
		player.ReplicationFocus = target
	end)
end

-- The stop is over: the best photo is kept, the star goes on to the line and
-- the carpet is cleared away behind it.
local function finish(player: Player, stop: Stop, now: number)
	if stop.closed then
		return
	end
	stop.closed = now
	local best = stop.state.best
	PhotoStop.close(stop.state)
	tell(player, { kind = "over", kept = best ~= nil })
	if best then
		keep(player, stop.species, stop.rarity, best, best.stars)
	end
	focusOn(player, nil)
	stop.carpet:SetAttribute(RedCarpet.CLOSING, true)
	for _, callback in overCallbacks do
		task.spawn(callback, player, stop.guestId, walkOn(player, stop.places))
	end
end

local function clear(player: Player)
	local stop = stops[player]
	if stop then
		stops[player] = nil
		stop.carpet:Destroy()
	end
end

-- One frame of a stop: is it over, and does the star move?
local function step(player: Player, stop: Stop, now: number)
	local closed = stop.closed
	if closed then
		if now - closed >= CLOSING_SECONDS then
			clear(player)
		end
		return
	end
	local state = stop.state
	if PhotoStop.isOver(state, now) then
		finish(player, stop, now)
		return
	end
	local model = stop.model
	if model == nil then
		return
	elseif model.Parent == nil then
		finish(player, stop, now) -- its model is gone: nothing to wait for
		return
	end
	local action = PhotoStop.nextMove(state, now, stop.moment, roll)
	if action then
		local serial = Creatures.playAction(model, action :: CreaturePose.Action)
		PhotoStop.moved(state, now, Config.Photos, stop.moment, action, serial, roll)
	end
end

-- PUBLIC API: THE STOP -------------------------------------------------------

-- A star comes: a red carpet for it, if this cinema has a street and the
-- star a moment to catch. False when it walks straight to the line instead.
function Photos.begin(player: Player, guestId: number, species: string?, rarity: string): boolean
	local moment = PhotoMoments.of(species)
	local places = placesFor(player)
	local plot = Plots.getPlot(player)
	if stops[player] or moment == nil or species == nil or places == nil or plot == nil then
		return false
	end
	local carpet = RedCarpet.build(Plots.cinemaName(player))
	carpet:PivotTo(places.mark)
	carpet:SetAttribute(RedCarpet.OWNER, player.UserId)
	carpet:SetAttribute(RedCarpet.GUEST, guestId)
	carpet:SetAttribute(RedCarpet.RARITY, rarity)
	carpet:SetAttribute(RedCarpet.SINCE, Workspace:GetServerTimeNow())
	CollectionService:AddTag(carpet, RedCarpet.TAG)
	pcall(function()
		-- All of it at once, never half a wall.
		carpet.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	carpet.Parent = Workspace
	stops[player] = {
		state = PhotoStop.new(os.clock(), Config.Photos),
		guestId = guestId,
		species = species,
		rarity = rarity,
		moment = moment,
		model = nil,
		carpet = carpet,
		places = places,
		closed = nil,
	}
	ensureModel(species)
	return true
end

-- Whether this player's carpet is out (the next star waits outside).
function Photos.busy(player: Player): boolean
	return stops[player] ~= nil
end

-- Where the star `guestId` stops, or nil if it has no stop (any more).
function Photos.places(player: Player, guestId: number): Places?
	local stop = stops[player]
	return if stop and stop.guestId == guestId then stop.places else nil
end

-- The star stands on its mark, as `model`: its owner can take the camera out.
function Photos.onMark(player: Player, guestId: number, model: Model)
	local stop = stops[player]
	if stop == nil or stop.guestId ~= guestId or stop.closed or stop.model then
		return
	end
	stop.model = model
	local album = albumOf(player)
	local goal = Album.goal(if album then album[stop.species] else nil)
	local now = os.clock()
	PhotoStop.onMark(stop.state, now, Config.Photos, goal == "fun")
	tell(player, {
		kind = "stop",
		guestId = guestId,
		species = stop.species,
		rarity = stop.rarity,
		goal = goal,
		seconds = stop.state.ends - now,
		mark = stop.places.mark,
		camera = stop.places.camera,
	})
end

-- Runs `callback(player, guestId, seconds)` when a star's stop is over: it
-- walks to the ticket booth from its mark in about `seconds`.
function Photos.onOver(callback: (Player, number, number) -> ())
	table.insert(overCallbacks, callback)
end

-- WHAT THE OWNER ASKS FOR -----------------------------------------------------

local function open(player: Player)
	local stop = stops[player]
	if stop == nil or stop.closed then
		return
	end
	local now = os.clock()
	if not PhotoStop.open(stop.state, now, Config.Photos) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		if (root.Position - stop.places.mark.Position).Magnitude > FOCUS_STUDS then
			focusOn(player, stop.carpet.PrimaryPart)
		end
	end
	tell(player, { kind = "open", seconds = stop.state.ends - now, left = Config.Photos.shots })
end

local function snap(player: Player, serial: unknown, seconds: unknown)
	local stop = stops[player]
	if stop == nil or stop.closed or type(seconds) ~= "number" then
		return
	end
	local shot = PhotoStop.snap(
		stop.state,
		os.clock(),
		Config.Photos,
		stop.moment,
		if type(serial) == "number" then serial else nil,
		seconds
	)
	if shot == nil then
		return
	end
	tell(player, {
		kind = "taken",
		stars = shot.stars,
		verdict = shot.verdict,
		action = shot.action,
		at = shot.at,
		left = PhotoStop.left(stop.state, Config.Photos),
	})
	-- Everybody on the street sees the flash.
	Remotes.get("PhotoFlash"):FireAllClients({
		position = stop.places.camera,
		ownerUserId = player.UserId,
	})
end

-- One tap on a Rare or an Epic in the player's own cinema: its small photo.
local function tap(player: Player, guestId: unknown)
	local plot = Plots.getPlot(player)
	local folder = if plot then plot:FindFirstChild(GUESTS_FOLDER) else nil
	local album = albumOf(player)
	if folder == nil or album == nil or type(guestId) ~= "number" then
		return
	end
	local model = folder:FindFirstChild(string.format("Guest%d", guestId))
	if model == nil or not model:IsA("Model") or not Creatures.isCreature(model) then
		return
	end
	local species = model:GetAttribute("Species")
	local info = if type(species) == "string" then Creatures.getSpecies(species) else nil
	local moment = if info then PhotoMoments.of(info.id) else nil
	if info == nil or moment == nil or isStar(info.rarity) then
		return -- a star's photo is taken on its carpet
	end
	if Album.goal(album[info.id]) ~= "first" or not Album.metStar(album, isStarSpecies) then
		return -- it has its photo, or the camera is still to come
	end
	local body = model.PrimaryPart
	if body == nil or body.Anchored then
		return -- it watches its film: it stays on its seat
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > Config.Photos.tapStuds then
		return
	end
	Creatures.playServed(model)
	keep(player, info.id, info.rarity, { stars = 1, action = moment.action, at = moment.best }, 1)
end

local function onRequest(player: Player, action: unknown, first: unknown, second: unknown)
	if type(action) ~= "string" or not limiter:allow(player, os.clock()) then
		return
	end
	if action == "open" then
		open(player)
	elseif action == "snap" then
		snap(player, first, second)
	elseif action == "close" then
		local stop = stops[player]
		if stop and stop.state.phase ~= "coming" then
			finish(player, stop, os.clock())
		end
	elseif action == "tap" then
		tap(player, first)
	end
end

function Photos.init()
	local folder = Instance.new("Folder")
	folder.Name = MODELS_NAME
	folder.Parent = ReplicatedStorage
	modelsFolder = folder
end

function Photos.start()
	task.spawn(loadModels)
	PlayerData.onLoaded(Photos.refresh)
	Remotes.get("PhotoRequest").OnServerEvent:Connect(onRequest)
	Plots.onReleased(clear)
	Players.PlayerRemoving:Connect(function(player)
		clear(player)
		limiter:forget(player)
	end)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, stop in stops do
			step(player, stop, now)
		end
	end)
end

return Photos
