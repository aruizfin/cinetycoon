--!strict
-- GuestEntry: where guests step onto the plot from the street, and off it
-- again (D-049, docs/22-BUILDING-PASS.md). [MVP]
--
-- Every guest used to step onto the plot at one fixed square on its front
-- edge, kept clear whatever the player built there (Andres's playtest #2:
-- "they all walk to the same place to enter which looks weird ... they
-- enter through where you have your entrance"). Now:
--
--   pick        the way in is the square on the plot's front row, open and
--               on the player's land, with the shortest walk to the ticket
--               counter (GuestPath.stepsFrom): in front of a walled
--               cinema's door, or of an open lobby's booth. The way out is
--               picked the same way from the seats on the ground, so a
--               cinema with one door uses it both ways.
--   aimIn       the street's ways (Greybox's StreetIn and StreetOut
--   aimOut      markers, made for the old fixed squares) aimed at those
--               squares instead: one along the sidewalk slides with the
--               door, so its walk stays as long; one over the zebra
--               crossing keeps the crossing and walks the sidewalk to the
--               door.
--   extraSeconds  how much longer the ways in are now: the booth waits
--               that much longer to sell, so nobody buys a ticket outside.
--
-- Points are plot-local studs: x along the street, z from the plot's
-- middle toward its back (the street is at the low z). Pure maths, unit
-- tested (tests/GuestEntry.spec.luau): Build works the squares out after
-- each change, GuestNpcs walks the ways.

local GuestEntry = {}

export type Point = { x: number, z: number }

local SAME = 1e-6 -- walks this close count as as long as each other
local ALONG = 0.5 -- studs: points this close to the same z are on one sidewalk line

-- The x of the front row's cell guests use: among `candidates` (cells on
-- row `row`, by x), the one `steps` (cell index -> cells walked,
-- GuestPath.stepsFrom) says is the shortest walk; between ones as near as
-- each other, the one nearest `preferX` (the plot's marker). Nil when none
-- of them can be walked to.
function GuestEntry.pick(
	steps: { [number]: number },
	cols: number,
	row: number,
	candidates: { number },
	preferX: number
): number?
	local bestX: number? = nil
	local bestSteps, bestAway = math.huge, math.huge
	for _, x in candidates do
		local walked = steps[row * cols + x]
		if walked ~= nil then
			local away = math.abs(x - preferX)
			if walked < bestSteps - SAME or (walked <= bestSteps + SAME and away < bestAway) then
				bestX, bestSteps, bestAway = x, walked, away
			end
		end
	end
	return bestX
end

-- Is every point of `way` on one line along the street (one sidewalk)?
local function runsAlong(way: { Point }): boolean
	local first = way[1]
	for _, point in way do
		if math.abs(point.z - first.z) > ALONG then
			return false
		end
	end
	return true
end

local function within(way: { Point }, reach: number): boolean
	for _, point in way do
		if math.abs(point.x) > reach + SAME then
			return false
		end
	end
	return true
end

-- A way in from the street, made to end on the sidewalk in front of a door
-- at x `fromX`, aimed at a door at x `toX` instead. A way along the
-- sidewalk slides with the door, so it is as long as before; where that
-- would take it past `reach` (studs from the plot's middle: as far along
-- the street as the street's own ways go, so on the lot's sidewalk) it
-- comes from the other side of the door instead. Any other way keeps its
-- points and walks from the last but one to the sidewalk in front of the
-- door.
function GuestEntry.aimIn(way: { Point }, fromX: number, toX: number, reach: number): { Point }
	local count = #way
	local out: { Point } = {}
	if count == 0 then
		return out
	end
	if count >= 2 and runsAlong(way) then
		local shift = toX - fromX
		for _, point in way do
			table.insert(out, { x = point.x + shift, z = point.z })
		end
		if within(out, reach) then
			return out
		end
		-- The same walk from the other side of the door.
		local mirrored: { Point } = {}
		for _, point in way do
			table.insert(mirrored, { x = toX - (point.x - fromX), z = point.z })
		end
		return mirrored
	end
	for index, point in way do
		table.insert(out, if index == count then { x = toX, z = point.z } else { x = point.x, z = point.z })
	end
	return out
end

local function reversed(way: { Point }): { Point }
	local out: { Point } = {}
	for index = #way, 1, -1 do
		table.insert(out, way[index])
	end
	return out
end

-- A way out to the street, made to start on the sidewalk in front of a
-- door at x `fromX`, from a door at x `toX` instead: `aimIn` walked
-- backwards.
function GuestEntry.aimOut(way: { Point }, fromX: number, toX: number, reach: number): { Point }
	return reversed(GuestEntry.aimIn(reversed(way), fromX, toX, reach))
end

local function length(way: { Point }): number
	local total = 0
	for index = 2, #way do
		local a, b = way[index - 1], way[index]
		total += math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	end
	return total
end

local function meanLength(ways: { { Point } }): number
	if #ways == 0 then
		return 0
	end
	local total = 0
	for _, way in ways do
		total += length(way)
	end
	return total / #ways
end

-- How many seconds longer the ways in `after` take than `before` did, on
-- the average way, at `speed` studs a second; never below 0. The booth
-- waits that much longer before it sells to a guest who just came, so
-- nobody buys a ticket outside (Config.GUEST_WALK_IN_SECONDS was tuned to
-- the street's own ways).
function GuestEntry.extraSeconds(before: { { Point } }, after: { { Point } }, speed: number): number
	if speed <= 0 then
		return 0
	end
	return math.max(0, (meanLength(after) - meanLength(before)) / speed)
end

return GuestEntry
