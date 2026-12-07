--!strict
-- The floors players lay on the levels above the ground (D-044,
-- docs/16-FLOORS.md). Buying Floor 2, 3 or 4 over a land tile only unlocks
-- it; the floor itself is laid in AREAS. Each lay (a tap over a room below,
-- or one dragged rectangle) makes one area: rectangles of cells on one
-- level, painted as one (D-030). Areas never overlap: a new one takes only
-- the cells no area has yet, and erasing cuts cells out of whatever area
-- holds them. Areas are build data, saved next to the layout
-- (`floorAreas`), not items, so the 200-item cap does not count them.
--
-- Where a floor may go (unlocked tiles, resting on what stands below) is
-- for BuildGrid and FloorSupport; this module only keeps the areas.
-- Pure: no Roblox APIs and no requires, so it runs in Studio and in Lune.

local FloorAreas = {}

-- Cells [x0, x1) x [z0, z1): the same shape as BuildGrid.Rect.
export type Rect = { x0: number, z0: number, x1: number, z1: number }

export type Area = {
	level: number, -- the level it is the floor of: 1 = Floor 2, up to the top
	rects: { Rect }, -- its cells, in rectangles that never overlap
	color: string?, -- paint (D-030): nil = the floor's own look
	finish: string?,
}

-- The plot as these rules need it (BuildGrid.Params has these fields).
export type Plot = {
	cols: number, -- cells across (X)
	rows: number, -- cells front to back (Z)
	cellsPerTile: number, -- cells along one side of a land tile
}

-- How an area is saved: its rectangles as one flat list of numbers, four
-- to a rectangle (x0, z0, x1, z1), so a save stays small.
export type Saved = {
	level: number,
	cells: { number },
	color: string?,
	finish: string?,
}

-- Cleans a saved area's paint (Build passes BuildPaint.clean with the
-- palette): the colour and finish to keep, nil for the floor's own look.
export type PaintCleaner = (color: unknown, finish: unknown) -> (string?, string?)

-- Limits, so a save stays small whatever a player (or an exploiter) lays:
-- a floor laid room by room needs a few rectangles a room.
FloorAreas.MAX_AREAS = 200
FloorAreas.MAX_RECTS = 800 -- over all the areas
FloorAreas.PAINT_RECTS = 64 -- rectangles one paint request may name (the Paint tab)

function FloorAreas.cellCount(rect: Rect): number
	return math.max(rect.x1 - rect.x0, 0) * math.max(rect.z1 - rect.z0, 0)
end

function FloorAreas.overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

function FloorAreas.contains(rect: Rect, x: number, z: number): boolean
	return x >= rect.x0 and x < rect.x1 and z >= rect.z0 and z < rect.z1
end

-- The parts of `a` outside `b`: `a` itself when they don't overlap, else
-- up to four rectangles (the strips in front of and behind `b`, then the
-- ones to its sides).
function FloorAreas.subtract(a: Rect, b: Rect): { Rect }
	if not FloorAreas.overlaps(a, b) then
		return { a }
	end
	local out: { Rect } = {}
	if a.z0 < b.z0 then
		table.insert(out, { x0 = a.x0, z0 = a.z0, x1 = a.x1, z1 = b.z0 })
	end
	if b.z1 < a.z1 then
		table.insert(out, { x0 = a.x0, z0 = b.z1, x1 = a.x1, z1 = a.z1 })
	end
	local z0, z1 = math.max(a.z0, b.z0), math.min(a.z1, b.z1)
	if a.x0 < b.x0 then
		table.insert(out, { x0 = a.x0, z0 = z0, x1 = b.x0, z1 = z1 })
	end
	if b.x1 < a.x1 then
		table.insert(out, { x0 = b.x1, z0 = z0, x1 = a.x1, z1 = z1 })
	end
	return out
end

