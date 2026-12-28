--!strict
-- Kit: the UI building blocks (docs/05-UI.md section 10) in the game's style
-- (D-104, docs/14-UI-STYLE.md): screens, labels, plates and cards, keys you
-- push in, icons, tags and notes, the left rail's buttons, menus in a red
-- frame under a lit sign, marquee bulbs, plus the animation vocabulary (pop,
-- shake, flash).
-- Everything takes its colours, sizes and timings from Theme.
--
-- What things are made of: Kit.plate puts a rendered piece (Logic/Skin: a
-- card, a ticket, a key) on a GuiObject. The piece is a child called "Skin",
-- under everything else in the object, that reaches a little past it (its
-- shadow). Until the pieces' picture has loaded, the object shows the same
-- shape in plain colours, so nothing waits for it. Give an object with a
-- piece no layout and no padding of its own (they would move the piece too):
-- put those on a Frame inside it.
--
-- Sizes follow the plan's rules (section 3): containers use Scale, buttons
-- size from the screen's height with a 44 to 80 px tap target, and text is
-- scaled inside a min and max size.
--
-- A key (Kit.button) is one TextButton. Set its Text, RichText and TextColor3
-- as usual (a child label shows them, on the key's face); change its colours
-- with Kit.styleButton, never with BackgroundColor3 or TextTransparency.
-- Kit.fillButton turns part of a key into another colour: how much of a grey
-- key's price you have, how long you have held one down (Ui/PromptKey).

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local IconAtlas = require(Shared:WaitForChild("Logic"):WaitForChild("IconAtlas"))
local Skin = require(Shared:WaitForChild("Logic"):WaitForChild("Skin"))
local TextFit = require(Shared:WaitForChild("Logic"):WaitForChild("TextFit"))

local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}

-- Names of the parts Kit gives an object (it finds them again by name).
local FACE = "Face" -- the plain look's colours
local OUTLINE = "Outline" -- the plain look's edge, and the gold ring of what is picked
local SKIN = "Skin" -- the rendered piece
local PLAIN = "Plain" -- a child only the plain look needs: the piece has it painted on
local LABEL = "Label"
local ICON = "Icon"
local LETTERS = "TextOutline"
local FILL = "Fill" -- the part of a key in another colour (Kit.fillButton)
local PIECE_ATTRIBUTE = "KitPiece"
local TINT_ATTRIBUTE = "KitTint"
local STYLE_ATTRIBUTE = "KitStyle"
local THICK_ATTRIBUTE = "KitThick" -- its edges are as thick as on something this tall, px (nil: its own height)

