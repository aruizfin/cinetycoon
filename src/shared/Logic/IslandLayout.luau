--!strict
-- IslandLayout: where everything goes on the island map (D-034,
-- docs/13-CITY-ISLAND-MAP.md). Pure maths, unit tested
-- (tests/IslandLayout.spec.luau); Greybox turns it into parts and terrain.
--
-- Seen from above, with the island's centre at (0, 0):
--   * The plaza in the middle: the spawn and a landmark.
--   * A ring road around it, one straight piece in front of each lot.
--   * N square lots around the ring road, each facing the plaza, one cinema
--     plot per lot. A lot is the biggest a plot may ever grow (lotSize), so
--     plots can grow later without moving the map.
--   * Between two lots a town street runs out to the beach, with town
--     buildings on both sides wherever they fit.
--   * Grass behind the lots, then the beach, then the sea.
--
-- Angles are radians around Y, measured from +Z towards +X: the direction
-- `angle` is (sin angle, cos angle) in (x, z). A `yaw` is the turn for
-- CFrame.Angles(0, yaw, 0); a lot's yaw points its front (local -Z) at the
-- plaza, so its local +Z runs out through the lot and +X along its front.

local IslandLayout = {}

export type Params = {
	plotCount: number, -- lots around the plaza (Config.PLOT_COUNT)
	lotSize: number, -- studs: each lot is lotSize x lotSize, the biggest a plot may grow
	lotGap: number, -- studs between the front corners of two neighbouring lots
	sidewalk: number, -- studs: the pavement in front of the lots, and around the plaza
	roadWidth: number, -- studs: the ring road between the lots and the plaza
	minPlaza: number, -- studs: the plaza's radius is never smaller than this
	backYard: number, -- studs of grass behind the lots, before the beach
	beachWidth: number, -- studs of sand from the grass out to the sea
	firstAngle: number, -- where lot 1 sits (radians, from +Z towards +X)
}

export type Point = { x: number, z: number }

export type Lot = {
	index: number,
	yaw: number,
	front: Point, -- the middle of the lot's front edge, on the ring road's side
	out: Point, -- unit vector from the island's centre out through the lot: its local +Z
	right: Point, -- unit vector along its front edge: its local +X
}

-- A rectangle on the ground: its centre, its size along its own X (width)
-- and Z (depth), and its yaw.
export type Box = { x: number, z: number, width: number, depth: number, yaw: number }

export type TownSpot = Box & {
	wedge: number, -- the gap between lot `wedge` and the next lot
	side: number, -- -1 or 1: which side of the town street
}

export type TownOptions = {
	streetWidth: number, -- the town street down the middle of each gap between lots
	walkway: number, -- pavement between the street and the buildings
	margin: number, -- studs kept clear around lots, roads and other buildings
	step: number, -- studs between one building and the next along the street
	sizes: { { width: number, depth: number } }, -- tried biggest first
}

-- The island the greybox builds: 6 lots of 192 studs (6 x 6 land tiles of
-- 32 studs, D-034), about 1,070 studs across with the beach. A new table
-- each call, so a caller can change a number without changing anyone else's.
function IslandLayout.defaults(): Params
	return {
		plotCount = 6,
		lotSize = 192,
		lotGap = 48,
		sidewalk = 10,
		roadWidth = 28,
		minPlaza = 60,
		backYard = 48,
		beachWidth = 70,
		-- Lot 1 (the first one handed out) faces the plaza at an angle, not
		-- along X or Z, so a solo test plays on a turned plot.
		firstAngle = math.pi + math.pi / 6,
	}
end

-- The town along the streets between lots: 8 buildings in each gap.
function IslandLayout.defaultTown(): TownOptions
	return {
		streetWidth = 20,
		walkway = 6,
		margin = 6,
		step = 8,
		sizes = {
			{ width = 44, depth = 40 },
			{ width = 36, depth = 30 },
			{ width = 28, depth = 22 },
			{ width = 22, depth = 16 },
		},
	}
end

local function direction(angle: number): Point
	return { x = math.sin(angle), z = math.cos(angle) }
end

-- Half the angle between two lots.
local function halfStep(p: Params): number
	return math.pi / p.plotCount
end

