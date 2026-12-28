--!strict
-- ToastController: short messages at the top centre (docs/05-UI.md section
-- 4.3) and the Legendary banner (section 4.4). It replaces the placeholder
-- AnnouncementController.
--
--   * Toasts: small paper cards, as wide as their words (D-104), whose icon
--     and tint say the kind: info (3 s), success (3 s), warning (5 s), error
--     (4 s) and rarity (gold card stock, 5 s: a Legendary guest in someone
--     else's cinema).
--     At most 3 show; a 4th pushes the oldest out. While a menu is open only
--     one shows, so they never pile up over its sign (playtest
--     2026-12-09, finding 7: two "hired!" toasts covered STAFF); where it
--     would cut the sign's letters in half (a phone), it lies right on them.
--     The same text twice in a row becomes one toast with "x2".
--   * Banner: a star guest arriving at YOUR cinema ("LEGENDARY GUEST!"), or a
--     Mythic arriving anywhere on the server ("MYTHIC GUEST!", D-045), on a
--     lit sign over a dark board with bulbs. It slides down with a bounce,
--     its light comes on, a shine sweeps across, it stays 4 s and goes back
--     up; a second one waits its turn.
--   * Legendary, Mythic and rarity messages also go in the chat, in gold.
--   * Sticky toasts stay until taken back (stick / unstick): build mode's
--     warnings that stay (section 5.7), and a star that poses for a photo
--     while you build or read a menu (D-103). They sit above the passing
--     toasts, and a tap on one, or right under it, calls back.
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
-- showQuiet's (the goal chip's ka-ching is its sound). A chime keeps
-- quiet right after the sound of what you did (a hire's bell, the coins of
-- something you sold in build mode): one action, one sound. All the menu
-- sounds load at start, here.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local TextFit = require(Shared:WaitForChild("Logic"):WaitForChild("TextFit"))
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
local ICON_SHARE = 2.1 -- a toast's icon, per px of its text size
local MARGIN_TOP, MARGIN_BOTTOM = 3, 6 -- px round a toast's card, for its shadow and an icon taller than it
local MENU_LANDS = Theme.Tweens.open.Time + 0.05 -- seconds: an opening menu is where it stays then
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

-- A card with an icon and words on it: what a toast and a sticky show.
type Notice = {
	card: GuiObject,
	icon: GuiObject,
	label: TextLabel,
	text: string, -- its words, without the line breaks layoutNotice puts in
	holder: GuiObject?, -- a toast's CanvasGroup, as tall as the card and its shadow
	tap: GuiObject?, -- a sticky's button, as tall as a finger needs
	least: number, -- px: the card is at least this wide (stand)
}

type Toast = {
	frame: CanvasGroup,
	notice: Notice,
	text: string,
	kind: string,
	count: number,
	token: number, -- bumped on every merge, so only the newest timer removes it
	leaving: boolean,
}

type Sticky = {
	button: TextButton, -- what a tap hits; the card you see is on it
	notice: Notice,
	onTap: (() -> ())?,
}