local ICON_WITH_TEXT = 0.8 -- an icon beside text: its side, per pixel of the key's height
local ICON_ALONE = 0.68 -- an icon with no text
local ICON_GAP = 0.1 -- between the icon and the text, per pixel of height
local STACK_ICON = 0.66 -- an icon over its words: its side, per pixel of the face's height...
local STACK_ICON_AT = 0.02 -- ...how far under the face's top edge it starts...
local STACK_TEXT = 0.36 -- ...the words' line...
local STACK_TEXT_OFF = 0.02 -- ...and how far over the bottom edge that ends
local KEY_SIDE = 0.18 -- a key's rounded ends, which its words keep off, per pixel of height
local KEY_TEXT = 0.64 -- the words' line on a key, so its capitals are a third of the key: they need room round them
local KEY_EDGE = 0.035 -- the thin edge round white words on a coloured key, per pixel of them
local KEY_RISE = 0.055 -- how far a key comes up to meet the mouse, per pixel of height
local KEY_DOWN_SECONDS = 0.09 -- a pushed key stays in at least this long, so a quick tap shows
local RAIL_ICON = 1.16 -- a rail button's icon, per pixel of its tap target
local TOY_NEAR = 1.1 -- how much an icon you tap grows under the mouse, and while its menu is open
local HIGHLIGHT_THICKNESS = 3.5 -- px: a picked thing's gold ring
local PANEL_EDGE = 6 -- px a panel grown to fit (Kit.panel's fit) keeps from the screen's edges
local LOAD_AGAIN_SECONDS = { 5, 15, 45 } -- the pieces' picture didn't load: when to try again
local FIT_SLACK = 0.02 -- how much a thing's size may change before its piece is fitted again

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
	-- Once, not Connect: this function holds the tween and the tween's event
	-- holds the function, so a connection left open keeps both in memory for
	-- good (every sale's pop did, until the last playthrough before the beta).
	tween.Completed:Once(function()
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

-- Puts `object` in a box of its parent (px from its top left corner), held
-- by its middle: it grows evenly when it pops (Kit.pop), and its edges stay
-- on whole pixels.
function Kit.box(object: GuiObject, x: number, y: number, width: number, height: number)
	local middleX, middleY = width // 2, height // 2
	object.AnchorPoint =
		Vector2.new(if width > 0 then middleX / width else 0.5, if height > 0 then middleY / height else 0.5)
	object.Position = UDim2.fromOffset(x + middleX, y + middleY)
	object.Size = UDim2.fromOffset(width, height)
end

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

-- PIECES ---------------------------------------------------------------------------

local pageShown = false -- the pieces' picture has loaded
local pageAsked = false
local pageGivenUp = false
local plainOnes: { [GuiObject]: RBXScriptConnection } = {} -- wait for it, in their plain look

-- Its size on the screen, but not counting a pop (Kit.pop), which grows it
-- and everything in it together.
local function restingSize(object: GuiObject): Vector2
	local pop = object:FindFirstChild("KitScale")
	if pop and pop:IsA("UIScale") and pop.Scale > 0 then
		return object.AbsoluteSize / pop.Scale
	end
	return object.AbsoluteSize
end

-- Lays `object`'s piece over it: as big as the object, its shadow outside,
-- and `lift` (a share of its height) higher. In shares of the object, so
-- they stay together while a menu bounces open.
local function fitPiece(object: GuiObject, skin: ImageLabel, lift: number?)
	local name = object:GetAttribute(PIECE_ATTRIBUTE)
	local size = restingSize(object)
	if type(name) ~= "string" or size.X < 1 or size.Y < 1 then
		return -- not on screen yet
	end
	local thick = object:GetAttribute(THICK_ATTRIBUTE)
	local placed = Skin.place(name, size.X, size.Y, if type(thick) == "number" then thick else nil)
	if placed == nil then
		return
	end
	skin.SliceScale = placed.scale
	skin.Position = UDim2.fromScale(-placed.left / size.X, -placed.top / size.Y - (lift or 0))
	skin.Size =
		UDim2.fromScale(1 + (placed.left + placed.right) / size.X, 1 + (placed.top + placed.bottom) / size.Y)
end

-- Cuts piece `name` out of the page for `picture` to show.
local function cutPiece(picture: ImageLabel, name: string)
	local piece = Skin.PIECES[name]
	if piece == nil then
		return
	end
	local rect, slice = piece.rect, piece.slice
	picture.ImageRectOffset = Vector2.new(rect[1], rect[2])
	picture.ImageRectSize = Vector2.new(rect[3], rect[4])
	if slice then
		picture.ScaleType = Enum.ScaleType.Slice
		picture.SliceCenter = Rect.new(slice[1], slice[2], rect[3] - slice[3], rect[4] - slice[4])
	else
		picture.ScaleType = Enum.ScaleType.Stretch
	end
end

local function skinOf(object: Instance): ImageLabel?
	local skin = object:FindFirstChild(SKIN)
	return if skin and skin:IsA("ImageLabel") then skin else nil
end

-- What colours an object's piece (Kit.paper, a paint swatch): white leaves
-- it as it is.
local function tintOf(object: Instance): Color3
	local tint = object:GetAttribute(TINT_ATTRIBUTE)
	return if typeof(tint) == "Color3" then tint else Color3.new(1, 1, 1)
end

local function tintPiece(object: GuiObject, tint: Color3)
	object:SetAttribute(TINT_ATTRIBUTE, tint)
	local skin = skinOf(object)
	if skin then
		skin.ImageColor3 = tint
	end
end

-- Puts `object`'s piece on it, in place of its plain look.
local function wear(object: GuiObject)
	local name = object:GetAttribute(PIECE_ATTRIBUTE)
	if type(name) ~= "string" or skinOf(object) then
		return
	end
	local skin = Instance.new("ImageLabel")
	skin.Name = SKIN
	skin.BackgroundTransparency = 1
	skin.Image = Skin.PAGE
	skin.ImageTransparency = object.BackgroundTransparency
	skin.ImageColor3 = tintOf(object)
	skin.ZIndex = -1 -- under everything in the object
	cutPiece(skin, name)
	fitPiece(object, skin)
	skin.Parent = object

	object.BackgroundTransparency = 1
	local outline = object:FindFirstChild(OUTLINE)
	if outline and outline:IsA("UIStroke") then
		outline.Enabled = false
	end
	local plain = object:FindFirstChild(PLAIN)
	if plain and plain:IsA("GuiObject") then
		plain.Visible = false
	end
	-- A bubble over a guest's head changes size with every step the camera
	-- takes: its piece is fitted again only when the difference would show.
	local fitted = object.AbsoluteSize
	object:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local size = object.AbsoluteSize
		local dx, dy = math.abs(size.X - fitted.X), math.abs(size.Y - fitted.Y)
		if dx > fitted.X * FIT_SLACK or dy > fitted.Y * FIT_SLACK then
			fitted = size
			fitPiece(object, skin)
		end
	end)
	-- Code that fades the object's background fades its piece.
	object:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		local wanted = object.BackgroundTransparency
		if wanted < 1 then
			skin.ImageTransparency = wanted
			object.BackgroundTransparency = 1
		end
	end)
end

-- Loads the pieces' picture, once, and then puts every piece on. When it
-- can't load, everything keeps its plain look.
local function loadPage()
	if pageAsked then
		return
	end
	pageAsked = true
	task.spawn(function()
		for try = 1, #LOAD_AGAIN_SECONDS + 1 do
			if try > 1 then
				task.wait(LOAD_AGAIN_SECONDS[try - 1])
			end
			local probe = Instance.new("ImageLabel")
			probe.Image = Skin.PAGE
			pcall(function()
				ContentProvider:PreloadAsync({ probe }, function(_: string, status: Enum.AssetFetchStatus)
					pageShown = pageShown or status == Enum.AssetFetchStatus.Success
				end)
			end)
			probe:Destroy()
			if pageShown then
				for object, watch in plainOnes do
					watch:Disconnect()
					wear(object)
				end
				break
			end
		end
		pageGivenUp = not pageShown
		table.clear(plainOnes)
	end)
end

-- Gives `object`, drawn in its plain look, the piece `name`.
local function dress(object: GuiObject, name: string)
	local before = object:GetAttribute(PIECE_ATTRIBUTE)
	if before == name then
		return
	end
	object:SetAttribute(PIECE_ATTRIBUTE, name)
	local skin = skinOf(object)
	if skin then
		cutPiece(skin, name)
		fitPiece(object, skin)
	elseif pageShown then
		wear(object)
	elseif before == nil and Skin.PAGE ~= "" and not pageGivenUp then
		plainOnes[object] = object.Destroying:Once(function()
			plainOnes[object] = nil -- gone before the picture came
		end)
		loadPage()
	end
end

-- The colours of a face from `top` to `bottom`; with `lip`, the bottom
-- Theme.LIP of it is that darker colour (a plain key's front edge).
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
-- so the colours show as they are. Reuses the face it already has. On an
-- object made of a piece, the colours pick the piece (Theme.pieceOf).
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
	if object:GetAttribute(PIECE_ATTRIBUTE) ~= nil then
		local piece = Theme.pieceOf(top, bottom)
		if piece then
			dress(object, piece)
		end
	end
	return face
end

-- A plain shape's corners and edge: the ones it has, or new ones.
local function shape(object: GuiObject, corner: UDim, edge: Color3, thickness: number): UIStroke
	local round = object:FindFirstChildOfClass("UICorner") or Kit.corner(object)
	round.CornerRadius = corner
	local existing = object:FindFirstChild(OUTLINE)
	local outline: UIStroke
	if existing and existing:IsA("UIStroke") then
		outline = existing
		outline.Color = edge
		outline.Thickness = thickness
	else
		outline = Kit.stroke(object, edge, thickness)
		outline.Name = OUTLINE
	end
	return outline
end

-- Makes `object` out of the rendered piece `name` (Logic/Skin): "card",
-- "ticket", "plaque", "frame", "chip_go"... Call it again to change the
-- piece. Its colours, corners and edge come with it (Theme.Plates).
function Kit.plate(object: GuiObject, name: string)
	if object:GetAttribute(PIECE_ATTRIBUTE) == name then
		return
	end
	local plain = Theme.Plates[name]
	if plain and skinOf(object) == nil then
		object.BackgroundTransparency = 0
		object.BorderSizePixel = 0
		object.BackgroundColor3 = Color3.new(1, 1, 1)
		shape(object, plain.corner, plain.edge, plain.thickness)
		Kit.gradient(object, plain.top, plain.bottom)
	end
	dress(object, name)
end

-- Makes `object` a plate in the colours from `top` to `bottom`, which say
-- what it is (Theme.pieceOf): Colors.cardTop to cardBottom is card stock,
-- Buttons.go's are a green tag. `radius` and `outline` are its plain look's
-- corners and edge. Colours that are no piece stay a plain shape.
function Kit.surface(
	object: GuiObject,
	top: Color3,
	bottom: Color3,
	radius: UDim?,
	outline: number?
): UIStroke
	local piece = Theme.pieceOf(top, bottom)
	local plain = if piece then Theme.Plates[piece] else nil
	object.BackgroundTransparency = 0
	object.BorderSizePixel = 0
	Kit.gradient(object, top, bottom)
	local stroke = shape(
		object,
		radius or Theme.CORNER,
		if plain then plain.edge else Theme.Colors.ink,
		outline or Theme.OUTLINE
	)
	if piece then
		dress(object, piece)
	end
	return stroke
end

-- Colours `object`, made of a card (Kit.plate "card"): paper from `top` to
-- `bottom` (Theme.Toasts).
function Kit.paper(object: GuiObject, top: Color3, bottom: Color3)
	Kit.gradient(object, top, bottom) -- its plain look
	local card = Theme.Plates.card.bottom
	tintPiece(
		object,
		Color3.new(
			math.min(bottom.R / card.R, 1),
			math.min(bottom.G / card.G, 1),
			math.min(bottom.B / card.B, 1)
		)
	)
end

export type PictureProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
}

-- A piece that is only a picture (a bubble's tail, a soft light), where
-- nothing plain stands in for it: blank until the pieces have loaded.
function Kit.picture(parent: Instance, piece: string, props: PictureProps): ImageLabel
	local picture = Instance.new("ImageLabel")
	picture.Name = props.name or "Picture"
	picture.BackgroundTransparency = 1
	picture.Image = Skin.PAGE
	picture.Size = props.size or UDim2.fromScale(1, 1)
	picture.Position = props.position or UDim2.new()
	picture.AnchorPoint = props.anchor or Vector2.zero
	cutPiece(picture, piece)
	picture.Parent = parent
	return picture
end

-- Shows another piece in a picture from Kit.picture.
function Kit.setPicture(picture: ImageLabel, piece: string)
	cutPiece(picture, piece)
end

-- TEXT ------------------------------------------------------------------------------

-- An outline round `label`'s letters (dark unless `color`), so white text
-- reads over the 3D world. `maxText` is the most px the letters can be, and
-- `share` how thick it is, per px of them (default 9%).
function Kit.outline(label: GuiObject, maxText: number, color: Color3?, share: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Name = LETTERS
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = color or Theme.Colors.ink
	local twice = 2 * (share or 0.09)
	local function fit()
		local size = math.min(label.AbsoluteSize.Y, maxText)
		local thickness = math.clamp(math.floor(size * twice) / 2, 1, 3) -- in half px
		if stroke.Thickness ~= thickness then
			stroke.Thickness = thickness
		end
	end
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	stroke.Parent = label
	return stroke
end

export type FontName = "title" | "body" | "sign"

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
	-- A dark outline round the letters (Kit.outline): for words over the 3D
	-- world. Words on a plate need none.
	stroke: boolean?,
	font: FontName?, -- Theme.Fonts; default "body"
}

-- How big text may get in `font`, in px of TextSize, to look as big as
-- `size` did in the older fonts (Theme.TEXT_GROW).
local function textPx(size: number, font: FontName): number
	return math.floor(size * Theme.TEXT_GROW[font] + 0.5)
end

-- Text scaled to its box, never smaller than `least` or bigger than `most` px.
local function scaled(label: TextLabel, least: number, most: number)
	label.TextScaled = true
	label.TextWrapped = true
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize = math.min(least, most)
	limits.MaxTextSize = most
	limits.Parent = label
end

-- A scaled text label that never gets smaller than minText or bigger than
-- maxText (px). Give it a tall box: Nunito keeps a quarter of its line free,
-- over and under the letters, so the box may reach over its neighbours.
function Kit.label(parent: Instance, props: LabelProps): TextLabel
	local font: FontName = props.font or "body"
	local maxText = textPx(props.maxText or Theme.TEXT_MAX, font)
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts[font]
	label.Text = props.text or ""
	label.RichText = props.rich == true
	label.TextColor3 = props.color or Theme.Colors.text
	label.TextXAlignment = props.align or Enum.TextXAlignment.Center
	label.Size = props.size or UDim2.fromScale(1, 1)
	label.Position = props.position or UDim2.new()
	label.AnchorPoint = props.anchor or Vector2.zero
	label.LayoutOrder = props.order or 0
	scaled(label, props.minText or Theme.TEXT_MIN, maxText)
	if props.stroke then
		Kit.outline(label, maxText)
	end
	label.Parent = parent
	return label
end

-- How much `object` is grown right now by the pops (UIScale) of what it is in.
local function popOver(object: GuiObject): number
	local scale = 1
	local at: Instance? = object
	while at and at:IsA("GuiObject") do
		local pop = at:FindFirstChildWhichIsA("UIScale")
		if pop then
			scale *= pop.Scale
		end
		at = at.Parent
	end
	return math.max(scale, 0.01)
end

-- WORDS THAT FIT ----------------------------------------------------------------------

local WORDS_ATTRIBUTE = "Words" -- what a label says, without the line breaks Kit.write puts in
local MOST_ATTRIBUTE = "MostText" -- how big its letters may be: the two below make them smaller
local GROUP_ATTRIBUTE = "OneSize" -- Kit.oneSize writes it, with others

local function mostOf(label: TextLabel, limit: UITextSizeConstraint): number
	local most = label:GetAttribute(MOST_ATTRIBUTE)
	if type(most) == "number" then
		return most
	end
	label:SetAttribute(MOST_ATTRIBUTE, limit.MaxTextSize)
	return limit.MaxTextSize
end

-- What Kit.write wrote on `label`; nil: its Text was set by itself.
local function writtenOn(label: TextLabel): string?
	local words = label:GetAttribute(WORDS_ATTRIBUTE)
	return if type(words) == "string" then words else nil
end

local function plainOf(label: TextLabel, words: string): string
	return if label.RichText then TextFit.plain(words) else words
end

-- Shows `words` on `label` as `broken` has them in lines.
local function setLines(label: TextLabel, words: string, broken: string)
	label.Text = if label.RichText then TextFit.carry(words, broken) else broken
end

local function writeLines(label: TextLabel)
	local words = writtenOn(label)
	if words == nil or label:GetAttribute(GROUP_ATTRIBUTE) then
		return
	end
	local limit = label:FindFirstChildWhichIsA("UITextSizeConstraint")
	local box = label.AbsoluteSize / popOver(label)
	if limit == nil or box.X < 1 or box.Y < 1 then
		label.Text = words -- not on the screen yet
		return
	end
	local most = mostOf(label, limit)
	local room = box.X * TextFit.LINE
	local block = TextFit.block(plainOf(label, words), room, box.Y, limit.MinTextSize, most)
	limit.MaxTextSize = block.size
	setLines(label, words, block.text)
end

-- Writes `text` on a label from Kit.label that has room for more than one
-- line. Roblox breaks a line at the last word that fits on it, which leaves
-- "menu." alone on the next one; here a line ends where a sentence does, or
-- they are about as long as each other (Logic/TextFit), also after the label
-- changed size. Never set such a label's Text by yourself.
function Kit.write(label: TextLabel, text: string)
	local before = writtenOn(label)
	if before == text then
		return
	end
	label:SetAttribute(WORDS_ATTRIBUTE, text)
	if before == nil then
		label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			writeLines(label)
		end)
	end
	if label:GetAttribute(GROUP_ATTRIBUTE) then
		label.Text = text -- Kit.oneSize hears of it and breaks it
	else
		writeLines(label)
	end
end

-- For the words that do the same job in a list (what its keys say, the line
-- under each name). Scaled each to its own box, "Buy $40" comes out half
-- again as big as "Add $25,000" on the next key. Hand every label or
-- Kit.button of the list to the function this gives: they are all written in
-- one size, the biggest that fits each of them (Logic/TextFit), and again
-- when a word or a box changes.
function Kit.oneSize(): (object: TextLabel | TextButton) -> ()
	local limits: { [TextLabel]: UITextSizeConstraint } = {}
	local waiting = false

	local function fit()
		waiting = false
		local size = math.huge
		local rooms: { [TextLabel]: number } = {} -- of a line, px
		for label, limit in limits do
			local box = label.AbsoluteSize / popOver(label)
			local written = writtenOn(label)
			local words = plainOf(label, written or label.Text)
			if words ~= "" and box.X >= 1 and box.Y >= 1 then
				local room = if written then box.X * TextFit.LINE else box.X
				rooms[label] = room
				size =
					math.min(size, TextFit.size(words, room, box.Y, limit.MinTextSize, mostOf(label, limit)))
			end
		end
		if size == math.huge then
			return -- nothing on screen yet
		end
		for label, limit in limits do
			local own = math.clamp(size, limit.MinTextSize, mostOf(label, limit))
			limit.MaxTextSize = own
			local written, room = writtenOn(label), rooms[label]
			if written and room then
				setLines(label, written, TextFit.lines(plainOf(label, written), room / own))
			end
		end
	end
	local function soon()
		if not waiting then
			waiting = true
			task.defer(fit)
		end
	end

	return function(object: TextLabel | TextButton)
		local found = if object:IsA("TextButton") then object:FindFirstChild(LABEL) else object
		local limit = if found then found:FindFirstChildWhichIsA("UITextSizeConstraint") else nil
		if found == nil or not found:IsA("TextLabel") or limit == nil or limits[found] then
			return
		end
		local label: TextLabel = found
		limits[label] = limit
		label:SetAttribute(GROUP_ATTRIBUTE, true)
		label:GetPropertyChangedSignal("Text"):Connect(soon)
		label:GetPropertyChangedSignal("AbsoluteSize"):Connect(soon)
		label.Destroying:Connect(function()
			limits[label] = nil
			soon()
		end)
		soon()
	end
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
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Font = Theme.FONT
		text.Text = Theme.Emoji[icon] or icon
		text.TextColor3 = Theme.Colors.text
		text.TextScaled = true
		object = text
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

-- Changes the icon an object from Kit.icon shows.
function Kit.setIcon(object: GuiObject, icon: string)
	if object:GetAttribute(ICON) == icon then
		return
	end
	object:SetAttribute(ICON, icon)
	local image, x, y = IconAtlas.find(icon)
	if object:IsA("ImageLabel") then
		if image ~= nil and image ~= "" then
			object.Image = image
			object.ImageRectOffset = Vector2.new(x, y)
		end
	elseif object:IsA("TextLabel") then
		object.Text = Theme.Emoji[icon] or icon
	end
end

-- KEYS --------------------------------------------------------------------------------

export type ButtonProps = {
	name: string?,
	text: string?,
	style: Theme.ButtonStyle?, -- its colours (Theme.Buttons); default "plain"
	color: Color3?, -- instead of a style: a dab of paint in this colour (a paint swatch)
	icon: string?, -- an IconAtlas icon left of the text, or alone with no text
	stacked: boolean?, -- a big square key: its icon over its text
	font: FontName?, -- default "title"
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	maxText: number?,
	rich: boolean?,
	order: number?,
}

-- What a key is doing now, besides its style.
type Key = {
	stacked: boolean, -- its icon is over its words
	down: boolean, -- pushed in
	near: boolean, -- the mouse is over it
	held: boolean, -- something else than a finger or the mouse holds it in (Kit.holdKey)
	pushedAt: number, -- when it last went in and came up (os.clock)
	releasedAt: number,
	piece: string?, -- its rendered key when up; nil: a dab of paint
	filled: number, -- how much of it is in another colour (Kit.fillButton), 0 to 1
	fill: Frame?, -- the key in that colour, which shows that much of itself
	fillStyle: Theme.ButtonStyle, -- that colour
}

-- Weak, so a destroyed button's entry goes with it. A key's own functions
-- hold its entry for as long as the button lives.
local keys: { [Instance]: Key } = setmetatable({} :: any, { __mode = "k" })

local function lettersOf(label: Instance): UIStroke?
	local letters = label:FindFirstChild(LETTERS)
	return if letters and letters:IsA("UIStroke") then letters else nil
end

-- Where a key's icon and words go: in the middle of its face, which sinks
-- when the key is pushed. An icon and its words are centred together. All in
-- shares of the key, so a menu's opening bounce doesn't shift them.
local function layoutKey(button: TextButton, key: Key)
	local size = restingSize(button)
	if size.X < 1 or size.Y < 1 then
		return
	end
	local tall = size.Y / size.X -- the key's height, per pixel of its width
	local piece = key.piece
	local top, bottom, sink = Skin.face(piece or "dab", size.Y)
	local middle = (top + bottom) / 2
	if key.down then
		middle += sink
	elseif key.near and piece then
		middle -= KEY_RISE
	end
	local found = button:FindFirstChild(ICON)
	local icon = if found and found:IsA("GuiObject") then found else nil
	local label = button:FindFirstChild(LABEL)
	if button.Text == "" or label == nil or not label:IsA("TextLabel") then
		if icon then
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, middle)
			icon.Size = UDim2.fromScale(ICON_ALONE * tall, ICON_ALONE)
		end
		return
	end
	local side = KEY_SIDE * tall
	if icon and key.stacked then
		local high = bottom - top -- of its face
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, middle - high / 2 + STACK_ICON_AT * high)
		icon.Size = UDim2.fromScale(STACK_ICON * high * tall, STACK_ICON * high)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Size = UDim2.fromScale(math.max(1 - 2 * side, 0), STACK_TEXT * high)
		label.Position = UDim2.fromScale(side, middle + high / 2 - (STACK_TEXT + STACK_TEXT_OFF) * high)
		return
	end
	if icon == nil then
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Size = UDim2.fromScale(math.max(1 - 2 * side, 0), KEY_TEXT)
		label.Position = UDim2.fromScale(side, middle - KEY_TEXT / 2)
		return
	end
	local wide = ICON_WITH_TEXT * tall
	local gap = ICON_GAP * tall
	local room = math.max(1 - 1.4 * side - wide - gap, 0) -- the icon may reach over the rounded end
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Size = UDim2.fromScale(room, KEY_TEXT)
	local words = math.min(label.TextBounds.X / button.AbsoluteSize.X, room)
	-- An icon has some air of its own around it, so the two look centred a
	-- little left of the middle.
	local left = math.max((1 - wide - gap - words) / 2 - 0.3 * side, 0.4 * side)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(left, middle)
	icon.Size = UDim2.fromScale(wide, ICON_WITH_TEXT)
	label.Position = UDim2.fromScale(left + wide + gap, middle - KEY_TEXT / 2)