-- Length of one side of the ring at distance `apothem` from the centre.
local function sideLength(p: Params, apothem: number): number
	if p.plotCount < 3 then
		return p.lotSize + p.lotGap -- two lots face each other: no corners to fill
	end
	return 2 * apothem * math.tan(halfStep(p))
end

-- Distance from the island's centre to the front edge of every lot.
function IslandLayout.apothem(p: Params): number
	local smallest = p.minPlaza + 2 * p.sidewalk + p.roadWidth
	if p.plotCount < 3 then
		return smallest
	end
	local half = halfStep(p)
	-- Each front corner stops `spare` short of the ring's corner, so the
	-- corners of two neighbouring lots are lotGap apart.
	local spare = p.lotGap / (2 * math.cos(half))
	return math.max(smallest, (p.lotSize / 2 + spare) / math.tan(half))
end

function IslandLayout.plazaRadius(p: Params): number
	return IslandLayout.apothem(p) - 2 * p.sidewalk - p.roadWidth
end

-- Every lot, lot 1 first, going round towards +X.
function IslandLayout.lots(p: Params): { Lot }
	local apothem = IslandLayout.apothem(p)
	local list: { Lot } = {}
	for index = 1, p.plotCount do
		local angle = p.firstAngle + (index - 1) * 2 * math.pi / p.plotCount
		local out = direction(angle)
		table.insert(list, {
			index = index,
			yaw = angle,
			front = { x = out.x * apothem, z = out.z * apothem },
			out = out,
			right = { x = math.cos(angle), z = -math.sin(angle) },
		})
	end
	return list
end

-- A point given in a lot's own frame (x along its front, z out through it,
-- 0 at the middle of its front edge), in island coordinates.
function IslandLayout.toWorld(lot: Lot, x: number, z: number): Point
	return {
		x = lot.front.x + lot.right.x * x + lot.out.x * z,
		z = lot.front.z + lot.right.z * x + lot.out.z * z,
	}
end

-- A rectangle in a lot's own frame: centred at (x, z), width along the front.
function IslandLayout.lotBox(lot: Lot, x: number, z: number, width: number, depth: number): Box
	local centre = IslandLayout.toWorld(lot, x, z)
	return { x = centre.x, z = centre.z, width = width, depth = depth, yaw = lot.yaw }
end

-- The whole lot.
function IslandLayout.lotArea(p: Params, lot: Lot): Box
	return IslandLayout.lotBox(lot, 0, p.lotSize / 2, p.lotSize, p.lotSize)
end

-- Where a plot's Base goes on a lot: centred across the lot, its front edge
-- on the lot's front edge, so a plot grows backwards and sideways.
function IslandLayout.plotCentre(lot: Lot, plotDepth: number): Point
	return IslandLayout.toWorld(lot, 0, plotDepth / 2)
end

-- The ring road's piece in front of a lot, and the sidewalks either side of
-- it. Each piece is as long as the outer edge of its band, so neighbouring
-- pieces overlap at the corners and leave no gap.
function IslandLayout.roadPiece(p: Params, lot: Lot): Box
	local width = sideLength(p, IslandLayout.apothem(p) - p.sidewalk)
	return IslandLayout.lotBox(lot, 0, -p.sidewalk - p.roadWidth / 2, width, p.roadWidth)
end

function IslandLayout.lotSidewalk(p: Params, lot: Lot): Box
	local width = sideLength(p, IslandLayout.apothem(p))
	return IslandLayout.lotBox(lot, 0, -p.sidewalk / 2, width, p.sidewalk)
end

function IslandLayout.plazaSidewalk(p: Params, lot: Lot): Box
	local width = sideLength(p, IslandLayout.apothem(p) - p.sidewalk - p.roadWidth)
	return IslandLayout.lotBox(lot, 0, -1.5 * p.sidewalk - p.roadWidth, width, p.sidewalk)
end

-- How far the corners of the lots reach from the centre.
local function lotReach(p: Params): number
	local back = IslandLayout.apothem(p) + p.lotSize
	return math.sqrt(back * back + (p.lotSize / 2) ^ 2)
end

-- The edge of the grass, where the beach starts.
function IslandLayout.islandRadius(p: Params): number
	return lotReach(p) + p.backYard
end

