--!strict
-- ToastController: short messages at the top centre (docs/05-UI.md section
-- 4.3) and the Legendary banner (section 4.4). It replaces the placeholder
-- AnnouncementController.
--
--   * Toasts: info (purple, 3 s), success (green, 3 s), warning (amber,
--     5 s), error (red, 4 s) and rarity (gold text, 5 s: a Legendary guest
--     in someone else's cinema), each with its icon on the left (D-035).
--     At most 3 show; a 4th pushes the oldest out. While a menu is open only
--     one shows, so they never pile up over its title plate (playtest
--     2026-12-09, finding 7: two "hired!" toasts covered STAFF). The same
--     text twice in a row becomes one toast with "x2".
--   * Banner: a star guest arriving at YOUR cinema ("LEGENDARY GUEST!"), or a
--     Mythic arriving anywhere on the server ("MYTHIC GUEST!", D-045). It
--     slides down with a bounce, a shine sweeps across, it stays 4 s; a
--     second one waits its turn.
--   * Legendary, Mythic and rarity messages also go in the chat, in gold.
--   * Sticky toasts stay until taken back (stick / unstick): build mode's
--     warnings that stay (section 5.7), and a star's photo while you build or
--     read a menu (D-103). They sit above the passing toasts, only as wide as
--     their words, and a tap on one calls back.
--
-- Server messages arrive on the "Announce" remote as (text, kind?, topic?);
-- kind defaults to "info". A message with a topic that is muted (mute) is
-- dropped: the guide keeps "turnedAway" quiet while it runs. One with a
-- topic that is held (hold) waits: the newest shows when the hold ends,
-- if it is still fresh; build mode holds "turnedAway". Client code
-- calls ToastController.show(text, kind), or showQuiet for a toast whose
-- sound plays elsewhere. Sales never make toasts: the "+$5" pop-ups are
-- their feedback.
--
-- Sounds (D-063, shared/Audio): a success chimes, an error buzzes, topic
-- "land" (land bought, a floor unlocked, a basement dug) plays a short
-- fanfare; info, warnings and rarity toasts are quiet, and so are
-- showQuiet's (the NEXT GOAL chip's ka-ching is its sound). A chime keeps
-- quiet right after the sound of what you did (a hire's bell, the coins of
-- something you sold in build mode): one action, one sound. All the menu
-- sounds load at start, here.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local player = Players.LocalPlayer

local ToastController = {}

local MAX_TOASTS = 3
local MAX_TOASTS_OVER_MENU = 1 -- while a menu (Panels) is open
local MAX_TEXT = 200 -- characters; the server's messages are far shorter
local BANNER_SECONDS = 4
local BANNER_TITLE = "LEGENDARY GUEST!"
local MYTHIC_TITLE = "MYTHIC GUEST!"
local ICON_SHARE = 1.7 -- a toast's icon, per px of its text size
local PAD = 7 -- px over and under a toast's words
local GOLD_HEX = "#FFC828"
local SOUND_GAP = 0.15 -- seconds: toasts closer together than this make one sound
local LAND_TOPIC = "land" -- Systems/Land: land bought, a floor unlocked, a basement dug
local QUIET = "quiet" -- showQuiet: the toast's sound plays elsewhere
local KINDS: { [string]: true } = {
	info = true,
	success = true,
	warning = true,
	error = true,
	rarity = true,
	legendary = true,
	mythic = true,
}

type Toast = {
	frame: CanvasGroup,
	card: Frame,
	icon: GuiObject,
	label: TextLabel,
	text: string,
	kind: string,
	count: number,
	token: number, -- bumped on every merge, so only the newest timer removes it
	leaving: boolean,
}

type Sticky = {
	button: TextButton, -- what a tap hits: the card, and more under it if a finger needs that
	card: Frame,
	icon: GuiObject,
	label: TextLabel,
	onTap: (() -> ())?,
}