-- `pieces` less every rectangle in `cut`.
local function cutAll(pieces: { Rect }, cut: { Rect }): { Rect }
	for _, hole in cut do
		local left: { Rect } = {}
		for _, piece in pieces do
			for _, part in FloorAreas.subtract(piece, hole) do
				table.insert(left, part)
			end
		end
		pieces = left
	end
	return pieces
end

-- A request's rectangles with the cells they share counted once: each
-- less the ones before it. Empty ones are dropped; the caller's are copied.
local function disjoint(rects: { Rect }): { Rect }
	local pieces: { Rect } = {}
	for _, rect in rects do
		if FloorAreas.cellCount(rect) > 0 then
			local copy = { x0 = rect.x0, z0 = rect.z0, x1 = rect.x1, z1 = rect.z1 }
			for _, part in cutAll({ copy }, pieces) do
				table.insert(pieces, part)
			end
		end
	end
	return pieces
end

-- Joins rectangles that share a whole side, so an area keeps few of them.
local function merged(rects: { Rect }): { Rect }
	local out = table.clone(rects)
	local joined = true
	while joined do
		joined = false
		for i = 1, #out do
			for j = i + 1, #out do
				local a, b = out[i], out[j]
				local union: Rect? = nil
				if a.z0 == b.z0 and a.z1 == b.z1 and (a.x1 == b.x0 or b.x1 == a.x0) then
					union = { x0 = math.min(a.x0, b.x0), z0 = a.z0, x1 = math.max(a.x1, b.x1), z1 = a.z1 }
				elseif a.x0 == b.x0 and a.x1 == b.x1 and (a.z1 == b.z0 or b.z1 == a.z0) then
					union = { x0 = a.x0, z0 = math.min(a.z0, b.z0), x1 = a.x1, z1 = math.max(a.z1, b.z1) }
				end
				if union then
					out[i] = union
					table.remove(out, j)
					joined = true
					break
				end
			end
			if joined then
				break
			end
		end
	end
	return out
end

-- The rectangles of every area on `level`.
function FloorAreas.rectsOn(areas: { Area }, level: number): { Rect }
	local out: { Rect } = {}
	for _, area in areas do
		if area.level == level then
			for _, rect in area.rects do
				table.insert(out, rect)
			end
		end
	end
	return out
end

-- How many rectangles the areas hold in all (FloorAreas.MAX_RECTS).
function FloorAreas.rectCount(areas: { Area }): number
	local count = 0
	for _, area in areas do
		count += #area.rects
	end
	return count
end

-- The area holding cell (x, z) of `level`, and its place in the list.
function FloorAreas.find(areas: { Area }, level: number, x: number, z: number): (Area?, number?)
	for index, area in areas do
		if area.level == level then
			for _, rect in area.rects do
				if FloorAreas.contains(rect, x, z) then
					return area, index
				end
			end
		end
	end
	return nil, nil
end

-- Is cell (x, z) of `level` laid?
function FloorAreas.has(areas: { Area }, level: number, x: number, z: number): boolean
	return (FloorAreas.find(areas, level, x, z)) ~= nil
end

-- Lays a floor over `rects` on `level`, painted `color` and `finish`: a new
-- area of the cells no area has yet. Returns the new list (the old one is
-- left as it was) and how many cells it laid (0: nothing new, the same list).
function FloorAreas.lay(
	areas: { Area },
	level: number,
	rects: { Rect },
	color: string?,
	finish: string?
): ({ Area }, number)
	-- The request's rectangles may overlap each other too.
	local pieces = cutAll(disjoint(rects), FloorAreas.rectsOn(areas, level))
	local count = 0
	for _, piece in pieces do
		count += FloorAreas.cellCount(piece)
	end
	if count == 0 then
		return areas, 0
	end
	local out = table.clone(areas)
	table.insert(out, { level = level, rects = merged(pieces), color = color, finish = finish })
	return out, count
end