end

-- Draws a key as it is now: its piece up or pushed in, and what is on it.
local function drawKey(button: TextButton, key: Key)
	local piece = key.piece
	if piece then
		dress(button, if key.down then piece .. "_down" else piece)
	end
	local lift = if key.near and not key.down and piece then KEY_RISE else 0
	local skin = skinOf(button)
	if skin then
		fitPiece(button, skin, lift)
	end
	local fill = key.fill
	local fillPiece = Theme.Buttons[key.fillStyle].piece
	if fill and fillPiece and key.filled > 0 then
		dress(fill, if key.down then fillPiece .. "_down" else fillPiece)
		local fillSkin = skinOf(fill)
		if fillSkin then
			fitPiece(fill, fillSkin, lift)
		end
	end
	layoutKey(button, key)
end

-- Pushed in while something holds it, and for a moment after a quick tap.
local function pushKey(button: TextButton, key: Key)
	key.pushedAt = os.clock()
	if not key.down then
		key.down = true
		drawKey(button, key)
	end
end

local function releaseKey(button: TextButton, key: Key)
	if not key.down then
		return
	end
	local mine = key.pushedAt
	task.delay(math.max(KEY_DOWN_SECONDS - (os.clock() - mine), 0), function()
		local held = key.held or button.GuiState == Enum.GuiState.Press
		if key.down and key.pushedAt == mine and not held then
			key.down = false
			key.releasedAt = os.clock()
			if button.Parent then -- a tap can take its own button away (build mode's Move)
				drawKey(button, key)
			end
		end
	end)
end

local function paintKey(button: GuiObject, colors: Theme.ButtonColors)
	local face = button:FindFirstChild(FACE)
	if face and face:IsA("UIGradient") then
		face.Color = Kit.faceColors(colors.top, colors.bottom, colors.lip)
	end
	local key = keys[button]
	if key == nil or not button:IsA("TextButton") then
		return
	end
	key.piece = colors.piece
	button.TextColor3 = colors.text -- the label shows it
	local label = button:FindFirstChild(LABEL)
	local letters = if label then lettersOf(label) else nil
	if letters then
		local edge = colors.edge
		letters.Enabled = edge ~= nil
		if edge then
			letters.Color = edge
		end
	end
	drawKey(button, key)
end

-- Gives a key (Kit.button) the colours of `style`.
function Kit.styleButton(button: GuiObject, style: Theme.ButtonStyle)
	if button:GetAttribute(STYLE_ATTRIBUTE) == style then
		return
	end
	button:SetAttribute(STYLE_ATTRIBUTE, style)
	paintKey(button, Theme.Buttons[style])
end

-- The same key once more, over `button`: Kit.fillButton shows part of it.
local function newFill(button: TextButton): Frame
	local cut = Instance.new("Frame")
	cut.Name = FILL
	cut.BackgroundTransparency = 1
	cut.ClipsDescendants = true
	cut.ZIndex = 0 -- under the words and the icon
	local made = Instance.new("Frame")
	made.Name = "Key"
	made.BorderSizePixel = 0
	Kit.corner(made)
	made.Parent = cut
	cut.Parent = button
	return made
end

-- Turns the left `share` (0 to 1) of a key into `style` (green): how much of
-- a grey key's price you have. 0 makes it all its own colour again.
function Kit.fillButton(button: TextButton, share: number, style: Theme.ButtonStyle?)
	local key = keys[button]
	if key == nil then
		return
	end
	local filled = math.clamp(share, 0, 1)
	local fillStyle: Theme.ButtonStyle = if style and filled > 0 then style else key.fillStyle
	if filled == key.filled and fillStyle == key.fillStyle then
		return
	end
	key.filled = filled
	local fill = key.fill or newFill(button)
	if fill ~= key.fill or fillStyle ~= key.fillStyle then
		key.fill, key.fillStyle = fill, fillStyle
		local colors = Theme.Buttons[fillStyle]
		Kit.gradient(fill, colors.top, colors.bottom, colors.lip)
	end
	local cut = fill.Parent :: Frame
	cut.Visible = filled > 0
	if filled > 0 then
		cut.Size = UDim2.fromScale(filled, 1)
		fill.Size = UDim2.fromScale(1 / filled, 1)
		drawKey(button, key)
	end
end

-- Pushes a key in and keeps it there, or lets it come up again. For what
-- holds a key without touching it: the E of a keyboard (Ui/PromptKey).
function Kit.holdKey(button: TextButton, held: boolean)
	local key = keys[button]
	if key == nil or key.held == held then
		return
	end
	key.held = held
	if held then
		pushKey(button, key)
	else
		releaseKey(button, key)
	end
end

-- Makes a key (Kit.button) a dab of paint in `color`.
function Kit.colorButton(button: GuiObject, color: Color3)
	local name = `#{color:ToHex()}`
	if button:GetAttribute(STYLE_ATTRIBUTE) == name then
		return
	end
	button:SetAttribute(STYLE_ATTRIBUTE, name)
	paintKey(button, Theme.candy(color))
	tintPiece(button, color) -- the dab is white: the colour is all the paint's
end

-- Marks what is picked, or takes the mark away: a card turns gold, and
-- anything else gets a gold ring. (A picked key says it with its colour:
-- Kit.styleButton "gold".)
function Kit.highlight(object: GuiObject, on: boolean)
	local piece = object:GetAttribute(PIECE_ATTRIBUTE)
	if piece == "card" or piece == "card_gold" then
		Kit.plate(object, if on then "card_gold" else "card")
		return
	end
	local outline = object:FindFirstChild(OUTLINE)
	if outline and outline:IsA("UIStroke") then
		outline.Color = if on then Theme.Colors.gold else Theme.Colors.ink
		outline.Thickness = if on then HIGHLIGHT_THICKNESS else Theme.OUTLINE
		if skinOf(object) then
			local isKey = type(piece) == "string" and string.match(piece, "^key") ~= nil
			outline.Enabled = on and not isKey
		end
	end
end

-- A key you push in: a coloured face with a front edge, and words (and an
-- icon) on it. It sinks while a finger or the mouse holds it, comes up a
-- little to meet the mouse, and clicks quietly (Audio.ui.tap).
function Kit.button(parent: Instance, props: ButtonProps): TextButton
	local font: FontName = props.font or "title"
	local maxText = textPx(props.maxText or Theme.TEXT_MAX, font)
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1) -- the Face gradient colours it
	button.BorderSizePixel = 0
	button.FontFace = Theme.Fonts[font]
	button.Text = props.text or ""
	button.RichText = props.rich == true
	button.TextTransparency = 1 -- the Label child shows the text, on the key's face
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

	if props.icon then
		local icon = Kit.icon(button, props.icon, { name = ICON })
		icon.ZIndex = 2
	end
	local label = Instance.new("TextLabel")
	label.Name = LABEL
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts[font]
	label.ZIndex = 3
	scaled(label, Theme.TEXT_MIN, maxText)
	Kit.outline(label, maxText, nil, KEY_EDGE)
	label.Parent = button

	local key: Key = {
		stacked = props.stacked == true,
		down = false,
		near = false,
		held = false,
		pushedAt = 0,
		releasedAt = 0,
		piece = nil,
		filled = 0,
		fill = nil,
		fillStyle = "go",
	}
	keys[button] = key

	-- The label shows the button's Text, RichText and TextColor3, so code
	-- can keep setting those on the button.
	local function mirror()
		label.RichText = button.RichText
		label.Text = button.Text
		label.TextColor3 = button.TextColor3
		label.Visible = button.Text ~= ""
		layoutKey(button, key)
	end
	button:GetPropertyChangedSignal("Text"):Connect(mirror)
	button:GetPropertyChangedSignal("RichText"):Connect(mirror)
	button:GetPropertyChangedSignal("TextColor3"):Connect(mirror)
	label:GetPropertyChangedSignal("TextBounds"):Connect(function()
		layoutKey(button, key)
	end)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutKey(button, key)
	end)

	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local state = button.GuiState
		local near = state == Enum.GuiState.Hover
		if state == Enum.GuiState.Press then
			pushKey(button, key)
		elseif key.down then
			key.near = near
			releaseKey(button, key)
		elseif key.near ~= near then
			key.near = near
			drawKey(button, key)
		end
	end)

	local color = props.color
	if color then
		Kit.colorButton(button, color)
		dress(button, "dab")
	else
		Kit.styleButton(button, props.style or "plain")
	end
	mirror()

	button.Activated:Connect(function()
		-- A gamepad or a keyboard has no press to see: push it for them.
		if not key.down and os.clock() - key.releasedAt > KEY_DOWN_SECONDS then
			pushKey(button, key)
			releaseKey(button, key)
		end
		SoundBank.playClick(Audio.ui.tap) -- a quiet click (D-063)
	end)
	button.Parent = parent
	return button
