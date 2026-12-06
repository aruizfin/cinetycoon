--!strict
-- DragPreview: what a drag in build mode is about to build (D-031,
-- docs/10-EASIER-BUILDING.md): every item it lays, as the real item seen
-- through (BuildPreview), green where it can go and red where it can't, and
-- one label over the last with the count and the total price. On your
-- screen only, like the ghost; BuildController says what to show and the
-- server decides what is built.
--
-- The models are kept and reused while you drag, so moving the pointer
-- along a long line only moves them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BuildCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BuildCatalog"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local BuildPreview = require(script.Parent:WaitForChild("BuildPreview"))

export type Box = BuildPreview.Item

local DragPreview = {}

local set: BuildPreview.Set? = nil
local label: TextLabel? = nil
local billboard: BillboardGui? = nil
local anchor: Part? = nil -- invisible, over the last item: the label hangs on it
local tintColors: { [BuildPreview.Tint]: Color3 } = {
	ok = Color3.fromRGB(80, 220, 120),
	bad = Color3.fromRGB(235, 70, 70),
	swap = Color3.fromRGB(255, 200, 60),
	wait = Color3.new(1, 1, 1),
}

-- The tints' colours, from build mode's own (BuildController calls this
-- once, before the first drag).
function DragPreview.setColors(colors: { [BuildPreview.Tint]: Color3 })
	tintColors = colors
	local existing = set
	if existing then
		existing.destroy()
		set = nil
	end
end

local function ensureLabel(): (BillboardGui, TextLabel, Part)
	local gui, text, spot = billboard, label, anchor
	if gui and text and spot and spot.Parent then
		return gui, text, spot
	end
	local madeSpot = Instance.new("Part")
	madeSpot.Name = "BuildDragTotal"
	madeSpot.Anchored = true
	madeSpot.CanCollide = false
	madeSpot.CanQuery = false
	madeSpot.CanTouch = false
	madeSpot.CastShadow = false
	madeSpot.Transparency = 1
	madeSpot.Size = Vector3.one
	madeSpot.Parent = Workspace -- made on the client, so only this player sees it
	local made = Instance.new("BillboardGui")
	made.Name = "BuildDragTotal"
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
	made.Adornee = madeSpot
	made.Parent = madeSpot
	billboard, label, anchor = made, madeText, madeSpot
	return made, madeText, madeSpot
end

-- Shows `boxes` (and hides any left from a longer drag), with `text` over
-- the last one in `textColor`.
function DragPreview.show(boxes: { Box }, text: string, textColor: Color3)
	local preview = set or BuildPreview.new("BuildDragPreview", tintColors)
	set = preview
	preview.show(boxes)
	local gui, textLabel, spot = ensureLabel()
	local last = boxes[#boxes]
	local def = if last then BuildCatalog.byId[last.itemId] else nil
	if last and def then
		spot.CFrame = last.cframe * CFrame.new(0, math.max(def.height, 0.4) / 2, 0)
	end
	gui.Enabled = def ~= nil
	textLabel.Text = text
	textLabel.TextColor3 = textColor
end

-- Gone: the drag ended, was cancelled, or build mode closed. The models
-- are kept for the next drag.
function DragPreview.hide()
	local existing = set
	if existing then
		existing.hide()
	end
	local gui = billboard
	if gui then
		gui.Enabled = false
	end
end

return DragPreview
