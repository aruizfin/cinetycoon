--!strict
-- StartAim: where build mode puts a new thing's ghost when you pick its card
-- (round 4 playtest, 2026-12-25, run 3), so PLACE is ready at once wherever
-- the camera looks. Client only, and only while building.
--
--   * Seats go in front of the nearest screen that still has room for them,
--     as the next row, facing it: with one full room and one new one, the
--     row started in the full one with PLACE grey.
--   * A statue (an award, D-093) goes in the middle of the lobby, between the
--     counters' lines, with a walk all round it: it is there to be seen, and
--     all four started on seats or in a line.
--   * A screen that can't stand where you look goes where one does, turned
--     to face its room (D-065: a screen is wider than a land tile).
--   * Lights, decor and the like go on the free spot nearest to where you
--     look. Walls, floors and counters stay there: they swap with what is
--     there, go on top of it or start a line (D-031, D-053).
--
-- After PLACE the next seat's ghost hops too (`next`; round 5 playtest,
-- finding 1): beside the one just placed, else the next row or the next
-- screen with room, never where it would shut guests off from a seat, a
-- counter or a stair. So a row is a few taps on PLACE. Seats only: they come
-- in rows; anything else stays where you put it.
--
-- The spots are Logic/StartSpot's, and Logic/ScreenRoom's for a screen;
-- every one passes BuildGrid.check, the server's own rules. Only a start:
-- the mouse or a finger then moves the ghost as ever.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local GuestPath = require(Logic:WaitForChild("GuestPath"))
local SeatFacing = require(Logic:WaitForChild("SeatFacing"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))
local StartSpot = require(Logic:WaitForChild("StartSpot"))

local SeatAim = require(script.Parent:WaitForChild("SeatAim"))

type Placement = BuildGrid.Placement
type ItemDef = BuildCatalog.ItemDef

export type Ask = {
	params: BuildGrid.Params,
	catalog: BuildGrid.Catalog,
	grid: BuildGrid.Context, -- your land and what stands on it
	layout: { Placement },
	def: ItemDef, -- what was picked
	rotation: number, -- its turn now
	lift: number?, -- how high it hangs (D-049), nil for the floor
	aimX: number, -- the square you look at
	aimZ: number,
	level: number, -- the floor you build on
	-- Where a screen fits near a square (BuildLand.screenSpot).
	screenSpot: (
		grid: BuildGrid.Context,
		nearX: number,
		nearZ: number,
		accept: (spot: Spot) -> boolean
	) -> Spot?,
}

-- The placement's corner and its turn.
export type Spot = { x: number, z: number, rotation: number }

-- What stays where you look, blocked or not.
local STAYS: { [string]: boolean } = { Walls = true, Floors = true, Counters = true }
-- Guests walk up to a seat this far behind its middle (Build.SEAT_APPROACH_STUDS).
local APPROACH_STUDS = 2.5
-- `next` looks at the ways of guests for this many spots at most: each look
-- walks the whole floor (a few milliseconds on a phone).
local MOST_WALKS = 8

-- Whether a seat may go with its corner at (x, z), turned `rotation`.
type May = (x: number, z: number, rotation: number) -> boolean

-- The screens of a layout, each as placed and with how many more seats it can
-- show its film to, in the same order; the same as rooms for a new row on
-- this floor; and which screen each seat ("placedId:index") watches.
type Shown = {
	screens: { SeatFacing.Screen },
	placements: { Placement },
	left: { number },
	rooms: { StartSpot.Room },
	watches: { [string]: number },
}

local StartAim = {}

-- Whether the build rules take it with its corner at (x, z).
local function fits(ask: Ask, x: number, z: number, rotation: number): boolean
	local placement: Placement = {
		placedId = 0,
		itemId = ask.def.id,
		x = x,
		z = z,
		rotation = rotation,
		level = if ask.level ~= 0 then ask.level else nil,
		lift = if ask.lift ~= 0 then ask.lift else nil,
	}
	return (BuildGrid.check(ask.params, ask.catalog, ask.grid, placement, nil))
end

-- Whether every square of `rect` is your land with nothing standing on it
-- (carpets and lines are fine): people can walk there.
local function walkable(ask: Ask, rect: StartSpot.Rect): boolean
	local params, grid = ask.params, ask.grid
	for z = rect.z0, rect.z1 - 1 do
		for x = rect.x0, rect.x1 - 1 do
			if x < 0 or z < 0 or x >= params.cols or z >= params.rows then
				return false
			end
			if grid.occupancy.items[BuildGrid.cellIndex(params, x, z, ask.level)] then
				return false
			end
			local tile = `{x // params.cellsPerTile + 1},{z // params.cellsPerTile + 1}`
			if ask.level == 0 and not grid.owned[tile] then
				return false
			end
		end
	end
	return true
