--!strict
-- GuestPath: how guests find their way around what players build. [MVP]
--
-- The plot is the build grid (BuildGrid cells, 2 studs each). A cell under a
-- built item is blocked, except a doorway's opening; carpets, counter lanes
-- and empty floor are open (BuildGrid.blockedForGuests).
--
--   find        A* in 8 directions that never cuts a corner, so a guest
--               never squeezes diagonally between two items, and keeps a
--               cell off walls where there is room (arms stick out).
--   straighten  keeps only the turns a guest needs, so they walk a few
--               straight lines instead of a staircase.
--   corners     the whole job for one walk: nothing when the straight line
--               keeps well clear of everything, else the turns to walk
--               through. A walk through a doorway lines up with the middle
--               of its opening first, and stays on it until past it.
--   reachable   every cell guests can walk to from one cell (the entrance),
--   canReach    so build mode can tell the owner when a seat is walled in.
--   stillClear  after the player builds: does a walk already under way now
--               run into something, so the guest plans a new one?
--   stepsFrom   how far each cell is to walk from a few (the ticket counter,
--               the seats): which door guests use (Logic/GuestEntry, D-049).
--
-- Floors (docs/16-FLOORS.md): each level is a grid of its own, joined by
-- stairs. `floorsOf` works out once per layout what every walk needs;
-- `cornersOver` is `corners` over several levels, and `reachableOver` /
-- `canReachOver` are `reachable` / `canReach` over them.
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
-- cell, at least: under half a cell, so a 1-cell aisle is still a straight
-- walk.
local CLEARANCE = 0.45
-- ...and where there is room: 1.9 studs, half the widest guest with their
-- arms out (4.7 studs across) less the half stud a wall's face sits inside
-- its cell. Any closer and an arm goes into the wall (PR #14 Studio test).
local COMFORT = 0.95
-- What A* adds to a step onto a cell next to a blocked one (in cells of
-- walking), so a route keeps a cell off walls where there is room.
local WALL_COST = 1
-- How much of each end of a line the COMFORT check leaves out (cells): a
-- walk this short or twice as long is never worth going around for.
local END_ROOM = 1.25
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
-- included, or nil when there is none. A step onto a cell next to a blocked
-- one counts WALL_COST more, so the way keeps a cell off walls where there
-- is room. `from` may itself be blocked (it is where the guest already is);
-- `to` must be open. Runs often on the server, so it works on flat arrays
-- (cell index + 1) instead of tables of cells.
function GuestPath.find(grid: Grid, from: Cell, to: Cell): { Cell }?
	if not inside(grid, from.x, from.z) or not GuestPath.isOpen(grid, to.x, to.z) then
		return nil
	end
	local cols, rows, blocked = grid.cols, grid.rows, grid.blocked
	local function isFree(x: number, z: number): boolean
		return x >= 0 and z >= 0 and x < cols and z < rows and not blocked[z * cols + x]
	end
	local nearWall: { [number]: boolean } = {}
	local function isNearWall(x: number, z: number): boolean
		local index = z * cols + x
		local known = nearWall[index]
		if known ~= nil then
			return known
		end
		local near = false
		for _, direction in DIRECTIONS do
			local nx, nz = x + direction[1], z + direction[2]
			if nx >= 0 and nz >= 0 and nx < cols and nz < rows and blocked[nz * cols + nx] then
				near = true
				break
			end
		end
		nearWall[index] = near
		return near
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
					local newCost = here
						+ (if diagonal then SQRT2 else 1)
						+ (if isNearWall(nx, nz) then WALL_COST else 0)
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
-- `keep` cells from every blocked cell? Points are in cells: cell x spans x
-- to x + 1, so its middle is x + 0.5. With `offGridBlocks` the edge of the
-- grid counts as blocked too; without it only blocked cells count (the edge
-- of the plot is not a wall a guest's arm can go into). The first and last
-- `skipEnds` cells of the line are not checked.
local function keepsClear(
	grid: Grid,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	keep: number,
	offGridBlocks: boolean,
	skipEnds: number
): boolean
	local cols, rows, blocked = grid.cols, grid.rows, grid.blocked
	local dx, dz = bx - ax, bz - az
	local length = math.sqrt(dx * dx + dz * dz)
	local steps = math.max(1, math.ceil(length / SAMPLE_STEP))
	for step = 0, steps do
		local t = step / steps
		if skipEnds > 0 and (t * length < skipEnds or (1 - t) * length < skipEnds) then
			continue
		end
		local px, pz = ax + dx * t, az + dz * t
		-- Every cell under a square of `keep` around the point.
		local x0, x1 = math.floor(px - keep), math.floor(px + keep)
		local z0, z1 = math.floor(pz - keep), math.floor(pz + keep)
		if offGridBlocks and (x0 < 0 or z0 < 0 or x1 >= cols or z1 >= rows) then
			return false
		end
		for z = math.max(z0, 0), math.min(z1, rows - 1) do
			for x = math.max(x0, 0), math.min(x1, cols - 1) do
				if blocked[z * cols + x] then
					return false
				end
			end
		end
	end
	return true
end

-- Can a guest walk straight from point (ax, az) to point (bx, bz), keeping
-- CLEARANCE from every blocked cell (and on the grid)?
local function clearSegment(grid: Grid, ax: number, az: number, bx: number, bz: number): boolean
	return keepsClear(grid, ax, az, bx, bz, CLEARANCE, true, 0)
end

-- ...and, away from its ends, keeping COMFORT from every blocked cell, so
-- no arm goes into it? A guest who stands next to a wall starts there, but
-- should not walk on along it; a short step (up a line) is never worth a
-- way around.
local function comfortSegment(grid: Grid, ax: number, az: number, bx: number, bz: number): boolean
	return clearSegment(grid, ax, az, bx, bz) and keepsClear(grid, ax, az, bx, bz, COMFORT, false, END_ROOM)
end

-- Can a guest walk straight from the middle of cell `a` to the middle of
-- cell `b`, keeping CLEARANCE from every blocked cell (and on the grid)?
function GuestPath.clearLine(grid: Grid, a: Cell, b: Cell): boolean
	return clearSegment(grid, a.x + 0.5, a.z + 0.5, b.x + 0.5, b.z + 0.5)
end

-- ...and, away from its ends, keeping COMFORT from every blocked cell, so
-- no arm goes into it?
function GuestPath.comfortLine(grid: Grid, a: Cell, b: Cell): boolean
	return comfortSegment(grid, a.x + 0.5, a.z + 0.5, b.x + 0.5, b.z + 0.5)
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

-- The furthest of `points` after `anchor` that the anchor sees in a line
-- `isClear` accepts, looking no further than the first one it cannot see;
-- the next one when it sees none.
local function furthestSeen(points: { Cell }, anchor: number, isClear: (a: Cell, b: Cell) -> boolean): number
	local found = anchor + 1
	for candidate = anchor + 2, #points do
		if isClear(points[anchor], points[candidate]) then
			found = candidate
		else
			break
		end
	end
	return found
end

-- Keeps the first and last cell of a path (from `find`) and only the turns
-- in between that a guest needs: each kept cell sees the next one in a
-- line that keeps COMFORT from what is built (comfortLine), or, where the
-- path itself squeezes past something, in a clear line. (The first leg
-- always counts, even out of a blocked start.)
function GuestPath.straighten(grid: Grid, path: { Cell }): { Cell }
	local points = turnsOf(path)
	if #points <= 2 then
		return points
	end
	local function comfortable(a: Cell, b: Cell): boolean
		return GuestPath.comfortLine(grid, a, b)
	end
	local function clear(a: Cell, b: Cell): boolean
		return GuestPath.clearLine(grid, a, b)
	end
	local result: { Cell } = { points[1] }
	local anchor = 1
	while anchor < #points do
		local nextIndex = furthestSeen(points, anchor, comfortable)
		if nextIndex == anchor + 1 and not comfortable(points[anchor], points[nextIndex]) then
			nextIndex = furthestSeen(points, anchor, clear) -- squeezing past something anyway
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

-- How far a guest walks to every open cell they can reach from the nearest
-- of `sources` (each one, or the open cell nearest it), by the same moves as
-- `find`, a diagonal step counting SQRT2: cell index -> cells walked. Which
-- square on the plot's front edge is the shortest walk to the ticket
-- counter (Logic/GuestEntry, D-049). With `goals` (cell indexes) it stops
-- once the nearest goal, and any other as near as it, is walked to: then
-- only the cells walked to by then are in the result (far fewer: Build runs
-- it after every change).
function GuestPath.stepsFrom(
	grid: Grid,
	sources: { Cell },
	goals: { [number]: boolean }?
): { [number]: number }
	local best: { [number]: number } = {} -- the shortest walk found so far
	local walked: { [number]: number } = {} -- the shortest walk there is (taken off the heap)
	local heap: Heap = { items = {}, scores = {} }
	local cols = grid.cols
	for _, source in sources do
		local start = GuestPath.nearestOpen(grid, source, GuestPath.SEARCH_RADIUS, source)
		if start then
			local index = start.z * cols + start.x
			if best[index] == nil then
				best[index] = 0
				push(heap, index, 0)
			end
		end
	end
	local limit = math.huge -- once a goal is walked to: as far as it, and a hair
	while true do
		local current = pop(heap)
		if current == nil then
			break
		end
		if walked[current] then
			continue -- a longer way to it, pushed before the best one was found
		end
		local here = best[current] or 0
		if here > limit then
			break -- every goal as near as the nearest one is walked to
		end
		walked[current] = here
		if goals and goals[current] and limit == math.huge then
			limit = here + 1e-6
		end
		local cx, cz = current % cols, current // cols
		for _, direction in DIRECTIONS do
			local dx, dz = direction[1], direction[2]
			local nx, nz = cx + dx, cz + dz
			if
				GuestPath.isOpen(grid, nx, nz)
				and (
					dx == 0
					or dz == 0
					or (GuestPath.isOpen(grid, cx + dx, cz) and GuestPath.isOpen(grid, cx, cz + dz))
				)
			then
				local neighbour = nz * cols + nx
				local cost = here + (if dx ~= 0 and dz ~= 0 then SQRT2 else 1)
				local known = best[neighbour]
				if walked[neighbour] == nil and (known == nil or cost < known) then
					best[neighbour] = cost
					push(heap, neighbour, cost)
				end
			end
		end
	end
	return walked
end

-- Can a guest get to `cell`, given `reachable` from GuestPath.reachable? A
-- blocked cell (a seat, a line spot past a wall) counts when an open cell
-- among the nearest open ones around it can be reached.
local function reachesNear(grid: Grid, cell: Cell, isReached: (index: number) -> boolean): boolean
	if GuestPath.isOpen(grid, cell.x, cell.z) then
		return isReached(cell.z * grid.cols + cell.x)
	end
	for ring = 1, GuestPath.SEARCH_RADIUS do
		local anyOpen = false
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring then
					local x, z = cell.x + dx, cell.z + dz
					if GuestPath.isOpen(grid, x, z) then
						anyOpen = true
						if isReached(z * grid.cols + x) then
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

function GuestPath.canReach(grid: Grid, reachable: { [number]: boolean }, cell: Cell): boolean
	return reachesNear(grid, cell, function(index: number): boolean
		return reachable[index] == true
	end)
end

-- How far in front of a doorway's opening, and past it, a walk follows the
-- opening's middle line (cells from the opening's edge), longest first:
-- far enough that a long beak is lined up before it reaches the posts (the
-- Pellicano's reaches 2.6 cells ahead; turning onto the line it clears the
-- posts from 1.9 cells out), shorter where something is built closer.
local RUN_UPS = { 2.5, 1.5, 0.5 }

type Point = { x: number, z: number } -- in cells, as in keepsClear

-- A doorway as a walk crosses it: the middle of its opening, the way
-- through (a unit step along x or z) and half the opening's depth.
type Crossing = { mx: number, mz: number, ux: number, uz: number, half: number }

-- The doorways a walk through `points` goes through, in order, each with
-- the way the walk crosses it.
local function crossingsOf(doors: { Door }, points: { Point }): { Crossing }
	local crossings: { Crossing } = {}
	local seen: { [Door]: boolean } = {}
	for index = 2, #points do
		local p, q = points[index - 1], points[index]
		local dx, dz = q.x - p.x, q.z - p.z
		local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / SAMPLE_STEP))
		for step = 1, steps - 1 do
			local t = step / steps
			local x, z = p.x + dx * t, p.z + dz * t
			for _, door in doors do
				if not seen[door] and x >= door.x0 and x < door.x1 and z >= door.z0 and z < door.z1 then
					seen[door] = true
					local mx, mz = (door.x0 + door.x1) / 2, (door.z0 + door.z1) / 2
					if door.x1 - door.x0 >= door.z1 - door.z0 then
						-- The opening runs along x: guests cross it along z.
						local uz = if dz < 0 then -1 else 1
						table.insert(
							crossings,
							{ mx = mx, mz = mz, ux = 0, uz = uz, half = (door.z1 - door.z0) / 2 }
						)
					else
						local ux = if dx < 0 then -1 else 1
						table.insert(
							crossings,
							{ mx = mx, mz = mz, ux = ux, uz = 0, half = (door.x1 - door.x0) / 2 }
						)
					end
				end
			end
		end
	end
	return crossings
