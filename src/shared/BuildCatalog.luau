--!strict
-- BuildCatalog: everything a player can place in build mode, and the starter
-- cinema every new player gets (Decisions D-016, D-017, D-022, D-027). Prices
-- and limits live here and nowhere else: the server charges from this table
-- and the UI shows it (BuildGrid.priceFor gives the price of the next one).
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
	icon: string, -- picture for the catalog card ("rbxassetid://..."), "" until the art exists
}

export type StarterItem = {
	itemId: string,
	x: number, -- cell of the item's corner with the lowest x and z, after rotation
	z: number,
	rotation: number,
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
}

-- Tabs in build mode, in order (docs/05-UI.md).
local categories: { string } = { "Counters", "Seating", "Screens", "Walls", "Floors", "Decor" }

local function item(def: {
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
}): ItemDef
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
		icon = "",
	}
end

-- Display order inside each tab follows this list. Prices come from the
-- economy plan (docs/ECONOMY.md, D-022): seats a flat $50 each, screens
-- $2,500 / $12,000 / $40,000 for the 2nd / 3rd / 4th, each needing more land.
-- Decor prices are a first guess. Tune them in playtests, then here.
local items: { ItemDef } = {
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
	}),
	item({ id = "wall", name = "Wall", category = "Walls", price = 15, width = 4, depth = 1, height = 10 }),
	item({
		id = "doorway",
		name = "Doorway",
		category = "Walls",
		price = 30,
		width = 4,
		depth = 1,
		height = 10,
		walkway = 2, -- the opening between its two posts (BuildItems)
	}),
	item({
		id = "window_wall",
		name = "Window Wall",
		category = "Walls",
		price = 25,
		width = 4,
		depth = 1,
		height = 10,
	}),
	item({
		id = "carpet_red",
		name = "Red Carpet",
		category = "Floors",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
	item({
		id = "carpet_blue",
		name = "Blue Carpet",
		category = "Floors",
		price = 5,
		width = 2,
		depth = 2,
		height = 0.1,
		floor = true,
	}),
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
}

local byId: { [string]: ItemDef } = {}
for _, def in items do
	byId[def.id] = def
end

-- The starter cinema: every new player gets this, then rearranges it freely.
-- It sits on the 2 x 2 start tiles (cells 16 to 47 across, 0 to 31 deep on
-- the 64 x 64 cell plot), with guests entering at the left and leaving at
-- the right. Counters where the old greybox had them; 12 seats (D-022).
local starter: { StarterItem } = {
	{ itemId = "ticket_booth", x = 23, z = 5, rotation = 2 }, -- customers on the +Z side
	{ itemId = "snack_bar", x = 37, z = 5, rotation = 2 },
	{ itemId = "screen", x = 22, z = 30, rotation = 0 }, -- picture faces the seats
	{ itemId = "seat_row", x = 28, z = 20, rotation = 2 }, -- seats face the screen (+Z)
	{ itemId = "seat_row", x = 28, z = 23, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 26, rotation = 2 },
	{ itemId = "plant", x = 18, z = 2, rotation = 0 },
	{ itemId = "plant", x = 45, z = 2, rotation = 0 },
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
}

table.freeze(settings.clearMarkers)
local BuildCatalog = {
	settings = table.freeze(settings),
	categories = table.freeze(categories),
	items = items,
	byId = byId,
	starter = starter,
	Reasons = table.freeze(Reasons),
}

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
for _, entry in starter do
	table.freeze(entry)
end
table.freeze(starter)

return table.freeze(BuildCatalog)
