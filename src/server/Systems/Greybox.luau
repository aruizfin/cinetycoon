--!strict
-- Greybox: when the place has no plots yet, build simple placeholder plots
-- so a fresh Baseplate is playable the moment the code is synced.
-- Once the builder places real Models tagged "Plot", this does nothing.
-- The plot below is also the reference for docs/04-BUILDING-A-PLOT.md.
-- [MVP] Delete this system when the real cinema plots exist.
--
-- A plot is only the ground's reference part, the sign and three markers.
-- Everything inside the cinema (counters, screen, seats, walls) is placed in
-- build mode (Build), starting with the starter cinema (BuildCatalog).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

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

-- Builds one plot centred on `origin`. Layout in local studs; -Z is the front
-- (the street). The plot is Config.Land.cols x rows tiles; the markers sit on
-- the START tiles (x -32..32, z -64..0) so they are on land the player owns.
-- The Land system lays the tiles on top of "Base"; Build draws the cinema.
--   The owner spawns at z = -58 facing the cinema; guests come in on the
--   left (x = -30) and leave on the right (x = 30). Nothing may be built
--   within a cell of those three spots (BuildCatalog.settings.clearMarkers).
local function buildPlot(plotsFolder: Folder, index: number, origin: Vector3)
	local plot = Instance.new("Model")
	plot.Name = `Plot{index}`
	plot:SetAttribute("PlotIndex", index)

	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(origin + Vector3.new(x, y, z))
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

	-- Faces the street so people walking past can read whose cinema it is.
	local sign = part(plot, "Sign", Vector3.new(30, 6, 1), at(0, 9, -63), Color3.fromRGB(20, 20, 30), true)
	textOn(sign, Enum.NormalId.Front, "Free plot", Color3.fromRGB(255, 220, 120))

	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = plot

	-- The owner faces the cinema (+Z) when they spawn.
	marker(markers, "OwnerSpawn", at(0, 0.2, -58) * CFrame.Angles(0, math.pi, 0))
	marker(markers, "GuestEntrance", at(-30, 0.2, -20))
	marker(markers, "GuestExit", at(30, 0.2, -20))

	plot:AddTag("Plot")
	plot.Parent = plotsFolder
end

function Greybox.init() end

function Greybox.start()
	if #CollectionService:GetTagged("Plot") > 0 then
		return -- real plots exist
	end
	local plotsFolder = workspace:FindFirstChild("Plots")
	if plotsFolder == nil or not plotsFolder:IsA("Folder") then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "Plots"
		newFolder.Parent = workspace
		plotsFolder = newFolder
	end
	local count = Config.PLOT_COUNT
	for index = 1, count do
		local x = (index - (count + 1) / 2) * Config.PLOT_SPACING
		buildPlot(plotsFolder :: Folder, index, Vector3.new(x, 0, 0))
	end
end

return Greybox