-- Takes the floor off `rects` on `level`, out of whatever areas hold it;
-- an area left with no cells goes. Returns the new list (the old one is
-- left as it was) and how many cells it took up (0: the same list).
function FloorAreas.erase(areas: { Area }, level: number, rects: { Rect }): ({ Area }, number)
	local out: { Area } = {}
	local count = 0
	for _, area in areas do
		local hit = false
		if area.level == level then
			for _, rect in area.rects do
				for _, hole in rects do
					if FloorAreas.overlaps(rect, hole) then
						hit = true
					end
				end
			end
		end
		if hit then
			local before, after = 0, 0
			for _, rect in area.rects do
				before += FloorAreas.cellCount(rect)
			end
			local left = merged(cutAll(area.rects, rects))
			for _, rect in left do
				after += FloorAreas.cellCount(rect)
			end
			count += before - after
			if #left > 0 then
				table.insert(
					out,
					{ level = area.level, rects = left, color = area.color, finish = area.finish }
				)
			end
		else
			table.insert(out, area)
		end
	end
	if count == 0 then
		return areas, 0
	end
	return out, count
end

-- Paints the floor laid over `rects` on `level` (the Paint tab, D-044). In
-- each area there, those cells take the paint `paintOf` gives for the
-- area's own (BuildPaint.apply with the brush, so a brush may change only
-- the colour or only the material); the rest of the area keeps its paint.
-- Cells with no floor are left alone, and cells painted the same new way
-- become one area. Returns the new list (the old one is left as it was)
-- and how many cells changed look (0: nothing did, the same list).
function FloorAreas.repaint(
	areas: { Area },
	level: number,
	rects: { Rect },
	paintOf: (color: string?, finish: string?) -> (string?, string?)
): ({ Area }, number)
	local pieces = disjoint(rects)
	local out: { Area } = {}
	local fresh: { Area } = {} -- the cells painted, one area per new look
	local count = 0
	for _, area in areas do
		local color, finish = paintOf(area.color, area.finish)
		if area.level ~= level or (color == area.color and finish == area.finish) then
			table.insert(out, area)
			continue
		end
		local inside: { Rect } = {}
		for _, own in area.rects do
			for _, piece in pieces do
				local x0, z0 = math.max(own.x0, piece.x0), math.max(own.z0, piece.z0)
				local x1, z1 = math.min(own.x1, piece.x1), math.min(own.z1, piece.z1)
				if x0 < x1 and z0 < z1 then
					table.insert(inside, { x0 = x0, z0 = z0, x1 = x1, z1 = z1 })
					count += (x1 - x0) * (z1 - z0)
				end
			end
		end
		if #inside == 0 then
			table.insert(out, area)
			continue
		end
		local rest = merged(cutAll(area.rects, pieces))
		if #rest > 0 then
			table.insert(out, { level = area.level, rects = rest, color = area.color, finish = area.finish })
		end
		local into: Area? = nil
		for _, made in fresh do
			if made.color == color and made.finish == finish then
				into = made
			end
		end
		if into then
			for _, rect in inside do
				table.insert(into.rects, rect)
			end
		else
			table.insert(fresh, { level = level, rects = inside, color = color, finish = finish })
		end
	end
	if count == 0 then
		return areas, 0
	end
	for _, made in fresh do
		table.insert(
			out,
			{ level = made.level, rects = merged(made.rects), color = made.color, finish = made.finish }
		)
	end
	return out, count
end

-- The cells in `cells` (by number z * cols + x on one level) as rectangles:
-- each row's runs, joined with the same run in the rows after it.
function FloorAreas.rectsOf(cols: number, rows: number, cells: { [number]: boolean }): { Rect }
	local rects: { Rect } = {}
	local open: { [number]: Rect } = {} -- run start -> the rect growing from the row above
	for z = 0, rows - 1 do
		local nextOpen: { [number]: Rect } = {}
		local x = 0
		while x < cols do
			if cells[z * cols + x] then
				local start = x
				while x < cols and cells[z * cols + x] do
					x += 1
				end
				local above = open[start]
				if above and above.x1 == x and above.z1 == z then
					above.z1 = z + 1
					nextOpen[start] = above
					open[start] = nil
				else
					nextOpen[start] = { x0 = start, z0 = z, x1 = x, z1 = z + 1 }
				end
			else
				x += 1
			end
		end
		for _, rect in open do
			table.insert(rects, rect)
		end
		open = nextOpen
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

