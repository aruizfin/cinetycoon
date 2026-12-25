--!strict
-- Kit: the UI building blocks (docs/05-UI.md section 10) in the Marquee
-- Night style (D-035, docs/14-UI-STYLE.md): screens, outlined labels, candy
-- buttons, icons, the left rail's icon buttons, panels with a velvet title
-- plate, marquee bulbs, plus the animation vocabulary (press, pop, shake,
-- flash). Everything takes its colours, sizes and timings from Theme.
--
-- Sizes follow the plan's rules (section 3): containers use Scale, buttons
-- size from the screen's height with a 44 to 80 px tap target, and text is
-- scaled inside a min and max size.
--
-- A candy button is one TextButton: its own background is the face (white,
-- coloured by a UIGradient with a darker lip at the bottom), and children
-- draw the gloss, the icon and the text. Set its Text, RichText and
-- TextColor3 as usual (a child label shows them, outlined); change its
-- colours with Kit.styleButton, never with BackgroundColor3 or
-- TextTransparency.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
local IconAtlas =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("IconAtlas"))

local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}

-- Names of a candy button's parts (Kit.styleButton and Kit.highlight find them).
local FACE = "Face"
local OUTLINE = "Outline"
local GLOSS = "Gloss"
local LABEL = "Label"
local ICON = "Icon"
local ICON_TEXT = "IconText" -- an emoji in a picture's place (setIcon)
local STYLE_ATTRIBUTE = "KitStyle"

local ICON_WITH_TEXT = 0.62 -- an icon beside text: its side, per pixel of the button's height
local ICON_ALONE = 0.68 -- an icon with no text
local ICON_GAP = 0.08 -- between the left edge, the icon and the text, per pixel of height
local HIGHLIGHT_THICKNESS = 3.5 -- px: a picked card's or chip's gold outline
local PANEL_EDGE = 6 -- px a panel grown to fit (Kit.panel's fit) keeps from the screen's edges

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

-- The colours of a face from `top` to `bottom`; with `lip`, the bottom
-- Theme.LIP of it is that darker colour (a candy button's 3D edge).
function Kit.faceColors(top: Color3, bottom: Color3, lip: Color3?): ColorSequence
	if lip == nil then
		return ColorSequence.new(top, bottom)
	end
	local edge = 1 - Theme.LIP
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(edge - 0.002, bottom),
		ColorSequenceKeypoint.new(edge, lip),
		ColorSequenceKeypoint.new(1, lip),
	})
end

-- Gives `object` a top-to-bottom gradient face: its background turns white
-- so the colours show as they are. Reuses the face it already has.
function Kit.gradient(object: GuiObject, top: Color3, bottom: Color3, lip: Color3?): UIGradient
	local existing = object:FindFirstChild(FACE)
	local face: UIGradient
	if existing and existing:IsA("UIGradient") then
		face = existing
	else
		face = Instance.new("UIGradient")
		face.Name = FACE
		face.Rotation = 90 -- top to bottom
		face.Parent = object
	end
	object.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Color = Kit.faceColors(top, bottom, lip)
	return face
end

-- The Marquee Night surface on a Frame: a gradient face, round corners and
-- a plum outline (Theme.OUTLINE px unless `outline`).
function Kit.surface(
	object: GuiObject,
	top: Color3,
	bottom: Color3,
	radius: UDim?,
	outline: number?
): UIStroke
	object.BackgroundTransparency = 0
	object.BorderSizePixel = 0
	Kit.gradient(object, top, bottom)
	Kit.corner(object, radius)
	local stroke = Kit.stroke(object, Theme.Colors.ink, outline or Theme.OUTLINE)
	stroke.Name = OUTLINE
	return stroke
end

