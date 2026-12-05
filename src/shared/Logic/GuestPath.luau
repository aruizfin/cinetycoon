--!strict
-- GuestPath: how guests find their way around what players build. [MVP]
--
-- The plot is the build grid (BuildGrid cells, 2 studs each). A cell under a
-- built item is blocked, except a doorway's opening; carpets, counter lanes
-- and empty floor are open (BuildGrid.blockedForGuests).
--
--   find        A* in 8 directions that never cuts a corner, so a guest
--               never squeezes diagonally between two items.
--   straighten  keeps only the turns a guest needs, so they walk a few
--               straight lines instead of a staircase.
--   corners     the whole job for one walk: nothing when the straight line
--               is clear, else the turns to walk through. A walk through a
--               doorway goes down the middle of its opening.
--   reachable   every cell guests can walk to from one cell (the entrance),
--   canReach    so build mode can tell the owner when a seat is walled in.
--   stillClear  after the player builds: does a walk already under way now
--               run into something, so the guest plans a new one?
--
-- Pure maths, unit tested (tests/GuestPath.spec.luau). Build turns cells
-- into world positions; GuestNpcs walks them. No PathfindingService: the
-- layout is a grid we already know, and this way the routes are tested.

local GuestPath = {}

export type Cell = { x: number, z: number }

-- A doorway's opening: cells [x0, x1) x [z0, z1) (BuildGrid.walkwayRect).
export type Door = { x0: number, z0: number, x1: number, z1: number }

export type Grid = {
	cols: number,
	rows: number,
	blocked: { [number]: boolean }, -- cell index (z * cols + x) -> true
	doors: { Door }?, -- doorway openings: a walk through one goes down its middle
}

local SQRT2 = math.sqrt(2)
-- How far (in cells) a guest walking a straight line keeps from a blocked
-- cell. Under half a cell, so a 1-cell aisle is still a straight walk; as
-- close to half as that allows, because guests' arms stick out (0.3 let arms
-- brush walls in the PR #14 Studio test).
local CLEARANCE = 0.45
local SAMPLE_STEP = 0.25 -- cells between the points checked along a line
-- How far (in cells) to look for an open cell when a guest starts or ends on
-- a blocked one (standing up from a seat, a line spot past a wall).
GuestPath.SEARCH_RADIUS = 4

local DIRECTIONS: { { number } } = {
	{ 1, 0 },
	{ -1, 0 },
	{ 0, 1 },
	{ 0, -1 },
	{ 1, 1 },
	{ 1, -1 },
	{ -1, 1 },
	{ -1, -1 },
}

local function inside(grid: Grid, x: number, z: number): boolean
	return x >= 0 and z >= 0 and x < grid.cols and z < grid.rows
end

-- On the grid and not under anything.
function GuestPath.isOpen(grid: Grid, x: number, z: number): boolean
	return inside(grid, x, z) and not grid.blocked[z * grid.cols + x]
end