end

-- TAGS --------------------------------------------------------------------------------

local TAG_ICON = 1.34 -- a tag's icon, per pixel of the tag's height: it sticks out a little
local TAG_ICON_AT = 0.3 -- its middle, from the tag's left end
local TAG_END = 0.24 -- a tag's end that its words keep off, per pixel of its height
local TICKET_END = 0.44 -- a ticket has a bite out of each end
local BAR_RIM = 0.16 -- a bar's brass rim, per pixel of the bar's height

export type TagProps = {
	name: string?,
	piece: string, -- "ticket" (money), "chip_stop", "chip_gold"...
	text: string?,
	icon: string?, -- an IconAtlas icon over its left end
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	maxText: number?,
	minText: number?,
	rich: boolean?,
	order: number?,
	rotation: number?, -- degrees: a tag stuck on by hand sits a little crooked
	rightEnd: number?, -- what its words keep off at the right, per pixel of its height (another tag is stuck there)
}

export type Tag = {
	frame: Frame,
	label: TextLabel,
	icon: GuiObject?,
}

-- A small tag with a word or an amount on it: a price, "2x", a reward.
function Kit.tag(parent: Instance, props: TagProps): Tag
	local frame = Instance.new("Frame")
	frame.Name = props.name or "Tag"
	frame.Size = props.size or UDim2.fromScale(1, 1)
	frame.Position = props.position or UDim2.new()
	frame.AnchorPoint = props.anchor or Vector2.zero
	frame.LayoutOrder = props.order or 0
	frame.Rotation = props.rotation or 0
	Kit.plate(frame, props.piece)
	local look = Theme.Plates[props.piece]
	local maxText = props.maxText or Theme.TEXT_MAX
	local label = Kit.label(frame, {
		name = LABEL,
		text = props.text,
		font = "title",
		color = look.text,
		rich = props.rich,
		minText = props.minText or 9,
		maxText = maxText,
	})
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.ZIndex = 2
	if look.textEdge then
		Kit.outline(label, textPx(maxText, "title"), look.textEdge, KEY_EDGE)
	end
	local icon: GuiObject? = nil
	if props.icon then
		local made = Kit.icon(frame, props.icon, { name = ICON, anchor = Vector2.new(0.5, 0.5) })
		made.SizeConstraint = Enum.SizeConstraint.RelativeYY
		made.Size = UDim2.fromScale(TAG_ICON, TAG_ICON)
		made.ZIndex = 3
		icon = made
	end
	-- The words on the tag's face, right of the icon.
	local function layout()
		local width, height = frame.AbsoluteSize.X, frame.AbsoluteSize.Y
		if width < 1 or height < 1 then
			return
		end
		local ratio = height / width
		local top, bottom = Skin.face(props.piece, height)
		local middle = (top + bottom) / 2
		local ends = ratio * (if props.piece == "ticket" then TICKET_END else TAG_END)
		local left = ends
		if icon then
			icon.Position = UDim2.fromScale(ratio * TAG_ICON_AT, middle)
			left = ratio * (TAG_ICON_AT + TAG_ICON / 2)
		end
		local right = if props.rightEnd then ratio * props.rightEnd else ends
		local room = math.max(1 - left - right, 0)
		label.Position = UDim2.fromScale(left + room / 2, middle)
		label.Size = UDim2.fromScale(room, 1.06)
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	frame.Parent = parent
	return { frame = frame, label = label, icon = icon }
