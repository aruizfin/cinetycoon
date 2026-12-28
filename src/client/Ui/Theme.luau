--!strict
-- Theme: every colour, font, size and animation the UI uses, in one place
-- (docs/05-UI.md section 10). The look is "Prop Cupboard" (D-104,
-- docs/14-UI-STYLE.md): everything on the screen is a small real thing from
-- a cinema, modelled in Blender. The cash is a paper ticket, a menu is a red
-- lacquered frame under a lit letter board, a button is a key you push in,
-- and the icons are toys. Dark plum backs, cream paper, brass and red; green
-- only for what spends or earns money. Restyling the game means editing this
-- file; nobody hand-edits ScreenGuis in Studio.
--
-- The rendered pieces are in Shared/Logic/Skin (put on by Ui/Kit) and the
-- icons in Shared/Logic/IconAtlas (Kit.icon). The plain colours below draw
-- the same shapes until those pictures are uploaded and loaded.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = {}

-- Fonts (Shared/Fonts): title (buttons, names, numbers, headings), body
-- (hints, notes, details) and sign (the letters on a menu's sign). Words are
-- written as people write them ("Buy land"), never in capitals, except on a
-- sign.
Theme.Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Fonts"))
-- The older way to name a font, for code that sets `Font` (build mode's words
-- over the world). New code sets FontFace from Theme.Fonts.
Theme.FONT = Enum.Font.FredokaOne
Theme.TITLE_FONT = Enum.Font.FredokaOne
-- By name, for rich text: `<font face="Nunito" weight="900">$40</font>`.
Theme.FONT_NAME = "Nunito"
Theme.TITLE_FONT_NAME = "Nunito"
-- Nunito's letters are small for their text size: a capital is 0.53 of it,
-- where the older fonts' were 0.58 and 0.71. Kit lets text grow this much
-- past the size asked for, so a 24 looks as big as a 24 did.
Theme.TEXT_GROW = table.freeze({ title = 1.2, body = 1.1, sign = 1.2 })

-- Sizes. Buttons size from the screen's HEIGHT (landscape phones are short):
-- 13% of a small phone's free area is under 44 px, so it gets the 44 px
-- floor; on a 1080p monitor it hits the 80 px ceiling. Every tap target stays
-- between MIN_TAP and MAX_TAP.
Theme.BUTTON_HEIGHT = 0.13
Theme.MIN_TAP = 44
Theme.MAX_TAP = 80
Theme.CORNER = UDim.new(0.22, 0)
Theme.PADDING = 8 -- px between things
Theme.LIP = 0.25 -- share of a plain key's height that is its darker front edge
Theme.OUTLINE = 2 -- px: the edge round plain keys, cards and plates
Theme.BOARD_OUTLINE = 4 -- px: the edge round plain frames and signs
Theme.BULB_SECONDS = 0.5 -- the marquee bulbs' chase, per step

-- Text: sized from the screen's height, inside these bounds (px).
Theme.TEXT_MIN = 12
Theme.TEXT_MAX = 28
Theme.CASH_TEXT_MAX = 36

export type Colors = {
	-- Flat colours (one colour, no gradient).
	panel: Color3,
	panelTransparency: number,
	row: Color3,
	button: Color3,
	gold: Color3,
	go: Color3,
	stop: Color3,
	text: Color3,
	textDim: Color3,
	disabled: Color3,
	unlit: Color3, -- an icon you can't use now is shown in the dark: its tint
	badge: Color3,
	info: Color3,
	success: Color3,
	warning: Color3,
	error: Color3,
	wrong: Color3, -- words on a dark plate that say what is wrong, or what you can't pay
	textOnGold: Color3,
	ink: Color3, -- words on paper, and the edge of plain shapes
	night: Color3, -- the dark over the game while a menu is open
	heading: Color3, -- headings on the dark back ("Tickets and snacks")
	panelTop: Color3,
	panelBottom: Color3,
	rowTop: Color3,
	rowBottom: Color3,
	cardTop: Color3,
	cardBottom: Color3,
	velvetTop: Color3,
	velvetBottom: Color3,
	pillTop: Color3,
	pillBottom: Color3,
	creamTop: Color3,
	creamBottom: Color3,
	bulb: Color3,
	bulbDim: Color3,
	bulbRing: Color3,
	innerLine: Color3,
}

Theme.Colors = table.freeze({
	panel = Color3.fromRGB(58, 20, 46),
	panelTransparency = 0,
	row = Color3.fromRGB(255, 243, 217),
	button = Color3.fromRGB(255, 235, 196),
	gold = Color3.fromRGB(255, 200, 58), -- #FFC83A, brass and picked things
	go = Color3.fromRGB(53, 182, 44), -- #35B62C
	stop = Color3.fromRGB(224, 48, 58), -- #E0303A
	text = Color3.new(1, 1, 1),
	textDim = Color3.fromRGB(226, 201, 213), -- #E2C9D5, notes on the dark back
	disabled = Color3.fromRGB(140, 135, 148),
	unlit = Color3.fromRGB(128, 116, 134),
	badge = Color3.fromRGB(240, 48, 60),
	-- What a notice is about (Theme.Toasts has their paper).
	info = Color3.fromRGB(46, 134, 224),
	success = Color3.fromRGB(43, 138, 34),
	warning = Color3.fromRGB(224, 138, 16),
	error = Color3.fromRGB(200, 24, 42),
	wrong = Color3.fromRGB(255, 122, 110), -- #FF7A6E: plain red is hard to read on dark
	textOnGold = Color3.fromRGB(74, 35, 6), -- #4A2306
	ink = Color3.fromRGB(51, 18, 31), -- #33121F, words on paper; the edge of plain shapes
	night = Color3.fromRGB(24, 6, 24), -- #180618
	heading = Color3.fromRGB(255, 215, 90), -- #FFD75A, headings on the dark back
	-- A menu's frame and the build drawer.
	panelTop = Color3.fromRGB(66, 24, 54), -- #421836
	panelBottom = Color3.fromRGB(47, 15, 39), -- #2F0F27
	-- Paper: rows, cards, notices, the guide.
	rowTop = Color3.fromRGB(255, 245, 222), -- #FFF5DE
	rowBottom = Color3.fromRGB(255, 236, 200), -- #FFECC8
	cardTop = Color3.fromRGB(255, 246, 226), -- #FFF6E2
	cardBottom = Color3.fromRGB(255, 238, 206), -- #FFEECE
	creamTop = Color3.fromRGB(255, 247, 230), -- #FFF7E6
	creamBottom = Color3.fromRGB(255, 237, 203), -- #FFEDCB
	-- A red tag.
	velvetTop = Color3.fromRGB(235, 66, 74), -- #EB424A
	velvetBottom = Color3.fromRGB(200, 24, 42), -- #C8182A
	-- A dark plate in a brass rim.
	pillTop = Color3.fromRGB(60, 24, 52), -- #3C1834
	pillBottom = Color3.fromRGB(42, 12, 38), -- #2A0C26
	bulb = Color3.fromRGB(255, 224, 122), -- #FFE07A
	bulbDim = Color3.fromRGB(141, 90, 58),
	bulbRing = Color3.fromRGB(233, 169, 44), -- #E9A92C
	innerLine = Color3.fromRGB(255, 201, 58),
} :: Colors)

-- Keys (Kit.button, Kit.styleButton): the words on them, and the plain
-- colours they are drawn in while the rendered key is not there: a face from
-- `top` to `bottom` and a darker `lip` under it.
export type ButtonColors = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
	text: Color3,
	edge: Color3?, -- a thin edge round the letters, for white words (nil: none)
	piece: string?, -- the rendered key (Shared/Logic/Skin); nil: a dab of paint in the face's colour
}

