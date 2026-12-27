--!strict
-- RedCarpetController: brings the red carpet in front of a cinema to life
-- (D-103, "Catch it on camera"; docs/36-STAR-PHOTOS.md). [Release]
--
-- The server puts the carpet on the street as a star comes and takes it away
-- when the star has gone (Systems/Photos, shared/RedCarpet). On every screen
-- it then:
--
--   * pops up out of the street: the wall, the carpet rolling out of it, the
--     posts and ropes one after another, the lights and the photo camera;
--     and back down again behind the star (Logic/CarpetShow has the times);
--   * draws a crowd that holds phones and signs up behind the ropes
--     (CarpetFans), cheers when the star steps on its mark, and goes wild at
--     its big move;
--   * flashes: in the crowd now and then, and at the photo camera each time
--     its owner takes a photo (PhotoFlash).
--
-- Settings (docs/05-UI.md section 8): Effects: Low draws half the fans, who
-- stand still; Other cinemas: Hide leaves out everybody else's carpet. With
-- Reduced Motion everything is simply there, and no flash lights up.
--
-- COSMETIC ONLY, on this screen only. Flashes stay under three a second, the
-- photographer's own included.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Audio = require(Shared:WaitForChild("Audio"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local RedCarpet = require(Shared:WaitForChild("RedCarpet"))
local CarpetShow = require(Logic:WaitForChild("CarpetShow"))
local PhotoMoments = require(Logic:WaitForChild("PhotoMoments"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))

local Controllers = script.Parent
local CreatureController = require(Controllers:WaitForChild("CreatureController"))
local PlotReader = require(Controllers:WaitForChild("PlotReader"))
local StarArrivalController = require(Controllers:WaitForChild("StarArrivalController"))

local Client = Controllers.Parent
local CameraFlash = require(Client:WaitForChild("CameraFlash"))
local CarpetFans = require(Client:WaitForChild("CarpetFans"))
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))

local NEAR_STUDS = 260 -- farther away the carpet just stands there
local CROWD_STUDS = 170 -- and nobody sees who is behind the ropes
local CROWDS = 2 -- crowds at once, at most
local LOOK_SECONDS = 0.25 -- how often it looks for the star and who is near
local FAN_SECONDS = 1 / 30 -- between two steps of the crowd
local LATE_SECONDS = 3 -- put up longer ago than this (it streamed in now): it stands already
local PARTS_SECONDS = 3 -- its parts have this long to load
local MARK_STUDS = 2 -- this near its mark, the star has arrived
local GASP_SECONDS = 7 -- between two gasps of the crowd
local QUIET_SECONDS = 0.5 -- no flash in the crowd right after the photographer's
local AWAY_SECONDS = 1.6 -- with Reduced Motion: gone at once, this long after its star

-- How far under the street a thing waits.
local UNDER: { [CarpetShow.Kind]: number } = { wall = 12.5, light = 11.5, post = 4 }

-- What a part of the carpet moves with.
local KINDS: { [string]: CarpetShow.Kind } = {
	Wall = "wall",
	Frame = "wall",
	Brace = "wall",
	Carpet = "carpet",
	Trim = "carpet",
	Mark = "mark",
	Post = "post",
	Foot = "post",
	Knob = "post",
	Rope = "rope",
	LightPole = "light",
	LightBox = "light",
	LightGlow = "light",
}
local LAST: { [CarpetShow.Kind]: number } = { post = 5, rope = 4, light = 2 } -- the last one's `order`

local CROWD_SOUND: SoundBank.Options = {
	rollOffMode = Enum.RollOffMode.Linear,
	minDistance = 40,
	maxDistance = 180,
}
local SHUTTER_SOUND: SoundBank.Options = {
	rollOffMode = Enum.RollOffMode.Linear,
	minDistance = 20,
	maxDistance = 90,
}

type Piece = {
	part: BasePart,
	kind: CarpetShow.Kind,
	order: number,
	home: CFrame, -- in the carpet's frame
	size: Vector3,
}

type Show = {
	model: Model,
	pivot: CFrame, -- the star's mark, looking at the camera
	owner: number,
	guestId: number,
	pieces: { Piece },
	lights: { Light },
	glows: { [BasePart]: Color3 }, -- the lamps, and their colour when they are on
	mark: TextLabel?,
	lit: boolean,
	started: number,
	closing: number?,
	settled: boolean, -- every part is in its place, or put away for good
	fans: CarpetFans.Fans?,
	fansFrom: number,
	fansAt: number,
	star: Model?,
	arrived: boolean,
	bigAt: number?, -- when its big move began
	gaspAt: number,
	lookAt: number,
	nextFlash: number,
	changed: RBXScriptConnection?,
}