-- The far edge of the beach: the sea starts about here.
function IslandLayout.beachRadius(p: Params): number
	return IslandLayout.islandRadius(p) + p.beachWidth
end

-- The direction of the gap between lot `wedge` and the next lot.
function IslandLayout.wedgeAngle(p: Params, wedge: number): number
	return p.firstAngle + (wedge - 1) * 2 * math.pi / p.plotCount + halfStep(p)
end

-- Distance from the centre to the corner of the ring (where a town street
-- leaves the ring road): the corner of a ring at `apothem`.
local function cornerDistance(p: Params, apothem: number): number
	if p.plotCount < 3 then
		return apothem
	end
	return apothem / math.cos(halfStep(p))
end

-- The town street in the gap between lot `wedge` and the next lot: from the
-- ring road's middle line out to the beach.
function IslandLayout.townStreet(p: Params, wedge: number, streetWidth: number): Box
	local angle = IslandLayout.wedgeAngle(p, wedge)
	local from = cornerDistance(p, IslandLayout.apothem(p) - p.sidewalk - p.roadWidth / 2)
	local to = IslandLayout.islandRadius(p)
	local middle = direction(angle)
	local half = (from + to) / 2
	return { x = middle.x * half, z = middle.z * half, width = streetWidth, depth = to - from, yaw = angle }
end

-- STREET PROPS ---------------------------------------------------------------

-- On every lot's sidewalk, in the lot's own frame: the owner's sign on its
-- pylon by the front corner (Greybox) and a street lamp at each front corner
-- (IslandGreybox). Guests walking the sidewalk keep clear of them.
function IslandLayout.signSpot(p: Params): Point
	return { x = -(p.lotSize / 2 - 14), z = -p.sidewalk / 2 }
end

function IslandLayout.cornerLamps(p: Params): { Point }
	return {
		{ x = -(p.lotSize / 2 - 6), z = -p.sidewalk / 2 },
		{ x = p.lotSize / 2 - 6, z = -p.sidewalk / 2 },
	}
end

-- GUESTS ON THE STREET -------------------------------------------------------

