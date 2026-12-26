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
-- The spots are Logic/StartSpot's, and Logic/ScreenRoom's for a screen;
-- every one passes BuildGrid.check, the server's own rules. Only a start:
-- the mouse or a finger then moves the ghost as ever.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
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

-- A new seat, facing its screen, in front of one with room for it.
local function seatSpot(ask: Ask): (Spot?, boolean)
	local params, def = ask.params, ask.def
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
	local rooms: { StartSpot.Room } = {}
	for index, screen in screens do
		local item = BuildCatalog.byId[placements[index].itemId]
		local dx, dz = SeatFacing.direction(screen.rotation)
		local audience = item.audience or 0
		table.insert(spots, {
			id = index,
			x = screen.x,
			z = screen.z,
			dx = dx,
			dz = dz,
			room = audience,
			level = screen.level,
		})
		local cx, cz = BuildGrid.centreCells(item, placements[index])
		local distance = (cx - ask.aimX) ^ 2 + (cz - ask.aimZ) ^ 2
		-- Screens on other floors have their rows there.
		table.insert(rooms, { free = if screen.level == ask.level then audience else 0, distance = distance })
	end
	for _, index in Showtimes.assignScreens(seats, spots) do
		rooms[index].free -= 1
	end
	for try, index in StartSpot.roomsFor(rooms, #(def.seats or {})) do
		local screen, placed = screens[index], placements[index]
		local foot = BuildGrid.footprint(BuildCatalog.byId[placed.itemId], placed)
		local turn = SeatFacing.facing(screen)
		local w, d = BuildGrid.size(def, turn)
		local function takes(x: number, z: number): boolean
			if not fits(ask, x, z, turn) then
				return false
			end
			local placement: Placement = { placedId = 0, itemId = def.id, x = x, z = z, rotation = turn }
			-- The ghost must keep facing this screen (a nearer one would turn it).
			local kept = SeatAim.turn(params, ask.layout, def, turn, x + w // 2, z + d // 2, ask.level)
			return kept == turn and not SeatAim.blind(params, ask.layout, def, placement)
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
		local spot, done = seatSpot(ask)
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

return StartAim