end

-- The point `r` cells out from a doorway's opening on its middle line,
-- before it (side -1) or past it (side 1).
local function onMiddleLine(c: Crossing, side: number, r: number): Point
	local s = side * (c.half + r)
	return { x = c.mx + c.ux * s, z = c.mz + c.uz * s }
end

-- The longest run-up (RUN_UPS) on one side of a doorway that its middle
-- line is clear for, for a walk that comes from (side -1) or goes on to
-- (side 1) `point`. It reaches further out than that point only when the
-- point is off to the side, by at most half as much as it is to the side,
-- so a guest never turns back to line up. Nil when none fits.
local function runUp(grid: Grid, c: Crossing, side: number, point: Point): number?
	local ox, oz = point.x - c.mx, point.z - c.mz
	local depth = side * (ox * c.ux + oz * c.uz) - c.half
	local aside = math.abs(ox * c.uz - oz * c.ux)
	for _, r in RUN_UPS do
		local back = r - depth
		if back <= 0 or aside >= 2 * back then
			local spot = onMiddleLine(c, side, r)
			if clearSegment(grid, c.mx, c.mz, spot.x, spot.z) then
				return r
			end
		end
	end
	return nil
end

-- The turns of a walk from cell `from` to cell `to`, not lined up with
-- doorways: none when the straight line keeps COMFORT from what is built,
-- else the turns of the way `find` finds, straightened, and none when there
-- is no way (the guest walks straight through).
local function plainCorners(grid: Grid, from: Cell, to: Cell): { Cell }
	if from.x == to.x and from.z == to.z then
		return {}
	end
	if GuestPath.comfortLine(grid, from, to) then
		return {}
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
	return corners
