--!strict
-- The starter cinema new players get (D-056, D-102, docs/25-STARTER-CINEMA.md).
-- It has to look like a cinema and still work like the bare one did: guests
-- walk in at its open front and out again, both lines keep every spot,
-- every seat is reached in clear lines, the owner's spawn and the front's
-- middle stay open, there is room for the next seats, and every piece is a
-- gift worth $0.
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GuestEntry = require("../src/shared/Logic/GuestEntry")
local GuestPath = require("../src/shared/Logic/GuestPath")

type Cell = GuestPath.Cell
type Grid = GuestPath.Grid
type Placement = BuildGrid.Placement

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local START_TILES = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }
local SETTINGS = BuildCatalog.settings
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end

-- Greybox.luau's markers, in plot-local studs: the owner spawns at
-- OwnerSpawn; GuestEntrance and GuestExit only break ties between doors
-- (Build.doors).
local SPAWN_X, SPAWN_Z = 0, -58
local ENTRANCE_X, EXIT_X = -30, 30
local SEAT_APPROACH_STUDS = 2.5 -- Build.SEAT_APPROACH_STUDS: where a guest walks to for a seat
-- The front row's cells a guest can walk through: the opening of the Grand
-- Entrance, 12 of its 16 cells (D-102). Glass stands to each side of it.
local FRONT_OPEN_FROM, FRONT_OPEN_TO = 26, 37

local function starter(): { Placement }
	return (BuildGrid.fromStarter(BuildCatalog.starter, 1))
end

-- What Build keeps clear: the cells round the owner's spawn
-- (settings.clearMarkers).
local function reserved(): { [number]: boolean }
	local cells = {}
	local cx, cz = BuildGrid.cellAt(PARAMS, SPAWN_X, SPAWN_Z)
	BuildGrid.reserveAround(PARAMS, cells, cx, cz, SETTINGS.keepClear)
	return cells
end

local function contextFor(layout: { Placement }): BuildGrid.Context
	return {
		owned = START_TILES,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
		reserved = reserved(),
	}
end

-- The ground's walk grid, as Build.recompute draws it.
local function gridFor(layout: { Placement }): Grid
	local occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout)
	return {
		cols = PARAMS.cols,
		rows = PARAMS.rows,
		blocked = BuildGrid.blockedForGuests(PARAMS, CATALOG, layout, occupancy),
		doors = BuildGrid.walkways(CATALOG, layout),
	}
end

local function cellOf(x: number, z: number): Cell
	local cx, cz = BuildGrid.cellAt(PARAMS, x, z)
	return { x = cx, z = cz }
end

local function find(layout: { Placement }, itemId: string): Placement
	for _, placement in layout do
		if placement.itemId == itemId then
			return placement
		end
	end
	error(`the starter cinema has no {itemId}`)
end

-- A counter's line spots as cells, spot 1 at the counter (Build.recompute).
local function lineOf(layout: { Placement }, itemId: string): { Cell }
	local spots = BuildGrid.lineSpots(
		PARAMS,
		CATALOG[itemId],
		find(layout, itemId),
		SETTINGS.lineSpots,
		SETTINGS.lineSpacing,
		SETTINGS.lineGap,
		SETTINGS.lineFold
	)
	local cells: { Cell } = {}
	for _, spot in spots do
		table.insert(cells, cellOf(spot.x, spot.z))
	end
	return cells
end

-- Each seat's cell and the cell a guest walks to for it, 2.5 studs behind.
local function seatsOf(layout: { Placement }): ({ Cell }, { Cell })
	local seats: { Cell } = {}
	local approaches: { Cell } = {}
	for _, placement in layout do
		for _, seat in BuildGrid.seatSpots(PARAMS, CATALOG[placement.itemId], placement) do
			local bx, bz = BuildGrid.rotate(0, SEAT_APPROACH_STUDS, seat.rotation)
			table.insert(seats, cellOf(seat.x, seat.z))
			table.insert(approaches, cellOf(seat.x + bx, seat.z + bz))
		end
	end
	return seats, approaches
end