export type ButtonStyle = "go" | "gold" | "stop" | "plain" | "disabled" | "dark" | "light"

Theme.Buttons = table.freeze({
	-- Buy, Place, Hire, Collect: what spends or earns money. Nothing else is green.
	go = {
		top = Color3.fromRGB(92, 204, 78),
		bottom = Color3.fromRGB(53, 182, 44),
		lip = Color3.fromRGB(28, 96, 24),
		text = Color3.new(1, 1, 1),
		edge = Color3.fromRGB(28, 90, 20), -- #1C5A14
		piece = "key_go",
	},
	-- Done, the picked tab, what is on.
	gold = {
		top = Color3.fromRGB(255, 208, 92),
		bottom = Color3.fromRGB(255, 184, 28),
		lip = Color3.fromRGB(150, 92, 12),
		text = Theme.Colors.textOnGold,
		piece = "key_gold",
	},
	-- Close, Sell.
	stop = {
		top = Color3.fromRGB(240, 92, 98),
		bottom = Color3.fromRGB(224, 48, 58),
		lip = Color3.fromRGB(120, 16, 30),
		text = Color3.new(1, 1, 1),
		edge = Color3.fromRGB(122, 15, 28), -- #7A0F1C
		piece = "key_stop",
	},
	-- Everything else.
	plain = {
		top = Color3.fromRGB(255, 244, 220),
		bottom = Color3.fromRGB(255, 235, 196),
		lip = Color3.fromRGB(150, 116, 96),
		text = Theme.Colors.ink,
		piece = "key_cream",
	},
	-- Can't use it now (still tappable, so the game can say why).
	disabled = {
		top = Color3.fromRGB(164, 159, 170),
		bottom = Color3.fromRGB(140, 135, 148),
		lip = Color3.fromRGB(78, 70, 86),
		text = Color3.fromRGB(255, 255, 255),
		edge = Color3.fromRGB(74, 66, 82),
		piece = "key_off",
	},
	-- Nothing to do here (the top level), a price tag over land.
	dark = {
		top = Color3.fromRGB(96, 78, 108),
		bottom = Color3.fromRGB(74, 58, 85),
		lip = Color3.fromRGB(34, 20, 40),
		text = Theme.Colors.heading,
		piece = "key_dark",
	},
	-- The same key as plain (older code).
	light = {
		top = Color3.fromRGB(255, 246, 224),
		bottom = Color3.fromRGB(255, 236, 198),
		lip = Color3.fromRGB(150, 116, 96),
		text = Theme.Colors.ink,
		piece = "key_cream",
	},
} :: { [string]: ButtonColors })

