--!strict
-- CinemaLightController: lights down in screen rooms and build mode's work
-- light (D-085, docs/35-CINEMA-LIGHTING.md; the values and the rules are in
-- Logic/CinemaLight).
--
-- Lights down: while a screen's film is on (its ShowEpoch, Logic/Showtimes)
-- and this player is in that screen's room (the box over its picture and its
-- seats, out to its walls) with the camera under the room's ceiling, the
-- room goes dark: a dark ceiling with skirts appears over it, the light
-- around the camera goes down and the picture lights the seats. Walking out,
-- zooming out over the walls, the film ending or build mode opening brings
-- the lights back up. The player is what counts, not the camera: it hangs
-- about 13 studs behind them, outside the room when they stand in its back
-- row, so the ceiling reaches past the room (CinemaLight.COVER). Build
-- mode's work light: the look's sun, the sky's light lifted and the orange
-- taken out.
--
-- LOOKS ONLY and local to this client: Lighting changed here stays here, the
-- ceiling and the film's light are parts and lights only this client has,
-- and the server never hears of any of it. Other players, and cinemas whose
-- films run at other times, are not touched. With the "classic" look
-- (CinemaLight.ACTIVE) this controller does nothing.
--
-- Budget: the rooms of the plot the player is on are worked out every
-- ROOMS_SECONDS, the player's room every UPDATE_SECONDS; Lighting is written
-- only while the light changes. One SurfaceLight and five parts at most.
-- MicroProfiler label "CinemaLight".

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local CinemaLight = require(Logic:WaitForChild("CinemaLight"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))

local PLOT_TAG = "Plot"
local SCREEN_TAG = "CinemaScreen"
local PICTURE_NAME = "Screen" -- a screen's picture part (docs/06-BUILD-ITEMS.md)
local COLOR_NAME = "IslandColor" -- the island's colour correction (IslandGreybox)
local RENDER_NAME = "CinemaLight"
local PROFILE_LABEL = "CinemaLight" -- MicroProfiler (docs/15-PERFORMANCE.md)
local UPDATE_SECONDS = 0.2 -- how often the player's room is looked for
local ROOMS_SECONDS = 2 -- how long a plot's rooms are kept before they are worked out again
local BASE_SECONDS = 1 -- how often the light as the server set it is read again, lights up
local BELOW_FLOOR = 2 -- studs under a room's floor the player and the camera still count as in it
local WALL_EDGE = 1 -- studs outside the room's box a wall still counts as its own (the box ends at walls)
-- Studs: the ceiling is at least this far over the top floor of its room, as
-- high as the starter's. A balcony often has no walls of its own, and the
-- camera hangs above a player standing there too.
local MIN_ROOM = 14.5
local LEVEL = BuildCatalog.settings.levelHeight
local CELL = BuildCatalog.settings.cellSize

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

type Room = {
	screen: Instance, -- the screen's model: its ShowEpoch
	picture: BasePart,
	frame: CinemaLight.Screen,
	box: CinemaLight.Box,
	cover: CinemaLight.Box, -- what its ceiling covers
	floorY: number, -- the screen's floor
	roofY: number, -- the ceiling's underside
}

type PlotRooms = { rooms: { Room }, at: number }

local CinemaLightController = {}

local look = CinemaLight.active()
local roomsByPlot: { [Instance]: PlotRooms } = {}
local current: Room? = nil -- the room the player is in
local filmOn = false -- its film is on
local shown: Room? = nil -- the room whose ceiling and film light are out
local ceiling: { BasePart } = {}
local filmLight: SurfaceLight? = nil
local down = 0 -- 0 lights up .. 1 all the way down
local work = 0 -- 0 the look .. 1 the work light
local base: CinemaLight.Mix? = nil -- the light as the server set it
local written = false -- Lighting holds a mix of ours, not the base
local lastDown, lastWork = -1, -1
local sinceUpdate, sinceBase = math.huge, math.huge

-- COLOURS -----------------------------------------------------------------------