end

-- NOTES -------------------------------------------------------------------------------

local NOTE_SIDE = 0.6 -- the room a note's words keep at its ends, per pixel of their size
local NOTE_OVER = 0.2 -- ...and over and under them
local NOTE_POP = 1.06

export type NoteProps = {
	name: string?,
	size: UDim2?, -- the most room it may take
	position: UDim2?,
	anchor: Vector2?,
	low: boolean?, -- it lies at the bottom of its room, right under buttons; else in the middle
	pops: boolean?, -- it pops when it says something new
}

-- The red that tints things in the world (what can't go there) is hard to
-- read on the plate: words in it are written in a lighter one.
local function onPlate(color: Color3): Color3
	return if color.R > 2 * math.max(color.G, color.B) then Theme.Colors.wrong else color
end

-- A line or two of words on a dark plate just big enough for them, so they
-- read over anything in the 3D world: what build mode says over its catalog,
-- the price over what is in your hand. Gives the label to write on (Text,
-- TextColor3, Visible). As with a key, its own letters don't show and the
-- ones on the plate do: as big as a notice's (Theme.noteSize) or as its room
-- lets them be, in lines that end where a sentence does (Logic/TextFit).
function Kit.note(parent: Instance, props: NoteProps): TextLabel
	local note = Instance.new("TextLabel")
	note.Name = props.name or "Note"
	note.BackgroundTransparency = 1
	note.TextTransparency = 1 -- the Label child shows the text, on the plate
	note.FontFace = Theme.Fonts.body
	note.TextColor3 = Theme.Colors.text
	note.Text = ""
	note.Size = props.size or UDim2.fromScale(1, 1)
	note.Position = props.position or UDim2.new()
	note.AnchorPoint = props.anchor or Vector2.zero
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Visible = false
	Kit.plate(plate, "plaque")
	local label = Instance.new("TextLabel")
	label.Name = LABEL
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.body
	label.TextColor3 = onPlate(note.TextColor3)
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 2
	label.Parent = plate
	plate.Parent = note

	local function write()
		local room = note.AbsoluteSize / popOver(note)
		local shown = note.Text ~= "" and room.X >= 1 and room.Y >= 1
		plate.Visible = shown
		if not shown then
			return
		end
		local screen, camera = note:FindFirstAncestorWhichIsA("ScreenGui"), Workspace.CurrentCamera
		local height = if screen then screen.AbsoluteSize.Y elseif camera then camera.ViewportSize.Y else 0
		local most = Theme.noteSize(height)
		local block = TextFit.block(note.Text, room.X, room.Y, Theme.TEXT_MIN, most, NOTE_SIDE, NOTE_OVER)
		if props.low and not block.fits then
			plate.Visible = false -- no words rather than the lower half of them
			return
		end
		label.Text = block.text
		label.TextSize = block.size
		local wide = math.ceil(block.wide + 2 * NOTE_SIDE * block.size)
		local over = 2 * NOTE_OVER * block.size
		local tall = math.ceil(block.tall + over)
		local _, breaks = string.gsub(block.text, "\n", "")
		plate:SetAttribute(THICK_ATTRIBUTE, block.tall / (breaks + 1) + over) -- one line's rim, however many there are
		plate.Size = UDim2.fromOffset(wide, tall)
		plate.Position = if props.low then UDim2.new(0.5, 0, 1, -tall / 2) else UDim2.fromScale(0.5, 0.5)
	end
	local function pop()
		if props.pops and note.Visible and plate.Visible then
			Kit.pop(plate, NOTE_POP)
		end
	end
	note:GetPropertyChangedSignal("AbsoluteSize"):Connect(write)
	note:GetPropertyChangedSignal("Text"):Connect(function()
		write()
		pop()
	end)
	note:GetPropertyChangedSignal("Visible"):Connect(pop)
	note:GetPropertyChangedSignal("TextColor3"):Connect(function()
		label.TextColor3 = onPlate(note.TextColor3)
	end)
	note.Parent = parent
	return note
end

export type Bar = {
	frame: Frame,
	room: Frame, -- inside the rim: what slides along it, or is written over it
	fill: Frame,
	set: (share: number, slide: boolean?) -> (), -- how full it is, 0 to 1; `slide` fills it before your eyes
}

-- A measure: a dark groove in a brass rim that fills with `fill`
-- ("fill_go", "fill_gold"). Size it and place it like any Frame.
function Kit.bar(parent: Instance, name: string, fill: string): Bar
	local frame = Instance.new("Frame")
	frame.Name = name
	Kit.plate(frame, "bar")
	local room = Instance.new("Frame")
	room.Name = "Room"
	room.BackgroundTransparency = 1
	room.Parent = frame
	local full = Instance.new("Frame")
	full.Name = "Fill"
	full.Size = UDim2.fromScale(0, 1)
	full.Visible = false
	Kit.plate(full, fill)
	full.Parent = room

	local shown = 0
	local function filled(): UDim2
		-- The least it shows is one bead, as round as its ends.
		local size = frame.AbsoluteSize
		local bead = math.min(size.Y / math.max(size.X, 1), 1)
		return UDim2.fromScale(bead + (1 - bead) * shown, 1)
	end
	local function layout()
		local width, height = frame.AbsoluteSize.X, frame.AbsoluteSize.Y
		if width < 1 or height < 1 then
			return
		end
		local rim = BAR_RIM * height / width
		room.Position = UDim2.fromScale(rim, BAR_RIM * 0.95)
		room.Size = UDim2.fromScale(math.max(1 - 2 * rim, 0), 1 - 2 * BAR_RIM)
		full.Size = filled()
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	frame.Parent = parent
	return {
		frame = frame,
		room = room,
		fill = full,
		set = function(share: number, slide: boolean?)
			shown = math.clamp(share, 0, 1)
			full.Visible = shown > 0
			if slide then
				Kit.tween(full, "size", Theme.Tweens.count, { Size = filled() })
			else
				Kit.forget(full)
				full.Size = filled()
			end
		end,
	}
end

local LIGHT = 0.7 -- a light of a strip, per pixel of the strip's height
local LIGHT_GAP = 0.14 -- between two of them
local LIGHTS_END = 0.3 -- from the strip's end to the first one
local LIGHT_POP = 1.7 -- how big a light gets as it comes on

export type Lights = {
	frame: Frame,
	set: (lit: number) -> (), -- how many are lit, from the left
}

-- How long a strip of `count` lights is, per pixel of its height.
function Kit.lightsLength(count: number): number
	return count * (LIGHT + LIGHT_GAP) - LIGHT_GAP + 2 * LIGHTS_END
end

-- A strip of `count` light bulbs that says how many out of a few: a level.
-- Make it Kit.lightsLength(count) times as long as it is tall. A light that
-- comes on while the strip is there (a new level) pops.
function Kit.lights(parent: Instance, name: string, count: number): Lights
	local frame = Instance.new("Frame")
	frame.Name = name
	Kit.plate(frame, "bar")
	local length = Kit.lightsLength(count)
	local bulbs: { Frame } = {}
	for index = 1, count do
		local bulb = Instance.new("Frame")
		bulb.Name = `Light{index}`
		bulb.AnchorPoint = Vector2.new(0.5, 0.5)
		bulb.Position =
			UDim2.fromScale((LIGHTS_END + LIGHT / 2 + (index - 1) * (LIGHT + LIGHT_GAP)) / length, 0.5)
		bulb.Size = UDim2.fromScale(LIGHT / length, LIGHT)
		Kit.plate(bulb, "bulb_off")
		bulb.Parent = frame
		table.insert(bulbs, bulb)
	end
	frame.Parent = parent
	local before: number? = nil -- how many were lit
	return {
		frame = frame,
		set = function(lit: number)
			for index, bulb in bulbs do
				local on = index <= lit
				Kit.plate(bulb, if on then "bulb_on" else "bulb_off")
				local new = on and before ~= nil and index > before
				bulb.ZIndex = if new then 2 else 1 -- over its neighbours while it pops
				if new then
					Kit.pop(bulb, LIGHT_POP)
				end
			end
			before = lit
		end,
	}
end

local TAIL_WIDE, TAIL_TALL = 0.57, 0.55 -- a speech bubble's tail, per pixel of the bubble's height

export type TailSide = "bottom" | "top" | "left"

-- Where a tail hangs: the point of the bubble's edge, as shares of its size,
-- the point of the tail's picture that goes there (its middle a little
-- outside; less at the bottom, where the edge is thick), and its turn.
local TAILS: { [TailSide]: { x: number, y: number, tailX: number, tailY: number, turn: number } } = {
	bottom = { x = 0.5, y = 1, tailX = 0.5, tailY = 0.34, turn = 0 },
	top = { x = 0.5, y = 0, tailX = 0.5, tailY = 0.8, turn = 180 },
	left = { x = 0, y = 0.5, tailX = 0.79, tailY = 0.5, turn = 90 },
}

