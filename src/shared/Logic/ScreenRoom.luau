--!strict
-- Where a Cinema Screen fits, with room in front of it for its audience
-- (D-065, docs/31-SECOND-SCREEN.md). A screen is 20 squares wide and a land
-- tile 16, so a new screen needs two tiles side by side: picking a screen
-- puts its ghost on a spot found here (BuildController), and a land tag
-- shows a screen sign on a tile that would make room for one (BuildLand).
--
-- Pure: no Roblox APIs and no requires. BuildGrid.screenCells says what each
-- square of the ground holds; this finds the spots. A spot is the screen's
-- placement (the corner with the lowest x and z, and its turn) with every
-- square under it empty land of yours and, in front of it, ROOM_DEPTH rows
-- as wide as the screen that are empty land or seats. Spots whose back is
-- against the edge of the plot or land you don't own come first (a screen
-- at the end of its room, like the starter's), then those backed by a wall
-- or other things all along, then the rest; within each, the one nearest
-- to where you look. Unit tested in tests/ScreenRoom.spec.

local ScreenRoom = {}

-- What a square holds (BuildGrid.screenCells); nil = empty land of yours.
ScreenRoom.ROOM = 1 -- room for seats, not for the screen itself
ScreenRoom.TAKEN = 2
ScreenRoom.OFF = 3 -- not your land

-- Squares in front of a screen kept for its seats: the starter cinema's
-- own, three rows of 8 seats with a walk behind each.
ScreenRoom.ROOM_DEPTH = 10

-- How many spots `best` offers its `accept` check before it gives up.
local MAX_TRIES = 8

export type Spot = { x: number, z: number, rotation: number }

