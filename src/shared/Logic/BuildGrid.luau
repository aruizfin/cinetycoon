--!strict
-- Pure rules for build mode (Decisions D-016, D-017, D-022, D-027). The server uses these
-- to decide; the client uses the SAME functions to tint the preview, so the
-- preview is right almost every time. Unit tested in tests/BuildGrid.spec.
--
-- The plot is a grid of square cells. Cell (x, z): x = 0 is the -X edge,
-- z = 0 is the front edge (-Z, the street). A placement stores the cell of
-- its corner with the lowest x and z AFTER rotation, plus the rotation
-- (0 to 3 quarter turns, the same turn as CFrame.Angles(0, rotation * pi/2, 0)).
--
-- An item covers width x depth cells (swapped at rotation 1 and 3). Counters
-- also keep a LANE of cells clear in front of them for their line. Floor
-- tiles sit under everything: they only collide with other floor tiles.
--
-- Positions in studs are LOCAL to the plot: (0, 0) is the plot's centre.
--
-- Floors (docs/16-FLOORS.md, D-037): a placement can stand on a level
-- above the ground or in the basement under it (`level`, nil or 0 = the
-- ground, -1 = the basement). Each level is the same grid; another level's
-- land is the floor tiles bought there (`Upper`). Stairs stand on one level
-- and arrive on the next one up: the floor above them is open (a
-- stairwell; the ground itself over basement stairs) and a landing at each
-- end is kept clear. Occupancy maps hold every level, by `cellIndex` with
-- the level.
--
-- The building pass (D-049, docs/22-BUILDING-PASS.md): upstairs, a wall
-- piece or pillar stands on any square unlocked there, laid or not, so a
-- wall goes right on top of the one below (`floats`); so do lights and
-- decor. Those can also be raised and lowered (`lift`, whole studs). One
-- raised high enough to walk under (`HEAD_ROOM`) is OVERHEAD: guests walk
-- under it, things short enough stand under it, and only one overhead
-- thing goes on a square (`Occupancy.overhead`).
--
-- Wall heights (D-053, docs/23-WALL-HEIGHTS.md): a wall piece stands as
-- tall as the player picks (`tall`, whole studs, up to the top of its
-- floor), and one can stand ON TOP of another on the same floor (`lift` =
-- the top of the wall under it), filling the room up to the floor above.
-- That one is overhead too: one to a square, on walls as tall as its lift
-- all along. A wall with something on top of it or hung over it keeps its
-- own height; one with nothing over it still grows to meet a floor or a
-- wall above (`wallReach`).

local BuildGrid = {}

-- Studs between the last guest of a line fold and the end of its lane: half
-- a guest and some air (BuildGrid.lineSpots).
local LINE_END_ROOM = 1.75

export type Params = {
	cols: number, -- cells across the plot (X)
	rows: number, -- cells front to back (Z)
	cellsPerTile: number, -- cells along one side of a land tile
	cellSize: number, -- studs per cell
}

-- The parts of a catalog item these rules need (BuildCatalog.ItemDef has them).
export type ItemShape = {
	width: number,
	depth: number,
	price: number,
	prices: { number }?, -- price of the 1st, 2nd, 3rd... in one cinema; nil = `price`
	landNeeded: { number }?, -- land tiles owned before the 1st, 2nd, 3rd... fits
	maxCount: number?,
	required: boolean?, -- every cinema keeps at least one: the last one cannot be sold
	floor: boolean,
	lane: { width: number, length: number }?,
	walkway: number?, -- cells across the middle that guests walk through (a doorway)
	seats: { { x: number, z: number } }?,
	audience: number?, -- seats this item shows a film to (a screen)
	paintable: boolean?, -- takes paint (D-030)
	stairs: boolean?, -- climbs from its back (low) end to its front (high) end, onto the level above
	styleOf: string?, -- comes in styles (D-043): the plain one's id (on it too); styles share one count (`kindOf`)
	toCeiling: boolean?, -- a wall, doorway, window or pillar: holds up a floor laid over it (D-044)
	height: number, -- studs: how high it reaches over its floor (BuildCatalog's; a test's shape may leave it out: all the way up)
	bottom: number?, -- studs from its floor to its lowest part, unraised: a sign hangs on a wall (D-049); nil = 0
	liftMin: number?, -- how far it goes down and up, in whole studs (D-049); nil = it can't be raised
	liftMax: number?,
	tallMin: number?, -- a wall piece's shortest height, in whole studs (D-053); nil = its height is fixed
	tallMax: number?, -- and its tallest: the top of its floor
	stackable: boolean?, -- goes on top of another wall piece (D-053): walls, windows, pillars, not doorways
	holdsTop: boolean?, -- a stackable piece can stand on top of it (D-053): wall pieces and the Half Wall
}

export type Catalog = { [string]: ItemShape }

export type Placement = {
	placedId: number,
	itemId: string,
	x: number,
	z: number,
	rotation: number,
	color: string?, -- paint (D-030, BuildPaint): a colour id, nil = the item's own
	finish: string?, -- a finish id, nil = the item's own
	level: number?, -- the floor it stands on: nil or 0 = the ground, 1 = Floor 2, -1 = the basement (docs/16-FLOORS.md)
	lift: number?, -- studs it is raised (below 0: lowered) from where it stands (D-049); nil = 0
	tall: number?, -- how tall a wall piece stands, whole studs (D-053); nil = its own height
	-- Came with the starter cinema (D-056): sells for $0 and is worth nothing
	-- in a swap, so a free cinema can't be sold for cash. Nil = bought. Kept
	-- through a move, a turn, paint, a height change and undo; never on a copy.
	gift: boolean?,
}

-- One piece of the starter cinema (BuildCatalog.starter): where it stands,
-- and the paint and height it comes in.
export type StarterEntry = {
	itemId: string,
	x: number,
	z: number,
	rotation: number,
	color: string?,
	finish: string?,
	tall: number?,
}

-- Cleans a saved item's paint (Build passes BuildPaint.clean with the
-- palette): the colour and finish to keep, nil for the item's own look.
export type PaintCleaner = (color: unknown, finish: unknown) -> (string?, string?)

export type Rect = { x0: number, z0: number, x1: number, z1: number } -- cells [x0, x1) x [z0, z1)

export type Occupancy = {
	items: { [number]: number }, -- cell index (with its level) -> placedId
	lanes: { [number]: number },
	floors: { [number]: number },
	wells: { [number]: number }, -- open over a stair: nothing is built there (docs/16-FLOORS.md)
	landings: { [number]: number }, -- kept clear at each end of a stair
	walls: { [number]: number }, -- under a piece that reaches the ceiling (`toCeiling`): a wall above meets it (D-049)
	overhead: { [number]: number }, -- under a raised item guests walk under (D-049): one per square
	tops: { [number]: number }, -- placedId -> studs its top reaches over its floor (items, not overhead ones)
	lows: { [number]: number }, -- placedId -> studs its lowest part is over its floor (overhead items)
	free: { [number]: boolean }, -- placedIds of items that need no floor under them (BuildGrid.floats)
	placed: { [number]: Placement }, -- placedId -> the placement, for every item but floor tiles (D-053)
}

-- The levels other than the ground (docs/16-FLOORS.md).
export type Upper = {
	land: { [string]: boolean }, -- floor tiles bought: "col,row,level"
	top: number, -- the highest level anything may stand on (0: the ground only)
	bottom: number?, -- the lowest (nil or 0: no basement, -1: the basement)
	-- The floor laid on the levels above the ground (D-044): cell index
	-- (with its level) -> true (BuildGrid.laidCells of FloorAreas). Nil:
	-- every tile bought up there is laid in full (D-037, and tests).
	laid: { [number]: boolean }?,
}

-- An area of floor laid upstairs (the same shape as FloorAreas.Area; only
-- its level and rectangles matter here).
export type LaidArea = { level: number, rects: { Rect }, color: string?, finish: string? }

export type Context = {
	owned: { [string]: boolean }, -- land tile keys "col,row" (LandGrid.Owned)
	occupancy: Occupancy,
	reserved: { [number]: boolean }, -- cell index -> true: kept clear (guest entrance and exit)
	upper: Upper?, -- nil: the ground only
	level: number?, -- the level drags build on (nil = the ground)
}

export type Point = { x: number, z: number }
export type SeatSpot = { x: number, z: number, rotation: number }
-- A stair as guests walk it (the same shape as GuestPath.Stair).
export type GuestStair = { level: number, low: Point, high: Point, length: number }

-- Plot size in cells from the land settings.
function BuildGrid.paramsFor(landCols: number, landRows: number, tileSize: number, cellSize: number): Params
	local cellsPerTile = tileSize // cellSize
	return {
		cols = landCols * cellsPerTile,
		rows = landRows * cellsPerTile,
		cellsPerTile = cellsPerTile,
		cellSize = cellSize,
	}
end

local function isWhole(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) < 1e6
end

function BuildGrid.isRotation(value: any): boolean
	return value == 0 or value == 1 or value == 2 or value == 3
end

-- Footprint size in cells after rotation.
function BuildGrid.size(item: ItemShape, rotation: number): (number, number)
	if rotation % 2 == 1 then
		return item.depth, item.width
	end
	return item.width, item.depth
end

-- Turns a local offset (x, z) by `rotation` quarter turns, the same way
-- CFrame.Angles(0, rotation * pi / 2, 0) does.
function BuildGrid.rotate(x: number, z: number, rotation: number): (number, number)
	if rotation == 1 then
		return z, -x
	elseif rotation == 2 then
		return -x, -z
	elseif rotation == 3 then
		return -z, x
	end
	return x, z
end

function BuildGrid.footprint(item: ItemShape, placement: Placement): Rect
	local w, d = BuildGrid.size(item, placement.rotation)
	return { x0 = placement.x, z0 = placement.z, x1 = placement.x + w, z1 = placement.z + d }
end

-- The item's centre in cells (can be a half cell).
function BuildGrid.centreCells(item: ItemShape, placement: Placement): (number, number)
	local w, d = BuildGrid.size(item, placement.rotation)
	return placement.x + w / 2, placement.z + d / 2
end

-- The item's centre in plot-local studs.
function BuildGrid.centreStuds(params: Params, item: ItemShape, placement: Placement): (number, number)
	local cx, cz = BuildGrid.centreCells(item, placement)
	return (cx - params.cols / 2) * params.cellSize, (cz - params.rows / 2) * params.cellSize
end

-- Cells kept clear in front of a counter, or nil.
function BuildGrid.laneRect(item: ItemShape, placement: Placement): Rect?
	local lane = item.lane
	if lane == nil then
		return nil
	end
	local cx, cz = BuildGrid.centreCells(item, placement)
	-- At rotation 0 the lane runs from the front edge (-Z) outward.
	local ax, az = BuildGrid.rotate(-lane.width / 2, -item.depth / 2 - lane.length, placement.rotation)
	local bx, bz = BuildGrid.rotate(lane.width / 2, -item.depth / 2, placement.rotation)
	return {
		x0 = math.floor(cx + math.min(ax, bx) + 0.5),
		z0 = math.floor(cz + math.min(az, bz) + 0.5),
		x1 = math.floor(cx + math.max(ax, bx) + 0.5),
		z1 = math.floor(cz + math.max(az, bz) + 0.5),
	}
end

