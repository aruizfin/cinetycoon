--!strict
-- Pure rules for a cinema plot's land (Decisions D-016, D-017).
--
-- A plot is a grid of square land tiles. Tile (col, row): col 1 is the -X
-- edge, row 1 is the front (-Z, the street side). Everyone starts owning
-- `startTiles`; more tiles are bought one at a time with cash, and only
-- next to land you already own. Each purchase costs more than the last.
--
-- Positions here are LOCAL to the plot: (0, 0) is the plot's centre.
-- The save stores only PURCHASED tile keys ("col,row"); start tiles come from
-- Config, so changing them later never breaks old saves.

local LandGrid = {}

export type Tile = { col: number, row: number }

export type Params = {
	cols: number,
	rows: number,
	tileSize: number, -- studs per tile side
	startTiles: { Tile },
	prices: { number }, -- what the 1st, 2nd, 3rd ... purchased tile costs
}

export type Owned = { [string]: boolean } -- tile key -> true

function LandGrid.key(col: number, row: number): string
	return `{col},{row}`
end

-- "3,2" -> 3, 2. Returns nil for anything that is not two whole numbers.
function LandGrid.parseKey(key: string): (number?, number?)
	local colText, rowText = string.match(key, "^(%d+),(%d+)$")
	if colText == nil or rowText == nil then
		return nil, nil
	end
	return tonumber(colText), tonumber(rowText)
end

function LandGrid.isInside(params: Params, col: number, row: number): boolean
	return col >= 1
		and col <= params.cols
		and row >= 1
		and row <= params.rows
		and col % 1 == 0
		and row % 1 == 0
end

-- Cleans purchased keys loaded from a save: drops junk, duplicates, tiles
-- outside the grid and start tiles (they are owned anyway).
function LandGrid.sanitize(params: Params, purchased: { any }): { string }
	local start: Owned = {}
	for _, tile in params.startTiles do
		start[LandGrid.key(tile.col, tile.row)] = true
	end
	local seen: Owned = {}
	local clean: { string } = {}
	for _, value in purchased do
		if type(value) == "string" then
			local col, row = LandGrid.parseKey(value)
			if col and row and LandGrid.isInside(params, col, row) then
				local key = LandGrid.key(col, row)
				if not seen[key] and not start[key] then
					seen[key] = true
					table.insert(clean, key)
				end
			end
		end
	end
	return clean
end

-- How many bought tiles a save holds that the grid no longer has (D-076):
-- the ones `sanitize` leaves out for being outside it. Junk, repeats and
-- start tiles don't count: nothing was lost with them.
function LandGrid.lostTiles(params: Params, purchased: { any }): number
	local start: Owned = {}
	for _, tile in params.startTiles do
		start[LandGrid.key(tile.col, tile.row)] = true
	end
	local seen: Owned = {}
	local lost = 0
	for _, value in purchased do
		if type(value) ~= "string" then
			continue
		end
		local col, row = LandGrid.parseKey(value)
		if col == nil or row == nil then
			continue
		end
		local key = LandGrid.key(col, row)
		if not seen[key] and not start[key] and not LandGrid.isInside(params, col, row) then
			lost += 1
		end
		seen[key] = true
	end
	return lost
end

-- What `lost` tiles cost (D-076), counted as if bought after the `kept`
-- ones: each tile costs more than the one before, so these are the dearest.
function LandGrid.lostTilesRefund(params: Params, kept: number, lost: number): number
	local total = 0
	for index = 0, lost - 1 do
		total += LandGrid.nextCost(params, kept + index)
	end
	return total
end

-- Every tile the player owns: start tiles plus purchased ones.
function LandGrid.owned(params: Params, purchased: { string }): Owned
	local owned: Owned = {}
	for _, tile in params.startTiles do
		owned[LandGrid.key(tile.col, tile.row)] = true
	end
	for _, key in purchased do
		owned[key] = true
	end
	return owned
end

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function LandGrid.touchesOwned(owned: Owned, col: number, row: number): boolean
	for _, offset in NEIGHBOURS do
		if owned[LandGrid.key(col + offset[1], row + offset[2])] then
			return true
		end
	end
	return false
end

