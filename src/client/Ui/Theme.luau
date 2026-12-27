--!strict
-- Theme: every colour, font, size and animation the UI uses, in one place
-- (docs/05-UI.md section 10). The look is "Marquee Night" (D-035,
-- docs/14-UI-STYLE.md): dark purple boards, gold marquee bulbs, red velvet
-- title plates, chunky "candy" buttons with a dark plum outline, and white
-- letters outlined in the same plum. Restyling the game means editing this
-- file; nobody hand-edits ScreenGuis in Studio.
--
-- Icons are the game's own pictures (Shared/Logic/IconAtlas, shown by
-- Kit.icon). The emoji below stand in for them until the pictures are
-- uploaded to Roblox.

local Theme = {}

-- Fonts (D-035). TITLE_FONT (Luckiest Guy) for titles, buttons, tabs,
-- captions and the cash: write those in CAPITALS (Kit.button does it for
-- you), its small letters look odd. FONT (Fredoka One) for what people read:
-- hints, names, details and prices (Luckiest Guy's $ reads badly).
Theme.FONT = Enum.Font.FredokaOne
Theme.TITLE_FONT = Enum.Font.LuckiestGuy
-- The same two by name, for rich text: `<font face="FredokaOne">$40</font>`.
Theme.FONT_NAME = "FredokaOne"
Theme.TITLE_FONT_NAME = "LuckiestGuy"

-- Sizes. Buttons size from the screen's HEIGHT (landscape phones are short):
-- 13% of a small phone's free area is under 44 px, so it gets the 44 px
-- floor; on a 1080p monitor it hits the 80 px ceiling. Every tap target stays
-- between MIN_TAP and MAX_TAP.
Theme.BUTTON_HEIGHT = 0.13
Theme.MIN_TAP = 44
Theme.MAX_TAP = 80
Theme.CORNER = UDim.new(0.22, 0)
Theme.PADDING = 8 -- px between things
Theme.LIP = 0.14 -- share of a candy button's height that is its darker 3D edge
Theme.OUTLINE = 2.5 -- px: the plum outline round buttons, cards and pills
Theme.BOARD_OUTLINE = 4 -- px: the plum outline round panels and plates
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
	badge: Color3,
	info: Color3,
	success: Color3,
	warning: Color3,
	error: Color3,
	textOnGold: Color3,
	-- Marquee Night (D-035).
	ink: Color3, -- every outline, and text on light faces
	heading: Color3, -- section headers ("COUNTERS")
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
	panel = Color3.fromRGB(58, 31, 118),
	panelTransparency = 0,
	row = Color3.fromRGB(85, 48, 166),
	button = Color3.fromRGB(122, 85, 240),
	gold = Color3.fromRGB(255, 194, 31),
	go = Color3.fromRGB(47, 191, 74),
	stop = Color3.fromRGB(229, 51, 75),
	text = Color3.new(1, 1, 1),
	textDim = Color3.fromRGB(212, 198, 255),
	disabled = Color3.fromRGB(143, 136, 163),
	badge = Color3.fromRGB(240, 38, 63),
	-- Toast colours (docs/05-UI.md section 4.3); Theme.Toasts has their gradients.
	info = Color3.fromRGB(106, 69, 224),
	success = Color3.fromRGB(47, 184, 74),
	warning = Color3.fromRGB(245, 154, 27),
	error = Color3.fromRGB(224, 51, 75),
	textOnGold = Color3.fromRGB(30, 11, 51),
	ink = Color3.fromRGB(30, 11, 51), -- #1E0B33
	heading = Color3.fromRGB(255, 210, 63), -- #FFD23F
	panelTop = Color3.fromRGB(78, 42, 150), -- #4E2A96
	panelBottom = Color3.fromRGB(42, 20, 89), -- #2A1459
	rowTop = Color3.fromRGB(99, 64, 181), -- #6340B5
	rowBottom = Color3.fromRGB(71, 37, 140), -- #47258C
	cardTop = Color3.fromRGB(255, 255, 255),
	cardBottom = Color3.fromRGB(226, 213, 255), -- #E2D5FF
	velvetTop = Color3.fromRGB(255, 99, 120), -- #FF6378
	velvetBottom = Color3.fromRGB(201, 31, 62), -- #C91F3E
	pillTop = Color3.fromRGB(74, 38, 144), -- #4A2690
	pillBottom = Color3.fromRGB(36, 16, 74), -- #24104A
	creamTop = Color3.fromRGB(255, 248, 232), -- #FFF8E8
	creamBottom = Color3.fromRGB(255, 231, 184), -- #FFE7B8
	bulb = Color3.fromRGB(255, 246, 194), -- #FFF6C2
	bulbDim = Color3.fromRGB(196, 140, 40),
	bulbRing = Color3.fromRGB(255, 176, 31), -- #FFB01F
	innerLine = Color3.new(1, 1, 1),
} :: Colors)