local function rgbOf(color: Color3): CinemaLight.RGB
	return { color.R * 255, color.G * 255, color.B * 255 }
end

local function colorOf(rgb: CinemaLight.RGB): Color3
	return Color3.new(
		math.clamp(rgb[1] / 255, 0, 1),
		math.clamp(rgb[2] / 255, 0, 1),
		math.clamp(rgb[3] / 255, 0, 1)
	)
end

-- THE LIGHT -----------------------------------------------------------------------

local function colorCorrection(): ColorCorrectionEffect?
	local found = Lighting:FindFirstChild(COLOR_NAME)
	return if found and found:IsA("ColorCorrectionEffect") then found else nil
end

-- The light as it is now (the server's, while no mix of ours is on).
local function readBase(): CinemaLight.Mix
	local fallback = look.mix
	local color = colorCorrection()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	return {
		brightness = Lighting.Brightness,
		ambient = rgbOf(Lighting.Ambient),
		outdoorAmbient = rgbOf(Lighting.OutdoorAmbient),
		colorShiftTop = rgbOf(Lighting.ColorShift_Top),
		exposure = Lighting.ExposureCompensation,
		diffuseScale = Lighting.EnvironmentDiffuseScale,
		specularScale = Lighting.EnvironmentSpecularScale,
		tint = if color then rgbOf(color.TintColor) else fallback.tint,
		saturation = if color then color.Saturation else fallback.saturation,
		contrast = if color then color.Contrast else fallback.contrast,
		atmosphereColor = if atmosphere then rgbOf(atmosphere.Color) else fallback.atmosphereColor,
		haze = if atmosphere then atmosphere.Haze else fallback.haze,
		glare = if atmosphere then atmosphere.Glare else fallback.glare,
	}
end

local function write(mix: CinemaLight.Mix)
	Lighting.Brightness = mix.brightness
	Lighting.Ambient = colorOf(mix.ambient)
	Lighting.OutdoorAmbient = colorOf(mix.outdoorAmbient)
	Lighting.ColorShift_Top = colorOf(mix.colorShiftTop)
	Lighting.ExposureCompensation = mix.exposure
	Lighting.EnvironmentDiffuseScale = mix.diffuseScale
	Lighting.EnvironmentSpecularScale = mix.specularScale
	local color = colorCorrection()
	if color then
		color.TintColor = colorOf(mix.tint)
		color.Saturation = mix.saturation
		color.Contrast = mix.contrast
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = colorOf(mix.atmosphereColor)
		atmosphere.Haze = mix.haze
		atmosphere.Glare = mix.glare
	end
end

-- THE ROOMS -----------------------------------------------------------------------

local function plotBase(plot: Instance): BasePart?
	if not plot:IsA("Model") then
		return nil
	end
	local candidate = plot.PrimaryPart or plot:FindFirstChild("Base")
	return if candidate and candidate:IsA("BasePart") then candidate else nil
end

local function levelOf(item: Instance): number
	local level = item:GetAttribute("Level") -- nil on the ground (D-037)
	return if type(level) == "number" then level else 0
end

local function defOf(item: Instance): BuildCatalog.ItemDef?
	local id = item:GetAttribute("ItemId")
	return if type(id) == "string" then BuildCatalog.byId[id] else nil
end

-- The screens of `plot`, its seats and its walls, worked out into rooms.
local function roomsOf(plot: Instance, basePart: BasePart): { Room }
	local floor0 = basePart.Position.Y + basePart.Size.Y / 2 -- the ground floor's top (Build: onFloor)
	local screens: { { model: Instance, picture: BasePart, frame: CinemaLight.Screen } } = {}
	for _, model in CollectionService:GetTagged(SCREEN_TAG) do
		if model:IsDescendantOf(plot) then
			local picture = model:FindFirstChild(PICTURE_NAME, true)
			if picture and picture:IsA("BasePart") then
				local facing = picture.CFrame.LookVector
				local flat = Vector3.new(facing.X, 0, facing.Z)
				if flat.Magnitude > 0.5 then
					flat = flat.Unit
					table.insert(screens, {
						model = model,
						picture = picture,
						frame = {
							x = picture.Position.X,
							z = picture.Position.Z,
							dx = flat.X,
							dz = flat.Z,
							halfWidth = picture.Size.X / 2,
							level = levelOf(model),
						},
					})
				end
			end
		end
	end
	if #screens == 0 then
		return {}
	end
	local seats: { CinemaLight.Seat } = {}
	local walls: { CinemaLight.Wall } = {}
	local tops: { number } = {} -- each wall's top, as `walls`
	local layout = plot:FindFirstChild("Layout")
	if layout then
		for _, item in layout:GetChildren() do
			local def = defOf(item)
			if def and item:IsA("Model") then
				-- The model's pivot is its footprint's middle, turned as the item
				-- is: its seats face its LookVector, its width runs along its
				-- RightVector (Build: itemCFrame).
				local pivot = item:GetPivot()
				local spot = pivot.Position
				if def.category == "Seating" then
					local facing = pivot.LookVector
					table.insert(seats, {
						x = spot.X,
						z = spot.Z,
						level = levelOf(item),
						dx = facing.X,
						dz = facing.Z,
						half = def.width * CELL / 2,
					})
				elseif def.category == "Walls" then
					local along = if def.width >= def.depth then pivot.RightVector else pivot.LookVector
					table.insert(walls, {
						x = spot.X,
						z = spot.Z,
						dx = along.X,
						dz = along.Z,
						half = math.max(def.width, def.depth) * CELL / 2,
						level = levelOf(item),
					})
					local frame, size = item:GetBoundingBox()
					table.insert(tops, frame.Position.Y + size.Y / 2)
				end
			end
		end
	end
	local frames: { CinemaLight.Screen } = {}
	for _, screen in screens do
		table.insert(frames, screen.frame)
	end
	local boxes = CinemaLight.rooms(frames, seats, walls)
	local rooms: { Room } = {}
	for index, screen in screens do
		local box = boxes[index]
		if box then
			local frame = screen.frame
			local floorY = floor0 + frame.level * LEVEL
			local topFloor = floor0 + box.top * LEVEL
			local highest = screen.picture.Position.Y + screen.picture.Size.Y / 2
			local model = screen.model
			if model:IsA("Model") then
				local middle, size = model:GetBoundingBox()
				highest = math.max(highest, middle.Position.Y + size.Y / 2)
			end
			for wallIndex, wall in walls do
				if wall.level >= frame.level and wall.level <= box.top then
					local s, a = CinemaLight.toScreen(frame, wall.x, wall.z)
					if CinemaLight.inside(box, s, a, WALL_EDGE) then
						highest = math.max(highest, tops[wallIndex])
					end
				end
			end
			local roofY = math.clamp(
				highest + CinemaLight.CEILING.overWalls,
				topFloor + MIN_ROOM,
				topFloor + LEVEL - CinemaLight.CEILING.thickness
			)
			table.insert(rooms, {
				screen = screen.model,
				picture = screen.picture,
				frame = frame,
				box = box,
				cover = CinemaLight.cover(box),
				floorY = floorY,
				roofY = roofY,
			})
		end
	end
	return rooms
end

local function plotRooms(plot: Instance, basePart: BasePart, now: number): { Room }
	local known = roomsByPlot[plot]
	if known and now - known.at < ROOMS_SECONDS then
		return known.rooms
	end
	local rooms = roomsOf(plot, basePart)
	roomsByPlot[plot] = { rooms = rooms, at = now }
	return rooms
end

-- Where the player is: their character, or the camera at `eye` while they
-- have none.
local function standing(eye: Vector3): Vector3
	local player = Players.LocalPlayer
	local character = player and player.Character
	local root = character and character.PrimaryPart
	return if root then root.Position else eye
end

-- The room somebody at `at` is in, or nil (off a plot, on the street by its
-- side say, nobody is in a room).
local function roomAt(at: Vector3, now: number): Room?
	for _, plot in CollectionService:GetTagged(PLOT_TAG) do
		local basePart = plotBase(plot)
		if basePart then
			local onBase = basePart.CFrame:PointToObjectSpace(at)
			local overX = math.abs(onBase.X) <= basePart.Size.X / 2
			if overX and math.abs(onBase.Z) <= basePart.Size.Z / 2 then
				for _, room in plotRooms(plot, basePart, now) do
					if
						room.picture.Parent ~= nil
						and at.Y >= room.floorY - BELOW_FLOOR
						and at.Y <= room.roofY
					then
						local s, a = CinemaLight.toScreen(room.frame, at.X, at.Z)
						if CinemaLight.inside(room.box, s, a) then
							return room
						end
					end
				end
			end
		end
	end
	return nil
end

-- Whether the camera at `eye` is under `room`'s ceiling (or would be).
local function isUnder(room: Room, eye: Vector3, dark: boolean): boolean
	if eye.Y < room.floorY - BELOW_FLOOR then
		return false
	end
	local s, a = CinemaLight.toScreen(room.frame, eye.X, eye.Z)
	return CinemaLight.under(room.cover, s, a, room.roofY - eye.Y, dark)
end

local function isFilmOn(room: Room): boolean
	local epoch = room.screen:GetAttribute("ShowEpoch")
	if type(epoch) ~= "number" then
		return false
	end
	local on = Showtimes.signAt(PARAMS, epoch, Workspace:GetServerTimeNow())
	return on
end

-- THE CEILING AND THE FILM'S LIGHT ---------------------------------------------------

-- Rooms are worked out again every ROOMS_SECONDS as new tables: a room is
-- known by its screen.
local function sameScreen(a: Room?, b: Room?): boolean
	return a ~= nil and b ~= nil and a.screen == b.screen
end

local function sameShape(a: Room, b: Room): boolean
	local x, y = a.box, b.box
	local moved = math.max(
		math.abs(x.left - y.left),
		math.abs(x.right - y.right),
		math.abs(x.back - y.back),
		math.abs(x.front - y.front),
		math.abs(a.roofY - b.roofY),
		math.abs(a.floorY - b.floorY)
	)
	return moved < 0.05
end

local function clearShown()
	for _, part in ceiling do
		part:Destroy()
	end
	table.clear(ceiling)
	if filmLight then
		filmLight:Destroy()
		filmLight = nil
	end
	shown = nil
end

local function slab(name: string, size: Vector3, frame: CFrame)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- the camera and build mode's aim look through it
	part.CanTouch = false
	part.CastShadow = true -- what makes the room dark
	part.Material = Enum.Material.SmoothPlastic
	part.Color = colorOf(CinemaLight.CEILING.color)
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = Workspace
	table.insert(ceiling, part)
end

local function show(room: Room)
	clearShown()
	shown = room
	local f, box = room.frame, room.cover
	local right = Vector3.new(-f.dz, 0, f.dx)
	local ahead = Vector3.new(f.dx, 0, f.dz)
	local turn = CFrame.fromMatrix(Vector3.zero, right, Vector3.yAxis, -ahead)
	local origin = Vector3.new(f.x, 0, f.z)
	local function at(s: number, y: number, a: number): CFrame
		return CFrame.new(origin + right * s + ahead * a + Vector3.new(0, y, 0)) * turn
	end
	local spec = CinemaLight.CEILING
	local width, depth = box.right - box.left, box.front - box.back
	local midS, midA = (box.left + box.right) / 2, (box.back + box.front) / 2
	slab(
		"CinemaCeiling",
		Vector3.new(width, spec.thickness, depth),
		at(midS, room.roofY + spec.thickness / 2, midA)
	)
	local skirt = room.roofY - (room.floorY + spec.skirtDownTo)
	if skirt > 0.5 then
		local y = room.roofY - skirt / 2
		slab("CinemaSkirt", Vector3.new(width, skirt, 0.6), at(midS, y, box.back))
		slab("CinemaSkirt", Vector3.new(width, skirt, 0.6), at(midS, y, box.front))
		slab("CinemaSkirt", Vector3.new(0.6, skirt, depth), at(box.left, y, midA))
		slab("CinemaSkirt", Vector3.new(0.6, skirt, depth), at(box.right, y, midA))
	end
	local spot = CinemaLight.SCREEN_LIGHT
	local light = Instance.new("SurfaceLight")
	light.Name = "CinemaFilmLight"
	light.Face = Enum.NormalId.Front
	light.Range = CinemaLight.filmRange(room.box)
	light.Angle = spot.angle
	light.Color = colorOf(spot.color)
	light.Brightness = 0
	light.Shadows = false
	light.Parent = room.picture
	filmLight = light
end

-- Fades the ceiling in with the lights going down; hides it at once when
-- the camera isn't under it (from above it would be a lid).
local function fadeShown(under: boolean)
	local seen = if under then 1 - down else 1
	for _, part in ceiling do
		part.Transparency = seen
	end
	if filmLight then
		filmLight.Brightness = CinemaLight.SCREEN_LIGHT.brightness * down
	end
end

-- EACH FRAME ------------------------------------------------------------------------

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	debug.profilebegin(PROFILE_LABEL)
	local eye = camera.CFrame.Position
	sinceUpdate += dt
	if sinceUpdate >= UPDATE_SECONDS then
		sinceUpdate = 0
		current = roomAt(standing(eye), os.clock())
		filmOn = if current then isFilmOn(current) else false
	end
	local building = BuildController.isOpen()
	local room = current
	local under = room ~= nil and filmOn and isUnder(room, eye, down > 0)
	local wantDown = CinemaLight.wantsDown(look, filmOn, room ~= nil, under, building)
	if wantDown and room then
		local other = shown ~= nil and not sameScreen(shown, room)
		if other and down > 0 then
			wantDown = false -- another room: the lights come up here first
		elseif shown == nil or other or not sameShape(shown :: Room, room) then
			show(room) -- a new room, or its seats or walls moved: a new ceiling
		end
	end
	local seconds = CinemaLight.SECONDS
	down = CinemaLight.approach(
		down,
		if wantDown then 1 else 0,
		dt,
		if wantDown then seconds.down else seconds.up
	)
	work = CinemaLight.approach(work, if building and look.work then 1 else 0, dt, seconds.work)
	if shown then
		if down <= 0 and not wantDown then
			clearShown()
		else
			fadeShown(isUnder(shown, eye, true))
		end
	end

	if down <= 0 and work <= 0 then
		if written and base then
			write(base) -- back to the server's light
			written = false
		end
		sinceBase += dt
		if base == nil or sinceBase >= BASE_SECONDS then
			sinceBase = 0
			base = readBase()
		end
		lastDown, lastWork = 0, 0
	elseif base and (math.abs(down - lastDown) > 1e-3 or math.abs(work - lastWork) > 1e-3) then
		write(CinemaLight.mix(base, look.work, work, down))
		written = true
		lastDown, lastWork = down, work
	end
	debug.profileend()
end

-- How far down the lights are for this player: 0 up .. 1 all the way down
-- (ProjectorController's beams go down with them).
function CinemaLightController.lightsDown(): number
	return down
end

-- Whether this player is in a screen's room while its film is on, wherever
-- the camera is (GoalController folds the NEXT GOAL chip then, D-098).
-- Never with the "classic" look, which has no lights down.
function CinemaLightController.isWatching(): boolean
	return current ~= nil and filmOn
end

function CinemaLightController.init() end

function CinemaLightController.start()
	if not look.lightsDown and look.work == nil then
		return -- the classic look: nothing to do
	end
	base = readBase()
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 5, step)
end

return CinemaLightController