local stack: Frame? = nil
local toasts: { Toast } = {} -- oldest first
local stickies: { [string]: Sticky } = {}
local topOffset = 0 -- px the toasts sit lower: the most any source asks for (setTopOffset)
local offsets: { [string]: number } = {} -- by source: "build" (under build mode's top bar), "goal" (under the NEXT GOAL chip)
local nextOrder = 0
local textSize = 16
local muted: { [string]: boolean? } = {} -- topics whose server messages are dropped (mute)
local held: { [string]: boolean? } = {} -- topics whose server messages wait (hold)
local waiting: { [string]: { text: string, kind: string, at: number } } = {} -- the newest held message, by topic
local HOLD_FRESH_SECONDS = 120 -- a held message older than this is dropped when the hold ends
local lastSoundAt = -math.huge -- os.clock() of the last toast sound

type Banner = {
	root: CanvasGroup,
	title: TextLabel,
	body: TextLabel,
	shine: UIGradient,
}

type BannerEntry = { title: string, text: string }

local banner: Banner? = nil
local bannerQueue: { BannerEntry } = {}
local bannerBusy = false

local BANNER_SHOWN = UDim2.fromScale(0.5, 0.03)
local BANNER_HIDDEN = UDim2.fromScale(0.5, -0.4)

-- TOASTS -------------------------------------------------------------------------

-- A toast's face, top and bottom colours, by kind.
local function faceOf(kind: string): (Color3, Color3)
	local colors = Theme.Toasts[kind] or Theme.Toasts.info
	return colors[1], colors[2]
end

-- Fills a toast's or a sticky's card: its kind's icon on the left (or
-- `picture`) and its outlined text after it. The card grows with the text.
local function fill(card: GuiObject, kind: string, text: string, picture: string?): (GuiObject, TextLabel)
	local top, bottom = faceOf(kind)
	Kit.gradient(card, top, bottom)
	local iconSize = math.floor(textSize * ICON_SHARE)
	local padding = Instance.new("UIPadding")
	padding.Name = "Padding"
	padding.PaddingTop = UDim.new(0, PAD)
	padding.PaddingBottom = UDim.new(0, PAD)
	padding.PaddingLeft = UDim.new(0, iconSize + 16)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = card
	-- In the padding on the left (a negative offset from the text's side).
	local icon = Kit.icon(card, picture or Theme.ToastIcons[kind] or "sparkle", {
		name = "Icon",
		size = UDim2.fromOffset(iconSize, iconSize),
		position = UDim2.new(0, -(iconSize + 8), 0.5, 0),
		anchor = Vector2.new(0, 0.5),
	})
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = Theme.FONT
	label.TextSize = textSize
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = if kind == "rarity" then Theme.Colors.heading else Theme.Colors.text
	label.Text = text
	Kit.outline(label, Theme.TEXT_MAX)
	label.Parent = card
	return icon, label
end

-- After the screen's height changes: the text size, and the icon and the
-- room for it.
local function resizeCard(card: GuiObject, icon: GuiObject, label: TextLabel)
	label.TextSize = textSize
	local iconSize = math.floor(textSize * ICON_SHARE)
	icon.Size = UDim2.fromOffset(iconSize, iconSize)
	icon.Position = UDim2.new(0, -(iconSize + 8), 0.5, 0)
	local padding = card:FindFirstChild("Padding")
	if padding and padding:IsA("UIPadding") then
		padding.PaddingLeft = UDim.new(0, iconSize + 16)
	end
end

-- A sticky stays, so it hides as little as it can: its card is as wide as its
-- words, at most as wide as the stack. (A star posing while you built lay
-- over half of the cinema.) The card is thinner than a finger needs, so a tap
-- right under it counts too.
local function hug(sticky: Sticky)
	local list = stack
	local padding = sticky.card:FindFirstChild("Padding")
	if list == nil or padding == nil or not padding:IsA("UIPadding") then
		return
	end
	local sides = padding.PaddingLeft.Offset + padding.PaddingRight.Offset
	local room = list.AbsoluteSize.X - sides
	if room <= 0 then
		return -- not on the screen yet
	end
	sticky.label.Size = UDim2.fromOffset(room, 0)
	local words = sticky.label.TextBounds
	local width, height = sides + math.ceil(words.X), math.ceil(words.Y) + 2 * PAD
	sticky.card.Size = UDim2.fromOffset(width, height)
	sticky.button.Size = UDim2.fromOffset(width, math.max(Theme.MIN_TAP, height))
end

local function ensureStack(): Frame
	local existing = stack
	if existing then
		return existing
	end
	local gui = Kit.screenGui("Toasts", 5)
	local list = Instance.new("Frame")
	list.Name = "Stack"
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.new(0.5, 0, 0, Theme.PADDING + topOffset)
	list.Size = UDim2.fromScale(0.56, 0.5)
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list
	Kit.onHeight(gui, function(height: number)
		textSize = Theme.textSize(height, 0.05, 14, 24)
		for _, toast in toasts do
			resizeCard(toast.card, toast.icon, toast.label)
		end
		for _, sticky in stickies do
			resizeCard(sticky.card, sticky.icon, sticky.label)
			hug(sticky)
		end
	end)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, sticky in stickies do
			hug(sticky)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	stack = list
	return list
end

local function remove(toast: Toast, quick: boolean?)
	if toast.leaving then
		return
	end
	toast.leaving = true
	local index = table.find(toasts, toast)
	if index then
		table.remove(toasts, index)
	end
	local fade = Kit.tween(
		toast.frame,
		"fade",
		if quick then Theme.Tweens.close else Theme.Tweens.fade,
		{ GroupTransparency = 1 }
	)
	fade.Completed:Connect(function()
		Kit.forget(toast.frame)
		toast.frame:Destroy()
	end)
end

-- How many toasts may show at once now.
local function maxToasts(): number
	return if Panels.current() ~= nil then MAX_TOASTS_OVER_MENU else MAX_TOASTS
end

-- Takes out the oldest toasts quickly until `most` are left.
local function trim(most: number)
	while #toasts > most do
		remove(toasts[1], true)
	end
end

-- Toasts still fading out go at once, so a new toast takes its place in the
-- stack now. Otherwise it showed a place lower for a moment, over an open
-- menu's title plate (PR 56 Studio test: 41 px for 0.15 s).
local function dropLeaving(list: Frame)
	local current: { [Instance]: boolean } = {}
	for _, toast in toasts do
		current[toast.frame] = true
	end
	for _, child in list:GetChildren() do
		if child.Name == "Toast" and not current[child] then
			Kit.forget(child)
			child:Destroy()
		end
	end
end

local function schedule(toast: Toast)
	toast.token += 1
	local token = toast.token
	task.delay(Theme.TOAST_SECONDS[toast.kind] or 3, function()
		if toast.token == token then
			remove(toast)
		end
	end)
end

-- A toast's sound (see the top).
local function sound(kind: string, topic: string?)
	if topic == QUIET then
		return
	end
	local cue: Audio.Cue? = nil
	if topic == LAND_TOPIC then
		cue = Audio.ui.land
	elseif kind == "error" then
		cue = Audio.ui.error
	elseif kind == "success" and SoundBank.sinceUi() >= Audio.mix.uiGap then
		cue = Audio.ui.success
	end
	local now = os.clock()
	if cue == nil or now - lastSoundAt < SOUND_GAP then
		return
	end
	lastSoundAt = now
	SoundBank.playCue(cue)
end

-- A toast. `topic`: what it is about, for its sound ("land"), or QUIET.
local function present(text: string, kind: string?, topic: string?)
	local list = ensureStack()
	local k = if kind and Theme.TOAST_SECONDS[kind] then kind else "info"
	sound(k, topic)
	local newest = toasts[#toasts]
	if newest and not newest.leaving and newest.text == text and newest.kind == k then
		newest.count += 1
		newest.label.Text = `{text}  x{newest.count}`
		Kit.pop(newest.frame, 1.05)
		schedule(newest)
		return
	end
	trim(maxToasts() - 1)
	dropLeaving(list)

	nextOrder += 1
	-- A CanvasGroup, so the toast fades as one; it clips, so the card sits
	-- 3 px inside it, where its outline still shows.
	local frame = Instance.new("CanvasGroup")
	frame.Name = "Toast"
	frame.LayoutOrder = nextOrder
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 1
	frame.GroupTransparency = 1
	Kit.padding(frame, 3)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Kit.surface(card, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0, 12))
	card.Parent = frame
	local icon, label = fill(card, k, text)
	local scale = Instance.new("UIScale")
	scale.Name = "KitScale" -- Kit.pop reuses it
	scale.Scale = if GuiService.ReducedMotionEnabled then 1 else 0.9
	scale.Parent = frame
	frame.Parent = list

	Kit.tween(frame, "fade", Theme.Tweens.slide, { GroupTransparency = 0 })
	Kit.tween(scale, "scale", Theme.Tweens.slide, { Scale = 1 })
	local toast: Toast = {
		frame = frame,
		card = card,
		icon = icon,
		label = label,
		text = text,
		kind = k,
		count = 1,
		token = 0,
		leaving = false,
	}
	table.insert(toasts, toast)
	schedule(toast)
end

-- Shows a toast. `kind`: "info" (default), "success", "warning", "error" or
-- "rarity".
function ToastController.show(text: string, kind: string?)
	present(text, kind, nil)
end

-- The same, without a sound: for a toast whose sound plays elsewhere (the
-- NEXT GOAL chip's ka-ching).
function ToastController.showQuiet(text: string, kind: string?)
	present(text, kind, QUIET)
end

-- Moves the toasts `pixels` lower, or back up with 0, for `source`
-- (default "build"); they sit as low as the lowest source asks. Build
-- mode puts them under its top bar, so a toast never covers the turn
-- buttons or DONE (the catalog test found one over the < button); the
-- NEXT GOAL chip ("goal", D-054) and the award banner ("award", D-093)
-- put them under themselves.
function ToastController.setTopOffset(pixels: number, source: string?)
	offsets[source or "build"] = math.max(pixels, 0)
	local most = 0
	for _, each in offsets do
		most = math.max(most, each)
	end
	if most == topOffset then
		return
	end
	topOffset = most
	local list = stack
	if list then
		list.Position = UDim2.new(0.5, 0, 0, Theme.PADDING + topOffset)
	end
end

-- Drops the server's messages under `topic` (the Announce remote's third
-- value) while `on`; they don't wait to show later. The guide mutes
-- "turnedAway" (Logic/TurnedAway) while it runs: a new player is already
-- told what to do (playtest 2026-12-09, finding 7: "hire a Cashier" came
-- during step 1, before the first sale).
function ToastController.mute(topic: string, on: boolean)
	muted[topic] = if on then true else nil
	if on then
		waiting[topic] = nil
	end
end

-- STICKY TOASTS (section 5.7) ---------------------------------------------------------

-- Shows a toast that stays until `unstick(id)`, above the passing toasts,
-- such as "Guests can't reach 4 seats. Tap to show them." `kind` as in
-- show (default "warning"); a tap on it calls `onTap`. `picture`: an icon
-- instead of the kind's. The same id again changes its text, colour and
-- callback.
function ToastController.stick(id: string, text: string, kind: string?, onTap: (() -> ())?, picture: string?)
	local list = ensureStack()
	local k = if kind and Theme.TOAST_SECONDS[kind] then kind else "warning"
	local existing = stickies[id]
	if existing then
		existing.label.Text = text
		local top, bottom = faceOf(k)
		Kit.gradient(existing.card, top, bottom)
		Kit.setIcon(existing.icon, picture or Theme.ToastIcons[k] or "sparkle")
		existing.onTap = onTap
		hug(existing)
		return
	end
	local button = Instance.new("TextButton")
	button.Name = `Sticky_{id}`
	button.LayoutOrder = -1 -- above the passing toasts (theirs count up from 1)
	button.BackgroundTransparency = 1
	button.Text = ""
	-- Like a toast, with a gold outline: it can be tapped.
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Parent = button
	local outline = Kit.surface(card, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0, 12), 3)
	outline.Color = Theme.Colors.gold
	local icon, label = fill(card, k, text, picture)
	local sticky: Sticky = { button = button, card = card, icon = icon, label = label, onTap = onTap }
	label:GetPropertyChangedSignal("TextBounds"):Connect(function()
		hug(sticky)
	end)
	button.Activated:Connect(function()
		Kit.press(button)
		local tap = sticky.onTap
		if tap then
			tap()
		end
	end)
	button.Parent = list
	stickies[id] = sticky
	hug(sticky)
	Kit.pop(button, 1.05)