-- An outline round `label`'s letters (plum unless `color`), about a tenth
-- of their height, so white text reads on any face and over the 3D world.
-- `maxText` is the most px the letters can be.
function Kit.outline(label: GuiObject, maxText: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TextOutline"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = color or Theme.Colors.ink
	local function fit()
		local size = math.min(label.AbsoluteSize.Y, maxText)
		local thickness = math.clamp(math.floor(size * 0.18) / 2, 1, 3) -- 9% of the letters, in half px
		if stroke.Thickness ~= thickness then
			stroke.Thickness = thickness
		end
	end
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	stroke.Parent = label
	return stroke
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
	-- A plum outline round the letters (Kit.outline): white text on a
	-- coloured face, and any text over the 3D world.
	stroke: boolean?,
	-- "title": Theme.TITLE_FONT (Luckiest Guy; write the text in CAPITALS).
	-- Default "body": Theme.FONT.
	font: ("title" | "body")?,
}

-- A scaled text label that never gets smaller than minText or bigger than
-- maxText (px).
function Kit.label(parent: Instance, props: LabelProps): TextLabel
	local maxText = props.maxText or Theme.TEXT_MAX
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundTransparency = 1
	label.Font = if props.font == "title" then Theme.TITLE_FONT else Theme.FONT
	label.Text = props.text or ""
	label.RichText = props.rich == true
	label.TextColor3 = props.color or Theme.Colors.text
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = props.align or Enum.TextXAlignment.Center
	label.Size = props.size or UDim2.fromScale(1, 1)
	label.Position = props.position or UDim2.new()
	label.AnchorPoint = props.anchor or Vector2.zero
	label.LayoutOrder = props.order or 0
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = props.minText or Theme.TEXT_MIN
	limits.MaxTextSize = maxText
	limits.Parent = label
	if props.stroke then
		Kit.outline(label, maxText)
	end
	label.Parent = parent
	return label
end

-- ICONS ---------------------------------------------------------------------------------

export type IconProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	rotation: number?, -- degrees, clockwise ("arrow" points down; 90 points it left)
}

-- Icon `icon` as text: its emoji stand-in (Theme.Emoji), or as it is.
local function iconText(icon: string): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Font = Theme.FONT
	text.Text = Theme.Emoji[icon] or icon
	text.TextColor3 = Theme.Colors.text
	text.TextScaled = true
	return text
end

-- Icon `icon` (an IconAtlas name): an ImageLabel cut from its atlas page, or,
-- until that page is uploaded, its emoji stand-in (Theme.Emoji) as text. A
-- name with no icon shows as it is, so an emoji works too.
function Kit.icon(parent: Instance, icon: string, props: IconProps?): GuiObject
	local options: IconProps = props or {}
	local image, x, y = IconAtlas.find(icon)
	local object: GuiObject
	if image ~= nil and image ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Image = image
		picture.ImageRectOffset = Vector2.new(x, y)
		picture.ImageRectSize = Vector2.new(IconAtlas.CELL, IconAtlas.CELL)
		picture.ScaleType = Enum.ScaleType.Fit
		object = picture
	else
		object = iconText(icon)
	end
	object.Name = options.name or ICON
	object.Size = options.size or UDim2.fromScale(1, 1)
	object.Position = options.position or UDim2.new()
	object.AnchorPoint = options.anchor or Vector2.zero
	object.LayoutOrder = options.order or 0
	object.Rotation = options.rotation or 0
	object:SetAttribute(ICON, icon)
	object.Parent = parent
	return object
end

-- Changes the icon an object from Kit.icon shows. Where it shows pictures, an
-- icon with none (an emoji) comes as text in the picture's place.
function Kit.setIcon(object: GuiObject, icon: string)
	if object:GetAttribute(ICON) == icon then
		return
	end
	object:SetAttribute(ICON, icon)
	if object:IsA("ImageLabel") then
		local image, x, y = IconAtlas.find(icon)
		local picture = image or ""
		object.Image = picture
		object.ImageRectOffset = Vector2.new(x, y)
		local old = object:FindFirstChild(ICON_TEXT)
		if old then
			old:Destroy()
		end
		if picture == "" then
			local text = iconText(icon)
			text.Name = ICON_TEXT
			text.Size = UDim2.fromScale(1, 1)
			text.ZIndex = object.ZIndex
			text.Parent = object
		end
	elseif object:IsA("TextLabel") then
		object.Text = Theme.Emoji[icon] or icon
	end
