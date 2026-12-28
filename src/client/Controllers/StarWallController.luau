--!strict
-- StarWallController: the photos on the Star Walls (D-103, "Catch it on
-- camera"; docs/38-STAR-PHOTOS.md). [Release]
--
-- The server places a Star Wall with an empty frame for every creature there
-- is to meet (Shared/BuildItems, tag "StarWall"). This hangs the photos of
-- the cinema's owner in them (Ui/PhotoPicture), turns their frames wood,
-- silver or gold, and writes how many there are on the brass plate. A
-- creature with no photo yet is a dark shape, with what it takes to meet it.
--
-- The photos are the owner's Photos attribute (Logic/Photos), so everybody
-- who visits sees them. They hang in PlayerGui and only point at the wall's
-- parts: under a part in the world a ViewportFrame draws nothing (seen in
-- Studio, 2026-12-27). So what hides the wall (a floor above the one you
-- build on) hides them by hand, and they go when the wall goes. Only walls
-- near the camera have them: nine creatures are a lot to draw for a wall
-- nobody looks at. Each is drawn once and stands still.
--
-- The wall is the same on both sides. The photos hang on the one the camera
-- is on and change over when it goes round: one set of them, never two.
--
-- Looks only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local HeadlinerWords = require(Logic:WaitForChild("HeadlinerWords"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))
local Photos = require(Logic:WaitForChild("Photos"))
local Rarity = require(Logic:WaitForChild("Rarity"))
local StarWallLayout = require(Logic:WaitForChild("StarWallLayout"))

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local PhotoPicture = require(Ui:WaitForChild("PhotoPicture"))
local Theme = require(Ui:WaitForChild("Theme"))

local WALL_TAG = "StarWall" -- BuildItems
local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId" -- Plots
local ATTRIBUTE = "Photos" -- Systems/Photos
local HEADLINER_ATTRIBUTE = "Headliner" -- Systems/Headliner
local CHECK_SECONDS = 0.4
local SIDE_CHECKS = 4 -- in that time: which side of the wall the camera is on
local NEAR, FAR = 85, 105 -- studs from the camera: the photos go up, and come down again
local PIXELS, PHONE_PIXELS = 100, 64 -- per stud of a photo: sharp from 8 studs away on each
local LIGHT_INFLUENCE = 0.15 -- they hang under their own lamps
local BIGGEST_TEXT = 200 -- px of a wall's canvas
local FLASH = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GUI_NAME = "PhotoPrint"

local WOOD = Color3.fromRGB(146, 92, 48)
local SILVER = Color3.fromRGB(205, 212, 224)
local GOLD = Color3.fromRGB(255, 200, 48)

-- What hangs on a part of the wall.
type Print = {
	gui: SurfaceGui,
	watch: RBXScriptConnection, -- the part fades: so does this
}

type Hung = {
	model: Model,
	prints: { [BasePart]: Print },
	drawn: { [string]: string }, -- by species: what its frame shows now
	plate: string?,
	busy: boolean, -- its photos are going up, one a frame
}

local player = Players.LocalPlayer

local StarWallController = {}

local walls: { [Model]: Hung } = {}

-- One guest in how many is a Mythic (Config's weights), for its empty frame.
local oneInMythic: number? = nil
do
	local total = 0
	for _, tier in Config.RarityTiers do
		total += tier.weight
	end
	local mythic = Rarity.find(Config.RarityTiers, "Mythic")
	if mythic and mythic.weight > 0 then
		oneInMythic = math.floor(total / mythic.weight + 0.5)
	end
end

-- Whose cinema `wall` stands in, if they are here.
local function ownerOf(wall: Model): Player?
	local current: Instance? = wall.Parent
	while current and not CollectionService:HasTag(current, PLOT_TAG) do
		current = current.Parent
	end
	local id = if current then current:GetAttribute(OWNER_ATTRIBUTE) else nil
	return if type(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
end

-- What the frame of `spot` shows, in the owner's words.
local function propsFor(
	spot: StarWallLayout.Spot,
	photo: Photos.Photo?,
	headlinerAway: boolean
): (PhotoPicture.Props, Photos.Frame?)
	local info = Creatures.getSpecies(spot.species)
	local name = if info then info.displayName else spot.species
	local rarity = if info then info.rarity else "Rare"
	local taken = photo ~= nil and photo.stars > 0
	local headliner = spot.species == Config.Headliner.species
	local met = taken or headliner or (photo ~= nil and photo.visits > 0)
	local props: PhotoPicture.Props = {
		species = spot.species,
		photo = photo,
		title = if met then PhotoWords.short(name) else "???",
		rated = rarity == "Legendary" or rarity == "Mythic",
		maxText = BIGGEST_TEXT,
		name = "Photo",
	}
	if not taken then
		props.note = PhotoWords.empty(
			photo,
			if headliner and headlinerAway then Config.Headliner.stars else nil,
			if rarity == "Mythic" then oneInMythic else nil
		)
		return props, nil
	end
	if rarity == "Legendary" and photo and photo.visits > 1 then
		props.visits = PhotoWords.visits(photo.visits)
	end
	return props, if photo then Photos.frame(photo, rarity, Config.Photos) else nil
end

-- Two frames with the same key look the same.
local function keyOf(props: PhotoPicture.Props, frame: Photos.Frame?): string
	local photo = props.photo
	local shown = if photo and photo.stars > 0
		then `{photo.stars},{photo.action or ""},{photo.at or 0},{photo.signed == true}`
		else "-"
	return `{shown}|{props.title or ""}|{props.note or ""}|{props.visits or ""}|{frame or ""}`
end

local function dressFrame(part: BasePart, frame: Photos.Frame?)
	if frame == "gold" then
		part.Color, part.Material = GOLD, Enum.Material.Metal
	elseif frame == "silver" then
		part.Color, part.Material = SILVER, Enum.Material.Metal
	elseif frame == "wood" then
		part.Color, part.Material = WOOD, Enum.Material.Wood
	end
end

local function takeDown(wall: Hung, part: BasePart)
	local print = wall.prints[part]
	if print then
		wall.prints[part] = nil
		print.watch:Disconnect()
		print.gui:Destroy()
	end
end

-- The side of `part` that the camera is on.
local function sideSeen(part: BasePart): Enum.NormalId
	local camera = Workspace.CurrentCamera
	local behind = camera ~= nil and part.CFrame:PointToObjectSpace(camera.CFrame.Position).Z > 0
	return if behind then Enum.NormalId.Back else Enum.NormalId.Front
end

-- A blank canvas on the side of `part` you see, instead of what is there.
local function canvasOn(wall: Hung, part: BasePart): SurfaceGui
	takeDown(wall, part)
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceGui") then
			child:Destroy() -- the server's question marks
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = GUI_NAME
	gui.Adornee = part
	gui.Face = sideSeen(part)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = if UserInputService.TouchEnabled then PHONE_PIXELS else PIXELS
	gui.LightInfluence = LIGHT_INFLUENCE
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	-- Build mode fades what stands above the floor you build on.
	local function follow()
		gui.Enabled = part.LocalTransparencyModifier < 1
	end
	follow()
	wall.prints[part] = {
		gui = gui,
		watch = part:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(follow),
	}
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- A new photo goes up in a flash, like it was taken.
local function flash(gui: SurfaceGui)
	local light = Instance.new("Frame")
	light.Name = "Flash"
	light.Size = UDim2.fromScale(1, 1)
	light.BackgroundColor3 = Color3.new(1, 1, 1)
	light.BorderSizePixel = 0
	light.ZIndex = 5
	light.Parent = gui
	local fade = Kit.tween(light, "fade", FLASH, { BackgroundTransparency = 1 })
	fade.Completed:Once(function()
		light:Destroy()
	end)
end

local function writePlate(wall: Hung, album: Photos.Album)
	local part = wall.model:FindFirstChild("Plate")
	local count = 0
	for _, spot in StarWallLayout.SPOTS do
		local photo = album[spot.species]
		if photo and photo.stars > 0 then
			count += 1
		end
	end
	local text = PhotoWords.plate(count, #StarWallLayout.SPOTS)
	if wall.plate == text or part == nil or not part:IsA("BasePart") then
		return
	end
	wall.plate = text
	Kit.label(canvasOn(wall, part), {
		name = "Words",
		text = text,
		size = UDim2.fromScale(0.9, 0.7),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		maxText = BIGGEST_TEXT,
	})
end

-- Takes the photos of `wall` down: it is far away, its owner has left, or it
-- is gone itself.
local function clear(wall: Hung)
	table.clear(wall.drawn)
	wall.plate = nil
	for part in table.clone(wall.prints) do
		takeDown(wall, part)
	end
end

-- Hangs what changed, one photo a frame.
local function hang(wall: Hung, owner: Player)
	local album = Photos.decode(owner:GetAttribute(ATTRIBUTE))
	local away = HeadlinerWords.statusOf(owner:GetAttribute(HEADLINER_ATTRIBUTE)) == "away"
	local fresh = next(wall.drawn) == nil -- all of it goes up now: nothing is news
	writePlate(wall, album)
	for _, spot in StarWallLayout.SPOTS do
		local props, frame: Photos.Frame? = propsFor(spot, album[spot.species], away)
		local key = keyOf(props, frame)
		if wall.drawn[spot.species] == key then
			continue
		end
		local border = wall.model:FindFirstChild(`Frame{spot.species}`)
		local part = wall.model:FindFirstChild(`Photo{spot.species}`)
		if border and part and border:IsA("BasePart") and part:IsA("BasePart") then
			wall.drawn[spot.species] = key
			dressFrame(border, frame)
			local gui = canvasOn(wall, part)
			PhotoPicture.new(gui, props)
			if not fresh and frame then
				flash(gui)
			end
			task.wait()
			if walls[wall.model] ~= wall then
				return -- the wall is gone
			end
		end
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	for model, wall in walls do
		if wall.busy then
			continue
		end
		local away = (model:GetPivot().Position - camera.CFrame.Position).Magnitude
		local shows = away <= (if next(wall.drawn) == nil then NEAR else FAR)
		local owner = if shows and not PlayerSettings.hidden(model) then ownerOf(model) else nil
		if owner == nil then
			clear(wall)
			continue
		end
		wall.busy = true
		task.spawn(function()
			local ok, problem = pcall(hang :: (Hung, Player) -> any, wall, owner)
			wall.busy = false
			if not ok then
				warn(`[StarWall] hanging the photos failed: {problem}`)
			end
		end)
	end
end

-- The photos go to the other side with the camera.
local function turn()
	for _, wall in walls do
		for part, print in wall.prints do
			print.gui.Face = sideSeen(part)
		end
	end
end

function StarWallController.init() end

function StarWallController.start()
	local function add(instance: Instance)
		if instance:IsA("Model") and instance:IsDescendantOf(Workspace) then
			walls[instance] = { model = instance, prints = {}, drawn = {}, plate = nil, busy = false }
		end
	end
	CollectionService:GetInstanceAddedSignal(WALL_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(WALL_TAG):Connect(function(instance)
		local wall = walls[instance :: Model]
		if wall then
			walls[wall.model] = nil
			clear(wall)
		end
	end)
	for _, instance in CollectionService:GetTagged(WALL_TAG) do
		add(instance)
	end
	while true do
		step()
		for _ = 1, SIDE_CHECKS do
			turn()
			task.wait(CHECK_SECONDS / SIDE_CHECKS)
		end
	end
end

return StarWallController
