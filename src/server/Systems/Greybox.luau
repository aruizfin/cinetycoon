--!strict
-- Greybox: when the place has no plots yet, build simple placeholder cinemas
-- so a fresh Baseplate is playable the moment the code is synced.
-- Once the builder places real Models tagged "Plot", this does nothing.
-- The layout below is also the reference for docs/04-BUILDING-A-PLOT.md.
-- [MVP] Delete this system when the real cinema plots exist.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local LINE_LANE_LENGTH = 8 -- markers per lane of a line
local LINE_MARKERS = 16 -- two lanes; past the last one the line keeps going
local SEAT_COLUMNS = 5
local SEAT_ROWS = 2 -- the starter cinema has 10 seats (D-017); more come with build mode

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

-- Invisible point that code reads by name (spawn, line spots, seats...).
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
-- (the street). The plot is Config.Land.cols x rows tiles; everything below
-- sits on the START tiles (x -32..32, z -64..0) so it is on land the player
-- owns. The Land system lays the tiles themselves on top of "Base".
--   owner stands at z = -58 behind the counters (z = -52), the lines run from
--   the counters toward the seats (z = -16, -10), the screen is at z = -2.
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

	local ticket = part(
		plot,
		"TicketCounter",
		Vector3.new(8, 4, 3),
		at(-14, 2.2, -52),
		Color3.fromRGB(200, 60, 60),
		true
	)
	ticket:AddTag("TicketCounter")
	local snack =
		part(plot, "SnackCounter", Vector3.new(8, 4, 3), at(14, 2.2, -52), Color3.fromRGB(240, 200, 60), true)
	snack:AddTag("SnackCounter")

	-- Faces the street so people walking past can read whose cinema it is.
	local sign = part(plot, "Sign", Vector3.new(30, 6, 1), at(0, 9, -63), Color3.fromRGB(20, 20, 30), true)
	textOn(sign, Enum.NormalId.Front, "Free plot", Color3.fromRGB(255, 220, 120))

	local screen =
		part(plot, "Screen", Vector3.new(40, 12, 1), at(0, 8, -2), Color3.fromRGB(15, 15, 20), true)
	textOn(screen, Enum.NormalId.Front, "NOW SHOWING: Popcorn Planet 3", Color3.fromRGB(240, 240, 255))

	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = plot

	marker(markers, "OwnerSpawn", at(0, 0.2, -58) * CFrame.Angles(0, math.pi, 0)) -- owner faces the counters
	marker(markers, "GuestEntrance", at(-30, 0.2, -20))
	marker(markers, "GuestExit", at(30, 0.2, -20))
	-- Each line snakes: up from its counter toward the seats, then back down a
	-- second lane, so a long line stays on the start tiles.
	for i = 1, LINE_MARKERS do
		local lane = if i <= LINE_LANE_LENGTH then 0 else 1
		local step = if lane == 0 then i - 1 else LINE_MARKERS - i
		local z = -47 + step * 3.5
		marker(markers, `TicketLine{i}`, at(-14 - lane * 7, 0.2, z))
		marker(markers, `SnackLine{i}`, at(14 + lane * 7, 0.2, z))
	end

	-- Seats face the screen (+Z). Markers sit on top of each seat block.
	local seatIndex = 0
	for row = 1, SEAT_ROWS do
		for column = 1, SEAT_COLUMNS do
			seatIndex += 1
			local x = (column - (SEAT_COLUMNS + 1) / 2) * 6
			local z = -16 + (row - 1) * 6
			part(
				plot,
				`SeatBlock{seatIndex}`,
				Vector3.new(2.5, 1.5, 2.5),
				at(x, 0.95, z),
				Color3.fromRGB(150, 30, 40),
				false
			)
			marker(markers, `Seat{seatIndex}`, at(x, 1.7, z) * CFrame.Angles(0, math.pi, 0))
		end
	end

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