-- Candy buttons (Kit.button, Kit.styleButton): a face that goes from `top`
-- to `bottom`, a darker `lip` under it, and the text colour.
export type ButtonColors = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
	text: Color3,
}

export type ButtonStyle = "go" | "gold" | "stop" | "plain" | "disabled" | "dark" | "light"

Theme.Buttons = table.freeze({
	-- BUY, PLACE, HIRE: the thing to press.
	go = {
		top = Color3.fromRGB(155, 247, 122),
		bottom = Color3.fromRGB(47, 191, 74),
		lip = Color3.fromRGB(27, 127, 48),
		text = Theme.Colors.text,
	},
	-- DONE, the picked tab, the open rail button.
	gold = {
		top = Color3.fromRGB(255, 235, 122),
		bottom = Color3.fromRGB(255, 176, 31),
		lip = Color3.fromRGB(184, 111, 0),
		text = Theme.Colors.text,
	},
	-- X, SELL, CANCEL.
	stop = {
		top = Color3.fromRGB(255, 138, 138),
		bottom = Color3.fromRGB(229, 51, 75),
		lip = Color3.fromRGB(147, 21, 47),
		text = Theme.Colors.text,
	},
	-- Everything else.
	plain = {
		top = Color3.fromRGB(168, 139, 255),
		bottom = Color3.fromRGB(106, 71, 230),
		lip = Color3.fromRGB(61, 37, 148),
		text = Theme.Colors.text,
	},
	-- Can't use it now (still tappable, so the game can say why).
	disabled = {
		top = Color3.fromRGB(178, 171, 194),
		bottom = Color3.fromRGB(119, 112, 138),
		lip = Color3.fromRGB(76, 70, 89),
		text = Theme.Colors.text,
	},
	-- Nothing to do here (MAX), a price tag over land.
	dark = {
		top = Color3.fromRGB(78, 42, 150),
		bottom = Color3.fromRGB(46, 22, 96),
		lip = Color3.fromRGB(23, 10, 51),
		text = Theme.Colors.heading,
	},
	-- A light card.
	light = {
		top = Color3.fromRGB(255, 255, 255),
		bottom = Color3.fromRGB(226, 213, 255),
		lip = Color3.fromRGB(165, 143, 214),
		text = Theme.Colors.ink,
	},
} :: { [string]: ButtonColors })

-- A candy face for any colour (a paint swatch): lighter at the top, darker
-- lip, and white or plum text, whichever reads on it.
function Theme.candy(color: Color3): ButtonColors
	local light = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	return {
		top = color:Lerp(Color3.new(1, 1, 1), 0.3),
		bottom = color,
		lip = color:Lerp(Color3.new(0, 0, 0), 0.4),
		text = if light > 0.6 then Theme.Colors.ink else Theme.Colors.text,
	}
end