-- A dab of paint in any colour (a paint swatch): lighter at the top, a
-- darker lip, and white or dark text, whichever reads on it.
function Theme.candy(color: Color3): ButtonColors
	local light = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	return {
		top = color:Lerp(Color3.new(1, 1, 1), 0.3),
		bottom = color,
		lip = color:Lerp(Color3.new(0, 0, 0), 0.4),
		text = if light > 0.6 then Theme.Colors.ink else Theme.Colors.text,
	}
end

-- Notices by kind (section 4.3): the paper, top to bottom. Always light: the
-- words on it are Colors.ink, and the icon says the kind.
Theme.Toasts = table.freeze({
	info = { Color3.fromRGB(255, 248, 232), Color3.fromRGB(255, 240, 212) },
	success = { Color3.fromRGB(244, 252, 220), Color3.fromRGB(226, 244, 192) },
	warning = { Color3.fromRGB(255, 240, 196), Color3.fromRGB(255, 226, 154) },
	error = { Color3.fromRGB(255, 232, 224), Color3.fromRGB(255, 210, 200) },
	rarity = { Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 218, 118) },
} :: { [string]: { Color3 } })

-- Each notice's icon (an IconAtlas name).
Theme.ToastIcons = table.freeze({
	info = "sparkle",
	success = "check",
	warning = "bell",
	error = "question",
	rarity = "star",
} :: { [string]: string })