-- Hangs the tail on a speech bubble (Kit.plate "bubble"), on the side of
-- who speaks. Call it again to move it to another side.
function Kit.tail(bubble: GuiObject, side: TailSide): ImageLabel
	local found = bubble:FindFirstChild("Tail")
	local tail = if found and found:IsA("ImageLabel")
		then found
		else Kit.picture(bubble, "tail", { name = "Tail", size = UDim2.fromScale(TAIL_WIDE, TAIL_TALL) })
	tail.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local way = TAILS[side]
	tail.Position = UDim2.fromScale(way.x, way.y)
	tail.AnchorPoint = Vector2.new(way.tailX, way.tailY)
	tail.Rotation = way.turn -- it is drawn hanging down
	return tail
end

-- A lit letter board, like the one over a cinema's door: `text` on it in
-- black capitals. Size it and place it like any Frame.
function Kit.sign(parent: Instance, name: string, text: string, maxText: number?): (Frame, TextLabel)
	local board = Instance.new("Frame")
	board.Name = name
	Kit.plate(board, "sign")
	local letters = Kit.label(board, {
		name = "Title",
		text = string.upper(text),
		font = "sign",
		color = Theme.Plates.sign.text,
		size = UDim2.fromScale(0.86, 0.86),
		position = UDim2.fromScale(0.5, 0.475),
		anchor = Vector2.new(0.5, 0.5),
		maxText = maxText or 44,
	})
	letters.ZIndex = 2
	board.Parent = parent
	return board, letters
end

local SIGN_DARK = 0.45 -- how bright a sign is before its light is on

-- The light of `sign` (Kit.sign) comes on: a moment dark, on, one dip, on.
-- `glow` is its light on what is behind it, `clear` that light's usual
-- ImageTransparency. Call it as the sign comes on the screen.
function Kit.lightUp(sign: GuiObject, glow: ImageLabel?, clear: number?)
	local skin = skinOf(sign)
	if skin == nil or GuiService.ReducedMotionEnabled then
		return
	end
	local lit = tintOf(sign)
	skin.ImageColor3 = Color3.new(lit.R * SIGN_DARK, lit.G * SIGN_DARK, lit.B * SIGN_DARK)
	Kit.tween(skin, "color", Theme.Tweens.lightUp, { ImageColor3 = lit })
	if glow then
		glow.ImageTransparency = 1
		Kit.tween(glow, "light", Theme.Tweens.lightUp, { ImageTransparency = clear or 0 })
	end
end

-- ICON BUTTON (the left rail) --------------------------------------------------------

export type IconButton = {
	button: TextButton,
	icon: GuiObject, -- the toy: what pops, as the button's own size pushes the rest of the rail
	setActive: (active: boolean) -> (),
	setBadge: (shown: boolean) -> (),
	setEnabled: (enabled: boolean) -> (),
	setCaption: (text: string) -> (),
	setLocked: (locked: boolean) -> (),
}

-- The little red "!" on the top right corner of something with news in it.
local function newBadge(parent: GuiObject): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.94, 0.12)
	badge.Size = UDim2.fromScale(0.4, 0.4)
	badge.Visible = false
	badge.ZIndex = 5
	local mark = Kit.label(badge, {
		name = PLAIN, -- the rendered one has it painted on
		text = "!",
		font = "title",
		minText = 8,
		maxText = 20,
	})
	mark.ZIndex = 2
	Kit.plate(badge, "badge")
	badge.Parent = parent
	return badge
end

export type Toy = {
	button: TextButton,
	icon: GuiObject,
	setActive: (active: boolean) -> (),
	setEnabled: (enabled: boolean) -> (),
}

