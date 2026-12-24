--!strict
-- Where a second screen fits (D-065, docs/31-SECOND-SCREEN.md): a screen is
-- 20 squares wide and a land tile 16, so it needs two tiles side by side,
-- with room in front for its seats. BuildGrid.screenCells says what each
-- square holds; ScreenRoom finds the spots, best first.
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local ScreenRoom = require("../src/shared/Logic/ScreenRoom")

type Placement = BuildGrid.Placement

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local START_TILES = { "2,1", "3,1", "2,2", "3,2" }
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end
local SCREEN = CATALOG.screen

local function ownedOf(extra: { string }?): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for _, key in START_TILES do
		owned[key] = true
	end
	for _, key in extra or {} do
		owned[key] = true
	end
	return owned
end

local function everyTile(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for row = 1, 4 do
		for col = 1, 4 do
			owned[`{col},{row}`] = true
		end
	end
	return owned
end

local function contextOf(layout: { Placement }, owned: { [string]: boolean }): BuildGrid.Context
	return {
		owned = owned,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
		reserved = {},
	}
end

local function requestOf(context: BuildGrid.Context, nearX: number?, nearZ: number?): ScreenRoom.Request
	return {
		cols = PARAMS.cols,
		rows = PARAMS.rows,
		codes = BuildGrid.screenCells(PARAMS, CATALOG, context, ScreenRoom.ROOM_DEPTH),
		width = SCREEN.width,
		depth = SCREEN.depth,
		nearX = nearX,
		nearZ = nearZ,
	}
end

local function starter(): { Placement }
	return (BuildGrid.fromStarter(BuildCatalog.starter, 1))
end

-- The full build rules for a screen at `spot`.
local function checks(context: BuildGrid.Context, spot: ScreenRoom.Spot): boolean
	local placement: Placement =
		{ placedId = 999, itemId = "screen", x = spot.x, z = spot.z, rotation = spot.rotation }
	return (BuildGrid.check(PARAMS, CATALOG, context, placement, nil))
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("BuildGrid.screenCells", function()
		it("marks land you don't own, items, seats and the squares beside a doorway's opening", function()
			local layout: { Placement } = {
				{ placedId = 1, itemId = "plant", x = 20, z = 20, rotation = 0 },
				{ placedId = 2, itemId = "seat_row", x = 30, z = 20, rotation = 2 },
				{ placedId = 3, itemId = "doorway", x = 16, z = 4, rotation = 3 },
				{ placedId = 4, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
			}
			local codes =
				BuildGrid.screenCells(PARAMS, CATALOG, contextOf(layout, ownedOf()), ScreenRoom.ROOM_DEPTH)
			local function at(x: number, z: number): number?
				return codes[BuildGrid.cellIndex(PARAMS, x, z)]
			end
			expect(at(0, 0)).toBe(ScreenRoom.OFF) -- tile (1,1) isn't yours
			expect(at(20, 20)).toBe(ScreenRoom.TAKEN) -- the plant
			expect(at(30, 20)).toBe(ScreenRoom.ROOM) -- seats are room for seats
			expect(at(24, 10)).toBe(ScreenRoom.TAKEN) -- the ticket line's lane
			expect(at(16, 5)).toBe(ScreenRoom.TAKEN) -- the doorway itself
			expect(at(17, 5)).toBe(ScreenRoom.ROOM) -- in front of its opening
			expect(at(17, 6)).toBe(ScreenRoom.ROOM)
			expect(at(17, 4)).toBeNil() -- beside its post: free
			expect(at(15, 5)).toBe(ScreenRoom.OFF) -- outside it, not yours
			expect(at(40, 40)).toBe(ScreenRoom.OFF)
			expect(at(40, 20)).toBeNil() -- empty land of yours
		end)
	end)

	describe("ScreenRoom", function()
		it("finds no room for a second screen in the starter cinema alone", function()
			-- Playtest round 2, finding 1: the start tiles are full, and every
			-- tile beside them is narrower than a screen.
			local context = contextOf(starter(), ownedOf())
			expect(ScreenRoom.fits(requestOf(context))).toBe(false)
			expect(ScreenRoom.best(requestOf(context))).toBeNil()
		end)

		it("needs two tiles side by side: one tile beside the starter is not enough", function()
			for _, tile in { "1,1", "1,2", "4,1", "4,2", "2,3", "3,3" } do
				local context = contextOf(starter(), ownedOf({ tile }))
				assert(not ScreenRoom.fits(requestOf(context)), `tile {tile} alone`)
			end
		end)

		it("finds room on each pair of tiles beside the starter, and the build rules agree", function()
			for _, pair in { { "1,1", "1,2" }, { "4,1", "4,2" }, { "2,3", "3,3" }, { "1,3", "2,3" } } do
				local context = contextOf(starter(), ownedOf(pair))
				local spot = ScreenRoom.best(requestOf(context))
				assert(spot, `no spot on {pair[1]} + {pair[2]}`)
				assert(checks(context, spot), `{pair[1]} + {pair[2]}: the build rules refuse it`)
			end
		end)

		it("puts the screen with its back to the plot's edge, facing into its room", function()
			-- Tiles (1,1) and (1,2): cells 0 to 15 across, 0 to 31 deep.
			local context = contextOf(starter(), ownedOf({ "1,1", "1,2" }))
			local spot = ScreenRoom.best(requestOf(context, 8, 16))
			assert(spot, "no spot")
			expect(spot.rotation).toBe(3) -- faces +X, into the tiles
			expect(spot.x).toBe(0)
			expect(spot.z).toBe(6) -- its middle (row 16) nearest to where you look
			-- On the other side: faces -X, its back at the plot's edge.
			local right = contextOf(starter(), ownedOf({ "4,1", "4,2" }))
			local other = ScreenRoom.best(requestOf(right, 56, 16))
			assert(other, "no spot on the right")
			expect(other.rotation).toBe(1)
			expect(other.x).toBe(63)
			-- Behind the starter: backed by land you don't own (row 4), facing
			-- the street.
			local back = contextOf(starter(), ownedOf({ "2,3", "3,3" }))
			local behind = ScreenRoom.best(requestOf(back, 32, 40))
			assert(behind, "no spot behind")
			expect(behind.rotation).toBe(0)
			expect(behind.z).toBe(47)
		end)

		it("keeps room in front for seats: seats there count, anything else blocks", function()
			local owned = ownedOf({ "1,1", "1,2" })
			-- A plant in every place a screen's room could go on those tiles.
			local blocked: { Placement } = starter()
			table.insert(blocked, { placedId = 500, itemId = "plant", x = 7, z = 15, rotation = 0 })
			expect(ScreenRoom.fits(requestOf(contextOf(blocked, owned)))).toBe(false)
			-- Seats there instead: still room (they are its audience).
			local seated: { Placement } = starter()
			for index, z in { 9, 12, 15, 18, 21 } do
				table.insert(
					seated,
					{ placedId = 600 + index, itemId = "seat_row", x = 4, z = z, rotation = 3 }
				)
			end
			expect(ScreenRoom.fits(requestOf(contextOf(seated, owned)))).toBe(true)
		end)

		it("never puts a screen across a doorway's way through", function()
			-- A wall down the middle of an empty plot with a doorway in it: no
			-- spot takes the squares in front of or behind its opening.
			local layout: { Placement } = {
				{ placedId = 1, itemId = "doorway", x = 30, z = 30, rotation = 0 },
			}
			local context = contextOf(layout, everyTile())
			local request = requestOf(context, 32, 30)
			local codes = request.codes
			local spot = ScreenRoom.best(request)
			assert(spot, "no spot")
			local w, d = BuildGrid.size(SCREEN, spot.rotation)
			for z = spot.z, spot.z + d - 1 do
				for x = spot.x, spot.x + w - 1 do
					expect(codes[BuildGrid.cellIndex(PARAMS, x, z)]).toBeNil()
				end
			end
			for _, cell in { { 31, 29 }, { 32, 29 }, { 31, 31 }, { 32, 31 } } do
				expect(codes[BuildGrid.cellIndex(PARAMS, cell[1], cell[2])]).toBe(ScreenRoom.ROOM)
			end
		end)

		it("prefers a back against the edge or a wall to one in the open", function()
			-- An empty plot, all yours: the best spot backs onto the plot's edge
			-- even when you look at its middle.
			local context = contextOf({}, everyTile())
			local spot = ScreenRoom.best(requestOf(context, 32, 32))
			assert(spot, "no spot")
			local w, d = BuildGrid.size(SCREEN, spot.rotation)
			local atEdge = spot.x == 0
				or spot.z == 0
				or spot.x + w == PARAMS.cols
				or spot.z + d == PARAMS.rows
			expect(atEdge).toBe(true)
		end)

		it("offers the next best spot when the build rules refuse one", function()
			local context = contextOf(starter(), ownedOf({ "1,1", "1,2" }))
			local request = requestOf(context, 8, 16)
			local first = ScreenRoom.best(request)
			assert(first, "no spot")
			local refused = 0
			local next = ScreenRoom.best(request, function(spot: ScreenRoom.Spot): boolean
				if spot.x == first.x and spot.z == first.z and spot.rotation == first.rotation then
					refused += 1
					return false
				end
				return true
			end)
			assert(next, "no next spot")
			expect(refused).toBe(1)
			expect(next.x == first.x and next.z == first.z and next.rotation == first.rotation).toBe(false)
			-- Refusing every spot gives up.
			expect(ScreenRoom.best(request, function(_spot: ScreenRoom.Spot): boolean
				return false
			end)).toBeNil()
		end)
	end)
end