-- PIECES --------------------------------------------------------------------------
-- What each rendered piece (Shared/Logic/Skin) looks like in plain colours,
-- while its picture is not there: Kit.plate draws this first.
export type Plate = {
	top: Color3,
	bottom: Color3,
	edge: Color3,
	thickness: number, -- px, the edge
	corner: UDim,
	text: Color3, -- words on it
	textEdge: Color3?, -- a thin edge round them, for white words on a colour
}

local C = Theme.Colors
local B = Theme.Buttons

local RED = Color3.fromRGB(200, 24, 42)
local RIM = Color3.fromRGB(42, 18, 38)
local CARD_EDGE = Color3.fromRGB(150, 116, 96)
local WHITE = Color3.new(1, 1, 1)
local SPEECH = Color3.fromRGB(247, 244, 240) -- the foot of a speech bubble: whiter than the paper cards
local ROUND = UDim.new(0.5, 0)
local CARD_CORNER = UDim.new(0, 5)
local TAG_CORNER = UDim.new(0.3, 0)

local function plate(
	face: { Color3 },
	edge: Color3,
	thickness: number,
	corner: UDim,
	text: Color3?,
	textEdge: Color3?
): Plate
	return {
		top = face[1],
		bottom = face[2],
		edge = edge,
		thickness = thickness,
		corner = corner,
		text = text or C.ink,
		textEdge = textEdge,
	}
end

-- A tag in a key's colours.
local function tag(style: string): Plate
	local key = B[style]
	return plate({ key.top, key.bottom }, RIM, 1.5, TAG_CORNER, key.text, key.edge)
end

Theme.Plates = table.freeze({
	ticket = plate({ C.creamTop, C.creamBottom }, RED, 2, UDim.new(0, 5)),
	plaque = plate({ C.pillTop, C.pillBottom }, C.gold, 2.5, UDim.new(0.3, 0), WHITE),
	card = plate({ C.cardTop, C.cardBottom }, CARD_EDGE, 1.5, CARD_CORNER),
	card_gold = plate(
		{ Color3.fromRGB(255, 231, 150), Color3.fromRGB(255, 219, 118) },
		C.gold,
		3,
		CARD_CORNER
	),
	card_dim = plate({ Color3.fromRGB(208, 194, 188), Color3.fromRGB(190, 176, 170) }, RIM, 1.5, CARD_CORNER),
	frame = plate({ C.panelTop, C.panelBottom }, RED, 5, UDim.new(0, 12), WHITE),
	sign = plate(
		{ Color3.fromRGB(255, 252, 240), Color3.fromRGB(255, 240, 208) },
		RED,
		5,
		UDim.new(0.2, 0),
		Color3.fromRGB(36, 16, 24) -- #241018, the board's black letters
	),
	bar = plate({ Color3.fromRGB(30, 8, 26), Color3.fromRGB(48, 20, 42) }, C.gold, 2, ROUND, WHITE),
	fill_go = plate({ B.go.top, B.go.bottom }, B.go.lip, 0, ROUND),
	fill_gold = plate({ B.gold.top, B.gold.bottom }, B.gold.lip, 0, ROUND),
	bubble = plate({ WHITE, SPEECH }, RIM, 2.5, UDim.new(0.34, 0)),
	bubble_no = plate({ WHITE, SPEECH }, C.stop, 3, UDim.new(0.34, 0)),
	chip_go = tag("go"),
	chip_gold = tag("gold"),
	chip_stop = plate({ C.velvetTop, C.velvetBottom }, RIM, 1.5, TAG_CORNER, WHITE, B.stop.edge),
	chip_cream = tag("plain"),
	chip_dark = plate({ C.pillTop, C.pillBottom }, RIM, 1.5, TAG_CORNER, WHITE),
	chip_off = tag("disabled"),
	badge = plate({ Color3.fromRGB(255, 96, 104), C.badge }, WHITE, 2, ROUND, WHITE),
	knob = plate({ C.creamTop, C.creamBottom }, C.gold, 3, ROUND),
	bulb_on = plate({ C.bulb, C.bulb }, C.bulbRing, 1.5, ROUND),
	bulb_off = plate({ C.bulbDim, C.bulbDim }, C.bulbRing, 1.5, ROUND),
} :: { [string]: Plate })

