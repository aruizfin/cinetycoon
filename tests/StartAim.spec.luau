--!strict
-- Runs the REAL client/Controllers/StartAim.luau (with SeatAim) on cinemas
-- made from the catalog: where a ghost starts when you pick its card (round
-- 4 playtest, 2026-12-25, run 3). Every start passes BuildGrid.check, as the
-- server will ask it.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local CrowdReactions = require("../src/shared/Logic/CrowdReactions")
local ScreenRoom = require("../src/shared/Logic/ScreenRoom")
local SeatFacing = require("../src/shared/Logic/SeatFacing")
local Showtimes = require("../src/shared/Logic/Showtimes")
local StartSpot = require("../src/shared/Logic/StartSpot")

type Placement = BuildGrid.Placement
type Spot = { x: number, z: number, rotation: number }

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local SETTINGS = BuildCatalog.settings
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end

-- The controllers' own source, with `require` answering by module name.
local MODULES: { [string]: any } = {
	BuildCatalog = BuildCatalog,
	BuildGrid = BuildGrid,
	CrowdReactions = CrowdReactions,
	SeatFacing = SeatFacing,
	Showtimes = Showtimes,
	StartSpot = StartSpot,
}
local function folder(): any
	local fake: any = {}
	function fake.WaitForChild(_, name: string): any
		return if name == "Shared" or name == "Logic" then fake else name
	end
	return fake
end
local function loadController(name: string): any
	local services = { ReplicatedStorage = folder(), UserInputService = { KeyboardEnabled = true } }
	local module = luau.load(fs.readFile(`src/client/Controllers/{name}.luau`), {
		debugName = name,
		environment = {
			game = {
				GetService = function(_, service: string): any
					return services[service]
				end,
			},
			script = { Parent = folder() },
			require = function(wanted: string): any
				return assert(MODULES[wanted], `{name} asked for {wanted}`)
			end,
		},
	})()
	MODULES[name] = module
	return module
end
local SeatAim = loadController("SeatAim")
local StartAim = loadController("StartAim")

local function starter(): { Placement }
	return (BuildGrid.fromStarter(BuildCatalog.starter, 1))
end

-- The cells round the owner's spawn, kept clear (settings.clearMarkers).
local function reserved(): { [number]: boolean }
	local cells = {}
	local cx, cz = BuildGrid.cellAt(PARAMS, 0, -58)
	BuildGrid.reserveAround(PARAMS, cells, cx, cz, SETTINGS.keepClear)
	return cells
end

local function owned(extra: { string }?): { [string]: boolean }
	local tiles = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }
	for _, key in extra or {} do
		tiles[key] = true
	end
	return tiles
end

local function contextOf(layout: { Placement }, land: { [string]: boolean }): BuildGrid.Context
	return { owned = land, occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout), reserved = reserved() }
end

-- BuildLand.screenSpot, as it asks Logic/ScreenRoom.
local function screenSpot(
	grid: BuildGrid.Context,
	nearX: number,
	nearZ: number,
	accept: (spot: Spot) -> boolean
): Spot?
	return ScreenRoom.best({
		cols = PARAMS.cols,
		rows = PARAMS.rows,
		codes = BuildGrid.screenCells(PARAMS, CATALOG, grid, ScreenRoom.ROOM_DEPTH),
		width = CATALOG.screen.width,
		depth = CATALOG.screen.depth,
		nearX = nearX,
		nearZ = nearZ,
	}, accept)
end

-- Picking `itemId`'s card while looking at (aimX, aimZ).
local function pick(
	layout: { Placement },
	land: { [string]: boolean },
	itemId: string,
	aimX: number,
	aimZ: number
): (Spot?, boolean)
	SeatAim.picked()
	return StartAim.find({
		params = PARAMS,
		catalog = CATALOG,
		grid = contextOf(layout, land),
		layout = table.clone(layout), -- a new table each time, as build mode reads the plot
		def = BuildCatalog.byId[itemId],
		rotation = SeatAim.defaultRotation(itemId),
		aimX = aimX,
		aimZ = aimZ,
		level = 0,
		screenSpot = screenSpot,
	})
end