end

-- A walk's corners, lined up with each doorway it goes through: on to the
-- run-up point in front of the opening's middle, along the middle line to
-- the run-up point past it, then on (PR #14 Studio test: a guest who comes
-- at a doorway at an angle sweeps an arm, or a beak, into a post). A
-- doorway with something built on its middle line keeps the walk's own way
-- through. Corners can be half cells: the middle line of a 2-cell opening
-- runs between its cells.
local function throughDoors(grid: Grid, from: Cell, corners: { Cell }, to: Cell): { Cell }
	local doors = grid.doors
	if doors == nil or #doors == 0 then
		return corners
	end
	local points: { Point } = { { x = from.x + 0.5, z = from.z + 0.5 } }
	for _, corner in corners do
		table.insert(points, { x = corner.x + 0.5, z = corner.z + 0.5 })
	end
	local goal: Point = { x = to.x + 0.5, z = to.z + 0.5 }
	table.insert(points, goal)
	local crossings = crossingsOf(doors, points)
	if #crossings == 0 then
		return corners
	end
	-- Each doorway's two run-up points, where its middle line has room.
	local lineUps: { { Point } } = {}
	local comingFrom = points[1]
	for index, c in crossings do
		local after = crossings[index + 1]
		local goingTo: Point = if after then { x = after.mx, z = after.mz } else goal
		local before = runUp(grid, c, -1, comingFrom)
		local past = runUp(grid, c, 1, goingTo)
		if before and past then
			local exit = onMiddleLine(c, 1, past)
			table.insert(lineUps, { onMiddleLine(c, -1, before), exit })
			comingFrom = exit
		end
	end
	if #lineUps == 0 then
		return corners
	end
	-- Walk to each doorway's first run-up point, through, and on.
	local result: { Cell } = {}
	local startCell, start = from, points[1]
	local function walkOn(target: Point, targetCell: Cell)
		if not comfortSegment(grid, start.x, start.z, target.x, target.z) then
			for _, corner in plainCorners(grid, startCell, targetCell) do
				table.insert(result, corner)
			end
		end
	end
	for _, lineUp in lineUps do
		local a, b = lineUp[1], lineUp[2]
		walkOn(a, { x = math.floor(a.x), z = math.floor(a.z) })
		table.insert(result, { x = a.x - 0.5, z = a.z - 0.5 })
		table.insert(result, { x = b.x - 0.5, z = b.z - 0.5 })
		startCell, start = { x = math.floor(b.x), z = math.floor(b.z) }, b
	end
	walkOn(goal, to)
	return result