end

-- Takes a sticky toast away (nothing if it is not showing).
function ToastController.unstick(id: string)
	local sticky = stickies[id]
	if sticky == nil then
		return
	end
	stickies[id] = nil
	Kit.forget(sticky.button)
	sticky.button:Destroy()
end

-- LEGENDARY BANNER ------------------------------------------------------------------

local function ensureBanner(): Banner
	local existing = banner
	if existing then
		return existing
	end
	local gui = Kit.screenGui("Banner", 6)
	-- A CanvasGroup, so the banner and its shine fade as one; the card sits
	-- 4 px inside it, where its outline still shows.
	local root = Instance.new("CanvasGroup")
	root.Name = "Legendary"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = BANNER_HIDDEN
	root.Size = UDim2.fromScale(0.6, 0.26)
	root.BackgroundTransparency = 1
	root.Visible = false
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(760, 210)
	limits.Parent = root

	-- A night-purple card with a gold ring and marquee bulbs top and bottom.
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(4, 4)
	card.Size = UDim2.new(1, -8, 1, -8)
	local ring = Kit.surface(card, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0.2, 0), 4)
	ring.Color = Theme.Colors.gold
	card.Parent = root
	Kit.bulbs(card, { count = 17, y = 0.09, size = 0.07, from = 0.06, to = 0.94, watch = root })
	Kit.bulbs(card, { count = 17, y = 0.91, size = 0.07, from = 0.06, to = 0.94, watch = root })

	local title = Kit.label(card, {
		name = "Title",
		text = BANNER_TITLE,
		size = UDim2.fromScale(0.66, 0.36),
		position = UDim2.fromScale(0.5, 0.17),
		anchor = Vector2.new(0.5, 0),
		color = Theme.Colors.heading,
		maxText = 44,
		stroke = true,
		font = "title",
	})
	for _, x in { 0.1, 0.9 } do
		local star = Kit.icon(card, "star", {
			name = "Star",
			size = UDim2.fromScale(0.36, 0.36),
			position = UDim2.fromScale(x, 0.35),
			anchor = Vector2.new(0.5, 0.5),
		})
		star.SizeConstraint = Enum.SizeConstraint.RelativeYY
	end
	local body = Kit.label(card, {
		name = "Body",
		size = UDim2.fromScale(0.86, 0.3),
		position = UDim2.fromScale(0.5, 0.56),
		anchor = Vector2.new(0.5, 0),
		maxText = 28,
		stroke = true,
	})

	-- The shine: a white stripe that a UIGradient slides across once.
	local shineFrame = Instance.new("Frame")
	shineFrame.Name = "Shine"
	shineFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	shineFrame.BorderSizePixel = 0
	shineFrame.Size = UDim2.fromScale(1, 1)
	shineFrame.ZIndex = 3
	shineFrame.Parent = card
	Kit.corner(shineFrame, UDim.new(0.2, 0))
	local shine = Instance.new("UIGradient")
	shine.Rotation = 20
	shine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shine.Offset = Vector2.new(-1, 0)
	shine.Parent = shineFrame

	root.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local made: Banner = { root = root, title = title, body = body, shine = shine }
	banner = made
	return made
