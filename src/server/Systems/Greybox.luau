--!strict
-- Greybox: when the place has no plots yet, build the greybox island map
-- (D-034, docs/13-CITY-ISLAND-MAP.md) so a fresh Baseplate is playable the
-- moment the code is synced: Config.PLOT_COUNT cinema plots on their lots
-- around a plaza, with roads, a town, a beach and the sea (IslandGreybox).
-- Once the builders place real Models tagged "Plot", this does nothing.
-- The plot below is also the reference for docs/04-BUILDING-A-PLOT.md.
-- [MVP] Delete this system when the real map exists.
--
-- A plot is only the ground's reference part, the sign and three markers.
-- Everything inside the cinema (counters, screen, seats, walls) is placed in
-- build mode (Build), starting with the starter cinema (BuildCatalog).
--
-- To start the real map from the greybox, run this once in Studio's command
-- bar in Edit mode, then decorate and save (docs/04-BUILDING-A-PLOT.md):
--   require(game.ServerScriptService.Server.Systems.Greybox).buildIsland(workspace, false)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local IslandLayout = require(Logic:WaitForChild("IslandLayout"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))

local IslandGreybox = require(script.Parent:WaitForChild("IslandGreybox"))

local Greybox = {}

-- Studs: the plot's base, as thick as a land tile (Land), lying on the
-- island's grass (IslandGreybox's LAND, 0); its top is the ground floor.
local PLOT_FLOOR_THICKNESS = BuildCatalog.settings.groundThickness

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	collide: boolean
): Part
	local newPart = Instance.new("Part")
	newPart.Name = name
	newPart.Anchored = true
	newPart.CanCollide = collide
	newPart.Size = size
	newPart.CFrame = cframe
	newPart.Color = color
	newPart.Material = Enum.Material.SmoothPlastic
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	newPart.Parent = parent
	return newPart
end

