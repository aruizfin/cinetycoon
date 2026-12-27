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
local GuestPath = require("../src/shared/Logic/GuestPath")
local FloorAreas = require("../src/shared/Logic/FloorAreas")
local ScreenRoom = require("../src/shared/Logic/ScreenRoom")
local SeatFacing = require("../src/shared/Logic/SeatFacing")
local Showtimes = require("../src/shared/Logic/Showtimes")
local ShowcaseCinema = require("../src/shared/ShowcaseCinema")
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
	GuestPath = GuestPath,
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

-- Where the ghost hops once `placed` landed (`layout` may not have it yet).
local function nextSpot(
	layout: { Placement },
	land: { [string]: boolean },
	itemId: string,
	placed: Placement
): Spot?
	local def = BuildCatalog.byId[itemId]
	local w, d = BuildGrid.size(def, placed.rotation)
	return StartAim.next({
		params = PARAMS,
		catalog = CATALOG,
		grid = contextOf(layout, land),
		layout = table.clone(layout),
		def = def,
		rotation = placed.rotation,
		aimX = placed.x + w // 2,
		aimZ = placed.z + d // 2,
		level = BuildGrid.levelOf(placed),
		screenSpot = screenSpot,
	}, { placedId = 0, itemId = itemId, x = placed.x, z = placed.z, rotation = placed.rotation })
end

