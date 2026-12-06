--!strict
-- Theme: every colour, font, size and animation the UI uses, in one place
-- (docs/05-UI.md section 10). Restyling the game means editing this file;
-- nobody hand-edits ScreenGuis in Studio.
--
-- Icons are emoji until the art arrives; then they become image ids here and
-- Kit shows them as images.

local Theme = {}

Theme.FONT = Enum.Font.FredokaOne

-- Sizes. Buttons size from the screen's HEIGHT (landscape phones are short):
-- 13% of a small phone's free area is under 44 px, so it gets the 44 px
-- floor; on a 1080p monitor it hits the 80 px ceiling. Every tap target stays
-- between MIN_TAP and MAX_TAP.
Theme.BUTTON_HEIGHT = 0.13
Theme.MIN_TAP = 44
Theme.MAX_TAP = 80
Theme.CORNER = UDim.new(0.2, 0)
Theme.PADDING = 8 -- px between things

-- Text: sized from the screen's height, inside these bounds (px).
Theme.TEXT_MIN = 12
Theme.TEXT_MAX = 28
Theme.CASH_TEXT_MAX = 36

export type Colors = {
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
}

Theme.Colors = table.freeze({
	panel = Color3.fromRGB(24, 26, 44),
	panelTransparency = 0.1,
	row = Color3.fromRGB(38, 41, 66),
	button = Color3.fromRGB(52, 56, 88),
	gold = Color3.fromRGB(255, 200, 40),
	go = Color3.fromRGB(46, 170, 90),
	stop = Color3.fromRGB(210, 60, 60),
	text = Color3.new(1, 1, 1),
	textDim = Color3.fromRGB(176, 182, 210),
	disabled = Color3.fromRGB(78, 80, 98),
	badge = Color3.fromRGB(235, 52, 52),
	-- Toast backgrounds (docs/05-UI.md section 4.3).
	info = Color3.fromRGB(34, 58, 118),
	success = Color3.fromRGB(34, 128, 68),
	warning = Color3.fromRGB(196, 128, 18),
	error = Color3.fromRGB(168, 40, 40),
	textOnGold = Color3.fromRGB(60, 34, 0),
} :: Colors)

Theme.Icons = table.freeze({
	build = "🔨",
	upgrades = "⭐",
	shop = "🛒",
	close = "✕",
	cash = "$",
	plus = "+",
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

-- Catalog card pictures in build mode, by BuildCatalog item id, until the
-- card images exist (BuildCatalog `icon`, docs/05-UI.md 5.4). Emoji from
-- before 2020 only (🪟 and 🪴 are too new for some phones' fonts).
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

return table.freeze(Theme)
