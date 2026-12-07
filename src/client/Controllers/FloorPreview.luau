--!strict
-- FloorPreview: what the floor tool is about to do (D-044,
-- docs/16-FLOORS.md), on your screen only: flat squares over the cells on
-- the floor you build on, in one colour per kind (the floor it lays, the
-- floor it takes up, the cells it can't change), with one label over them.
-- BuildController works out what to show (the same rules as the server,
-- BuildGrid) and the server decides what is laid.
--
-- The squares are kept and reused while you drag, so dragging over a big
-- area only resizes them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

-- Rectangles of cells in one colour.
export type Layer = { rects: { BuildGrid.Rect }, color: Color3, transparency: number }

-- Where the squares go: the plot's base part (its top is the ground's
-- floor), its grid, and how far up the floor you build on is.
export type Spot = { base: BasePart, cellSize: number, cols: number, rows: number, lift: number }

local LIFT = 0.2 -- over the floor's top: over carpets (0.1) and build mode's guides
local THICKNESS = 0.06
local KEEP = 64 -- squares kept hidden for the next preview; more are made as needed

local FloorPreview = {}

local folder: Folder? = nil
local squares: { Part } = {}
local anchor: Part? = nil -- invisible, over the middle: the label hangs on it
local billboard: BillboardGui? = nil
local label: TextLabel? = nil

local function ensureFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "BuildFloorPreview"
	made.Parent = Workspace -- made on the client, so only this player sees it
	folder = made
	squares = {}
	anchor, billboard, label = nil, nil, nil
	return made
end

local function square(parent: Folder, index: number): Part
	local part = squares[index]
	if part then
		return part
	end
	local made = Instance.new("Part")
	made.Name = "Cells"
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	squares[index] = made
	return made
end

local function ensureLabel(parent: Folder): (BillboardGui, TextLabel, Part)
	local gui, text, spot = billboard, label, anchor
	if gui and text and spot then
		return gui, text, spot
	end
	local madeSpot = Instance.new("Part")
	madeSpot.Name = "Label"
	madeSpot.Anchored = true
	madeSpot.CanCollide = false
	madeSpot.CanQuery = false
	madeSpot.CanTouch = false
	madeSpot.CastShadow = false
	madeSpot.Transparency = 1
	madeSpot.Size = Vector3.one
	madeSpot.Parent = parent
	local made = Instance.new("BillboardGui")
	made.Size = UDim2.fromOffset(340, 56)
	made.StudsOffset = Vector3.new(0, 3, 0)
	made.AlwaysOnTop = true
	local madeText = Instance.new("TextLabel")
	madeText.Size = UDim2.fromScale(1, 1)
	madeText.BackgroundTransparency = 1
	madeText.Font = Theme.FONT
	madeText.TextScaled = true
	Kit.outline(madeText, 40) -- the plum outline, like the ghost's label (D-035)
	madeText.Parent = made
	made.Adornee = madeSpot
	made.Parent = madeSpot
	billboard, label, anchor = made, madeText, madeSpot
	return made, madeText, madeSpot
end

-- Shows `layers` (hiding squares left from a bigger preview), with `text`
-- over the middle of them all in `textColor`.
function FloorPreview.show(spot: Spot, layers: { Layer }, text: string, textColor: Color3)
	local parent = ensureFolder()
	local base, size = spot.base, spot.cellSize
	local top = base.Size.Y / 2 + spot.lift + LIFT
	local used = 0
	local x0: number = math.huge
	local z0: number = math.huge
	local x1: number = -math.huge
	local z1: number = -math.huge
	for _, layer in layers do
		for _, rect in layer.rects do
			used += 1
			local part = square(parent, used)
			local cx = ((rect.x0 + rect.x1) / 2 - spot.cols / 2) * size
			local cz = ((rect.z0 + rect.z1) / 2 - spot.rows / 2) * size
			part.Size = Vector3.new((rect.x1 - rect.x0) * size, THICKNESS, (rect.z1 - rect.z0) * size)
			part.CFrame = base.CFrame * CFrame.new(cx, top, cz)
			part.Color = layer.color
			part.Transparency = layer.transparency
			x0 = math.min(x0, rect.x0)
			z0 = math.min(z0, rect.z0)
			x1 = math.max(x1, rect.x1)
			z1 = math.max(z1, rect.z1)
		end
	end
	for index = #squares, used + 1, -1 do
		if index > KEEP then
			squares[index]:Destroy() -- a big preview's leftovers go
			squares[index] = nil
		else
			squares[index].Transparency = 1
		end
	end
	local gui, textLabel, labelSpot = ensureLabel(parent)
	if used > 0 then
		local cx = ((x0 + x1) / 2 - spot.cols / 2) * size
		local cz = ((z0 + z1) / 2 - spot.rows / 2) * size
		labelSpot.CFrame = base.CFrame * CFrame.new(cx, top, cz)
	end
	gui.Enabled = used > 0 and text ~= ""
	textLabel.Text = text
	textLabel.TextColor3 = textColor
end

-- Gone: the tool closed, or build mode did. The squares are kept for next time.
function FloorPreview.hide()
	for _, part in squares do
		part.Transparency = 1
	end
	local gui = billboard
	if gui then
		gui.Enabled = false
	end
end

return FloorPreview
