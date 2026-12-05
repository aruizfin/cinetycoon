--!strict
-- Kit: the UI building blocks (docs/05-UI.md section 10): screens, labels,
-- buttons, the left rail's icon buttons and panels, plus the animation
-- vocabulary (press, pop, shake, flash). Everything takes its colours, sizes
-- and timings from Theme.
--
-- Sizes follow the plan's rules (section 3): containers use Scale, buttons
-- size from the screen's height with a 44 to 80 px tap target, and text is
-- scaled inside a min and max size.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}

-- LIVE TWEENS ------------------------------------------------------------------
-- One live tween per instance and channel ("scale", "position", "color",
-- "fade"...). A new tween on the same channel cancels the old one, so fast
-- taps never fight; different channels run together.

local live: { [Instance]: { [string]: Tween } } = {}

function Kit.tween(instance: Instance, channel: string, info: TweenInfo, goal: { [string]: any }): Tween
	local channels = live[instance]
	if channels == nil then
		channels = {}
		live[instance] = channels
	end
	local old = channels[channel]
	if old then
		old:Cancel()
	end
	local tween = TweenService:Create(instance, info, goal)
	channels[channel] = tween
	tween.Completed:Connect(function()
		if channels[channel] == tween then
			channels[channel] = nil
			if next(channels) == nil and live[instance] == channels then
				live[instance] = nil
			end
		end
	end)
	tween:Play()
	return tween
end

-- Stops every live tween on `instance` (call before destroying it).
function Kit.forget(instance: Instance)
	local channels = live[instance]
	live[instance] = nil
	if channels then
		for _, tween in channels do
			tween:Cancel()
		end
	end
end

-- BASICS -------------------------------------------------------------------------