local player = Players.LocalPlayer

local RedCarpetController = {}

local shows: { [Instance]: Show } = {}
local random = Random.new()

local function roll(): number
	return random:NextNumber()
end

local function still(): boolean
	return GuiService.ReducedMotionEnabled or PlayerSettings.lowEffects()
end

-- THE SET ----------------------------------------------------------------------

local function pieceOf(part: BasePart, pivot: CFrame): Piece?
	local camera = string.sub(part.Name, 1, 6) == "Tripod"
	local kind: CarpetShow.Kind? = if camera then "light" else KINDS[part.Name]
	if kind == nil then
		return nil
	end
	local home = pivot:ToObjectSpace(part.CFrame)
	local order = 0
	if camera then
		order = 2
	elseif kind == "light" then
		order = if home.X < 0 then 0 else 1
	elseif kind == "post" then
		order = math.round((RedCarpet.FIRST_POST - home.Z) / RedCarpet.POST_GAP)
	elseif kind == "rope" then
		order = math.floor((RedCarpet.FIRST_POST - home.Z) / RedCarpet.POST_GAP)
	end
	local piece: Piece = { part = part, kind = kind, order = order, home = home, size = part.Size }
	return piece
end

-- Puts one part where it is with this much of it there.
local function place(show: Show, piece: Piece, share: number)
	local part = piece.part
	if piece.kind == "carpet" then
		-- It rolls out of the wall, toward the camera.
		local length = math.max(piece.size.Z * share, 0.05)
		part.Size = Vector3.new(piece.size.X, piece.size.Y, length)
		part.CFrame = show.pivot * piece.home * CFrame.new(0, 0, (piece.size.Z - length) / 2)
		part.LocalTransparencyModifier = if share > 0 then 0 else 1
	elseif piece.kind == "rope" then
		local thick = math.max(piece.size.Y * share, 0.05)
		part.Size = Vector3.new(piece.size.X, thick, thick)
		part.LocalTransparencyModifier = if share > 0 then 0 else 1
	elseif piece.kind == "mark" then
		local label = show.mark
		if label then
			label.TextTransparency = 1 - share
		end
	else
		local under = (UNDER[piece.kind] or 0) * (1 - share)
		part.CFrame = show.pivot * CFrame.new(0, -under, 0) * piece.home
	end
end

local function setLights(show: Show, on: boolean)
	if show.lit == on then
		return
	end
	show.lit = on
	for _, light in show.lights do
		light.Enabled = on
	end
	for glow, color in show.glows do
		glow.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		glow.Color = if on then color else Color3.fromRGB(96, 92, 88)
	end
end

local function moveSet(show: Show, now: number)
	local closing = show.closing
	local time = now - (closing or show.started)
	local calm = GuiService.ReducedMotionEnabled
	for _, piece in show.pieces do
		local order = piece.order
		if closing then
			order = (LAST[piece.kind] or 0) - order -- from the camera's end back to the wall
		end
		local share = if calm
			then (if closing and time > AWAY_SECONDS then 0 else 1)
			else CarpetShow.share(piece.kind, order, time, closing ~= nil)
		place(show, piece, share)
	end
	if closing then
		setLights(show, time < CarpetShow.LIGHTS_OFF)
	else
		setLights(show, time >= CarpetShow.LIGHTS_ON)
	end
	if time >= (if closing then CarpetShow.DOWN_SECONDS else CarpetShow.UP_SECONDS) then
		show.settled = true
	end
end

-- THE CROWD --------------------------------------------------------------------

local function crowds(): number
	local count = 0
	for _, show in shows do
		if show.fans then
			count += 1
		end
	end
	return count
end

local function sendHome(show: Show)
	local fans = show.fans
	if fans then
		show.fans = nil
		fans.destroy()
	end
end

-- The words on their signs: the star's own cry.
local function signOf(star: Model?): string
	local species = if star then star:GetAttribute("Species") else nil
	local info = if type(species) == "string" then Creatures.getSpecies(species) else nil
	return if info then string.upper(PhotoWords.short(info.displayName)) .. "!" else "WE LOVE YOU!"
end

