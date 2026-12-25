--!strict
-- Which way a new seat faces, and whether seats see a screen (playtest round
-- 4, 2026-12-25: a row by the 2nd screen started sideways, one R turned it
-- the wrong way round, nothing said so, and its guests said CAN'T SEE!).
-- Build mode turns a seat's ghost to face the nearest screen it can see
-- until the player turns it with R, and warns before seats that see no
-- screen go in (Controllers/SeatAim).
--
-- Pure: no Roblox APIs and no requires. `sees` is passed in, so the warning
-- uses the very rule that makes guests say CAN'T SEE! (CrowdReactions.sees).
-- Plot-local studs, as BuildGrid: x across the plot, z from the street (-Z)
-- to the back. A turn is BuildGrid's (CFrame.Angles(0, turn * pi / 2, 0)):
-- at turn 0 a thing faces the street, (0, -1), and at turn 2 the back, so a
-- seat faces a screen squarely when its turn is the screen's plus 2. A seat
-- counts a screen when it is in front of the picture, on the seat's own
-- floor or on a floor below that isn't the basement (a balcony looks down
-- over its edge; the ground hides the basement), as Showtimes.assignScreens
-- counts them. Walls are left out, as there. Unit tested in
-- tests/SeatFacing.spec.

local SeatFacing = {}

export type Screen = {
	x: number, -- the middle of its picture, plot-local studs
	z: number,
	rotation: number, -- its turn: the picture faces SeatFacing.direction(rotation)
	level: number, -- 0 the ground, 1 to 3 upstairs, -1 the basement
	halfWidth: number, -- studs from the middle to each end of the picture
}

-- A seat where it would stand, as BuildGrid.seatSpots gives them.
export type Spot = { x: number, z: number, rotation: number }

-- CrowdReactions.sees: whether a guest facing (lookX, lookZ) sees a picture
-- whose middle is (dx, dz) from them, facing (frontX, frontZ).
export type SeesRule = (
	dx: number,
	dz: number,
	lookX: number,
	lookZ: number,
	frontX: number,
	frontZ: number,
	halfWidth: number
) -> boolean

local DIRECTIONS: { [number]: { number } } = {
	[0] = { 0, -1 },
	[1] = { -1, 0 },
	[2] = { 0, 1 },
	[3] = { 1, 0 },
}

-- The way a thing turned `rotation` faces, flat and one stud long.
function SeatFacing.direction(rotation: number): (number, number)
	local way = DIRECTIONS[rotation % 4]
	return way[1], way[2]
end

-- The turn that faces `screen` squarely.
function SeatFacing.facing(screen: Screen): number
	return (screen.rotation + 2) % 4
end

-- Whether a seat at (x, z) on `level` counts `screen`, and if so how well:
-- 1 on its own floor, 2 on a floor below. Nil: behind the picture, beside
-- it, or on a floor it can't see.
local function rankOf(screen: Screen, x: number, z: number, level: number): number?
	local frontX, frontZ = SeatFacing.direction(screen.rotation)
	if (x - screen.x) * frontX + (z - screen.z) * frontZ <= 0 then
		return nil
	end
	if screen.level == level then
		return 1
	elseif screen.level < level and screen.level >= 0 then
		return 2
	end
	return nil
end

-- Whether a guest at (x, z) facing `rotation` sees `screen`.
local function seesScreen(screen: Screen, x: number, z: number, rotation: number, sees: SeesRule): boolean
	local lookX, lookZ = SeatFacing.direction(rotation)
	local frontX, frontZ = SeatFacing.direction(screen.rotation)
	return sees(screen.x - x, screen.z - z, lookX, lookZ, frontX, frontZ, screen.halfWidth)
end

-- The turn for a new seat on `level`: facing the nearest screen it would see
-- that way (its own floor first), else the nearest whose picture it is in
-- front of. Nil when it is in front of none: nothing turns it.
-- `middleAt(turn)` is the seat's middle at that turn. Some middles move half
-- a cell as they turn (a recliner's), so each screen is judged from the
-- middle at the turn that faces it, never at the turn the ghost has now:
-- halfway between two screens that flipped it back and forth for good.
function SeatFacing.turnToward(
	screens: { Screen },
	middleAt: (turn: number) -> (number, number),
	level: number,
	sees: SeesRule
): number?
	local seen: Screen?, near: Screen? = nil, nil
	local seenRank, seenDistance = math.huge, math.huge
	local nearRank, nearDistance = math.huge, math.huge
	for _, screen in screens do
		local turn = SeatFacing.facing(screen)
		local x, z = middleAt(turn)
		local rank = rankOf(screen, x, z, level)
		if rank then
			local dx, dz = screen.x - x, screen.z - z
			local distance = dx * dx + dz * dz
			if rank < nearRank or (rank == nearRank and distance < nearDistance) then
				near, nearRank, nearDistance = screen, rank, distance
			end
			local better = rank < seenRank or (rank == seenRank and distance < seenDistance)
			if better and seesScreen(screen, x, z, turn, sees) then
				seen, seenRank, seenDistance = screen, rank, distance
			end
		end
	end
	local screen = seen or near
	return if screen then SeatFacing.facing(screen) else nil
end

-- Whether a seat at `spot` on `level` sees a screen: one it counts passes
-- `sees`, as its guest's eyes would.
function SeatFacing.sees(screens: { Screen }, spot: Spot, level: number, sees: SeesRule): boolean
	for _, screen in screens do
		if
			rankOf(screen, spot.x, spot.z, level) and seesScreen(screen, spot.x, spot.z, spot.rotation, sees)
		then
			return true
		end
	end
	return false
end

-- How many of an item's seats (`spots`, on `level`) see a screen.
function SeatFacing.seeing(screens: { Screen }, spots: { Spot }, level: number, sees: SeesRule): number
	local count = 0
	for _, spot in spots do
		if SeatFacing.sees(screens, spot, level, sees) then
			count += 1
		end
	end
	return count
end

-- Whether none of an item's seats sees a screen: then build mode warns
-- before it goes in. False with no seats, or with no screen at all.
function SeatFacing.blind(screens: { Screen }, spots: { Spot }, level: number, sees: SeesRule): boolean
	return #screens > 0 and #spots > 0 and SeatFacing.seeing(screens, spots, level, sees) == 0
end

-- The first turn after `from`, in the order R gives them, at which some of
-- an item's seats (`spotsAt(turn)`) see a screen; nil when no turn does.
function SeatFacing.turnThatSees(
	screens: { Screen },
	spotsAt: (turn: number) -> { Spot },
	level: number,
	sees: SeesRule,
	from: number
): number?
	for step = 1, 3 do
		local turn = (from + step) % 4
		if SeatFacing.seeing(screens, spotsAt(turn), level, sees) > 0 then
			return turn
		end
	end
	return nil
end

return SeatFacing
