--!strict
-- FloorSwitch: build mode's floor picker (docs/16-FLOORS.md, D-037). ▲ over
-- the floor's name over ▼, at the left edge where the HUD's rail stands
-- outside build mode (the rail hides while you build). Page Up and Page
-- Down do the same (BuildController). A button that can't be used now is
-- grey and still says why when tapped.
--
-- It only draws. BuildController owns the level, says what to show (`set`)
-- and where it may go (`place`), and gets the taps back.

local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local NAME_SHARE = 0.6 -- the name pill's height, per button height
local NAME_WIDTH = 1.9 -- the name pill's width, per button height ("FLOOR 4", "BASEMENT")
local CHAT_GAP = 8 -- px under Roblox's chat window

export type Switch = {
	frame: Frame,
	-- Shows the floor's name, and whether ▲ and ▼ can be used now.
	set: (name: string, canUp: boolean, canDown: boolean) -> (),
	-- Keeps it between GUI pixel rows `top` and `bottom` (under the top bar,
	-- over the catalog) and under Roblox's chat window: in the middle of
	-- that band when it fits, else at its top.
	place: (top: number, bottom: number) -> (),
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
function FloorSwitch.mount(gui: ScreenGui, onStep: (delta: number) -> ()): Switch
	local frame = Instance.new("Frame")
	frame.Name = "FloorSwitch"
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
	local name = Kit.label(pill, {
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

	-- Sizes from the screen's height, like the top bar's buttons.
	local tap = Theme.MIN_TAP
	Kit.onHeight(gui, function(height: number)
		tap = Theme.tapSize(height)
		local width = math.floor(tap * NAME_WIDTH)
		local nameHeight = math.floor(tap * NAME_SHARE)
		up.Size = UDim2.fromOffset(tap, tap)
		down.Size = UDim2.fromOffset(tap, tap)
		pill.Size = UDim2.fromOffset(width, nameHeight)
		frame.Size = UDim2.fromOffset(width, 2 * tap + nameHeight + 2 * Theme.PADDING)
	end)

	local switch: Switch = {
		frame = frame,
		set = function(text: string, canUp: boolean, canDown: boolean)
			if name.Text ~= text then
				name.Text = text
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
		place = function(top: number, bottom: number)
			local below = chatBottom(gui)
			local from = if below then math.max(top, below + CHAT_GAP) else top
			local height = frame.AbsoluteSize.Y
			local y = if bottom - from > height then from + math.floor((bottom - from - height) / 2) else from
			if frame.Position.Y.Offset ~= y then
				frame.Position = UDim2.fromOffset(Theme.PADDING, y)
			end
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
