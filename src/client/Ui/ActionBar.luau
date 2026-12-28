--!strict
-- ActionBar: build mode's buttons (docs/05-UI.md 5.3, 5.5). A column on the
-- right, just above the catalog's tabs, under the right thumb. It rides on
-- the catalog drawer, so it is only there while you build. The buttons
-- change with what you are doing, and the main one (PLACE, MOVE) is always
-- the bottom one, so a thumb learns one spot. Where a column of them is
-- taller than the room under DONE (most phones), they go in two columns,
-- the main one at the bottom right (Logic/BuildHud).
--
-- It only draws. BuildController says which buttons to show and gets the
-- taps back. A button is reused while its id stays, so a tap is never lost
-- to a refresh. Each has a picture of what it does (PICTURES, by its id), and
-- all their words are one size (Kit.oneSize). The key that does the same on a
-- keyboard ("Rotate (R)") is a small tag on its corner, not in its words.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildHud = require(Logic:WaitForChild("BuildHud"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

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
	-- Lays it out again: the catalog went up or down, or changed height.
	place: () -> (),
	-- Its columns now, 1 or 2; with 2, the rows free over it (HEIGHT's).
	columns: () -> number,
	over: () -> (number, number),
	-- The box round the buttons where they come to rest, in `gui`'s pixels.
	box: () -> BuildHud.Box?,
	-- The box round the buttons shown, gaps between them included, in GUI
	-- pixels (as AbsolutePosition); nil with no buttons.
	bounds: () -> Rect?,
}

type Slot = {
	button: TextButton,
	action: Action,
	key: Kit.Tag?, -- the keyboard's key for it, once it had one
}

-- That tag's side per pixel of the button's height, and how far it hangs
-- over the button's right side (px): less than a screen edge's room.
local KEY_TAG = 0.4
local KEY_OVER = 3

-- Candy colours (Theme.Buttons) for each style; a button you can't use now
-- is grey ("disabled") and still says why when tapped.
local STYLES: { [Style]: Theme.ButtonStyle } = {
	go = "go",
	plain = "plain",
	danger = "stop",
	on = "gold", -- like the picked tab
}
-- Green is for money (docs/14-UI-STYLE.md). These are the main key too, but
-- cost nothing: gold, like Done.
local FREE: { [string]: boolean } = { apply = true, floor = true, move = true }

-- What is on each button beside its words (IconAtlas), by its id. One that is
-- not here has only words.
local PICTURES: { [string]: string } = {
	apply = "palette", -- Paint
	back = "arrow", -- turned to the left (TURNED)
	buy = "pin", -- land
	cancel = "close",
	copy = "copy",
	erase = "delete", -- the floor tool: take floor up
	floor = "tiles",
	lay = "tiles",
	line = "line", -- a whole row at once
	move = "move",
	place = "arrow", -- it points down: here
	rotate = "turnRight",
	sell = "delete",
	sure = "delete", -- ...SELL's question
	up = "floor_up", -- the same on the floor above
	walls = "bricks",
}
local TURNED: { [string]: number } = { back = 90 } -- degrees; the arrow points down

local ActionBar = {}

-- Mounts the bar on `parent` (the catalog drawer's frame), its bottom
-- right corner just above the parent's top right corner. `gui` is the
-- screen it is on; `tops` its size and the drawer's top edge in each state.
-- `onSet` runs after its buttons changed.
function ActionBar.mount(
	gui: ScreenGui,
	parent: GuiObject,
	tops: () -> (BuildHud.Screen, BuildHud.Drawer),
	onSet: () -> ()
): Bar
	local frame = Instance.new("Frame")
	frame.Name = "Actions"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Parent = parent

	local slots: { [string]: Slot } = {}
	local order: { string } = {} -- the ids shown, top to bottom
	local oneSize = Kit.oneSize()

	-- The frame's corner, and each button's spot in it.
	local function place()
		local screen, drawer = tops()
		local at = BuildHud.actions(screen, drawer, #order)
		local tap, pad = screen.tap, screen.pad
		local wide = math.floor(tap * BuildHud.BUTTON_WIDTH)
		local rows = BuildHud.SLOTS // at.columns
		frame.Position = UDim2.new(1, at.right - (screen.width - pad), 0, at.bottom - drawer.now)
		frame.Size =
			UDim2.fromOffset(at.columns * wide + (at.columns - 1) * pad, rows * tap + (rows - 1) * pad)
		for index, id in order do
			local column, row = BuildHud.spot(index, #order, at.columns)
			local button = slots[id].button
			button.Size = UDim2.fromOffset(wide, tap)
			button.Position = UDim2.new(1, -column * (wide + pad), 1, -row * (tap + pad))
		end
	end
	Kit.onHeight(gui, place)

	local function paint(slot: Slot)
		local action = slot.action
		local button = slot.button
		local words, letter = string.match(action.text, "^(.+) %((%u)%)$")
		button.Text = words or action.text
		if letter then
			local key = slot.key
				or Kit.tag(button, {
					name = "Key",
					piece = "chip_dark",
					size = UDim2.fromScale(KEY_TAG, KEY_TAG),
					position = UDim2.new(1, KEY_OVER, 0.06, 0),
					anchor = Vector2.new(1, 0.5),
					maxText = 20,
				})
			key.frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
			key.frame.ZIndex = 4 -- over the words and the picture
			key.label.Text = letter
			slot.key = key
		end
		if slot.key then
			slot.key.frame.Visible = letter ~= nil
		end
		local style: Theme.ButtonStyle = if action.style == "go" and FREE[action.id]
			then "gold"
			else STYLES[action.style]
		Kit.styleButton(button, if action.enabled then style else "disabled")
	end

	local bar = {} :: Bar
	bar.frame = frame
	bar.place = place

	function bar.columns(): number
		return BuildHud.columns(tops())
	end

	function bar.over(): (number, number)
		return BuildHud.heightBand(tops())
	end

	function bar.box(): BuildHud.Box?
		local screen, drawer = tops()
		return BuildHud.actionsBox(screen, drawer, #order)
	end

	local function makeSlot(action: Action): Slot
		local button = Kit.button(frame, { name = action.id, icon = PICTURES[action.id], maxText = 24 })
		button.AnchorPoint = Vector2.new(1, 1)
		oneSize(button)
		local picture = button:FindFirstChild("Icon")
		if picture and picture:IsA("GuiObject") then
			picture.Rotation = TURNED[action.id] or 0
		end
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
		table.clear(order)
		for _, action in actions do
			wanted[action.id] = true
			local slot = slots[action.id] or makeSlot(action)
			slot.action = action
			table.insert(order, action.id)
			paint(slot)
		end
		for id, slot in slots do
			if not wanted[id] then
				slot.button:Destroy()
				slots[id] = nil
			end
		end
		place()
		onSet()
	end

	return bar
end

return ActionBar