end

local function showNextBanner()
	if bannerBusy then
		return
	end
	local entry = table.remove(bannerQueue, 1)
	if entry == nil then
		return
	end
	bannerBusy = true
	local b = ensureBanner()
	b.title.Text = entry.title
	b.body.Text = entry.text
	b.root.Visible = true
	b.root.GroupTransparency = 0
	if GuiService.ReducedMotionEnabled then
		b.root.Position = BANNER_SHOWN
	else
		b.root.Position = BANNER_HIDDEN
		Kit.tween(b.root, "position", Theme.Tweens.banner, { Position = BANNER_SHOWN })
		b.shine.Offset = Vector2.new(-1, 0)
		task.delay(0.3, function()
			Kit.tween(b.shine, "offset", Theme.Tweens.shimmer, { Offset = Vector2.new(1, 0) })
		end)
	end
	task.delay(BANNER_SECONDS, function()
		local out = Kit.tween(b.root, "fade", Theme.Tweens.fade, { GroupTransparency = 1 })
		out.Completed:Wait()
		b.root.Visible = false
		bannerBusy = false
		showNextBanner()
	end)
end

-- Shows the star banner (after any banner already showing), titled
-- "LEGENDARY GUEST!" unless another title is given.
function ToastController.banner(text: string, title: string?)
	table.insert(bannerQueue, { title = title or BANNER_TITLE, text = text })
	showNextBanner()