end

-- CANDY BUTTONS ------------------------------------------------------------------------

export type ButtonProps = {
	name: string?,
	text: string?,
	style: Theme.ButtonStyle?, -- its colours (Theme.Buttons); default "plain"
	color: Color3?, -- instead of a style: a face of this colour (a paint swatch)
	icon: string?, -- an IconAtlas icon left of the text, or alone with no text
	font: ("title" | "body")?, -- default "title": shown in CAPITALS
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	maxText: number?,
	rich: boolean?,
	order: number?,
}

local function applyColors(button: GuiObject, colors: Theme.ButtonColors, gloss: boolean)
	local face = button:FindFirstChild(FACE)
	if face and face:IsA("UIGradient") then
		face.Color = Kit.faceColors(colors.top, colors.bottom, colors.lip)
	end
	local shine = button:FindFirstChild(GLOSS)
	if shine and shine:IsA("GuiObject") then
		shine.Visible = gloss
	end
	if button:IsA("TextButton") then
		button.TextColor3 = colors.text -- the label shows it
	end
end

-- Gives a candy button (Kit.button) the colours of `style`.
function Kit.styleButton(button: GuiObject, style: Theme.ButtonStyle)
	if button:GetAttribute(STYLE_ATTRIBUTE) == style then
		return
	end
	button:SetAttribute(STYLE_ATTRIBUTE, style)
	applyColors(button, Theme.Buttons[style], style ~= "disabled" and style ~= "light")
end

-- Gives a candy button a face of `color` (Theme.candy).
function Kit.colorButton(button: GuiObject, color: Color3)
	local key = `#{color:ToHex()}`
	if button:GetAttribute(STYLE_ATTRIBUTE) == key then
		return
	end
	button:SetAttribute(STYLE_ATTRIBUTE, key)
	applyColors(button, Theme.candy(color), true)
end

-- A gold outline round a candy button, card or chip that is picked (or back
-- to plum with `on` false).
function Kit.highlight(object: GuiObject, on: boolean)
	local outline = object:FindFirstChild(OUTLINE)
	if outline and outline:IsA("UIStroke") then
		outline.Color = if on then Theme.Colors.gold else Theme.Colors.ink
		outline.Thickness = if on then HIGHLIGHT_THICKNESS else Theme.OUTLINE
	end
end