-- Distance in cells when you can also walk diagonally.
local function octile(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = math.abs(ax - bx), math.abs(az - bz)
	return math.max(dx, dz) + (SQRT2 - 1) * math.min(dx, dz)
end

-- A small binary min-heap of cell indices, ordered by score.
type Heap = { items: { number }, scores: { number } }

local function push(heap: Heap, item: number, score: number)
	local items, scores = heap.items, heap.scores
	local i = #items + 1
	items[i] = item
	scores[i] = score
	while i > 1 do
		local parent = i // 2
		if scores[parent] <= scores[i] then
			break
		end
		items[parent], items[i] = items[i], items[parent]
		scores[parent], scores[i] = scores[i], scores[parent]
		i = parent
	end
end

local function pop(heap: Heap): number?
	local items, scores = heap.items, heap.scores
	local count = #items
	if count == 0 then
		return nil
	end
	local top = items[1]
	items[1], scores[1] = items[count], scores[count]
	items[count], scores[count] = nil, nil
	count -= 1
	local i = 1
	while true do
		local left, right = i * 2, i * 2 + 1
		local smallest = i
		if left <= count and scores[left] < scores[smallest] then
			smallest = left
		end
		if right <= count and scores[right] < scores[smallest] then
			smallest = right
		end
		if smallest == i then
			break
		end
		items[smallest], items[i] = items[i], items[smallest]
		scores[smallest], scores[i] = scores[i], scores[smallest]
		i = smallest
	end
	return top
end

-- The shortest way from `from` to `to` through open cells, both ends
-- included, or nil when there is none. `from` may itself be blocked (it is
-- where the guest already is); `to` must be open. Runs often on the server,
-- so it works on flat arrays (cell index + 1) instead of tables of cells.
function GuestPath.find(grid: Grid, from: Cell, to: Cell): { Cell }?
	if not inside(grid, from.x, from.z) or not GuestPath.isOpen(grid, to.x, to.z) then
		return nil
	end
	local cols, rows, blocked = grid.cols, grid.rows, grid.blocked
	local function isFree(x: number, z: number): boolean
		return x >= 0 and z >= 0 and x < cols and z < rows and not blocked[z * cols + x]
	end
	local size = cols * rows
	local start = from.z * cols + from.x
	local goal = to.z * cols + to.x
	local cost = table.create(size, math.huge)
	local cameFrom = table.create(size, -1)
	local closed = table.create(size, false)
	local open: Heap = { items = {}, scores = {} }
	cost[start + 1] = 0
	push(open, start, octile(from.x, from.z, to.x, to.z))
	local reached = false
	while true do
		local current = pop(open)
		if current == nil then
			break
		end
		if current == goal then
			reached = true
			break
		end
		if not closed[current + 1] then
			closed[current + 1] = true
			local cx, cz = current % cols, current // cols
			local here = cost[current + 1]
			for _, direction in DIRECTIONS do
				local dx, dz = direction[1], direction[2]
				local nx, nz = cx + dx, cz + dz
				local diagonal = dx ~= 0 and dz ~= 0
				-- Never cut a corner: a diagonal step needs both side cells open too.
				if isFree(nx, nz) and (not diagonal or (isFree(cx + dx, cz) and isFree(cx, cz + dz))) then
					local neighbour = nz * cols + nx
					local newCost = here + (if diagonal then SQRT2 else 1)
					if not closed[neighbour + 1] and newCost < cost[neighbour + 1] then
						cost[neighbour + 1] = newCost
						cameFrom[neighbour + 1] = current
						push(open, neighbour, newCost + octile(nx, nz, to.x, to.z))
					end
				end
			end
		end
	end
	if not reached then
		return nil
	end
	local reversed: { Cell } = {}
	local node = goal
	while node >= 0 do
		table.insert(reversed, { x = node % cols, z = node // cols })
		node = cameFrom[node + 1]
	end
	local path: { Cell } = {}
	for index = #reversed, 1, -1 do
		table.insert(path, reversed[index])
	end
	return path
end

-- Can a guest walk straight from point (ax, az) to point (bx, bz), keeping
-- CLEARANCE from every blocked cell (and on the grid)? Points are in cells:
-- cell x spans x to x + 1, so its middle is x + 0.5.
local function clearSegment(grid: Grid, ax: number, az: number, bx: number, bz: number): boolean
	local cols, rows, blocked = grid.cols, grid.rows, grid.blocked
	local dx, dz = bx - ax, bz - az
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / SAMPLE_STEP))
	for step = 0, steps do
		local t = step / steps
		local px, pz = ax + dx * t, az + dz * t
		-- The four cells under a square of CLEARANCE around the point.
		local x0, x1 = math.floor(px - CLEARANCE), math.floor(px + CLEARANCE)
		local z0, z1 = math.floor(pz - CLEARANCE), math.floor(pz + CLEARANCE)
		if x0 < 0 or z0 < 0 or x1 >= cols or z1 >= rows then
			return false
		end
		if
			blocked[z0 * cols + x0]
			or blocked[z0 * cols + x1]
			or blocked[z1 * cols + x0]
			or blocked[z1 * cols + x1]
		then
			return false
		end
	end
	return true
end

-- Can a guest walk straight from the middle of cell `a` to the middle of
-- cell `b`, keeping CLEARANCE from every blocked cell (and on the grid)?
function GuestPath.clearLine(grid: Grid, a: Cell, b: Cell): boolean
	return clearSegment(grid, a.x + 0.5, a.z + 0.5, b.x + 0.5, b.z + 0.5)
end

-- The cells where a path changes direction, and its two ends. A straight
-- run of single steps between two of them is always clear.
local function turnsOf(path: { Cell }): { Cell }
	local result: { Cell } = { path[1] }
	for index = 2, #path - 1 do
		local a, b, c = path[index - 1], path[index], path[index + 1]
		if b.x - a.x ~= c.x - b.x or b.z - a.z ~= c.z - b.z then
			table.insert(result, b)
		end
	end
	if #path > 1 then
		table.insert(result, path[#path])
	end
	return result
end

-- Keeps the first and last cell of a path (from `find`) and only the turns
-- in between that a guest needs: each kept cell sees the next one in a clear
-- line. (The first leg always counts, even out of a blocked start.)
function GuestPath.straighten(grid: Grid, path: { Cell }): { Cell }
	local points = turnsOf(path)
	if #points <= 2 then
		return points
	end
	local result: { Cell } = { points[1] }
	local anchor = 1
	while anchor < #points do
		local nextIndex = anchor + 1
		for candidate = anchor + 2, #points do
			if GuestPath.clearLine(grid, points[anchor], points[candidate]) then
				nextIndex = candidate
			else
				break
			end
		end
		table.insert(result, points[nextIndex])
		anchor = nextIndex
	end
	return result
end

-- The open cell nearest to `cell` (itself when open), looking up to
-- `radius` rings out; nil when there is none that close. Between cells as
-- near as each other it picks the one nearest `toward` (where the guest is
-- heading), so a guest stands up out of a row on the side they leave by.
function GuestPath.nearestOpen(grid: Grid, cell: Cell, radius: number, toward: Cell): Cell?
	if GuestPath.isOpen(grid, cell.x, cell.z) then
		return cell
	end
	for ring = 1, radius do
		local best: Cell? = nil
		local bestDistance, bestToward = math.huge, math.huge
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring then
					local x, z = cell.x + dx, cell.z + dz
					if GuestPath.isOpen(grid, x, z) then
						local distance = dx * dx + dz * dz
						local tx, tz = x - toward.x, z - toward.z
						local towardDistance = tx * tx + tz * tz
						if
							distance < bestDistance
							or (distance == bestDistance and towardDistance < bestToward)
						then
							best = { x = x, z = z }
							bestDistance, bestToward = distance, towardDistance
						end
					end
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

-- Every open cell a guest can walk to from `from` (or from the open cell
-- nearest it), by the same moves as `find`: cell index -> true.
function GuestPath.reachable(grid: Grid, from: Cell): { [number]: boolean }
	local seen: { [number]: boolean } = {}
	local start = GuestPath.nearestOpen(grid, from, GuestPath.SEARCH_RADIUS, from)
	if start == nil then
		return seen
	end
	local cols = grid.cols
	local queue: { number } = { start.z * cols + start.x }
	seen[queue[1]] = true
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		local cx, cz = current % cols, current // cols
		for _, direction in DIRECTIONS do
			local dx, dz = direction[1], direction[2]
			local nx, nz = cx + dx, cz + dz
			local neighbour = nz * cols + nx
			if
				not seen[neighbour]
				and GuestPath.isOpen(grid, nx, nz)
				and (
					dx == 0
					or dz == 0
					or (GuestPath.isOpen(grid, cx + dx, cz) and GuestPath.isOpen(grid, cx, cz + dz))
				)
			then
				seen[neighbour] = true
				table.insert(queue, neighbour)
			end
		end
	end
	return seen
end

-- Can a guest get to `cell`, given `reachable` from GuestPath.reachable? A
-- blocked cell (a seat, a line spot past a wall) counts when an open cell
-- among the nearest open ones around it can be reached.
function GuestPath.canReach(grid: Grid, reachable: { [number]: boolean }, cell: Cell): boolean
	if GuestPath.isOpen(grid, cell.x, cell.z) then
		return reachable[cell.z * grid.cols + cell.x] == true
	end
	for ring = 1, GuestPath.SEARCH_RADIUS do
		local anyOpen = false
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring then
					local x, z = cell.x + dx, cell.z + dz
					if GuestPath.isOpen(grid, x, z) then
						anyOpen = true
						if reachable[z * grid.cols + x] then
							return true
						end
					end
				end
			end
		end
		if anyOpen then
			return false
		end
	end
	return false
end

-- How far in front of a doorway's opening, and past it, a walk follows the
-- opening's middle line (cells from the opening's edge): far enough first
-- that a long beak lines up before it reaches the posts (the Pellicano's
-- reaches 5.2 studs ahead), else one cell, else not at all.
local DOOR_RUN_UPS = { 2.5, 0.5 }

-- The first doorway a straight walk from point p to point q (in cells, as
-- in clearSegment) goes through, or nil.
local function doorCrossed(doors: { Door }, px: number, pz: number, qx: number, qz: number): Door?
	local dx, dz = qx - px, qz - pz
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / SAMPLE_STEP))
	for step = 1, steps - 1 do
		local t = step / steps
		local x, z = px + dx * t, pz + dz * t
		for _, door in doors do
			if x >= door.x0 and x < door.x1 and z >= door.z0 and z < door.z1 then
				return door
			end
		end
	end
	return nil