-- Where guests walk outside a plot (docs/20-GUEST-ARRIVALS.md), in the lot's
-- own frame: x along its front, z out through it, 0 at the middle of its
-- front edge, so the street is z < 0. A guest appears at the first point of
-- a way in, walks it, and steps onto the plot at its entrance; a guest who
-- leaves walks out of the exit, along a way out, and is gone at its end
-- (GuestNpcs). Two ways each: along the sidewalk from beyond the door's side
-- of the plot, and from the plaza over the zebra crossing. Every point is on
-- a sidewalk (Greybox puts them at the kerb's height).
export type GuestWalks = {
	ins: { { Point } }, -- each ends on the sidewalk in front of the entrance
	outs: { { Point } }, -- each starts on the sidewalk in front of the exit
}

export type WalkOptions = {
	lane: number, -- studs out from the lot's front edge where guests walk along its sidewalk
	sideRun: number, -- studs along the sidewalk from where a guest appears to the entrance, and from the exit to where one goes
	crossingLane: number, -- studs from the crossing's middle: in on the entrance's side of it, out on the exit's
}

-- Clear of the lamps and the sign in the sidewalk's middle (5 studs out),
-- and the sign is never passed: it stands farther out than sideRun reaches.
function IslandLayout.defaultWalks(): WalkOptions
	return { lane = 2.5, sideRun = 44, crossingLane = 3 }
end

-- The ways in and out for a plot whose entrance and exit are at `entranceX`
-- and `exitX` along its front edge (the lot's frame).
function IslandLayout.guestWalks(
	p: Params,
	entranceX: number,
	exitX: number,
	options: WalkOptions
): GuestWalks
	local lane = -options.lane
	local byKerb = -p.sidewalk + 2 -- the lot's sidewalk, by the kerb, where the crossing lands
	local plazaWalk = -(1.5 * p.sidewalk + p.roadWidth) -- the middle of the plaza's sidewalk
	-- Guests come from beyond the entrance's side of the plot and leave beyond the exit's.
	local inSide = if entranceX > 0 then 1 else -1
	local outSide = if exitX < 0 then -1 else 1
	local inCrossing = inSide * options.crossingLane
	local outCrossing = outSide * options.crossingLane
	local atEntrance: Point = { x = entranceX, z = lane }
	local atExit: Point = { x = exitX, z = lane }
	return {
		ins = {
			{ { x = entranceX + inSide * options.sideRun, z = lane }, atEntrance },
			{ { x = inCrossing, z = plazaWalk }, { x = inCrossing, z = byKerb }, atEntrance },
		},
		outs = {
			{ atExit, { x = exitX + outSide * options.sideRun, z = lane } },
			{ atExit, { x = outCrossing, z = byKerb }, { x = outCrossing, z = plazaWalk } },
		},
	}
end

-- THE RED CARPET -------------------------------------------------------------

-- The photo spot in front of a cinema (D-103, docs/38-STAR-PHOTOS.md), in
-- the lot's own frame like the guests' ways: a wall on the far side of the
-- ring road that looks at the cinema, a mark in front of it for the star, and
-- a red carpet from there toward the door. So its owner sees the star from
-- the lobby, and nobody walks through the picture: guests keep to the
-- sidewalk and the zebra crossing, and no car drives on the ring road.
export type PhotoSet = {
	wall: Point, -- the middle of the wall's foot
	mark: Point, -- where the star stands, looking at the cinema
	carpetEnd: Point, -- the carpet's end, on the cinema's side
	camera: Point, -- where the photographer stands
	comes: { Point }, -- the star's way in: from the plaza's sidewalk, round the wall
	goes: { Point }, -- its way on, toward the door: down the carpet
	area: Box, -- everything on it, the fans too (`yaw` 0: along the lot's front)
}

local SET_X = -22 -- left of the zebra crossing, with room for the fans
local SET_HALF_WIDTH = 11 -- to the outer edge of the fans
local WALL_TO_MARK = 5.5
local MARK_TO_CAMERA = 19
local MARK_TO_CARPET_END = 12
local CAMERA_FROM_KERB = 0.5 -- studs in from the edge of the lot's sidewalk
local BEHIND_THE_WALL = 0.5 -- studs of road left there, at the very least
local ROUND_THE_WALL = 12 -- studs beside its middle where the star comes past

function IslandLayout.photoSet(p: Params): PhotoSet
	local farKerb = -(p.sidewalk + p.roadWidth)
	-- As close to the cinema as it can be with the camera outside everyone
	-- who walks the lot's sidewalk: the rest follows from there.
	local nearest = CAMERA_FROM_KERB - p.sidewalk
	local farthest = farKerb + BEHIND_THE_WALL + WALL_TO_MARK + MARK_TO_CAMERA
	local cameraZ = math.max(nearest, farthest)
	local markZ = cameraZ - MARK_TO_CAMERA
	local wallZ = markZ - WALL_TO_MARK
	local endZ = markZ + MARK_TO_CARPET_END
	local side = SET_X - ROUND_THE_WALL
	return {
		wall = { x = SET_X, z = wallZ },
		mark = { x = SET_X, z = markZ },
		carpetEnd = { x = SET_X, z = endZ },
		camera = { x = SET_X, z = cameraZ },
		comes = {
			{ x = side, z = farKerb - p.sidewalk / 2 },
			{ x = side, z = markZ - 1.5 },
			{ x = SET_X, z = markZ },
		},
		goes = { { x = SET_X, z = endZ + 1 } },
		area = {
			x = SET_X,
			z = (wallZ - BEHIND_THE_WALL + endZ + 1) / 2,
			width = 2 * SET_HALF_WIDTH,
			depth = endZ + 1 - (wallZ - BEHIND_THE_WALL),
			yaw = 0,
		},
	}
end

-- GEOMETRY -------------------------------------------------------------------

-- The four corners of a box, going round.
function IslandLayout.corners(box: Box): { Point }
	local ax, az = math.cos(box.yaw), -math.sin(box.yaw) -- its local +X
	local bx, bz = math.sin(box.yaw), math.cos(box.yaw) -- its local +Z
	local hw, hd = box.width / 2, box.depth / 2
	local list: { Point } = {}
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		table.insert(list, {
			x = box.x + ax * hw * s[1] + bx * hd * s[2],
			z = box.z + az * hw * s[1] + bz * hd * s[2],
		})
	end
	return list
end

-- The same box grown by `by` studs on every side.
function IslandLayout.grow(box: Box, by: number): Box
	return { x = box.x, z = box.z, width = box.width + 2 * by, depth = box.depth + 2 * by, yaw = box.yaw }
end

local function project(points: { Point }, ax: number, az: number): (number, number)
	local low, high = math.huge, -math.huge
	for _, point in points do
		local d = point.x * ax + point.z * az
		low = math.min(low, d)
		high = math.max(high, d)
	end
	return low, high
end

-- Do two boxes overlap? Touching edges do not count (separating axis test).
function IslandLayout.overlaps(a: Box, b: Box): boolean
	local pa, pb = IslandLayout.corners(a), IslandLayout.corners(b)
	for _, yaw in { a.yaw, b.yaw } do
		for _, axis in { { math.cos(yaw), -math.sin(yaw) }, { math.sin(yaw), math.cos(yaw) } } do
			local lowA, highA = project(pa, axis[1], axis[2])
			local lowB, highB = project(pb, axis[1], axis[2])
			if highA <= lowB + 1e-6 or highB <= lowA + 1e-6 then
				return false
			end
		end
	end
	return true
end

-- Is the point inside the box?
function IslandLayout.contains(box: Box, x: number, z: number): boolean
	local dx, dz = x - box.x, z - box.z
	local along = dx * math.cos(box.yaw) - dz * math.sin(box.yaw)
	local out = dx * math.sin(box.yaw) + dz * math.cos(box.yaw)
	return math.abs(along) <= box.width / 2 and math.abs(out) <= box.depth / 2
end

-- Farthest any corner of the box is from the island's centre, and nearest.
function IslandLayout.reach(box: Box): (number, number)
	local far, near = 0, math.huge
	for _, corner in IslandLayout.corners(box) do
		local d = math.sqrt(corner.x * corner.x + corner.z * corner.z)
		far = math.max(far, d)
		near = math.min(near, d)
	end
	return far, near
end

-- TOWN -----------------------------------------------------------------------

-- Spots for town buildings along every town street, both sides, biggest
-- that fits first. A spot never touches a lot, a road, another building or
-- the beach (`margin` studs clear), and faces its street.
function IslandLayout.townSpots(p: Params, options: TownOptions): { TownSpot }
	local lots = IslandLayout.lots(p)
	local blocked: { Box } = {}
	for _, lot in lots do
		table.insert(blocked, IslandLayout.grow(IslandLayout.lotArea(p, lot), options.margin))
	end
	local innerLimit = cornerDistance(p, IslandLayout.apothem(p)) + options.margin
	local outerLimit = IslandLayout.islandRadius(p) - options.margin
	local offset = options.streetWidth / 2 + options.walkway

	local spots: { TownSpot } = {}
	for wedge = 1, p.plotCount do
		local angle = IslandLayout.wedgeAngle(p, wedge)
		local along = direction(angle)
		local across = { x = math.cos(angle), z = -math.sin(angle) }
		for _, side in { -1, 1 } do
			local r = innerLimit
			while r < outerLimit do
				local placed = false
				for _, size in options.sizes do
					local centreAlong = r + size.width / 2
					local centreAcross = side * (offset + size.depth / 2)
					-- Its front (local -Z) faces the street: towards -side across.
					local yaw = math.atan2(side * across.x, side * across.z)
					local spot: TownSpot = {
						x = along.x * centreAlong + across.x * centreAcross,
						z = along.z * centreAlong + across.z * centreAcross,
						width = size.width,
						depth = size.depth,
						yaw = yaw,
						wedge = wedge,
						side = side,
					}
					local far, near = IslandLayout.reach(spot)
					local fits = far <= outerLimit and near >= innerLimit
					if fits then
						for _, other in blocked do
							if IslandLayout.overlaps(spot, other) then
								fits = false
								break
							end
						end
					end
					if fits then
						table.insert(spots, spot)
						table.insert(blocked, IslandLayout.grow(spot, options.margin))
						r += size.width + options.step
						placed = true
						break
					end
				end
				if not placed then
					r += options.step
				end
			end
		end
	end
	return spots
end

return IslandLayout
