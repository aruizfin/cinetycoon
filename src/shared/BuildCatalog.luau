--!strict
-- BuildCatalog: everything a player can place in build mode, the paint they
-- can put on it, and the starter cinema every new player gets (Decisions
-- D-016, D-017, D-022, D-027, D-030). Prices and limits live here and nowhere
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

-- Tabs in build mode, in order (docs/05-UI.md).
local categories: { string } = { "Counters", "Seating", "Screens", "Walls", "Floors", "Decor" }

local function item(
	def: {
		id: string,
		name: string,
		category: string,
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
	}
): ItemDef
	local required = def.required == true
	return {
		id = def.id,
		name = def.name,
		category = def.category,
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
		icon = "",
	}
end

-- Display order inside each tab follows this list. Prices come from the
-- economy plan (docs/ECONOMY.md, D-022): seats a flat $50 a seat, screens
-- $2,500 / $12,000 / $40,000 for the 2nd / 3rd / 4th, each needing more land.
-- Every seat brings guests the same way, whatever it looks like (D-030:
-- comfort seats that pay more are [Release]). Wall, floor and decor prices
-- are a first guess: tune them in playtests, then here. The full list and
-- why: docs/09-BUILD-CATALOG.md; the art contract: docs/06-BUILD-ITEMS.md.
local items: { ItemDef } = {
	-- COUNTERS: exactly one of each (D-027).
	item({
		id = "ticket_booth",
		name = "Ticket Booth",
		category = "Counters",
		price = 0,
		width = 4,
		depth = 2,
		height = 7,
		maxCount = 1,
		required = true,
		counterTag = "TicketCounter",
		lane = { width = 2, length = 10 },
	}),
	item({
		id = "snack_bar",
		name = "Snack Bar",
		category = "Counters",
		price = 0,
		width = 4,
		depth = 2,
		height = 7,
		maxCount = 1,
		required = true,
		counterTag = "SnackCounter",
		lane = { width = 2, length = 10 },
	}),
	-- SEATING: $50 a seat. A seat point is where a guest's hips go, facing
	-- the item's front (-Z); guests walk up behind it (Build.SEAT_APPROACH_STUDS).
	item({
		id = "seat",
		name = "Seat",
		category = "Seating",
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
		id = "loveseat",
		name = "Love Seat",
		category = "Seating",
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
		price = 50, -- takes more room than a seat: a look, not a better seat (D-030)
		width = 2,
		depth = 3,
		height = 4,
		seats = { { x = 0, z = 1 } }, -- the footrest is in front, so the guest sits back
	}),
	item({
		id = "beanbag",
		name = "Beanbag",
		category = "Seating",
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
		price = 150, -- a first guess, like the decor prices
		width = 2,
		depth = 2,
		height = 11,
		maxCount = 4, -- one per screen
	}),
	-- WALLS: 10 studs tall unless it says otherwise. Guests walk round them,
	-- and through a doorway's opening (`walkway`). Under a floor, the full
	-- height ones (`toCeiling`) are drawn up to it (docs/16-FLOORS.md, F3).
	item({
		id = "wall",
		name = "Wall",
		category = "Walls",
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
		price = 10,
		width = 4,
		depth = 1,
		height = 4, -- you see over it; guests still walk round it
	}),
	item({
		id = "pillar",
		name = "Pillar",
		category = "Walls",
		price = 10,
		width = 1,
		depth = 1,
		height = 10,
		toCeiling = true,
	}),
	item({
		id = "doorway",
		name = "Doorway",
		category = "Walls",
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
		price = 50,
		width = 6,
		depth = 1,
		height = 10,
		walkway = 4, -- the curtains hang beside the opening, never in it
		toCeiling = true,
	}),
	item({
		id = "window_wall",
		name = "Window Wall",
		category = "Walls",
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
		price = 20,
		width = 4,
		depth = 1,
		height = 3,
	}),
	-- Up to the next floor (docs/16-FLOORS.md): 6 studs wide, 16 long, up
	-- the 16 studs of one floor, from its back end to its front end. A
	-- landing at each end is kept clear, and the floor above is open over it.
	item({
		id = "stairs",
		name = "Stairs",
		category = "Walls",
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
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_wood",
		name = "Wood Floor",
		category = "Floors",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_tiles",
		name = "Tile Floor",
		category = "Floors",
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
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_wood_big",
		name = "Big Wood Floor",
		category = "Floors",
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "floor_tiles_big",
		name = "Big Tile Floor",
		category = "Floors",
		price = 80,
		width = 8,
		depth = 8,
		height = 0.1,
		floor = true,
	}),
	-- DECOR
	item({ id = "plant", name = "Plant", category = "Decor", price = 20, width = 1, depth = 1, height = 4 }),
	item({
		id = "poster",
		name = "Film Poster",
		category = "Decor",
		price = 25,
		width = 1,
		depth = 1,
		height = 5,
	}),
	item({ id = "bin", name = "Bin", category = "Decor", price = 10, width = 1, depth = 1, height = 2 }),
	item({ id = "lamp", name = "Lamp", category = "Decor", price = 35, width = 1, depth = 1, height = 8 }),
	item({
		id = "now_showing",
		name = "Now Showing",
		category = "Decor",
		price = 60,
		width = 2,
		depth = 1,
		height = 6,
	}),
	item({
		id = "giant_popcorn",
		name = "Giant Popcorn",
		category = "Decor",
		price = 75,
		width = 2,
		depth = 2,
		height = 6,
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
		window_wall = "follow",
		glass_wall = "follow",
		rope_barrier = "follow",
		pillar = "copy",
		seat = "copy",
		seat_pair = "copy",
		seat_row = "copy",
		seat_row_6 = "copy",
		loveseat = "copy",
		sofa = "copy",
		recliner = "copy",
		beanbag = "copy",
		plant = "copy",
		poster = "copy",
		bin = "copy",
		lamp = "copy",
		now_showing = "copy",
		giant_popcorn = "copy",
	},
	-- What closes the end of a wall line where the piece no longer fits,
	-- biggest first, so a drawn room has no holes at its corners.
	lineFill = {
		wall = { "wall_short", "pillar" },
		wall_short = { "pillar" },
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
	},
	-- Wall pieces of one size that swap in place for one another: aim a
	-- Doorway at a Wall and it takes the wall's place.
	swap = {
		wall = true,
		wall_half = true,
		window_wall = true,
		glass_wall = true,
		doorway = true,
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

local BuildCatalog = {
	settings = table.freeze(settings),
	categories = table.freeze(categories),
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

table.freeze(settings.floorPrices)
for _, def in items do
	if def.lane then
		table.freeze(def.lane)
	end
	if def.prices then
		table.freeze(def.prices)
	end
	if def.landNeeded then
		table.freeze(def.landNeeded)
	end
	if def.seats then
		for _, seat in def.seats do
			table.freeze(seat)
		end
		table.freeze(def.seats)
	end
	table.freeze(def)
end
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