-- Price of the next tile, given how many have been purchased so far. Past
-- the list (a save with more tiles than the grid holds now) it stays at the
-- last price.
function LandGrid.nextCost(params: Params, purchasedCount: number): number
	local prices = params.prices
	return prices[math.min(purchasedCount + 1, #prices)]
end

-- Can this tile be bought right now? Returns (true, nil) or (false, reason).
function LandGrid.canBuy(params: Params, owned: Owned, col: number, row: number): (boolean, string?)
	if not LandGrid.isInside(params, col, row) then
		return false, "outside"
	end
	if owned[LandGrid.key(col, row)] then
		return false, "owned"
	end
	if not LandGrid.touchesOwned(owned, col, row) then
		return false, "not next to your land"
	end
	return true, nil
end

-- Every tile that can be bought right now, in a stable order.
function LandGrid.buyable(params: Params, owned: Owned): { Tile }
	local tiles: { Tile } = {}
	for row = 1, params.rows do
		for col = 1, params.cols do
			if LandGrid.canBuy(params, owned, col, row) then
				table.insert(tiles, { col = col, row = row })
			end
		end
	end
	return tiles
end

-- Local (x, z) of a tile's centre.
function LandGrid.tileCenter(params: Params, col: number, row: number): (number, number)
	local halfWidth = params.cols * params.tileSize / 2
	local halfDepth = params.rows * params.tileSize / 2
	return -halfWidth + (col - 0.5) * params.tileSize, -halfDepth + (row - 0.5) * params.tileSize
end

-- The tile under a local (x, z) position, or nil off the plot.
function LandGrid.tileAt(params: Params, x: number, z: number): (number?, number?)
	local col = math.floor((x + params.cols * params.tileSize / 2) / params.tileSize) + 1
	local row = math.floor((z + params.rows * params.tileSize / 2) / params.tileSize) + 1
	if not LandGrid.isInside(params, col, row) then
		return nil, nil
	end
	return col, row
end

-- FLOORS (docs/16-FLOORS.md, D-037) ---------------------------------------------
--
-- A floor tile is bought over a land tile on a level other than the ground:
-- on level 1 (Floor 2) over land you own, higher up over the floor tile
-- right below; on level -1 (the basement) under land you own, deeper down
-- under the basement tile right above. The save keeps them as
-- "col,row,level" keys (BuildGrid.upperKey), and each level has one price.

export type Floors = { [string]: boolean } -- "col,row,level" -> true

-- Whole tiles: columns col0 to col1 - 1, rows row0 to row1 - 1.
export type TileRect = { col0: number, row0: number, col1: number, row1: number }

function LandGrid.floorKey(col: number, row: number, level: number): string
	return `{col},{row},{level}`
end

-- "3,2,1" -> 3, 2, 1 and "3,2,-1" -> 3, 2, -1. Nil for anything that is
-- not three whole numbers.
function LandGrid.parseFloorKey(key: string): (number?, number?, number?)
	local colText, rowText, levelText = string.match(key, "^(%d+),(%d+),(%-?%d+)$")
	if colText == nil or rowText == nil or levelText == nil then
		return nil, nil, nil
	end
	return tonumber(colText), tonumber(rowText), tonumber(levelText)
end

-- Can the floor tile over (col, row) on `level` be bought now, with floors
-- from `bottom` (nil: 0, no basement) up to `top`? Returns (true, nil) or
-- (false, reason).
function LandGrid.canBuyFloor(
	params: Params,
	owned: Owned,
	floors: Floors,
	col: number,
	row: number,
	level: number,
	top: number,
	bottom: number?
): (boolean, string?)
	if
		not LandGrid.isInside(params, col, row)
		or level % 1 ~= 0
		or level == 0
		or level < (bottom or 0)
		or level > top
	then
		return false, "outside"
	end
	if floors[LandGrid.floorKey(col, row, level)] then
		return false, "owned"
	end
	-- Next to the ground it hangs on land you own; further out, on the
	-- floor tile one level nearer the ground.
	local nearer = if level > 0 then level - 1 else level + 1
	local held = if nearer == 0
		then owned[LandGrid.key(col, row)] == true
		else floors[LandGrid.floorKey(col, row, nearer)] == true
	if not held then
		return false, if level > 0 then "nothing under it" else "nothing over it"
	end
	return true, nil
end

-- What a floor tile on `level` costs (`prices[level]`), nil for a level
-- with no price.
function LandGrid.floorCost(prices: { [number]: number }, level: number): number?
	return prices[level]
end

-- The levels floors are bought on, nearest the ground first (each one
-- hangs on the one before it): 1, 2, .. top, then -1, -2, .. bottom.
function LandGrid.floorLevels(top: number, bottom: number?): { number }
	local levels: { number } = {}
	for level = 1, top do
		table.insert(levels, level)
	end
	for level = -1, bottom or 0, -1 do
		table.insert(levels, level)
	end
	return levels
end

-- Cleans floor keys loaded from a save: drops junk, duplicates, tiles
-- outside the grid or past `top` / `bottom`, and any tile with nothing
-- holding it (a floor over land no longer owned, or over a floor dropped
-- below it).
function LandGrid.sanitizeFloors(
	params: Params,
	saved: { any },
	owned: Owned,
	top: number,
	bottom: number?
): { string }
	local low = bottom or 0
	local byLevel: { [number]: { string } } = {}
	for _, value in saved do
		if type(value) == "string" then
			local col, row, level = LandGrid.parseFloorKey(value)
			if
				col
				and row
				and level
				and level ~= 0
				and level >= low
				and level <= top
				and LandGrid.isInside(params, col, row)
			then
				local list = byLevel[level] or {}
				byLevel[level] = list
				table.insert(list, LandGrid.floorKey(col, row, level))
			end
		end
	end
	local kept: Floors = {}
	local clean: { string } = {}
	local none: { string } = {}
	for _, level in LandGrid.floorLevels(top, low) do
		for _, key in byLevel[level] or none do
			local col, row = LandGrid.parseFloorKey(key)
			if col and row and LandGrid.canBuyFloor(params, owned, kept, col, row, level, top, low) then
				kept[key] = true
				table.insert(clean, key)
			end
		end
	end
	return clean
end

-- The floor tiles a save holds that `sanitizeFloors` left out (D-076), as
-- (how many, what they cost at `prices[level]`). Junk and repeats don't
-- count; a level with no price any more gives back nothing.
function LandGrid.lostFloors(
	saved: { any },
	clean: { string },
	prices: { [number]: number }
): (number, number)
	local kept: Floors = LandGrid.floorSet(clean)
	local seen: Floors = {}
	local count, total = 0, 0
	for _, value in saved do
		if type(value) ~= "string" then
			continue
		end
		local col, row, level = LandGrid.parseFloorKey(value)
		if col == nil or row == nil or level == nil or level == 0 then
			continue
		end
		local key = LandGrid.floorKey(col, row, level)
		if not seen[key] and not kept[key] then
			count += 1
			total += prices[level] or 0
		end
		seen[key] = true
	end
	return count, total
end

-- The bought floor keys as a set.
function LandGrid.floorSet(floors: { string }): Floors
	local set: Floors = {}
	for _, key in floors do
		set[key] = true
	end
	return set
end

-- Every floor tile that can be bought now on `level`, in a stable order.
function LandGrid.buyableFloors(
	params: Params,
	owned: Owned,
	floors: Floors,
	level: number,
	top: number,
	bottom: number?
): { Tile }
	local tiles: { Tile } = {}
	for row = 1, params.rows do
		for col = 1, params.cols do
			if LandGrid.canBuyFloor(params, owned, floors, col, row, level, top, bottom) then
				table.insert(tiles, { col = col, row = row })
			end
		end
	end
	return tiles
end

-- How far a land tile is built up and dug down: the highest level bought
-- over it in an unbroken stack (0: none) and the deepest one under it (0:
-- none). Build mode reads them from the tile ("TopFloor", "BottomFloor").
function LandGrid.floorReach(
	floors: Floors,
	col: number,
	row: number,
	top: number,
	bottom: number?
): (number, number)
	local up = 0
	while up < top and floors[LandGrid.floorKey(col, row, up + 1)] do
		up += 1
	end
	local down = 0
	while down > (bottom or 0) and floors[LandGrid.floorKey(col, row, down - 1)] do
		down -= 1
	end
	return up, down
end

-- The tiles not dug on `level` (the basement: -1), as few rectangles of
-- whole tiles as rows allow: the earth left under the plot (BasementPit).
-- Each covers columns col0 to col1 - 1 and rows row0 to row1 - 1; a plot
-- with nothing dug is one rectangle.
function LandGrid.earthRects(params: Params, floors: Floors, level: number): { TileRect }
	local rects: { TileRect } = {}
	local open: { [string]: TileRect } = {} -- "col0:col1" -> the rect growing down from the row above
	for row = 1, params.rows do
		local runs: { [string]: TileRect } = {}
		local order: { string } = {}
		local col = 1
		while col <= params.cols do
			if floors[LandGrid.floorKey(col, row, level)] then
				col += 1
			else
				local start = col
				while col <= params.cols and not floors[LandGrid.floorKey(col, row, level)] do
					col += 1
				end
				local run = `{start}:{col}`
				local above = open[run]
				if above then
					above.row1 = row + 1 -- the same columns go on: the rect grows down
					runs[run] = above
					open[run] = nil
				else
					runs[run] = { col0 = start, row0 = row, col1 = col, row1 = row + 1 }
				end
				table.insert(order, run)
			end
		end
		for _, rect in open do
			table.insert(rects, rect) -- stopped at this row
		end
		open = {}
		for _, run in order do
			open[run] = runs[run]
		end
	end
	for _, rect in open do
		table.insert(rects, rect)
	end
	table.sort(rects, function(a: TileRect, b: TileRect): boolean
		if a.row0 ~= b.row0 then
			return a.row0 < b.row0
		end
		return a.col0 < b.col0
	end)
	return rects
end

return LandGrid
