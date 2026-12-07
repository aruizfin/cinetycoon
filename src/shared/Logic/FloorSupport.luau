--!strict
-- What holds up a floor laid upstairs (D-044, docs/16-FLOORS.md). A floor
-- cell holds when, on the level below it:
--   * something that holds stands within REACH cells of it, a diagonal
--     step counting as one (the square round it): a wall, doorway, window
--     or pillar (the items drawn up to the ceiling, `toCeiling`), or a
--     stair. So a floor reaches REACH cells past its last wall or pillar,
--     as a balcony;
--   * or it is over the inside of a walled room: a cell that no path of
--     side steps reaches from the plot's edge without crossing something
--     that holds (doors and windows count as wall, a velvet rope doesn't).
--
-- Cells are numbered on one level, z * cols + x. BuildGrid.holdingCells
-- gives the cells that hold. Pure: no Roblox APIs and no requires.

local FloorSupport = {}

FloorSupport.REACH = 3 -- cells (6 studs) a floor reaches past what holds it

-- `cells` spread `reach` cells along X (`alongX`) or along Z: a cell is in
-- the result when one of `cells` is that near on its row (or column).
local function spread(
	cols: number,
	rows: number,
	cells: { [number]: boolean },
	reach: number,
	alongX: boolean
): { [number]: boolean }
	local out: { [number]: boolean } = {}
	local lines, length = if alongX then rows else cols, if alongX then cols else rows
	local before: { number } = table.create(length, 0)
	for line = 0, lines - 1 do
		local function index(at: number): number
			return if alongX then line * cols + at else at * cols + line
		end
		local last = -math.huge -- the nearest of `cells` before this one
		for at = 0, length - 1 do
			if cells[index(at)] then
				last = at
			end
			before[at + 1] = at - last
		end
		last = math.huge -- and after it
		for at = length - 1, 0, -1 do
			if cells[index(at)] then
				last = at
			end
			if math.min(before[at + 1], last - at) <= reach then
				out[index(at)] = true
			end
		end
	end
	return out
end

-- Cells reached from the plot's edge by side steps that never cross a
-- holding cell: the open air round the rooms. Every other cell that does
-- not hold is inside a room.
local function outside(cols: number, rows: number, holds: { [number]: boolean }): { [number]: boolean }
	local seen: { [number]: boolean } = {}
	local queue: { number } = {}
	local function visit(x: number, z: number)
		local cell = z * cols + x
		if not holds[cell] and not seen[cell] then
			seen[cell] = true
			table.insert(queue, cell)
		end
	end
	for x = 0, cols - 1 do
		visit(x, 0)
		visit(x, rows - 1)
	end
	for z = 0, rows - 1 do
		visit(0, z)
		visit(cols - 1, z)
	end
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		local x, z = cell % cols, cell // cols
		if x > 0 then
			visit(x - 1, z)
		end
		if x < cols - 1 then
			visit(x + 1, z)
		end
		if z > 0 then
			visit(x, z - 1)
		end
		if z < rows - 1 then
			visit(x, z + 1)
		end
	end
	return seen
end

-- The cells where a floor holds over a level whose holding cells are
-- `holds`: near one (`reach` cells, default REACH) or inside a walled room.
function FloorSupport.held(
	cols: number,
	rows: number,
	holds: { [number]: boolean },
	reach: number?
): { [number]: boolean }
	local far = reach or FloorSupport.REACH
	local held = spread(cols, rows, spread(cols, rows, holds, far, true), far, false)
	local open = outside(cols, rows, holds)
	for cell = 0, cols * rows - 1 do
		if not open[cell] then
			held[cell] = true -- inside a room, or holding itself
		end
	end
	return held
end

-- The room round cell (x, z), with the walls round it: what a tap with the
-- floor tool lays over (D-044). Nil when (x, z) holds (a wall, not a room)
-- or is open to the plot's edge (no room). Cells by number.
function FloorSupport.roomAt(
	cols: number,
	rows: number,
	holds: { [number]: boolean },
	x: number,
	z: number
): { [number]: boolean }?
	if x < 0 or z < 0 or x >= cols or z >= rows or holds[z * cols + x] then
		return nil
	end
	local room: { [number]: boolean } = {}
	local queue: { number } = { z * cols + x }
	room[queue[1]] = true
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		local cx, cz = cell % cols, cell // cols
		if cx == 0 or cz == 0 or cx == cols - 1 or cz == rows - 1 then
			return nil -- it reaches the plot's edge: open air
		end
		for _, step in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
			local next = (cz + step[2]) * cols + cx + step[1]
			if not holds[next] and not room[next] then
				room[next] = true
				table.insert(queue, next)
			end
		end
	end
	-- Its walls: the holding cells next to it, corners too.
	local walls: { [number]: boolean } = {}
	for cell in room do
		local cx, cz = cell % cols, cell // cols
		for dz = -1, 1 do
			for dx = -1, 1 do
				local wx, wz = cx + dx, cz + dz
				local wall = wz * cols + wx
				if wx >= 0 and wz >= 0 and wx < cols and wz < rows and holds[wall] then
					walls[wall] = true
				end
			end
		end
	end
	for cell in walls do
		room[cell] = true
	end
	return room
end

return FloorSupport