-- An icon you tap, with nothing behind it: a toy lying on the screen. It is
-- `scale` times as big as its tap target, `button`, which the caller sizes
-- and places. It grows to meet the mouse. Active = lit from behind;
-- disabled = in the dark (it still fires Activated, so the caller can say
-- why).
function Kit.toy(parent: Instance, name: string, icon: string, scale: number): Toy
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Text = ""
	local glow = Kit.picture(button, "glow", {
		name = "Glow",
		size = UDim2.fromScale(2, 2),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	glow.Visible = false
	glow.ZIndex = 0
	local toy = Kit.icon(button, icon, {
		size = UDim2.fromScale(scale, scale),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	toy.ZIndex = 1

	local active, near = false, false
	local function resize()
		local size = if near or active then scale * TOY_NEAR else scale
		Kit.tween(toy, "size", Theme.Tweens.press, { Size = UDim2.fromScale(size, size) })
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local state = button.GuiState
		local over = state == Enum.GuiState.Hover or state == Enum.GuiState.Press
		if near ~= over then
			near = over
			resize()
		end
	end)
	button.Activated:Connect(function()
		Kit.press(toy)
		SoundBank.playClick(Audio.ui.tap)
	end)
	button.Parent = parent
	return {
		button = button,
		icon = toy,
		setActive = function(value: boolean)
			if active ~= value then
				active = value
				glow.Visible = value
				resize()
			end
		end,
		setEnabled = function(value: boolean)
			if toy:IsA("ImageLabel") then
				toy.ImageColor3 = if value then Color3.new(1, 1, 1) else Theme.Colors.unlit
			end
		end,
	}
end

-- A toy on the left rail: as big as its tap target (13% of the screen's
-- height, 44 to 80 px), with a caption under it. Its parent should be as tall
-- as the screen. Active = lit from behind, with a gold caption; badge = a
-- red "!"; disabled = in the dark; locked = a padlock on its corner.
function Kit.iconButton(parent: Instance, icon: string, caption: string, order: number): IconButton
	local toy = Kit.toy(parent, caption, icon, RAIL_ICON)
	local button = toy.button
	button.LayoutOrder = order
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(Theme.BUTTON_HEIGHT, Theme.BUTTON_HEIGHT)
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(Theme.MIN_TAP, Theme.MIN_TAP)
	limits.MaxSize = Vector2.new(Theme.MAX_TAP, Theme.MAX_TAP)
	limits.Parent = button

	local captionLabel = Kit.label(button, {
		name = "Caption",
		text = caption,
		size = UDim2.fromScale(1.8, 0.4),
		position = UDim2.fromScale(0.5, 0.96),
		anchor = Vector2.new(0.5, 0),
		minText = 12,
		maxText = 18,
		stroke = true,
		font = "title",
	})
	captionLabel.TextYAlignment = Enum.TextYAlignment.Top -- right under its icon, also where its box is tall
	captionLabel.ZIndex = 3
	local badge = newBadge(button)
	local lock = Kit.icon(button, "lock", {
		name = "Lock",
		size = UDim2.fromScale(0.5, 0.5),
		position = UDim2.fromScale(0.86, 0.14),
		anchor = Vector2.new(0.5, 0.5),
	})
	lock.Visible = false
	lock.ZIndex = 4

	return {
		button = button,
		icon = toy.icon,
		setActive = function(active: boolean)
			toy.setActive(active)
			captionLabel.TextColor3 = if active then Theme.Colors.heading else Theme.Colors.text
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
			toy.setEnabled(enabled)
			captionLabel.TextTransparency = if enabled then 0 else 0.35
		end,
		setCaption = function(text: string)
			captionLabel.Text = text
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
					Kit.plate(bulb, if on then "bulb_on" else "bulb_off")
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
		bulb.ZIndex = 2
		Kit.plate(bulb, "bulb_on")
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

local SIGN_TEXT_MAX = 44
local SIGN_ICON = 1.42 -- a menu's icon on its sign, per pixel of the sign's height
local SIGN_ICON_IN = 0.7 -- how far that icon reaches over the sign and a little more: the title keeps off it (at both ends, so it stays in the middle)
local SIGN_END = 0.3 -- the title's room at the sign's ends with no icon there
local SIGN_SHINE = 0.72 -- how clear the sign's light on the menu's back is
local SIGN_CAPS_TOP, SIGN_CAPS_BOTTOM = 0.26, 0.81 -- where Oswald's capitals are in the height of their line (from the font file)
local PANEL_FROM = 0.78 -- how big a menu is as it comes
local SHADE_DOWN, SHADE_ACROSS = 0.1, 0.03 -- the shadows at a list's ends, per pixel of its window (one that scrolls down, across)...
local SHADE_MIN, SHADE_MAX = 18, 30 -- ...and in px
local SHADE_FAR = 0.35 -- how clear the far one is at the window's edge: what comes next still shows
local SHADE_FULL = 20 -- px hidden there that make a shadow as dark as it gets
local ROD, ROD_AIR = 4, 3 -- px: how thick a list's scroll bar is, and how far from its window's edge

export type Panel = {
	root: CanvasGroup,
	body: ScrollingFrame,
	show: () -> (),
	hide: () -> (),
	width: () -> number,
	fit: (bodyHeight: number?) -> (),
	hug: (layout: (room: number) -> number) -> (),
	letters: () -> (Vector2, Vector2),
}

-- A click on `object` stays on it: under all it holds lies a clear button
-- that takes what nothing else does. Active alone let a click between two of
-- a menu's cards through to the dark area behind, which closed the menu
-- (seen in Studio, 2026-12-27).
local function solid(object: GuiObject)
	local floor = Instance.new("TextButton")
	floor.Name = "Floor"
	floor.AutoButtonColor = false
	floor.BackgroundTransparency = 1
	floor.Selectable = false
	floor.Size = UDim2.fromScale(1, 1)
	floor.Text = ""
	floor.ZIndex = -10
	floor.Parent = object
end

-- A list that scrolls, down or across, in our look. It isn't cut off at its
-- ends: while there is more of it that way, it slides into a shadow, where
-- what comes next still shows. The more is hidden, the darker the shadow, so
-- it comes and goes as you scroll. Its scroll bar is a brass rod; Roblox's
-- own, a flat half see-through strip, lies there unseen: a mouse drags it.
-- With a ScrollBarThickness of 0 there is none. Give the list its thickness,
-- its size and its parent first; nothing in that parent may be laid out by a
-- UIListLayout.
function Kit.scroller(list: ScrollingFrame)
	local across = list.ScrollingDirection == Enum.ScrollingDirection.X

	-- Lies where the list does, over it. It isn't Active: taps and swipes go
	-- through to the list.
	local window = Instance.new("Frame")
	window.Name = "Ends"
	window.BackgroundTransparency = 1
	window.ZIndex = list.ZIndex + 1
	local function follow()
		window.AnchorPoint = list.AnchorPoint
		window.Position = list.Position
		window.Size = list.Size
		window.Visible = list.Visible
	end
	follow()
	for _, name in { "AnchorPoint", "Position", "Size", "Visible" } do
		list:GetPropertyChangedSignal(name):Connect(follow)
	end

	local function shade(name: string, near: number, far: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundColor3 = Theme.Colors.panelBottom
		frame.BorderSizePixel = 0
		frame.Size = if across then UDim2.fromScale(SHADE_ACROSS, 1) else UDim2.fromScale(1, SHADE_DOWN)
		frame.Visible = false
		local limits = Instance.new("UISizeConstraint")
		limits.MinSize = if across then Vector2.new(SHADE_MIN, 0) else Vector2.new(0, SHADE_MIN)
		limits.MaxSize = if across
			then Vector2.new(SHADE_MAX, math.huge)
			else Vector2.new(math.huge, SHADE_MAX)
		limits.Parent = frame
		local fall = Instance.new("UIGradient")
		fall.Rotation = if across then 0 else 90 -- left to right, top to bottom
		fall.Transparency = NumberSequence.new(near, far)
		fall.Parent = frame
		frame.Parent = window
		return frame
	end
	local before = shade("Before", 0, 1)
	local after = shade("After", 1, SHADE_FAR)
	after.AnchorPoint = if across then Vector2.new(1, 0) else Vector2.new(0, 1)
	after.Position = if across then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 1)

	local rod: Frame? = nil
	if list.ScrollBarThickness > 0 then
		list.ScrollBarImageTransparency = 1
		local made = Instance.new("Frame")
		made.Name = "Rod"
		made.AnchorPoint = if across then Vector2.new(0, 1) else Vector2.new(1, 0)
		made.BackgroundColor3 = Color3.new(1, 1, 1)
		made.BorderSizePixel = 0
		made.ZIndex = 2 -- the shadows don't darken it
		Kit.corner(made, UDim.new(1, 0))
		local lit = Instance.new("UIGradient") -- across it: brass, lit from one side
		lit.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Colors.bulb),
			ColorSequenceKeypoint.new(0.45, Theme.Colors.bulbRing),
			ColorSequenceKeypoint.new(1, Theme.Colors.bulbDim),
		})
		lit.Rotation = if across then 90 else 0
		lit.Parent = made
		made.Parent = window
		rod = made
	end

	local function look()
		local whole, shown, at = list.AbsoluteCanvasSize, list.AbsoluteWindowSize, list.CanvasPosition
		local long = if across then whole.X else whole.Y
		local room = if across then shown.X else shown.Y
		local most = math.max(0, long - room)
		local passed = math.clamp(if across then at.X else at.Y, 0, most) -- a finger can pull it further
		local left = most - passed
		before.Visible = passed > 1
		before.BackgroundTransparency = 1 - math.clamp(passed / SHADE_FULL, 0, 1)
		after.Visible = left > 1
		after.BackgroundTransparency = 1 - math.clamp(left / SHADE_FULL, 0, 1)
		if rod then
			rod.Visible = most > 1
			if most > 1 then
				local from, share = passed / long, room / long
				rod.Position = if across
					then UDim2.new(from, 0, 1, -ROD_AIR)
					else UDim2.new(1, -ROD_AIR, from, 0)
				rod.Size = if across then UDim2.new(share, 0, 0, ROD) else UDim2.new(0, ROD, share, 0)
			end
		end
	end
	for _, name in { "AbsoluteCanvasSize", "AbsoluteWindowSize", "CanvasPosition" } do
		list:GetPropertyChangedSignal(name):Connect(look)
	end
	look()
	window.Parent = list.Parent
end

-- A menu (70% x 75% of the screen, at most 720 x 520 px): a dark back in a
-- red lacquered frame, a lit letter board with its title over the top edge
-- (and its icon, Theme.PanelIcons, on the board's left end), a red key with
-- an X on the top right corner, and a scrolling body laid out top to bottom.
-- show() puts it there with a bounce, and its sign's light comes on; hide()
-- takes it away in 0.12 s.
-- `onClose` runs when the X is pressed. width() is the room for what is in
-- the body, side to side, in px. fit(h) asks for a body h px tall
-- (its content and padding): when that is taller than usual, the frame
-- grows down to the screen's bottom edge, then up, to show it whole, never
-- past the screen (the rest scrolls); fit(nil) goes back to the usual size
-- (playtest 2026-12-09, finding 9: on a 1530 x 607 window the Upgrades
-- board cut off its bottom row of buttons). hug(layout) is for a card with
-- little in it: `layout` sizes what is in the body for a body `room` px
-- tall, the most there is, and returns how tall it came out, padding and
-- all; the frame ends there, so no menu is half empty on a big screen. It
-- runs again whenever the screen's size changes. letters() is where the
-- title's capitals are on the screen now: their top left and bottom right.
function Kit.panel(parent: Instance, name: string, title: string, onClose: () -> ()): Panel
	-- The root is a CanvasGroup, so the whole panel fades as one. A
	-- CanvasGroup clips what it holds, so it is a little bigger than the
	-- frame: the sign, its icon and the X stick out over the frame's edges.
	local root = Instance.new("CanvasGroup")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.52)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Visible = false
	root.ZIndex = 2
	local limits = Instance.new("UISizeConstraint")
	limits.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local board = Instance.new("Frame")
	board.Name = "Board"
	Kit.plate(board, "frame")
	solid(board)
	board.Parent = root

	-- The lit sign shines on the board under it.
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.Parent = board
	local shine = Kit.picture(window, "glow", {
		name = "Shine",
		size = UDim2.fromScale(1.1, 1.3),
		position = UDim2.fromScale(0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
	})
	shine.ImageTransparency = SIGN_SHINE

	local sign, letters = Kit.sign(root, "Plate", title, SIGN_TEXT_MAX)
	sign.AnchorPoint = Vector2.new(0.5, 0.5)
	sign.ZIndex = 3
	solid(sign) -- (its upper half is over the board's edge)
	local signLimits = Instance.new("UISizeConstraint")
	signLimits.MinSize = Vector2.new(180, 0)
	signLimits.MaxSize = Vector2.new(420, math.huge)
	signLimits.Parent = sign
	local signIcon = Theme.PanelIcons[name]
	if signIcon then
		-- It leans on the board's left end.
		local toy = Kit.icon(sign, signIcon, {
			size = UDim2.fromScale(SIGN_ICON, SIGN_ICON),
			position = UDim2.fromScale(-0.005, 0.44),
			anchor = Vector2.new(0.5, 0.5),
			rotation = -8,
		})
		toy.SizeConstraint = Enum.SizeConstraint.RelativeYY
		toy.ZIndex = 3
	end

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
	body.ScrollBarThickness = 8 -- easy to grab with a mouse; it shows as a rod (Kit.scroller)
	body.ZIndex = 2
	body.Parent = board
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = body
	local bodyPadding = Instance.new("UIPadding")
	bodyPadding.PaddingTop = UDim.new(0, 4)
	bodyPadding.PaddingBottom = UDim.new(0, 12)
	bodyPadding.Parent = body

	Kit.scroller(body)

	local wantedBody: number? = nil -- fit's ask, in px
	local hugged: ((room: number) -> number)? = nil -- hug's
	local lastHeight: number? = nil

	-- Sizes from the screen's height: the sign and the X, and the room the
	-- root keeps round the frame for them.
	local function resize(height: number)
		lastHeight = height
		local signHeight = math.floor(math.clamp(height * 0.14, 44, 80))
		local closeSize = math.floor(math.clamp(height * 0.11, Theme.MIN_TAP, 60))
		local top = math.ceil(math.max(signHeight * SIGN_ICON * 0.54, closeSize / 2)) + 2
		local side = closeSize // 2 + 3
		local bottom = 6 -- the frame's shadow
		local bodyTop = signHeight // 2 + 6
		local usualBoard = math.min(height * 0.75, 520)
		root.Size = UDim2.new(0.7, 2 * side, 0.75, top + bottom)
		root.Position = UDim2.fromScale(0.5, 0.52)
		limits.MaxSize = Vector2.new(720 + 2 * side, 520 + top + bottom)
		-- Inside the frame's red edge and gold line.
		local placed = Skin.place("frame", 720, usualBoard)
		local inset = if placed then math.ceil(placed.scale * Skin.FRAME_EDGE) else 6
		-- Grown to fit (fit): down to the screen's bottom edge first, so the
		-- sign stays put while it can, then up.
		local wanted = wantedBody
		if wanted then
			local usual = usualBoard + top + bottom
			local grown = math.min(top + bottom + bodyTop + wanted + inset, height - 2 * PANEL_EDGE)
			if grown > usual then
				local usualTop = height * 0.52 - usual / 2
				local topY = math.max(PANEL_EDGE, math.min(usualTop, height - PANEL_EDGE - grown))
				root.Size = UDim2.new(0.7, 2 * side, 0, grown)
				root.Position = UDim2.new(0.5, 0, 0, topY + grown / 2)
				limits.MaxSize = Vector2.new(720 + 2 * side, grown)
			end
		elseif hugged then
			local room = usualBoard - bodyTop - inset
			local needed = math.ceil(hugged(room))
			if needed < room then
				root.Size = UDim2.new(0.7, 2 * side, 0, top + bodyTop + needed + inset + bottom)
			end
		end
		board.Position = UDim2.fromOffset(side, top)
		board.Size = UDim2.new(1, -2 * side, 1, -(top + bottom))
		sign.Position = UDim2.new(0.5, 0, 0, top)
		sign.Size = UDim2.new(0.56, 0, 0, signHeight)
		letters.Size =
			UDim2.new(1, -2 * math.floor(signHeight * (if signIcon then SIGN_ICON_IN else SIGN_END)), 0.86, 0)
		close.Position = UDim2.new(1, -side, 0, top)
		close.Size = UDim2.fromOffset(closeSize, closeSize)
		window.Position = UDim2.fromOffset(inset, inset)
		window.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
		-- What is in it starts 12 px from the frame's left edge and ends 16 px
		-- from its right one (room for the scroll bar), whatever the inset.
		body.Position = UDim2.fromOffset(inset, bodyTop)
		body.Size = UDim2.new(1, -2 * inset, 1, -(bodyTop + inset))
		bodyPadding.PaddingLeft = UDim.new(0, 12 - inset)
		bodyPadding.PaddingRight = UDim.new(0, 16 - inset)
	end
	local screen = if parent:IsA("ScreenGui") then parent else parent:FindFirstAncestorOfClass("ScreenGui")
	if screen then
		Kit.onHeight(screen, resize)
	else
		resize(600)
	end

	root.Parent = parent

	-- The opening bounce shrinks AbsoluteSize while it plays: this divides it
	-- back out.
	local function bodyWidth(): number
		local factor = if scale.Scale > 0 then scale.Scale else 1
		return math.floor(body.AbsoluteSize.X / factor + 0.5)
	end

	local showing = false
	return {
		root = root,
		body = body,
		width = function(): number
			local sides = bodyPadding.PaddingLeft.Offset + bodyPadding.PaddingRight.Offset
			return math.max(bodyWidth() - sides, 0)
		end,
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
		hug = function(sizeUp: (room: number) -> number)
			hugged = sizeUp
			local laidOut = -1 -- for this width
			local function again()
				local height = lastHeight
				if height then
					resize(height)
				end
			end
			body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				-- Its width, that is: `room` is the height. The opening bounce
				-- changes it on every frame too, but not what fits in it.
				local width = bodyWidth()
				if math.abs(width - laidOut) > 1 then
					laidOut = width
					again()
				end
			end)
			again()
		end,
		letters = function(): (Vector2, Vector2)
			local line = letters.TextBounds
			local middle = letters.AbsolutePosition + letters.AbsoluteSize / 2
			local top = middle.Y - line.Y / 2
			return Vector2.new(middle.X - line.X / 2, top + line.Y * SIGN_CAPS_TOP),
				Vector2.new(middle.X + line.X / 2, top + line.Y * SIGN_CAPS_BOTTOM)
		end,
		show = function()
			showing = true
			root.Visible = true
			if not GuiService.ReducedMotionEnabled then
				scale.Scale = PANEL_FROM
				Kit.tween(scale, "scale", Theme.Tweens.open, { Scale = 1 })
				Kit.lightUp(sign, shine, SIGN_SHINE)
			end
			Kit.tween(root, "fade", Theme.Tweens.appear, { GroupTransparency = 0 })
		end,
		hide = function()
			showing = false
			if not GuiService.ReducedMotionEnabled then
				Kit.tween(scale, "scale", Theme.Tweens.close, { Scale = Theme.CLOSE_TO })
			end
			local fade = Kit.tween(root, "fade", Theme.Tweens.close, { GroupTransparency = 1 })
			fade.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and not showing then
					root.Visible = false
					Kit.forget(scale)
					scale.Scale = 1 -- what is in it is measured at its real size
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

-- Press: squash to 0.92 and back (0.1 s each). For what you tap that is not
-- a key: a card, a chip, a toy on the rail (a key sinks by itself).
function Kit.press(object: GuiObject)
	local scale = scaleOf(object)
	local down = Kit.tween(scale, "scale", Theme.Tweens.press, { Scale = 0.92 })
	down.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			Kit.tween(scale, "scale", Theme.Tweens.press, { Scale = 1 })
		end
	end)
end

-- ONE RULE FOR ALL OF THEM: an object grows from its AnchorPoint. So
-- whatever pops, is stamped or pressed has its anchor in its middle
-- (Kit.box puts it there), or it drifts to one side as it grows.

-- Pop: grow to `size` (1.1) and settle back. Rewards, cash going up.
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

local LAND_FROM = 0.72 -- how big a small thing is as it comes, and as it goes

-- Land: a small thing that has just come is there at once and settles with a
-- bounce, as a menu does.
function Kit.land(object: GuiObject)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local scale = scaleOf(object)
	scale.Scale = LAND_FROM
	Kit.tween(scale, "scale", Theme.Tweens.open, { Scale = 1 })
end

-- Leave: it shrinks, twice as fast as it came. `gone` runs after it (at once
-- with Reduced Motion).
function Kit.leave(object: GuiObject, gone: () -> ())
	if GuiService.ReducedMotionEnabled then
		gone()
		return
	end
	Kit.tween(scaleOf(object), "scale", Theme.Tweens.close, { Scale = LAND_FROM })
	task.delay(Theme.Tweens.close.Time, gone)
end

local STAMP_FROM = 1.9 -- how big a mark is over the paper

-- Stamp: a mark comes down on the paper and hits it. What says "done" or
-- "yours": a goal's check, a star you won. `hit` runs as it lands (at once
-- with Reduced Motion): there the paper gives (Kit.press) and lights up.
function Kit.stamp(mark: GuiObject, hit: (() -> ())?)
	if GuiService.ReducedMotionEnabled then
		if hit then
			hit()
		end
		return
	end
	local scale = scaleOf(mark)
	scale.Scale = STAMP_FROM
	local down = Kit.tween(scale, "scale", Theme.Tweens.stamp, { Scale = 1 })
	down.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and hit then
			hit()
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

-- A dark plate can't turn a colour, so a flash lights it from behind.
local HALO = "Halo"
local HALO_WIDE, HALO_TALL = 1.4, 2.5 -- that light, in sizes of the plate
local DARK_PIECES: { [string]: boolean } = { plaque = true, frame = true, chip_dark = true, bar = true }

local function lightBehind(object: GuiObject, color: Color3)
	local found = object:FindFirstChild(HALO)
	local light = if found and found:IsA("ImageLabel")
		then found
		else Kit.picture(object, "glow", {
			name = HALO,
			size = UDim2.fromScale(HALO_WIDE, HALO_TALL),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
		})
	light.ZIndex = -2 -- the piece is at -1
	light.ImageColor3 = color
	light.ImageTransparency = 0
	Kit.tween(light, "light", Theme.Tweens.glow, { ImageTransparency = 1 })
end

-- Flash: the object's piece turns `color` and fades back (0.35 s), or is lit
-- from behind if it is a dark one. In its plain look the background does.
function Kit.flash(object: GuiObject, color: Color3)
	local skin = skinOf(object)
	if skin then
		local piece = object:GetAttribute(PIECE_ATTRIBUTE)
		local dark = type(piece) == "string" and DARK_PIECES[piece] == true
		if dark then
			lightBehind(object, color)
		end
		-- Only partly: the piece keeps its light and shade, and what is on it reads.
		skin.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), if dark then 0.6 else 0.35)
		Kit.tween(skin, "color", Theme.Tweens.flash, { ImageColor3 = tintOf(object) })
		return
	end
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