-- A ScreenGui kept across respawns and out of the notch, the home bar and
-- Roblox's own buttons (`insets` defaults to CoreUISafeInsets). Not parented.
function Kit.screenGui(name: string, displayOrder: number, insets: Enum.ScreenInsets?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = displayOrder
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets or Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

-- Calls `callback` with the screen's usable height now and whenever it
-- changes (rotating a tablet, resizing the window).
function Kit.onHeight(gui: ScreenGui, callback: (height: number) -> ())
	local last = -1
	local function update()
		local height = gui.AbsoluteSize.Y
		if height > 0 and height ~= last then
			last = height
			callback(height)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

function Kit.corner(parent: GuiObject, radius: UDim?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CORNER
	corner.Parent = parent
	return corner
end

function Kit.stroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Kit.padding(parent: GuiObject, pixels: number): UIPadding
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, pixels)
	padding.PaddingBottom = UDim.new(0, pixels)
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.Parent = parent
	return padding
end

export type LabelProps = {
	name: string?,
	text: string?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	align: Enum.TextXAlignment?,
	minText: number?,
	maxText: number?,
	order: number?,
	rich: boolean?,
	stroke: boolean?, -- a dark outline, for text over the 3D world
}

-- A scaled text label that never gets smaller than minText or bigger than
-- maxText (px).
function Kit.label(parent: Instance, props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT
	label.Text = props.text or ""
	label.RichText = props.rich == true
	label.TextColor3 = props.color or Theme.Colors.text
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = props.align or Enum.TextXAlignment.Center
	label.TextStrokeTransparency = if props.stroke then 0.35 else 1
	label.Size = props.size or UDim2.fromScale(1, 1)
	label.Position = props.position or UDim2.new()
	label.AnchorPoint = props.anchor or Vector2.zero
	label.LayoutOrder = props.order or 0
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = props.minText or Theme.TEXT_MIN
	limits.MaxTextSize = props.maxText or Theme.TEXT_MAX
	limits.Parent = label
	label.Parent = parent
	return label
end

export type ButtonProps = {
	name: string?,
	text: string?,
	color: Color3?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	maxText: number?,
	rich: boolean?,
	order: number?,
}

-- A rounded text button that squashes when pressed (Press, 0.1 s).
function Kit.button(parent: Instance, props: ButtonProps): TextButton
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.AutoButtonColor = false
	button.BackgroundColor3 = props.color or Theme.Colors.button
	button.Font = Theme.FONT
	button.Text = props.text or ""
	button.RichText = props.rich == true
	button.TextColor3 = Theme.Colors.text
	button.TextScaled = true
	button.TextWrapped = true
	button.Size = props.size or UDim2.fromScale(1, 1)
	button.Position = props.position or UDim2.new()
	button.AnchorPoint = props.anchor or Vector2.zero
	button.LayoutOrder = props.order or 0
	Kit.corner(button)
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = Theme.TEXT_MIN
	limits.MaxTextSize = props.maxText or Theme.TEXT_MAX
	limits.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.Parent = button
	button.Activated:Connect(function()
		Kit.press(button)
	end)
	button.Parent = parent
	return button
end

-- ICON BUTTON (the left rail) --------------------------------------------------------

export type IconButton = {
	button: TextButton,
	setActive: (active: boolean) -> (),
	setBadge: (shown: boolean) -> (),
	setEnabled: (enabled: boolean) -> (),
	setCaption: (text: string) -> (),
}

-- A square button sized from the screen's height (13%, 44 to 80 px), with an
-- icon in it and a short caption under it. Its parent should be as tall as
-- the screen. Active = a gold outline; badge = a red dot; disabled = half
-- transparent (it still fires Activated, so the caller can say why).
function Kit.iconButton(parent: Instance, icon: string, caption: string, order: number): IconButton
	local button = Instance.new("TextButton")
	button.Name = caption
	button.AutoButtonColor = false
	button.Text = ""
	button.BackgroundColor3 = Theme.Colors.panel
	button.BackgroundTransparency = Theme.Colors.panelTransparency
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(Theme.BUTTON_HEIGHT, Theme.BUTTON_HEIGHT)
	button.LayoutOrder = order
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(Theme.MIN_TAP, Theme.MIN_TAP)
	limits.MaxSize = Vector2.new(Theme.MAX_TAP, Theme.MAX_TAP)
	limits.Parent = button
	Kit.corner(button)
	local outline = Kit.stroke(button, Theme.Colors.gold, 3)
	outline.Enabled = false

	local iconLabel = Kit.label(button, {
		name = "Icon",
		text = icon,
		size = UDim2.fromScale(0.66, 0.66),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		maxText = 48,
	})
	local captionLabel = Kit.label(button, {
		name = "Caption",
		text = caption,
		size = UDim2.fromScale(1.8, 0.34),
		position = UDim2.new(0.5, 0, 1, 2),
		anchor = Vector2.new(0.5, 0),
		minText = 10,
		maxText = 20,
		stroke = true,
	})

	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.9, 0.1)
	badge.Size = UDim2.fromScale(0.28, 0.28)
	badge.BackgroundColor3 = Theme.Colors.badge
	badge.Visible = false
	badge.ZIndex = 2
	Kit.corner(badge, UDim.new(0.5, 0))
	Kit.stroke(badge, Theme.Colors.text, 2)
	badge.Parent = button

	button.Activated:Connect(function()
		Kit.press(button)
	end)
	button.Parent = parent

	return {
		button = button,
		setActive = function(active: boolean)
			outline.Enabled = active
		end,
		setBadge = function(shown: boolean)
			if shown and not badge.Visible then
				badge.Visible = true
				Kit.pop(badge, 1.3)
			elseif not shown then
				badge.Visible = false
			end
		end,
		setEnabled = function(enabled: boolean)
			button.BackgroundTransparency = if enabled then Theme.Colors.panelTransparency else 0.55
			iconLabel.TextTransparency = if enabled then 0 else 0.5
			captionLabel.TextTransparency = if enabled then 0 else 0.5
		end,
		setCaption = function(text: string)
			captionLabel.Text = text
		end,
	}
end

-- PANEL ---------------------------------------------------------------------------------

export type Panel = {
	root: CanvasGroup,
	body: ScrollingFrame,
	show: () -> (),
	hide: () -> (),
}

-- A centred panel (70% x 75% of the screen, at most 720 x 520 px) with a
-- title, an X and a scrolling body laid out top to bottom. show() opens it
-- with a 0.25 s bounce; hide() fades it out in 0.15 s. `onClose` runs when
-- the X is pressed.
function Kit.panel(parent: Instance, name: string, title: string, onClose: () -> ()): Panel
	local root = Instance.new("CanvasGroup")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(0.7, 0.75)
	root.BackgroundColor3 = Theme.Colors.panel
	root.BackgroundTransparency = Theme.Colors.panelTransparency
	root.GroupTransparency = 1
	root.Visible = false
	root.Active = true -- taps on the panel stay on it (they would close it)
	root.ZIndex = 2
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(720, 520)
	limits.Parent = root
	Kit.corner(root, UDim.new(0.05, 0))
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.fromScale(1, 0.17)
	header.Parent = root
	Kit.label(header, {
		name = "Title",
		text = title,
		size = UDim2.fromScale(0.7, 0.7),
		position = UDim2.fromScale(0.05, 0.5),
		anchor = Vector2.new(0, 0.5),
		align = Enum.TextXAlignment.Left,
		color = Theme.Colors.gold,
		maxText = 32,
	})
	local close = Kit.button(header, {
		name = "Close",
		text = "X",
		color = Theme.Colors.stop,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -8, 0.5, 0),
		size = UDim2.fromScale(0.8, 0.8),
	})
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local closeLimits = Instance.new("UISizeConstraint")
	closeLimits.MinSize = Vector2.new(Theme.MIN_TAP, Theme.MIN_TAP)
	closeLimits.MaxSize = Vector2.new(Theme.MAX_TAP, Theme.MAX_TAP)
	closeLimits.Parent = close
	close.Activated:Connect(function()
		onClose()
	end)

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromScale(0, 0.18)
	body.Size = UDim2.fromScale(1, 0.8)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = body
	local bodyPadding = Instance.new("UIPadding")
	bodyPadding.PaddingLeft = UDim.new(0, 10)
	bodyPadding.PaddingRight = UDim.new(0, 14) -- room for the scroll bar
	bodyPadding.PaddingBottom = UDim.new(0, 10)
	bodyPadding.Parent = body

	root.Parent = parent

	local showing = false
	return {
		root = root,
		body = body,
		show = function()
			showing = true
			root.Visible = true
			if not GuiService.ReducedMotionEnabled then
				scale.Scale = 0.85
				Kit.tween(scale, "scale", Theme.Tweens.open, { Scale = 1 })
			end
			Kit.tween(root, "fade", Theme.Tweens.slide, { GroupTransparency = 0 })
		end,
		hide = function()
			showing = false
			local fade = Kit.tween(root, "fade", Theme.Tweens.close, { GroupTransparency = 1 })
			fade.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and not showing then
					root.Visible = false
				end
			end)
		end,
	}
