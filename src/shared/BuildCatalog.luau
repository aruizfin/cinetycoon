--!strict
-- BuildCatalog: everything a player can place in build mode, the paint they
-- can put on it, and the starter cinema every new player gets (Decisions
-- D-016, D-017, D-022, D-027, D-030, D-043, D-056). Prices and limits live here and nowhere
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
	-- Free height (D-049): the lights and decor go up and down in whole
	-- studs, from liftMin (below 0: lowered) to liftMax, so their lowest
	-- part never goes under the floor and their top stays under the floor
	-- above. nil: it stays where it stands. `bottom`: studs from its floor
	-- to its lowest part when not raised (a sign hangs on the wall behind
	-- it); nil = 0, it stands on the floor.
	bottom: number?,
	liftMin: number?,
	liftMax: number?,
	-- Wall heights (D-053, docs/23-WALL-HEIGHTS.md): a wall piece (`toCeiling`)
	-- stands from tallMin to tallMax studs tall (the top of its floor), as
	-- the player picks; its own `height` until they do. tallMin is the
	-- shortest its model still draws right (a window needs its glass).
	-- `stackable`: it goes on top of another wall piece (walls, windows,
	-- pillars; a doorway stays on the floor). `holdsTop`: one can go on top
	-- of it (every wall piece, and the Half Wall). nil = no.
	tallMin: number?,
	tallMax: number?,
	stackable: boolean?,
	holdsTop: boolean?,
	-- Comes in styles (D-043): the id of the plain one, on it too. Every style
	-- of one item shares its size, its rules and one count: a cinema with
	-- its 1 Ticket Booth has no room for a Glass Booth, but either swaps in
	-- place for the other (BuildGrid.kindOf, BuildGrid.canSwap).
	styleOf: string?,
	-- An award (D-093, docs/24-GOALS.md): not for sale. It opens, free, once
	-- the goal that wins it is done (GoalChain `award`), one to a cinema.
	award: boolean?,
	plaque: string?, -- an award: the words on its plaque
	wonFor: string?, -- an award: what it is for, on the banner as it is won
	icon: string, -- picture for the catalog card ("rbxassetid://..."), "" until the art exists
}

-- A paint colour (D-030). Plain numbers, so the unit tests can load it;
-- PaintLook turns it into a Color3.
export type ColorDef = { id: string, name: string, r: number, g: number, b: number }