end

-- The turns a guest walks through to get from cell `from` (where they are)
-- to cell `to` (where they are going), in order. Empty when the straight
-- line keeps well clear of everything (unless it goes through a doorway:
-- then the opening's middle line), and also when there is no way around:
-- then they walk straight through (guests pass through built items rather
-- than get stuck). Starting or ending on a blocked cell (a seat, a line
-- spot past a wall), the route starts or ends at the nearest open cell.
function GuestPath.corners(grid: Grid, from: Cell, to: Cell): { Cell }
	if from.x == to.x and from.z == to.z then
		return {}
	end
	return throughDoors(grid, from, plainCorners(grid, from, to), to)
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

-- FLOORS (docs/16-FLOORS.md, slice F2) ---------------------------------------
--
-- Each floor (level 0 is the ground) is a Grid of its own. A stair joins an
-- open cell on its level, in front of its low end, to an open cell on the
-- level above, past its high end: a guest walks straight from one to the
-- other, up or down its ramp. A walk between levels is the cheapest chain of
-- plain walks joined by stairs.

-- A cell on one level.
export type Spot = { level: number, x: number, z: number }

export type Stair = {
	level: number, -- the level it stands on: it arrives on level + 1
	low: Cell, -- the open cell in front of its low end, on `level`
	high: Cell, -- the open cell past its high end, on `level + 1`
	length: number, -- cells walked on it, from `low` to `high`
}

-- One stair a walk takes: its index in Floors.stairs, and which way.
export type StairStep = { stair: number, up: boolean }

-- One end of a stair, as walks use it: end 2i - 1 is stair i's low end, 2i
-- its high end.
type StairEnd = {
	stair: number,
	low: boolean,
	level: number,
	index: number?, -- the open cell it starts from (cell index); nil: nothing open near it
}

export type Floors = {
	grids: { [number]: Grid }, -- by level
	stairs: { Stair },
	-- Worked out once per layout by floorsOf:
	parts: { [number]: { [number]: number } }, -- level -> cell index -> part: open cells that join up share one
	ends: { StairEnd },
}

-- What reachableOver found: level -> part -> true.
export type Reach = { [number]: { [number]: boolean } }

-- Can a guest step from cell (cx, cz) by (dx, dz)? The moves `find` makes:
-- onto an open cell, and diagonally only with both side cells open.
local function canStep(grid: Grid, cx: number, cz: number, dx: number, dz: number): boolean
	return GuestPath.isOpen(grid, cx + dx, cz + dz)
		and (
			dx == 0
			or dz == 0
			or (GuestPath.isOpen(grid, cx + dx, cz) and GuestPath.isOpen(grid, cx, cz + dz))
		)
end

-- Numbers the parts of a grid: open cells a guest can walk between share a
-- number. Cell index -> part.
local function partsOf(grid: Grid): { [number]: number }
	local parts: { [number]: number } = {}
	local cols = grid.cols
	local count = 0
	for z = 0, grid.rows - 1 do
		for x = 0, cols - 1 do
			local index = z * cols + x
			if parts[index] == nil and GuestPath.isOpen(grid, x, z) then
				count += 1
				parts[index] = count
				local queue: { number } = { index }
				local head = 1
				while head <= #queue do
					local current = queue[head]
					head += 1
					local cx, cz = current % cols, current // cols
					for _, direction in DIRECTIONS do
						local dx, dz = direction[1], direction[2]
						if canStep(grid, cx, cz, dx, dz) then
							local neighbour = (cz + dz) * cols + (cx + dx)
							if parts[neighbour] == nil then
								parts[neighbour] = count
								table.insert(queue, neighbour)
							end
						end
					end
				end
			end
		end
	end
	return parts
end

-- The open cell a walk on `grid` starts or ends at for `cell` (itself, or the
-- nearest open one), as a cell index; nil when nothing near it is open.
local function openIndex(grid: Grid, cell: Cell, toward: Cell): number?
	local open = GuestPath.nearestOpen(grid, cell, GuestPath.SEARCH_RADIUS, toward)
	return if open then open.z * grid.cols + open.x else nil
end

-- What walks over these levels need, worked out once per layout: which
-- open cells join up on each level, and where each end of each stair
-- starts (a stair to a level with no grid leads nowhere).
function GuestPath.floorsOf(grids: { [number]: Grid }, stairs: { Stair }): Floors
	local parts: { [number]: { [number]: number } } = {}
	for level, grid in grids do
		parts[level] = partsOf(grid)
	end
	local ends: { StairEnd } = {}
	for index, stair in stairs do
		for _, low in { true, false } do
			local level = if low then stair.level else stair.level + 1
			local cell = if low then stair.low else stair.high
			local grid = grids[level]
			local at = if grid then openIndex(grid, cell, cell) else nil
			table.insert(ends, { stair = index, low = low, level = level, index = at })
		end
	end
	return { grids = grids, stairs = stairs, parts = parts, ends = ends }
end

-- About how many cells a walk between two open cells of one part takes:
-- the straight line (a diagonal step about 1.41). The real walk bends
-- around what is built; working it out for every stair end took tens of
-- milliseconds a change (docs/16-FLOORS.md), and this only picks stairs.
local function estimate(cols: number, a: number, b: number): number
	return octile(a % cols, a // cols, b % cols, b // cols)
end

-- The part (GuestPath.floorsOf) a stair end starts in; nil: nothing open there.
local function partOfEnd(floors: Floors, stairEnd: StairEnd): number?
	local at = stairEnd.index
	local parts = floors.parts[stairEnd.level]
	return if at and parts then parts[at] else nil
end

-- The stairs a walk from `from` to `to` takes, in order: none when the two
-- join up on one level (a plain walk), else the cheapest chain (cells
-- walked, a stair counting its length). Nil when there is no way.
function GuestPath.stairsBetween(floors: Floors, from: Spot, to: Spot): { StairStep }?
	local fromGrid, toGrid = floors.grids[from.level], floors.grids[to.level]
	if fromGrid == nil or toGrid == nil then
		return nil
	end
	local fromCell: Cell = { x = from.x, z = from.z }
	local toCell: Cell = { x = to.x, z = to.z }
	local start = openIndex(fromGrid, fromCell, toCell)
	local goal = openIndex(toGrid, toCell, fromCell)
	if start == nil or goal == nil then
		return nil
	end
	if from.level == to.level and floors.parts[from.level][start] == floors.parts[to.level][goal] then
		return {}
	end
	-- Shortest ways over the stair ends (a handful): from the start to each
	-- end on its level, end to end on one level or across a stair, and from
	-- an end on the goal's level to the goal.
	local ends, stairs = floors.ends, floors.stairs
	local fromCols, toCols = fromGrid.cols, toGrid.cols
	local startPart = floors.parts[from.level][start]
	local goalPart = floors.parts[to.level][goal]
	local best: { [number]: number } = {}
	local previous: { [number]: number } = {} -- end -> the end before it; 0: the start
	local done: { [number]: boolean } = {}
	for node, stairEnd in ends do
		local at = stairEnd.index
		if at and stairEnd.level == from.level and partOfEnd(floors, stairEnd) == startPart then
			best[node] = estimate(fromCols, start, at)
			previous[node] = 0
		end
	end
	local goalCost, last = math.huge, nil :: number?
	while true do
		local node, cost = nil :: number?, math.huge
		for candidate, candidateCost in best do
			if not done[candidate] and candidateCost < cost then
				node, cost = candidate, candidateCost
			end
		end
		if node == nil or cost >= goalCost then
			break
		end
		local current: number = node
		done[current] = true
		local here = ends[current]
		local hereAt = here.index
		local herePart = partOfEnd(floors, here)
		local grid = floors.grids[here.level]
		if hereAt == nil or herePart == nil or grid == nil then
			continue -- nothing open at this end: no walk goes on from it
		end
		local at: number = hereAt
		local cols = grid.cols
		local function reach(other: number, total: number)
			if not done[other] and total < (best[other] or math.huge) then
				best[other] = total
				previous[other] = current
			end
		end
		if here.level == to.level and herePart == goalPart then
			local walked = cost + estimate(toCols, at, goal)
			if walked < goalCost then
				goalCost, last = walked, current
			end
		end
		local across = if here.low then current + 1 else current - 1
		if ends[across].index then
			reach(across, cost + stairs[here.stair].length)
		end
		for other, otherEnd in ends do
			local otherAt = otherEnd.index
			if
				other ~= current
				and otherAt
				and otherEnd.level == here.level
				and partOfEnd(floors, otherEnd) == herePart
			then
				reach(other, cost + estimate(cols, at, otherAt))
			end
		end
	end
	if last == nil then
		return nil
	end
	local chain: { number } = {}
	local node = last
	while node ~= 0 do
		table.insert(chain, 1, node)
		node = previous[node]
	end
	local steps: { StairStep } = {}
	for index = 1, #chain - 1 do
		local a, b = ends[chain[index]], ends[chain[index + 1]]
		if a.stair == b.stair then
			table.insert(steps, { stair = a.stair, up = a.low })
		end
	end
	return steps
end

-- `corners` over several levels: the turns a guest walks through from
-- `from` to `to`, as spots, with each stair's two ends between the levels.
-- `to` itself is not in it, as with `corners`. Empty when there is no way
-- between levels: then the guest heads straight for `to`.
function GuestPath.cornersOver(floors: Floors, from: Spot, to: Spot): { Spot }
	local result: { Spot } = {}
	local steps = GuestPath.stairsBetween(floors, from, to)
	if steps == nil then
		if from.level == to.level then
			local grid = floors.grids[from.level]
			if grid then
				for _, corner in GuestPath.corners(grid, { x = from.x, z = from.z }, { x = to.x, z = to.z }) do
					table.insert(result, { level = from.level, x = corner.x, z = corner.z })
				end
			end
		end
		return result
	end
	local level = from.level
	local at: Cell = { x = from.x, z = from.z }
	local function walkTo(cell: Cell)
		local grid = floors.grids[level]
		if grid then
			for _, corner in GuestPath.corners(grid, at, cell) do
				table.insert(result, { level = level, x = corner.x, z = corner.z })
			end
		end
	end
	for _, step in steps do
		local stair = floors.stairs[step.stair]
		local on = if step.up then stair.low else stair.high
		local off = if step.up then stair.high else stair.low
		walkTo(on)
		table.insert(result, { level = level, x = on.x, z = on.z })
		level = if step.up then stair.level + 1 else stair.level
		table.insert(result, { level = level, x = off.x, z = off.z })
		at = off
	end
	walkTo({ x = to.x, z = to.z })
	return result
end

-- Does a stair still arrive at `point` for a guest coming from `fromLevel`
-- (up onto its high end, or down onto its low end)?
local function stairArrives(floors: Floors, fromLevel: number, point: Spot): boolean
	for _, stair in floors.stairs do
		local up = fromLevel == stair.level
			and point.level == stair.level + 1
			and point.x == stair.high.x
			and point.z == stair.high.z
		local down = fromLevel == stair.level + 1
			and point.level == stair.level
			and point.x == stair.low.x
			and point.z == stair.low.z
		if up or down then
			return true
		end
	end
	return false
end

-- `stillClear` over several levels (Build.routeIsClear): `points` are the
-- spots still ahead of a guest at `from` (cornersOver's, then where they
-- are going). A step to another level must still be a stair arriving
-- where the walk planned; the legs on each level are checked as
-- `stillClear` checks them, the walk's last spot included.
function GuestPath.stillClearOver(floors: Floors, from: Spot, points: { Spot }): boolean
	local count = #points
	local previous = from
	local index = 1
	while index <= count do
		local point = points[index]
		if point.level ~= previous.level then
			if not stairArrives(floors, previous.level, point) then
				return false -- the stair was sold or moved
			end
			previous = point
			index += 1
		else
			local grid = floors.grids[previous.level]
			if grid == nil then
				return false
			end
			-- The run of spots on this level, walked from `previous`.
			local run: { Cell } = {}
			while index <= count and points[index].level == previous.level do
				table.insert(run, { x = points[index].x, z = points[index].z })
				index += 1
			end
			if not GuestPath.stillClear(grid, { x = previous.x, z = previous.z }, run) then
				return false
			end
			previous = points[index - 1]
		end
	end
	return true
end

-- Every part of every level guests can get to from `from` (the entrance):
-- its own part, and each part a stair joins to a part already reached.
function GuestPath.reachableOver(floors: Floors, from: Spot): Reach
	local reach: Reach = {}
	for level in floors.grids do
		reach[level] = {}
	end
	local grid = floors.grids[from.level]
	local cell: Cell = { x = from.x, z = from.z }
	local start = if grid then openIndex(grid, cell, cell) else nil
	if start == nil then
		return reach
	end
	reach[from.level][floors.parts[from.level][start]] = true
	local changed = true
	while changed do
		changed = false
		for node, lowEnd in floors.ends do
			local highEnd = floors.ends[node + 1]
			if lowEnd.low and lowEnd.index and highEnd and highEnd.index then
				local lowPart = floors.parts[lowEnd.level][lowEnd.index]
				local highPart = floors.parts[highEnd.level][highEnd.index]
				local lowIn = reach[lowEnd.level][lowPart] == true
				local highIn = reach[highEnd.level][highPart] == true
				if lowIn ~= highIn then
					reach[lowEnd.level][lowPart] = true
					reach[highEnd.level][highPart] = true
					changed = true
				end
			end
		end
	end
	return reach
end

-- Can a guest get to `spot`, given `reach` from reachableOver? A blocked
-- cell counts as `canReach` counts it.
function GuestPath.canReachOver(floors: Floors, reach: Reach, spot: Spot): boolean
	local grid, parts, reached = floors.grids[spot.level], floors.parts[spot.level], reach[spot.level]
	if grid == nil or parts == nil or reached == nil then
		return false
	end
	return reachesNear(grid, { x = spot.x, z = spot.z }, function(index: number): boolean
		local part = parts[index]
		return part ~= nil and reached[part] == true
	end)
end

return GuestPath