-- A rounded "candy" button: a gradient face with a gloss, a darker 3D lip
-- at the bottom and a plum outline, with outlined text (and an icon). It
-- squashes when pressed (Press, 0.1 s) and clicks quietly (Audio.ui.tap).
function Kit.button(parent: Instance, props: ButtonProps): TextButton
	local maxText = props.maxText or Theme.TEXT_MAX
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1) -- the Face gradient colours it
	button.BorderSizePixel = 0
	button.Font = Theme.TITLE_FONT
	button.Text = props.text or ""
	button.RichText = props.rich == true
	button.TextTransparency = 1 -- the Label child shows the text, outlined and over the gloss
	button.Size = props.size or UDim2.fromScale(1, 1)
	button.Position = props.position or UDim2.new()
	button.AnchorPoint = props.anchor or Vector2.zero
	button.LayoutOrder = props.order or 0
	Kit.corner(button)
	local outline = Kit.stroke(button, Theme.Colors.ink, Theme.OUTLINE)
	outline.Name = OUTLINE
	local face = Instance.new("UIGradient")
	face.Name = FACE
	face.Rotation = 90
	face.Parent = button

	local gloss = Instance.new("Frame")
	gloss.Name = GLOSS
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.72
	gloss.BorderSizePixel = 0
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.fromScale(0.5, 0.08)
	gloss.Size = UDim2.fromScale(0.84, 0.28)
	gloss.Parent = button
	Kit.corner(gloss, UDim.new(0.5, 0))

	local icon: GuiObject? = nil
	if props.icon then
		local made = Kit.icon(button, props.icon, { name = ICON })
		made.SizeConstraint = Enum.SizeConstraint.RelativeYY
		made.ZIndex = 2
		icon = made
	end

	local label = Instance.new("TextLabel")
	label.Name = LABEL
	label.BackgroundTransparency = 1
	label.Font = if props.font == "body" then Theme.FONT else Theme.TITLE_FONT
	label.TextScaled = true
	label.TextWrapped = true
	label.ZIndex = 3
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = Theme.TEXT_MIN
	limits.MaxTextSize = maxText
	limits.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.06, 0)
	padding.Parent = label
	Kit.outline(label, maxText)
	label.Parent = button

	local faceShare = 1 - Theme.LIP -- the label and icon sit on the face, above the lip
	-- Where the icon and the text go. Uses the button's height-to-width
	-- ratio, which a press (UIScale) does not change.
	local function layout()
		local hasText = button.Text ~= ""
		local width = button.AbsoluteSize.X
		local ratio = if width > 0 then button.AbsoluteSize.Y / width else 0
		local current = icon
		if current == nil then
			label.Position = UDim2.new()
			label.Size = UDim2.fromScale(1, faceShare)
		elseif hasText then
			current.AnchorPoint = Vector2.new(0, 0.5)
			current.Position = UDim2.fromScale(ratio * ICON_GAP, faceShare / 2)
			current.Size = UDim2.fromScale(ICON_WITH_TEXT, ICON_WITH_TEXT)
			local left = ratio * (ICON_GAP + ICON_WITH_TEXT)
			label.Position = UDim2.fromScale(left, 0)
			label.Size = UDim2.fromScale(math.max(1 - left, 0), faceShare)
		else
			current.AnchorPoint = Vector2.new(0.5, 0.5)
			current.Position = UDim2.fromScale(0.5, faceShare / 2)
			current.Size = UDim2.fromScale(ICON_ALONE, ICON_ALONE)
		end
	end

	-- The label shows the button's Text, RichText and TextColor3, so code
	-- can keep setting those on the button.
	local function mirror()
		local text = button.Text
		label.RichText = button.RichText
		label.Text = if button.RichText or label.Font ~= Theme.TITLE_FONT then text else string.upper(text)
		label.TextColor3 = button.TextColor3
		label.Visible = text ~= ""
		layout()
	end
	button:GetPropertyChangedSignal("Text"):Connect(mirror)
	button:GetPropertyChangedSignal("RichText"):Connect(mirror)
	button:GetPropertyChangedSignal("TextColor3"):Connect(mirror)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local color = props.color
	if color then
		Kit.colorButton(button, color)
	else
		Kit.styleButton(button, props.style or "plain")
	end
	mirror()

	button.Activated:Connect(function()
		Kit.press(button)
		SoundBank.playClick(Audio.ui.tap) -- a quiet click (D-063)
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
	setLocked: (locked: boolean) -> (),
}

