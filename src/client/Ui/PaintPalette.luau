--!strict
-- PaintPalette: the Paint tab's two rows of chips (D-030,
-- docs/09-BUILD-CATALOG.md section 4), in the catalog drawer where the cards
-- are. Top row: Original and the 16 colours. Bottom row: Original and the
-- materials. Each row scrolls sideways on a small phone.
--
-- It only draws. BuildController holds the brush, says which chips are
-- picked (`set`) and gets the taps back. A row with nothing picked leaves
-- that side of an item as it is.
--
-- Star Paint (D-059, docs/26-GAMEPASSES.md): the finishes that come with a
-- gamepass carry a sparkle. Without the pass they are dark with a lock in
-- its place, and a tap opens Roblox's purchase window for the pass (or says
-- it is coming soon while the pass is not on Roblox yet) instead of picking
-- the finish; they unlock the moment the server says the pass is yours
-- (Pass_<key>). The server refuses them without the pass anyway (Build,
-- NeedsPass).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Logic = Shared:WaitForChild("Logic")
local BuildPaint = require(Logic:WaitForChild("BuildPaint"))
local PassState = require(Logic:WaitForChild("PassState"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local player = Players.LocalPlayer

local GAP = 6 -- px between chips and between the rows
local WORD_WIDTH = 2.4 -- a word chip's width, per pixel of its height
local STAR_WIDTH = 3.3 -- a Star Paint chip's (its sparkle, then its word)

export type Options = {
	onColor: (id: string) -> (), -- BuildPaint.ORIGINAL or a colour id
	onFinish: (id: string) -> (), -- BuildPaint.ORIGINAL or a finish id
	onLocked: (text: string) -> (), -- a locked finish was tapped: what to tell the player
}

export type Palette = {
	frame: Frame,
	set: (brush: BuildPaint.Brush) -> (),
}

type Chip = {
	button: TextButton,
	tick: GuiObject?, -- a colour chip's check mark, shown while it is picked
	word: boolean, -- a chip with a word on it (Original, a material), not a colour
	pass: string?, -- the gamepass its finish comes with (Star Paint)
	icon: GuiObject?, -- that chip's sparkle: a lock while the player lacks the pass
}

local PaintPalette = {}

local function row(parent: Instance, name: string, order: number): ScrollingFrame
	local place = Instance.new("Frame") -- the row and the shadows at its ends lie in it
	place.Name = "Row"
	place.LayoutOrder = order
	place.BackgroundTransparency = 1
	place.Size = UDim2.new(1, 0, 0.5, -GAP / 2)
	place.Parent = parent
	local frame = Instance.new("ScrollingFrame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.ScrollingDirection = Enum.ScrollingDirection.X
	frame.ScrollBarThickness = 0 -- it would lie across the chips' feet
	frame.Parent = place
	Kit.scroller(frame)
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

local function wordChip(parent: Instance, name: string, text: string, order: number, pass: string?): Chip
	local button = Kit.button(parent, {
		name = name,
		text = text,
		order = order,
		maxText = 18,
		icon = if pass then "sparkle" else nil,
	})
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(if pass then STAR_WIDTH else WORD_WIDTH, 1)
	local icon = button:FindFirstChild("Icon") -- Kit.button's
	return {
		button = button,
		word = true,
		pass = pass,
		icon = if icon and icon:IsA("GuiObject") then icon else nil,
	}
end

-- Whether the server says the player has gamepass `key` (Systems/Passes).
local function hasPass(key: string): boolean
	return player:GetAttribute(PassState.attribute(key)) == true
end

local function isLocked(chip: Chip): boolean
	local pass = chip.pass
	return pass ~= nil and not hasPass(pass)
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
-- its check mark. Locked (a pass the player lacks): dark, with a lock.
local function show(chip: Chip, picked: boolean)
	local locked = isLocked(chip)
	Kit.highlight(chip.button, picked)
	if chip.word then
		Kit.styleButton(chip.button, if picked then "gold" elseif locked then "dark" else "plain")
	end
	local tick = chip.tick
	if tick then
		tick.Visible = picked
	end
	local icon = chip.icon
	if icon then
		Kit.setIcon(icon, if locked then "lock" else "sparkle")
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
	local passes: { [string]: boolean } = {} -- the gamepasses finishes come with
	for index, def in BuildCatalog.finishes do
		finishChips[def.id] = wordChip(finishRow, def.name, def.name, index, def.pass)
		if def.pass then
			passes[def.pass] = true
		end
	end

	-- A locked finish: offer its pass (Roblox's own purchase window, which
	-- shows the price and asks before anything is bought).
	local function offer(finishName: string, key: string)
		local def = PassState.byKey(Config.Passes, key)
		if def == nil then
			return
		end
		if PassState.isPlaceholder(def) then
			options.onLocked(`{finishName} comes with {def.name}, coming soon to the Shop.`)
			return
		end
		options.onLocked(`{finishName} comes with {def.name}.`)
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, def.id)
		end)
		if not ok then
			options.onLocked("The Shop can't reach Roblox right now. Try again soon.")
		end
	end

	for id, chip in colorChips do
		chip.button.Activated:Connect(function()
			options.onColor(id)
		end)
	end
	for id, chip in finishChips do
		chip.button.Activated:Connect(function()
			local pass = chip.pass
			if pass and isLocked(chip) then
				local def = BuildCatalog.finishById[id]
				offer(if def then def.name else id, pass)
			else
				options.onFinish(id)
			end
		end)
	end

	local palette = {} :: Palette
	palette.frame = frame
	local shown: BuildPaint.Brush = { color = BuildPaint.KEEP, finish = BuildPaint.KEEP }

	-- Shows which chips the brush picked (KEEP picks none in that row).
	function palette.set(brush: BuildPaint.Brush)
		shown = brush
		for id, chip in colorChips do
			show(chip, brush.color == id)
		end
		for id, chip in finishChips do
			show(chip, brush.finish == id)
		end
	end

	-- A pass bought (or a /pass test): its finishes unlock right away.
	for key in passes do
		player:GetAttributeChangedSignal(PassState.attribute(key)):Connect(function()
			palette.set(shown)
		end)
	end

	palette.set(shown)
	return palette
end

return PaintPalette