export type Request = {
	cols: number, -- squares across the plot
	rows: number, -- squares front to back
	codes: { [number]: number }, -- square z * cols + x -> what it holds (nil = empty land of yours)
	width: number, -- the screen's size at turn 0, in squares
	depth: number,
	room: number?, -- squares in front kept for seats; nil = ROOM_DEPTH
	nearX: number?, -- the square to stay near (nil: the plot's middle)
	nearZ: number?,
}

type Sums = { [number]: number }

-- Running totals over the plot, so any box's count is four lookups: of the
-- squares a screen can't stand on (anything there), the squares seats
-- can't use (taken, or not yours), and the squares that aren't yours (a
-- screen's back against them is at its room's end).
local function sumsOf(request: Request): (Sums, Sums, Sums)
	local cols, rows, codes = request.cols, request.rows, request.codes
	local stride = cols + 1
	local foot: Sums, room: Sums, off: Sums = {}, {}, {}
	for x = 0, cols do
		foot[x], room[x], off[x] = 0, 0, 0
	end
	for z = 0, rows - 1 do
		local footRow, roomRow, offRow = 0, 0, 0
		local above, here = z * stride, (z + 1) * stride
		foot[here], room[here], off[here] = 0, 0, 0
		for x = 0, cols - 1 do
			local code = codes[z * cols + x]
			if code ~= nil then
				footRow += 1
				if code >= ScreenRoom.TAKEN then
					roomRow += 1
					if code == ScreenRoom.OFF then
						offRow += 1
					end
				end
			end
			foot[here + x + 1] = foot[above + x + 1] + footRow
			room[here + x + 1] = room[above + x + 1] + roomRow
			off[here + x + 1] = off[above + x + 1] + offRow
		end
	end
	return foot, room, off
end

-- Squares `sums` counted in [x0, x1) x [z0, z1), the part inside the plot.
local function countIn(request: Request, sums: Sums, x0: number, z0: number, x1: number, z1: number): number
	local cols, rows = request.cols, request.rows
	x0, z0 = math.max(x0, 0), math.max(z0, 0)
	x1, z1 = math.min(x1, cols), math.min(z1, rows)
	if x1 <= x0 or z1 <= z0 then
		return 0
	end
	local stride = cols + 1
	return sums[z1 * stride + x1] - sums[z0 * stride + x1] - sums[z1 * stride + x0] + sums[z0 * stride + x0]
end

-- The room in front of a screen at (x, z) turned `rotation`, w x d squares
-- (rotation 0 faces the street, -Z; 1 faces -X; 2 the back, +Z; 3 +X), and
-- the row just behind it: two boxes, [x0, x1) x [z0, z1) each.
local function boxesOf(
	rotation: number,
	x: number,
	z: number,
	w: number,
	d: number,
	room: number
): (number, number, number, number, number, number, number, number)
	if rotation == 0 then
		return x, z - room, x + w, z, x, z + d, x + w, z + d + 1
	elseif rotation == 2 then
		return x, z + d, x + w, z + d + room, x, z - 1, x + w, z
	elseif rotation == 1 then
		return x - room, z, x, z + d, x + w, z, x + w + 1, z + d
	end
	return x + w, z, x + w + room, z + d, x - 1, z, x, z + d
end

type Candidate = { spot: Spot, tier: number, distance: number }

-- Which comes first: the lower tier, then the nearer, then a fixed order.
local function comesFirst(
	tier: number,
	distance: number,
	rotation: number,
	z: number,
	x: number,
	other: Candidate
): boolean
	if tier ~= other.tier then
		return tier < other.tier
	end
	if distance ~= other.distance then
		return distance < other.distance
	end
	local spot = other.spot
	if rotation ~= spot.rotation then
		return rotation < spot.rotation
	end
	if z ~= spot.z then
		return z < spot.z
	end
	return x < spot.x
end

-- The `keep` best spots where the screen fits with its room in front, best
-- first (or, with `anyOne`, the first one found).
local function candidatesOf(request: Request, keep: number, anyOne: boolean): { Candidate }
	local cols, rows = request.cols, request.rows
	local room = request.room or ScreenRoom.ROOM_DEPTH
	local nearX = request.nearX or cols / 2
	local nearZ = request.nearZ or rows / 2
	local blockedFoot, blockedRoom, off = sumsOf(request)
	local stride = cols + 1
	local found: { Candidate } = {}
	for rotation = 0, 3 do
		local w = if rotation % 2 == 1 then request.depth else request.width
		local d = if rotation % 2 == 1 then request.width else request.depth
		for z = 0, rows - d do
			local top, bottom = z * stride, (z + d) * stride
			for x = 0, cols - w do
				-- Nothing under it (countIn, written out: this runs for every square).
				local under = blockedFoot[bottom + x + w]
					- blockedFoot[top + x + w]
					- blockedFoot[bottom + x]
					+ blockedFoot[top + x]
				if under == 0 then
					local rx0, rz0, rx1, rz1, bx0, bz0, bx1, bz1 = boxesOf(rotation, x, z, w, d, room)
					local inside = rx0 >= 0 and rz0 >= 0 and rx1 <= cols and rz1 <= rows
					if inside and countIn(request, blockedRoom, rx0, rz0, rx1, rz1) == 0 then
						-- The back row's squares inside the plot: all not yours
						-- (or none inside), or all blocked, or neither.
						local backSquares = math.max(math.min(bx1, cols) - math.max(bx0, 0), 0)
							* math.max(math.min(bz1, rows) - math.max(bz0, 0), 0)
						local tier = 2
						if countIn(request, off, bx0, bz0, bx1, bz1) == backSquares then
							tier = 0
						elseif countIn(request, blockedRoom, bx0, bz0, bx1, bz1) == backSquares then
							tier = 1
						end
						local dx = x + w / 2 - nearX
						local dz = z + d / 2 - nearZ
						local distance = dx * dx + dz * dz
						-- Kept in order, best first, at most `keep` of them.
						local at = #found + 1
						while at > 1 and comesFirst(tier, distance, rotation, z, x, found[at - 1]) do
							at -= 1
						end
						if at <= keep then
							table.insert(found, at, {
								spot = { x = x, z = z, rotation = rotation },
								tier = tier,
								distance = distance,
							})
							if #found > keep then
								table.remove(found)
							end
						end
						if anyOne then
							return found
						end
					end
				end
			end
		end
	end
	return found
end

-- Is there any spot for the screen?
function ScreenRoom.fits(request: Request): boolean
	return #candidatesOf(request, 1, true) > 0
end

-- The best spot for the screen, or nil. With `accept` (the full build
-- rules, BuildGrid.check), the best one it accepts of the first MAX_TRIES.
function ScreenRoom.best(request: Request, accept: ((spot: Spot) -> boolean)?): Spot?
	for _, candidate in candidatesOf(request, MAX_TRIES, false) do
		if accept == nil or accept(candidate.spot) then
			return candidate.spot
		end
	end
	return nil
end

return ScreenRoom