-- A square candy button sized from the screen's height (13%, 44 to 80 px),
-- with an icon (an IconAtlas name) in it and a short caption under it. Its
-- parent should be as tall as the screen. Active = gold; badge = a red "!";
-- disabled = grey (it still fires Activated, so the caller can say why);
-- locked = a padlock on its corner.
function Kit.iconButton(parent: Instance, icon: string, caption: string, order: number): IconButton
	local button = Kit.button(parent, { name = caption, icon = icon, order = order })
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(Theme.BUTTON_HEIGHT, Theme.BUTTON_HEIGHT)
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(Theme.MIN_TAP, Theme.MIN_TAP)
	limits.MaxSize = Vector2.new(Theme.MAX_TAP, Theme.MAX_TAP)
	limits.Parent = button

	local captionLabel = Kit.label(button, {
		name = "Caption",
		text = string.upper(caption),
		size = UDim2.fromScale(1.8, 0.3),
		position = UDim2.new(0.5, 0, 1, 3),
		anchor = Vector2.new(0.5, 0),
		minText = 10,
		maxText = 18,
		stroke = true,
		font = "title",
	})

	-- A red "!" on the top right corner: something to do inside.
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.9, 0.1)
	badge.Size = UDim2.fromScale(0.36, 0.36)
	badge.Visible = false
	badge.ZIndex = 4
	Kit.gradient(badge, Color3.fromRGB(255, 107, 107), Theme.Colors.badge)
	Kit.corner(badge, UDim.new(0.5, 0))
	Kit.stroke(badge, Theme.Colors.text, 2)
	local mark = Kit.label(badge, {
		name = "Mark",
		text = "!",
		size = UDim2.fromScale(0.8, 0.8),
		position = UDim2.fromScale(0.5, 0.55),
		anchor = Vector2.new(0.5, 0.5),
		minText = 8,
		maxText = 20,
		stroke = true,
		font = "title",
	})
	mark.ZIndex = 5
	badge.Parent = button

	local lock = Kit.icon(button, "lock", {
		name = "Lock",
		size = UDim2.fromScale(0.44, 0.44),
		position = UDim2.fromScale(0.88, 0.12),
		anchor = Vector2.new(0.5, 0.5),
	})
	lock.Visible = false
	lock.ZIndex = 4

	local active = false
	local enabled = true
	local function restyle()
		Kit.styleButton(button, if not enabled then "disabled" elseif active then "gold" else "plain")
	end

	return {
		button = button,
		setActive = function(value: boolean)
			active = value
			restyle()
		end,
		setBadge = function(shown: boolean)
			if shown and not badge.Visible then
				badge.Visible = true
				Kit.pop(badge, 1.3)
			elseif not shown then
				badge.Visible = false
			end
		end,
		setEnabled = function(value: boolean)
			enabled = value
			restyle()
			captionLabel.TextTransparency = if value then 0 else 0.35
		end,
		setCaption = function(text: string)
			captionLabel.Text = string.upper(text)
		end,
		setLocked = function(locked: boolean)
			lock.Visible = locked
		end,
	}
end

-- MARQUEE BULBS --------------------------------------------------------------------------
-- Rows of little lights, like a cinema marquee. Every other one is lit and
-- they swap every Theme.BULB_SECONDS (a chase), only while what they belong
-- to is showing. One loop runs them all.

type Marquee = {
	bulbs: { Frame },
	watch: GuiObject,
}

local marquees: { Marquee } = {}
local chasing = false

local function chase()
	local lit = false
	while #marquees > 0 do
		lit = not lit
		for index = #marquees, 1, -1 do
			local marquee = marquees[index]
			if marquee.watch.Parent == nil then
				table.remove(marquees, index) -- destroyed
			elseif marquee.watch.Visible then
				for number, bulb in marquee.bulbs do
					local on = GuiService.ReducedMotionEnabled or ((number % 2 == 0) == lit)
					bulb.BackgroundColor3 = if on then Theme.Colors.bulb else Theme.Colors.bulbDim
				end
			end
		end
		task.wait(Theme.BULB_SECONDS)
	end
	chasing = false
end

export type BulbProps = {
	count: number,
	y: number, -- where their middles sit, as a share of the parent's height (0 = its top edge)
	size: number, -- their diameter, as a share of the parent's HEIGHT
	from: number?, -- the first one's middle, as a share of the width (default 0.05)
	to: number?, -- the last one's (default 0.95)
	watch: GuiObject?, -- they chase while this is Visible (default: the parent)
}

