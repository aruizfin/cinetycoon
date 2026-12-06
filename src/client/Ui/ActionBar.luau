--!strict
-- ActionBar: build mode's buttons (docs/05-UI.md 5.3, 5.5). A column on the
-- right, just above the catalog's tabs, under the right thumb. It rides on
-- the catalog drawer, so it is only there while you build. The buttons
-- change with what you are doing, and the main one (PLACE, MOVE) is always
-- the bottom one, so a thumb learns one spot.
--
-- It only draws. BuildController says which buttons to show and gets the
-- taps back. A button is reused while its id stays, so a tap is never lost
-- to a refresh.

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local SLOTS = 4 -- the most buttons at once (Selected: BACK, SELL, ROTATE, MOVE)
local WIDTH = 2.4 -- a button's width, per pixel of its height

export type Style = "go" | "plain" | "danger" | "on" -- "on": a toggle that is on

export type Action = {
	id: string,
	text: string,
	style: Style,
	enabled: boolean, -- false: dimmed, and a tap calls onBlocked instead
	onPress: () -> (),
	onBlocked: (() -> ())?, -- says why it can't be used now
}

export type Bar = {
	frame: Frame,
	set: (actions: { Action }) -> (),
	-- The box round the buttons shown, gaps between them included, in GUI
	-- pixels (as AbsolutePosition); nil with no buttons.
	bounds: () -> Rect?,
}

type Slot = {
	button: TextButton,
	action: Action,
}

-- Candy colours (Theme.Buttons) for each style; a button you can't use now
-- is grey ("disabled") and still says why when tapped.
local STYLES: { [Style]: Theme.ButtonStyle } = {
	go = "go",
	plain = "plain",
	danger = "stop",
	on = "gold", -- like the picked tab
}

local ActionBar = {}

-- Mounts the bar on `parent` (the catalog drawer's frame), its bottom
-- right corner just above the parent's top right corner. `gui` is the
-- screen it is on, for sizing.
function ActionBar.mount(gui: ScreenGui, parent: GuiObject): Bar
	local frame = Instance.new("Frame")
	frame.Name = "Actions"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.new(1, 0, 0, -Theme.PADDING)
	frame.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Theme.PADDING)
	layout.Parent = frame

	local slots: { [string]: Slot } = {}
	local tap = Theme.MIN_TAP

	local function sizeButton(button: TextButton)
		button.Size = UDim2.fromOffset(math.floor(tap * WIDTH), tap)
	end

	Kit.onHeight(gui, function(height: number)
		tap = Theme.tapSize(height)
		frame.Size = UDim2.fromOffset(math.floor(tap * WIDTH), SLOTS * tap + (SLOTS - 1) * Theme.PADDING)
		for _, slot in slots do
			sizeButton(slot.button)
		end
	end)

	local function paint(slot: Slot)
		local action = slot.action
		local button = slot.button
		button.Text = action.text
		Kit.styleButton(button, if action.enabled then STYLES[action.style] else "disabled")
	end

	local bar = {} :: Bar
	bar.frame = frame

	local function makeSlot(action: Action): Slot
		local button = Kit.button(frame, { name = action.id, maxText = 24 })
		sizeButton(button)
		local made: Slot = { button = button, action = action }
		button.Activated:Connect(function()
			local current = made.action -- the latest set() for this id
			if current.enabled then
				current.onPress()
			else
				local blocked = current.onBlocked
				if blocked then
					blocked()
				end
			end
		end)
		slots[action.id] = made
		return made
	end

	function bar.bounds(): Rect?
		local low: Vector2? = nil
		local high: Vector2? = nil
		for _, slot in slots do
			local from = slot.button.AbsolutePosition
			local to = from + slot.button.AbsoluteSize
			low = if low then low:Min(from) else from
			high = if high then high:Max(to) else to
		end
		if low and high then
			return Rect.new(low, high)
		end
		return nil
	end

	-- Shows `actions`, top to bottom (the last one is the main action).
	function bar.set(actions: { Action })
		local wanted: { [string]: boolean } = {}
		for index, action in actions do
			wanted[action.id] = true
			local slot = slots[action.id] or makeSlot(action)
			slot.action = action
			slot.button.LayoutOrder = index
			paint(slot)
		end
		for id, slot in slots do
			if not wanted[id] then
				slot.button:Destroy()
				slots[id] = nil
			end
		end
	end

	return bar
end

return ActionBar