-- The piece that a pair of colours stands for, so a Kit.surface made with
-- them gets it. Colours that are no pair here stay plain.
local PIECES: { [string]: string } = {}

local function pairKey(top: Color3, bottom: Color3): string
	return top:ToHex() .. bottom:ToHex()
end

for _, entry in
	{
		{ C.panelTop, C.panelBottom, "frame" },
		{ C.rowTop, C.rowBottom, "card" },
		{ C.cardTop, C.cardBottom, "card" },
		{ C.creamTop, C.creamBottom, "card" },
		{ C.velvetTop, C.velvetBottom, "chip_stop" },
		{ C.pillTop, C.pillBottom, "plaque" },
		{ B.go.top, B.go.bottom, "chip_go" },
		{ B.gold.top, B.gold.bottom, "chip_gold" },
		{ B.stop.top, B.stop.bottom, "chip_stop" },
		{ B.plain.top, B.plain.bottom, "chip_cream" },
		{ B.light.top, B.light.bottom, "chip_cream" },
		{ B.disabled.top, B.disabled.bottom, "chip_off" },
		{ B.dark.top, B.dark.bottom, "chip_dark" },
	} :: { { any } }
do
	PIECES[pairKey(entry[1], entry[2])] = entry[3]
end

function Theme.pieceOf(top: Color3, bottom: Color3): string?
	return PIECES[pairKey(top, bottom)]
end

-- The icon on a menu's sign, by the panel's name (Ui/Panels.add).
Theme.PanelIcons = table.freeze({
	Upgrades = "upgrades",
	Staff = "staff",
	Shop = "shop",
	Settings = "gear",
	CinemaStars = "star",
	CinemaName = "now_showing",
	WelcomeBack = "moon",
} :: { [string]: string })

-- Emoji stand-ins (older code, and text that holds an icon).
Theme.Icons = table.freeze({
	build = "🔨",
	upgrades = "⭐",
	shop = "🛒",
	close = "X",
	cash = "$",
	plus = "+",
	lock = "🔒",
	check = "✔",
	sparkle = "✨",
	-- The new-player guide's pointers (TutorialController, HudController.point).
	pointDown = "👇",
	pointLeft = "👈",
	-- Build mode's catalog: the "needs more land" badge, and a card's
	-- picture when the item has none below.
	pin = "📍",
	item = "📦",
	-- Upgrade rows, by Config.Upgrades id. The menu's (D-032) also go over
	-- guests' heads (SnackBubbleController) and on flying snacks.
	TicketBooth = "🎟",
	PopcornMachine = "🍿",
	Soda = "🥤",
	HotDog = "🌭",
	Nachos = "🧀",
	Wings = "🍗",
	Cashier = "💵",
	SnackWorker = "🍴",
	Cleaner = "🧹",
	-- Over a guest who wanted a food you don't sell: "🌭?" (D-032).
	missing = "?",
} :: { [string]: string })