-- A row of marquee bulbs across `parent`.
function Kit.bulbs(parent: GuiObject, props: BulbProps): { Frame }
	local from = props.from or 0.05
	local to = props.to or 0.95
	local bulbs: { Frame } = {}
	for number = 1, props.count do
		local bulb = Instance.new("Frame")
		bulb.Name = "Bulb"
		bulb.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = if props.count > 1 then from + (to - from) * (number - 1) / (props.count - 1) else 0.5
		bulb.Position = UDim2.fromScale(x, props.y)
		bulb.SizeConstraint = Enum.SizeConstraint.RelativeYY
		bulb.Size = UDim2.fromScale(props.size, props.size)
		bulb.BackgroundColor3 = Theme.Colors.bulb
		bulb.BorderSizePixel = 0
		bulb.ZIndex = 2
		Kit.corner(bulb, UDim.new(0.5, 0))
		Kit.stroke(bulb, Theme.Colors.bulbRing, 1.5)
		bulb.Parent = parent
		table.insert(bulbs, bulb)
	end
	table.insert(marquees, { bulbs = bulbs, watch = props.watch or parent })
	if not chasing then
		chasing = true
		task.spawn(chase)
	end
	return bulbs
end

-- PANEL ---------------------------------------------------------------------------------

export type Panel = {
	root: CanvasGroup,
	body: ScrollingFrame,
	show: () -> (),
	hide: () -> (),
	fit: (bodyHeight: number?) -> (),
}