local function bringFans(show: Show, now: number)
	local count = if PlayerSettings.lowEffects() then CarpetShow.FEW_FANS else CarpetShow.FANS
	show.fans = CarpetFans.new(show.pivot, CarpetShow.fans(count, roll), show.guestId, signOf(show.star))
	-- With the rest of the set, or at once when that stands already.
	show.fansFrom = if show.settled then now - 0.7 else show.started
	show.fansAt = 0
end

local function moveFans(show: Show, now: number)
	local fans = show.fans
	if fans == nil or now - show.fansAt < FAN_SECONDS then
		return
	end
	local closing = show.closing
	local quiet = still()
	if quiet and show.fansAt > 0 and closing == nil then
		return -- they stand
	end
	show.fansAt = now
	local wild = 0
	if closing then
		wild = 1 -- goodbye!
	elseif show.bigAt then
		wild = CarpetShow.wild(now - show.bigAt)
	end
	local time = now - (closing or show.fansFrom)
	fans.step(
		if quiet then 0 else now - show.started,
		if quiet then 0 else wild,
		function(index: number): number
			if quiet then
				return if closing then CarpetShow.share("fan", 0, time, true) else 1
			end
			return CarpetShow.share("fan", index - 1, time, closing ~= nil)
		end
	)
end

-- THE STAR ----------------------------------------------------------------------