-- How many seats guests can't walk to from the lobby, as Build counts them.
local function shutOff(layout: { Placement }): number
	local grid: GuestPath.Grid = {
		cols = PARAMS.cols,
		rows = PARAMS.rows,
		blocked = BuildGrid.blockedForGuests(
			PARAMS,
			CATALOG,
			layout,
			BuildGrid.occupancy(PARAMS, CATALOG, layout)
		),
	}
	local reach = GuestPath.reachable(grid, { x = 32, z = 10 })
	local count = 0
	for _, placed in layout do
		for _, seat in BuildGrid.seatSpots(PARAMS, BuildCatalog.byId[placed.itemId], placed) do
			local dx, dz = SeatFacing.direction(seat.rotation)
			local x, z = BuildGrid.cellAt(PARAMS, seat.x - dx * 2.5, seat.z - dz * 2.5)
			if not GuestPath.canReach(grid, reach, { x = x, z = z }) then
				count += 1
			end
		end
	end
	return count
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

	-- PLACE pressed with the ghost on `spot`, then again wherever it hops,
	-- `presses` times or until it stays: what stands there now.
	local function press(
		layout: { Placement },
		land: { [string]: boolean },
		itemId: string,
		start: Spot,
		presses: number
	): { Placement }
		local put_: { Placement } = {}
		local spot: Spot? = start
		for _ = 1, presses do
			if spot == nil then
				break
			end
			if not allowed(layout, land, itemId, spot) then
				error(`{itemId} hops onto something at {spot.x}, {spot.z}, turn {spot.rotation}`)
			end
			-- Half the time the plot on this screen has the new one already.
			local late = #put_ % 2 == 1
			local before = table.clone(layout)
			local placed = put(layout, itemId, spot)
			table.insert(put_, placed)
			spot = nextSpot(if late then before else layout, land, itemId, placed)
		end
		return put_
	end

	describe("StartAim: after PLACE, the next seat", function()
		it("goes beside the last one: a row is a few taps on PLACE", function()
			local layout = starter()
			-- Left of the starter's back row, as in the playtest.
			local first = pick(layout, owned(), "seat", 32, 24)
			assert(first)
			local seats = press(layout, owned(), "seat", first, 4)
			expect(#seats).toBe(4)
			for index = 2, 4 do
				expect(seats[index].z).toBe(seats[1].z)
			end
			local xs = {}
			for _, seat in seats do
				table.insert(xs, seat.x)
			end
			table.sort(xs)
			expect(xs[4] - xs[1] >= 6 and xs[4] - xs[1] <= 14).toBe(true)
		end)
		it("fills a screen's 24 seats from anywhere, all facing it, and guests still reach each", function()
			for _, itemId in { "seat", "seat_pair", "seat_row", "seat_stadium", "loveseat", "recliner" } do
				local def = BuildCatalog.byId[itemId]
				for aimX = 20, 44, 6 do
					for aimZ = 18, 30, 3 do
						local layout = starter()
						local spot = pick(layout, owned(), itemId, aimX, aimZ)
							or { x = 0, z = 0, rotation = 2 }
						if spot.x == 0 then
							spot.x, spot.z = BuildGrid.anchorAt(def, 2, aimX, aimZ)
						end
						local before = shutOff(layout)
						local more = press(layout, owned(), itemId, spot, 24)
						local seats = #(def.seats or {})
						if #more * seats ~= 12 or shutOff(layout) > before then
							error(`{itemId} from {aimX}, {aimZ}: {#more} placed, {shutOff(layout)} shut off`)
						end
						expect(audiences(layout)[3]).toBe(24)
					end
				end
			end
		end)
	end)

	describe("StartAim: after PLACE, other rooms", function()
		it("goes to the next screen with room once this one has its 24 seats", function()
			local land = owned({ "1,1", "1,2", "4,1", "4,2" })
			local layout = starter()
			local screen = put(layout, "screen", assert((pick(layout, land, "screen", 32, 20))))
			local first = assert((pick(layout, land, "seat_row", 32, 24)))
			expect(#press(layout, land, "seat_row", first, 24)).toBe(9)
			expect(audiences(layout)[3]).toBe(24)
			expect(audiences(layout)[screen.placedId]).toBe(24)
			expect(shutOff(layout)).toBe(0)
		end)
		it("fills each room of the showcase again, whichever way its screen faces", function()
			local land: { [string]: boolean } = {}
			for _, key in ShowcaseCinema.land do
				land[key] = true
			end
			for _, room in { { "loveseat", 6, 4 }, { "seat_row_6", 55, 4 }, { "sofa", 43, 50 } } do
				local itemId, x, z = room[1] :: string, room[2] :: number, room[3] :: number
				local layout: { Placement } = {}
				local start: Spot? = nil
				local gone = 0
				for _, entry in ShowcaseCinema.layout do
					if entry.itemId == itemId and entry.level == nil and math.abs(entry.x - x) <= 6 then
						gone += 1
						if entry.x == x and entry.z == z then
							start = { x = x, z = z, rotation = entry.rotation }
						end
					elseif entry.level == nil then
						put(layout, itemId, { x = entry.x, z = entry.z, rotation = entry.rotation })
						layout[#layout].itemId = entry.itemId
					end
				end
				assert(start)
				local before = shutOff(layout)
				local placed = press(layout, land, itemId, start, gone)
				expect(#placed).toBe(gone)
				expect(shutOff(layout)).toBe(before)
				for _, seat in placed do
					expect(seat.rotation).toBe(start.rotation)
				end
			end
		end)
		it("goes along the balcony too, on its own floor", function()
			local land: { [string]: boolean } = {}
			for _, key in ShowcaseCinema.land do
				land[key] = true
			end
			local floors: { [string]: boolean } = {}
			for _, key in ShowcaseCinema.floors do
				floors[key] = true
			end
			local upper: BuildGrid.Upper = {
				land = floors,
				top = SETTINGS.topLevel,
				bottom = SETTINGS.bottomLevel,
				laid = BuildGrid.laidCells(
					PARAMS,
					FloorAreas.clean(
						ShowcaseCinema.floorAreas,
						PARAMS,
						SETTINGS.topLevel,
						function(col, row, level)
							return floors[BuildGrid.upperKey(col, row, level)] == true
						end
					)
				),
			}
			local layout: { Placement } = {}
			for index, entry in ShowcaseCinema.layout do
				if not (entry.itemId == "seat_row_6" and entry.level == 1 and entry.z == 45) then
					local placement: Placement = table.clone(entry) :: any
					placement.placedId = index
					table.insert(layout, placement)
				end
			end
			local at: Placement = { placedId = 0, itemId = "seat", x = 13, z = 45, rotation = 2, level = 1 }
			local seen = {}
			for _ = 1, 6 do
				local grid = contextOf(layout, land)
				grid.upper = upper
				expect((BuildGrid.check(PARAMS, CATALOG, grid, at, nil))).toBe(true)
				seen[at.x] = true
				local new = table.clone(at)
				new.placedId = 1000 + at.x
				table.insert(layout, new)
				local spot = StartAim.next({
					params = PARAMS,
					catalog = CATALOG,
					grid = grid,
					layout = layout,
					def = BuildCatalog.byId.seat,
					rotation = 2,
					aimX = at.x + 1,
					aimZ = at.z + 1,
					level = 1,
					screenSpot = screenSpot,
				}, at)
				if spot == nil then
					break
				end
				expect(spot.z).toBe(45)
				at = { placedId = 0, itemId = "seat", x = spot.x, z = 45, rotation = 2, level = 1 }
			end
			local count = 0
			for _ in seen do
				count += 1
			end
			expect(count).toBe(6)
		end)
		it("keeps seats turned away by hand in their row", function()
			local layout = starter()
			local back = put(layout, "seat", { x = 20, z = 12, rotation = 0 })
			SeatAim.turnedByHand()
			local spot = nextSpot(layout, owned(), "seat", back)
			SeatAim.picked()
			assert(spot)
			expect(spot.z).toBe(12)
			expect(spot.rotation).toBe(0)
			expect(math.abs(spot.x - 20)).toBe(2)
		end)
		it("stays when nothing more fits, and for anything but seats", function()
			local layout = starter()
			for _ = 1, 2 do
				build(layout, owned(), "seat_row", 32, 24)
			end
			local last = build(layout, owned(), "seat_row", 32, 24)
			expect(nextSpot(layout, owned(), "seat_row", last)).toBe(nil)
			local plant = put(starter(), "giant_popcorn", { x = 31, z = 12, rotation = 0 })
			expect(nextSpot(starter(), owned(), "giant_popcorn", plant)).toBe(nil)
		end)
	end)

	describe("StartAim: statues", function()
		it("stands all nine in the lobby, one after the other, each with a walk round it", function()
			local layout = starter()
			local count = 0
			for _, def in BuildCatalog.items do
				if def.award and not def.photos then
					count += 1
					local statue = build(layout, owned(), def.id, 32, 24) -- looking at the seats
					expect(statue.z < 17).toBe(true)
				end
			end
			expect(count).toBe(9)
		end)
		it("finds the Star Wall a place in a new cinema's lobby (D-103)", function()
			local wall = build(starter(), owned(), "star_wall", 32, 24)
			expect(wall.z < 17).toBe(true)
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
