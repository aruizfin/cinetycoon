--!strict
-- BuildCatalog: everything a player can place in build mode, the paint they
-- can put on it, and the starter cinema every new player gets (Decisions
-- D-016, D-017, D-022, D-027, D-030, D-043). Prices and limits live here and nowhere
-- else: the server charges from this table and the UI shows it
-- (BuildGrid.priceFor gives the price of the next one).
--
-- Plain data with no Roblox types, so the unit tests load it too
-- (tests/BuildGrid.spec.luau checks every item and the starter cinema).
--
-- UNITS: sizes are grid CELLS (one cell = settings.cellSize studs). At
-- rotation 0 an item's FRONT faces -Z, the street side of the plot: the side
-- guests queue at, the way a seat faces, the side of a screen with the
-- picture. Rotation 1, 2, 3 = a quarter, half, three quarters of a turn.

export type Lane = {
	width: number, -- cells across the front (same odd/even as the item's width)
	length: number, -- cells straight out from the front, kept clear for the line
}

export type SeatPoint = { x: number, z: number } -- studs from the item's centre, at rotation 0

export type ItemDef = {
	id: string,
	name: string,
	category: string, -- a tab in build mode: one of `categories` below
	group: string, -- its chip under the tab (D-043, docs/21): "Rows", "Doors"... (`groups`)
	price: number,
	width: number, -- cells along X at rotation 0
	depth: number, -- cells along Z at rotation 0
	height: number, -- studs; for the model and the preview only
	prices: { number }?, -- price of the 1st, 2nd, 3rd... in one cinema (screens); nil = `price` every time
	landNeeded: { number }?, -- land tiles owned (start tiles count) before the 1st, 2nd, 3rd... fits
	maxCount: number?, -- per cinema; nil = only the cinema's item cap
	required: boolean?, -- every cinema keeps at least one: the last one can be moved, not sold (counters, screen). Optional like BuildGrid.ItemShape's
	sellable: boolean, -- false when no one can ever be sold (an item a cinema keeps exactly 1 of: the counters). BuildGrid.canSell says whether this one can
	floor: boolean, -- a floor tile: other items stand on it, it only blocks other floor tiles
	counterTag: string?, -- "TicketCounter" / "SnackCounter": a service counter with a line
	lane: Lane?, -- cells kept clear in front of a counter for its line
	walkway: number?, -- cells across the middle of the item that guests walk through (a doorway's opening)
	seats: { SeatPoint }?, -- where guests sit, facing the item's front
	audience: number?, -- seats this item shows a film to (a screen: 24). Seats past the total cannot be placed
	paintable: boolean?, -- takes paint (D-030): its parts marked `Paint` get the colour and finish (PaintLook). Always set; optional like BuildGrid.ItemShape's
	stairs: boolean?, -- stairs: climbs from its back end to its front end, onto the floor above (docs/16-FLOORS.md)
	toCeiling: boolean?, -- a wall: drawn up to the floor over it, where it stands under one (BuildCatalog.roomHeight)
	-- Comes in styles (D-043): the id of the plain one, on it too. Every style
	-- of one item shares its size, its rules and one count: a cinema with
	-- its 1 Ticket Booth has no room for a Glass Booth, but either swaps in
	-- place for the other (BuildGrid.kindOf, BuildGrid.canSwap).
	styleOf: string?,
	icon: string, -- picture for the catalog card ("rbxassetid://..."), "" until the art exists
}

-- A paint colour (D-030). Plain numbers, so the unit tests can load it;
-- PaintLook turns it into a Color3.
export type ColorDef = { id: string, name: string, r: number, g: number, b: number }

-- A paint finish: what the painted parts are made of. `material` is an
-- Enum.Material name (PaintLook turns it into the material).
export type FinishDef = { id: string, name: string, material: string }

export type StarterItem = {
	itemId: string,
	x: number, -- cell of the item's corner with the lowest x and z, after rotation
	z: number,
	rotation: number,
}

-- Easier building (D-031): see `tools` below.
export type LineKind = "follow" | "copy"
export type FloorPair = { big: string, small: string }
export type Tools = {
	batchMax: number,
	undoMax: number,
	undoSeconds: number,
	line: { [string]: LineKind },
	lineFill: { [string]: { string } },
	area: { [string]: FloorPair },
	swap: { [string]: boolean },
	room: string,
}

export type Settings = {
	cellSize: number, -- studs per grid cell
	maxItems: number, -- per cinema, so servers and phones stay fast
	sellRefund: number, -- share of the price you get back when you sell
	lineSpacing: number, -- studs between guests in a line (a little less within a fold of a long lane, BuildGrid.lineSpots)
	lineGap: number, -- studs from a counter's front to the first guest
	lineSpots: number, -- line spots per counter; past the last one the line keeps going straight
	seatTop: number, -- studs from the floor to the top of a seat cushion
	keepClear: number, -- cells kept free around each of `clearMarkers` (in every direction)
	clearMarkers: { string }, -- plot markers nothing may be built on (docs/04-BUILDING-A-PLOT.md)
	topLevel: number, -- the highest floor anything stands on: 0 = the ground only, 3 = Floor 4 (docs/16-FLOORS.md)
	bottomLevel: number, -- the lowest: 0 = no basement, -1 = the basement
	levelHeight: number, -- studs from one floor's top to the next one's: 14 of room, 2 of floor
	slabThickness: number, -- studs: a floor's slab, the bottom of its level's height
	groundThickness: number, -- studs: a land tile (Land), the ground floor; it is the basement's ceiling
	floorPrices: { [number]: number }, -- what a floor tile costs, by level: 1, 2, 3 up, -1 the basement (each over a land tile)
}

local settings: Settings = {
	cellSize = 2,
	maxItems = 200,
	sellRefund = 0.5,
	lineSpacing = 3.5,
	lineGap = 2,
	lineSpots = 24, -- four folds of six; the ticket line holds at most Config.GUEST_QUEUE_MAX
	seatTop = 1.5,
	keepClear = 1,
	-- Guests walk in and out here and the owner spawns here: never wall them in.
	clearMarkers = { "GuestEntrance", "GuestExit", "OwnerSpawn" },
	-- Floors (docs/16-FLOORS.md, D-037): first guesses, tune after a playtest.
	-- The basement (level -1) is dug in a pit under each plot (slice F4:
	-- Build's pit, the island cut over it by IslandGreybox).
	topLevel = 3,
	bottomLevel = -1,
	levelHeight = 16,
	slabThickness = 2,
	groundThickness = 0.2,
	floorPrices = { [-1] = 1500, [1] = 1000, [2] = 2000, [3] = 4000 },
}

-- Tabs in build mode, in order (docs/05-UI.md). Lights came with the
-- catalog's first wave (D-043).
local categories: { string } = { "Counters", "Seating", "Screens", "Walls", "Floors", "Lights", "Decor" }

local function item(
	def: {
		id: string,
		name: string,
		category: string,
		group: string,
		price: number,
		width: number,
		depth: number,
		height: number,
		prices: { number }?,
		landNeeded: { number }?,
		maxCount: number?,
		required: boolean?,
		floor: boolean?,
		counterTag: string?,
		lane: Lane?,
		walkway: number?,
		seats: { SeatPoint }?,
		audience: number?,
		paintable: boolean?, -- default true
		stairs: boolean?,
		toCeiling: boolean?,
		styleOf: string?,
	}
): ItemDef
	local required = def.required == true
	return {
		id = def.id,
		name = def.name,
		category = def.category,
		group = def.group,
		price = def.price,
		width = def.width,
		depth = def.depth,
		height = def.height,
		prices = def.prices,
		landNeeded = def.landNeeded,
		maxCount = def.maxCount,
		required = required,
		sellable = not required or (def.maxCount or math.huge) > 1,
		floor = def.floor == true,
		counterTag = def.counterTag,
		lane = def.lane,
		walkway = def.walkway,
		seats = def.seats,
		audience = def.audience,
		paintable = def.paintable ~= false,
		stairs = def.stairs,
		toCeiling = def.toCeiling,
		styleOf = def.styleOf,
		icon = "",
	}
end

-- Another style of `base` (D-043): the same item in a new look. It takes
-- the base's size and every rule (its limit, line, tag, seats, audience,
-- price ladder and land); only the name, the price, the model and its
-- height change. The base names itself in `styleOf`.
local function style(base: ItemDef, def: { id: string, name: string, price: number, height: number }): ItemDef
	assert(base.styleOf == base.id, `{base.id} must name itself in styleOf`)
	return item({
		id = def.id,
		name = def.name,
		category = base.category,
		group = base.group,
		price = def.price,
		width = base.width,
		depth = base.depth,
		height = def.height,
		prices = base.prices,
		landNeeded = base.landNeeded,
		maxCount = base.maxCount,
		required = base.required,
		floor = base.floor,
		counterTag = base.counterTag,
		lane = base.lane,
		walkway = base.walkway,
		seats = base.seats,
		audience = base.audience,
		paintable = base.paintable,
		stairs = base.stairs,
		toCeiling = base.toCeiling,
		styleOf = base.id,
	})
end

-- Display order inside each tab follows this list, group by group (the
-- chips, D-043). Prices come from the economy plan (docs/ECONOMY.md,
-- D-022): seats a flat $50 a seat, screens $2,500 / $12,000 / $40,000 for
-- the 2nd / 3rd / 4th, each needing more land. Every seat brings guests the
-- same way, whatever it looks like (D-030: comfort seats that pay more are
-- [Release]). Wall, floor, light and decor prices are a first guess: tune
-- them in playtests, then here. The full list and why: docs/09-BUILD-CATALOG.md
-- and docs/21-CATALOG-EXPANSION.md (the waves); the art contract:
-- docs/06-BUILD-ITEMS.md.

-- COUNTERS: exactly one of each (D-027), in any of its styles (D-043): a
-- style is the same counter in a new look, swapped in place.
local ticketBooth = item({
	id = "ticket_booth",
	name = "Ticket Booth",
	category = "Counters",
	group = "Tickets",
	price = 0,
	width = 4,
	depth = 2,
	height = 7,
	maxCount = 1,
	required = true,
	counterTag = "TicketCounter",
	lane = { width = 2, length = 10 },
	styleOf = "ticket_booth",
})
local snackBar = item({
	id = "snack_bar",
	name = "Snack Bar",
	category = "Counters",
	group = "Snacks",
	price = 0,
	width = 4,
	depth = 2,
	height = 7,
	maxCount = 1,
	required = true,
	counterTag = "SnackCounter",
	lane = { width = 2, length = 10 },
	styleOf = "snack_bar",
})

local items: { ItemDef } = {
	ticketBooth,
	style(ticketBooth, { id = "ticket_retro", name = "Retro Kiosk", price = 750, height = 8.6 }),
	style(ticketBooth, { id = "ticket_glass", name = "Glass Booth", price = 2500, height = 8.6 }),
	snackBar,
	style(snackBar, { id = "snack_candy", name = "Candy Stand", price = 750, height = 8 }),
	style(snackBar, { id = "snack_diner", name = "Diner Counter", price = 2500, height = 7.6 }),
	-- SEATING: $50 a seat. A seat point is where a guest's hips go, facing
	-- the item's front (-Z); guests walk up behind it (Build.SEAT_APPROACH_STUDS).
	item({
		id = "seat",
		name = "Seat",
		category = "Seating",
		group = "Rows",
		price = 50,
		width = 2,
		depth = 2,
		height = 3,
		seats = { { x = 0, z = 0 } },
	}),
	item({
		id = "seat_pair",
		name = "Row of 2 Seats",
		category = "Seating",
		group = "Rows",
		price = 100,
		width = 4,
		depth = 2,
		height = 3,
		seats = { { x = -2, z = 0 }, { x = 2, z = 0 } },
	}),
	item({
		id = "seat_row",
		name = "Row of 4 Seats",
		category = "Seating",
		group = "Rows",
		price = 200, -- same price per seat as a single seat, just faster to place
		width = 8,
		depth = 2,
		height = 3,
		seats = {
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
		},
	}),
	item({
		id = "seat_row_6",
		name = "Row of 6 Seats",
		category = "Seating",
		group = "Rows",
		price = 300, -- four rows fill one screen's 24 seats
		width = 12,
		depth = 2,
		height = 3,
		seats = {
			{ x = -10, z = 0 },
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
			{ x = 10, z = 0 },
		},
	}),
	item({
		id = "seat_row_8",
		name = "Row of 8 Seats",
		category = "Seating",
		group = "Rows",
		price = 400, -- three rows fill one screen's 24 seats
		width = 16,
		depth = 2,
		height = 3,
		seats = {
			{ x = -14, z = 0 },
			{ x = -10, z = 0 },
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
			{ x = 10, z = 0 },
			{ x = 14, z = 0 },
		},
	}),
	-- An old movie palace's seat: velvet, a curved top and carved wood arms.
	item({
		id = "seat_classic",
		name = "Classic Seat",
		category = "Seating",
		group = "Rows",
		price = 50,
		width = 2,
		depth = 2,
		height = 4,
		seats = { { x = 0, z = 0 } },
	}),
	item({
		id = "seat_classic_row",
		name = "Classic Row",
		category = "Seating",
		group = "Rows",
		price = 200,
		width = 8,
		depth = 2,
		height = 4,
		seats = {
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
		},
	}),
	-- A modern stadium seat: a tall back with a headrest, and cup holders.
	item({
		id = "seat_stadium",
		name = "Stadium Seat",
		category = "Seating",
		group = "Rows",
		price = 50,
		width = 2,
		depth = 2,
		height = 4.5,
		seats = { { x = 0, z = 0 } },
	}),
	item({
		id = "seat_stadium_row",
		name = "Stadium Row",
		category = "Seating",
		group = "Rows",
		price = 200,
		width = 8,
		depth = 2,
		height = 4.5,
		seats = {
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
		},
	}),
	item({
		id = "loveseat",
		name = "Love Seat",
		category = "Seating",
		group = "Comfy",
		price = 100,
		width = 4,
		depth = 2,
		height = 3.2,
		seats = { { x = -2, z = 0 }, { x = 2, z = 0 } },
	}),
	item({
		id = "sofa",
		name = "Cinema Sofa",
		category = "Seating",
		group = "Comfy",
		price = 150,
		width = 6,
		depth = 2,
		height = 3.4,
		seats = { { x = -4, z = 0 }, { x = 0, z = 0 }, { x = 4, z = 0 } },
	}),
	item({
		id = "recliner",
		name = "Recliner",
		category = "Seating",
		group = "Comfy",
		price = 50, -- takes more room than a seat: a look, not a better seat (D-030)
		width = 2,
		depth = 3,
		height = 4,
		seats = { { x = 0, z = 1 } }, -- the footrest is in front, so the guest sits back
	}),
	-- A curved shell with a hood, for two: they sit back in it, like the recliner.
	item({
		id = "love_pod",
		name = "Love Pod",
		category = "Seating",
		group = "Comfy",
		price = 100,
		width = 4,
		depth = 3,
		height = 6,
		seats = { { x = -2, z = 1 }, { x = 2, z = 1 } },
	}),
	item({
		id = "beanbag",
		name = "Beanbag",
		category = "Seating",
		group = "Fun",
		price = 50,
		width = 2,
		depth = 2,
		height = 2.6,
		seats = { { x = 0, z = 0 } },
	}),
	-- SCREENS
	item({
		id = "screen",
		name = "Cinema Screen",
		category = "Screens",
		group = "Screens",
		price = 2500, -- shown until you own one; BuildGrid.priceFor reads `prices`
		prices = { 0, 2500, 12000, 40000 }, -- the 1st comes with the starter cinema
		landNeeded = { 4, 6, 10, 14 }, -- tiles owned, the 4 start tiles included
		width = 20,
		depth = 1,
		height = 14,
		maxCount = 4, -- D-022 (replaces D-001's "1 to 2 auditoriums")
		required = true, -- sell any but the last: a cinema without a screen has no guests
		audience = 24, -- seats per screen
		paintable = false, -- each client draws the show on its picture (ShowController)
	}),
	-- Looks only (D-033): during its screen's film it lights up and throws a
	-- beam onto the screen it faces (ProjectorController). Films play
	-- without one too.
	item({
		id = "projector",
		name = "Projector",
		category = "Screens",
		group = "Projectors",
		price = 150, -- a first guess, like the decor prices
		width = 2,
		depth = 2,
		height = 11,
		maxCount = 4, -- one per screen
	}),
	-- A tall speaker cabinet to stand beside a screen (looks only).
	item({
		id = "speaker",
		name = "Speaker Tower",
		category = "Screens",
		group = "Sound",
		price = 120,
		width = 2,
		depth = 1,
		height = 8,
	}),
	-- WALLS: 10 studs tall unless it says otherwise. Guests walk round them,
	-- and through a doorway's opening (`walkway`). Under a floor, the full
	-- height ones (`toCeiling`) are drawn up to it (docs/16-FLOORS.md, F3).
	item({
		id = "wall",
		name = "Wall",
		category = "Walls",
		group = "Walls",
		price = 15,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "wall_short",
		name = "Short Wall",
		category = "Walls",
		group = "Walls",
		price = 8,
		width = 2,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "wall_half",
		name = "Half Wall",
		category = "Walls",
		group = "Walls",
		price = 10,
		width = 4,
		depth = 1,
		height = 4, -- you see over it; guests still walk round it
	}),
	-- Wood panels to waist height under a rail (a wainscot), plain wall over.
	item({
		id = "wall_panel",
		name = "Panel Wall",
		category = "Walls",
		group = "Walls",
		price = 25,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "doorway",
		name = "Doorway",
		category = "Walls",
		group = "Doors",
		price = 30,
		width = 4,
		depth = 1,
		height = 10,
		walkway = 2, -- the opening between its two posts (BuildItems)
		toCeiling = true,
	}),
	item({
		id = "doorway_wide",
		name = "Wide Doorway",
		category = "Walls",
		group = "Doors",
		price = 45,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4,
		toCeiling = true,
	}),
	item({
		id = "curtain_doorway",
		name = "Curtain Door",
		category = "Walls",
		group = "Doors",
		price = 50,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4, -- the curtains hang beside the opening, never in it
		toCeiling = true,
	}),
	-- A doorway with a lit green EXIT sign over it.
	item({
		id = "door_exit",
		name = "Exit Door",
		category = "Walls",
		group = "Doors",
		price = 40,
		width = 4,
		depth = 1,
		height = 10,
		walkway = 2,
		toCeiling = true,
	}),
	-- Two glass doors slid open to the sides: a lobby's entrance.
	item({
		id = "door_sliding",
		name = "Sliding Doors",
		category = "Walls",
		group = "Doors",
		price = 80,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4,
		toCeiling = true,
	}),
	item({
		id = "window_wall",
		name = "Window Wall",
		category = "Walls",
		group = "Windows",
		price = 25,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "glass_wall",
		name = "Glass Wall",
		category = "Walls",
		group = "Windows",
		price = 30,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "rope_barrier",
		name = "Velvet Rope",
		category = "Walls",
		group = "Railings",
		price = 20,
		width = 4,
		depth = 1,
		height = 3,
	}),
	-- Waist-high railings for a balcony's edge (docs/16-FLOORS.md). Guests
	-- walk round them like any wall; they never reach the ceiling.
	item({
		id = "railing_glass",
		name = "Glass Railing",
		category = "Walls",
		group = "Railings",
		price = 35,
		width = 4,
		depth = 1,
		height = 3.6,
	}),
	item({
		id = "railing_brass",
		name = "Brass Railing",
		category = "Walls",
		group = "Railings",
		price = 30,
		width = 4,
		depth = 1,
		height = 3.6,
	}),
	item({
		id = "pillar",
		name = "Pillar",
		category = "Walls",
		group = "Pillars",
		price = 10,
		width = 1,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	-- A round column with a gold foot and cap.
	item({
		id = "column_round",
		name = "Round Column",
		category = "Walls",
		group = "Pillars",
		price = 30,
		width = 1,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	-- Up to the next floor (docs/16-FLOORS.md): 6 studs wide, 16 long, up
	-- the 16 studs of one floor, from its back end to its front end. A
	-- landing at each end is kept clear, and the floor above is open over it.
	item({
		id = "stairs",
		name = "Stairs",
		category = "Walls",
		group = "Stairs",
		price = 250, -- a first guess
		width = 3,
		depth = 8,
		height = 16,
		maxCount = 8,
		stairs = true,
	}),
	-- FLOORS: tiles other items stand on. Each comes in a big size too: a
	-- cinema holds at most settings.maxItems things, and small tiles alone
	-- could not cover it. Big ones cost the same per square.
	item({
		id = "carpet",
		name = "Carpet",
		category = "Floors",
		group = "Carpet",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "carpet_big",
		name = "Big Carpet",
		category = "Floors",
		group = "Carpet",
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	-- A red carpet strip with gold edges: drag a line of them to an entrance.
	item({
		id = "runner_red",
		name = "Red Runner",
		category = "Floors",
		group = "Carpet",
		price = 25,
		width = 2,
		depth = 4,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_wood",
		name = "Wood Floor",
		category = "Floors",
		group = "Wood",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_wood_big",
		name = "Big Wood Floor",
		category = "Floors",
		group = "Wood",
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_tiles",
		name = "Tile Floor",
		category = "Floors",
		group = "Stone",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_tiles_big",
		name = "Big Tile Floor",
		category = "Floors",
		group = "Stone",
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	-- Polished marble: a fancier lobby, a little dearer per square.
	item({
		id = "floor_marble",
		name = "Marble Floor",
		category = "Floors",
		group = "Stone",
		price = 8,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_marble_big",
		name = "Big Marble",
		category = "Floors",
		group = "Stone",
		price = 128,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	-- LIGHTS (D-043). Each has at most one light; the rest glows (neon).
	item({
		id = "lamp",
		name = "Lamp",
		category = "Lights",
		group = "Lamps",
		price = 35,
		width = 1,
		depth = 1,
		height = 8,
	}),
	-- A post with a column of marquee bulbs.
	item({
		id = "marquee_post",
		name = "Marquee Post",
		category = "Lights",
		group = "Lamps",
		price = 80,
		width = 1,
		depth = 1,
		height = 7,
	}),
	-- A searchlight on a stand, aimed up at the sky, Hollywood style.
	item({
		id = "spotlight",
		name = "Spotlight",
		category = "Lights",
		group = "Lamps",
		price = 250,
		width = 2,
		depth = 2,
		height = 5,
	}),
	-- Bulbs on a wire between two posts: drag a line of them.
	item({
		id = "string_lights",
		name = "String Lights",
		category = "Lights",
		group = "Lamps",
		price = 60,
		width = 4,
		depth = 1,
		height = 7,
	}),
	-- A lamp that hugs the wall behind it (its back, +Z).
	item({
		id = "wall_sconce",
		name = "Wall Sconce",
		category = "Lights",
		group = "Wall",
		price = 45,
		width = 1,
		depth = 1,
		height = 7,
	}),
	-- DECOR
	item({
		id = "poster",
		name = "Film Poster",
		category = "Decor",
		group = "Posters",
		price = 25,
		width = 1,
		depth = 1,
		height = 5,
	}),
	item({
		id = "now_showing",
		name = "Now Showing",
		category = "Decor",
		group = "Posters",
		price = 60,
		width = 2,
		depth = 1,
		height = 6,
	}),
	item({
		id = "plant",
		name = "Plant",
		category = "Decor",
		group = "Plants",
		price = 20,
		width = 1,
		depth = 1,
		height = 4,
	}),
	item({
		id = "palm",
		name = "Palm Plant",
		category = "Decor",
		group = "Plants",
		price = 40,
		width = 1,
		depth = 1,
		height = 6.5,
	}),
	-- Tables are looks only: guests don't sit at them (docs/21 section 5).
	item({
		id = "cafe_table",
		name = "Cafe Table",
		category = "Decor",
		group = "Tables",
		price = 60,
		width = 2,
		depth = 2,
		height = 3.4,
	}),
	item({
		id = "coffee_table",
		name = "Coffee Table",
		category = "Decor",
		group = "Tables",
		price = 45,
		width = 4,
		depth = 2,
		height = 2.5,
	}),
	item({
		id = "side_table",
		name = "Side Table",
		category = "Decor",
		group = "Tables",
		price = 25,
		width = 1,
		depth = 1,
		height = 3.2,
	}),
	item({
		id = "giant_popcorn",
		name = "Giant Popcorn",
		category = "Decor",
		group = "Fun",
		price = 75,
		width = 2,
		depth = 2,
		height = 6,
	}),
	-- A giant film reel standing on its edge.
	item({
		id = "film_reel",
		name = "Film Reel",
		category = "Decor",
		group = "Fun",
		price = 150,
		width = 2,
		depth = 1,
		height = 4.8,
	}),
	item({
		id = "bin",
		name = "Bin",
		category = "Decor",
		group = "Care",
		price = 10,
		width = 1,
		depth = 1,
		height = 2,
	}),
	item({
		id = "wet_floor",
		name = "Wet Floor Sign",
		category = "Decor",
		group = "Care",
		price = 15,
		width = 1,
		depth = 1,
		height = 2.4,
	}),
}

-- Paint (D-030): any colour with any finish on every item that takes paint.
-- Each part keeps its own look until painted ("Original"). Ids are saved
-- with each placed item: never rename one without a save migration
-- (ProfileSchema); add new ones at the end of a list.
local colors: { ColorDef } = {
	{ id = "white", name = "White", r = 242, g = 242, b = 238 },
	{ id = "cream", name = "Cream", r = 238, g = 224, b = 190 },
	{ id = "sand", name = "Sand", r = 205, g = 175, b = 130 },
	{ id = "grey", name = "Grey", r = 150, g = 155, b = 165 },
	{ id = "charcoal", name = "Charcoal", r = 60, g = 62, b = 72 },
	{ id = "black", name = "Black", r = 28, g = 28, b = 32 },
	{ id = "red", name = "Cinema Red", r = 170, g = 30, b = 40 }, -- the carpet's own red
	{ id = "wine", name = "Wine", r = 105, g = 25, b = 45 },
	{ id = "orange", name = "Orange", r = 235, g = 125, b = 40 },
	{ id = "gold", name = "Popcorn Gold", r = 245, g = 195, b = 55 },
	{ id = "green", name = "Green", r = 45, g = 125, b = 70 },
	{ id = "teal", name = "Teal", r = 30, g = 145, b = 150 },
	{ id = "sky", name = "Sky Blue", r = 110, g = 175, b = 235 },
	{ id = "blue", name = "Royal Blue", r = 40, g = 70, b = 160 }, -- the old Blue Carpet's blue
	{ id = "purple", name = "Purple", r = 115, g = 60, b = 165 },
	{ id = "pink", name = "Pink", r = 235, g = 115, b = 165 },
}

local finishes: { FinishDef } = {
	{ id = "smooth", name = "Smooth", material = "SmoothPlastic" },
	{ id = "plaster", name = "Plaster", material = "Plaster" },
	{ id = "brick", name = "Brick", material = "Brick" },
	{ id = "wood", name = "Wood", material = "WoodPlanks" },
	{ id = "marble", name = "Marble", material = "Marble" },
	{ id = "concrete", name = "Concrete", material = "Concrete" },
	{ id = "tiles", name = "Tiles", material = "CeramicTiles" },
	{ id = "carpet", name = "Carpet", material = "Carpet" },
	{ id = "leather", name = "Leather", material = "Leather" },
}

local byId: { [string]: ItemDef } = {}
for _, def in items do
	byId[def.id] = def
end

local colorById: { [string]: ColorDef } = {}
for _, color in colors do
	colorById[color.id] = color
end

local finishById: { [string]: FinishDef } = {}
for _, finish in finishes do
	finishById[finish.id] = finish
end

-- The starter cinema: every new player gets this, then rearranges it freely.
-- It sits on the 2 x 2 start tiles (cells 16 to 47 across, 0 to 31 deep on
-- the 64 x 64 cell plot), with guests entering at the left and leaving at
-- the right. Counters where the old greybox had them; 12 seats (D-022); a
-- projector in the lobby, in line with the screen (D-033).
local starter: { StarterItem } = {
	{ itemId = "ticket_booth", x = 23, z = 5, rotation = 2 }, -- customers on the +Z side
	{ itemId = "snack_bar", x = 37, z = 5, rotation = 2 },
	{ itemId = "screen", x = 22, z = 30, rotation = 0 }, -- picture faces the seats
	{ itemId = "seat_row", x = 28, z = 20, rotation = 2 }, -- seats face the screen (+Z)
	{ itemId = "seat_row", x = 28, z = 23, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 26, rotation = 2 },
	-- The projector (D-033) faces the screen from the lobby: clear of both lines, and of the cells in
	-- front of the seats where a doorway would go if the seats get walled in (tests/GuestPath.spec.luau).
	{ itemId = "projector", x = 31, z = 10, rotation = 2 },
	{ itemId = "plant", x = 18, z = 2, rotation = 0 },
	{ itemId = "plant", x = 45, z = 2, rotation = 0 },
}

-- Easier building (D-031, docs/10-EASIER-BUILDING.md). BuildGrid.lineOf and
-- BuildGrid.areaOf read these to work out what a drag lays; the server checks
-- each item a drag places like any other placement.
local tools: Tools = {
	batchMax = 64, -- items one drag places (one request)
	undoMax = 20, -- build actions the server remembers per player...
	undoSeconds = 120, -- ...for this long each, so nobody "rents" seats for free
	-- Items a drag lays in a line. "follow": turned to run along the line
	-- (wall pieces, the rope); "copy": copies side by side, turned the way you
	-- turned the first one (seats, decor). Doorways are left out: one at a time.
	line = {
		wall = "follow",
		wall_short = "follow",
		wall_half = "follow",
		wall_panel = "follow",
		window_wall = "follow",
		glass_wall = "follow",
		rope_barrier = "follow",
		railing_glass = "follow",
		railing_brass = "follow",
		string_lights = "follow",
		pillar = "copy",
		column_round = "copy",
		seat = "copy",
		seat_pair = "copy",
		seat_row = "copy",
		seat_row_6 = "copy",
		seat_row_8 = "copy",
		seat_classic = "copy",
		seat_classic_row = "copy",
		seat_stadium = "copy",
		seat_stadium_row = "copy",
		loveseat = "copy",
		sofa = "copy",
		recliner = "copy",
		love_pod = "copy",
		beanbag = "copy",
		speaker = "copy",
		runner_red = "copy", -- a strip of red carpet, end to end
		plant = "copy",
		palm = "copy",
		poster = "copy",
		bin = "copy",
		lamp = "copy",
		marquee_post = "copy",
		spotlight = "copy",
		wall_sconce = "copy",
		now_showing = "copy",
		giant_popcorn = "copy",
		film_reel = "copy",
		cafe_table = "copy",
		coffee_table = "copy",
		side_table = "copy",
		wet_floor = "copy",
	},
	-- What closes the end of a wall line where the piece no longer fits,
	-- biggest first, so a drawn room has no holes at its corners.
	lineFill = {
		wall = { "wall_short", "pillar" },
		wall_short = { "pillar" },
		wall_panel = { "wall_short", "pillar" },
		window_wall = { "wall_short", "pillar" },
		glass_wall = { "wall_short", "pillar" },
	},
	-- Floors a drag lays as an area: big tiles where they fit, small ones
	-- round them (the same price per square).
	area = {
		carpet = { big = "carpet_big", small = "carpet" },
		carpet_big = { big = "carpet_big", small = "carpet" },
		floor_wood = { big = "floor_wood_big", small = "floor_wood" },
		floor_wood_big = { big = "floor_wood_big", small = "floor_wood" },
		floor_tiles = { big = "floor_tiles_big", small = "floor_tiles" },
		floor_tiles_big = { big = "floor_tiles_big", small = "floor_tiles" },
		floor_marble = { big = "floor_marble_big", small = "floor_marble" },
		floor_marble_big = { big = "floor_marble_big", small = "floor_marble" },
	},
	-- Wall pieces of one size that swap in place for one another: aim a
	-- Doorway at a Wall and it takes the wall's place. (Styles of one item
	-- swap the same way without being listed here: `styleOf`, D-043.)
	swap = {
		wall = true,
		wall_half = true,
		wall_panel = true,
		window_wall = true,
		glass_wall = true,
		doorway = true,
		door_exit = true,
	},
	-- The room tool (slice 2): drag a rectangle and it is walled all round
	-- with this piece (and its lineFill), like four drawn lines.
	room = "wall",
}

-- Reasons a build request can fail (docs/05-UI.md section 9). The UI turns
-- each into one friendly sentence; players never see the code.
local Reasons = {
	NotYourPlot = "NotYourPlot",
	LandNotOwned = "LandNotOwned",
	Overlap = "Overlap",
	BlocksLane = "BlocksLane",
	TooExpensive = "TooExpensive",
	LimitReached = "LimitReached",
	NeedsMoreLand = "NeedsMoreLand",
	NotSellable = "NotSellable",
	OutOfBounds = "OutOfBounds",
	RateLimited = "RateLimited",
	Invalid = "Invalid",
	NothingToUndo = "NothingToUndo", -- D-031: no build action left to take back
	CantUndo = "CantUndo", -- D-031: the newest one can't be taken back any more (it is dropped)
	NeedsFloor = "NeedsFloor", -- floors: this floor's tile is not bought (unlocked) here yet
	GroundOnly = "GroundOnly", -- floors: the counters stay on the ground floor
	BlocksStairs = "BlocksStairs", -- floors: over a stairwell, or on a stair's landing
	NoFloorAbove = "NoFloorAbove", -- floors: stairs need floor laid above where they arrive
	FloorNotLaid = "FloorNotLaid", -- D-044: the tile is unlocked but no floor is laid here yet
	NeedsSupport = "NeedsSupport", -- D-044: no wall, pillar, stair or walled room below holds this floor
	FloorInUse = "FloorInUse", -- D-044: something stands on the floor you are taking up
	NotARoom = "NotARoom", -- D-044: the floor tool's tap is not inside a room walled all round
	HoldsFloor = "HoldsFloor", -- D-044: selling, moving or swapping it would leave floor upstairs with nothing to hold it up
}

table.freeze(settings.clearMarkers)
-- How tall the room on `level` is under the floor over it: up to the
-- slab's underside (14 studs), or in the basement up to the ground's
-- underside. A wall that reaches the ceiling (`toCeiling`) is drawn this
-- tall where a floor is over it (docs/16-FLOORS.md, slice F3).
local function roomHeight(level: number): number
	local ceiling = if level < 0 then settings.groundThickness else settings.slabThickness
	return settings.levelHeight - ceiling
end

-- Each tab's groups, in catalog order: its chips after ALL (D-043).
local groups: { [string]: { string } } = {}
for _, def in items do
	local list = groups[def.category]
	if list == nil then
		list = {}
		groups[def.category] = list
	end
	if not table.find(list, def.group) then
		table.insert(list, def.group)
	end
end

local BuildCatalog = {
	settings = table.freeze(settings),
	categories = table.freeze(categories),
	groups = groups,
	items = items,
	byId = byId,
	colors = colors,
	colorById = colorById,
	finishes = finishes,
	finishById = finishById,
	starter = starter,
	tools = tools,
	Reasons = table.freeze(Reasons),
	roomHeight = roomHeight,
}

-- A style shares its base's tables (`style`): each is frozen once.
local function freeze(value: any)
	if not table.isfrozen(value) then
		table.freeze(value)
	end
end

table.freeze(settings.floorPrices)
for _, def in items do
	if def.lane then
		freeze(def.lane)
	end
	if def.prices then
		freeze(def.prices)
	end
	if def.landNeeded then
		freeze(def.landNeeded)
	end
	if def.seats then
		for _, seat in def.seats do
			freeze(seat)
		end
		freeze(def.seats)
	end
	table.freeze(def)
end
for _, list in groups do
	table.freeze(list)
end
table.freeze(groups)
table.freeze(items)
table.freeze(byId)
for _, color in colors do
	table.freeze(color)
end
for _, finish in finishes do
	table.freeze(finish)
end
table.freeze(colors)
table.freeze(colorById)
table.freeze(finishes)
table.freeze(finishById)
for _, entry in starter do
	table.freeze(entry)
end
table.freeze(starter)
for _, fill in tools.lineFill do
	table.freeze(fill)
end
for _, pair in tools.area do
	table.freeze(pair)
end
table.freeze(tools.line)
table.freeze(tools.lineFill)
table.freeze(tools.area)
table.freeze(tools.swap)
table.freeze(tools)

return table.freeze(BuildCatalog)