-- Cells guests can walk through inside an item (a doorway's opening): the
-- middle `walkway` cells of its width, through its whole depth. Or nil.
function BuildGrid.walkwayRect(item: ItemShape, placement: Placement): Rect?
	local walkway = item.walkway
	if walkway == nil then
		return nil
	end
	local cx, cz = BuildGrid.centreCells(item, placement)
	local ax, az = BuildGrid.rotate(-walkway / 2, -item.depth / 2, placement.rotation)
	local bx, bz = BuildGrid.rotate(walkway / 2, item.depth / 2, placement.rotation)
	return {
		x0 = math.floor(cx + math.min(ax, bx) + 0.5),
		z0 = math.floor(cz + math.min(az, bz) + 0.5),
		x1 = math.floor(cx + math.max(ax, bx) + 0.5),
		z1 = math.floor(cz + math.max(az, bz) + 0.5),
	}
end

-- Every doorway's opening in the layout, so guests can walk through its
-- middle (GuestPath): on `level` only (a level's own walk grid), or on
-- every level when it is nil.
function BuildGrid.walkways(catalog: Catalog, layout: { Placement }, level: number?): { Rect }
	local rects: { Rect } = {}
	for _, placement in layout do
		local item = catalog[placement.itemId]
		local onLevel = level == nil or BuildGrid.levelOf(placement) == level
		local rect = if item and onLevel then BuildGrid.walkwayRect(item, placement) else nil
		if rect then
			table.insert(rects, rect)
		end
	end
	return rects
end

-- A cell's index in occupancy maps; on a level above the ground, past every
-- cell of the levels below it (negative in the basement).
function BuildGrid.cellIndex(params: Params, x: number, z: number, level: number?): number
	return ((level or 0) * params.rows + z) * params.cols + x
end

-- The level a placement stands on (0 = the ground).
function BuildGrid.levelOf(placement: Placement): number
	return placement.level or 0
end

-- The key of a floor tile bought on `level` over land tile (col, row).
function BuildGrid.upperKey(col: number, row: number, level: number): string
	return `{col},{row},{level}`
end

-- FREE HEIGHT (D-049, docs/22-BUILDING-PASS.md) ---------------------------------

-- Studs from a floor to the lowest part of something guests walk under:
-- over every guest (avatars are 5 to 6 studs, the Pellicano a little more).
BuildGrid.HEAD_ROOM = 7

-- Studs a placement is raised (below 0: lowered) from where it stands.
function BuildGrid.liftOf(placement: Placement): number
	return placement.lift or 0
end

-- Can `item` be raised and lowered? The lights and decor can (D-049).
function BuildGrid.canLift(item: ItemShape): boolean
	return item.liftMin ~= nil and item.liftMax ~= nil
end

-- Is `lift` a height `item` may stand at? Nil or 0 for anything; else a
-- whole number of studs in its range. A wall piece that goes on top of
-- another (D-053) sits from 1 stud up, with room for itself under the top
-- of its floor; `check` says whether a wall that tall is under it.
function BuildGrid.isLift(item: ItemShape, lift: any): boolean
	if lift == nil or lift == 0 then
		return true
	end
	if item.stackable then
		local shortest, top = item.tallMin, item.tallMax
		return shortest ~= nil and top ~= nil and isWhole(lift) and lift >= 1 and lift + shortest <= top
	end
	local low, high = item.liftMin, item.liftMax
	return low ~= nil and high ~= nil and isWhole(lift) and lift >= low and lift <= high
end

-- WALL HEIGHTS (D-053, docs/23-WALL-HEIGHTS.md) -----------------------------

-- Can `item` be made taller and shorter? The wall pieces can (D-053).
function BuildGrid.canTall(item: ItemShape): boolean
	return item.tallMin ~= nil and item.tallMax ~= nil
end

-- How tall a wall piece stands when nothing over it makes it grow: the
-- height the player picked, else its own.
function BuildGrid.tallOf(item: ItemShape, placement: Placement): number
	return placement.tall or item.height
end

-- Is it a wall piece standing on top of another (D-053)?
function BuildGrid.isOnTop(item: ItemShape, placement: Placement): boolean
	return item.toCeiling == true and BuildGrid.liftOf(placement) > 0
end

-- Is `tall` a height `item` may stand at? Nil for anything; else whole
-- studs in its range. A piece on top of another (`lift`) fills up to the
-- floor above: it takes no height of its own.
function BuildGrid.isTall(item: ItemShape, tall: any, lift: any): boolean
	if tall == nil then
		return true
	end
	if lift ~= nil and lift ~= 0 then
		return false
	end
	local shortest, top = item.tallMin, item.tallMax
	return shortest ~= nil and top ~= nil and isWhole(tall) and tall >= shortest and tall <= top
end

-- The studs over its floor a placement fills: from its lowest part to its
-- top (math.huge for stairs, an item of unknown height, or a wall piece on
-- top of another: that fills up to the floor above). A wall piece standing
-- on the floor reaches as high as it stands (`tallOf`, D-053): it grows to
-- a ceiling only with nothing over it (`wallReach`).
function BuildGrid.spanOf(item: ItemShape, placement: Placement): (number, number)
	local lift = BuildGrid.liftOf(placement)
	local low = (item.bottom or 0) + lift
	local height: number? = item.height
	if item.stairs or height == nil or BuildGrid.isOnTop(item, placement) then
		return low, math.huge
	end
	if item.toCeiling then
		return low, BuildGrid.tallOf(item, placement)
	end
	return low, height + lift
end

-- Is the placement up off the floor, over what stands there? Raised high
-- enough for guests to walk under it (lights and decor), or a wall piece
-- on top of another (D-053).
function BuildGrid.isOverhead(item: ItemShape, placement: Placement): boolean
	if BuildGrid.isOnTop(item, placement) then
		return true
	end
	if not BuildGrid.canLift(item) then
		return false
	end
	local low = BuildGrid.spanOf(item, placement)
	return low >= BuildGrid.HEAD_ROOM
end

-- Does `item` stand upstairs where a floor tile is unlocked but no floor is
-- laid (D-049)? A wall piece or pillar does (it stands on the one below, so
-- walls stack floor after floor), and so do the lights and decor (they may
-- float). Seats, screens, stairs, carpets and the rest need the floor.
function BuildGrid.floats(item: ItemShape): boolean
	return item.toCeiling == true or BuildGrid.canLift(item)
end

local function isInside(params: Params, rect: Rect): boolean
	return rect.x0 >= 0 and rect.z0 >= 0 and rect.x1 <= params.cols and rect.z1 <= params.rows
end

-- The land tile (col, row) a cell is on, 1-based like LandGrid.
function BuildGrid.tileOf(params: Params, x: number, z: number): (number, number)
	return x // params.cellsPerTile + 1, z // params.cellsPerTile + 1
end

local function isOnOwnedLand(params: Params, owned: { [string]: boolean }, rect: Rect): boolean
	local col0, row0 = BuildGrid.tileOf(params, rect.x0, rect.z0)
	local col1, row1 = BuildGrid.tileOf(params, rect.x1 - 1, rect.z1 - 1)
	for row = row0, row1 do
		for col = col0, col1 do
			if not owned[`{col},{row}`] then
				return false
			end
		end
	end
	return true
end

-- Is cell (x, z) of `level` (not the ground) floor to stand on? In the
-- basement, where its tile is dug. Above the ground, where a floor is laid
-- (D-044: a bought tile is only unlocked); with no `laid` (D-037, tests),
-- wherever its tile is bought.
function BuildGrid.isFloorCell(params: Params, upper: Upper?, x: number, z: number, level: number): boolean
	if upper == nil then
		return false
	end
	local laid = upper.laid
	if level > 0 and laid then
		return laid[BuildGrid.cellIndex(params, x, z, level)] == true
	end
	local col, row = BuildGrid.tileOf(params, x, z)
	return upper.land[BuildGrid.upperKey(col, row, level)] == true
end

-- Why `rect` is not all on `level`'s land, or nil when it is: land owned
-- on the ground ("LandNotOwned"); elsewhere a floor tile bought there
-- ("NeedsFloor"), and above the ground a floor laid on it too
-- ("FloorNotLaid", D-044) unless `anyFloor` (what `floats`, D-049).
local function levelLandProblem(
	params: Params,
	context: Context,
	rect: Rect,
	level: number,
	anyFloor: boolean?
): string?
	if level == 0 then
		return if isOnOwnedLand(params, context.owned, rect) then nil else "LandNotOwned"
	end
	local upper = context.upper
	if upper == nil then
		return "NeedsFloor"
	end
	local col0, row0 = BuildGrid.tileOf(params, rect.x0, rect.z0)
	local col1, row1 = BuildGrid.tileOf(params, rect.x1 - 1, rect.z1 - 1)
	for row = row0, row1 do
		for col = col0, col1 do
			if not upper.land[BuildGrid.upperKey(col, row, level)] then
				return "NeedsFloor"
			end
		end
	end
	if level > 0 and upper.laid and not anyFloor then
		for z = rect.z0, rect.z1 - 1 do
			for x = rect.x0, rect.x1 - 1 do
				if not BuildGrid.isFloorCell(params, upper, x, z, level) then
					return "FloorNotLaid"
				end
			end
		end
	end
	return nil
end

-- Does a floor cover any cell of what `placement` stands on? Over the
-- basement the ground always does (a basement tile is dug under land you
-- own); over any other level, the floor of the level above (laid there,
-- D-044). A wall under one is drawn up to it (docs/16-FLOORS.md, slice F3).
function BuildGrid.isUnderFloor(params: Params, upper: Upper?, item: ItemShape, placement: Placement): boolean
	local level = BuildGrid.levelOf(placement)
	if level < 0 then
		return true
	end
	if upper == nil or level >= upper.top then
		return false
	end
	local rect = BuildGrid.footprint(item, placement)
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			if BuildGrid.isFloorCell(params, upper, x, z, level + 1) then
				return true
			end
		end
	end
	return false
end

-- Is any cell of `rect` on `level` taken in `map` by something other than
-- `ignore`?
local function hits(params: Params, map: { [any]: any }, rect: Rect, ignore: number?, level: number?): boolean
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			local owner = map[BuildGrid.cellIndex(params, x, z, level)]
			if owner ~= nil and owner ~= ignore then
				return true
			end
		end
	end
	return false
end

local function fill(params: Params, map: { [number]: number }, rect: Rect, placedId: number, level: number?)
	for z = math.max(rect.z0, 0), math.min(rect.z1, params.rows) - 1 do
		for x = math.max(rect.x0, 0), math.min(rect.x1, params.cols) - 1 do
			map[BuildGrid.cellIndex(params, x, z, level)] = placedId
		end
	end
end

function BuildGrid.emptyOccupancy(): Occupancy
	return {
		items = {},
		lanes = {},
		floors = {},
		wells = {},
		landings = {},
		walls = {},
		overhead = {},
		tops = {},
		lows = {},
		free = {},
		placed = {},
	}
end

local function cloneOccupancy(occupancy: Occupancy): Occupancy
	return {
		items = table.clone(occupancy.items),
		lanes = table.clone(occupancy.lanes),
		floors = table.clone(occupancy.floors),
		wells = table.clone(occupancy.wells),
		landings = table.clone(occupancy.landings),
		walls = table.clone(occupancy.walls),
		overhead = table.clone(occupancy.overhead),
		tops = table.clone(occupancy.tops),
		lows = table.clone(occupancy.lows),
		free = table.clone(occupancy.free),
		placed = table.clone(occupancy.placed),
	}
end

-- Does anything standing on `rect` on `level` (not `ignore`) reach up past
-- `low` studs over the floor (D-049)?
local function reachesUp(
	params: Params,
	occupancy: Occupancy,
	rect: Rect,
	ignore: number?,
	level: number,
	low: number
): boolean
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			local owner = occupancy.items[BuildGrid.cellIndex(params, x, z, level)]
			if owner ~= nil and owner ~= ignore and (occupancy.tops[owner] or math.huge) > low then
				return true
			end
		end
	end
	return false
end

-- Does anything overhead over `rect` on `level` (not `ignore`) hang lower
-- than `top` studs over the floor (D-049)?
local function hangsBelow(
	params: Params,
	occupancy: Occupancy,
	rect: Rect,
	ignore: number?,
	level: number,
	top: number
): boolean
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			local owner = occupancy.overhead[BuildGrid.cellIndex(params, x, z, level)]
			if owner ~= nil and owner ~= ignore and (occupancy.lows[owner] or 0) < top then
				return true
			end
		end
	end
	return false
end

-- What a wall piece would grow up to, with nothing over it: "room" under a
-- floor, "level" under a wall piece standing on the level above with no
-- floor between, nil in the open (see wallReach).
local function reachOf(
	params: Params,
	upper: Upper?,
	occupancy: Occupancy?,
	item: ItemShape,
	placement: Placement
): ("room" | "level")?
	if BuildGrid.isUnderFloor(params, upper, item, placement) then
		return "room"
	end
	local level = BuildGrid.levelOf(placement)
	if occupancy == nil or upper == nil or level >= upper.top then
		return nil
	end
	local rect = BuildGrid.footprint(item, placement)
	if hits(params, occupancy.walls, rect, placement.placedId, level + 1) then
		return "level"
	end
	return nil
end

-- How far up a piece that reaches the ceiling (`toCeiling`) is drawn where
-- it stands: "room" up to a floor over it (in the basement, the ground:
-- BuildGrid.isUnderFloor), "level" all the way to the level above where a
-- wall piece stands right on top of it with no floor between, so the two
-- meet (D-049), nil in the open (as tall as it stands, `tallOf`, D-053).
-- A piece with another on top of it, or a light or sign hung over it,
-- keeps its own height under that (D-053). `occupancy` holds the cinema's
-- walls; nil leaves stacked walls out.
function BuildGrid.wallReach(
	params: Params,
	upper: Upper?,
	occupancy: Occupancy?,
	item: ItemShape,
	placement: Placement
): ("room" | "level")?
	if not item.toCeiling then
		return nil
	end
	if
		occupancy
		and not BuildGrid.isOnTop(item, placement)
		and hits(
			params,
			occupancy.overhead,
			BuildGrid.footprint(item, placement),
			placement.placedId,
			BuildGrid.levelOf(placement)
		)
	then
		return nil
	end
	return reachOf(params, upper, occupancy, item, placement)
end

-- The piece standing on the floor under (x, z) of `level`, if any (and not
-- `ignore`), and its item (D-053). A wall piece there that would grow to a
-- floor or a wall above keeps its own height once something goes on top
-- of it or hangs over it (`wallReach`), so it takes one all the same.
local function wallUnder(
	params: Params,
	catalog: Catalog,
	context: Context,
	x: number,
	z: number,
	level: number,
	ignore: number?
): (Placement?, ItemShape?)
	local occupancy = context.occupancy
	local owner = occupancy.items[BuildGrid.cellIndex(params, x, z, level)]
	local under = if owner ~= nil and owner ~= ignore then occupancy.placed[owner] else nil
	local item = if under then catalog[under.itemId] else nil
	if under == nil or item == nil then
		return nil, nil
	end
	return under, item
end

-- STAIRS (docs/16-FLOORS.md) ---------------------------------------------------

-- How deep a stair's landings are, in cells: the space kept clear past each
-- end, as wide as the stair.
BuildGrid.LANDING_DEPTH = 2

-- A rect of cells from local offsets (cells, at rotation 0) about the item's
-- middle, turned like the item.
local function turnedRect(
	item: ItemShape,
	placement: Placement,
	ax: number,
	az: number,
	bx: number,
	bz: number
): Rect
	local cx, cz = BuildGrid.centreCells(item, placement)
	local rax, raz = BuildGrid.rotate(ax, az, placement.rotation)
	local rbx, rbz = BuildGrid.rotate(bx, bz, placement.rotation)
	return {
		x0 = math.floor(cx + math.min(rax, rbx) + 0.5),
		z0 = math.floor(cz + math.min(raz, rbz) + 0.5),
		x1 = math.floor(cx + math.max(rax, rbx) + 0.5),
		z1 = math.floor(cz + math.max(raz, rbz) + 0.5),
	}
end

-- A stair's two landings: behind its low (back) end on its own level, and
-- in front of its high (front, -Z) end on the level above. Nil for other
-- items.
function BuildGrid.landingRects(item: ItemShape, placement: Placement): (Rect?, Rect?)
	if not item.stairs then
		return nil, nil
	end
	local w, d, l = item.width / 2, item.depth / 2, BuildGrid.LANDING_DEPTH
	return turnedRect(item, placement, -w, d, w, d + l), turnedRect(item, placement, -w, -d - l, w, -d)
end

-- Where a guest steps onto a stair and off it: the middle cell of each
-- landing, next to the stair. The first is on the stair's level, the
-- second on the level above.
function BuildGrid.stairEnds(item: ItemShape, placement: Placement): (Point, Point)
	local cx, cz = BuildGrid.centreCells(item, placement)
	local lx, lz = BuildGrid.rotate(0, item.depth / 2 + 0.5, placement.rotation)
	local hx, hz = BuildGrid.rotate(0, -item.depth / 2 - 0.5, placement.rotation)
	return { x = math.floor(cx + lx), z = math.floor(cz + lz) }, {
		x = math.floor(cx + hx),
		z = math.floor(cz + hz),
	}
end

-- The layout's stairs as guests walk them (GuestPath.Stair): each one's
-- level, the cells where it is stepped on and off, and its length in cells.
function BuildGrid.stairsOf(catalog: Catalog, layout: { Placement }): { GuestStair }
	local stairs: { GuestStair } = {}
	for _, placement in layout do
		local item = catalog[placement.itemId]
		if item and item.stairs then
			local low, high = BuildGrid.stairEnds(item, placement)
			table.insert(
				stairs,
				{ level = BuildGrid.levelOf(placement), low = low, high = high, length = item.depth + 1 }
			)
		end
	end
	return stairs
end

-- The floor on `level` over the cells `has` says have one (within
-- `bounds`, default the plot), less the stairwells, as few rectangles as
-- rows of cells allow, each on one land tile (a whole tile with no
-- stairwell is one rectangle). Cells.
local function floorPieces(
	params: Params,
	occupancy: Occupancy,
	level: number,
	has: (x: number, z: number) -> boolean,
	bounds: Rect?
): { Rect }
	local per = params.cellsPerTile
	local fromX, fromZ = if bounds then bounds.x0 else 0, if bounds then bounds.z0 else 0
	local toX, toZ = if bounds then bounds.x1 else params.cols, if bounds then bounds.z1 else params.rows
	-- Each row's runs of floor, as "x0:x1" text, so equal rows can merge.
	local rects: { Rect } = {}
	local open: { [string]: Rect } = {} -- run -> the rect it is growing, from the row above
	for z = fromZ, toZ - 1 do
		local runs: { [string]: boolean } = {}
		local order: { string } = {}
		local x = fromX
		while x < toX do
			local solid = has(x, z) and occupancy.wells[BuildGrid.cellIndex(params, x, z, level)] == nil
			if solid then
				local start = x
				while x < toX do
					if
						not has(x, z)
						or occupancy.wells[BuildGrid.cellIndex(params, x, z, level)] ~= nil
						-- Runs stop at tile edges, so each part stays on one tile.
						or (x > start and x % per == 0)
					then
						break
					end
					x += 1
				end
				local run = `{start}:{x}`
				runs[run] = true
				table.insert(order, run)
			else
				x += 1
			end
		end
		-- Runs that went on from the row above grow down; the rest close.
		local next: { [string]: Rect } = {}
		for run, rect in open do
			if runs[run] and rect.z1 == z and z % per ~= 0 then
				rect.z1 = z + 1
				next[run] = rect
			else
				table.insert(rects, rect)
			end
		end
		for _, run in order do
			if next[run] == nil then
				local x0, x1 = string.match(run, "^(%d+):(%d+)$")
				next[run] = { x0 = tonumber(x0) :: number, z0 = z, x1 = tonumber(x1) :: number, z1 = z + 1 }
			end
		end
		open = next
	end
	for _, rect in open do
		table.insert(rects, rect)
	end
	table.sort(rects, function(a: Rect, b: Rect): boolean
		if a.z0 ~= b.z0 then
			return a.z0 < b.z0
		end
		return a.x0 < b.x0
	end)
	return rects
end

-- The floor's slab parts on `level` (not the ground): every cell of floor
-- there (BuildGrid.isFloorCell), less the stairwells. Cells.
function BuildGrid.slabRects(params: Params, upper: Upper, occupancy: Occupancy, level: number): { Rect }
	return floorPieces(params, occupancy, level, function(x: number, z: number): boolean
		return BuildGrid.isFloorCell(params, upper, x, z, level)
	end)
end

-- The slab parts of one rectangle of a laid floor (FloorAreas) on `level`:
-- the rectangle less the stairwells, cut at land tile edges. Cells.
function BuildGrid.slabPieces(params: Params, rect: Rect, occupancy: Occupancy, level: number): { Rect }
	local inside: Rect = {
		x0 = math.max(rect.x0, 0),
		z0 = math.max(rect.z0, 0),
		x1 = math.min(rect.x1, params.cols),
		z1 = math.min(rect.z1, params.rows),
	}
	return floorPieces(params, occupancy, level, function(): boolean
		return true
	end, inside)
end

-- The cells laid on each level (Upper.laid) from the areas of a laid
-- floor (FloorAreas), by cell index with the level.
function BuildGrid.laidCells(params: Params, areas: { LaidArea }): { [number]: boolean }
	local laid: { [number]: boolean } = {}
	for _, area in areas do
		for _, rect in area.rects do
			for z = math.max(rect.z0, 0), math.min(rect.z1, params.rows) - 1 do
				for x = math.max(rect.x0, 0), math.min(rect.x1, params.cols) - 1 do
					laid[BuildGrid.cellIndex(params, x, z, area.level)] = true
				end
			end
		end
	end
	return laid
end

-- LAID FLOORS (D-044, docs/16-FLOORS.md) ----------------------------------------

-- Cells of `level` under something standing there that holds up the floor
-- over it (FloorSupport): an item drawn up to the ceiling (walls, doorways,
-- windows, pillars) or a stair. By number on the level, z * cols + x.
function BuildGrid.holdingCells(
	params: Params,
	catalog: Catalog,
	layout: { Placement },
	level: number
): { [number]: boolean }
	local holds: { [number]: boolean } = {}
	for _, placement in layout do
		local item = catalog[placement.itemId]
		if item and (item.toCeiling or item.stairs) and BuildGrid.levelOf(placement) == level then
			local rect = BuildGrid.footprint(item, placement)
			for z = math.max(rect.z0, 0), math.min(rect.z1, params.rows) - 1 do
				for x = math.max(rect.x0, 0), math.min(rect.x1, params.cols) - 1 do
					holds[z * params.cols + x] = true
				end
			end
		end
	end
	return holds
end

-- The laid squares that taking the items `gone` (by placed id) out of
-- `layout`, and putting `instead` in (a move's or a swap's new placement),
-- would leave with nothing to hold them up (D-044): by level (the floor
-- above those items), then by number on that level, z * cols + x. `held`
-- gives the cells where a floor holds over a level's holding cells
-- (FloorSupport.held on this plot). Only floor that holds now counts, so a
-- floor that floated already (laid over every tile bought before D-044)
-- never stops a sale. Empty when nothing in `gone` holds a floor (only the
-- items drawn up to the ceiling, and stairs, do) or nothing is laid
-- (`upper.laid` nil). `firstOnly`: stop at the first such square (all that
-- a yes or no needs, dropsFloor).
function BuildGrid.droppedCells(
	params: Params,
	catalog: Catalog,
	upper: Upper?,
	layout: { Placement },
	gone: { [number]: boolean },
	instead: { Placement }?,
	held: (holds: { [number]: boolean }) -> { [number]: boolean },
	firstOnly: boolean?
): { [number]: { [number]: boolean } }
	local dropped: { [number]: { [number]: boolean } } = {}
	local laid = upper and upper.laid
	if upper == nil or laid == nil then
		return dropped
	end
	local levels: { number } = {}
	for _, placement in layout do
		local item = catalog[placement.itemId]
		if gone[placement.placedId] and item and (item.toCeiling or item.stairs) then
			local level = BuildGrid.levelOf(placement)
			if level + 1 >= 1 and level + 1 <= upper.top and not table.find(levels, level) then
				table.insert(levels, level)
			end
		end
	end
	-- Only levels with floor laid on the one above them: none, and nothing
	-- needs working out (a cinema built on the ground alone).
	local size = params.cols * params.rows
	local laidOn: { [number]: boolean } = {}
	for cell in laid do
		laidOn[cell // size] = true
	end
	for i = #levels, 1, -1 do
		if not laidOn[levels[i] + 1] then
			table.remove(levels, i)
		end
	end
	if #levels == 0 then
		return dropped
	end
	local after: { Placement } = {}
	for _, placement in layout do
		if not gone[placement.placedId] then
			table.insert(after, placement)
		end
	end
	if instead then
		for _, placement in instead do
			table.insert(after, placement)
		end
	end
	for _, level in levels do
		local before = held(BuildGrid.holdingCells(params, catalog, layout, level))
		local now = held(BuildGrid.holdingCells(params, catalog, after, level))
		for cell in before do
			local x, z = cell % params.cols, cell // params.cols
			if not now[cell] and laid[BuildGrid.cellIndex(params, x, z, level + 1)] then
				local cells = dropped[level + 1] or {}
				dropped[level + 1] = cells
				cells[cell] = true
				if firstOnly then
					return dropped
				end
			end
		end
	end
	return dropped
end

-- Would taking the items `gone` (by placed id) out of `layout`, and putting
-- `instead` in (a move's or a swap's new placement), leave floor laid on
-- the level above them with nothing to hold it up (D-044)? The server asks
-- before every sell, move, turn and swap (HoldsFloor); droppedCells says
-- which squares.
function BuildGrid.dropsFloor(
	params: Params,
	catalog: Catalog,
	upper: Upper?,
	layout: { Placement },
	gone: { [number]: boolean },
	instead: { Placement }?,
	held: (holds: { [number]: boolean }) -> { [number]: boolean }
): boolean
	return next(BuildGrid.droppedCells(params, catalog, upper, layout, gone, instead, held, true)) ~= nil
end

-- Are `rects` a floor request's rectangles on `level`: whole cells, not
-- empty, inside the plot, on a level that can have a laid floor? A reason
-- code when not.
local function floorRequestProblem(params: Params, context: Context, level: number, rects: { Rect }): string?
	local upper = context.upper
	if upper == nil or not isWhole(level) or level < 1 or level > upper.top or #rects == 0 then
		return "Invalid"
	end
	for _, rect in rects do
		if
			not isWhole(rect.x0)
			or not isWhole(rect.z0)
			or not isWhole(rect.x1)
			or not isWhole(rect.z1)
			or rect.x0 >= rect.x1
			or rect.z0 >= rect.z1
		then
			return "Invalid"
		end
		if not isInside(params, rect) then
			return "OutOfBounds"
		end
	end
	return nil
end

-- Can a floor be laid over `rects` on `level`? Only above the ground, up
-- to the top, on floor tiles bought there ("NeedsFloor"), and where it
-- holds ("NeedsSupport"): `held` is FloorSupport.held over the holding
-- cells of the level below, by number on the level. Cells laid already
-- don't matter: they stay as they are. Returns (true, nil, {}) or (false,
-- the reason code, the cells at fault by number on the level, for the
-- preview).
function BuildGrid.checkLay(
	params: Params,
	context: Context,
	level: number,
	rects: { Rect },
	held: { [number]: boolean }
): (boolean, string?, { [number]: boolean })
	local bad: { [number]: boolean } = {}
	local problem = floorRequestProblem(params, context, level, rects)
	local upper = context.upper
	if problem or upper == nil then
		return false, problem or "Invalid", bad
	end
	local notBought, unheld = false, false
	for _, rect in rects do
		for z = rect.z0, rect.z1 - 1 do
			for x = rect.x0, rect.x1 - 1 do
				local col, row = BuildGrid.tileOf(params, x, z)
				local cell = z * params.cols + x
				if not upper.land[BuildGrid.upperKey(col, row, level)] then
					bad[cell] = true
					notBought = true
				elseif not held[cell] and not BuildGrid.isFloorCell(params, upper, x, z, level) then
					bad[cell] = true
					unheld = true
				end
			end
		end
	end
	if notBought then
		return false, "NeedsFloor", bad
	end
	if unheld then
		return false, "NeedsSupport", bad
	end
	return true, nil, bad
end

-- Can the floor come off `rects` on `level`? Not from under anything
-- standing on it, floor items too ("FloorInUse"), nor where a stair
-- arrives (its landing, "BlocksStairs"). A wall piece, a light or decor
-- stays where it is with no floor under it (BuildGrid.floats, D-049), so
-- those don't stop it. Returns (true, nil, {}) or (false, the reason
-- code, the cells at fault by number on the level).
function BuildGrid.checkErase(
	params: Params,
	context: Context,
	level: number,
	rects: { Rect }
): (boolean, string?, { [number]: boolean })
	local bad: { [number]: boolean } = {}
	local problem = floorRequestProblem(params, context, level, rects)
	if problem then
		return false, problem, bad
	end
	local occupancy = context.occupancy
	local inUse, landing = false, false
	for _, rect in rects do
		for z = rect.z0, rect.z1 - 1 do
			for x = rect.x0, rect.x1 - 1 do
				local index = BuildGrid.cellIndex(params, x, z, level)
				local owner = occupancy.items[index]
				if (owner and not occupancy.free[owner]) or occupancy.floors[index] then
					bad[z * params.cols + x] = true
					inUse = true
				elseif occupancy.landings[index] then
					bad[z * params.cols + x] = true
					landing = true
				end
			end
		end
	end
	if inUse then
		return false, "FloorInUse", bad
	end
	if landing then
		return false, "BlocksStairs", bad
	end
	return true, nil, bad
end

-- The walls the floor tool copies up onto a room's new floor (D-044, "+
-- WALLS"): every item drawn to the ceiling on the level below `level`
-- (walls, doorways, windows, pillars) that touches a cell of `room` (by
-- number, FloorSupport.roomAt: the room and its walls), the same piece
-- right on top of it, in its paint, at most `max`, in layout order.
-- BuildGrid.fitMany then says which can go.
function BuildGrid.wallsUp(
	params: Params,
	catalog: Catalog,
	layout: { Placement },
	level: number,
	room: { [number]: boolean },
	max: number
): { Placement }
	local wanted: { Placement } = {}
	for _, placement in layout do
		local item = catalog[placement.itemId]
		if
			item
			and item.toCeiling
			and not BuildGrid.isOnTop(item, placement) -- the one under it goes up (D-053)
			and BuildGrid.levelOf(placement) == level - 1
			and #wanted < max
		then
			local rect = BuildGrid.footprint(item, placement)
			local touches = false
			for z = rect.z0, rect.z1 - 1 do
				for x = rect.x0, rect.x1 - 1 do
					touches = touches or room[z * params.cols + x] == true
				end
			end
			if touches then
				table.insert(wanted, {
					placedId = 0,
					itemId = placement.itemId,
					x = placement.x,
					z = placement.z,
					rotation = placement.rotation,
					color = placement.color,
					finish = placement.finish,
					level = level,
					tall = placement.tall, -- as tall as the one under it (D-053)
				})
			end
		end
	end
	return wanted
end

-- The ground's land tiles that basement stairs open (docs/16-FLOORS.md
-- slice F4), by tile key ("col,row", LandGrid.key): the pieces of each round
-- its hole, in cells (none if the hole takes it all). Tiles with no hole
-- stay whole and are left out.
function BuildGrid.groundPieces(params: Params, occupancy: Occupancy): { [string]: { Rect } }
	local ground = params.cols * params.rows -- the ground's cell numbers: 0 to this - 1
	local holes: { [string]: boolean } = {}
	for index in occupancy.wells do
		if index >= 0 and index < ground then
			local col, row = BuildGrid.tileOf(params, index % params.cols, index // params.cols)
			holes[`{col},{row}`] = true
		end
	end
	local pieces: { [string]: { Rect } } = {}
	if next(holes) == nil then
		return pieces
	end
	for key in holes do
		pieces[key] = {}
	end
	local cut = floorPieces(params, occupancy, 0, function(x: number, z: number): boolean
		local col, row = BuildGrid.tileOf(params, x, z)
		return holes[`{col},{row}`] == true
	end)
	for _, rect in cut do
		local col, row = BuildGrid.tileOf(params, rect.x0, rect.z0)
		table.insert(pieces[`{col},{row}`], rect)
	end
	return pieces
end

-- Records one placement in an occupancy map.
function BuildGrid.occupy(params: Params, catalog: Catalog, occupancy: Occupancy, placement: Placement)
	local item = catalog[placement.itemId]
	if item == nil then
		return
	end
	local level = BuildGrid.levelOf(placement)
	local rect = BuildGrid.footprint(item, placement)
	if item.floor then
		fill(params, occupancy.floors, rect, placement.placedId, level)
		return
	end
	occupancy.placed[placement.placedId] = placement
	local lowest, top = BuildGrid.spanOf(item, placement)
	if BuildGrid.isOverhead(item, placement) then
		-- Up where guests walk under it (D-049), or on top of a wall (D-053):
		-- no line, lane or landing.
		fill(params, occupancy.overhead, rect, placement.placedId, level)
		occupancy.lows[placement.placedId] = lowest
		if BuildGrid.floats(item) then
			occupancy.free[placement.placedId] = true
		end
		return
	end
	fill(params, occupancy.items, rect, placement.placedId, level)
	occupancy.tops[placement.placedId] = top
	if BuildGrid.floats(item) then
		occupancy.free[placement.placedId] = true
	end
	if item.toCeiling then
		fill(params, occupancy.walls, rect, placement.placedId, level)
	end
	local lane = BuildGrid.laneRect(item, placement)
	if lane then
		fill(params, occupancy.lanes, lane, placement.placedId, level)
	end
	local low, high = BuildGrid.landingRects(item, placement)
	if low and high then
		fill(params, occupancy.wells, rect, placement.placedId, level + 1)
		fill(params, occupancy.landings, low, placement.placedId, level)
		fill(params, occupancy.landings, high, placement.placedId, level + 1)
	end
end

function BuildGrid.occupancy(params: Params, catalog: Catalog, layout: { Placement }): Occupancy
	local occupancy = BuildGrid.emptyOccupancy()
	for _, placement in layout do
		BuildGrid.occupy(params, catalog, occupancy, placement)
	end
	return occupancy
end

-- Cells guests walk around (GuestPath) on `level` (nil = the ground), by
-- cell index on that level alone: under every built item except floor
-- tiles and a doorway's opening, and over a stair (its stairwell). On a
-- level other than the ground, every cell with no floor (BuildGrid.isFloorCell
-- with `upper`) is a drop or solid earth, so it is blocked too. Lanes,
-- landings and kept-clear cells stay open.
function BuildGrid.blockedForGuests(
	params: Params,
	catalog: Catalog,
	layout: { Placement },
	occupancy: Occupancy,
	level: number?,
	upper: Upper?
): { [number]: boolean }
	local on = level or 0
	local size = params.cols * params.rows
	local offset = on * size
	local blocked: { [number]: boolean } = {}
	for _, map in { occupancy.items, occupancy.wells } do
		for cell in map do
			local at = cell - offset
			if at >= 0 and at < size then
				blocked[at] = true
			end
		end
	end
	for _, placement in layout do
		local item = catalog[placement.itemId]
		local walkway = if item and BuildGrid.levelOf(placement) == on
			then BuildGrid.walkwayRect(item, placement)
			else nil
		if walkway then
			for z = walkway.z0, walkway.z1 - 1 do
				for x = walkway.x0, walkway.x1 - 1 do
					blocked[BuildGrid.cellIndex(params, x, z)] = nil
				end
			end
		end
	end
	if on ~= 0 then
		for z = 0, params.rows - 1 do
			for x = 0, params.cols - 1 do
				if not BuildGrid.isFloorCell(params, upper, x, z, on) then
					blocked[BuildGrid.cellIndex(params, x, z)] = true
				end
			end
		end
	end
	return blocked
end

-- What each square of the ground holds, for finding room for a screen
-- (D-065, docs/31-SECOND-SCREEN.md; Logic/ScreenRoom reads it), by cell
-- index: 3 = not your land; 2 = taken (an item, a counter's line, a
-- stairwell or a landing, kept clear for the doors, or the `room` rows in
-- front of a screen already there, as wide as it: its audience's); 1 = room
-- for seats but not for the screen itself (seats, things raised overhead,
-- and the square on each side of a doorway's opening, so a screen never
-- shuts a door); nil = empty land of yours.
function BuildGrid.screenCells(
	params: Params,
	catalog: Catalog,
	context: Context,
	room: number
): { [number]: number }
	local codes: { [number]: number } = {}
	local size = params.cols * params.rows
	local function mark(cell: number, code: number)
		if cell >= 0 and cell < size and (codes[cell] or 0) < code then
			codes[cell] = code
		end
	end
	local tiles = params.cellsPerTile
	for row = 1, params.rows // tiles do
		for col = 1, params.cols // tiles do
			if not context.owned[`{col},{row}`] then
				for z = (row - 1) * tiles, row * tiles - 1 do
					for x = (col - 1) * tiles, col * tiles - 1 do
						codes[BuildGrid.cellIndex(params, x, z)] = 3
					end
				end
			end
		end
	end
	local occupancy = context.occupancy
	for cell, placedId in occupancy.items do
		local placed = occupancy.placed[placedId]
		local item = if placed then catalog[placed.itemId] else nil
		mark(cell, if item and item.seats then 1 else 2)
	end
	for _, map in { occupancy.lanes, occupancy.wells, occupancy.landings } do
		for cell in map do
			mark(cell, 2)
		end
	end
	for cell in context.reserved do
		mark(cell, 2)
	end
	for cell in occupancy.overhead do
		mark(cell, 1)
	end
	local function markRect(rect: Rect, code: number)
		for z = math.max(rect.z0, 0), math.min(rect.z1, params.rows) - 1 do
			for x = math.max(rect.x0, 0), math.min(rect.x1, params.cols) - 1 do
				mark(BuildGrid.cellIndex(params, x, z), code)
			end
		end
	end
	for _, placed in occupancy.placed do
		local item = catalog[placed.itemId]
		local onGround = item ~= nil and BuildGrid.levelOf(placed) == 0
		if item and onGround and item.audience then
			-- A screen's audience sits in front of it (it faces -Z at turn 0).
			local foot = BuildGrid.footprint(item, placed)
			local fx, fz = BuildGrid.rotate(0, -1, placed.rotation)
			markRect({
				x0 = if fx < 0 then foot.x0 - room elseif fx > 0 then foot.x1 else foot.x0,
				z0 = if fz < 0 then foot.z0 - room elseif fz > 0 then foot.z1 else foot.z0,
				x1 = if fx < 0 then foot.x0 elseif fx > 0 then foot.x1 + room else foot.x1,
				z1 = if fz < 0 then foot.z0 elseif fz > 0 then foot.z1 + room else foot.z1,
			}, 2)
		end
		local opening = if item and onGround then BuildGrid.walkwayRect(item, placed) else nil
		if opening then
			-- Its depth runs along z when it faces the street or the back.
			local alongZ = placed.rotation % 2 == 0
			markRect({
				x0 = if alongZ then opening.x0 else opening.x0 - 1,
				z0 = if alongZ then opening.z0 - 1 else opening.z0,
				x1 = if alongZ then opening.x1 else opening.x1 + 1,
				z1 = if alongZ then opening.z1 + 1 else opening.z1,
			}, 1)
		end
	end
	return codes
end

-- Can wall piece `placement` go on top of the wall pieces under it (D-053)?
-- Every square under it holds a piece standing on the floor that takes
-- one on top (`holdsTop`) and is exactly as tall as its lift ("NotOnWall"
-- when not), with nothing on top of it or hung over it yet ("Overlap").
-- One under a floor or a wall above keeps its own height then (wallReach),
-- whichever came first, the floor or the piece on top: so a cinema loads
-- just as it was built. Room for the piece itself under the top of its
-- floor is `isLift`'s.
function BuildGrid.checkOnTop(
	params: Params,
	catalog: Catalog,
	context: Context,
	item: ItemShape,
	placement: Placement,
	movingId: number?
): (boolean, string?)
	if not item.stackable then
		return false, "Invalid"
	end
	local level = BuildGrid.levelOf(placement)
	local lift = BuildGrid.liftOf(placement)
	local rect = BuildGrid.footprint(item, placement)
	local occupancy = context.occupancy
	if hits(params, occupancy.overhead, rect, movingId, level) then
		return false, "Overlap"
	end
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			local under, underItem = wallUnder(params, catalog, context, x, z, level, movingId)
			if
				under == nil
				or underItem == nil
				or not underItem.holdsTop
				or BuildGrid.liftOf(under) ~= 0
				or occupancy.tops[under.placedId] ~= lift
			then
				return false, "NotOnWall"
			end
		end
	end
	return true, nil
end

-- Does a wall piece stand on top of `placement` (D-053)? Selling or moving
-- it would leave that one in the air (the server says HoldsUp). A swap
-- (`instead`) may go ahead when the new piece takes one on top too, on the
-- same squares, just as tall.
function BuildGrid.holdsUp(
	params: Params,
	catalog: Catalog,
	occupancy: Occupancy,
	placement: Placement,
	instead: Placement?
): boolean
	local item = catalog[placement.itemId]
	if item == nil or not item.holdsTop or BuildGrid.liftOf(placement) ~= 0 then
		return false
	end
	local rect = BuildGrid.footprint(item, placement)
	local level = BuildGrid.levelOf(placement)
	local holding = false
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			local owner = occupancy.overhead[BuildGrid.cellIndex(params, x, z, level)]
			local on = if owner ~= nil and owner ~= placement.placedId then occupancy.placed[owner] else nil
			local onItem = if on then catalog[on.itemId] else nil
			if on and onItem and BuildGrid.isOnTop(onItem, on) then
				holding = true
			end
		end
	end
	if not holding then
		return false
	end
	local newItem = if instead then catalog[instead.itemId] else nil
	if instead and newItem and newItem.holdsTop and BuildGrid.liftOf(instead) == 0 then
		-- (the same squares and top: a swap, or a move that changes nothing)
		local newRect = BuildGrid.footprint(newItem, instead)
		local _, oldTop = BuildGrid.spanOf(item, placement)
		local _, newTop = BuildGrid.spanOf(newItem, instead)
		if
			BuildGrid.levelOf(instead) == level
			and newRect.x0 == rect.x0
			and newRect.z0 == rect.z0
			and newRect.x1 == rect.x1
			and newRect.z1 == rect.z1
			and newTop == oldTop
		then
			return false
		end
	end
	return true
end

-- The wall piece standing on the floor at cell (x, z) of `level` that
-- takes one on top (`holdsTop`, D-053), and how high its top is (where a
-- piece on it starts). nil, nil where there is none (or it is `ignore`,
-- the piece being moved).
function BuildGrid.stackTargetAt(
	params: Params,
	catalog: Catalog,
	context: Context,
	x: number,
	z: number,
	level: number,
	ignore: number?
): (Placement?, number?)
	if x < 0 or z < 0 or x >= params.cols or z >= params.rows then
		return nil, nil
	end
	local under, item = wallUnder(params, catalog, context, x, z, level, ignore)
	if under == nil or item == nil or not item.holdsTop or BuildGrid.liftOf(under) ~= 0 then
		return nil, nil
	end
	return under, context.occupancy.tops[under.placedId]
end

-- Where `item` goes on top of the wall piece filling `under` when aimed at
-- cell (x, z) (D-053): turned `turn` if it fits along the wall that way,
-- else a quarter turn on, and slid along the wall as near the aim as fits
-- (one as long as the wall sits right on it). nil when it is longer than
-- the wall either way.
function BuildGrid.stackSpot(
	item: ItemShape,
	under: Rect,
	turn: number,
	x: number,
	z: number
): (number?, number?, number?)
	local width, depth = under.x1 - under.x0, under.z1 - under.z0
	for step = 0, 1 do
		local rotation = (turn + step) % 4
		local w, d = BuildGrid.size(item, rotation)
		if w <= width and d <= depth then
			local ax, az = BuildGrid.anchorAt(item, rotation, x, z)
			return math.clamp(ax, under.x0, under.x1 - w), math.clamp(az, under.z0, under.z1 - d), rotation
		end
	end
	return nil, nil, nil
end

-- Can `placement` go here? Returns (true, nil) or (false, reason code).
-- `movingId` is the placedId of the item being moved (its old cells are free).
-- Reason codes match BuildCatalog.Reasons. Counts and cash are checked by
-- the caller (they depend on whether this is a new item or a move).
function BuildGrid.check(
	params: Params,
	catalog: Catalog,
	context: Context,
	placement: Placement,
	movingId: number?
): (boolean, string?)
	local item = catalog[placement.itemId]
	if item == nil or not isWhole(placement.x) or not isWhole(placement.z) then
		return false, "Invalid"
	end
	if not BuildGrid.isRotation(placement.rotation) then
		return false, "Invalid"
	end
	if not BuildGrid.isLift(item, placement.lift) then
		-- On top of a wall, a wall piece too tall for the room left under
		-- the top of its floor (D-053).
		local lift = placement.lift
		if item.stackable and isWhole(lift) and (lift or 0) >= 1 and (lift or 0) < (item.tallMax or 0) then
			return false, "TooTall"
		end
		return false, "Invalid"
	end
	local level = BuildGrid.levelOf(placement)
	local upper = context.upper
	local top = if upper then upper.top else 0
	local bottom = if upper then upper.bottom or 0 else 0
	if not isWhole(level) or level < bottom or level > top then
		return false, "Invalid"
	end
	local rect = BuildGrid.footprint(item, placement)
	if not isInside(params, rect) then
		return false, "OutOfBounds"
	end
	local problem = levelLandProblem(params, context, rect, level, BuildGrid.floats(item))
	if problem then
		return false, problem
	end
	if level ~= 0 and item.lane then
		return false, "GroundOnly" -- the counters stay where guests come in
	end
	local occupancy = context.occupancy
	if hits(params, occupancy.wells, rect, movingId, level) then
		return false, "BlocksStairs"
	end
	if item.floor then
		if hits(params, occupancy.floors, rect, movingId, level) then
			return false, "Overlap"
		end
		return true, nil
	end
	if not BuildGrid.isTall(item, placement.tall, placement.lift) then
		return false, "Invalid"
	end
	local lowest, reach = BuildGrid.spanOf(item, placement)
	if BuildGrid.isOnTop(item, placement) then
		return BuildGrid.checkOnTop(params, catalog, context, item, placement, movingId)
	end
	if BuildGrid.isOverhead(item, placement) then
		-- Up where guests walk under it (D-049): one overhead thing to a
		-- square, over nothing that reaches up to it. A wall piece under it
		-- keeps its own height then, even under a floor (wallReach, D-053).
		-- Lines, landings and kept-clear cells stay open under it.
		if
			hits(params, occupancy.overhead, rect, movingId, level)
			or reachesUp(params, occupancy, rect, movingId, level, lowest)
		then
			return false, "Overlap"
		end
		return true, nil
	end
	-- Under something hung there, a wall piece keeps its own height (it
	-- doesn't grow to a floor or a wall above, D-053): no taller than that
	-- hangs.
	if
		hits(params, occupancy.items, rect, movingId, level)
		or (level == 0 and hits(params, context.reserved, rect, nil))
		or hangsBelow(params, occupancy, rect, movingId, level, reach)
	then
		return false, "Overlap"
	end
	if hits(params, occupancy.lanes, rect, movingId, level) then
		return false, "BlocksLane"
	end
	if hits(params, occupancy.landings, rect, movingId, level) then
		return false, "BlocksStairs"
	end
	local lane = BuildGrid.laneRect(item, placement)
	if lane then
		if not isInside(params, lane) then
			return false, "OutOfBounds"
		end
		if not isOnOwnedLand(params, context.owned, lane) then
			return false, "LandNotOwned"
		end
		if
			hits(params, occupancy.items, lane, movingId)
			or hits(params, occupancy.lanes, lane, movingId)
			or hits(params, occupancy.landings, lane, movingId)
			or hits(params, occupancy.wells, lane, movingId)
			or hits(params, context.reserved, lane, nil)
		then
			return false, "BlocksLane"
		end
	end
	local low, high = BuildGrid.landingRects(item, placement)
	if low and high then
		if upper == nil or level + 1 > upper.top then
			return false, "NoFloorAbove"
		end
		local above = level + 1
		-- Nothing built over it on the level above: that is its stairwell
		-- (on the ground, over basement stairs, no line or kept-clear cell
		-- either).
		for _, map in
			{
				occupancy.items,
				occupancy.floors,
				occupancy.wells,
				occupancy.landings,
				occupancy.lanes,
				occupancy.overhead,
			}
		do
			if hits(params, map, rect, movingId, above) then
				return false, "BlocksStairs"
			end
		end
		if above == 0 and hits(params, context.reserved, rect, nil) then
			return false, "BlocksStairs"
		end
		-- Room to step on and off: each landing inside the plot, on its
		-- level's land, and clear.
		for _, side in { { rect = low, level = level }, { rect = high, level = above } } do
			if not isInside(params, side.rect) then
				return false, "OutOfBounds"
			end
			local underfoot = levelLandProblem(params, context, side.rect, side.level)
			if underfoot then
				return false,
					if side.level == above and underfoot ~= "LandNotOwned" then "NoFloorAbove" else underfoot
			end
			if
				hits(params, occupancy.items, side.rect, movingId, side.level)
				or hits(params, occupancy.lanes, side.rect, movingId, side.level)
				or hits(params, occupancy.wells, side.rect, movingId, side.level)
				or (side.level == 0 and hits(params, context.reserved, side.rect, nil))
			then
				return false, "BlocksStairs"
			end
		end
	end
	return true, nil
end

-- Price of the next one of `item` when the cinema already has `owned` of
-- them, or nil when there is no next one (past the last price).
function BuildGrid.priceFor(item: ItemShape, owned: number): number?
	local prices = item.prices
	if prices then
		return prices[owned + 1]
	end
	return item.price
end

-- What selling `placed` gives back: `share` (settings.sellRefund) of what
-- the last one of its kind bought cost, `layout` still holding it (the
-- same price for most items). Nothing for a starter piece, which cost
-- nothing (D-056). The server pays it; build mode shows it on SELL.
function BuildGrid.sellRefund(
	catalog: Catalog,
	layout: { Placement },
	placed: Placement,
	share: number
): number
	local item = catalog[placed.itemId]
	if item == nil or placed.gift then
		return 0
	end
	local others = math.max(BuildGrid.countKind(catalog, layout, placed.itemId) - 1, 0)
	local paid = BuildGrid.priceFor(item, others) or item.price
	return math.floor(paid * share)
end

-- Seats in the layout (a row counts each of its seats).
function BuildGrid.seatCount(catalog: Catalog, layout: { Placement }): number
	local total = 0
	for _, placement in layout do
		local item = catalog[placement.itemId]
		local seats = item and item.seats
		if seats then
			total += #seats
		end
	end
	return total
end

-- Seats the layout's screens can show a film to.
function BuildGrid.audience(catalog: Catalog, layout: { Placement }): number
	local total = 0
	for _, placement in layout do
		local item = catalog[placement.itemId]
		local audience = item and item.audience
		if audience then
			total += audience
		end
	end
	return total
end

-- Seats that bring guests (D-021): seats, but no more than the screens show to.
function BuildGrid.guestSeats(catalog: Catalog, layout: { Placement }): number
	return math.min(BuildGrid.seatCount(catalog, layout), BuildGrid.audience(catalog, layout))
end

-- Can the cinema take one MORE of `itemId`, wherever it goes? Checks the
-- limits that do not depend on the spot: the cinema's item cap, the item's
-- own cap, the land the next one needs (screens, D-022) and free seats on
-- the screens. Returns (true, nil) or (false, reason code). Where it goes is
-- `check`; the money is the caller's.
function BuildGrid.canAdd(
	catalog: Catalog,
	layout: { Placement },
	itemId: string,
	ownedTiles: number,
	maxItems: number
): (boolean, string?)
	local item = catalog[itemId]
	if item == nil then
		return false, "Invalid"
	end
	if #layout >= maxItems then
		return false, "LimitReached"
	end
	local count = BuildGrid.countKind(catalog, layout, itemId)
	if (item.maxCount ~= nil and count >= item.maxCount) or BuildGrid.priceFor(item, count) == nil then
		return false, "LimitReached"
	end
	local landNeeded = item.landNeeded
	local needed = landNeeded and landNeeded[count + 1]
	if needed ~= nil and ownedTiles < needed then
		return false, "NeedsMoreLand"
	end
	local seats = item.seats
	if seats and BuildGrid.seatCount(catalog, layout) + #seats > BuildGrid.audience(catalog, layout) then
		return false, "LimitReached"
	end
	return true, nil
end

-- Can the cinema sell one of `itemId`? Anything but the last of an item
-- every cinema keeps (D-027: the 2 counters, and the last screen), in any
-- of its styles. Returns (true, nil) or (false, reason code).
function BuildGrid.canSell(catalog: Catalog, layout: { Placement }, itemId: string): (boolean, string?)
	local item = catalog[itemId]
	if item == nil then
		return false, "Invalid"
	end
	if item.required and BuildGrid.countKind(catalog, layout, itemId) <= 1 then
		return false, "NotSellable"
	end
	return true, nil
end

-- Seats that would have no film to show (and bring no guests) if one
-- `itemId` were sold: the seats past what the other screens show to. 0 for
-- anything but a screen.
function BuildGrid.seatsWithoutFilmIfSold(catalog: Catalog, layout: { Placement }, itemId: string): number
	local item = catalog[itemId]
	local audience = item and item.audience
	if audience == nil then
		return 0
	end
	local after = math.max(0, BuildGrid.audience(catalog, layout) - audience)
	return math.max(0, BuildGrid.seatCount(catalog, layout) - after)
end

-- How many of an item the layout holds.
function BuildGrid.count(layout: { Placement }, itemId: string): number
	local total = 0
	for _, placement in layout do
		if placement.itemId == itemId then
			total += 1
		end
	end
	return total
end

-- STYLES (D-043, docs/21-CATALOG-EXPANSION.md section 4): an item can come
-- in styles, the same item in other looks (a Glass Booth is a Ticket
-- Booth). All the styles of one item are one KIND: they share its limit,
-- the count its price ladder and land go by, and its place in the cinema,
-- and any of them swaps in place for another (`canSwap`). An item without
-- styles is a kind of its own.
function BuildGrid.kindOf(catalog: Catalog, itemId: string): string
	local item = catalog[itemId]
	local base = item and item.styleOf
	return base or itemId
end

-- How many of `itemId`'s kind the layout holds, in any of its styles.
function BuildGrid.countKind(catalog: Catalog, layout: { Placement }, itemId: string): number
	local item = catalog[itemId]
	local kind = item and item.styleOf
	if kind == nil then
		return BuildGrid.count(layout, itemId)
	end
	local total = 0
	for _, placement in layout do
		local other = catalog[placement.itemId]
		if other and other.styleOf == kind then
			total += 1
		end
	end
	return total
end

function BuildGrid.find(layout: { Placement }, placedId: number): (Placement?, number?)
	for index, placement in layout do
		if placement.placedId == placedId then
			return placement, index
		end
	end
	return nil, nil
end

-- The cell under a plot-local position in studs (can be off the plot).
function BuildGrid.cellAt(params: Params, x: number, z: number): (number, number)
	return math.floor(x / params.cellSize + params.cols / 2),
		math.floor(z / params.cellSize + params.rows / 2)
end

-- Corner cell that puts an item's middle on the cell under the pointer.
function BuildGrid.anchorAt(item: ItemShape, rotation: number, cellX: number, cellZ: number): (number, number)
	local w, d = BuildGrid.size(item, rotation)
	return cellX - w // 2, cellZ - d // 2
end

-- The same item turned about its own middle by `turns` quarter turns
-- (default 1).
function BuildGrid.rotatedInPlace(item: ItemShape, placement: Placement, turns: number?): Placement
	local rotation = (placement.rotation + (turns or 1)) % 4
	local cx, cz = BuildGrid.centreCells(item, placement)
	local w, d = BuildGrid.size(item, rotation)
	return {
		placedId = placement.placedId,
		itemId = placement.itemId,
		x = math.floor(cx - w / 2 + 0.5),
		z = math.floor(cz - d / 2 + 0.5),
		rotation = rotation,
		color = placement.color,
		finish = placement.finish,
		level = placement.level,
		lift = placement.lift,
		tall = placement.tall,
		gift = placement.gift,
	}
end

-- ROTATE on a placed item: the first of the next three quarter turns, in
-- order, that fits where it stands. A counter by the plot edge skips the turn
-- that would point its line off the plot, so the player can keep turning.
-- Nil and the quarter turn's reason when no turn fits.
function BuildGrid.nextTurnThatFits(
	params: Params,
	catalog: Catalog,
	context: Context,
	item: ItemShape,
	placement: Placement
): (Placement?, string?)
	local firstReason: string? = nil
	for turns = 1, 3 do
		local turned = BuildGrid.rotatedInPlace(item, placement, turns)
		local ok, reason = BuildGrid.check(params, catalog, context, turned, placement.placedId)
		if ok then
			return turned, nil
		end
		firstReason = firstReason or reason
	end
	return nil, firstReason
end

-- Where guests stand in a counter's line, in plot-local studs; spot 1 is
-- at the counter. Empty for items without a lane.
--
-- The line runs straight out through the counter's lane (which is always
-- kept clear), as far as the lane is long. Then it folds back beside it,
-- like the ropes in a real cinema, so a long line stays near its counter
-- instead of running into the seats. It folds toward the outside of the
-- plot (away from the middle), unless that would leave the plot.
--
-- `fold` is how far apart the rows of a folded line stand (default
-- `spacing`). Guests there stand side by side, shoulder to shoulder, so it
-- has to be a guest's width with their arms: at 3.5 studs the full ticket
-- line's two rows overlapped at the booth (playtest 2026-12-24, finding 6).
function BuildGrid.lineSpots(
	params: Params,
	item: ItemShape,
	placement: Placement,
	count: number,
	spacing: number,
	gap: number,
	fold: number?
): { Point }
	local spots: { Point } = {}
	local lane = item.lane
	if lane == nil then
		return spots
	end
	local cx, cz = BuildGrid.centreStuds(params, item, placement)
	local frontEdge = item.depth * params.cellSize / 2
	local laneLength = lane.length * params.cellSize
	local perFold = math.max(1, math.floor((laneLength - gap) / spacing) + 1)
	-- Within a fold guests stand a little closer when that keeps the last one
	-- LINE_END_ROOM studs inside the lane, so an item built right past the
	-- lane never touches them (PR #14 Studio test). Folds stay `spacing` apart.
	local along = if perFold > 1
		then math.min(spacing, (laneLength - gap - LINE_END_ROOM) / (perFold - 1))
		else spacing
	local folds = (math.max(count, 1) - 1) // perFold
	local apart = fold or spacing
	-- The counter's own +X, in plot space: the sideways direction of a fold.
	local sx, sz = BuildGrid.rotate(1, 0, placement.rotation)
	local side = if cx * sx + cz * sz >= 0 then 1 else -1
	local function fits(direction: number): boolean
		local reach = direction * folds * apart
		return math.abs(cx + sx * reach) <= params.cols * params.cellSize / 2
			and math.abs(cz + sz * reach) <= params.rows * params.cellSize / 2
	end
	if not fits(side) and fits(-side) then
		side = -side
	end
	for index = 1, count do
		local row = (index - 1) // perFold
		local step = (index - 1) % perFold
		if row % 2 == 1 then
			step = perFold - 1 - step -- odd folds walk back toward the counter
		end
		local ox, oz =
			BuildGrid.rotate(side * row * apart, -(frontEdge + gap + step * along), placement.rotation)
		table.insert(spots, { x = cx + ox, z = cz + oz })
	end
	return spots
end

-- How many guests a line can hold: its spots counted from the counter until
-- one is off the plot, off your land, or on a cell taken by an item, a kept
-- clear cell, or another counter's lane. `ownerId` is the counter's placedId
-- (its own lane is fine). The first spots are in the counter's lane, which
-- the rules keep clear, so building around a counter can shorten its line
-- but never close it.
function BuildGrid.lineRoom(params: Params, context: Context, spots: { Point }, ownerId: number): number
	for index, spot in spots do
		local x, z = BuildGrid.cellAt(params, spot.x, spot.z)
		if x < 0 or z < 0 or x >= params.cols or z >= params.rows then
			return index - 1
		end
		local col, row = BuildGrid.tileOf(params, x, z)
		if not context.owned[`{col},{row}`] then
			return index - 1
		end
		local cell = BuildGrid.cellIndex(params, x, z)
		local laneOwner = context.occupancy.lanes[cell]
		if
			context.occupancy.items[cell] ~= nil
			or context.occupancy.landings[cell] ~= nil
			or context.occupancy.wells[cell] ~= nil
			or context.reserved[cell]
			or (laneOwner ~= nil and laneOwner ~= ownerId)
		then
			return index - 1
		end
	end
	return #spots
end

-- Seats of an item in plot-local studs. Each faces the item's front, so its
-- rotation is the item's rotation.
function BuildGrid.seatSpots(params: Params, item: ItemShape, placement: Placement): { SeatSpot }
	local spots: { SeatSpot } = {}
	local seats = item.seats
	if seats == nil then
		return spots
	end
	local cx, cz = BuildGrid.centreStuds(params, item, placement)
	for _, seat in seats do
		local ox, oz = BuildGrid.rotate(seat.x, seat.z, placement.rotation)
		table.insert(spots, { x = cx + ox, z = cz + oz, rotation = placement.rotation })
	end
	return spots
end

-- Marks the cells within `radius` of (x, z) as reserved (kept clear).
function BuildGrid.reserveAround(
	params: Params,
	reserved: { [number]: boolean },
	x: number,
	z: number,
	radius: number
)
	for dz = -radius, radius do
		for dx = -radius, radius do
			local cx, cz = x + dx, z + dz
			if cx >= 0 and cz >= 0 and cx < params.cols and cz < params.rows then
				reserved[BuildGrid.cellIndex(params, cx, cz)] = true
			end
		end
	end
end

-- The nearest place to `placement` where its item fits, turned the same way
-- if it can be: it steps forward (the way it faces) before it steps aside,
-- of two places as near. Nil when it fits nowhere on the player's land.
function BuildGrid.nearestFit(
	params: Params,
	catalog: Catalog,
	context: Context,
	placement: Placement
): Placement?
	if
		not isWhole(placement.x)
		or not isWhole(placement.z)
		or not BuildGrid.isRotation(placement.rotation)
	then
		return nil
	end
	for turn = 0, 3 do
		local candidate = table.clone(placement)
		candidate.rotation = (placement.rotation + turn) % 4
		local fx, fz = BuildGrid.rotate(0, -1, candidate.rotation)
		local best: { x: number, z: number }? = nil
		local bestCost = math.huge
		for z = 0, params.rows - 1 do
			for x = 0, params.cols - 1 do
				local dx, dz = x - placement.x, z - placement.z
				-- Less than one step's worth, so it only settles a tie.
				local forward = (dx * fx + dz * fz) / (params.cols + params.rows)
				local cost = dx * dx + dz * dz - forward
				if cost < bestCost then
					candidate.x, candidate.z = x, z
					if BuildGrid.check(params, catalog, context, candidate, nil) then
						best, bestCost = { x = x, z = z }, cost
					end
				end
			end
		end
		if best then
			candidate.x, candidate.z = best.x, best.z
			return candidate
		end
	end
	return nil
end

-- `placement` where it is, or just inside the plot when it sticks out. Nil for
-- junk.
local function keptInside(params: Params, item: ItemShape, placement: Placement): Placement?
	if
		not isWhole(placement.x)
		or not isWhole(placement.z)
		or not BuildGrid.isRotation(placement.rotation)
	then
		return nil
	end
	local width, depth = BuildGrid.size(item, placement.rotation)
	local kept = table.clone(placement)
	kept.x = math.clamp(placement.x, 0, params.cols - width)
	kept.z = math.clamp(placement.z, 0, params.rows - depth)
	return kept
end

-- Cleans a layout loaded from a save: drops junk, unknown items, items over
-- their limit or the cinema's cap, and anything that no longer fits (in
-- save order, so earlier items win). A counter is never dropped for its
-- place (D-102): every cinema needs it, so when an update leaves no room
-- where it stood (the snack bar got deeper), it moves to the nearest place
-- that has (`nearestFit`) and nothing round it has to go. In a cinema so full
-- that there is none, it stays, its back in what stands behind it, until the
-- player makes room. Keeps valid placedIds; gives new ones to entries
-- without. Keeps the paint of items that take paint, cleaned by `cleanPaint`
-- (without one, every item gets its own look back). Returns the clean layout,
-- the next free placedId, the saved items it left out (entries with an item
-- id; junk is not listed), which `dropRefund` prices (D-076), and how many
-- counters it moved.
function BuildGrid.sanitize(
	params: Params,
	catalog: Catalog,
	saved: any,
	owned: { [string]: boolean },
	reserved: { [number]: boolean },
	maxItems: number,
	cleanPaint: PaintCleaner?,
	upper: Upper?
): ({ Placement }, number, { any }, number)
	local clean: { Placement } = {}
	local dropped: { any } = {}
	local needsId: { Placement } = {}
	local usedIds: { [number]: boolean } = {}
	local counts: { [string]: number } = {} -- by kind: every style of an item counts as it (D-043)
	local maxId = 0
	local moved = 0
	local context: Context =
		{ owned = owned, occupancy = BuildGrid.emptyOccupancy(), reserved = reserved, upper = upper }
	if type(saved) ~= "table" then
		return clean, 1, dropped, moved
	end
	-- Wall pieces on top of others (D-053) come after the rest, so the
	-- walls they stand on are in first. Counters come last, the smallest
	-- first: one with no room any more goes round what is there, and round
	-- the other counter.
	local entries: { any } = {}
	local onTop: { any } = {}
	local counters: { any } = {}
	local savedAt: { [any]: number } = {} -- where a counter stands in the save's own order
	for index, entry in saved do
		local item = if type(entry) == "table" and type(entry.itemId) == "string"
			then catalog[entry.itemId]
			else nil
		if item and item.lane then
			table.insert(counters, entry)
			savedAt[entry] = index
		elseif item and item.toCeiling and type(entry.lift) == "number" and entry.lift > 0 then
			table.insert(onTop, entry)
		else
			table.insert(entries, entry)
		end
	end
	local function cellsOf(entry: any): number
		local item = catalog[entry.itemId]
		return item.width * item.depth
	end
	table.sort(counters, function(a: any, b: any): boolean
		local cellsA, cellsB = cellsOf(a), cellsOf(b)
		return cellsA < cellsB or (cellsA == cellsB and savedAt[a] < savedAt[b])
	end)
	table.move(onTop, 1, #onTop, #entries + 1, entries)
	table.move(counters, 1, #counters, #entries + 1, entries)
	local placedCounters: { { at: number, placement: Placement } } = {}
	for _, entry in entries do
		if type(entry) ~= "table" or type(entry.itemId) ~= "string" then
			continue -- junk: nothing anyone paid for
		end
		local item = catalog[entry.itemId]
		if item == nil or (#clean >= maxItems and item.lane == nil) then
			table.insert(dropped, entry)
			continue
		end
		local kind = BuildGrid.kindOf(catalog, entry.itemId)
		local count = counts[kind] or 0
		if item.maxCount ~= nil and count >= item.maxCount then
			table.insert(dropped, entry)
			continue
		end
		-- A height it can't stand at any more (D-049) puts it back down.
		local lift = if entry.lift ~= 0 and BuildGrid.isLift(item, entry.lift) then entry.lift else nil
		local placement: Placement = {
			placedId = 0,
			itemId = entry.itemId,
			x = entry.x,
			z = entry.z,
			rotation = entry.rotation,
			level = if entry.level == 0 then nil else entry.level,
			lift = lift,
			-- A height it can't be any more (D-053) gives it its own.
			tall = if BuildGrid.isTall(item, entry.tall, lift) then entry.tall else nil,
			gift = if entry.gift == true then true else nil, -- a starter piece stays one (D-056)
		}
		if not BuildGrid.check(params, catalog, context, placement, nil) then
			if item.lane then
				local place = BuildGrid.nearestFit(params, catalog, context, placement)
					or keptInside(params, item, placement)
				if place == nil then
					table.insert(dropped, entry) -- junk where its place should be
					continue
				end
				if
					place.x ~= placement.x
					or place.z ~= placement.z
					or place.rotation ~= placement.rotation
				then
					moved += 1
				end
				placement = place
			else
				-- On top of a wall that isn't there any more (D-053): down on the floor, if it fits.
				if not BuildGrid.isOnTop(item, placement) then
					table.insert(dropped, entry)
					continue
				end
				placement.lift = nil
				if not BuildGrid.check(params, catalog, context, placement, nil) then
					table.insert(dropped, entry)
					continue
				end
			end
		end
		if cleanPaint and item.paintable then
			placement.color, placement.finish = cleanPaint(entry.color, entry.finish)
		end
		local id = entry.placedId
		if isWhole(id) and id > 0 and not usedIds[id] then
			placement.placedId = id
			usedIds[id] = true
			maxId = math.max(maxId, id)
		else
			table.insert(needsId, placement)
		end
		counts[kind] = count + 1
		BuildGrid.occupy(params, catalog, context.occupancy, placement)
		if item.lane then
			table.insert(placedCounters, { at = savedAt[entry], placement = placement })
		else
			table.insert(clean, placement)
		end
	end
	-- The counters go back to where the save had them in its list.
	table.sort(placedCounters, function(a, b): boolean
		return a.at < b.at
	end)
	for _, counter in placedCounters do
		table.insert(clean, math.min(counter.at, #clean + 1), counter.placement)
	end
	for _, placement in needsId do
		maxId += 1
		placement.placedId = maxId
	end
	return clean, maxId + 1, dropped, moved
end

-- What to give back for saved items an update no longer allows (D-076),
-- `dropped` as `sanitize` returns them and `kept` the layout it kept: what
-- each cost, counted as if bought again after the ones kept, so an item
-- whose price rises with each one (screens) gets back its dearest. An item
-- the catalog no longer has gets back its price in `retired` (an item
-- taken out of the catalog keeps its price there), or nothing when it has
-- none. Nothing for a starter piece (a gift, D-056).
function BuildGrid.dropRefund(
	catalog: Catalog,
	kept: { Placement },
	dropped: { any },
	retired: { [string]: number }?
): number
	local counts: { [string]: number } = {}
	local total = 0
	for _, entry in dropped do
		if entry.gift == true then
			continue
		end
		local item = catalog[entry.itemId]
		if item == nil then
			local price = if retired then retired[entry.itemId] else nil
			if type(price) == "number" and price > 0 then
				total += price
			end
			continue
		end
		local kind = BuildGrid.kindOf(catalog, entry.itemId)
		local owned = counts[kind] or BuildGrid.countKind(catalog, kept, entry.itemId)
		total += BuildGrid.priceFor(item, owned) or item.price
		counts[kind] = owned + 1
	end
	return total
end

-- Turns a starter layout into placements with ids firstId, firstId + 1, ...,
-- in the paint and height each comes in. Every one is a gift (D-056).
function BuildGrid.fromStarter(starter: { StarterEntry }, firstId: number): ({ Placement }, number)
	local layout: { Placement } = {}
	local nextId = firstId
	for _, entry in starter do
		table.insert(layout, {
			placedId = nextId,
			itemId = entry.itemId,
			x = entry.x,
			z = entry.z,
			rotation = entry.rotation,
			color = entry.color,
			finish = entry.finish,
			tall = entry.tall,
			gift = true,
		})
		nextId += 1
	end
	return layout, nextId
end

-- Makes sure the layout has each item in `requiredIds` (the counters), in
-- any of its styles (D-043). A missing one goes back to its starter spot if
-- that is free, else the first free spot on owned land. Returns the layout
-- and the next free placedId.
function BuildGrid.ensureRequired(
	params: Params,
	catalog: Catalog,
	layout: { Placement },
	requiredIds: { string },
	starter: { StarterEntry },
	owned: { [string]: boolean },
	reserved: { [number]: boolean },
	nextId: number
): ({ Placement }, number)
	for _, itemId in requiredIds do
		if catalog[itemId] == nil or BuildGrid.countKind(catalog, layout, itemId) > 0 then
			continue
		end
		local context: Context = {
			owned = owned,
			occupancy = BuildGrid.occupancy(params, catalog, layout),
			reserved = reserved,
		}
		local found: Placement? = nil
		for _, entry in starter do
			if entry.itemId == itemId then
				local candidate: Placement = {
					placedId = nextId,
					itemId = itemId,
					x = entry.x,
					z = entry.z,
					rotation = entry.rotation,
				}
				if BuildGrid.check(params, catalog, context, candidate, nil) then
					found = candidate
					break
				end
			end
		end
		if found == nil then
			for _, rotation in { 2, 0, 1, 3 } do
				for z = 0, params.rows - 1 do
					for x = 0, params.cols - 1 do
						local candidate: Placement =
							{ placedId = nextId, itemId = itemId, x = x, z = z, rotation = rotation }
						if BuildGrid.check(params, catalog, context, candidate, nil) then
							found = candidate
							break
						end
					end
					if found then
						break
					end
				end
				if found then
					break
				end
			end
		end
		if found then
			table.insert(layout, found)
			nextId += 1
		end
	end
	return layout, nextId
end

-- DRAGS: EASIER BUILDING (D-031, docs/10-EASIER-BUILDING.md) ------------------
--
-- A drag lays many items at once: a line of walls or seats, or an area of
-- floor. These work out what a drag lays; the client draws it and the server
-- checks the request with `fitMany`, item after item, exactly like single
-- placements. Nothing here is trusted: it only proposes.

-- The parts of BuildCatalog.tools the drags use.
export type DragTools = {
	batchMax: number,
	line: { [string]: "follow" | "copy" },
	lineFill: { [string]: { string } },
	area: { [string]: { big: string, small: string } },
	swap: { [string]: boolean },
	room: string, -- the wall piece the room tool builds with (slice 2)
}

export type Axis = "x" | "z"

-- What a batch of new items comes to (`fitMany`).
export type Fit = {
	ok: { Placement }, -- what can be built, in the order asked
	prices: { number }, -- what each of `ok` costs (an undo gives back exactly that)
	reasons: { [number]: string }, -- index in the request -> why that one can't
	total: number, -- what the ok ones cost together
}

-- A drag from one cell to another runs along X when it went at least as far
-- across as front to back, else along Z.
function BuildGrid.dragAxis(fromX: number, fromZ: number, toX: number, toZ: number): Axis
	return if math.abs(toX - fromX) >= math.abs(toZ - fromZ) then "x" else "z"
end

-- How a drag lays `itemId`: "line", "area" (floors), or nil (one at a time).
function BuildGrid.dragKind(tools: DragTools, itemId: string): ("line" | "area")?
	if tools.area[itemId] ~= nil then
		return "area"
	end
	if tools.line[itemId] ~= nil then
		return "line"
	end
	return nil
end

-- May a drag's request hold `itemId`? Line items, what closes a wall line,
-- and floor tiles; never counters or screens.
function BuildGrid.dragsAllow(tools: DragTools, itemId: string): boolean
	if tools.line[itemId] ~= nil or tools.area[itemId] ~= nil then
		return true
	end
	for _, fillers in tools.lineFill do
		if table.find(fillers, itemId) then
			return true
		end
	end
	return false
end

-- Free for a wall line on the context's level: on the plot, with no item,
-- line space, stair space or kept-clear cell on it. Floor tiles don't
-- count: walls stand on them.
local function freeForLine(params: Params, context: Context, x: number, z: number): boolean
	if x < 0 or z < 0 or x >= params.cols or z >= params.rows then
		return false
	end
	local level = context.level or 0
	local index = BuildGrid.cellIndex(params, x, z, level)
	local occupancy = context.occupancy
	return occupancy.items[index] == nil
		and occupancy.overhead[index] == nil -- a raised sign or light over it (D-049)
		and occupancy.lanes[index] == nil
		and occupancy.wells[index] == nil
		and occupancy.landings[index] == nil
		and (level ~= 0 or context.reserved[index] == nil)
end

-- What a drag lays in a line, first item first, at most `tools.batchMax`.
-- (fromX, fromZ) is the cell where the drag began, (toX, toZ) the one under
-- the pointer now.
-- "follow" items (wall pieces) run from the first cell to the pointer,
-- turned along the line (`rotation` is kept when it already runs that way).
-- Taken cells are skipped, so drawing over a wall only fills its gaps, and
-- each free stretch is closed with `tools.lineFill` (a Short Wall, then a
-- Pillar), so a drawn room has no holes.
-- "copy" items (seats, decor) are laid side by side from the ghost's spot,
-- turned the way `rotation` says, as many as reach the pointer.
function BuildGrid.lineOf(
	params: Params,
	catalog: Catalog,
	tools: DragTools,
	context: Context,
	itemId: string,
	rotation: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number
): { Placement }
	local out: { Placement } = {}
	local item = catalog[itemId]
	local kind = tools.line[itemId]
	if item == nil or kind == nil or not BuildGrid.isRotation(rotation) then
		return out
	end
	local axis = BuildGrid.dragAxis(fromX, fromZ, toX, toZ)
	local first = if axis == "x" then fromX else fromZ
	local last = if axis == "x" then toX else toZ
	local step = if last >= first then 1 else -1
	if kind == "copy" then
		local w, d = BuildGrid.size(item, rotation)
		local ax, az = BuildGrid.anchorAt(item, rotation, fromX, fromZ)
		local size = if axis == "x" then w else d
		local count = math.min(math.abs(last - first) // size + 1, tools.batchMax)
		for k = 0, count - 1 do
			local offset = k * size * step
			table.insert(out, {
				placedId = 0,
				itemId = itemId,
				x = if axis == "x" then ax + offset else ax,
				z = if axis == "z" then az + offset else az,
				rotation = rotation,
				level = context.level,
			})
		end
		return out
	end
	local turn = if axis == "x"
		then (if rotation % 2 == 0 then rotation else 0)
		else (if rotation % 2 == 1 then rotation else 1)
	local pieces: { string } = { itemId }
	local fills: { string } = tools.lineFill[itemId] or {}
	for _, fillId in fills do
		if catalog[fillId] ~= nil then
			table.insert(pieces, fillId)
		end
	end
	local fixed = if axis == "x" then fromZ else fromX
	local function free(along: number): boolean
		if axis == "x" then
			return freeForLine(params, context, along, fixed)
		end
		return freeForLine(params, context, fixed, along)
	end
	local function within(along: number): boolean
		return if step > 0 then along <= last else along >= last
	end
	local cell = first
	while within(cell) do
		if not free(cell) then
			cell += step
			continue
		end
		-- A free stretch starts here: how far does it reach (up to the pointer)?
		local length = 0
		local probe = cell
		while within(probe) and free(probe) do
			length += 1
			probe += step
		end
		-- The biggest piece that fits, again and again, then the fillers.
		local laid = 0
		for _, pieceId in pieces do
			local size = catalog[pieceId].width -- along the line once turned
			while length - laid >= size do
				if #out >= tools.batchMax then
					return out
				end
				local start = cell + laid * step -- this piece's first cell, in drag order
				local low = if step > 0 then start else start - size + 1
				table.insert(out, {
					placedId = 0,
					itemId = pieceId,
					x = if axis == "x" then low else fixed,
					z = if axis == "z" then low else fixed,
					rotation = turn,
					level = context.level,
				})
				laid += size
			end
		end
		cell = probe
	end
	return out
end

-- What a drag lays as an area of floor, at most `tools.batchMax` tiles: the
-- whole small tiles (on the plot's 2-cell grid) from the one under the cell
-- where the drag began to the one under the pointer, with a big tile
-- wherever a whole one fits on free floor and small tiles round them. Cells
-- that already have floor are left as they are.
function BuildGrid.areaOf(
	params: Params,
	catalog: Catalog,
	tools: DragTools,
	context: Context,
	itemId: string,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number
): { Placement }
	local out: { Placement } = {}
	local pair = tools.area[itemId]
	local big = if pair then catalog[pair.big] else nil
	local small = if pair then catalog[pair.small] else nil
	if pair == nil or big == nil or small == nil then
		return out
	end
	local sw, sd = small.width, small.depth
	local lowX, highX = math.min(fromX, toX), math.max(fromX, toX)
	local lowZ, highZ = math.min(fromZ, toZ), math.max(fromZ, toZ)
	local x0 = math.max(lowX - lowX % sw, 0)
	local x1 = math.min(highX - highX % sw + sw, params.cols)
	local z0 = math.max(lowZ - lowZ % sd, 0)
	local z1 = math.min(highZ - highZ % sd + sd, params.rows)
	local covered: { [number]: boolean } = {}
	local function add(candidate: Placement, rect: Rect): boolean
		if #out >= tools.batchMax then
			return false
		end
		if not BuildGrid.check(params, catalog, context, candidate, nil) then
			return true -- taken or not yours: try the next one
		end
		table.insert(out, candidate)
		for z = rect.z0, rect.z1 - 1 do
			for x = rect.x0, rect.x1 - 1 do
				covered[BuildGrid.cellIndex(params, x, z)] = true
			end
		end
		return true
	end
	local bw, bd = big.width, big.depth
	local z = z0
	while z + bd <= z1 do
		local x = x0
		while x + bw <= x1 do
			local candidate: Placement =
				{ placedId = 0, itemId = pair.big, x = x, z = z, rotation = 0, level = context.level }
			if not add(candidate, BuildGrid.footprint(big, candidate)) then
				return out
			end
			x += bw
		end
		z += bd
	end
	z = z0
	while z + sd <= z1 do
		local x = x0
		while x + sw <= x1 do
			local candidate: Placement =
				{ placedId = 0, itemId = pair.small, x = x, z = z, rotation = 0, level = context.level }
			local rect = BuildGrid.footprint(small, candidate)
			local free = true
			for cz = rect.z0, rect.z1 - 1 do
				for cx = rect.x0, rect.x1 - 1 do
					if covered[BuildGrid.cellIndex(params, cx, cz)] then
						free = false
					end
				end
			end
			if free and not add(candidate, rect) then
				return out
			end
			x += sw
		end
		z += sd
	end
	return out
end

-- What the room tool lays (D-031 slice 2): walls all round the rectangle
-- from cell (fromX, fromZ), where the drag began, to (toX, toZ), both
-- corners inside it. Each side is a wall line like a drawn one (`lineOf`
-- with `itemId`): taken cells are skipped, so a room drawn against a wall
-- uses it, and gaps close with a Short Wall, then a Pillar. The sides run
-- round from the corner where the drag began, so a room short on cash is
-- built from there with no hole. The two sides along X hold the corners,
-- so no cell is laid twice. A rectangle one cell thin is just a line. At
-- most `tools.batchMax` pieces.
function BuildGrid.roomOf(
	params: Params,
	catalog: Catalog,
	tools: DragTools,
	context: Context,
	itemId: string,
	rotation: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number
): { Placement }
	if tools.line[itemId] ~= "follow" then
		return {}
	end
	if fromX == toX or fromZ == toZ then
		return BuildGrid.lineOf(params, catalog, tools, context, itemId, rotation, fromX, fromZ, toX, toZ)
	end
	local stepZ = if toZ > fromZ then 1 else -1
	-- Round from the corner where the drag began: along X, then the far
	-- side along Z (corners left out), back along X, and home along Z.
	local sides: { { number } } = {
		{ fromX, fromZ, toX, fromZ },
		{ toX, fromZ + stepZ, toX, toZ - stepZ },
		{ toX, toZ, fromX, toZ },
		{ fromX, toZ - stepZ, fromX, fromZ + stepZ },
	}
	local out: { Placement } = {}
	for index, side in sides do
		local x0, z0, x1, z1 = side[1], side[2], side[3], side[4]
		-- A room two cells deep has nothing left between its corners.
		local empty = (index == 2 or index == 4) and (toZ - fromZ) * stepZ < 2
		if not empty then
			-- Walls face the same way whichever way the room was drawn.
			local turn = if index == 2 or index == 4 then 1 else 0
			for _, piece in BuildGrid.lineOf(params, catalog, tools, context, itemId, turn, x0, z0, x1, z1) do
				if #out >= tools.batchMax then
					return out
				end
				table.insert(out, piece)
			end
		end
	end
	return out
end

-- Can the cinema take `entries` (new items, placedId 0), one after another?
-- The same checks as one placement, in the same order (the cinema's limits,
-- the spot, the cash), each against the layout plus the ones before it.
-- Once the cash runs out, every entry after that is out too, even a cheaper
-- one: a line is built from its start, never with a hole in the middle.
-- The server builds a request only when every entry is ok.
function BuildGrid.fitMany(
	params: Params,
	catalog: Catalog,
	context: Context,
	layout: { Placement },
	entries: { Placement },
	ownedTiles: number,
	maxItems: number,
	cash: number
): Fit
	local working = table.clone(layout)
	local occupancy = cloneOccupancy(context.occupancy)
	local scratch: Context = table.clone(context)
	scratch.occupancy = occupancy
	local fit: Fit = { ok = {}, prices = {}, reasons = {}, total = 0 }
	local broke = false -- the cash ran out at an earlier entry
	for index, entry in entries do
		local item = catalog[entry.itemId]
		local reason: string? = nil
		if item == nil then
			reason = "Invalid"
		else
			local canAdd, addReason = BuildGrid.canAdd(catalog, working, entry.itemId, ownedTiles, maxItems)
			if not canAdd then
				reason = addReason
			else
				local fits, spotReason = BuildGrid.check(params, catalog, scratch, entry, nil)
				if not fits then
					reason = spotReason
				else
					local price =
						BuildGrid.priceFor(item, BuildGrid.countKind(catalog, working, entry.itemId))
					if price == nil then
						reason = "LimitReached"
					elseif broke or fit.total + price > cash then
						broke = true
						reason = "TooExpensive"
					else
						fit.total += price
						table.insert(working, entry)
						BuildGrid.occupy(params, catalog, occupancy, entry)
						table.insert(fit.ok, entry)
						table.insert(fit.prices, price)
					end
				end
			end
		end
		if reason then
			fit.reasons[index] = reason
		end
	end
	return fit
end

-- Can `itemId` take the place of `placed`? Two wall pieces that swap
-- (tools.swap, D-031): a Doorway into a Wall, say. Or two styles of one
-- item (D-043): a Glass Booth into the Ticket Booth. Always the same size.
function BuildGrid.canSwap(catalog: Catalog, tools: DragTools, placed: Placement, itemId: string): boolean
	local from = catalog[placed.itemId]
	local to = catalog[itemId]
	if from == nil or to == nil or placed.itemId == itemId then
		return false
	end
	if from.width ~= to.width or from.depth ~= to.depth then
		return false
	end
	local styles = from.styleOf ~= nil and from.styleOf == to.styleOf
	return styles or (tools.swap[placed.itemId] == true and tools.swap[itemId] == true)
end

-- What a swap costs: the new piece's price less the old one's full price
-- (below zero: money back). nil when there is no next one of `itemId`.
-- Two styles of one kind are priced at the same place on its ladder (the
-- count stays), so swapping back always gives back what it cost. A starter
-- piece (D-056) was free, so it takes nothing off: the new one costs its
-- full price, and it is bought, not a gift.
function BuildGrid.swapPrice(
	catalog: Catalog,
	layout: { Placement },
	placed: Placement,
	itemId: string
): number?
	local from = catalog[placed.itemId]
	local to = catalog[itemId]
	if from == nil or to == nil then
		return nil
	end
	local others = math.max(BuildGrid.countKind(catalog, layout, placed.itemId) - 1, 0)
	local sameKind = BuildGrid.kindOf(catalog, placed.itemId) == BuildGrid.kindOf(catalog, itemId)
	local newCount = if sameKind then others else BuildGrid.countKind(catalog, layout, itemId)
	local newPrice = BuildGrid.priceFor(to, newCount)
	if newPrice == nil then
		return nil
	end
	if placed.gift then
		return newPrice
	end
	local oldPrice = BuildGrid.priceFor(from, others)
	return newPrice - (oldPrice or from.price)
end

-- The placed piece on cell (x, z) that `itemId` can swap into, if any: a
-- wall piece (tools.swap) or another style of its kind (D-043).
function BuildGrid.swapTargetAt(
	params: Params,
	catalog: Catalog,
	tools: DragTools,
	context: Context,
	layout: { Placement },
	itemId: string,
	x: number,
	z: number
): Placement?
	local item = catalog[itemId]
	if item == nil or (tools.swap[itemId] ~= true and item.styleOf == nil) then
		return nil
	end
	if x < 0 or z < 0 or x >= params.cols or z >= params.rows then
		return nil
	end
	local owner = context.occupancy.items[BuildGrid.cellIndex(params, x, z, context.level)]
	if owner == nil then
		return nil
	end
	local placed = BuildGrid.find(layout, owner)
	if placed and BuildGrid.canSwap(catalog, tools, placed, itemId) then
		return placed
	end
	return nil
end

-- UNDO (D-031, docs/10-EASIER-BUILDING.md) ----------------------------------
--
-- The server remembers each player's last build actions (BuildJournal) and
-- takes back the newest when they press UNDO. Taking one back is checked like
-- any request, against the cinema as it is now: `undoPlan` says what it
-- changes, or why it can't. Money always goes back exactly: a place gives
-- back what it cost, a sale is bought back for what it gave.

-- One build action, as the journal keeps it. Items are copies, named by
-- placedId; one that comes back (a sale or a swap taken back) gets a new id
-- (D-027) and the journal follows it (BuildJournal.remap).
export type UndoStep = {
	kind: string, -- "place" (one item or a whole drag), "move", "sell", "paint" or "swap"
	before: { Placement }, -- move: where it was; sell: what was sold; paint: each one's paint before; swap: the piece taken out
	after: { Placement }, -- place: what was placed; move: where it went; swap: the piece put in
	paid: { number }, -- place: what each item in `after` cost
	cash: number, -- sell: what the sale gave; swap: what it cost (below 0: money came back)
}

-- What taking one back changes, applied by the server in this order: the
-- cash, then `remove`, `restore` (items that stay, moved or painted back) and
-- `add` (items that come back, each with a new id; `placedId` here is the old
-- one, so the journal can follow it).
export type UndoPlan = {
	cash: number, -- what the player gets back; below 0: what it costs them
	remove: { number },
	restore: { Placement },
	add: { Placement },
	count: number, -- items it takes back (for the message)
}

local function copyPlacement(placement: Placement): Placement
	return {
		placedId = placement.placedId,
		itemId = placement.itemId,
		x = placement.x,
		z = placement.z,
		rotation = placement.rotation,
		color = placement.color,
		finish = placement.finish,
		level = placement.level,
		lift = placement.lift,
		tall = placement.tall,
		gift = placement.gift, -- a starter piece taken back is still one (D-056)
	}
end

-- The item the journal names, if it is still in the cinema as the same item.
local function stillThere(layout: { Placement }, recorded: Placement): Placement?
	local current = BuildGrid.find(layout, recorded.placedId)
	if current and current.itemId == recorded.itemId then
		return current
	end
	return nil
end

-- What undoing `step` changes in the cinema as it is now (`context` and
-- `layout`), or nil and a reason code: "CantUndo" when it doesn't add up any
-- more (an item is gone or its spot is taken). The cash is the caller's to
-- check: an undo that costs money (buying a sale back) needs `-plan.cash`.
function BuildGrid.undoPlan(
	params: Params,
	catalog: Catalog,
	context: Context,
	layout: { Placement },
	step: UndoStep,
	maxItems: number
): (UndoPlan?, string?)
	local plan: UndoPlan = { cash = 0, remove = {}, restore = {}, add = {}, count = 0 }
	if step.kind == "place" then
		-- Sell them all back at full price (the last of a counter or screen stays).
		local working = table.clone(layout)
		for index, recorded in step.after do
			local current = stillThere(working, recorded)
			if current == nil or step.paid[index] == nil then
				return nil, "CantUndo"
			end
			local canSell = BuildGrid.canSell(catalog, working, current.itemId)
			if not canSell then
				return nil, "CantUndo"
			end
			-- Nor a wall something was put on top of since (D-053).
			if BuildGrid.holdsUp(params, catalog, context.occupancy, current) then
				return nil, "CantUndo"
			end
			local _, at = BuildGrid.find(working, current.placedId)
			if at then
				table.remove(working, at)
			end
			table.insert(plan.remove, current.placedId)
			plan.cash += step.paid[index]
		end
		plan.count = #plan.remove
	elseif step.kind == "move" then
		local before = step.before[1]
		local current = if before then stillThere(layout, before) else nil
		if before == nil or current == nil then
			return nil, "CantUndo"
		end
		local back = copyPlacement(current)
		back.x, back.z, back.rotation, back.level = before.x, before.z, before.rotation, before.level
		back.lift, back.tall = before.lift, before.tall -- as high and as tall as it was (D-049, D-053)
		if
			not BuildGrid.check(params, catalog, context, back, current.placedId)
			or BuildGrid.holdsUp(params, catalog, context.occupancy, current, back)
		then
			return nil, "CantUndo"
		end
		table.insert(plan.restore, back)
		plan.count = 1
	elseif step.kind == "sell" then
		-- Buy it back where it was, for what the sale gave.
		local sold = step.before[1]
		local item = if sold then catalog[sold.itemId] else nil
		if sold == nil or item == nil or BuildGrid.find(layout, sold.placedId) ~= nil then
			return nil, "CantUndo"
		end
		local count = BuildGrid.countKind(catalog, layout, sold.itemId)
		if #layout >= maxItems or (item.maxCount ~= nil and count >= item.maxCount) then
			return nil, "CantUndo"
		end
		if not BuildGrid.check(params, catalog, context, sold, nil) then
			return nil, "CantUndo"
		end
		table.insert(plan.add, copyPlacement(sold))
		plan.cash = -step.cash
		plan.count = 1
	elseif step.kind == "paint" then
		for _, before in step.before do
			local current = stillThere(layout, before)
			if current then
				local back = copyPlacement(current)
				back.color, back.finish = before.color, before.finish
				table.insert(plan.restore, back)
			end
		end
		if #plan.restore == 0 then
			return nil, "CantUndo"
		end
		plan.count = #plan.restore
	elseif step.kind == "swap" then
		-- Put the old piece back where the new one stands, and the money back.
		local out = step.before[1]
		local put = step.after[1]
		local current = if put then stillThere(layout, put) else nil
		if out == nil or current == nil or catalog[out.itemId] == nil then
			return nil, "CantUndo"
		end
		local back = copyPlacement(out)
		back.x, back.z, back.rotation, back.level = current.x, current.z, current.rotation, current.level
		if
			not BuildGrid.check(params, catalog, context, back, current.placedId)
			or BuildGrid.holdsUp(params, catalog, context.occupancy, current, back)
		then
			return nil, "CantUndo"
		end
		table.insert(plan.remove, current.placedId)
		table.insert(plan.add, back)
		plan.cash = step.cash
		plan.count = 1
	else
		return nil, "CantUndo"
	end
	return plan, nil
end

-- Makes `plan` happen to `layout` (not to the cash or the models): removes,
-- puts back, then adds the items that come back with new ids from
-- `nextPlacedId`. Returns the next free id and the items added, in the order
-- of `plan.add`.
function BuildGrid.applyUndo(
	layout: { Placement },
	plan: UndoPlan,
	nextPlacedId: number
): (number, { Placement })
	for _, placedId in plan.remove do
		local _, index = BuildGrid.find(layout, placedId)
		if index then
			table.remove(layout, index)
		end
	end
	for _, back in plan.restore do
		local _, index = BuildGrid.find(layout, back.placedId)
		if index then
			layout[index] = copyPlacement(back)
		end
	end
	local added: { Placement } = {}
	for _, back in plan.add do
		local placement = copyPlacement(back)
		placement.placedId = nextPlacedId
		nextPlacedId += 1
		table.insert(layout, placement)
		table.insert(added, placement)
	end
	return nextPlacedId, added
end

return BuildGrid