-- Build.frontDoor: the front row's open cell on owned land with the
-- shortest walk from `sources`; between ones as near, the one nearest the
-- marker. Nil when none can be walked to.
local function frontDoor(grid: Grid, sources: { Cell }, markerX: number): number?
	local candidates: { number } = {}
	local goals: { [number]: boolean } = {}
	for x = 0, PARAMS.cols - 1 do
		local col, row = BuildGrid.tileOf(PARAMS, x, 0)
		if START_TILES[`{col},{row}`] and GuestPath.isOpen(grid, x, 0) then
			table.insert(candidates, x)
			goals[x] = true
		end
	end
	local steps = GuestPath.stepsFrom(grid, sources, goals)
	return GuestEntry.pick(steps, PARAMS.cols, 0, candidates, cellOf(markerX, -63).x)
end

-- The whole walk (from, the corners, to) in clear straight lines, except
-- the first leg out of a blocked start and the last leg into a blocked end
-- (as in GuestPath.spec.luau).
local function walkIsClear(grid: Grid, from: Cell, to: Cell): boolean
	local points: { Cell } = { from }
	for _, corner in GuestPath.corners(grid, from, to) do
		table.insert(points, corner)
	end
	table.insert(points, to)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local outOfBlockedStart = index == 2 and not GuestPath.isOpen(grid, a.x, a.z)
		local intoBlockedEnd = index == #points and not GuestPath.isOpen(grid, b.x, b.z)
		if not outOfBlockedStart and not intoBlockedEnd and not GuestPath.clearLine(grid, a, b) then
			return false
		end
	end
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the starter cinema (D-056)", function()
		it("is made of catalog pieces in their own paint and heights, every one a gift", function()
			for _, entry in BuildCatalog.starter do
				local def = BuildCatalog.byId[entry.itemId]
				assert(def, `unknown item {entry.itemId}`)
				if entry.color ~= nil or entry.finish ~= nil then
					assert(def.paintable, `{entry.itemId} takes no paint`)
				end
				if entry.color ~= nil then
					assert(BuildCatalog.colorById[entry.color], `unknown colour {entry.color}`)
				end
				if entry.finish ~= nil then
					assert(BuildCatalog.finishById[entry.finish], `unknown finish {entry.finish}`)
				end
				assert(BuildGrid.isTall(def, entry.tall, nil), `{entry.itemId} can't be {entry.tall} tall`)
			end
			for _, placement in starter() do
				expect(placement.gift).toBe(true)
			end
		end)

		it("leaves most of the 200 items for the player", function()
			-- Floors count toward the cap: 16 of these are floor tiles, which floors of
			-- any size (docs/36-BUILDING-REBUILD.md) make 3 pieces.
			expect(#BuildCatalog.starter <= 72).toBe(true)
			expect(SETTINGS.maxItems - #BuildCatalog.starter >= 128).toBe(true)
		end)

		it("keeps the front open under the Grand Entrance, and the way to the spawn", function()
			-- Guests walk in and out there, and the camera, 12 studs behind the
			-- owner over the sidewalk, looks in under the sign: at both booths, the
			-- seats and the screen behind them.
			local grid = gridFor(starter())
			for x = FRONT_OPEN_FROM, FRONT_OPEN_TO do
				assert(GuestPath.isOpen(grid, x, 0), `front cell {x} is blocked`)
			end
			expect(GuestPath.isOpen(grid, FRONT_OPEN_FROM - 1, 0)).toBe(false)
			expect(GuestPath.isOpen(grid, FRONT_OPEN_TO + 1, 0)).toBe(false)
			local spawn = cellOf(SPAWN_X, SPAWN_Z)
			for z = 0, spawn.z + 1 do
				for x = spawn.x - 2, spawn.x + 2 do
					assert(GuestPath.isOpen(grid, x, z), `cell {x},{z} by the spawn is blocked`)
				end
			end
		end)

		it("keeps both lines whole: all 24 spots", function()
			local layout = starter()
			local context = contextFor(layout)
			for _, itemId in { "ticket_booth", "snack_bar" } do
				local placement = find(layout, itemId)
				local spots = BuildGrid.lineSpots(
					PARAMS,
					CATALOG[itemId],
					placement,
					SETTINGS.lineSpots,
					SETTINGS.lineSpacing,
					SETTINGS.lineGap,
					SETTINGS.lineFold
				)
				expect(#spots).toBe(SETTINGS.lineSpots)
				expect(BuildGrid.lineRoom(PARAMS, context, spots, placement.placedId)).toBe(
					SETTINGS.lineSpots
				)
			end
		end)

		it("lets guests in and out at the open front (Build.doors)", function()
			local layout = starter()
			local grid = gridFor(layout)
			local ticket = lineOf(layout, "ticket_booth")
			local _, approaches = seatsOf(layout)
			local inX = frontDoor(grid, { ticket[1] }, ENTRANCE_X)
			local outX = frontDoor(grid, approaches, EXIT_X)
			assert(inX and outX, "no door")
			expect(inX >= FRONT_OPEN_FROM and inX <= FRONT_OPEN_TO).toBe(true)
			expect(outX >= FRONT_OPEN_FROM and outX <= FRONT_OPEN_TO).toBe(true)
		end)

		it(
			"walks guests from any open front cell to both lines, every seat and back out, in clear lines",
			function()
				-- Every cell, not only frontDoor's pick here: the ticket line's first
				-- spot (x = -14 studs) and every seat's approach spot sit on cell
				-- edges, so in the game the world-to-plot sum can put them on either
				-- side. This exact sum picks cell 27 to walk in and 35 to leave by;
				-- Studio measured 24 and 34.
				local layout = starter()
				local grid = gridFor(layout)
				local ticket = lineOf(layout, "ticket_booth")
				local snack = lineOf(layout, "snack_bar")
				local seats, approaches = seatsOf(layout)
				expect(#approaches).toBe(12)
				expect(walkIsClear(grid, ticket[1], snack[1])).toBe(true)
				for index, approach in approaches do
					assert(walkIsClear(grid, ticket[1], approach), `ticket to seat {index}`)
					assert(walkIsClear(grid, snack[1], approach), `snack bar to seat {index}`)
				end
				for x = FRONT_OPEN_FROM, FRONT_OPEN_TO do
					local door: Cell = { x = x, z = 0 }
					-- Every spot of both lines can be walked to (a guest joins at the end).
					local reach = GuestPath.reachable(grid, door)
					for index = 1, SETTINGS.lineSpots do
						assert(
							GuestPath.canReach(grid, reach, ticket[index]),
							`door {x}: ticket spot {index}`
						)
						assert(GuestPath.canReach(grid, reach, snack[index]), `door {x}: snack spot {index}`)
					end
					assert(walkIsClear(grid, door, ticket[1]), `door {x} to the ticket line`)
					for index, approach in approaches do
						assert(GuestPath.canReach(grid, reach, approach), `door {x}: seat {index}`)
						assert(walkIsClear(grid, seats[index], door), `seat {index} out by door {x}`)
					end
				end
			end
		)

		it("leaves room beside the seats for the next 12, every seat still reached", function()
			local layout = starter()
			local context = contextFor(layout)
			for _, z in { 20, 23, 26 } do
				local row: Placement =
					{ placedId = 100 + z, itemId = "seat_row", x = 18, z = z, rotation = 2 }
				local ok, reason = BuildGrid.check(PARAMS, CATALOG, context, row, nil)
				assert(ok, `a seat row at 18,{z}: {reason}`)
				BuildGrid.occupy(PARAMS, CATALOG, context.occupancy, row)
				table.insert(layout, row)
			end
			local grid = gridFor(layout)
			local _, approaches = seatsOf(layout)
			expect(#approaches).toBe(24) -- the first screen shows to 24
			local reach = GuestPath.reachable(grid, cellOf(0, -63))
			for index, approach in approaches do
				assert(GuestPath.canReach(grid, reach, approach), `seat {index}`)
			end
		end)

		it(
			"opens into the land beside the lobby: guests reach a second screen's seats built there",
			function()
				-- D-065, playtest round 2 finding 1: a screen is wider than a tile, so
				-- the second goes on two tiles side by side; on the tiles beside the
				-- lobby, or behind the cinema, its seats are reached through the
				-- lobby's side exits, with no wall to swap first.
				local rooms = {
					{ -- tiles (1,1) and (1,2), on the ticket booth's side
						tiles = { "1,1", "1,2" },
						screen = { x = 0, z = 6, rotation = 3 },
						seats = { { x = 3, z = 8 }, { x = 6, z = 8 }, { x = 9, z = 8 } },
						seatTurn = 1,
					},
					{ -- tiles (4,1) and (4,2), on the snack bar's side
						tiles = { "4,1", "4,2" },
						screen = { x = 63, z = 6, rotation = 1 },
						seats = { { x = 59, z = 8 }, { x = 56, z = 8 }, { x = 53, z = 8 } },
						seatTurn = 3,
					},
					{ -- tiles (2,3) and (3,3), behind the cinema: round by a side exit
						tiles = { "2,3", "3,3" },
						screen = { x = 22, z = 47, rotation = 0 },
						seats = { { x = 24, z = 43 }, { x = 24, z = 40 }, { x = 24, z = 37 } },
						seatTurn = 2,
					},
				}
				-- The same with window walls where the exits are.
				local function walled(): { Placement }
					local layout = starter()
					for _, placement in layout do
						if placement.itemId == "door_exit" then
							placement.itemId = "window_wall"
						end
					end
					return layout
				end
				for _, room in rooms do
					local owned = table.clone(START_TILES)
					for _, key in room.tiles do
						owned[key] = true
					end
					local function withRoom(layout: { Placement }): { Placement }
						local context: BuildGrid.Context = {
							owned = owned,
							occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
							reserved = reserved(),
						}
						local added: { Placement } = {
							{
								placedId = 200,
								itemId = "screen",
								x = room.screen.x,
								z = room.screen.z,
								rotation = room.screen.rotation,
							},
						}
						for index, seat in room.seats do
							table.insert(added, {
								placedId = 200 + index,
								itemId = "seat_row_8",
								x = seat.x,
								z = seat.z,
								rotation = room.seatTurn,
							})
						end
						for _, placement in added do
							local ok, reason = BuildGrid.check(PARAMS, CATALOG, context, placement, nil)
							assert(
								ok,
								`{room.tiles[1]}: {placement.itemId} at {placement.x},{placement.z}: {reason}`
							)
							BuildGrid.occupy(PARAMS, CATALOG, context.occupancy, placement)
							table.insert(layout, placement)
						end
						return layout
					end
					local function unreached(layout: { Placement }): number
						local grid = gridFor(layout)
						local door = frontDoor(grid, { lineOf(layout, "ticket_booth")[1] }, ENTRANCE_X)
						assert(door, "no way in")
						expect(door >= FRONT_OPEN_FROM and door <= FRONT_OPEN_TO).toBe(true)
						local reach = GuestPath.reachable(grid, { x = door, z = 0 })
						local _, approaches = seatsOf(layout)
						local missed = 0
						for _, approach in approaches do
							if not GuestPath.canReach(grid, reach, approach) then
								missed += 1
							end
						end
						return missed
					end
					local opened = withRoom(starter())
					local _, approaches = seatsOf(opened)
					expect(#approaches).toBe(36)
					expect(unreached(opened)).toBe(0)
					-- Behind window walls the new room's 24 seats are cut off.
					expect(unreached(withRoom(walled()))).toBe(24)
				end
			end
		)

		it("is worth $0: no piece sells for cash, though the same pieces bought would", function()
			local layout = starter()
			local bought = 0
			for _, placement in layout do
				expect(BuildGrid.sellRefund(CATALOG, layout, placement, SETTINGS.sellRefund)).toBe(0)
				local copy = table.clone(placement)
				copy.gift = nil
				bought += BuildGrid.sellRefund(CATALOG, layout, copy, SETTINGS.sellRefund)
			end
			expect(bought > 1000).toBe(true) -- the free cash the gift flag closes off
		end)

		it("keeps a gift a gift through a save, and junk never makes one", function()
			local saved = {
				{ placedId = 1, itemId = "plant", x = 20, z = 10, rotation = 0, gift = true },
				{ placedId = 2, itemId = "plant", x = 22, z = 10, rotation = 0, gift = "yes" },
				{ placedId = 3, itemId = "plant", x = 24, z = 10, rotation = 0, gift = false },
				{ placedId = 4, itemId = "plant", x = 26, z = 10, rotation = 0 },
			}
			local clean = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, reserved(), 200)
			expect(#clean).toBe(4)
			expect(clean[1].gift).toBe(true)
			expect(clean[2].gift).toBeNil()
			expect(clean[3].gift).toBeNil()
			expect(clean[4].gift).toBeNil()
		end)
	end)
end