-- Catalog card pictures as emoji, by BuildCatalog item id (older code; the
-- cards now show IconAtlas pictures through Kit.icon).
Theme.ItemIcons = table.freeze({
	ticket_booth = "🎟",
	snack_bar = "🍿",
	seat = "💺",
	seat_pair = "💺",
	seat_row = "💺",
	seat_row_6 = "💺",
	loveseat = "💕",
	sofa = "🛋",
	recliner = "👑", -- the premium seat
	beanbag = "🟤",
	screen = "🎬",
	projector = "📽",
	wall = "🧱",
	wall_short = "🧱",
	wall_half = "🧱",
	pillar = "🏛",
	doorway = "🚪",
	doorway_wide = "🚪",
	curtain_doorway = "🎭",
	window_wall = "🔲",
	glass_wall = "🧊",
	rope_barrier = "🚧",
	carpet = "🟥",
	floor_wood = "🟫",
	floor_tiles = "⬜",
	carpet_big = "🟥",
	floor_wood_big = "🟫",
	floor_tiles_big = "⬜",
	plant = "🌿",
	poster = "🎞",
	bin = "🗑",
	lamp = "💡",
	now_showing = "🎦",
	giant_popcorn = "🍿",
} :: { [string]: string })

-- The emoji Kit.icon shows for each IconAtlas icon until its picture is
-- uploaded. Emoji from before 2020 only (🪟 and 🪴 are too new for some
-- phones' fonts), and only symbols Roblox can draw in Fredoka One: it draws
-- nothing for ✕ ↺ ↻ (checked in Studio), so close is the letter X and the
-- turn arrows are ⬅ ➡.
Theme.Emoji = table.freeze({
	hammer = "🔨",
	star = "⭐",
	shop = "🛒",
	coin = "💰",
	close = "X",
	lock = "🔒",
	check = "✔",
	arrow = "⬇",
	ticket = "🎟",
	popcorn = "🍿",
	register = "💵",
	soda = "🥤",
	broom = "🧹",
	sparkle = "✨",
	turnLeft = "⬅",
	turnRight = "➡",
	undo = "↩",
	projector = "📽",
	bell = "🛎",
	seat = "💺",
	screen = "🎬",
	bricks = "🧱",
	tiles = "⬜",
	plant = "🌿",
	palette = "🎨",
	pin = "📍",
	box = "📦",
	gear = "⚙",
	ticket_booth = "🎟",
	snack_bar = "🍿",
	seat_pair = "💺",
	seat_row = "💺",
	seat_row_6 = "💺",
	loveseat = "💕",
	sofa = "🛋",
	recliner = "👑",
	beanbag = "🟤",
	wall_short = "🧱",
	wall_half = "🧱",
	pillar = "🏛",
	doorway = "🚪",
	doorway_wide = "🚪",
	curtain = "🎭",
	window_wall = "🔲",
	glass_wall = "🧊",
	rope = "🚧",
	carpet = "🟥",
	carpet_big = "🟥",
	floor_wood = "🟫",
	floor_wood_big = "🟫",
	floor_tiles = "⬜",
	floor_tiles_big = "⬜",
	poster = "🎞",
	bin = "🗑",
	lamp = "💡",
	now_showing = "🎦",
	giant_popcorn = "🍿",
	hotdog = "🌭",
	nachos = "🧀",
	wings = "🍗",
	cutlery = "🍴",
	question = "❓",
	room = "🏠",
	stairs = "📶", -- no stairs emoji, and 🪜 is too new for some fonts
	staff = "🤵", -- the Staff menu (D-041)
	-- The icons D-104 added.
	build = "🔨",
	upgrades = "⭐",
	cash = "💰",
	star_off = "☆",
	up = "⬆",
	award = "🏆",
	photo = "🖼",
	clapper = "🎬",
	moon = "🌙",
	speaker = "🔊",
	note = "🎵",
	delete = "🗑",
	fill_room = "🎨",
	roof = "🏠",
	view = "🎥",
	view_free = "🎥",
	turn_left = "⬅",
	turn_right = "➡",
	floor_up = "⬆",
	floor_down = "⬇",
	move = "✋",
	copy = "➕",
	line = "➖",
	run = "👟",
	camera = "📷",
} :: { [string]: string })

-- How long each kind of toast stays, in seconds (section 4.3). "rarity" is
-- the gold toast for a Legendary guest in someone else's cinema.
Theme.TOAST_SECONDS = table.freeze({
	info = 3,
	success = 3,
	warning = 5,
	error = 4,
	rarity = 5,
} :: { [string]: number })

-- The animation vocabulary (section 10). Every element keeps its live tween
-- and cancels it before starting a new one (Kit.tween), so fast taps never
-- fight.
Theme.Tweens = table.freeze({
	press = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	popUp = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	popDown = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), -- it settles, a little past its size
	open = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	appear = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), -- a thing is there, it doesn't fade in
	close = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), -- it shrinks to CLOSE_TO as it goes
	stamp = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), -- comes down and hits
	-- A lit sign's light: a moment dark, on, one dip, on.
	lightUp = TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out, 0, false, 0.1),
	-- A coin in the air, turning over for as long as it flies.
	flip = TweenInfo.new(0.13, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	slide = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	fade = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	count = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	flash = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	glow = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), -- a light behind a plate goes out
	banner = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	hoist = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.In), -- the banner goes back up
	shimmer = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
	-- A pointer bobbing back and forth for as long as it shows.
	bob = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
})

