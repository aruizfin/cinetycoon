--!strict
-- DragPreview: what a drag in build mode is about to build (D-031,
-- docs/10-EASIER-BUILDING.md): one see-through box per item, green where
-- it can go and red where it can't, and one label with the count and the
-- total price. On your screen only, like the ghost; BuildController says
-- what to show and the server decides what is built.
--
-- Boxes are kept in a pool and reused while you drag, so moving the pointer
-- along a long line makes no new parts.

local Workspace = game:GetService("Workspace")

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local TRANSPARENCY = 0.55
local FRONT_TRANSPARENCY = 0.2

export type Box = {
	cframe: CFrame, -- the middle of its footprint on the floor, turned like the item
	width: number, -- studs
	depth: number,
	height: number,
	color: Color3, -- green where it can go, red where it can't
}

type Piece = { body: Part, front: Part }

local DragPreview = {}

local folder: Folder? = nil
local pieces: { Piece } = {}
local label: TextLabel? = nil
local billboard: BillboardGui? = nil

local function boxPart(parent: Instance, name: string, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = transparency
	part.Size = Vector3.one
	part.Parent = parent
	return part
end

local function ensureFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "BuildDragPreview"
	made.Parent = Workspace -- made on the client, so only this player sees it
	folder = made
	pieces = {}
	label = nil
	billboard = nil
	return made
end

local function ensureLabel(parent: Folder): (BillboardGui, TextLabel)
	local gui, text = billboard, label
	if gui and text then
		return gui, text
	end
	local made = Instance.new("BillboardGui")
	made.Name = "Total"
	made.Size = UDim2.fromOffset(320, 56)
	made.StudsOffset = Vector3.new(0, 4, 0)
	made.AlwaysOnTop = true
	local madeText = Instance.new("TextLabel")
	madeText.Size = UDim2.fromScale(1, 1)
	madeText.BackgroundTransparency = 1
	madeText.Font = Theme.FONT
	madeText.TextScaled = true
	Kit.outline(madeText, 40) -- the plum outline, like the ghost's label (D-035)
	madeText.Parent = made
	made.Parent = parent
	billboard, label = made, madeText
	return made, madeText
end

-- Shows `boxes` (and hides any left from a longer drag), with `text` over
-- the last one in `textColor`.
function DragPreview.show(boxes: { Box }, text: string, textColor: Color3)
	local parent = ensureFolder()
	for index, box in boxes do
		local piece = pieces[index]
		if piece == nil then
			piece = {
				body = boxPart(parent, "Body", TRANSPARENCY),
				front = boxPart(parent, "Front", FRONT_TRANSPARENCY),
			}
			pieces[index] = piece
		end
		local height = math.max(box.height, 0.4)
		piece.body.Size = Vector3.new(box.width, height, box.depth)
		piece.body.CFrame = box.cframe * CFrame.new(0, height / 2, 0)
		piece.body.Color = box.color
		piece.body.Transparency = TRANSPARENCY
		-- Which way it faces, like the ghost's white strip.
		piece.front.Size = Vector3.new(box.width, 0.3, 0.6)
		piece.front.CFrame = box.cframe * CFrame.new(0, 0.15, -box.depth / 2 - 0.3)
		piece.front.Color = Color3.new(1, 1, 1)
		piece.front.Transparency = FRONT_TRANSPARENCY
	end
	for index = #boxes + 1, #pieces do
		local piece = pieces[index]
		piece.body.Transparency = 1
		piece.front.Transparency = 1
	end
	local gui, textLabel = ensureLabel(parent)
	local last = pieces[#boxes]
	if last then
		gui.Adornee = last.body
	end
	gui.Enabled = last ~= nil
	textLabel.Text = text
	textLabel.TextColor3 = textColor
end

-- Gone: the drag ended, was cancelled, or build mode closed.
function DragPreview.hide()
	local existing = folder
	if existing then
		existing:Destroy()
	end
	folder = nil
	pieces = {}
	label = nil
	billboard = nil
end

return DragPreview