-- The cells of `rects` inside a plot `cols` x `rows`, by number.
function FloorAreas.cellsOf(cols: number, rows: number, rects: { Rect }): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	for _, rect in rects do
		for z = math.max(rect.z0, 0), math.min(rect.z1, rows) - 1 do
			for x = math.max(rect.x0, 0), math.min(rect.x1, cols) - 1 do
				cells[z * cols + x] = true
			end
		end
	end
	return cells
end

-- `rects` less the cells in `without` (by number), as rectangles: what a
-- floor request still does once the cells at fault are left out.
function FloorAreas.without(
	cols: number,
	rows: number,
	rects: { Rect },
	without: { [number]: boolean }
): { Rect }
	local cells = FloorAreas.cellsOf(cols, rows, rects)
	for cell in without do
		cells[cell] = nil
	end
	return FloorAreas.rectsOf(cols, rows, cells)
end

-- TEXT, for clients ----------------------------------------------------------

-- The areas as one line of text, for an attribute every client reads
-- (Build sets it on the plot's "Floors" folder): areas apart by "|", each
-- "level:color:finish:" then its rectangles "x0,z0,x1,z1" apart by ";".
function FloorAreas.toText(areas: { Area }): string
	local parts: { string } = {}
	for _, area in areas do
		local rects: { string } = {}
		for _, r in area.rects do
			table.insert(rects, `{r.x0},{r.z0},{r.x1},{r.z1}`)
		end
		table.insert(parts, `{area.level}:{area.color or ""}:{area.finish or ""}:{table.concat(rects, ";")}`)
	end
	return table.concat(parts, "|")
end

-- The areas FloorAreas.toText wrote (anything that does not read is left out).
function FloorAreas.fromText(text: unknown): { Area }
	local areas: { Area } = {}
	if type(text) ~= "string" then
		return areas
	end
	for chunk in string.gmatch(text, "[^|]+") do
		local level, color, finish, list = string.match(chunk, "^(%-?%d+):([%w_]*):([%w_]*):(.*)$")
		local onLevel = tonumber(level)
		if onLevel and list then
			local rects: { Rect } = {}
			for x0, z0, x1, z1 in string.gmatch(list, "(%d+),(%d+),(%d+),(%d+)") do
				table.insert(rects, {
					x0 = tonumber(x0) :: number,
					z0 = tonumber(z0) :: number,
					x1 = tonumber(x1) :: number,
					z1 = tonumber(z1) :: number,
				})
			end
			if #rects > 0 then
				table.insert(areas, {
					level = onLevel,
					rects = rects,
					color = if color ~= "" then color else nil,
					finish = if finish ~= "" then finish else nil,
				})
			end
		end
	end
	return areas
end

-- SAVES --------------------------------------------------------------------------

-- The areas as the save keeps them (Saved).
function FloorAreas.encode(areas: { Area }): { Saved }
	local out: { Saved } = {}
	for _, area in areas do
		local cells: { number } = {}
		for _, rect in area.rects do
			table.insert(cells, rect.x0)
			table.insert(cells, rect.z0)
			table.insert(cells, rect.x1)
			table.insert(cells, rect.z1)
		end
		table.insert(out, { level = area.level, cells = cells, color = area.color, finish = area.finish })
	end
	return out
end

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0
end

-- A rectangle of floor on one level, as a paint request names it.
export type LevelRect = { level: number, rect: Rect }

-- The floor rectangles of a paint request (the Paint tab, D-044), checked:
-- a plain list of whole numbers, five to a rectangle (level, x0, z0, x1,
-- z1), 1 to PAINT_RECTS of them, each inside the plot, not empty and on a
-- level from 1 to `top`. Nil when it is anything else.
function FloorAreas.readRects(value: unknown, plot: Plot, top: number): { LevelRect }?
	if type(value) ~= "table" then
		return nil
	end
	local list = value :: { [any]: any }
	local count = #list
	if count < 5 or count % 5 ~= 0 or count > 5 * FloorAreas.PAINT_RECTS then
		return nil
	end
	local entries = 0
	for key, number in list do
		entries += 1
		if type(key) ~= "number" or not isWhole(number) then
			return nil
		end
	end
	if entries ~= count then
		return nil -- holes or extra keys: not a plain list
	end
	local out: { LevelRect } = {}
	for i = 1, count, 5 do
		local level, x0, z0, x1, z1 = list[i], list[i + 1], list[i + 2], list[i + 3], list[i + 4]
		if level < 1 or level > top or x0 < 0 or z0 < 0 or x1 > plot.cols or z1 > plot.rows then
			return nil
		end
		if x0 >= x1 or z0 >= z1 then
			return nil
		end
		table.insert(out, { level = level, rect = { x0 = x0, z0 = z0, x1 = x1, z1 = z1 } })
	end
	return out
end

-- `rect` cut along land tile edges, keeping the parts on tiles `unlocked`
-- says are bought on `level` (col and row 1-based, like LandGrid).
local function onUnlocked(
	plot: Plot,
	rect: Rect,
	level: number,
	unlocked: (col: number, row: number, level: number) -> boolean
): { Rect }
	local per = plot.cellsPerTile
	local out: { Rect } = {}
	for row = rect.z0 // per, (rect.z1 - 1) // per do
		for col = rect.x0 // per, (rect.x1 - 1) // per do
			if unlocked(col + 1, row + 1, level) then
				table.insert(out, {
					x0 = math.max(rect.x0, col * per),
					z0 = math.max(rect.z0, row * per),
					x1 = math.min(rect.x1, (col + 1) * per),
					z1 = math.min(rect.z1, (row + 1) * per),
				})
			end
		end
	end
	return out
end

-- Cleans saved areas (saves come from outside the code): drops anything
-- malformed, off the plot, on a level that can't have a laid floor (1 to
-- `top`) or on a tile not bought there (`unlocked`), cuts the cells another
-- area already has, and keeps to MAX_AREAS and MAX_RECTS (the areas laid
-- first stay). `cleanPaint` nil: paint is dropped.
function FloorAreas.clean(
	raw: unknown,
	plot: Plot,
	top: number,
	unlocked: (col: number, row: number, level: number) -> boolean,
	cleanPaint: PaintCleaner?
): { Area }
	local areas: { Area } = {}
	if type(raw) ~= "table" then
		return areas
	end
	for _, entry in raw :: { any } do
		if #areas >= FloorAreas.MAX_AREAS then
			break
		end
		if type(entry) ~= "table" then
			continue
		end
		local level, cells = entry.level, entry.cells
		if not isWhole(level) or level < 1 or level > top or type(cells) ~= "table" then
			continue
		end
		local rects: { Rect } = {}
		local values = cells :: { any }
		for i = 1, #values - 3, 4 do
			local x0, z0, x1, z1 = values[i], values[i + 1], values[i + 2], values[i + 3]
			if
				isWhole(x0)
				and isWhole(z0)
				and isWhole(x1)
				and isWhole(z1)
				and x0 >= 0
				and z0 >= 0
				and x1 <= plot.cols
				and z1 <= plot.rows
				and x0 < x1
				and z0 < z1
			then
				for _, part in onUnlocked(plot, { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }, level, unlocked) do
					table.insert(rects, part)
				end
			end
		end
		local color: string?, finish: string? = nil, nil
		if cleanPaint then
			color, finish = cleanPaint(entry.color, entry.finish)
		end
		local laid = FloorAreas.lay(areas, level, rects, color, finish)
		if FloorAreas.rectCount(laid) > FloorAreas.MAX_RECTS then
			break
		end
		areas = laid
	end
	return areas
end

return FloorAreas