-- Toast gradients by kind (section 4.3), top to bottom.
Theme.Toasts = table.freeze({
	info = { Color3.fromRGB(156, 128, 255), Color3.fromRGB(91, 55, 214) },
	success = { Color3.fromRGB(126, 234, 98), Color3.fromRGB(39, 168, 69) },
	warning = { Color3.fromRGB(255, 211, 107), Color3.fromRGB(240, 138, 18) },
	error = { Color3.fromRGB(255, 138, 138), Color3.fromRGB(212, 42, 69) },
	rarity = { Color3.fromRGB(78, 42, 150), Color3.fromRGB(42, 20, 89) },
} :: { [string]: { Color3 } })

-- Each toast's icon (an IconAtlas name).
Theme.ToastIcons = table.freeze({
	info = "sparkle",
	success = "check",
	warning = "pin",
	error = "close",
	rarity = "star",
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
	camera = "📷", -- catch it on camera (D-103)
	photo = "🖼",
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
	popUp = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	popDown = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	open = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	close = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	slide = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	fade = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	count = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	flash = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	banner = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	shimmer = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
	-- A pointer bobbing back and forth for as long as it shows.
	bob = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
})

Theme.SHAKE_PIXELS = 3
Theme.SHAKE_SECONDS = 0.15

-- A text size in px for a screen `height` px tall: `share` of the height,
-- kept between `min` and `max` (defaults: TEXT_MIN and TEXT_MAX).
function Theme.textSize(height: number, share: number, min: number?, max: number?): number
	return math.floor(math.clamp(height * share, min or Theme.TEXT_MIN, max or Theme.TEXT_MAX))
end

-- A tap target's side in px for a screen `height` px tall.
function Theme.tapSize(height: number): number
	return math.floor(math.clamp(height * Theme.BUTTON_HEIGHT, Theme.MIN_TAP, Theme.MAX_TAP))
end

-- The Upgrades and Staff menus' cards (D-041, docs/19-MENUS.md): light
-- cards (Colors.cardTop to cardBottom) with plum text, so they read as
-- things to buy on the dark board.
export type CardColors = {
	text: Color3, -- names and numbers
	dim: Color3, -- "LV 5", notes ("18% of guests want one"), a staff card's live line
	nextValue: Color3, -- what the next level gives ("$19"), green
	pipOn: Color3, -- a level you own
	pipOff: Color3,
	ribbon: Color3, -- the NOT ON MENU / FOR HIRE tab over a card's top
	ribbonText: Color3,
	status: Color3, -- the pill behind what a staff card says
	busy: Color3, -- what it says when they can't keep up
	good: Color3, -- what it says when all is done
}

Theme.Cards = table.freeze({
	text = Color3.fromRGB(30, 11, 51), -- Colors.ink
	dim = Color3.fromRGB(106, 71, 230), -- Buttons.plain's bottom
	nextValue = Color3.fromRGB(31, 158, 58),
	pipOn = Color3.fromRGB(255, 194, 31), -- Colors.gold
	pipOff = Color3.fromRGB(255, 255, 255),
	ribbon = Color3.fromRGB(58, 31, 118), -- Colors.panel
	ribbonText = Color3.fromRGB(255, 210, 63), -- Colors.heading
	status = Color3.fromRGB(233, 225, 255),
	busy = Color3.fromRGB(224, 51, 75), -- Colors.error
	good = Color3.fromRGB(24, 128, 48),
} :: CardColors)

-- Behind each worker's portrait, by job (Ui/StaffPortrait; D-101): a light
-- version of their uniform's colour, so they stand out from it.
Theme.StaffBackdrops = table.freeze({
	Cashier = { top = Color3.fromRGB(255, 214, 214), bottom = Color3.fromRGB(240, 134, 142) },
	SnackWorker = { top = Color3.fromRGB(255, 240, 196), bottom = Color3.fromRGB(246, 200, 92) },
	Cleaner = { top = Color3.fromRGB(214, 244, 220), bottom = Color3.fromRGB(116, 196, 142) },
} :: { [string]: { top: Color3, bottom: Color3 } })

return table.freeze(Theme)