-- Invisible point that code reads by name (owner spawn, guest entrance and
-- exit, the street's ways in and out).
local function marker(folder: Folder, name: string, cframe: CFrame)
	local newMarker = Instance.new("Part")
	newMarker.Name = name
	newMarker.Anchored = true
	newMarker.CanCollide = false
	newMarker.CanQuery = false
	newMarker.CanTouch = false
	newMarker.Transparency = 1
	newMarker.Size = Vector3.new(1, 1, 1)
	newMarker.CFrame = cframe
	newMarker.Parent = folder
end

local function textOn(target: BasePart, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.FontFace = Fonts.sign
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	return label
end

-- The start tiles' rectangle in plot-local studs: left, right and front edge.
-- Row 1 is the street side, so the start tiles' front is the plot's front.
local function startArea(): (number, number, number)
	local land = Config.Land
	local left, right, front = math.huge, -math.huge, math.huge
	for _, tile in land.startTiles do
		local x, z = LandGrid.tileCenter(land, tile.col, tile.row)
		left = math.min(left, x - land.tileSize / 2)
		right = math.max(right, x + land.tileSize / 2)
		front = math.min(front, z - land.tileSize / 2)
	end
	return left, right, front
end

-- The street's ways in and out (IslandLayout.guestWalks, in the lot's
-- frame) as markers: a folder per way, holding parts "1", "2", ... in the
-- order guests walk them, on the sidewalk's top (docs/04-BUILDING-A-PLOT.md).
local function streetWays(
	markers: Folder,
	name: string,
	ways: { { IslandLayout.Point } },
	at: (number, number, number) -> CFrame,
	front: number,
	top: number
)
	local folder = Instance.new("Folder")
	folder.Name = name
	for index, way in ways do
		local path = Instance.new("Folder")
		path.Name = `Way{index}`
		for step, point in way do
			marker(path, tostring(step), at(point.x, top, front + point.z))
		end
		path.Parent = folder
	end
	folder.Parent = markers
end

-- Builds one plot centred on `centre`, a CFrame whose -Z points at the
-- street. Layout in plot-local studs; the plot is Config.Land.cols x rows
-- tiles. The markers sit on the START tiles, so they are on land the player
-- owns (4 x 4 plot: spawn at z = -58 facing the cinema; guests in at
-- x = -30 and out at x = 30, on the front row of cells, z = -63, where they
-- step on and off the plot from the street, docs/20-GUEST-ARRIVALS.md).
-- Nothing may be built within a cell of the spawn
-- (BuildCatalog.settings.clearMarkers). Since D-049 the guests' two are
-- where the street's ways were made to end and start: Build.doors moves
-- them, and aims the ways, to the way into the cinema the player built.
-- The Land system lays the tiles on top of "Base"; Build draws the cinema.
local function buildPlot(parent: Instance, index: number, centre: CFrame, p: IslandLayout.Params): BasePart
	local plot = Instance.new("Model")
	plot.Name = `Plot{index}`
	plot:SetAttribute("PlotIndex", index)

	local function at(x: number, y: number, z: number): CFrame
		return centre * CFrame.new(x, y, z)
	end

	-- Invisible reference part: its centre and rotation define the plot's
	-- local space (docs/04-BUILDING-A-PLOT.md). The ground is the land tiles.
	local width = Config.Land.cols * Config.Land.tileSize
	local depth = Config.Land.rows * Config.Land.tileSize
	local base = part(
		plot,
		"Base",
		Vector3.new(width, PLOT_FLOOR_THICKNESS, depth),
		at(0, PLOT_FLOOR_THICKNESS / 2, 0),
		Color3.fromRGB(91, 93, 105),
		false
	)
	base.Transparency = 1
	base.CanQuery = false
	base.CanTouch = false
	plot.PrimaryPart = base

	local left, right, front = startArea()
	local middle = (left + right) / 2

	-- Whose cinema it is, on a marquee pylon at the lot's front corner: on
	-- the sidewalk, so it is never in front of the cinema or on land the
	-- plot may grow into (the lot is the biggest a plot gets, D-034). It
	-- faces the plaza; the back says the same to the lot. Plots.setSign
	-- writes every label in "Sign".
	local signSpot = IslandLayout.signSpot(p)
	local signX = signSpot.x
	local signZ = -depth / 2 + signSpot.z
	local curb = 0.45 -- the sidewalk's top (IslandGreybox's CURB)
	local pole = 15
	local dark = Color3.fromRGB(30, 14, 46)
	local gold = Color3.fromRGB(255, 214, 120)
	local foot = part(plot, "SignFoot", Vector3.new(3.4, 1.2, 3.4), at(signX, curb + 0.6, signZ), dark, true)
	local stand =
		part(plot, "SignPole", Vector3.new(1.4, pole, 1.4), at(signX, curb + pole / 2, signZ), dark, true)
	local sign = part(
		plot,
		"Sign",
		Vector3.new(20, 7, 1.2),
		at(signX, curb + pole + 3.5, signZ),
		Color3.fromRGB(150, 28, 44),
		true
	)
	sign.Material = Enum.Material.Fabric
	for _, y in { -3.75, 3.75 } do
		local bulbs = part(
			plot,
			"SignBulbs",
			Vector3.new(20.6, 0.6, 1.5),
			at(signX, curb + pole + 3.5 + y, signZ),
			gold,
			false
		)
		bulbs.Material = Enum.Material.Neon
		bulbs.CanQuery = false
	end
	for _, piece in { foot, stand } do
		piece.CanQuery = false
	end
	textOn(sign, Enum.NormalId.Front, "Free plot", gold)
	textOn(sign, Enum.NormalId.Back, "Free plot", gold)

	-- The cinema's stars (D-082) stand on the sign, on a board of their own
	-- that Plots.setStars shows from the first star on.
	local stars =
		part(plot, "SignStars", Vector3.new(13, 2.8, 1), at(signX, curb + pole + 8.95, signZ), dark, false)
	stars.Transparency = 1
	stars.CanQuery = false
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local label = textOn(stars, face, "", gold)
		label.Size = UDim2.fromScale(0.94, 0.86)
		label.Position = UDim2.fromScale(0.03, 0.07)
		local gui = label.Parent :: SurfaceGui
		gui.LightInfluence = 0 -- as bright in the evening as by day
		gui.Enabled = false
	end

	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = plot

	-- The owner faces the cinema (+Z) when they spawn.
	marker(markers, "OwnerSpawn", at(middle, 0.2, front + 6) * CFrame.Angles(0, math.pi, 0))
	-- Guests step onto the plot from the sidewalk at its front-left and off
	-- it at its front-right (the starter cinema's ticket booth is on the
	-- left, its snack bar on the right), walking the street's ways in and
	-- out to get there and away; once the player builds, in front of the
	-- way into their cinema instead (Build.doors, D-049).
	local entranceX, exitX = left + 2, right - 2
	marker(markers, "GuestEntrance", at(entranceX, 0.2, front + 1))
	marker(markers, "GuestExit", at(exitX, 0.2, front + 1))
	local walks = IslandLayout.guestWalks(p, entranceX, exitX, IslandLayout.defaultWalks())
	streetWays(markers, "StreetIn", walks.ins, at, -depth / 2, curb)
	streetWays(markers, "StreetOut", walks.outs, at, -depth / 2, curb)

	plot:AddTag("Plot")
	plot.Parent = parent
	return base
