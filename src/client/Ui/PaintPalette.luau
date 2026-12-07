--!strict
-- PaintPalette: the Paint tab's two rows of chips (D-030,
-- docs/09-BUILD-CATALOG.md section 4), in the catalog drawer where the cards
-- are. Top row: Original and the 16 colours. Bottom row: Original and the
-- materials. Each row scrolls sideways on a small phone.
--
-- It only draws. BuildController holds the brush, says which chips are
-- picked (`set`) and gets the taps back. A row with nothing picked leaves
-- that side of an item as it is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildPaint = require(Shared:WaitForChild("Logic"):WaitForChild("BuildPaint"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local GAP = 6 -- px between chips and between the rows
local WORD_WIDTH = 2.4 -- a word chip's width, per pixel of its height

export type Options = {
	onColor: (id: string) -> (), -- BuildPaint.ORIGINAL or a colour id
	onFinish: (id: string) -> (), -- BuildPaint.ORIGINAL or a finish id
}

export type Palette = {
	frame: Frame,
	set: (brush: BuildPaint.Brush) -> (),
}

type Chip = {
	button: TextButton,
	tick: GuiObject?, -- a colour chip's check mark, shown while it is picked
	word: boolean, -- a chip with a word on it (Original, a material), not a colour
}

local PaintPalette = {}

local function row(parent: Instance, name: string, order: number): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0.5, -GAP / 2)
	frame.ScrollingDirection = Enum.ScrollingDirection.X
	frame.ScrollBarThickness = 3
	-- Over the chips, not under them: a bar that took room would shrink the
	-- chips, and so the canvas, and could take itself away again.
	frame.HorizontalScrollBarInset = Enum.ScrollBarInset.None
	frame.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.Parent = frame
	-- The chips are as wide as the row is tall (a scale), which
	-- AutomaticCanvasSize doesn't count: the canvas follows the layout, or
	-- the chips past a phone's edge would be out of reach (catalog test of
	-- D-043, the same as the catalog's cards).
	local function fit()
		frame.CanvasSize = UDim2.fromOffset(math.ceil(layout.AbsoluteContentSize.X), 0)
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	fit()
	return frame
end

local function wordChip(parent: Instance, name: string, text: string, order: number): Chip
	local button = Kit.button(parent, {
		name = name,
		text = text,
		order = order,
		maxText = 18,
	})
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(WORD_WIDTH, 1)
	return { button = button, word = true }
end

-- A round candy chip in the colour, with a check mark while picked.
local function colorChip(parent: Instance, name: string, color: Color3, order: number): Chip
	local button = Kit.button(parent, { name = name, text = "", color = color, order = order, maxText = 22 })
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(1, 1)
	local corner = button:FindFirstChildOfClass("UICorner") -- Kit.button's: make it a circle
	if corner then
		corner.CornerRadius = UDim.new(0.5, 0)
	end
	local tick = Kit.icon(button, "check", {
		name = "Tick",
		size = UDim2.fromScale(0.62, 0.62),
		position = UDim2.fromScale(0.5, 0.45),
		anchor = Vector2.new(0.5, 0.5),
	})
	tick.ZIndex = 3
	tick.Visible = false
	return { button = button, tick = tick, word = false }
end

-- Picked: a gold outline, and a word chip turns gold or a colour chip gets
-- its check mark.
local function show(chip: Chip, picked: boolean)
	Kit.highlight(chip.button, picked)
	if chip.word then
		Kit.styleButton(chip.button, if picked then "gold" else "plain")
	end
	local tick = chip.tick
	if tick then
		tick.Visible = picked
	end
end

function PaintPalette.mount(parent: Frame, options: Options): Palette
	local frame = Instance.new("Frame")
	frame.Name = "PaintPalette"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.Parent = frame

	local colorRow = row(frame, "Colors", 1)
	local finishRow = row(frame, "Materials", 2)
	local colorChips: { [string]: Chip } = {}
	local finishChips: { [string]: Chip } = {}

	colorChips[BuildPaint.ORIGINAL] = wordChip(colorRow, "Original", "Original", 0)
	for index, def in BuildCatalog.colors do
		local color = PaintLook.color(def.id) or Theme.Colors.button
		colorChips[def.id] = colorChip(colorRow, def.name, color, index)
	end
	finishChips[BuildPaint.ORIGINAL] = wordChip(finishRow, "Original", "Original", 0)
	for index, def in BuildCatalog.finishes do
		finishChips[def.id] = wordChip(finishRow, def.name, def.name, index)
	end

	for id, chip in colorChips do
		chip.button.Activated:Connect(function()
			options.onColor(id)
		end)
	end
	for id, chip in finishChips do
		chip.button.Activated:Connect(function()
			options.onFinish(id)
		end)
	end

	local palette = {} :: Palette
	palette.frame = frame

	-- Shows which chips the brush picked (KEEP picks none in that row).
	function palette.set(brush: BuildPaint.Brush)
		for id, chip in colorChips do
			show(chip, brush.color == id)
		end
		for id, chip in finishChips do
			show(chip, brush.finish == id)
		end
	end

	palette.set({ color = BuildPaint.KEEP, finish = BuildPaint.KEEP })
	return palette
end

return PaintPalette