Theme.CLOSE_TO = 0.92
Theme.SHAKE_PIXELS = 3
Theme.SHAKE_SECONDS = 0.15

-- A text size in px for a screen `height` px tall: `share` of the height,
-- kept between `min` and `max` (defaults: TEXT_MIN and TEXT_MAX).
function Theme.textSize(height: number, share: number, min: number?, max: number?): number
	return math.floor(math.clamp(height * share, min or Theme.TEXT_MIN, max or Theme.TEXT_MAX))
end

-- What the game tells you in passing: a notice (ToastController), a note over
-- the world (Kit.note).
function Theme.noteSize(height: number): number
	return Theme.textSize(height, 0.055, 16, 27)
end

-- The key on a prompt over the world ("Sell ticket", Ui/PromptKey), in px: a
-- finger's size on a phone. Bigger on a big screen, but it stands in the view.
function Theme.promptHeight(height: number): number
	return math.floor(math.clamp(height * 0.085, Theme.MIN_TAP + 2, 64))
end

-- A tap target's side in px for a screen `height` px tall.
function Theme.tapSize(height: number): number
	return math.floor(math.clamp(height * Theme.BUTTON_HEIGHT, Theme.MIN_TAP, Theme.MAX_TAP))
end

-- The Upgrades and Staff menus' cards (D-041, docs/19-MENUS.md): paper
-- cards (Colors.cardTop to cardBottom) with dark words, so they read as
-- things to buy on the menu's dark back.
export type CardColors = {
	text: Color3, -- names and numbers
	dim: Color3, -- "Lv 5", notes ("18% of guests want one"), a staff card's live line
	nextValue: Color3, -- what the next level gives ("$19"), green
	pipOn: Color3, -- a level you own
	pipOff: Color3,
	ribbon: Color3, -- the "Not on the menu" / "Not hired" tab over a card's top
	ribbonText: Color3,
	status: Color3, -- the pill behind a staff card's live line
	busy: Color3, -- that line when a lot is waiting
}

Theme.Cards = table.freeze({
	text = Theme.Colors.ink,
	dim = Color3.fromRGB(138, 90, 46), -- #8A5A2E, brown ink
	nextValue = Color3.fromRGB(43, 138, 34), -- #2B8A22
	pipOn = Color3.fromRGB(242, 165, 22), -- #F2A516
	pipOff = Color3.fromRGB(227, 207, 174), -- #E3CFAE
	ribbon = Color3.fromRGB(200, 24, 42), -- red, like the frame
	ribbonText = Color3.new(1, 1, 1),
	status = Color3.fromRGB(246, 224, 186),
	busy = Color3.fromRGB(200, 24, 42), -- Colors.error
} :: CardColors)

return table.freeze(Theme)