end

-- The island's numbers: IslandLayout's, with this server's plot count.
function Greybox.islandParams(): IslandLayout.Params
	local params = IslandLayout.defaults()
	params.plotCount = Config.PLOT_COUNT
	return params
end

-- Builds the whole greybox island into parent > Map: the plots first, each
-- on its lot facing the plaza (so Plots finds them all at once), then the
-- scenery and the sea. `tidy` removes the template Baseplate and moves the
-- spawn to the plaza: yes at runtime; in Edit, do those two by hand.
function Greybox.buildIsland(parent: Instance, tidy: boolean): Folder
	local started = os.clock()
	local params = Greybox.islandParams()
	local map = Instance.new("Folder")
	map.Name = "Map"
	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = map
	map.Parent = parent

	local depth = Config.Land.rows * Config.Land.tileSize
	local floorTops: { CFrame } = {} -- each plot's ground floor: its base's top
	for _, lot in IslandLayout.lots(params) do
		local centre = IslandLayout.plotCentre(lot, depth)
		local base = buildPlot(
			plots,
			lot.index,
			CFrame.new(centre.x, 0, centre.z) * CFrame.Angles(0, lot.yaw, 0),
			params
		)
		table.insert(floorTops, base.CFrame * CFrame.new(0, base.Size.Y / 2, 0))
	end
	-- With the basement open, a pit is dug under every plot (slice F4). The
	-- base lies on the island's grass, so the grass is its thickness down.
	local settings = BuildCatalog.settings
	local basements: IslandGreybox.Basements? = if settings.bottomLevel < 0
		then {
			plots = floorTops,
			sizes = {
				width = Config.Land.cols * Config.Land.tileSize,
				depth = depth,
				tileSize = Config.Land.tileSize,
				levelHeight = settings.levelHeight,
				slabThickness = settings.slabThickness,
				tileThickness = PLOT_FLOOR_THICKNESS,
				islandTop = -PLOT_FLOOR_THICKNESS,
			},
		}
		else nil
	IslandGreybox.build(map, params, tidy, basements)
	local parts = 0
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("BasePart") then
			parts += 1
		end
	end
	print(`[Greybox] built the island in {string.format("%.2f", os.clock() - started)} s: {parts} parts`)
	return map
end

function Greybox.init() end

function Greybox.start()
	if #CollectionService:GetTagged("Plot") > 0 then
		return -- real plots exist
	end
	Greybox.buildIsland(workspace, true)
end

return Greybox