-- A centred panel (70% x 75% of the screen, at most 720 x 520 px): a purple
-- board with a red velvet title plate and marquee bulbs over its top edge, a
-- red X on its top right corner and a scrolling body laid out top to bottom.
-- show() opens it with a 0.25 s bounce; hide() fades it out in 0.15 s.
-- `onClose` runs when the X is pressed. fit(h) asks for a body h px tall
-- (its content and padding): when that is taller than usual, the board
-- grows down to the screen's bottom edge, then up, to show it whole, never
-- past the screen (the rest scrolls); fit(nil) goes back to the usual size
-- (playtest 2026-12-09, finding 9: on a 1530 x 607 window the Upgrades
-- board cut off its bottom row of buttons).
function Kit.panel(parent: Instance, name: string, title: string, onClose: () -> ()): Panel
	-- The root is a CanvasGroup, so the whole panel fades as one. A
	-- CanvasGroup clips what it holds, so it is a little bigger than the
	-- board: the plate and the X stick out over the board's edges.
	local root = Instance.new("CanvasGroup")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.52)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Visible = false
	root.Active = true -- taps on the panel stay on it (they would close it)
	root.ZIndex = 2
	local limits = Instance.new("UISizeConstraint")
	limits.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local board = Instance.new("Frame")
	board.Name = "Board"
	Kit.surface(board, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0, 18), Theme.BOARD_OUTLINE)
	board.Parent = root
	-- A thin light line just inside the edge.
	local inner = Instance.new("Frame")
	inner.Name = "InnerLine"
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromOffset(5, 5)
	inner.Size = UDim2.new(1, -10, 1, -10)
	inner.Parent = board
	Kit.corner(inner, UDim.new(0, 14))
	local line = Kit.stroke(inner, Theme.Colors.innerLine, 1.5)
	line.Transparency = 0.82

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.ZIndex = 3
	Kit.surface(
		plate,
		Theme.Colors.velvetTop,
		Theme.Colors.velvetBottom,
		UDim.new(0.3, 0),
		Theme.BOARD_OUTLINE
	)
	local plateLimits = Instance.new("UISizeConstraint")
	plateLimits.MinSize = Vector2.new(160, 0)
	plateLimits.MaxSize = Vector2.new(400, math.huge)
	plateLimits.Parent = plate
	plate.Parent = root
	Kit.bulbs(plate, { count = 11, y = 0.17, size = 0.13, from = 0.06, to = 0.94, watch = root })
	Kit.bulbs(plate, { count = 11, y = 0.83, size = 0.13, from = 0.06, to = 0.94, watch = root })
	local titleLabel = Kit.label(plate, {
		name = "Title",
		text = string.upper(title),
		size = UDim2.fromScale(0.86, 0.46),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		maxText = 34,
		stroke = true,
		font = "title",
	})
	titleLabel.ZIndex = 4

	local close = Kit.button(root, {
		name = "Close",
		style = "stop",
		icon = "close",
		anchor = Vector2.new(0.5, 0.5),
	})
	close.ZIndex = 4
	close.Activated:Connect(function()
		onClose()
	end)

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.Colors.textDim
	body.ZIndex = 2
	body.Parent = board
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = body
	local bodyPadding = Instance.new("UIPadding")
	bodyPadding.PaddingTop = UDim.new(0, 4)
	bodyPadding.PaddingLeft = UDim.new(0, 12)
	bodyPadding.PaddingRight = UDim.new(0, 16) -- room for the scroll bar
	bodyPadding.PaddingBottom = UDim.new(0, 12)
	bodyPadding.Parent = body

	local wantedBody: number? = nil -- fit's ask, in px
	local lastHeight: number? = nil

	-- Sizes from the screen's height: the plate and the X, and the room the
	-- root keeps round the board for them.
	local function resize(height: number)
		lastHeight = height
		local plateHeight = math.floor(math.clamp(height * 0.13, 40, 76))
		local closeSize = math.floor(math.clamp(height * 0.11, Theme.MIN_TAP, 60))
		local top = math.max(plateHeight, closeSize) // 2 + 2
		local side = closeSize // 2 + 2
		local bottom = 4
		local bodyTop = plateHeight // 2 + 8
		root.Size = UDim2.new(0.7, 2 * side, 0.75, top + bottom)
		root.Position = UDim2.fromScale(0.5, 0.52)
		limits.MaxSize = Vector2.new(720 + 2 * side, 520 + top + bottom)
		-- Grown to fit (fit): down to the screen's bottom edge first, so the
		-- plate stays put while it can, then up.
		local wanted = wantedBody
		if wanted then
			local usual = math.min(height * 0.75, 520) + top + bottom
			local grown = math.min(top + bottom + bodyTop + wanted + 6, height - 2 * PANEL_EDGE)
			if grown > usual then
				local usualTop = height * 0.52 - usual / 2
				local topY = math.max(PANEL_EDGE, math.min(usualTop, height - PANEL_EDGE - grown))
				root.Size = UDim2.new(0.7, 2 * side, 0, grown)
				root.Position = UDim2.new(0.5, 0, 0, topY + grown / 2)
				limits.MaxSize = Vector2.new(720 + 2 * side, grown)
			end
		end
		board.Position = UDim2.fromOffset(side, top)
		board.Size = UDim2.new(1, -2 * side, 1, -(top + bottom))
		plate.Position = UDim2.new(0.5, 0, 0, top)
		plate.Size = UDim2.new(0.5, 0, 0, plateHeight)
		close.Position = UDim2.new(1, -side, 0, top)
		close.Size = UDim2.fromOffset(closeSize, closeSize)
		body.Position = UDim2.fromOffset(0, bodyTop)
		body.Size = UDim2.new(1, 0, 1, -(bodyTop + 6))
	end
	local screen = if parent:IsA("ScreenGui") then parent else parent:FindFirstAncestorOfClass("ScreenGui")
	if screen then
		Kit.onHeight(screen, resize)
	else
		resize(600)
	end

	root.Parent = parent

	local showing = false
	return {
		root = root,
		body = body,
		fit = function(bodyHeight: number?)
			local before = wantedBody
			if bodyHeight == before or (bodyHeight and before and math.abs(bodyHeight - before) < 1) then
				return
			end
			wantedBody = bodyHeight
			local height = lastHeight
			if height then
				resize(height)
			end
		end,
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

-- Flash: the background jumps to `color` and fades back (0.35 s). On a
-- gradient face (white background) it tints the face.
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