end

-- ANIMATIONS ----------------------------------------------------------------------------

local function scaleOf(object: GuiObject): UIScale
	local existing = object:FindFirstChild("KitScale")
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "KitScale"
	scale.Parent = object
	return scale
end

-- Press: squash to 0.92 and back (0.1 s each). Every button.
function Kit.press(object: GuiObject)
	local scale = scaleOf(object)
	local down = Kit.tween(scale, "scale", Theme.Tweens.press, { Scale = 0.92 })
	down.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			Kit.tween(scale, "scale", Theme.Tweens.press, { Scale = 1 })
		end
	end)
end

-- Pop: grow to `size` (1.1) and back. Rewards, cash going up.
function Kit.pop(object: GuiObject, size: number?)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local scale = scaleOf(object)
	local up = Kit.tween(scale, "scale", Theme.Tweens.popUp, { Scale = size or 1.1 })
	up.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			Kit.tween(scale, "scale", Theme.Tweens.popDown, { Scale = 1 })
		end
	end)
end

local shakeHome: { [GuiObject]: UDim2 } = {}
local shakeToken: { [GuiObject]: {} } = {}

-- Shake: 3 px side to side for 0.15 s. "Not allowed", "can't afford". Only
-- for objects that no layout positions (a layout would undo it).
function Kit.shake(object: GuiObject)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local home = shakeHome[object] or object.Position
	shakeHome[object] = home
	local token = {}
	shakeToken[object] = token
	local step = Theme.SHAKE_SECONDS / 4
	local info = TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	task.spawn(function()
		for _, dx in { Theme.SHAKE_PIXELS, -Theme.SHAKE_PIXELS, Theme.SHAKE_PIXELS / 2 } do
			if shakeToken[object] ~= token or object.Parent == nil then
				return
			end
			Kit.tween(object, "position", info, { Position = home + UDim2.fromOffset(dx, 0) })
			task.wait(step)
		end
		if shakeToken[object] == token then
			Kit.tween(object, "position", info, { Position = home })
			shakeToken[object] = nil
			shakeHome[object] = nil
		end
	end)
end

local flashHome: { [GuiObject]: Color3 } = {}

-- Flash: the background jumps to `color` and fades back (0.35 s).
function Kit.flash(object: GuiObject, color: Color3)
	local home = flashHome[object] or object.BackgroundColor3
	flashHome[object] = home
	object.BackgroundColor3 = color
	local back = Kit.tween(object, "color", Theme.Tweens.flash, { BackgroundColor3 = home })
	back.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			flashHome[object] = nil
		end
	end)
end

return Kit
