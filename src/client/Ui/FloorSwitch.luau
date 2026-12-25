--!strict
-- FloorSwitch: build mode's floor picker (docs/16-FLOORS.md, D-037). ▲ over
-- the floor's name over ▼, at the left edge where the HUD's rail stands
-- outside build mode (the rail hides while you build); on a phone, in a row
-- at the left end of the top bar's. Page Up and Page Down do the same (BuildController). A
-- button that can't be used now is grey and still says why when tapped.
--
-- It only draws. BuildController owns the level, says what to show (`set`)
-- and where it may go (`place`), and gets the taps back.
--
-- Build mode's height switch (D-049) is one too: ▲ HEIGHT ▼ for lights and
-- decor, beside the action bar on the right, or over it in a row on a
-- phone (`place` with `right`).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildHud = require(Logic:WaitForChild("BuildHud"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local NAME_SHARE = 0.6 -- the name pill's height, per button height
local NAME_WIDTH = 1.9 -- the name pill's width, per button height ("FLOOR 4", "BASEMENT")
local CHAT_GAP = 8 -- px under Roblox's chat window

export type Box = BuildHud.Box -- in GUI pixels

export type Switch = {
	frame: Frame,
	-- Shows the floor's name, and whether ▲ and ▼ can be used now.
	set: (name: string, canUp: boolean, canDown: boolean) -> (),
	-- Keeps it between GUI pixel rows `top` and `bottom` (under the top bar,
	-- over the catalog) and under Roblox's chat window, in the middle of
	-- that band. Where it doesn't fit standing up, its buttons get smaller,
	-- down to the smallest tap size, and under that it lies down in a row (a
	-- phone). Where nothing fits, at the band's top.
	-- `right`: its right edge at that GUI pixel column instead of the left
	-- edge (the chat window is on the left: it doesn't count then).
	-- `row`: lying down, its top edge at that GUI pixel row instead of in
	-- the band (the top bar's row), unless the chat window is over it.
	place: (top: number, bottom: number, right: number?, row: number?) -> (),
	-- The box round it in `gui`'s pixels as last placed, nil while hidden.
	box: () -> Box?,
	-- The box round it in GUI pixels (as AbsolutePosition), nil while hidden.
	bounds: () -> Rect?,
}

local FloorSwitch = {}

-- Roblox's chat window's bottom edge in `gui`'s pixels, or nil when it is
-- closed. Its window sits at the top left, over this switch on a short PC
-- screen (the HUD rail's Studio test found clicks there go to the chat).
local function chatBottom(gui: ScreenGui): number?
	local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if config == nil or not config.Enabled then
		return nil
	end
	local ok, active = pcall(function()
		return StarterGui:GetCore("ChatActive")
	end)
	if ok and active == false then
		return nil
	end
	return config.AbsolutePosition.Y + config.AbsoluteSize.Y - gui.AbsolutePosition.Y
end

-- Mounts the switch on `gui`, hidden. `onStep(1)` asks to go up a floor,
-- `onStep(-1)` down; a grey button still calls it, so the caller can say why.
-- `name`: the frame's name (default "FloorSwitch").
function FloorSwitch.mount(gui: ScreenGui, onStep: (delta: number) -> (), name: string?): Switch
	local frame = Instance.new("Frame")
	frame.Name = name or "FloorSwitch"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromOffset(Theme.PADDING, 0)
	frame.Visible = false
	frame.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Theme.PADDING)
	layout.Parent = frame

	-- The arrow icon points down: turned half round, it points up.
	local up = Kit.button(frame, { name = "Up", icon = "arrow", order = 1 })
	local upIcon = up:FindFirstChild("Icon")
	if upIcon and upIcon:IsA("GuiObject") then
		upIcon.Rotation = 180
	end
	-- The floor's name on a dark pill with a gold ring, like the cash pill.
	local pill = Instance.new("Frame")
	pill.Name = "Floor"
	pill.LayoutOrder = 2
	local ring = Kit.surface(pill, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 3)
	ring.Color = Theme.Colors.gold
	pill.Parent = frame
	local title = Kit.label(pill, {
		name = "Name",
		text = "GROUND",
		font = "title",
		stroke = true,
		size = UDim2.fromScale(0.86, 0.7),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		maxText = 24,
	})
	local down = Kit.button(frame, { name = "Down", icon = "arrow", order = 3 })

	local upOk, downOk = false, false
	up.Activated:Connect(function()
		onStep(1)
	end)
	down.Activated:Connect(function()
		onStep(-1)
	end)

	-- Its buttons' side in px, and whether it lies down in a row. `full` is
	-- the side the screen's height asks for, like the top bar's buttons;
	-- `place` makes them smaller where the band is short (D-043's chip row
	-- makes the open catalog 56 px taller).
	local full = Theme.MIN_TAP
	local side, lying = 0, false
	local placed, bandTop, bandBottom = false, 0, 0 -- the last `place`'s band
	local bandRight: number? = nil -- ...its right edge, if it has one
	local bandRow: number? = nil -- ...and the row it lies down in, if it has one

	local function nameHeight(size: number): number
		return math.floor(size * NAME_SHARE)
	end

	-- How tall it is standing up, with buttons `size` px high.
	local function standing(size: number): number
		return 2 * size + nameHeight(size) + 2 * Theme.PADDING
	end

	local function resize(size: number, row: boolean)
		if size == side and row == lying then
			return
		end
		side, lying = size, row
		local width = math.floor(size * NAME_WIDTH)
		up.Size = UDim2.fromOffset(size, size)
		down.Size = UDim2.fromOffset(size, size)
		pill.Size = UDim2.fromOffset(width, nameHeight(size))
		if row then
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			frame.Size = UDim2.fromOffset(2 * size + width + 2 * Theme.PADDING, size)
		else
			layout.FillDirection = Enum.FillDirection.Vertical
			layout.VerticalAlignment = Enum.VerticalAlignment.Top
			frame.Size = UDim2.fromOffset(width, standing(size))
		end
	end

	local function place(top: number, bottom: number, right: number?, row: number?)
		placed, bandTop, bandBottom, bandRight, bandRow = true, top, bottom, right, row
		local below = if right == nil then chatBottom(gui) else nil
		local from = if below then math.max(top, below + CHAT_GAP) else top
		local room = bottom - from
		-- The biggest buttons that fit standing up, down to the smallest tap
		-- size; else lying down, as tall as the band (at least that size).
		local size = full
		while size > Theme.MIN_TAP and standing(size) > room do
			size -= 1
		end
		local lies = standing(size) > room
		local inRow = lies and row ~= nil and (below == nil or below + CHAT_GAP <= row)
		if not lies then
			resize(size, false)
		else
			resize(if inRow then full else math.clamp(room, Theme.MIN_TAP, full), true)
		end
		local height = frame.Size.Y.Offset
		local y = if inRow and row
			then row
			elseif room > height then from + math.floor((room - height) / 2)
			else from
		local x = right or Theme.PADDING
		local anchor = if right then Vector2.new(1, 0) else Vector2.zero
		if frame.AnchorPoint ~= anchor then
			frame.AnchorPoint = anchor
		end
		if frame.Position.Y.Offset ~= y or frame.Position.X.Offset ~= x then
			frame.Position = UDim2.fromOffset(x, y)
		end
	end

	Kit.onHeight(gui, function(height: number)
		full = Theme.tapSize(height)
		if placed then
			place(bandTop, bandBottom, bandRight, bandRow)
		else
			resize(full, false)
		end
	end)

	local switch: Switch = {
		frame = frame,
		set = function(text: string, canUp: boolean, canDown: boolean)
			if title.Text ~= text then
				title.Text = text
				Kit.pop(pill)
			end
			if canUp ~= upOk then
				upOk = canUp
				Kit.styleButton(up, if canUp then "plain" else "disabled")
			end
			if canDown ~= downOk then
				downOk = canDown
				Kit.styleButton(down, if canDown then "plain" else "disabled")
			end
		end,
		place = place,
		box = function(): Box?
			if not frame.Visible then
				return nil
			end
			local at, size, anchor = frame.Position, frame.Size, frame.AnchorPoint
			local x = at.X.Offset - anchor.X * size.X.Offset
			local y = at.Y.Offset
			return { x0 = x, y0 = y, x1 = x + size.X.Offset, y1 = y + size.Y.Offset }
		end,
		bounds = function(): Rect?
			if not frame.Visible then
				return nil
			end
			local at, size = frame.AbsolutePosition, frame.AbsoluteSize
			return Rect.new(at.X, at.Y, at.X + size.X, at.Y + size.Y)
		end,
	}
	Kit.styleButton(up, "disabled")
	Kit.styleButton(down, "disabled")
	return switch
end

return FloorSwitch