-- A paint finish: what the painted parts are made of. `material` is an
-- Enum.Material name (PaintLook turns it into the material). `pass`: the
-- gamepass it comes with (a Config.Passes key: Star Paint, D-059); without
-- it the Paint tab shows the finish locked and the server refuses it.
-- Three more say how a finish shows beyond its material (PaintLook; Studio
-- test of PR 61: Roblox draws Glass on a solid part much like plain paint,
-- and its ForceField, Hologram's first material, hardly shows in daylight):
--   `seeThrough`: a placed item's painted parts are at least this
--     see-through (0 to 1). Not on previews (build mode's tint Highlights
--     draw only on solid parts) or laid floors (under the paint layer is
--     only the bare slab).
--   `shine`: their Reflectance, laid floors' too (0 to 1).
--   `light`: the colour is drawn at full brightness in its own hue, and
--     mixed with white until it is at least this light (BuildPaint.lift).
export type FinishDef = {
	id: string,
	name: string,
	material: string,
	pass: string?,
	seeThrough: number?,
	shine: number?,
	light: number?,
}

export type StarterItem = {
	itemId: string,
	x: number, -- cell of the item's corner with the lowest x and z, after rotation
	z: number,
	rotation: number,
	color: string?, -- paint (D-030): a colour id from `colors`; nil = the item's own look
	finish: string?, -- a finish id from `finishes`; nil = the item's own
	tall: number?, -- a wall piece's height in whole studs (D-053); nil = its own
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
	lineFold: number, -- studs between the rows of a folded line, where guests stand side by side
	lineSpots: number, -- line spots per counter; past the last one the line keeps going straight
	seatTop: number, -- studs from the floor to the top of a seat cushion
	keepClear: number, -- cells kept free around each of `clearMarkers` (in every direction)
	clearMarkers: { string }, -- plot markers nothing may be built on (docs/04-BUILDING-A-PLOT.md)
	topLevel: number, -- the highest floor anything stands on: 0 = the ground only, 3 = Floor 4 (docs/16-FLOORS.md)
	bottomLevel: number, -- the lowest: 0 = no basement, -1 = the basement
	levelHeight: number, -- studs from one floor's top to the next one's: 15 of room, 1 of floor (D-049)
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
	-- A guest's width with their arms (3.3 to 4 studs), so a folded line's
	-- rows don't overlap (playtest 2026-12-24, finding 6: at 3.5 they did, at
	-- the booth). No wider: the starter's snack line, all 24 spots, ends
	-- beside the plant and the sign at the lobby's side (cell 46).
	lineFold = 4,
	lineSpots = 24, -- four folds of six; the ticket line holds at most Config.GUEST_QUEUE_MAX
	seatTop = 1.5,
	keepClear = 1,
	-- The owner spawns here: never build on it. Guests used to walk in and
	-- out at the GuestEntrance and GuestExit squares, kept clear too; now
	-- they come in wherever the cinema's way in is (D-049, Build.doors), so
	-- those are free to build on.
	clearMarkers = { "OwnerSpawn" },
	-- Floors (docs/16-FLOORS.md, D-037): first guesses, tune after a playtest.
	-- The basement (level -1) is dug in a pit under each plot (slice F4:
	-- Build's pit, the island cut over it by IslandGreybox).
	topLevel = 3,
	bottomLevel = -1,
	levelHeight = 16,
	-- Was 2 (D-037): Andres's playtest #2 found floors "way too thick",
	-- so 1 (D-049). A floor's top stays at 16 studs a level; the room under
	-- it gains the stud.
	slabThickness = 1,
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
		bottom: number?, -- D-049: where its lowest part is, unraised (a sign on a wall)
		lift: boolean?, -- D-049: raised and lowered like the lights and decor (those always are)
		tallMin: number?, -- D-053: a wall piece's shortest height (nil: 2 studs)
		holdsTop: boolean?, -- D-053: a wall piece goes on top of it (every `toCeiling` one does)
		award: boolean?, -- D-093: won from a goal, not bought
		plaque: string?,
		wonFor: string?,
	}
): ItemDef
	local required = def.required == true
	local liftMin: number? = nil
	local liftMax: number? = nil
	if def.lift or def.category == "Lights" or def.category == "Decor" then
		local room = settings.levelHeight - settings.slabThickness
		liftMin = if def.bottom then -math.floor(def.bottom) else 0
		liftMax = math.max(math.floor(room - def.height), 0)
	end
	-- Wall heights (D-053): from the shortest its model draws right up to
	-- the top of its floor, where it meets the floor above.
	local wall = def.toCeiling == true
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
		bottom = def.bottom,
		liftMin = liftMin,
		liftMax = liftMax,
		tallMin = if wall then def.tallMin or 2 else nil,
		tallMax = if wall then settings.levelHeight else nil,
		stackable = if wall and def.walkway == nil then true else nil,
		holdsTop = if wall or def.holdsTop then true else nil,
		award = def.award,
		plaque = def.plaque,
		wonFor = def.wonFor,
		icon = "",
	}
end

-- An award (D-093, docs/24-GOALS.md): a golden statue on a plinth, won from
-- a late goal of the NEXT GOAL chain (GoalChain `award`). It costs nothing
-- and a cinema has one of each; until its goal is done the card is locked
-- and the server refuses it. Its appeal is Config.Appeal's `award`.
local function award(
	def: { id: string, name: string, height: number, plaque: string, wonFor: string }
): ItemDef
	return item({
		id = def.id,
		name = def.name,
		category = "Decor",
		group = "Awards",
		price = 0,
		width = 2,
		depth = 2,
		height = def.height,
		maxCount = 1,
		award = true,
		plaque = def.plaque,
		wonFor = def.wonFor,
	})
end

