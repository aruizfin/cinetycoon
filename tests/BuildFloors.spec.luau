--!strict
-- Build rules on floors over and under the ground (BuildGrid with levels,
-- docs/16-FLOORS.md slice F1, D-037), and guests walking them (GuestPath).
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GuestPath = require("../src/shared/Logic/GuestPath")
local LandGrid = require("../src/shared/Logic/LandGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildJournal = require("../src/shared/Logic/BuildJournal")

type Placement = BuildGrid.Placement
type Context = BuildGrid.Context

local params = BuildGrid.paramsFor(4, 4, 32, 2) -- 64 x 64 cells, 16 to a land tile
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end
local TOOLS: BuildGrid.DragTools = BuildCatalog.tools

local function allLand(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for row = 1, 4 do
		for col = 1, 4 do
			owned[`{col},{row}`] = true
		end
	end
	return owned
end

-- Floor tiles bought: a list of { col, row, level }; floors up to `top`
-- (default 2) and down to `bottom` (default none).
local function upperOf(tiles: { { number } }, top: number?, bottom: number?): BuildGrid.Upper
	local land: { [string]: boolean } = {}
	for _, tile in tiles do
		land[BuildGrid.upperKey(tile[1], tile[2], tile[3])] = true
	end
	return { land = land, top = top or 2, bottom = bottom }
end

local function contextFor(layout: { Placement }, upper: BuildGrid.Upper?, level: number?): Context
	return {
		owned = allLand(),
		occupancy = BuildGrid.occupancy(params, catalog, layout),
		reserved = {},
		upper = upper,
		level = level,
	}
end

local nextId = 100
local function placed(itemId: string, x: number, z: number, rotation: number?, level: number?): Placement
	nextId += 1
	return { placedId = nextId, itemId = itemId, x = x, z = z, rotation = rotation or 0, level = level }
end

-- Stairs on the ground at x 4-6, z 20-27, climbing toward -Z: a guest steps
-- on at z 28 (land tile 1,2) and off upstairs at z 19 (tile 1,2 on level 1).
local function groundStairs(): Placement
	return placed("stairs", 4, 20, 0, nil)
end

-- What `check` says about `placement` in `layout`.
local function verdict(layout: { Placement }, upper: BuildGrid.Upper?, placement: Placement): string
	local ok, reason = BuildGrid.check(params, catalog, contextFor(layout, upper), placement, nil)
	return if ok then "ok" else reason or "?"
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("levels on the grid", function()
		it("keeps the ground's cell numbers and puts each level after the ones below", function()
			expect(BuildGrid.cellIndex(params, 3, 2)).toBe(2 * 64 + 3)
			expect(BuildGrid.cellIndex(params, 3, 2, 0)).toBe(2 * 64 + 3)
			expect(BuildGrid.cellIndex(params, 3, 2, 1)).toBe(64 * 64 + 2 * 64 + 3)
			expect(BuildGrid.levelOf(placed("seat", 0, 0))).toBe(0)
			expect(BuildGrid.levelOf(placed("seat", 0, 0, 0, 2))).toBe(2)
		end)

		it("refuses any level above the ground while floors are off", function()
			expect(verdict({}, nil, placed("seat", 10, 10, 0, 1))).toBe("Invalid")
			expect(verdict({}, upperOf({ { 1, 1, 1 } }, 0), placed("seat", 10, 10, 0, 1))).toBe("Invalid")
			expect(verdict({}, upperOf({}), placed("seat", 10, 10, 0, 3))).toBe("Invalid") -- past the top
			expect(verdict({}, upperOf({}), placed("seat", 10, 10, 0, -1))).toBe("Invalid") -- no basement yet
			expect(verdict({}, nil, placed("seat", 10, 10, 0, 0))).toBe("ok")
		end)

		it("builds upstairs only on floor tiles bought there", function()
			local upper = upperOf({ { 1, 1, 1 } })
			expect(verdict({}, upper, placed("seat", 10, 10, 0, 1))).toBe("ok") -- tile 1,1
			expect(verdict({}, upper, placed("seat", 20, 10, 0, 1))).toBe("NeedsFloor") -- tile 2,1
			expect(verdict({}, upper, placed("seat", 15, 10, 0, 1))).toBe("NeedsFloor") -- across into 2,1
			expect(verdict({}, upper, placed("seat", 10, 10, 0, 2))).toBe("NeedsFloor") -- nothing on level 2
			expect(verdict({}, upper, placed("carpet", 10, 10, 0, 1))).toBe("ok")
		end)

		it("keeps the counters on the ground", function()
			local upper = upperOf({ { 1, 1, 1 }, { 2, 1, 1 }, { 1, 2, 1 }, { 2, 2, 1 } })
			expect(verdict({}, upper, placed("ticket_booth", 10, 10, 0, 1))).toBe("GroundOnly")
			expect(verdict({}, upper, placed("snack_bar", 10, 10, 0, 1))).toBe("GroundOnly")
			expect(verdict({}, upper, placed("screen", 2, 2, 0, 1))).toBe("ok")
		end)

		it("lets items stand over each other on different levels", function()
			local upper = upperOf({ { 1, 1, 1 } })
			local below = placed("seat_row", 6, 6)
			expect(verdict({ below }, upper, placed("seat_row", 6, 6, 0, 1))).toBe("ok")
			expect(verdict({ below }, upper, placed("seat_row", 6, 6, 0, 0))).toBe("Overlap")
		end)

		it("keeps a level's things in its own cells of the occupancy maps", function()
			local seat = placed("seat", 10, 10, 0, 1)
			local occupancy = BuildGrid.occupancy(params, catalog, { seat })
			expect(occupancy.items[BuildGrid.cellIndex(params, 10, 10, 1)]).toBe(seat.placedId)
			expect(occupancy.items[BuildGrid.cellIndex(params, 10, 10)]).toBeNil()
		end)
	end)

	describe("stairs", function()
		it("has the stairs in the Walls tab: 3 x 8 cells, $250, up to 8", function()
			local def = BuildCatalog.byId.stairs
			expect(def.category).toBe("Walls")
			expect(def.width).toBe(3)
			expect(def.depth).toBe(8)
			expect(def.price).toBe(250)
			expect(def.maxCount).toBe(8)
			expect(def.stairs).toBe(true)
			expect(BuildCatalog.settings.levelHeight).toBe(16)
			expect(BuildCatalog.settings.topLevel).toBe(3) -- Floor 4 (D-037)
			-- The basement is open: a pit is dug under every plot (slice F4).
			expect(BuildCatalog.settings.bottomLevel).toBe(-1)
			expect(BuildCatalog.settings.slabThickness).toBe(1) -- half the old 2 (D-049)
		end)

		it("steps on behind the back end and off past the front end, at every turn", function()
			local def = catalog.stairs
			for rotation = 0, 3 do
				local stairs = placed("stairs", 20, 20, rotation)
				local rect = BuildGrid.footprint(def, stairs)
				local low, high = BuildGrid.stairEnds(def, stairs)
				local lowRect, highRect = BuildGrid.landingRects(def, stairs)
				assert(lowRect and highRect, "stairs have landings")
				local function inRect(p: BuildGrid.Point, r: BuildGrid.Rect): boolean
					return p.x >= r.x0 and p.x < r.x1 and p.z >= r.z0 and p.z < r.z1
				end
				expect(inRect(low, rect)).toBe(false)
				expect(inRect(high, rect)).toBe(false)
				expect(inRect(low, lowRect)).toBe(true)
				expect(inRect(high, highRect)).toBe(true)
				-- Each landing is 3 x 2 and touches the stair's end.
				for _, r in { lowRect, highRect } do
					local w, d = r.x1 - r.x0, r.z1 - r.z0
					expect(w * d).toBe(6)
				end
				-- The two ends sit on the stair's middle line, 9 cells apart.
				expect(math.abs(low.x - high.x) + math.abs(low.z - high.z)).toBe(9)
			end
			-- At rotation 0 it climbs toward -Z (the street side).
			local low, high = BuildGrid.stairEnds(def, placed("stairs", 4, 20, 0))
			expect(low).toEqual({ x = 5, z = 28 })
			expect(high).toEqual({ x = 5, z = 19 })
		end)

		it("needs the floor above bought where it arrives", function()
			expect(verdict({}, upperOf({ { 1, 1, 1 } }), groundStairs())).toBe("NoFloorAbove") -- tile 1,2 up there
			expect(verdict({}, nil, groundStairs())).toBe("NoFloorAbove") -- floors off
			expect(verdict({}, upperOf({ { 1, 2, 1 } }), groundStairs())).toBe("ok")
			-- From Floor 2 up to Floor 3, but none from the top floor: there is
			-- nothing above it.
			local top = upperOf({ { 1, 2, 1 }, { 1, 2, 2 } })
			expect(verdict({}, top, placed("stairs", 4, 20, 0, 1))).toBe("ok")
			expect(verdict({}, top, placed("stairs", 4, 20, 0, 2))).toBe("NoFloorAbove")
			-- ...even with a stray floor tile past the top in the save.
			local stray = upperOf({ { 1, 2, 1 }, { 1, 2, 2 }, { 1, 2, 3 } })
			expect(verdict({}, stray, placed("stairs", 4, 20, 0, 2))).toBe("NoFloorAbove")
		end)

		it("keeps the floor above open over it: nothing is built in the stairwell", function()
			local upper = upperOf({ { 1, 2, 1 } })
			local layout = { groundStairs() }
			expect(verdict(layout, upper, placed("seat", 5, 22, 0, 1))).toBe("BlocksStairs")
			expect(verdict(layout, upper, placed("carpet", 4, 22, 0, 1))).toBe("BlocksStairs")
			expect(verdict(layout, upper, placed("seat", 8, 22, 0, 1))).toBe("ok") -- beside it
		end)

		it("keeps both landings clear, though floor tiles can go on them", function()
			local upper = upperOf({ { 1, 2, 1 } })
			local layout = { groundStairs() }
			expect(verdict(layout, upper, placed("seat", 5, 28))).toBe("BlocksStairs") -- bottom landing
			expect(verdict(layout, upper, placed("seat", 5, 18, 0, 1))).toBe("BlocksStairs") -- top landing
			expect(verdict(layout, upper, placed("carpet", 4, 28))).toBe("ok")
			expect(verdict(layout, upper, placed("carpet", 4, 18, 0, 1))).toBe("ok")
			-- A wall line drawn across the bottom landing skips it.
			local context = contextFor(layout, upper)
			local line = BuildGrid.lineOf(params, catalog, TOOLS, context, "wall", 0, 0, 28, 12, 28)
			for _, piece in line do
				local rect = BuildGrid.footprint(catalog[piece.itemId], piece)
				expect(rect.x1 <= 4 or rect.x0 >= 7).toBe(true)
			end
		end)

		it("can't go where its stairwell or landings are taken", function()
			local upper = upperOf({ { 1, 2, 1 } })
			expect(verdict({ placed("seat", 5, 24, 0, 1) }, upper, groundStairs())).toBe("BlocksStairs") -- over it
			expect(verdict({ placed("seat", 5, 18, 0, 1) }, upper, groundStairs())).toBe("BlocksStairs") -- top landing
			expect(verdict({ placed("seat", 5, 29) }, upper, groundStairs())).toBe("BlocksStairs") -- bottom landing
			expect(verdict({ placed("carpet", 4, 28) }, upper, groundStairs())).toBe("ok")
		end)

		it("can't stand in another stair's stairwell", function()
			local upper = upperOf({ { 1, 1, 1 }, { 1, 2, 1 }, { 1, 1, 2 }, { 1, 2, 2 } })
			local layout = { groundStairs() }
			expect(verdict(layout, upper, placed("stairs", 4, 20, 0, 1))).toBe("BlocksStairs")
			expect(verdict(layout, upper, placed("stairs", 8, 20, 0, 1))).toBe("ok")
		end)

		it("lists the stairs as guests walk them", function()
			local stairs = BuildGrid.stairsOf(catalog, { groundStairs(), placed("seat", 0, 0) })
			expect(stairs).toEqual({
				{ level = 0, low = { x = 5, z = 28 }, high = { x = 5, z = 19 }, length = 9 },
			})
		end)

		it("stops a counter's line before a landing", function()
			-- The line runs out to z 30 in the lane (x 4-5), then folds back up
			-- at x 6. Stairs turned to climb toward +X have their bottom landing
			-- on x 6-7, z 31-33: across the fold.
			local booth = placed("ticket_booth", 3, 40, 0)
			local stairsInLine = placed("stairs", 8, 31, 3)
			local upper = upperOf({ { 1, 2, 1 }, { 2, 2, 1 } })
			local context = contextFor({ booth, stairsInLine }, upper)
			local spots = BuildGrid.lineSpots(params, catalog.ticket_booth, booth, 24, 3.5, 2)
			local room = BuildGrid.lineRoom(params, context, spots, booth.placedId)
			local free = BuildGrid.lineRoom(params, contextFor({ booth }, upper), spots, booth.placedId)
			expect(room).toBe(7) -- the 8th spot, (6, 32), is on the landing
			expect(free > 7).toBe(true)
		end)
	end)

	describe("guests' grids per level", function()
		it("blocks what stands on that level, the stairwell, and every drop", function()
			local upper = upperOf({ { 1, 2, 1 }, { 2, 2, 1 } })
			local layout = { groundStairs(), placed("seat", 20, 20, 0, 1), placed("seat", 30, 30) }
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			local ground = BuildGrid.blockedForGuests(params, catalog, layout, occupancy)
			local up = BuildGrid.blockedForGuests(params, catalog, layout, occupancy, 1, upper)
			local function at(x: number, z: number): number
				return BuildGrid.cellIndex(params, x, z)
			end
			expect(ground[at(5, 24)]).toBe(true) -- the stairs themselves
			expect(ground[at(30, 30)]).toBe(true)
			expect(ground[at(20, 20)]).toBeNil() -- the seat upstairs is not in the way down here
			expect(ground[at(50, 50)]).toBeNil()
			expect(up[at(5, 24)]).toBe(true) -- the stairwell
			expect(up[at(20, 20)]).toBe(true)
			expect(up[at(30, 30)]).toBeNil() -- tile 2,2 is bought up there and the seat is downstairs
			expect(up[at(5, 19)]).toBeNil() -- the top landing
			expect(up[at(50, 50)]).toBe(true) -- no floor bought over tile 4,4: a drop
			expect(up[at(5, 5)]).toBe(true) -- nor over tile 1,1
		end)

		it("walks guests up the stairs to a seat on Floor 2, and nowhere without them", function()
			local upper = upperOf({ { 1, 2, 1 }, { 2, 2, 1 } })
			local seat = placed("seat", 24, 24, 0, 1)
			local function floorsFor(layout: { Placement }): GuestPath.Floors
				local occupancy = BuildGrid.occupancy(params, catalog, layout)
				local grids: { [number]: GuestPath.Grid } = {}
				for level = 0, 1 do
					grids[level] = {
						cols = params.cols,
						rows = params.rows,
						blocked = BuildGrid.blockedForGuests(
							params,
							catalog,
							layout,
							occupancy,
							level,
							upper
						),
					}
				end
				return GuestPath.floorsOf(grids, BuildGrid.stairsOf(catalog, layout))
			end
			local entrance: GuestPath.Spot = { level = 0, x = 32, z = 2 }
			local seatSpot: GuestPath.Spot = { level = 1, x = 24, z = 24 }

			local withStairs = floorsFor({ groundStairs(), seat })
			local reach = GuestPath.reachableOver(withStairs, entrance)
			expect(GuestPath.canReachOver(withStairs, reach, seatSpot)).toBe(true)
			local walk = GuestPath.cornersOver(withStairs, entrance, seatSpot)
			local climbs = 0
			for index = 2, #walk do
				if walk[index].level ~= walk[index - 1].level then
					climbs += 1
					expect(walk[index - 1]).toEqual({ level = 0, x = 5, z = 28 })
					expect(walk[index]).toEqual({ level = 1, x = 5, z = 19 })
				end
			end
			expect(climbs).toBe(1)

			local without = floorsFor({ seat })
			local noReach = GuestPath.reachableOver(without, entrance)
			expect(GuestPath.canReachOver(without, noReach, seatSpot)).toBe(false)
		end)
	end)

	describe("buying floor tiles (LandGrid)", function()
		local LAND: LandGrid.Params = {
			cols = 4,
			rows = 4,
			tileSize = 32,
			startTiles = {
				{ col = 2, row = 1 },
				{ col = 3, row = 1 },
				{ col = 2, row = 2 },
				{ col = 3, row = 2 },
			},
			baseCost = 500,
			costGrowth = 1.5,
		}
		local owned = LandGrid.owned(LAND, { "1,1" })

		it("round-trips a floor key, the same one BuildGrid reads", function()
			expect(LandGrid.floorKey(3, 2, 1)).toBe(BuildGrid.upperKey(3, 2, 1))
			local col, row, level = LandGrid.parseFloorKey("3,2,1")
			expect(col).toBe(3)
			expect(row).toBe(2)
			expect(level).toBe(1)
			expect((LandGrid.parseFloorKey("3,2"))).toBeNil()
			expect((LandGrid.parseFloorKey("3,2,1.5"))).toBeNil()
			expect((LandGrid.parseFloorKey("3,-2,1"))).toBeNil()
			expect((LandGrid.parseFloorKey("3,2,--1"))).toBeNil()
			-- The basement is level -1.
			local _, _, down = LandGrid.parseFloorKey("3,2,-1")
			expect(down).toBe(-1)
			expect(LandGrid.floorKey(3, 2, -1)).toBe("3,2,-1")
		end)

		it("sells Floor 2 over land you own, and Floor 3 over Floor 2", function()
			local floors = LandGrid.floorSet({ "2,1,1" })
			expect(LandGrid.canBuyFloor(LAND, owned, floors, 3, 1, 1, 2)).toBe(true)
			expect(LandGrid.canBuyFloor(LAND, owned, floors, 1, 1, 1, 2)).toBe(true) -- bought land counts
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 4, 4, 1, 2))).toBe("nothing under it")
			expect(LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 2, 2)).toBe(true)
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 3, 1, 2, 2))).toBe("nothing under it")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 1, 2))).toBe("owned")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 3, 2))).toBe("outside") -- past the top
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 0, 2))).toBe("outside")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 5, 1, 1, 2))).toBe("outside")
		end)

		it("prices each level: Floor 2, 3 and 4 going up, the basement on its own", function()
			local prices = BuildCatalog.settings.floorPrices
			expect(LandGrid.floorCost(prices, 1)).toBe(1000)
			expect(LandGrid.floorCost(prices, 2)).toBe(2000)
			expect(LandGrid.floorCost(prices, 3)).toBe(4000)
			expect(LandGrid.floorCost(prices, -1)).toBe(1500)
			expect(LandGrid.floorCost(prices, 0)).toBeNil()
			expect(LandGrid.floorCost(prices, 4)).toBeNil()
			expect(LandGrid.floorCost(prices, -2)).toBeNil()
		end)

		it("sells Floor 4 over Floor 3, only with floors up to it", function()
			local floors = LandGrid.floorSet({ "2,1,1", "2,1,2", "3,1,1" })
			expect(LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 3, 3)).toBe(true)
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 3, 1, 3, 3))).toBe("nothing under it")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 3, 2))).toBe("outside")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, floors, 2, 1, 4, 3))).toBe("outside")
		end)

		it("digs a basement tile under land you own, once the basement is open", function()
			local none = LandGrid.floorSet({})
			expect(LandGrid.canBuyFloor(LAND, owned, none, 2, 1, -1, 3, -1)).toBe(true) -- a start tile
			expect(LandGrid.canBuyFloor(LAND, owned, none, 1, 1, -1, 3, -1)).toBe(true) -- bought land
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, none, 4, 4, -1, 3, -1))).toBe(
				"nothing over it"
			)
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, none, 2, 1, -1, 3))).toBe("outside") -- closed
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, none, 2, 1, -1, 3, 0))).toBe("outside")
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, none, 2, 1, -2, 3, -1))).toBe("outside") -- one deep
			local dug = LandGrid.floorSet({ "2,1,-1" })
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, dug, 2, 1, -1, 3, -1))).toBe("owned")
			-- Floors above don't matter down here, nor the basement up there.
			expect(LandGrid.canBuyFloor(LAND, owned, dug, 2, 1, 1, 3, -1)).toBe(true)
			-- Deeper levels (not in the game) would hang under the one above.
			expect(LandGrid.canBuyFloor(LAND, owned, dug, 2, 1, -2, 3, -2)).toBe(true)
			expect(select(2, LandGrid.canBuyFloor(LAND, owned, dug, 3, 1, -2, 3, -2))).toBe("nothing over it")
		end)

		it("lists the levels nearest the ground first", function()
			expect(LandGrid.floorLevels(3, -1)).toEqual({ 1, 2, 3, -1 })
			expect(LandGrid.floorLevels(2)).toEqual({ 1, 2 })
			expect(LandGrid.floorLevels(0, -1)).toEqual({ -1 })
			expect(LandGrid.floorLevels(0)).toEqual({})
		end)

		it("tells how far a tile is built up and dug down", function()
			local floors = LandGrid.floorSet({ "2,1,1", "2,1,2", "2,1,-1", "3,1,2" })
			expect({ LandGrid.floorReach(floors, 2, 1, 3, -1) }).toEqual({ 2, -1 })
			expect({ LandGrid.floorReach(floors, 2, 1, 1, 0) }).toEqual({ 1, 0 }) -- capped by the range
			expect({ LandGrid.floorReach(floors, 3, 1, 3, -1) }).toEqual({ 0, 0 }) -- a stray tile with a gap under it
			expect({ LandGrid.floorReach(floors, 4, 4, 3, -1) }).toEqual({ 0, 0 })
		end)

		it("lists what can be bought on a level", function()
			local floors = LandGrid.floorSet({ "2,1,1", "3,2,-1" })
			expect(#LandGrid.buyableFloors(LAND, owned, floors, 1, 2)).toBe(4) -- 5 owned tiles, 1 bought
			expect(LandGrid.buyableFloors(LAND, owned, floors, 2, 2)).toEqual({ { col = 2, row = 1 } })
			expect(#LandGrid.buyableFloors(LAND, owned, floors, -1, 3, -1)).toBe(4) -- 5 owned tiles, 1 dug
			expect(#LandGrid.buyableFloors(LAND, owned, floors, -1, 3)).toBe(0) -- no bottom given: the basement is closed
		end)

		it("cleans a save: junk, repeats, past the top, and floors with nothing under them", function()
			local saved = { "2,2,2", "2,2,1", "2,2,1", "4,4,1", "x", 7, "3,1,3", "9,9,1", "3,1,1" }
			local clean = LandGrid.sanitizeFloors(LAND, saved, owned, 2)
			-- Level 2 over 2,2 stays: its Floor 2 tile comes later in the save.
			expect(clean).toEqual({ "2,2,1", "3,1,1", "2,2,2" })
		end)

		it("cleans a save's basement and Floor 4 tiles", function()
			local saved =
				{ "2,1,-1", "4,4,-1", "1,1,-1", "2,1,-2", "2,1,3", "2,1,1", "2,1,2", "2,1,0", "3,1,3" }
			-- Nearest the ground first; under land you own; one level deep.
			expect(LandGrid.sanitizeFloors(LAND, saved, owned, 3, -1)).toEqual({
				"2,1,1",
				"2,1,2",
				"2,1,3",
				"2,1,-1",
				"1,1,-1",
			})
			-- With the basement closed, its tiles go.
			expect(LandGrid.sanitizeFloors(LAND, saved, owned, 3)).toEqual({ "2,1,1", "2,1,2", "2,1,3" })
		end)
	end)

	describe("floor slabs", function()
		it("is one slab per bought tile without a stairwell", function()
			local upper = upperOf({ { 1, 1, 1 }, { 2, 1, 1 } })
			local rects = BuildGrid.slabRects(params, upper, BuildGrid.emptyOccupancy(), 1)
			expect(rects).toEqual({
				{ x0 = 0, z0 = 0, x1 = 16, z1 = 16 },
				{ x0 = 16, z0 = 0, x1 = 32, z1 = 16 },
			})
			expect(BuildGrid.slabRects(params, upper, BuildGrid.emptyOccupancy(), 2)).toEqual({})
		end)

		it("leaves the stairwell open and covers every other cell once", function()
			local upper = upperOf({ { 1, 2, 1 } })
			local stairs = groundStairs() -- x 4-6, z 20-27: the well on level 1
			local occupancy = BuildGrid.occupancy(params, catalog, { stairs })
			local rects = BuildGrid.slabRects(params, upper, occupancy, 1)
			expect(#rects <= 4).toBe(true)
			local covered: { [number]: number } = {}
			for _, r in rects do
				for z = r.z0, r.z1 - 1 do
					for x = r.x0, r.x1 - 1 do
						local index = BuildGrid.cellIndex(params, x, z)
						covered[index] = (covered[index] or 0) + 1
					end
				end
			end
			local count = 0
			for z = 16, 31 do
				for x = 0, 15 do
					local inWell = x >= 4 and x <= 6 and z >= 20 and z <= 27
					local times = covered[BuildGrid.cellIndex(params, x, z)]
					expect(times).toBe(if inWell then nil else 1)
					count += if inWell then 0 else 1
				end
			end
			expect(count).toBe(256 - 24)
			for index in covered do
				local x, z = index % 64, index // 64
				expect(x < 16 and z >= 16 and z < 32).toBe(true) -- nothing off the bought tile
			end
		end)
	end)

	describe("the basement and Floor 4 (D-037)", function()
		-- Floors up to Floor 4 (level 3) and the basement (level -1) open.
		local function deep(tiles: { { number } }): BuildGrid.Upper
			return upperOf(tiles, 3, -1)
		end
		-- Stairs in the basement at x 4-6, z 20-27, climbing toward -Z: a
		-- guest steps on at z 28 down there (tile 1,2 dug) and off at z 19 on
		-- the ground.
		local function basementStairs(): Placement
			return placed("stairs", 4, 20, 0, -1)
		end

		it("numbers basement cells apart from the ground's", function()
			local below = BuildGrid.cellIndex(params, 3, 2, -1)
			expect(below).toBe(-64 * 64 + 2 * 64 + 3)
			expect(below < BuildGrid.cellIndex(params, 0, 0)).toBe(true)
			local seat = placed("seat", 10, 10, 0, -1)
			local occupancy = BuildGrid.occupancy(params, catalog, { seat })
			expect(occupancy.items[BuildGrid.cellIndex(params, 10, 10, -1)]).toBe(seat.placedId)
			expect(occupancy.items[BuildGrid.cellIndex(params, 10, 10)]).toBeNil()
		end)

		it("builds in the basement only on tiles dug there, once it is open", function()
			local upper = deep({ { 1, 1, -1 } })
			expect(verdict({}, upper, placed("seat", 10, 10, 0, -1))).toBe("ok")
			expect(verdict({}, upper, placed("carpet", 10, 10, 0, -1))).toBe("ok")
			expect(verdict({}, upper, placed("seat", 20, 10, 0, -1))).toBe("NeedsFloor") -- tile 2,1 not dug
			expect(verdict({}, upper, placed("seat", 10, 10, 0, -2))).toBe("Invalid") -- one level deep
			expect(verdict({}, upperOf({ { 1, 1, -1 } }, 3), placed("seat", 10, 10, 0, -1))).toBe("Invalid")
			-- Under a seat on the ground is another level.
			expect(verdict({ placed("seat", 10, 10) }, upper, placed("seat", 10, 10, 0, -1))).toBe("ok")
		end)

		it("keeps the counters on the ground, not in the basement", function()
			local upper = deep({ { 1, 1, -1 }, { 2, 1, -1 }, { 1, 2, -1 }, { 2, 2, -1 } })
			expect(verdict({}, upper, placed("ticket_booth", 10, 10, 0, -1))).toBe("GroundOnly")
			expect(verdict({}, upper, placed("snack_bar", 10, 10, 0, -1))).toBe("GroundOnly")
			expect(verdict({}, upper, placed("screen", 2, 2, 0, -1))).toBe("ok")
		end)

		it("takes basement stairs up to the ground and opens the ground over them", function()
			local upper = deep({ { 1, 2, -1 } })
			expect(verdict({}, upper, basementStairs())).toBe("ok")
			local layout = { basementStairs() }
			expect(verdict(layout, upper, placed("seat", 5, 22))).toBe("BlocksStairs") -- the hole
			expect(verdict(layout, upper, placed("carpet", 4, 22))).toBe("BlocksStairs")
			expect(verdict(layout, upper, placed("seat", 5, 18))).toBe("BlocksStairs") -- the top landing
			expect(verdict(layout, upper, placed("seat", 5, 28, 0, -1))).toBe("BlocksStairs") -- the bottom one
			expect(verdict(layout, upper, placed("seat", 8, 22))).toBe("ok") -- beside it
			expect(verdict(layout, upper, placed("carpet", 4, 18))).toBe("ok") -- a carpet on a landing
		end)

		it("can't dig stairs under something on the ground", function()
			local upper = deep({ { 1, 2, -1 } })
			expect(verdict({ placed("seat", 5, 24) }, upper, basementStairs())).toBe("BlocksStairs")
			expect(verdict({ placed("carpet", 4, 24) }, upper, basementStairs())).toBe("BlocksStairs")
			expect(verdict({ placed("seat", 5, 18) }, upper, basementStairs())).toBe("BlocksStairs")
			-- Nor past the tiles dug: the bottom landing would be in the earth.
			expect(verdict({}, upper, placed("stairs", 4, 24, 0, -1))).toBe("NeedsFloor")
		end)

		it("keeps basement stairs off the ground's kept-clear cells and out of counter lines", function()
			local upper = deep({ { 1, 2, -1 }, { 1, 3, -1 } })
			local context = contextFor({}, upper)
			context.reserved[BuildGrid.cellIndex(params, 5, 22)] = true
			local ok, reason = BuildGrid.check(params, catalog, context, basementStairs(), nil)
			expect(ok).toBe(false)
			expect(reason).toBe("BlocksStairs")
			-- The ticket booth at (3, 40) keeps a lane at x 4-5, z 30-39.
			local booth = placed("ticket_booth", 3, 40, 0)
			local underLane = placed("stairs", 4, 30, 0, -1)
			expect(verdict({ booth }, upper, underLane)).toBe("BlocksStairs")
			expect(verdict({ underLane }, upper, booth)).toBe("BlocksLane")
		end)

		it("stops a counter's line at a hole in the ground", function()
			-- The line folds out to x 8 (spots 13-18, z 39 up to 30): basement
			-- stairs at x 8-10, z 30-37 open the ground under spot 14.
			local booth = placed("ticket_booth", 3, 40, 0)
			local upper = deep({ { 1, 2, -1 }, { 1, 3, -1 } })
			local spots = BuildGrid.lineSpots(params, catalog.ticket_booth, booth, 24, 3.5, 2)
			local holed = contextFor({ booth, placed("stairs", 8, 30, 0, -1) }, upper)
			expect(BuildGrid.lineRoom(params, holed, spots, booth.placedId)).toBe(13)
			expect(BuildGrid.lineRoom(params, contextFor({ booth }, upper), spots, booth.placedId) > 13).toBe(
				true
			)
		end)

		it("blocks the hole for guests on the ground, and the earth not dug in the basement", function()
			local upper = deep({ { 1, 2, -1 } })
			local layout = { basementStairs() }
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			local ground = BuildGrid.blockedForGuests(params, catalog, layout, occupancy, 0, upper)
			local down = BuildGrid.blockedForGuests(params, catalog, layout, occupancy, -1, upper)
			local function at(x: number, z: number): number
				return BuildGrid.cellIndex(params, x, z)
			end
			expect(ground[at(5, 24)]).toBe(true) -- the hole
			expect(ground[at(5, 19)]).toBeNil() -- the top landing
			expect(ground[at(30, 30)]).toBeNil()
			expect(down[at(5, 24)]).toBe(true) -- the stairs themselves
			expect(down[at(5, 28)]).toBeNil() -- the bottom landing
			expect(down[at(10, 20)]).toBeNil() -- dug
			expect(down[at(5, 5)]).toBe(true) -- tile 1,1 is not dug
			expect(down[at(30, 30)]).toBe(true)
		end)

		it("walks guests down to a basement seat and back up", function()
			local upper = deep({ { 1, 2, -1 } })
			local seat = placed("seat", 12, 24, 0, -1)
			local function floorsFor(layout: { Placement }): GuestPath.Floors
				local occupancy = BuildGrid.occupancy(params, catalog, layout)
				local grids: { [number]: GuestPath.Grid } = {}
				for level = -1, 0 do
					grids[level] = {
						cols = params.cols,
						rows = params.rows,
						blocked = BuildGrid.blockedForGuests(
							params,
							catalog,
							layout,
							occupancy,
							level,
							upper
						),
					}
				end
				return GuestPath.floorsOf(grids, BuildGrid.stairsOf(catalog, layout))
			end
			local entrance: GuestPath.Spot = { level = 0, x = 32, z = 2 }
			local seatSpot: GuestPath.Spot = { level = -1, x = 12, z = 27 }

			local withStairs = floorsFor({ basementStairs(), seat })
			local reach = GuestPath.reachableOver(withStairs, entrance)
			expect(GuestPath.canReachOver(withStairs, reach, seatSpot)).toBe(true)
			local walk = GuestPath.cornersOver(withStairs, entrance, seatSpot)
			local steps = 0
			for index = 2, #walk do
				if walk[index].level ~= walk[index - 1].level then
					steps += 1
					expect(walk[index - 1]).toEqual({ level = 0, x = 5, z = 19 })
					expect(walk[index]).toEqual({ level = -1, x = 5, z = 28 })
				end
			end
			expect(steps).toBe(1)
			-- And back up to the street.
			local back = GuestPath.cornersOver(withStairs, seatSpot, entrance)
			local up = 0
			for index = 2, #back do
				if back[index].level ~= back[index - 1].level then
					up += 1
					expect(back[index - 1]).toEqual({ level = -1, x = 5, z = 28 })
					expect(back[index]).toEqual({ level = 0, x = 5, z = 19 })
				end
			end
			expect(up).toBe(1)

			local without = floorsFor({ seat })
			local noReach = GuestPath.reachableOver(without, entrance)
			expect(GuestPath.canReachOver(without, noReach, seatSpot)).toBe(false)
		end)

		it("draws the basement's floor on the tiles dug", function()
			local upper = deep({ { 1, 1, -1 }, { 1, 1, 1 } })
			expect(BuildGrid.slabRects(params, upper, BuildGrid.emptyOccupancy(), -1)).toEqual({
				{ x0 = 0, z0 = 0, x1 = 16, z1 = 16 },
			})
			-- Basement stairs leave the basement's floor whole: their hole is in
			-- the ground.
			local dug = deep({ { 1, 2, -1 } })
			local occupancy = BuildGrid.occupancy(params, catalog, { basementStairs() })
			expect(BuildGrid.slabRects(params, dug, occupancy, -1)).toEqual({
				{ x0 = 0, z0 = 16, x1 = 16, z1 = 32 },
			})
		end)

		it("opens the ground tile over basement stairs into pieces round the hole", function()
			local occupancy = BuildGrid.occupancy(params, catalog, { basementStairs() }) -- x 4-6, z 20-27
			local opened = BuildGrid.groundPieces(params, occupancy)
			local keys = {}
			for key in opened do
				table.insert(keys, key)
			end
			expect(keys).toEqual({ "1,2" }) -- only the tile the stairs come up into
			local covered: { [number]: number } = {}
			for _, r in opened["1,2"] do
				for z = r.z0, r.z1 - 1 do
					for x = r.x0, r.x1 - 1 do
						local index = BuildGrid.cellIndex(params, x, z)
						covered[index] = (covered[index] or 0) + 1
					end
				end
			end
			local count = 0
			for z = 16, 31 do
				for x = 0, 15 do
					local inHole = x >= 4 and x <= 6 and z >= 20 and z <= 27
					expect(covered[BuildGrid.cellIndex(params, x, z)]).toBe(if inHole then nil else 1)
					count += if inHole then 0 else 1
				end
			end
			expect(count).toBe(256 - 24)
			expect(#opened["1,2"] <= 4).toBe(true)
		end)

		it("leaves the ground whole without basement stairs", function()
			expect(BuildGrid.groundPieces(params, BuildGrid.emptyOccupancy())).toEqual({})
			-- Stairs on the ground open Floor 2, not the ground.
			local occupancy = BuildGrid.occupancy(params, catalog, { groundStairs() })
			expect(BuildGrid.groundPieces(params, occupancy)).toEqual({})
		end)

		it("leaves earth under every tile not dug, in few blocks", function()
			local land: LandGrid.Params =
				{ cols = 4, rows = 4, tileSize = 32, startTiles = {}, baseCost = 0, costGrowth = 1 }
			expect(LandGrid.earthRects(land, {}, -1)).toEqual({ { col0 = 1, row0 = 1, col1 = 5, row1 = 5 } })
			-- Floors up don't take earth away.
			expect(LandGrid.earthRects(land, { ["2,2,1"] = true }, -1)).toEqual({
				{ col0 = 1, row0 = 1, col1 = 5, row1 = 5 },
			})
			-- Digging tile (2, 2) leaves four blocks round it.
			expect(LandGrid.earthRects(land, { ["2,2,-1"] = true }, -1)).toEqual({
				{ col0 = 1, row0 = 1, col1 = 5, row1 = 2 },
				{ col0 = 1, row0 = 2, col1 = 2, row1 = 3 },
				{ col0 = 3, row0 = 2, col1 = 5, row1 = 3 },
				{ col0 = 1, row0 = 3, col1 = 5, row1 = 5 },
			})
			-- A dug column: the earth either side grows down as one block each.
			expect(LandGrid.earthRects(land, { ["1,1,-1"] = true, ["1,2,-1"] = true }, -1)).toEqual({
				{ col0 = 2, row0 = 1, col1 = 5, row1 = 3 },
				{ col0 = 1, row0 = 3, col1 = 5, row1 = 5 },
			})
			local all: LandGrid.Floors = {}
			for row = 1, 4 do
				for col = 1, 4 do
					all[LandGrid.floorKey(col, row, -1)] = true
				end
			end
			expect(LandGrid.earthRects(land, all, -1)).toEqual({})
		end)

		it("covers every tile not dug exactly once with earth", function()
			local land: LandGrid.Params =
				{ cols = 4, rows = 4, tileSize = 32, startTiles = {}, baseCost = 0, costGrowth = 1 }
			local dug = { "1,1", "3,1", "2,2", "4,3", "1,4", "2,4" }
			local floors: LandGrid.Floors = {}
			for _, key in dug do
				floors[`{key},-1`] = true
			end
			local times: { [string]: number } = {}
			for _, r in LandGrid.earthRects(land, floors, -1) do
				for row = r.row0, r.row1 - 1 do
					for col = r.col0, r.col1 - 1 do
						local key = LandGrid.key(col, row)
						times[key] = (times[key] or 0) + 1
					end
				end
			end
			for row = 1, 4 do
				for col = 1, 4 do
					local key = LandGrid.key(col, row)
					expect(times[key]).toBe(if floors[`{key},-1`] then nil else 1)
				end
			end
		end)

		it("climbs to Floor 4 from Floor 3, and no higher", function()
			local upper = deep({ { 1, 2, 1 }, { 1, 2, 2 }, { 1, 2, 3 } })
			expect(verdict({}, upper, placed("stairs", 4, 20, 0, 2))).toBe("ok")
			expect(verdict({}, upper, placed("stairs", 4, 20, 0, 3))).toBe("NoFloorAbove")
			expect(verdict({}, upper, placed("seat", 10, 24, 0, 3))).toBe("ok")
			expect(verdict({}, upper, placed("seat", 10, 24, 0, 4))).toBe("Invalid")
		end)

		it("keeps a basement item's level through a save", function()
			local upper = deep({ { 1, 1, -1 } })
			local saved = {
				{ placedId = 1, itemId = "seat", x = 10, z = 10, rotation = 0, level = -1 },
				{ placedId = 2, itemId = "seat", x = 20, z = 10, rotation = 0, level = -1 }, -- not dug
			}
			local clean = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200, nil, upper)
			expect(#clean).toBe(1)
			expect(clean[1].level).toBe(-1)
			local closed = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200, nil, upperOf({}, 3))
			expect(#closed).toBe(0)
		end)
	end)

	describe("everything else keeps the level", function()
		it("cleans a save's levels: keeps them with floors on, drops them without or when broken", function()
			local upper = upperOf({ { 1, 1, 1 } })
			local saved = {
				{ placedId = 1, itemId = "seat", x = 10, z = 10, rotation = 0, level = 1 },
				{ placedId = 2, itemId = "seat", x = 12, z = 10, rotation = 0, level = 0 },
				{ placedId = 3, itemId = "seat", x = 14, z = 10, rotation = 0, level = 1.5 },
				{ placedId = 4, itemId = "seat", x = 14, z = 12, rotation = 0, level = "up" },
				{ placedId = 5, itemId = "seat", x = 10, z = 12, rotation = 0, level = 2 },
			}
			local clean = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200, nil, upper)
			expect(#clean).toBe(2)
			expect(clean[1].level).toBe(1)
			expect(clean[2].level).toBeNil() -- the ground is saved as no level
			local flat = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200, nil, nil)
			expect(#flat).toBe(1)
			expect(flat[1].placedId).toBe(2)
		end)

		it("lays drags on the level being built", function()
			local upper = upperOf({ { 1, 1, 1 } })
			local context = contextFor({ placed("wall", 4, 4, 0, 0) }, upper, 1)
			local line = BuildGrid.lineOf(params, catalog, TOOLS, context, "wall", 0, 0, 4, 11, 4)
			expect(#line > 0).toBe(true)
			local covered = 0
			for _, piece in line do
				expect(piece.level).toBe(1)
				covered += catalog[piece.itemId].width
			end
			expect(covered).toBe(12) -- the wall downstairs doesn't make a gap up here
			local area = BuildGrid.areaOf(params, catalog, TOOLS, context, "carpet", 0, 0, 3, 3)
			expect(#area > 0).toBe(true)
			for _, tile in area do
				expect(tile.level).toBe(1)
			end
			-- Past the floor bought up there, the tiles can't go.
			local far = BuildGrid.areaOf(params, catalog, TOOLS, context, "carpet", 20, 0, 23, 3)
			expect(#far).toBe(0)
		end)

		it("checks a batch upstairs against the floor bought there", function()
			local upper = upperOf({ { 1, 1, 1 } })
			local context = contextFor({}, upper, 1)
			local entries = BuildGrid.lineOf(params, catalog, TOOLS, context, "wall", 0, 10, 4, 21, 4)
			local fit = BuildGrid.fitMany(params, catalog, context, {}, entries, 16, 200, 10000)
			local reasons: { [string]: boolean } = {}
			for _, reason in fit.reasons do
				reasons[reason] = true
			end
			expect(#fit.ok > 0).toBe(true)
			expect(reasons.NeedsFloor).toBe(true) -- the part over tile 2,1
		end)

		it("turns and undoes an item where it stands", function()
			local seat = placed("sofa", 10, 10, 0, 1)
			expect(BuildGrid.rotatedInPlace(catalog.sofa, seat).level).toBe(1)
			local upper = upperOf({ { 1, 1, 1 } })
			local plan = BuildGrid.undoPlan(
				params,
				catalog,
				contextFor({}, upper),
				{},
				{ kind = "sell", before = { seat }, after = {}, paid = {}, cash = 50 },
				200
			)
			assert(plan, "the sale can be taken back")
			expect(plan.add[1].level).toBe(1)
			local _, added = BuildGrid.applyUndo({}, plan, 500)
			expect(added[1].level).toBe(1)
		end)

		it("remembers the level for UNDO", function()
			local copy = BuildJournal.copy(placed("seat", 10, 10, 0, 1))
			expect(copy.level).toBe(1)
			expect(BuildJournal.copy(placed("seat", 10, 10)).level).toBeNil()
		end)

		it("gives each level's walk grid only that level's doorways", function()
			local up = placed("doorway", 4, 4, 0, 1)
			local down = placed("doorway", 20, 4, 0, nil)
			local layout = { up, down }
			local upstairs = BuildGrid.walkways(catalog, layout, 1)
			expect(#upstairs).toBe(1)
			expect(upstairs[1]).toEqual(BuildGrid.walkwayRect(catalog.doorway, up))
			local ground = BuildGrid.walkways(catalog, layout, 0)
			expect(#ground).toBe(1)
			expect(ground[1]).toEqual(BuildGrid.walkwayRect(catalog.doorway, down))
			expect(#BuildGrid.walkways(catalog, layout)).toBe(2) -- every level
		end)

		it("swaps a wall upstairs for a doorway where it stands", function()
			local upper = upperOf({ { 1, 1, 1 } })
			local wall = placed("wall", 4, 4, 0, 1)
			local context = contextFor({ wall }, upper, 1)
			expect(BuildGrid.swapTargetAt(params, catalog, TOOLS, context, { wall }, "doorway", 5, 4)).toBe(
				wall
			)
			local ground = contextFor({ wall }, upper, 0)
			expect(BuildGrid.swapTargetAt(params, catalog, TOOLS, ground, { wall }, "doorway", 5, 4)).toBeNil()
		end)
	end)

	describe("walls reach the ceiling (slice F3)", function()
		it("marks the full-height walls, not the half wall, the rope or the stairs", function()
			local tall: { string } = {}
			for _, def in BuildCatalog.items do
				if def.toCeiling then
					table.insert(tall, def.id)
					expect(def.category).toBe("Walls")
					expect(def.height).toBe(10)
				end
			end
			expect(tall).toEqual({
				"wall",
				"wall_short",
				"wall_panel",
				"wall_film",
				"wall_poster",
				"doorway",
				"doorway_wide",
				"curtain_doorway",
				"door_exit",
				"door_sliding",
				"door_arch",
				"door_vip",
				"window_wall",
				"glass_wall",
				"window_slim",
				"pillar",
				"column_round",
			})
		end)

		it("is as tall as the room: up to a slab, or up to the ground over the basement", function()
			expect(BuildCatalog.roomHeight(0)).toBe(15) -- 16 a level less a 1-stud slab (D-049)
			expect(BuildCatalog.roomHeight(2)).toBe(15)
			expect(math.abs(BuildCatalog.roomHeight(-1) - 15.8) < 1e-9).toBe(true)
		end)

		it("sees a floor over any land tile the wall stands on", function()
			local upper = upperOf({ { 2, 1, 1 } }, 3, -1)
			-- Cells 14 to 17 are on tiles 1,1 and 2,1; Floor 2 is over 2,1 only.
			expect(BuildGrid.isUnderFloor(params, upper, catalog.wall, placed("wall", 14, 4))).toBe(true)
			expect(BuildGrid.isUnderFloor(params, upper, catalog.wall, placed("wall", 4, 4))).toBe(false)
			-- Turned along z on tile 2,1 under Floor 2.
			expect(BuildGrid.isUnderFloor(params, upper, catalog.wall, placed("wall", 20, 4, 1))).toBe(true)
			-- On Floor 2 nothing is over it yet.
			expect(BuildGrid.isUnderFloor(params, upper, catalog.wall, placed("wall", 20, 4, 0, 1))).toBe(
				false
			)
			-- The ground is always over the basement.
			expect(BuildGrid.isUnderFloor(params, upper, catalog.wall, placed("wall", 4, 4, 0, -1))).toBe(
				true
			)
			-- No floors at all.
			expect(BuildGrid.isUnderFloor(params, nil, catalog.wall, placed("wall", 14, 4))).toBe(false)
		end)

		it("has nothing over the top floor", function()
			local upper = upperOf({ { 1, 1, 1 }, { 1, 1, 2 } }, 2)
			expect(BuildGrid.isUnderFloor(params, upper, catalog.pillar, placed("pillar", 4, 4, 0, 1))).toBe(
				true
			)
			expect(BuildGrid.isUnderFloor(params, upper, catalog.pillar, placed("pillar", 4, 4, 0, 2))).toBe(
				false
			)
		end)
	end)
end