local stack: Frame? = nil
local toasts: { Toast } = {} -- oldest first
local stickies: { [string]: Sticky } = {}
local topOffset = 0 -- px the toasts sit lower: the most any source asks for (setTopOffset)
local offsets: { [string]: number } = {} -- by source: "build" (under build mode's top bar), "goal" (under the goal chip)
local menuLanded = false -- a menu is open and its opening bounce is over
local standsAt = -1 -- px: where the stack is, or slides to (stand)
local nextOrder = 0
local textSize = 16
local muted: { [string]: boolean? } = {} -- topics whose server messages are dropped (mute)
local held: { [string]: boolean? } = {} -- topics whose server messages wait (hold)
local waiting: { [string]: { text: string, kind: string, at: number } } = {} -- the newest held message, by topic
local HOLD_FRESH_SECONDS = 120 -- a held message older than this is dropped when the hold ends
local lastSoundAt = -math.huge -- os.clock() of the last toast sound

type Banner = {
	root: CanvasGroup,
	sign: Frame,
	title: TextLabel,
	body: TextLabel,
	shine: UIGradient,
}

type BannerEntry = { title: string, text: string }

local banner: Banner? = nil
local bannerQueue: { BannerEntry } = {}
local bannerBusy = false

local BANNER_SHOWN = UDim2.new(0.5, 0, 0, -4) -- over the goal chip, and the reward that sticks out on top of it
local BANNER_HIDDEN = UDim2.fromScale(0.5, -0.4)

-- TOASTS -------------------------------------------------------------------------

-- What a notice of `kind` is printed on.
local function paint(card: GuiObject, kind: string)
	if kind == "rarity" then
		Kit.plate(card, "card_gold")
	else
		local paper = Theme.Toasts[kind] or Theme.Toasts.info
		Kit.plate(card, "card")
		Kit.paper(card, paper[1], paper[2])
	end
end

-- Sizes a notice to its words, at most as wide as the stack. Its icon lies
-- over the card's left end.
local function layoutNotice(notice: Notice)
	local list = stack
	if list == nil then
		return
	end
	local card, icon, label = notice.card, notice.icon, notice.label
	local side = math.floor(textSize * ICON_SHARE)
	local over = math.floor(side * 0.2) -- the icon's part outside the card
	local left = side - over + math.floor(textSize * 0.35)
	local right = math.floor(textSize * 0.8)
	local room = math.max(list.AbsoluteSize.X - 2 * over - left - right, 0)
	label.Text = TextFit.lines(notice.text, room * TextFit.LINE / textSize)
	label.TextSize = textSize
	label.Size = UDim2.fromOffset(room, 0)
	label.Position = UDim2.new(0, left, 0.5, 0)
	local words = label.TextBounds
	local height = math.max(math.ceil(words.Y + textSize * 0.7), math.floor(side * 0.92))
	card.Size = UDim2.fromOffset(math.max(left + math.ceil(words.X) + right, notice.least), height)
	icon.Size = UDim2.fromOffset(side, side)
	icon.Position = UDim2.new(0, side // 2 - over, 0.5, 0)
	local holder, tap = notice.holder, notice.tap
	if holder then
		card.Position = UDim2.new(0.5, over // 2, 0, MARGIN_TOP)
		holder.Size = UDim2.new(1, 0, 0, height + MARGIN_TOP + MARGIN_BOTTOM)
	elseif tap then
		-- The card is thinner than a finger needs, so right under it counts too.
		card.Position = UDim2.new(0.5, 0, 0, height // 2)
		tap.Size = UDim2.fromOffset(card.Size.X.Offset, math.max(height, Theme.MIN_TAP))
	end
end

-- Puts the stack under the cash, as low as the lowest source asks
-- (setTopOffset). While a menu is open the one toast there is lies right on
-- the letters of its sign, and hides all of them, where it would hide half
-- of them: on a phone the sign is just under the cash. A sticky stays for as
-- long as a star poses, so it leaves the letters alone: it goes up to the
-- cash's edge.
local function stand(slide: boolean)
	local list = stack
	local gui = if list then list.Parent else nil
	if list == nil or gui == nil or not gui:IsA("ScreenGui") then
		return
	end
	local usual = Theme.PADDING + topOffset
	local down = 0
	local from: Vector2?, to: Vector2? = nil, nil
	if menuLanded then
		from, to = Panels.letters()
	end
	local newest = toasts[#toasts]
	local _, staying = next(stickies)
	if staying then
		if from then
			local bottom = gui.AbsolutePosition.Y + usual + staying.notice.card.Size.Y.Offset
			down = -math.clamp(bottom + 1 - from.Y, 0, Theme.PADDING)
		end
	elseif newest then
		local notice = newest.notice
		local least = 0
		if from and to then
			local top = gui.AbsolutePosition.Y + usual + MARGIN_TOP
			down = TextFit.cover(top, notice.card.Size.Y.Offset, from.Y, to.Y) - top
			least = if down > 0 then math.ceil(to.X - from.X + 2 * textSize) else 0
		end
		if least ~= notice.least then
			notice.least = least
			layoutNotice(notice)
		end
	end
	local top = math.floor(usual + down + 0.5)
	if top == standsAt then
		return
	end
	standsAt = top
	local place = UDim2.new(0.5, 0, 0, top)
	if slide and not GuiService.ReducedMotionEnabled then
		Kit.tween(list, "place", Theme.Tweens.slide, { Position = place })
	else
		Kit.forget(list)
		list.Position = place
	end
end

-- The picture on a notice of `kind`.
local function pictureOf(kind: string): string
	return Theme.ToastIcons[kind] or "sparkle"
end

-- Makes `card` a notice of `kind`: `picture` and `text` on it.
local function write(card: GuiObject, kind: string, picture: string, text: string): Notice
	paint(card, kind)
	local icon = Kit.icon(card, picture, { anchor = Vector2.new(0.5, 0.5) })
	icon.ZIndex = 2
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.FontFace = Theme.Fonts.body
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Theme.Colors.ink
	label.Parent = card
	local notice: Notice = {
		card = card,
		icon = icon,
		label = label,
		text = text,
		holder = nil,
		tap = nil,
		least = 0,
	}
	label:GetPropertyChangedSignal("TextBounds"):Connect(function()
		layoutNotice(notice)
		stand(false)
	end)
	return notice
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
	list.Size = UDim2.fromScale(0.56, 0.5)
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 2)
	layout.Parent = list
	stack = list
	stand(false)
	local function layoutAll()
		for _, toast in toasts do
			layoutNotice(toast.notice)
		end
		for _, sticky in stickies do
			layoutNotice(sticky.notice)
		end
		stand(false)
	end
	Kit.onHeight(gui, function(height: number)
		textSize = Theme.noteSize(height)
		layoutAll()
	end)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutAll)
	gui.Parent = player:WaitForChild("PlayerGui")
	return list
end

local function remove(toast: Toast)
	if toast.leaving then
		return
	end
	toast.leaving = true
	local index = table.find(toasts, toast)
	if index then
		table.remove(toasts, index)
	end
	local scale = toast.frame:FindFirstChildWhichIsA("UIScale")
	if scale and not GuiService.ReducedMotionEnabled then
		Kit.tween(scale, "scale", Theme.Tweens.close, { Scale = Theme.CLOSE_TO })
	end
	local fade = Kit.tween(toast.frame, "fade", Theme.Tweens.close, { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		if scale then
			Kit.forget(scale)
		end
		Kit.forget(toast.frame)
		toast.frame:Destroy()
	end)
end

-- How many toasts may show at once now.
local function maxToasts(): number
	return if Panels.current() ~= nil then MAX_TOASTS_OVER_MENU else MAX_TOASTS
end

-- Takes out the oldest toasts until `most` are left.
local function trim(most: number)
	while #toasts > most do
		remove(toasts[1])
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
		newest.notice.text = `{text}  x{newest.count}`
		layoutNotice(newest.notice)
		Kit.pop(newest.frame, 1.05)
		schedule(newest)
		return
	end
	trim(maxToasts() - 1)
	dropLeaving(list)

	nextOrder += 1
	-- A CanvasGroup, so the toast fades as one; it clips, so it is bigger
	-- than the card (layoutNotice).
	local frame = Instance.new("CanvasGroup")
	frame.Name = "Toast"
	frame.LayoutOrder = nextOrder
	frame.BackgroundTransparency = 1
	frame.GroupTransparency = 1
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Parent = frame
	local notice = write(card, k, pictureOf(k), text)
	notice.holder = frame
	local scale = Instance.new("UIScale")
	scale.Name = "KitScale" -- Kit.pop reuses it
	scale.Scale = if GuiService.ReducedMotionEnabled then 1 else 0.7
	scale.Parent = frame
	frame.Parent = list
	layoutNotice(notice)

	Kit.tween(frame, "fade", Theme.Tweens.appear, { GroupTransparency = 0 })
	Kit.tween(scale, "scale", Theme.Tweens.open, { Scale = 1 })
	local toast: Toast = {
		frame = frame,
		notice = notice,
		text = text,
		kind = k,
		count = 1,
		token = 0,
		leaving = false,
	}
	table.insert(toasts, toast)
	stand(false)
	schedule(toast)
end

-- Shows a toast. `kind`: "info" (default), "success", "warning", "error" or
-- "rarity".
function ToastController.show(text: string, kind: string?)
	present(text, kind, nil)
end

-- The same, without a sound: for a toast whose sound plays elsewhere (the
-- goal chip's ka-ching).
function ToastController.showQuiet(text: string, kind: string?)
	present(text, kind, QUIET)
end

-- Moves the toasts `pixels` lower, or back up with 0, for `source`
-- (default "build"); they sit as low as the lowest source asks. Build
-- mode puts them under its top bar, so a toast never covers the turn
-- buttons or Done (the catalog test found one over the < button); the
-- goal chip ("goal", D-054) and the award banner ("award", D-093)
-- put them under themselves.
function ToastController.setTopOffset(pixels: number, source: string?)
	offsets[source or "build"] = math.max(pixels, 0)
	local most = 0
	for _, each in offsets do
		most = math.max(most, each)
	end
	topOffset = most
	stand(false)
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
-- show (default "warning"), for its icon, or `picture`, an icon of its own: a
-- sticky is gold card stock, as it can be tapped. A tap on it calls `onTap`.
-- A "⚠" before its words is left out: the picture says so already, and our
-- letters have no such sign. The same id again changes its text, icon and
-- callback.
function ToastController.stick(id: string, text: string, kind: string?, onTap: (() -> ())?, picture: string?)
	text = string.gsub(text, "^⚠%s*", "")
	local list = ensureStack()
	local k = if kind and Theme.TOAST_SECONDS[kind] then kind else "warning"
	local shown = picture or pictureOf(k)
	local existing = stickies[id]
	if existing then
		existing.notice.text = text
		layoutNotice(existing.notice)
		Kit.setIcon(existing.notice.icon, shown)
		existing.onTap = onTap
		return
	end
	local button = Instance.new("TextButton")
	button.Name = `Sticky_{id}`
	button.LayoutOrder = -1 -- above the passing toasts (theirs count up from 1)
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.Text = ""
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Parent = button
	local notice = write(card, "rarity", shown, text)
	notice.tap = button
	local sticky: Sticky = { button = button, notice = notice, onTap = onTap }
	button.Activated:Connect(function()
		Kit.press(card)
		local tap = sticky.onTap
		if tap then
			tap()
		end
	end)
	button.Parent = list
	stickies[id] = sticky
	layoutNotice(notice)
	stand(false)
	Kit.pop(card, 1.05)
end

-- Takes a sticky toast away (nothing if it is not showing).
function ToastController.unstick(id: string)
	local sticky = stickies[id]
	if sticky == nil then
		return
	end
	stickies[id] = nil
	local scale = sticky.notice.card:FindFirstChildWhichIsA("UIScale")
	if scale then
		Kit.forget(scale)
	end
	sticky.button:Destroy()
	stand(false)
end

-- LEGENDARY BANNER ------------------------------------------------------------------

local function ensureBanner(): Banner
	local existing = banner
	if existing then
		return existing
	end
	local gui = Kit.screenGui("Banner", 6)
	-- A CanvasGroup, so all of it fades as one; it clips, so the board stays
	-- a little inside it, where its shadow still shows.
	local root = Instance.new("CanvasGroup")
	root.Name = "Legendary"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = BANNER_HIDDEN
	root.Size = UDim2.fromScale(0.6, 0.29)
	root.BackgroundTransparency = 1
	root.Visible = false
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(760, 230)
	limits.Parent = root

	-- Over a cinema's door: a lit sign on a dark board with bulbs under it,
	-- and a star at each end.
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.AnchorPoint = Vector2.new(0.5, 1)
	board.Position = UDim2.new(0.5, 0, 1, -6)
	board.Size = UDim2.new(0.94, 0, 0.72, -6)
	Kit.plate(board, "frame")
	board.Parent = root
	Kit.bulbs(board, { count = 15, y = 0.86, size = 0.11, from = 0.07, to = 0.93, watch = root })

	local sign, title = Kit.sign(root, "Sign", BANNER_TITLE, 52)
	sign.AnchorPoint = Vector2.new(0.5, 0)
	sign.Position = UDim2.fromScale(0.5, 0.02)
	sign.Size = UDim2.fromScale(0.76, 0.5)
	sign.ZIndex = 2
	for _, side in { { at = 0.01, lean = -10 }, { at = 0.99, lean = 10 } } do
		local star = Kit.icon(sign, "star", {
			name = "Star",
			size = UDim2.fromScale(1.02, 1.02),
			position = UDim2.fromScale(side.at, 0.46),
			anchor = Vector2.new(0.5, 0.5),
			rotation = side.lean,
		})
		star.SizeConstraint = Enum.SizeConstraint.RelativeYY
		star.ZIndex = 4
	end
	local body = Kit.label(board, {
		name = "Body",
		size = UDim2.fromScale(0.9, 0.52),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		font = "title",
		maxText = 28,
	})
	body.ZIndex = 2

	-- The shine: a white stripe that a UIGradient slides across the sign once.
	local shineFrame = Instance.new("Frame")
	shineFrame.Name = "Shine"
	shineFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	shineFrame.BorderSizePixel = 0
	shineFrame.Size = UDim2.fromScale(1, 1)
	shineFrame.ZIndex = 3
	shineFrame.Parent = sign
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
	local made: Banner = { root = root, sign = sign, title = title, body = body, shine = shine }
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
	b.title.Text = string.upper(entry.title) -- it is a sign's (docs/14, rule 3)
	Kit.write(b.body, entry.text)
	b.root.Visible = true
	b.root.GroupTransparency = 0
	if GuiService.ReducedMotionEnabled then
		b.root.Position = BANNER_SHOWN
	else
		b.root.Position = BANNER_HIDDEN
		Kit.tween(b.root, "position", Theme.Tweens.banner, { Position = BANNER_SHOWN })
		Kit.lightUp(b.sign)
		b.shine.Offset = Vector2.new(-1, 0)
		task.delay(0.3, function()
			Kit.tween(b.shine, "offset", Theme.Tweens.shimmer, { Offset = Vector2.new(1, 0) })
		end)
	end
	task.delay(BANNER_SECONDS, function()
		-- It goes back up the way it came.
		local out = if GuiService.ReducedMotionEnabled
			then Kit.tween(b.root, "fade", Theme.Tweens.fade, { GroupTransparency = 1 })
			else Kit.tween(b.root, "position", Theme.Tweens.hoist, { Position = BANNER_HIDDEN })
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

-- Whether the star banner is on the screen now, or about to be: the new
-- film's banner (NewFilmController, D-083) waits for it, so on a small screen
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
	-- A menu opening over a pile of toasts keeps only the newest, which
	-- slides onto the menu's sign where it would cut its letters, and back up
	-- when the menu is gone.
	Panels.onChanged(function(name: string?)
		menuLanded = false
		stand(true)
		if name == nil then
			return
		end
		trim(MAX_TOASTS_OVER_MENU)
		task.delay(MENU_LANDS, function()
			if Panels.current() == name then
				menuLanded = true
				stand(true)
			end
		end)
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