-- Another style of `base` (D-043): the same item in a new look. It takes
-- the base's size and every rule (its limit, line, tag, seats, audience,
-- price ladder and land); only the name, the price, the model and its
-- height change. The base names itself in `styleOf`. An item with a price
-- ladder (the screen) keeps it, `extra` dearer at every step, so a swap at
-- any step costs `extra`. `paintable` can open a style to paint (the Curtain
-- Screen's drapes) where the base takes none.
local function style(
	base: ItemDef,
	def: {
		id: string,
		name: string,
		price: number,
		height: number,
		extra: number?,
		paintable: boolean?,
	}
): ItemDef
	assert(base.styleOf == base.id, `{base.id} must name itself in styleOf`)
	local prices = base.prices
	local extra = def.extra
	if prices and extra then
		local dearer = {}
		for index, price in prices do
			dearer[index] = price + extra
		end
		prices = dearer
	end
	return item({
		id = def.id,
		name = def.name,
		category = base.category,
		group = base.group,
		price = def.price,
		width = base.width,
		depth = base.depth,
		height = def.height,
		prices = prices,
		landNeeded = base.landNeeded,
		maxCount = base.maxCount,
		required = base.required,
		floor = base.floor,
		counterTag = base.counterTag,
		lane = base.lane,
		walkway = base.walkway,
		seats = base.seats,
		audience = base.audience,
		paintable = if def.paintable ~= nil then def.paintable else base.paintable,
		stairs = base.stairs,
		toCeiling = base.toCeiling,
		styleOf = base.id,
		tallMin = base.tallMin,
		holdsTop = base.holdsTop,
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
-- style is the same counter in a new look, swapped in place. The snack bar
-- is a cell deeper than the booth (D-102): a counter for the guests, a back
-- bar with the popcorn machine and the soda fountain, room to work between.
local ticketBooth = item({
	id = "ticket_booth",
	name = "Ticket Booth",
	category = "Counters",
	group = "Tickets",
	price = 0,
	width = 4,
	depth = 2,
	height = 9.5,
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
	depth = 3,
	height = 9.75,
	maxCount = 1,
	required = true,
	counterTag = "SnackCounter",
	lane = { width = 2, length = 10 },
	styleOf = "snack_bar",
})

-- SCREENS (D-022): up to 4, each needing more land. Its styles (D-043)
-- cost the same ladder plus a fixed amount (`extra`).
local screen = item({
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
	styleOf = "screen",
})
-- Looks only (D-033): during its screen's film it lights up and throws a
-- beam onto the screen it faces (ProjectorController). Films play without
-- one too. Its styles keep the parts that controller animates (docs/06).
local projector = item({
	id = "projector",
	name = "Projector",
	category = "Screens",
	group = "Projectors",
	price = 150, -- a first guess, like the decor prices
	width = 2,
	depth = 2,
	height = 11,
	maxCount = 4, -- one per screen
	styleOf = "projector",
})

local items: { ItemDef } = {
	ticketBooth,
	style(ticketBooth, { id = "ticket_retro", name = "Retro Kiosk", price = 750, height = 9.5 }),
	style(ticketBooth, { id = "ticket_glass", name = "Glass Booth", price = 2500, height = 9.5 }),
	style(ticketBooth, { id = "ticket_marquee", name = "Marquee Booth", price = 6000, height = 9.6 }),
	style(ticketBooth, { id = "ticket_neon", name = "Neon Booth", price = 12000, height = 9.5 }),
	snackBar,
	style(snackBar, { id = "snack_candy", name = "Candy Stand", price = 750, height = 9.75 }),
	style(snackBar, { id = "snack_diner", name = "Diner Counter", price = 2500, height = 9.75 }),
	style(snackBar, { id = "snack_neon", name = "Neon Snacks", price = 12000, height = 9.75 }),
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
	-- Three recliners joined under one long footrest, VIP style.
	item({
		id = "recliner_row",
		name = "Recliner Row",
		category = "Seating",
		group = "Comfy",
		price = 150,
		width = 6,
		depth = 3,
		height = 4,
		seats = { { x = -4, z = 1 }, { x = 0, z = 1 }, { x = 4, z = 1 } },
	}),
	-- A double bed with pillows: two guests sit up against the headboard.
	item({
		id = "cinema_bed",
		name = "Cinema Bed",
		category = "Seating",
		group = "Comfy",
		price = 100,
		width = 4,
		depth = 4,
		height = 3.6,
		seats = { { x = -2, z = 2 }, { x = 2, z = 2 } },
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
	-- A backless wooden bench for four: the outdoor cinema look.
	item({
		id = "bench_row",
		name = "Bench Row",
		category = "Seating",
		group = "Fun",
		price = 200,
		width = 8,
		depth = 2,
		height = 2,
		seats = {
			{ x = -6, z = 0 },
			{ x = -2, z = 0 },
			{ x = 2, z = 0 },
			{ x = 6, z = 0 },
		},
	}),
	-- A racing-style chair with a neon trim.
	item({
		id = "gamer_chair",
		name = "Gamer Chair",
		category = "Seating",
		group = "Fun",
		price = 50,
		width = 2,
		depth = 2,
		height = 4.6,
		seats = { { x = 0, z = 0 } },
	}),
	-- SCREENS: up to 4, in any of their styles (D-043).
	screen,
	style(screen, {
		id = "screen_curtain",
		name = "Curtain Screen",
		price = 4000,
		height = 14,
		extra = 1500,
		paintable = true,
	}),
	projector,
	style(projector, { id = "projector_retro", name = "Old Projector", price = 600, height = 11 }),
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
		lift = true, -- up a wall, like a real cinema's (D-049)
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
		holdsTop = true, -- D-053: glass or a wall on top of it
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
		tallMin = 4, -- D-053: room for its panels and rail
	}),
	-- A black film strip with sprocket holes runs along it.
	item({
		id = "wall_film",
		name = "Film Wall",
		category = "Walls",
		group = "Walls",
		price = 30,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
		tallMin = 7, -- D-053: room for its film strip
	}),
	-- A framed poster of one of our films on a plain wall.
	item({
		id = "wall_poster",
		name = "Poster Wall",
		category = "Walls",
		group = "Walls",
		price = 45,
		width = 4,
		depth = 1,
		height = 10,
		toCeiling = true,
		tallMin = 8, -- D-053: room for its poster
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
		tallMin = 9, -- D-053: room for its opening and the beam over it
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
		tallMin = 9, -- D-053: room for its opening and the beam over it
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
		tallMin = 9, -- D-053: room for its opening and the beam over it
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
		tallMin = 10, -- D-053: room for the EXIT sign over its opening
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
		tallMin = 9, -- D-053: room for its opening and the beam over it
	}),
	-- A doorway under a stepped arch.
	item({
		id = "door_arch",
		name = "Arch Doorway",
		category = "Walls",
		group = "Doors",
		price = 70,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4,
		toCeiling = true,
		tallMin = 9, -- D-053: room for its opening and the beam over it
	}),
	-- The front of a cinema (D-102): two towers with posters, a canopy over
	-- the pavement with the cinema's name and the film that is on, a tall
	-- CINEMA sign over it. The starter cinema comes with one.
	item({
		id = "marquee_front",
		name = "Grand Entrance",
		category = "Walls",
		group = "Doors",
		price = 1000, -- set with the early-game prices (D-100)
		width = 16,
		depth = 1,
		height = 15,
		walkway = 12,
	}),
	-- A gold frame with a VIP sign over the opening.
	item({
		id = "door_vip",
		name = "VIP Door",
		category = "Walls",
		group = "Doors",
		price = 120,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4,
		toCeiling = true,
		tallMin = 10, -- D-053: room for the VIP panel over its opening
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
		tallMin = 9, -- D-053: room for its window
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
	-- Narrow glass from the floor to the top, for the gaps a Window Wall can't fill.
	item({
		id = "window_slim",
		name = "Slim Window",
		category = "Walls",
		group = "Windows",
		price = 20,
		width = 2,
		depth = 1,
		height = 10,
		toCeiling = true,
		tallMin = 9, -- D-053: room for its window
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
	-- Modern posts with a black belt between them, for queues.
	item({
		id = "queue_belt",
		name = "Queue Belt",
		category = "Walls",
		group = "Railings",
		price = 20,
		width = 4,
		depth = 1,
		height = 3,
	}),
	-- A clipped green hedge in a planter box.
	item({
		id = "hedge",
		name = "Hedge",
		category = "Walls",
		group = "Railings",
		price = 30,
		width = 4,
		depth = 1,
		height = 3.4,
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
		tallMin = 3, -- D-053: room for its foot, ring and cap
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
	-- A strip with little lights along an aisle: drag a line of them.
	item({
		id = "aisle_lights",
		name = "Aisle Lights",
		category = "Floors",
		group = "Carpet",
		price = 16,
		width = 1,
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
	-- Slate: a dark stone floor.
	item({
		id = "floor_stone",
		name = "Stone Floor",
		category = "Floors",
		group = "Stone",
		price = 6,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_stone_big",
		name = "Big Stone",
		category = "Floors",
		group = "Stone",
		price = 96,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	-- Grass, for a garden or an outdoor cinema.
	item({
		id = "floor_grass",
		name = "Grass",
		category = "Floors",
		group = "Outdoor",
		price = 4,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_grass_big",
		name = "Big Grass",
		category = "Floors",
		group = "Outdoor",
		price = 64,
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
		bottom = 4.7, -- its plate's lowest edge (BuildItems)
	}),
	-- Glowing signs that hang on the wall behind them (their back, +Z).
	item({
		id = "exit_sign",
		name = "Exit Sign",
		category = "Lights",
		group = "Signs",
		price = 40,
		width = 2,
		depth = 1,
		height = 8,
		bottom = 6, -- its board's lowest edge (BuildItems)
	}),
	item({
		id = "sign_tickets",
		name = "Tickets Sign",
		category = "Lights",
		group = "Signs",
		price = 90,
		width = 2,
		depth = 1,
		height = 8,
		bottom = 6, -- its board's lowest edge (BuildItems)
	}),
	item({
		id = "sign_snacks",
		name = "Snacks Sign",
		category = "Lights",
		group = "Signs",
		price = 90,
		width = 2,
		depth = 1,
		height = 8,
		bottom = 6, -- its board's lowest edge (BuildItems)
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
	-- A framed film poster that hangs on the wall behind it.
	item({
		id = "wall_poster_small",
		name = "Wall Poster",
		category = "Decor",
		group = "Posters",
		price = 40,
		width = 2,
		depth = 1,
		height = 6,
		bottom = 1.6, -- its frame's lowest edge (BuildItems)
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
	-- A clipped ball of leaves on a stick, in a pot.
	item({
		id = "topiary",
		name = "Topiary",
		category = "Decor",
		group = "Plants",
		price = 45,
		width = 1,
		depth = 1,
		height = 5,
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
	-- A giant clapperboard: CIAK!
	item({
		id = "clapperboard",
		name = "Clapperboard",
		category = "Decor",
		group = "Fun",
		price = 150,
		width = 2,
		depth = 1,
		height = 5,
	}),
	-- A golden star on a pedestal: a late-game showpiece.
	item({
		id = "star_trophy",
		name = "Star Trophy",
		category = "Decor",
		group = "Fun",
		price = 2500,
		width = 2,
		depth = 2,
		height = 7,
	}),
	-- A game cabinet with a glowing screen (looks only).
	item({
		id = "arcade",
		name = "Arcade Machine",
		category = "Decor",
		group = "Fun",
		price = 600,
		width = 2,
		depth = 2,
		height = 6,
	}),
	-- An old-time popcorn cart on wheels (looks only).
	item({
		id = "popcorn_cart",
		name = "Popcorn Cart",
		category = "Decor",
		group = "Fun",
		price = 400,
		width = 2,
		depth = 2,
		height = 6.2,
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
	-- AWARDS (D-093), in the order their goals come. Three things you run a
	-- cinema with, the three Legendary creatures as film awards ("and The
	-- Pellicano goes to..."), and three big tickets.
	award({
		id = "award_broom",
		name = "Golden Broom",
		height = 7,
		plaque = "LEAST STICKY FLOOR",
		wonFor = "Your Cleaner is Lv 6!",
	}),
	award({
		id = "award_nacho",
		name = "Golden Nacho",
		height = 6,
		plaque = "BIGGEST CHEESE",
		wonFor = "Nachos are on the menu!",
	}),
	award({
		id = "award_pellicano",
		name = "The Pellicano",
		height = 7,
		plaque = "BEST PICTURES",
		wonFor = "You run 4 screens!",
	}),
	award({
		id = "award_wing",
		name = "Golden Wing",
		height = 7,
		plaque = "BEST SUPPORTING WING",
		wonFor = "Wings are on the menu!",
	}),
	award({
		id = "award_stellina",
		name = "The Stellina",
		height = 7,
		plaque = "BRIGHTEST STAR",
		wonFor = "All 5 cinema stars!",
	}),
	award({
		id = "award_tricheco",
		name = "The Tricheco",
		height = 7,
		plaque = "THE LANDLORD",
		wonFor = "All the land is yours!",
	}),
	award({
		id = "award_silver",
		name = "Silver Ticket",
		height = 5,
		plaque = "TICKETS SOLD",
		wonFor = "10,000 tickets sold!",
	}),
	award({
		id = "award_gold",
		name = "Gold Ticket",
		height = 5,
		plaque = "TICKETS SOLD",
		wonFor = "25,000 tickets sold!",
	}),
	award({
		id = "award_diamond",
		name = "Diamond Ticket",
		height = 5,
		plaque = "TICKETS SOLD",
		wonFor = "100,000 tickets sold!",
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
	-- Star Paint (D-059, docs/26-GAMEPASSES.md): looks only, with any
	-- colour ("Popcorn Gold" + Foil is gold foil). Items painted with one
	-- keep it if the pass ever goes away; only new paint needs the pass.
	{ id = "foil", name = "Foil", material = "Foil", pass = "StarPaint" },
	{ id = "neon", name = "Neon", material = "Neon", pass = "StarPaint" },
	-- Glass is see-through and glossy, as the catalog's own glass is (doors
	-- 0.5). Hologram is see-through light: Neon at half, in a light colour
	-- even when painted Wine or Black (Studio re-check of PR 61: ForceField
	-- left a post a faint ghost in daylight, even lifted to a light colour).
	{ id = "glass", name = "Glass", material = "Glass", pass = "StarPaint", seeThrough = 0.5, shine = 0.2 },
	{
		id = "hologram",
		name = "Hologram",
		material = "Neon",
		pass = "StarPaint",
		seeThrough = 0.5,
		light = 0.6,
	},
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

-- The starter cinema (D-056, D-102, docs/25-STARTER-CINEMA.md): every new
-- player gets this, then rearranges it freely. It sits on the 2 x 2 start
-- tiles (cells 16 to 47 across, 0 to 31 deep on the 64 x 64 cell plot; z = 0
-- is the street). A small real cinema: the Grand Entrance on the street, a
-- lobby with both booths facing whoever walks in, and past them 12 seats
-- (D-022) and the screen, so from where the player spawns they see their
-- register, their popcorn machine and their film at once.
--
-- Every piece is a gift (BuildGrid.fromStarter): it sells for $0 and is worth
-- nothing in a swap, so the free cinema can't be sold for cash, and its
-- decorations don't count for the decor goal (Systems/Goals). Only an empty
-- layout gets it: saves made before keep their cinema.
--
-- Kept clear on purpose (tests/StarterCinema.spec.luau checks each):
-- * the Grand Entrance's opening (cells 26 to 37 of the front row): guests
--   walk in and out there (Build.doors), and the spawn camera, 12 studs
--   behind the owner over the pavement, sees in under its canopy;
-- * the owner's spawn (cells 31 to 33, 2 to 4) and the middle aisle;
-- * both lines, all 24 spots: from the booths toward the street and folded
--   outward (cells 18 to 26 and 37 to 45, rows 1 to 10);
-- * the way past the booths to the seats, 12 cells wide (row 16);
-- * the projector stands to the side (cells 40 and 41, rows 17 and 18), out
--   of the picture from the spawn, and still lights it (FilmReel.aim);
-- * room beside and in front of the seats for the next 12 (the first screen
--   shows to 24);
-- * an exit in each side of the lobby (cells 16 and 47, rows 1 to 4, its
--   opening rows 2 and 3), by the street and clear of both lines: a second
--   screen needs two tiles side by side (a screen is wider than a tile), and
--   the tiles beside the lobby make that room, so guests walk into it at
--   once, with no wall to swap first (D-065, docs/31).
local starter: { StarterItem } = {
	{ itemId = "ticket_booth", x = 23, z = 11, rotation = 0 }, -- both face the street
	{ itemId = "snack_bar", x = 37, z = 11, rotation = 0 },
	{ itemId = "screen", x = 22, z = 30, rotation = 0 }, -- picture faces the seats
	{ itemId = "seat_row", x = 28, z = 20, rotation = 2 }, -- seats face the screen (+Z)
	{ itemId = "seat_row", x = 28, z = 23, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 26, rotation = 2 },
	{ itemId = "projector", x = 40, z = 17, rotation = 2 }, -- faces the screen, beside the seats
	-- The front: the Grand Entrance in the middle, glass to each side of it.
	{ itemId = "marquee_front", x = 24, z = 0, rotation = 0 },
	{ itemId = "glass_wall", x = 16, z = 0, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "glass_wall", x = 20, z = 0, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "glass_wall", x = 40, z = 0, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "glass_wall", x = 44, z = 0, rotation = 0, color = "cream", tall = 14 },
	-- Floors: warm sand tiles in the lobby (rows 0 to 15), the carpet's own red
	-- under the seats.
	{ itemId = "floor_tiles_big", x = 16, z = 0, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 24, z = 0, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 32, z = 0, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 40, z = 0, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 16, z = 8, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 24, z = 8, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 32, z = 8, rotation = 0, color = "sand" },
	{ itemId = "floor_tiles_big", x = 40, z = 8, rotation = 0, color = "sand" },
	{ itemId = "carpet_big", x = 16, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 24, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 32, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 40, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 16, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 24, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 32, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 40, z = 24, rotation = 0 },
	-- The lobby's sides, cream with posters (turned to face in), each with an
	-- exit to the land beside it (D-065).
	{ itemId = "door_exit", x = 16, z = 1, rotation = 3, color = "cream", tall = 14 },
	{ itemId = "wall_poster", x = 16, z = 5, rotation = 3, color = "cream", tall = 14 },
	{ itemId = "wall_poster", x = 16, z = 9, rotation = 3, color = "cream", tall = 14 },
	{ itemId = "wall_short", x = 16, z = 13, rotation = 3, color = "cream", tall = 14 },
	{ itemId = "pillar", x = 16, z = 15, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "door_exit", x = 47, z = 1, rotation = 1, color = "cream", tall = 14 },
	{ itemId = "wall_poster", x = 47, z = 5, rotation = 1, color = "cream", tall = 14 },
	{ itemId = "wall_poster", x = 47, z = 9, rotation = 1, color = "cream", tall = 14 },
	{ itemId = "wall_short", x = 47, z = 13, rotation = 1, color = "cream", tall = 14 },
	{ itemId = "pillar", x = 47, z = 15, rotation = 0, color = "cream", tall = 14 },
	-- Behind the booths: a wall between the lobby and the seats, wine over wood,
	-- open in the middle between two pillars.
	{ itemId = "wall_panel", x = 17, z = 16, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall_panel", x = 21, z = 16, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "pillar", x = 25, z = 16, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "pillar", x = 38, z = 16, rotation = 0, color = "cream", tall = 14 },
	{ itemId = "wall_panel", x = 39, z = 16, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall_panel", x = 43, z = 16, rotation = 0, color = "wine", tall = 14 },
	-- The auditorium's sides: wine walls, posters and film strips in turn.
	{ itemId = "wall_poster", x = 16, z = 16, rotation = 3, color = "wine", tall = 14 },
	{ itemId = "wall_film", x = 16, z = 20, rotation = 3, color = "wine", tall = 14 },
	{ itemId = "wall_poster", x = 16, z = 24, rotation = 3, color = "wine", tall = 14 },
	{ itemId = "wall_film", x = 16, z = 28, rotation = 3, color = "wine", tall = 14 },
	{ itemId = "wall_poster", x = 47, z = 16, rotation = 1, color = "wine", tall = 14 },
	{ itemId = "wall_film", x = 47, z = 20, rotation = 1, color = "wine", tall = 14 },
	{ itemId = "wall_poster", x = 47, z = 24, rotation = 1, color = "wine", tall = 14 },
	{ itemId = "wall_film", x = 47, z = 28, rotation = 1, color = "wine", tall = 14 },
	-- Behind the screen, as tall as its picture: no way to see out under it.
	{ itemId = "wall", x = 17, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 21, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 25, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 29, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall_short", x = 33, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 35, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 39, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 43, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "speaker", x = 19, z = 30, rotation = 0 },
	{ itemId = "speaker", x = 43, z = 30, rotation = 0 },
	-- The lobby's lights, signs and plants: 130 appeal (D-082). The road to
	-- the first cinema star starts from that sum, so a swap here keeps it
	-- (tests/Appeal.spec.luau).
	{ itemId = "wall_sconce", x = 17, z = 8, rotation = 3 },
	{ itemId = "wall_sconce", x = 17, z = 13, rotation = 3 },
	{ itemId = "wall_sconce", x = 46, z = 8, rotation = 1 },
	{ itemId = "wall_sconce", x = 46, z = 13, rotation = 1 },
	{ itemId = "now_showing", x = 19, z = 14, rotation = 0 },
	{ itemId = "now_showing", x = 43, z = 14, rotation = 0 },
	{ itemId = "lamp", x = 18, z = 15, rotation = 0 },
	{ itemId = "lamp", x = 45, z = 15, rotation = 0 },
	{ itemId = "plant", x = 26, z = 15, rotation = 0 },
	{ itemId = "plant", x = 37, z = 15, rotation = 0 },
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
		wall_film = "follow",
		wall_poster = "follow",
		window_wall = "follow",
		glass_wall = "follow",
		rope_barrier = "follow",
		railing_glass = "follow",
		railing_brass = "follow",
		queue_belt = "follow",
		hedge = "follow",
		string_lights = "follow",
		pillar = "copy",
		column_round = "copy",
		window_slim = "follow",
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
		recliner_row = "copy",
		cinema_bed = "copy",
		beanbag = "copy",
		bench_row = "copy",
		gamer_chair = "copy",
		speaker = "copy",
		runner_red = "copy", -- a strip of red carpet, end to end
		aisle_lights = "copy",
		plant = "copy",
		palm = "copy",
		poster = "copy",
		bin = "copy",
		lamp = "copy",
		marquee_post = "copy",
		spotlight = "copy",
		wall_sconce = "copy",
		exit_sign = "copy",
		sign_tickets = "copy",
		sign_snacks = "copy",
		wall_poster_small = "copy",
		topiary = "copy",
		clapperboard = "copy",
		star_trophy = "copy",
		arcade = "copy",
		popcorn_cart = "copy",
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
		wall_film = { "wall_short", "pillar" },
		wall_poster = { "wall_short", "pillar" },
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
		floor_stone = { big = "floor_stone_big", small = "floor_stone" },
		floor_stone_big = { big = "floor_stone_big", small = "floor_stone" },
		floor_grass = { big = "floor_grass_big", small = "floor_grass" },
		floor_grass_big = { big = "floor_grass_big", small = "floor_grass" },
	},
	-- Wall pieces of one size that swap in place for one another: aim a
	-- Doorway at a Wall and it takes the wall's place. (Styles of one item
	-- swap the same way without being listed here: `styleOf`, D-043.)
	swap = {
		wall = true,
		wall_half = true,
		wall_panel = true,
		wall_film = true,
		wall_poster = true,
		window_wall = true,
		glass_wall = true,
		doorway = true,
		door_exit = true,
		-- 2 cells wide: a Slim Window into a Short Wall (D-043).
		wall_short = true,
		window_slim = true,
		-- 6 cells wide: one wide doorway for another (D-043).
		doorway_wide = true,
		curtain_doorway = true,
		door_sliding = true,
		door_arch = true,
		door_vip = true,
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
	HoldsUp = "HoldsUp", -- D-053: a wall piece stands on top of it: selling, moving or swapping it would leave that in the air
	NotOnWall = "NotOnWall", -- D-053: on top, it needs a wall piece under all of it, as tall as it sits high
	TooTall = "TooTall", -- D-053: on top of that wall, the piece would poke through the top of its floor
	NeedsPass = "NeedsPass", -- D-059: that paint finish comes with a gamepass (Star Paint) the player lacks
	NeedsGoal = "NeedsGoal", -- D-093: an award the player has not won yet (its goal is not done)
}

table.freeze(settings.clearMarkers)
-- How tall the room on `level` is under the floor over it: up to the
-- slab's underside (15 studs since D-049), or in the basement up to the
-- ground's underside. A wall that reaches the ceiling (`toCeiling`) is
-- drawn this tall where a floor is over it (docs/16-FLOORS.md, slice F3).
local function roomHeight(level: number): number
	local ceiling = if level < 0 then settings.groundThickness else settings.slabThickness
	return settings.levelHeight - ceiling
end

-- How tall a wall that reaches the ceiling is drawn where BuildGrid.wallReach
-- says (D-049): up to the floor over it ("room"), all the way up to the
-- wall on top of it ("level"), or as tall as it stands (nil: `tall`, the
-- height the player picked, or its own height when that is nil too). A
-- piece on top of another wall (`lift`, D-053) fills from there up to the
-- floor over it, or the top of its floor. Never shorter than `shortest`
-- (the piece's `tallMin`: the least its model draws right).
local function wallHeight(
	level: number,
	reach: string?,
	lift: number?,
	tall: number?,
	shortest: number?
): number?
	local up = lift or 0
	local height = tall
	if reach == "room" then
		height = roomHeight(level) - up
	elseif reach == "level" or up > 0 then
		height = settings.levelHeight - up
	end
	return if height ~= nil and shortest ~= nil then math.max(height, shortest) else height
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

-- Items taken out of the catalog, by id, with what each cost (its first
-- price): a save that still holds one gets that back as it loads (D-076).
-- Never delete an item or change its id without moving it here: the test
-- "every item id shipped so far still has a price" (UpdateRefund.spec)
-- fails until you do. None so far.
local retiredPrices: { [string]: number } = {}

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
	wallHeight = wallHeight,
	retiredPrices = table.freeze(retiredPrices),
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
