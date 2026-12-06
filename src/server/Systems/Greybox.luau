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
local IslandLayout = require(Logic:WaitForChild("IslandLayout"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))

local IslandGreybox = require(script.Parent:WaitForChild("IslandGreybox"))

local Greybox = {}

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

-- Invisible point that code reads by name (owner spawn, guest entrance and exit).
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
	label.Font = Enum.Font.FredokaOne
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

-- Builds one plot centred on `centre`, a CFrame whose -Z points at the
-- street. Layout in plot-local studs; the plot is Config.Land.cols x rows
-- tiles. The markers sit on the START tiles, so they are on land the player
-- owns, at the same spots as before the island (4 x 4 plot: spawn at
-- z = -58 facing the cinema, guests in at x = -30 and out at x = 30, both
-- at z = -20). Nothing may be built within a cell of those three spots
-- (BuildCatalog.settings.clearMarkers). The Land system lays the tiles on
-- top of "Base"; Build draws the cinema.
local function buildPlot(parent: Instance, index: number, centre: CFrame)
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
	local base =
		part(plot, "Base", Vector3.new(width, 0.2, depth), at(0, 0.1, 0), Color3.fromRGB(91, 93, 105), false)
	base.Transparency = 1
	base.CanQuery = false
	base.CanTouch = false
	plot.PrimaryPart = base

	local left, right, front = startArea()
	local middle = (left + right) / 2

	-- Faces the street so people walking past can read whose cinema it is.
	local sign =
		part(plot, "Sign", Vector3.new(30, 6, 1), at(middle, 9, front + 1), Color3.fromRGB(20, 20, 30), true)
	textOn(sign, Enum.NormalId.Front, "Free plot", Color3.fromRGB(255, 220, 120))

	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = plot

	-- The owner faces the cinema (+Z) when they spawn.
	marker(markers, "OwnerSpawn", at(middle, 0.2, front + 6) * CFrame.Angles(0, math.pi, 0))
	marker(markers, "GuestEntrance", at(left + 2, 0.2, front + 44))
	marker(markers, "GuestExit", at(right - 2, 0.2, front + 44))

	plot:AddTag("Plot")
	plot.Parent = parent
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
	for _, lot in IslandLayout.lots(params) do
		local centre = IslandLayout.plotCentre(lot, depth)
		buildPlot(plots, lot.index, CFrame.new(centre.x, 0, centre.z) * CFrame.Angles(0, lot.yaw, 0))
	end
	IslandGreybox.build(map, params, tidy)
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
