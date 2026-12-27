--!strict
-- IconAtlas: the game's own icon set (D-035, docs/14-UI-STYLE.md). 65 icons
-- drawn for this game (art/icons/), packed into 5 pictures ("pages") of
-- 4 x 4 cells, 256 px each; an icon fills the middle 240 px of its cell. The
-- UI shows one with an ImageLabel's ImageRectOffset and ImageRectSize
-- (Ui/Kit.icon).
--
-- Until a page is uploaded to Roblox its id below is "", and the UI shows
-- the icon's emoji stand-in instead (Ui/Theme.Emoji), so nothing breaks
-- before the pictures exist.
--
-- Pure and unit tested (tests/IconAtlas.spec.luau): every catalog item, tab
-- and upgrade has an icon, and no two icons share a cell.

local IconAtlas = {}

IconAtlas.CELL = 256 -- px per cell
IconAtlas.GRID = 4 -- cells per side of a page

-- The pages, Image assets of the game's group ("rbxassetid://<id>"):
-- pages 1 to 4 uploaded 2026-12-06 from art/icons/atlas/ (page 4 already
-- holds the room and stairs icons), page 5 (the Staff menu's icon) on
-- 2026-12-07. An id of "" means "not uploaded": the UI then shows the emoji
-- stand-ins. A changed page is a new upload with a new id here.
IconAtlas.PAGES = table.freeze({
	"rbxassetid://73811305154984",
	"rbxassetid://78340610534625",
	"rbxassetid://118153399763363",
	"rbxassetid://119080016196005",
	"rbxassetid://111898596834134",
} :: { string })

export type Cell = {
	page: number, -- 1 to 5, an index into PAGES
	col: number, -- 0 to 3, from the left
	row: number, -- 0 to 3, from the top
}

local function cell(page: number, col: number, row: number): Cell
	return { page = page, col = col, row = row }
end

-- Every icon, by name. art/icons/atlas/index.json says the same.
IconAtlas.CELLS = table.freeze({
	-- Page 1: the HUD, the counters and the staff.
	hammer = cell(1, 0, 0),
	star = cell(1, 1, 0),
	shop = cell(1, 2, 0),
	coin = cell(1, 3, 0),
	close = cell(1, 0, 1),
	lock = cell(1, 1, 1),
	check = cell(1, 2, 1),
	arrow = cell(1, 3, 1), -- points down; turn it 90 degrees to point left
	ticket = cell(1, 0, 2),
	popcorn = cell(1, 1, 2),
	register = cell(1, 2, 2),
	soda = cell(1, 3, 2),
	broom = cell(1, 0, 3),
	sparkle = cell(1, 1, 3),
	turnLeft = cell(1, 2, 3),
	turnRight = cell(1, 3, 3),
	-- Page 2: build mode's tabs, counters and seats.
	bell = cell(2, 0, 0),
	seat = cell(2, 1, 0),
	screen = cell(2, 2, 0),
	bricks = cell(2, 3, 0),
	tiles = cell(2, 0, 1),
	plant = cell(2, 1, 1),
	palette = cell(2, 2, 1),
	pin = cell(2, 3, 1),
	box = cell(2, 0, 2),
	gear = cell(2, 1, 2),
	ticket_booth = cell(2, 2, 2),
	snack_bar = cell(2, 3, 2),
	seat_pair = cell(2, 0, 3),
	seat_row = cell(2, 1, 3),
	seat_row_6 = cell(2, 2, 3),
	loveseat = cell(2, 3, 3),
	-- Page 3: more seats, walls and floors.
	sofa = cell(3, 0, 0),
	recliner = cell(3, 1, 0),
	beanbag = cell(3, 2, 0),
	wall_short = cell(3, 3, 0),
	wall_half = cell(3, 0, 1),
	pillar = cell(3, 1, 1),
	doorway = cell(3, 2, 1),
	doorway_wide = cell(3, 3, 1),
	curtain = cell(3, 0, 2),
	window_wall = cell(3, 1, 2),
	glass_wall = cell(3, 2, 2),
	rope = cell(3, 3, 2),
	carpet = cell(3, 0, 3),
	carpet_big = cell(3, 1, 3),
	floor_wood = cell(3, 2, 3),
	floor_wood_big = cell(3, 3, 3),
	-- Page 4: the last floors, the decor, the snack menu, undo, the projector,
	-- the room tool and the stairs.
	floor_tiles = cell(4, 0, 0),
	floor_tiles_big = cell(4, 1, 0),
	poster = cell(4, 2, 0),
	bin = cell(4, 3, 0),
	lamp = cell(4, 0, 1),
	now_showing = cell(4, 1, 1),
	giant_popcorn = cell(4, 2, 1),
	hotdog = cell(4, 3, 1),
	nachos = cell(4, 0, 2),
	wings = cell(4, 1, 2),
	cutlery = cell(4, 2, 2), -- the snack worker
	question = cell(4, 3, 2), -- an order the snack bar can't make
	undo = cell(4, 0, 3), -- build mode's UNDO (D-031)
	projector = cell(4, 1, 3), -- the Projector build item (D-033, PR #28)
	room = cell(4, 2, 3), -- the Room card: four walls and a door (D-031 slice 2)
	stairs = cell(4, 3, 3), -- the Stairs build item (floors)
	-- Page 5: the Staff menu's rail button (D-041). Free from column 1, row 0.
	staff = cell(5, 0, 0),
} :: { [string]: Cell })

-- What shows on a catalog card, by BuildCatalog item id. Most items have an
-- icon of the same name; these share one or have another name. The
-- catalog's waves (D-043) borrow the nearest icon until their card
-- pictures are up (Logic/CardPictures).
local ITEM_ALIASES: { [string]: string } = {
	wall = "bricks",
	curtain_doorway = "curtain",
	rope_barrier = "rope",
	-- Wave 1 (D-043)
	ticket_retro = "ticket_booth",
	ticket_glass = "ticket_booth",
	snack_candy = "snack_bar",
	snack_diner = "snack_bar",
	seat_row_8 = "seat_row_6",
	seat_classic = "seat",
	seat_classic_row = "seat_row",
	seat_stadium = "seat",
	seat_stadium_row = "seat_row",
	love_pod = "loveseat",
	speaker = "screen",
	wall_panel = "bricks",
	door_exit = "doorway",
	door_sliding = "doorway_wide",
	railing_glass = "rope",
	railing_brass = "rope",
	column_round = "pillar",
	runner_red = "carpet",
	floor_marble = "floor_tiles",
	floor_marble_big = "floor_tiles_big",
	marquee_post = "lamp",
	spotlight = "lamp",
	string_lights = "lamp",
	wall_sconce = "lamp",
	palm = "plant",
	cafe_table = "cutlery",
	coffee_table = "cutlery",
	side_table = "cutlery",
	film_reel = "projector",
	wet_floor = "broom",
	-- Wave 2 (D-043)
	ticket_marquee = "ticket_booth",
	ticket_neon = "ticket_booth",
	snack_neon = "snack_bar",
	recliner_row = "recliner",
	cinema_bed = "sofa",
	bench_row = "seat_row",
	gamer_chair = "seat",
	screen_curtain = "screen",
	projector_retro = "projector",
	wall_film = "bricks",
	wall_poster = "poster",
	door_arch = "doorway",
	door_vip = "doorway_wide",
	window_slim = "window_wall",
	queue_belt = "rope",
	hedge = "plant",
	aisle_lights = "lamp",
	floor_stone = "floor_tiles",
	floor_stone_big = "floor_tiles_big",
	floor_grass = "carpet",
	floor_grass_big = "carpet_big",
	exit_sign = "now_showing",
	sign_tickets = "now_showing",
	sign_snacks = "now_showing",
	wall_poster_small = "poster",
	topiary = "plant",
	clapperboard = "projector",
	star_trophy = "star",
	arcade = "screen",
	popcorn_cart = "popcorn",
	star_wall = "star", -- D-103 ("photo" once the HUD's new icon pages are in: D-104)
	-- Awards (D-093): what each is won for.
	award_broom = "broom",
	award_nacho = "nachos",
	award_pellicano = "screen",
	award_wing = "wings",
	award_stellina = "star",
	award_silver = "ticket",
	award_tricheco = "pin",
	award_gold = "ticket",
	award_diamond = "ticket",
}

-- Build mode's tabs, by BuildCatalog category (and the Paint tab).
IconAtlas.TABS = table.freeze({
	Counters = "bell",
	Seating = "seat",
	Screens = "screen",
	Walls = "bricks",
	Floors = "tiles",
	Lights = "lamp", -- D-043
	Decor = "plant",
	Paint = "palette",
} :: { [string]: string })

-- The Upgrades panel's rows, by Config.Upgrades id.
IconAtlas.UPGRADES = table.freeze({
	TicketBooth = "ticket",
	PopcornMachine = "popcorn",
	-- The snack menu's items (PR #23, D-032) are upgrades too.
	Soda = "soda",
	HotDog = "hotdog",
	Nachos = "nachos",
	Wings = "wings",
	Cashier = "register",
	SnackWorker = "cutlery",
	Cleaner = "broom",
} :: { [string]: string })

-- The snack menu (the snack menu thread's PR #23), by snack id.
IconAtlas.SNACKS = table.freeze({
	Popcorn = "popcorn",
	Soda = "soda",
	HotDog = "hotdog",
	Nachos = "nachos",
	Wings = "wings",
	missing = "question",
} :: { [string]: string })

-- The icon used when nothing better exists.
IconAtlas.FALLBACK = "box"

-- The icon for a catalog item: its own, or the box when it has none yet.
function IconAtlas.forItem(itemId: string): string
	local name = ITEM_ALIASES[itemId] or itemId
	return if IconAtlas.CELLS[name] then name else IconAtlas.FALLBACK
end

-- Where icon `name` is: its page's image id ("" while that page is not
-- uploaded) and the cell's top left corner in px on that page. nil for a
-- name with no icon.
function IconAtlas.find(name: string): (string?, number, number)
	local found = IconAtlas.CELLS[name]
	if found == nil then
		return nil, 0, 0
	end
	return IconAtlas.PAGES[found.page], found.col * IconAtlas.CELL, found.row * IconAtlas.CELL
end

return table.freeze(IconAtlas)