end

-- Whether the star banner is on the screen now, or about to be: the NEW
-- FILM banner (NewFilmController, D-083) waits for it, so on a small screen
-- they never cover each other.
function ToastController.bannerOn(): boolean
	return bannerBusy
end

-- Whether a toast is on the screen now (not a sticky one, which stays): the
-- award banner (AwardController, D-093) comes up in the same place, so it
-- lets them go first.
function ToastController.showing(): boolean
	return #toasts > 0
end

-- CHAT ---------------------------------------------------------------------------------

local function escapeRichText(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function showInChat(text: string)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(`<font color="{GOLD_HEX}">{escapeRichText(text)}</font>`)
	end
end

function ToastController.init() end

-- A server message, as its kind shows it.
local function deliver(message: string, kind: string, topic: string?)
	if kind == "legendary" then
		showInChat(message)
		ToastController.banner(message)
	elseif kind == "mythic" then
		showInChat(message)
		ToastController.banner(message, MYTHIC_TITLE)
	elseif kind == "rarity" then
		showInChat(message)
		ToastController.show(message, "rarity")
	else
		present(message, kind, topic)
	end
end

-- Holds the server's messages under `topic` while `on`: the newest waits
-- (older ones are dropped) and shows when the hold ends, unless it is more
-- than HOLD_FRESH_SECONDS old by then. Build mode holds "turnedAway"
-- (TutorialController): nobody sells while you build, and you can't hire
-- or train from there (playtest 2026-12-25, finding 4: all 5 "Your line is
-- full" notices came in build mode). A muted topic is dropped, held or not.
function ToastController.hold(topic: string, on: boolean)
	if on then
		held[topic] = true
		return
	end
	if not held[topic] then
		return
	end
	held[topic] = nil
	local message = waiting[topic]
	waiting[topic] = nil
	if message and os.clock() - message.at <= HOLD_FRESH_SECONDS and not muted[topic] then
		deliver(message.text, message.kind, topic)
	end
end

function ToastController.start()
	-- A menu opening over a pile of toasts keeps only the newest.
	Panels.onChanged(function(name: string?)
		if name ~= nil then
			trim(MAX_TOASTS_OVER_MENU)
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Announce")
	assert(remote:IsA("RemoteEvent"), "Announce must be a RemoteEvent")
	remote.OnClientEvent:Connect(function(text: unknown, kind: unknown, topic: unknown)
		if type(text) ~= "string" or text == "" then
			return
		end
		if type(topic) == "string" and muted[topic] then
			return
		end
		local cut = utf8.offset(text, MAX_TEXT + 1) -- never split a character
		local message = if cut then string.sub(text, 1, cut - 1) else text
		local k = if type(kind) == "string" and KINDS[kind] then kind else "info"
		if type(topic) == "string" and held[topic] then
			waiting[topic] = { text = message, kind = k, at = os.clock() }
			return
		end
		deliver(message, k, if type(topic) == "string" then topic else nil)
	end)
	-- Every menu sound, loaded now so the first of each plays on time.
	local ids: { string } = {}
	for _, cue in Audio.ui do
		table.insert(ids, cue.id)
	end
	task.spawn(SoundBank.preload, ids)
end

return ToastController