end

-- The two points on a doorway's middle line `runUp` cells in front of its
-- opening and past it, in walking order for a walk heading (dx, dz).
local function doorLine(door: Door, runUp: number, dx: number, dz: number): (number, number, number, number)
	if door.x1 - door.x0 >= door.z1 - door.z0 then
		-- The opening runs along x: guests cross it along z.
		local middle = (door.x0 + door.x1) / 2
		local before, after = door.z0 - runUp, door.z1 + runUp
		if dz < 0 then
			before, after = after, before
		end
		return middle, before, middle, after
	end
	local middle = (door.z0 + door.z1) / 2
	local before, after = door.x0 - runUp, door.x1 + runUp
	if dx < 0 then
		before, after = after, before
	end
	return before, middle, after, middle
end

-- Adds the middle line of each doorway a walk goes through to its corners,
-- so a guest walks through the middle of the opening instead of 1 stud off
-- it, where their arm would go into a post (PR #14 Studio test). A doorway
-- is left as it was when its middle line is not clear (something built
-- right in front of it) or would make the guest walk back, and for a first
-- leg out of a blocked cell or a last leg into one (`corners` steps those
-- to the nearest open cell). Corners can be half cells: the middle line of
-- a 2-cell opening runs between its cells.
local function throughDoors(grid: Grid, from: Cell, corners: { Cell }, to: Cell): { Cell }
	local doors = grid.doors
	if doors == nil or #doors == 0 then
		return corners
	end
	local points: { Cell } = { from }
	for _, corner in corners do
		table.insert(points, corner)
	end
	table.insert(points, to)
	local result: { Cell } = {}
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local outOfBlocked = index == 2 and not GuestPath.isOpen(grid, a.x, a.z)
		local intoBlocked = index == #points and not GuestPath.isOpen(grid, b.x, b.z)
		if not outOfBlocked and not intoBlocked then
			local px, pz = a.x + 0.5, a.z + 0.5
			local qx, qz = b.x + 0.5, b.z + 0.5
			for _ = 1, #doors do -- through each doorway once at most
				local door = doorCrossed(doors, px, pz, qx, qz)
				if door == nil then
					break
				end
				local found = false
				for _, runUp in DOOR_RUN_UPS do
					local ax, az, bx, bz = doorLine(door, runUp, qx - px, qz - pz)
					local ux, uz = bx - ax, bz - az
					local noWayBack = (ax - px) * ux + (az - pz) * uz >= 0
						and (qx - bx) * ux + (qz - bz) * uz >= 0
					if
						noWayBack
						and clearSegment(grid, px, pz, ax, az)
						and clearSegment(grid, ax, az, bx, bz)
						and clearSegment(grid, bx, bz, qx, qz)
					then
						table.insert(result, { x = ax - 0.5, z = az - 0.5 })
						table.insert(result, { x = bx - 0.5, z = bz - 0.5 })
						px, pz = bx, bz
						found = true
						break
					end
				end
				if not found then
					break
				end
			end
		end
		if index < #points then
			table.insert(result, b)
		end
	end
	return result
end

-- The turns a guest walks through to get from cell `from` (where they are)
-- to cell `to` (where they are going), in order. Empty when the straight
-- line is clear (unless it goes through a doorway: then the opening's
-- middle), and also when there is no way around: then they walk straight
-- through (guests pass through built items rather than get stuck).
-- Starting or ending on a blocked cell (a seat, a line spot past a wall), the
-- route starts or ends at the nearest open cell.
function GuestPath.corners(grid: Grid, from: Cell, to: Cell): { Cell }
	if from.x == to.x and from.z == to.z then
		return {}
	end
	if GuestPath.clearLine(grid, from, to) then
		return throughDoors(grid, from, {}, to)
	end
	local start = GuestPath.nearestOpen(grid, from, GuestPath.SEARCH_RADIUS, to)
	local goal = GuestPath.nearestOpen(grid, to, GuestPath.SEARCH_RADIUS, from)
	if start == nil or goal == nil then
		return {}
	end
	local path = GuestPath.find(grid, start, goal)
	if path == nil then
		return {}
	end
	local corners = GuestPath.straighten(grid, path)
	-- The guest is already in `from`, and walks on from the last corner to the
	-- exact spot in `to`: drop those two cells unless they had to step aside.
	local first = corners[1]
	if first and first.x == from.x and first.z == from.z then
		table.remove(corners, 1)
	end
	local last = corners[#corners]
	if last and last.x == to.x and last.z == to.z then
		table.remove(corners)
	end
	return throughDoors(grid, from, corners, to)
end

-- After the player builds, moves or sells something: is the rest of a walk
-- still clear? `from` is where the guest is now, `points` the corners still
-- ahead and then the cell they are going to. A blocked last cell (a seat, a
-- line spot past a wall) is reached from the open cell nearest it, the way
-- `corners` plans it; a blocked `from` (built on top of the guest) is not
-- clear, so they plan a new walk out of it.
function GuestPath.stillClear(grid: Grid, from: Cell, points: { Cell }): boolean
	local count = #points
	local previous = from
	for index, point in points do
		local goal = point
		if index == count and not GuestPath.isOpen(grid, point.x, point.z) then
			local open = GuestPath.nearestOpen(grid, point, GuestPath.SEARCH_RADIUS, previous)
			if open == nil then
				return true -- nothing open near it: no walk would end anywhere better
			end
			goal = open
		end
		local same = previous.x == goal.x and previous.z == goal.z
		if not same and not GuestPath.clearLine(grid, previous, goal) then
			return false
		end
		previous = point
	end
	return true
end

return GuestPath