end

local function shown(ask: Ask): Shown
	local params = ask.params
	local seats: { Showtimes.SeatSpot } = {}
	for _, placed in ask.layout do
		local item = BuildCatalog.byId[placed.itemId]
		if item and item.seats then
			for index, seat in BuildGrid.seatSpots(params, item, placed) do
				local dx, dz = SeatFacing.direction(seat.rotation)
				table.insert(seats, {
					id = `{placed.placedId}:{index}`,
					x = seat.x,
					z = seat.z,
					dx = dx,
					dz = dz,
					level = BuildGrid.levelOf(placed),
				})
			end
		end
	end
	local screens, placements = SeatAim.screens(params, ask.layout)
	local spots: { Showtimes.ScreenSpot } = {}
	local left: { number } = {}
	for index, screen in screens do
		local item = BuildCatalog.byId[placements[index].itemId]
		local dx, dz = SeatFacing.direction(screen.rotation)
		table.insert(left, item.audience or 0)
		table.insert(spots, {
			id = index,
			x = screen.x,
			z = screen.z,
			dx = dx,
			dz = dz,
			room = left[index],
			level = screen.level,
		})
	end
	local watches = Showtimes.assignScreens(seats, spots)
	for _, index in watches do
		left[index] -= 1
	end
	local rooms: { StartSpot.Room } = {}
	for index, screen in screens do
		local cx, cz = BuildGrid.centreCells(BuildCatalog.byId[placements[index].itemId], placements[index])
		local distance = (cx - ask.aimX) ^ 2 + (cz - ask.aimZ) ^ 2
		-- Screens on other floors have their rows there.
		table.insert(
			rooms,
			{ free = if screen.level == ask.level then left[index] else 0, distance = distance }
		)
	end
	return { screens = screens, placements = placements, left = left, rooms = rooms, watches = watches }
end

