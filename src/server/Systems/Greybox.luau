--!strict
-- Greybox: when the place has no plots yet, build simple placeholder cinemas
-- so a fresh Baseplate is playable the moment the code is synced.
-- Once the builder places real Models tagged "Plot", this does nothing.
-- The layout below is also the reference for docs/04-BUILDING-A-PLOT.md.
-- [MVP] Delete this system when the real cinema plots exist.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TICKET_LINE_MARKERS = 12
local SNACK_LINE_MARKERS = 8
local SEAT_COLUMNS = 5
local SEAT_ROWS = 4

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

-- Builds one plot centred on `origin`. Layout (local studs, -Z is the front):
--   counters at z = -30, the owner stands behind them at z = -38,
--   the ticket line runs from the counter toward +Z, seats face a screen at z = +48.
local function buildPlot(plotsFolder: Folder, index: number, origin: Vector3)
	local plot = Instance.new("Model")
	plot.Name = `Plot{index}`
	plot:SetAttribute("PlotIndex", index)

	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(origin + Vector3.new(x, y, z))
	end

	local floor =
		part(plot, "Floor", Vector3.new(100, 0.2, 100), at(0, 0.1, 0), Color3.fromRGB(91, 93, 105), true)
	plot.PrimaryPart = floor

	local ticket = part(
		plot,
		"TicketCounter",
		Vector3.new(8, 4, 3),
		at(-20, 2.2, -30),
		Color3.fromRGB(200, 60, 60),
		true
	)
	ticket:AddTag("TicketCounter")
	local snack =
		part(plot, "SnackCounter", Vector3.new(8, 4, 3), at(20, 2.2, -30), Color3.fromRGB(240, 200, 60), true)
	snack:AddTag("SnackCounter")

	local sign = part(plot, "Sign", Vector3.new(30, 6, 1), at(0, 10, -48), Color3.fromRGB(20, 20, 30), true)
	textOn(sign, Enum.NormalId.Back, "Free plot", Color3.fromRGB(255, 220, 120))

	local screen =
		part(plot, "Screen", Vector3.new(40, 14, 1), at(0, 9, 48), Color3.fromRGB(15, 15, 20), true)
	textOn(screen, Enum.NormalId.Front, "NOW SHOWING: Popcorn Planet 3", Color3.fromRGB(240, 240, 255))

	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = plot

	local facingFront = CFrame.Angles(0, 0, 0) -- looks toward -Z (the counters)
	marker(markers, "OwnerSpawn", at(0, 0.2, -38) * CFrame.Angles(0, math.pi, 0)) -- owner faces the counters
	marker(markers, "GuestEntrance", at(-46, 0.2, 20))
	marker(markers, "GuestExit", at(46, 0.2, 20))
	for i = 1, TICKET_LINE_MARKERS do
		marker(markers, `TicketLine{i}`, at(-20, 0.2, -25 + (i - 1) * 3.5) * facingFront)
	end
	for i = 1, SNACK_LINE_MARKERS do
		marker(markers, `SnackLine{i}`, at(20, 0.2, -25 + (i - 1) * 3.5) * facingFront)
	end

	-- Seats face the screen (+Z). Markers sit on top of each seat block.
	local seatIndex = 0
	for row = 1, SEAT_ROWS do
		for column = 1, SEAT_COLUMNS do
			seatIndex += 1
			local x = (column - (SEAT_COLUMNS + 1) / 2) * 6
			local z = 20 + row * 5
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