local function put(layout: { Placement }, itemId: string, spot: Spot): Placement
	local placement: Placement =
		{ placedId = #layout + 1, itemId = itemId, x = spot.x, z = spot.z, rotation = spot.rotation }
	table.insert(layout, placement)
	return placement
end

local function allowed(
	layout: { Placement },
	land: { [string]: boolean },
	itemId: string,
	spot: Spot
): boolean
	local placement: Placement =
		{ placedId = 0, itemId = itemId, x = spot.x, z = spot.z, rotation = spot.rotation }
	return (BuildGrid.check(PARAMS, CATALOG, contextOf(layout, land), placement, nil))
end

-- How many seats each screen (by placedId) shows its film to, all of them
-- seeing it.
local function audiences(layout: { Placement }): { [number]: number }
	local seats: { Showtimes.SeatSpot } = {}
	local screens: { Showtimes.ScreenSpot } = {}
	local counts: { [number]: number } = {}
	for _, placed in layout do
		local def = BuildCatalog.byId[placed.itemId]
		local dx, dz = SeatFacing.direction(placed.rotation)
		if def.audience then
			local x, z = BuildGrid.centreStuds(PARAMS, def, placed)
			table.insert(
				screens,
				{ id = placed.placedId, x = x, z = z, dx = dx, dz = dz, room = def.audience, level = 0 }
			)
			counts[placed.placedId] = 0
		elseif def.seats then
			for index, seat in BuildGrid.seatSpots(PARAMS, def, placed) do
				table.insert(
					seats,
					{ id = `{placed.placedId}:{index}`, x = seat.x, z = seat.z, dx = dx, dz = dz, level = 0 }
				)
			end
		end
	end
	local assigned, sees = Showtimes.assignScreens(seats, screens)
	for id, screen in assigned do
		if sees[id] then
			counts[screen] += 1
		end
	end
	return counts
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Places `itemId` where its ghost starts, looking at (aimX, aimZ).
	local function build(
		layout: { Placement },
		land: { [string]: boolean },
		itemId: string,
		aimX: number,
		aimZ: number
	): Placement
		local spot = pick(layout, land, itemId, aimX, aimZ)
		if spot == nil then
			local def = BuildCatalog.byId[itemId]
			local turn = SeatAim.turn(PARAMS, layout, def, SeatAim.defaultRotation(itemId), aimX, aimZ, 0)
			local x, z = BuildGrid.anchorAt(def, turn, aimX, aimZ)
			spot = { x = x, z = z, rotation = turn }
		end
		assert(spot)
		if not allowed(layout, land, itemId, spot) then
			error(`{itemId} starts blocked at {spot.x}, {spot.z}, turn {spot.rotation}`)
		end
		return put(layout, itemId, spot)
	end

	describe("StartAim: seats", function()
		it("fills the starter's room from wherever you look, every row green and facing", function()
			for aimX = 18, 46, 4 do
				for aimZ = 2, 30, 4 do
					local layout = starter()
					for _ = 1, 3 do
						local row = build(layout, owned(), "seat_row", aimX, aimZ)
						expect(row.rotation).toBe(2)
						expect(row.z >= 17).toBe(true) -- by the seats, not in the lobby
					end
					expect(audiences(layout)[3]).toBe(24)
				end
			end
		end)
		it("starts in the new room when the first is full (run 3: it started in the full one)", function()
			local land = owned({ "1,1", "1,2", "4,1", "4,2" })
			local layout = starter()
			for _ = 1, 3 do
				build(layout, land, "seat_row", 32, 24)
			end
			local screen = build(layout, land, "screen", 32, 20)
			expect(audiences(layout)[screen.placedId]).toBe(0)
			for row = 1, 3 do
				local placed = build(layout, land, "seat_row_8", 32, 24) -- looking at the first room
				expect(placed.rotation).toBe((screen.rotation + 2) % 4)
				expect(audiences(layout)[screen.placedId]).toBe(8 * row)
			end
			expect(audiences(layout)[3]).toBe(24)
		end)
		it("leaves the ghost where you look when that is a free place in that room", function()
			expect(pick(starter(), owned(), "seat", 22, 24)).toBe(nil)
			expect(pick(starter(), owned(), "seat", 32, 21) ~= nil).toBe(true) -- on a row
		end)
		it("goes on the nearest free spot when every room is full", function()
			local layout = starter()
			for _ = 1, 3 do
				build(layout, owned(), "seat_row", 32, 24)
			end
			local spot = pick(layout, owned(), "seat", 32, 21)
			assert(spot)
			expect(allowed(layout, owned(), "seat", spot)).toBe(true)
		end)
	end)

	describe("StartAim: statues", function()
		it("stands all nine in the lobby, one after the other, each with a walk round it", function()
			local layout = starter()
			local count = 0
			for _, def in BuildCatalog.items do
				if def.award then
					count += 1
					local statue = build(layout, owned(), def.id, 32, 24) -- looking at the seats
					expect(statue.z < 17).toBe(true)
				end
			end
			expect(count).toBe(9)
		end)
	end)

	describe("StartAim: the rest", function()
		it("puts decor on the free spot nearest to where you look", function()
			local layout = starter()
			local spot = pick(layout, owned(), "giant_popcorn", 32, 21)
			assert(spot)
			expect(allowed(layout, owned(), "giant_popcorn", spot)).toBe(true)
			expect(math.abs(spot.x - 31) <= 6 and math.abs(spot.z - 20) <= 6).toBe(true)
			expect(pick(layout, owned(), "giant_popcorn", 32, 12)).toBe(nil) -- free there
		end)
		it("leaves walls, floors and counters where you look", function()
			for _, itemId in { "wall", "doorway", "carpet_big", "rope_barrier", "ticket_retro" } do
				expect(pick(starter(), owned(), itemId, 32, 21)).toBe(nil)
			end
		end)
		it("says when no land has room for a screen, and finds it once it does", function()
			local spot, noRoom = pick(starter(), owned(), "screen", 32, 20)
			expect(spot).toBe(nil)
			expect(noRoom).toBe(true)
			local land = owned({ "1,1", "1,2" })
			local found, none = pick(starter(), land, "screen", 32, 20)
			assert(found)
			expect(none).toBe(false)
			expect(allowed(starter(), land, "screen", found)).toBe(true)
		end)
	end)
end