-- Whether a seat may go there and faces the screen it faces now: a nearer
-- one would turn the ghost.
local function seatTakes(ask: Ask, x: number, z: number, turn: number): boolean
	if not fits(ask, x, z, turn) then
		return false
	end
	local params, def = ask.params, ask.def
	local w, d = BuildGrid.size(def, turn)
	local placement: Placement = { placedId = 0, itemId = def.id, x = x, z = z, rotation = turn }
	local kept = SeatAim.turn(params, ask.layout, def, turn, x + w // 2, z + d // 2, ask.level)
	return kept == turn and not SeatAim.blind(params, ask.layout, def, placement)
end

-- A new seat, facing its screen, in front of one with room for it. `may`:
-- what else it must pass.
local function seatSpot(ask: Ask, cinema: Shown, may: May?): (Spot?, boolean)
	local def = ask.def
	for try, index in StartSpot.roomsFor(cinema.rooms, #(def.seats or {})) do
		local screen, placed = cinema.screens[index], cinema.placements[index]
		local foot = BuildGrid.footprint(BuildCatalog.byId[placed.itemId], placed)
		local turn = SeatFacing.facing(screen)
		local w, d = BuildGrid.size(def, turn)
		local function takes(x: number, z: number): boolean
			return seatTakes(ask, x, z, turn) and (may == nil or may(x, z, turn))
		end
		local stalls = StartSpot.stalls(foot, screen.rotation)
		local x, z = BuildGrid.anchorAt(def, turn, ask.aimX, ask.aimZ)
		if
			try == 1
			and x >= stalls.x0
			and z >= stalls.z0
			and x + w <= stalls.x1
			and z + d <= stalls.z1
			and takes(x, z)
		then
			return nil, true -- you look at a free place in that room: there
		end
		local rowX, rowZ = StartSpot.row(foot, screen.rotation, w, d, takes, function(rect)
			return walkable(ask, rect)
		end)
		if rowX and rowZ then
			return { x = rowX, z = rowZ, rotation = turn }, true
		end
	end
	return nil, false
end

-- The square behind each seat of `def` at `placement`, where guests walk up.
local function approaches(params: BuildGrid.Params, def: ItemDef, placement: Placement): { GuestPath.Cell }
	local cells: { GuestPath.Cell } = {}
	for _, seat in BuildGrid.seatSpots(params, def, placement) do
		local dx, dz = SeatFacing.direction(seat.rotation)
		local x, z = BuildGrid.cellAt(params, seat.x - dx * APPROACH_STUDS, seat.z - dz * APPROACH_STUDS)
		table.insert(cells, { x = x, z = z })
	end
	return cells
end

-- The squares guests walk to on this floor: behind each seat, along each
-- counter's line and at each end of a stair.
local function guestGoals(ask: Ask): { GuestPath.Cell }
	local params = ask.params
	local goals: { GuestPath.Cell } = {}
	for _, placed in ask.layout do
		local item = BuildCatalog.byId[placed.itemId]
		if item == nil then
			continue
		end
		if item.seats and BuildGrid.levelOf(placed) == ask.level then
			for _, cell in approaches(params, item, placed) do
				table.insert(goals, cell)
			end
		end
		local line = if ask.level == 0 then BuildGrid.laneRect(item, placed) else nil
		if line then
			table.insert(goals, { x = (line.x0 + line.x1) // 2, z = (line.z0 + line.z1) // 2 })
		end
	end
	for _, stair in BuildGrid.stairsOf(ask.catalog, ask.layout) do
		if stair.level == ask.level then
			table.insert(goals, { x = math.floor(stair.low.x), z = math.floor(stair.low.z) })
		elseif stair.level + 1 == ask.level then
			table.insert(goals, { x = math.floor(stair.high.x), z = math.floor(stair.high.z) })
		end
	end
	return goals
end

-- Whether guests still get everywhere they get to from `placed` with one
-- more seat there, and to that seat too. Only for the first MOST_WALKS spots
-- asked about; no to the rest.
local function waysStayOpen(ask: Ask, placed: Placement): May
	local params, def = ask.params, ask.def
	local grid: GuestPath.Grid = {
		cols = params.cols,
		rows = params.rows,
		blocked = BuildGrid.blockedForGuests(
			params,
			ask.catalog,
			ask.layout,
			ask.grid.occupancy,
			ask.level,
			ask.grid.upper
		),
	}
	local from = approaches(params, def, placed)[1]
	local before = GuestPath.reachable(grid, from)
	local goals: { GuestPath.Cell } = {}
	for _, goal in guestGoals(ask) do
		if GuestPath.canReach(grid, before, goal) then
			table.insert(goals, goal)
		end
	end
	local walks = 0
	return function(x: number, z: number, rotation: number): boolean
		walks += 1
		if walks > MOST_WALKS then
			return false
		end
		local seat: Placement = { placedId = 0, itemId = def.id, x = x, z = z, rotation = rotation }
		local rect = BuildGrid.footprint(def, seat)
		local shut: { number } = {}
		for cellZ = rect.z0, rect.z1 - 1 do
			for cellX = rect.x0, rect.x1 - 1 do
				local cell = cellZ * params.cols + cellX
				if not grid.blocked[cell] then
					grid.blocked[cell] = true
					table.insert(shut, cell)
				end
			end
		end
		local after = GuestPath.reachable(grid, from)
		local open = true
		for _, list in { goals, approaches(params, def, seat) } do
			for _, goal in list do
				open = open and GuestPath.canReach(grid, after, goal)
			end
		end
		for _, cell in shut do
			grid.blocked[cell] = nil
		end
		return open
	end
end

-- The lobby's middle, in squares: between the counters' lines on the ground.
-- Nil with no counter.
local function lobby(ask: Ask): (number?, number?)
	local x, z, count = 0, 0, 0
	for _, placed in ask.layout do
		local item = BuildCatalog.byId[placed.itemId]
		local line = if item then BuildGrid.laneRect(item, placed) else nil
		if line then
			x += (line.x0 + line.x1) / 2
			z += (line.z0 + line.z1) / 2
			count += 1
		end
	end
	if count == 0 then
		return nil, nil
	end
	return x / count, z / count
end

-- A statue: in the lobby, with a walk all round it.
local function statueSpot(ask: Ask): Spot?
	local rotation = ask.rotation
	local w, d = BuildGrid.size(ask.def, rotation)
	local middleX, middleZ = lobby(ask)
	if ask.level ~= 0 or middleX == nil or middleZ == nil then
		return nil
	end
	local spotX, spotZ = StartSpot.near(
		math.floor(middleX - w / 2 + 0.5),
		math.floor(middleZ - d / 2 + 0.5),
		function(x: number, z: number): boolean
			return fits(ask, x, z, rotation)
				and walkable(ask, { x0 = x - 1, z0 = z - 1, x1 = x + w + 1, z1 = z + d + 1 })
		end
	)
	return if spotX and spotZ then { x = spotX, z = spotZ, rotation = rotation } else nil
end

-- Where the ghost of `ask.def` starts; nil: where you look. And whether
-- that is because a screen fits nowhere on your land.
function StartAim.find(ask: Ask): (Spot?, boolean)
	local def = ask.def
	local rotation = ask.rotation
	if STAYS[def.category] then
		return nil, false
	elseif def.audience then
		local x, z = BuildGrid.anchorAt(def, rotation, ask.aimX, ask.aimZ)
		if ask.level ~= 0 or fits(ask, x, z, rotation) then
			return nil, false
		end
		local spot = ask.screenSpot(ask.grid, ask.aimX, ask.aimZ, function(found: Spot): boolean
			return fits(ask, found.x, found.z, found.rotation)
		end)
		return spot, spot == nil
	elseif def.seats then
		local spot, done = seatSpot(ask, shown(ask))
		if done then
			return spot, false
		end
		rotation = SeatAim.turn(ask.params, ask.layout, def, rotation, ask.aimX, ask.aimZ, ask.level)
	elseif def.award then
		local spot = statueSpot(ask)
		if spot then
			return spot, false
		end
	end
	local fromX, fromZ = BuildGrid.anchorAt(def, rotation, ask.aimX, ask.aimZ)
	local spotX, spotZ = StartSpot.near(fromX, fromZ, function(x: number, z: number): boolean
		return fits(ask, x, z, rotation)
	end)
	if spotX == nil or spotZ == nil or (spotX == fromX and spotZ == fromZ) then
		return nil, false
	end
	return { x = spotX, z = spotZ, rotation = rotation }, false
end

-- Where the ghost goes once `placed` (one of `ask.def`) landed, with the
-- square you look at on it: the next seat beside it, else in the next row or
-- at the next screen with room. Nil: it stays there.
function StartAim.next(ask: Ask, placed: Placement): Spot?
	local params, def = ask.params, ask.def
	if def.seats == nil then
		return nil
	end
	-- The plot on this screen may not have it yet: the server's answer can
	-- come first.
	local layout = table.clone(ask.layout)
	local landed: Placement = table.clone(placed)
	landed.placedId = -1 -- 0 is the ghost
	table.insert(layout, landed)
	for index = 1, #layout - 1 do
		local other = layout[index]
		if
			other.itemId == placed.itemId
			and other.x == placed.x
			and other.z == placed.z
			and BuildGrid.levelOf(other) == BuildGrid.levelOf(placed)
		then
			landed = other
			table.remove(layout)
			break
		end
	end
	if BuildGrid.seatCount(ask.catalog, layout) + #def.seats > BuildGrid.audience(ask.catalog, layout) then
		return nil -- every screen has all the seats it can show to
	end
	local now = table.clone(ask)
	now.layout = layout
	now.grid = table.clone(ask.grid)
	now.grid.occupancy = BuildGrid.occupancy(params, ask.catalog, layout)

	local cinema = shown(now)
	local open = waysStayOpen(now, landed)
	local turn = landed.rotation
	local w, d = BuildGrid.size(def, turn)
	local alongX = turn % 2 == 0
	local index = cinema.watches[`{landed.placedId}:1`]
	local screen = if index then cinema.screens[index] else nil
	-- Turned away from every screen by hand (R): in that row, or nowhere.
	local blind = screen == nil or SeatAim.blind(params, layout, def, landed)
	if blind or cinema.left[index] >= #def.seats then
		local wide = if alongX then w else d
		local reach, first = wide, 1
		local stalls: StartSpot.Rect? = nil
		if screen and not blind then
			local on = cinema.placements[index]
			local area =
				StartSpot.stalls(BuildGrid.footprint(BuildCatalog.byId[on.itemId], on), screen.rotation)
			local from, to = if alongX then area.x0 else area.z0, if alongX then area.x1 else area.z1
			local middle = (if alongX then landed.x else landed.z) + wide / 2
			stalls = area
			reach = to - from
			first = if middle > (from + to) / 2 then -1 else 1
		end
		local x, z = StartSpot.beside(landed.x, landed.z, alongX, wide, reach, first, function(atX, atZ)
			if blind then
				return fits(now, atX, atZ, turn) and open(atX, atZ, turn)
			end
			local area = stalls :: StartSpot.Rect
			-- Right beside it, or anywhere in front of that screen.
			local near = math.abs(if alongX then atX - landed.x else atZ - landed.z) <= wide + 1
			local inside = if alongX
				then atX >= area.x0 and atX + w <= area.x1
				else atZ >= area.z0 and atZ + d <= area.z1
			return (near or inside) and seatTakes(now, atX, atZ, turn) and open(atX, atZ, turn)
		end)
		if x and z then
			return { x = x, z = z, rotation = turn }
		end
	end
	if blind then
		return nil
	end
	return (seatSpot(now, cinema, open))
end

return StartAim