-- Has it come, and does it make its big move?
local function watchStar(show: Show, now: number)
	local star = show.star
	if star == nil or star.Parent == nil then
		star = PlotReader.guest(show.owner, show.guestId)
		show.star = star
	end
	if star == nil or show.closing then
		return
	end
	if not show.arrived then
		local away = (star:GetPivot().Position - show.pivot.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude <= MARK_STUDS then
			show.arrived = true
			show.bigAt = now -- hello!
			SoundBank.playCue(Audio.star.cheer, show.model.PrimaryPart, CROWD_SOUND)
		end
		return
	end
	local species = star:GetAttribute("Species")
	local moment = if type(species) == "string" then PhotoMoments.of(species) else nil
	local action, _, seconds = CreatureController.actionOf(star)
	if moment and action == moment.action then
		local began = now - seconds
		if show.bigAt == nil or began - show.bigAt > 0.5 then
			show.bigAt = began
			if now - show.gaspAt >= GASP_SECONDS then
				show.gaspAt = now
				SoundBank.playCue(Audio.crowd.gasp, show.model.PrimaryPart, CROWD_SOUND)
			end
		end
	end
end

-- FLASHES -----------------------------------------------------------------------

local function crowdFlash(show: Show, now: number)
	local fans = show.fans
	if fans == nil or show.closing or now < show.nextFlash then
		return
	end
	local wild = if show.bigAt then CarpetShow.wild(now - show.bigAt) else 0
	show.nextFlash = CarpetShow.nextFlash(now, wild, roll)
	if now - show.started < CarpetShow.UP_SECONDS then
		return -- they are still coming
	end
	if not GuiService.ReducedMotionEnabled then
		local range = if PlayerSettings.lowEffects() then 0 else 9
		CameraFlash.pop(show.model, fans.lens(roll()), { size = 0.45, range = range, brightness = 3 })
	end
	SoundBank.playCue(Audio.star.shutter, show.model.PrimaryPart, SHUTTER_SOUND)
end

-- Its owner took a photo: everybody else sees the big flash (their own screen
-- has its own: PhotoScreen).
local function onPhotoFlash(value: unknown)
	if type(value) ~= "table" then
		return
	end
	local owner = (value :: { [string]: unknown }).ownerUserId
	for _, show in shows do
		if show.owner == owner then
			show.nextFlash = math.max(show.nextFlash, os.clock() + QUIET_SECONDS)
			local bulb = show.model:FindFirstChild("TripodBulb")
			if owner ~= player.UserId and bulb and bulb:IsA("BasePart") then
				if not GuiService.ReducedMotionEnabled then
					CameraFlash.pop(show.model, bulb.Position, { size = 1.5, range = 30, brightness = 8 })
				end
				SoundBank.playCue(Audio.star.shutter, bulb, SHUTTER_SOUND)
			end
		end
	end
end

-- COMING AND GOING -------------------------------------------------------------

local function takeDown(model: Instance)
	local show = shows[model]
	if show then
		shows[model] = nil
		if show.changed then
			show.changed:Disconnect()
		end
		sendHome(show)
	end
end

-- Someone else's, and the player hides other cinemas: not there at all.
local function hide(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = 1
		elseif item:IsA("SurfaceGui") or item:IsA("Light") then
			local shown: any = item -- both have it, no class of theirs does
			shown.Enabled = false
		end
	end
end

-- All its parts are here (a model may load bit by bit).
local function whole(model: Model): boolean
	local parts = model:GetAttribute(RedCarpet.PARTS)
	local count = 0
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			count += 1
		end
	end
	return model.PrimaryPart ~= nil and (type(parts) ~= "number" or count >= parts)
end

local function setUp(model: Instance)
	if not model:IsA("Model") or shows[model] then
		return
	end
	local asked = os.clock()
	while not whole(model) do
		if os.clock() - asked > PARTS_SECONDS or model.Parent == nil then
			return
		end
		task.wait()
	end
	local owner, guestId = model:GetAttribute(RedCarpet.OWNER), model:GetAttribute(RedCarpet.GUEST)
	if type(owner) ~= "number" or type(guestId) ~= "number" then
		return
	end
	if owner ~= player.UserId and PlayerSettings.hideOtherCinemas() then
		hide(model)
		return
	end
	local pivot = model:GetPivot()
	local pieces: { Piece } = {}
	local lights: { Light } = {}
	local glows: { [BasePart]: Color3 } = {}
	local mark: TextLabel? = nil
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local piece = pieceOf(item, pivot)
			if piece then
				table.insert(pieces, piece)
			end
			if item.Name == "LightGlow" then
				glows[item] = item.Color
			end
		elseif item:IsA("Light") then
			table.insert(lights, item)
		elseif item:IsA("TextLabel") and item:IsDescendantOf(model.PrimaryPart :: BasePart) then
			mark = item
		end
	end
	local now = os.clock()
	local since = model:GetAttribute(RedCarpet.SINCE)
	local age = if type(since) == "number" then Workspace:GetServerTimeNow() - since else 0
	local camera = Workspace.CurrentCamera
	local far = camera == nil or (camera.CFrame.Position - pivot.Position).Magnitude > NEAR_STUDS
	local stands = far or age > LATE_SECONDS or GuiService.ReducedMotionEnabled
	local show: Show = {
		model = model,
		pivot = pivot,
		owner = owner,
		guestId = guestId,
		pieces = pieces,
		lights = lights,
		glows = glows,
		mark = mark,
		lit = true,
		started = if stands then now - CarpetShow.UP_SECONDS else now,
		closing = nil,
		settled = stands,
		fans = nil,
		fansFrom = now,
		fansAt = 0,
		star = nil,
		arrived = false,
		bigAt = nil,
		gaspAt = -math.huge,
		lookAt = 0,
		nextFlash = now,
		changed = nil,
	}
	shows[model] = show
	if not stands then
		moveSet(show, now)
		SoundBank.playCue(Audio.ui.place, model.PrimaryPart, CROWD_SOUND)
	end
	local function onClosing()
		if model:GetAttribute(RedCarpet.CLOSING) == true and show.closing == nil then
			show.closing = os.clock()
			show.settled = false
			StarArrivalController.leaves(owner)
		end
	end
	show.changed = model:GetAttributeChangedSignal(RedCarpet.CLOSING):Connect(onClosing)
	onClosing()
end

local function step()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	for _, show in shows do
		if not show.settled then
			moveSet(show, now)
		end
		if now >= show.lookAt then
			show.lookAt = now + LOOK_SECONDS
			watchStar(show, now)
			local away = if camera
				then (camera.CFrame.Position - show.pivot.Position).Magnitude
				else math.huge
			if show.fans == nil and show.closing == nil and show.star and away <= CROWD_STUDS then
				if crowds() < CROWDS then
					bringFans(show, now)
				end
			elseif show.fans and away > CROWD_STUDS * 1.2 then
				sendHome(show)
			end
		end
		moveFans(show, now)
		crowdFlash(show, now)
		local closing = show.closing
		if closing and now - closing >= CarpetShow.DOWN_SECONDS then
			sendHome(show)
		end
	end
end

function RedCarpetController.init() end

function RedCarpetController.start()
	CollectionService:GetInstanceAddedSignal(RedCarpet.TAG):Connect(function(model)
		task.spawn(setUp, model)
	end)
	CollectionService:GetInstanceRemovedSignal(RedCarpet.TAG):Connect(takeDown)
	for _, model in CollectionService:GetTagged(RedCarpet.TAG) do
		task.spawn(setUp, model)
	end
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PhotoFlash")
	assert(remote:IsA("RemoteEvent"), "PhotoFlash must be a RemoteEvent")
	remote.OnClientEvent:Connect(onPhotoFlash)
	RunService.Heartbeat:Connect(step)
end

return RedCarpetController
