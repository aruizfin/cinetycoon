--!strict
-- The showcase cinema (src/shared/ShowcaseCinema.luau): every item fits the
-- rules the server checks when it loads a layout (BuildGrid.sanitize), and
-- guests can walk to every seat, both lines and the exit, the same way
-- Build's reach check works them out.
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GuestPath = require("../src/shared/Logic/GuestPath")
local BuildCatalog = require("../src/shared/BuildCatalog")
local ShowcaseCinema = require("../src/shared/ShowcaseCinema")

local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local SETTINGS = BuildCatalog.settings
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end

-- The plot's markers in plot-local studs (Systems/Greybox.buildPlot: owner
-- spawn at the front middle, guests in at x = -30 and out at x = 30, on your
-- right and left as you face the cinema from the street).
local MARKERS = {
	OwnerSpawn = { x = 0, z = -58 },
	GuestEntrance = { x = -30, z = -20 },
	GuestExit = { x = 30, z = -20 },
}
local SEAT_APPROACH_STUDS = 2.5 -- Build.SEAT_APPROACH_STUDS
-- Where each quarter turn faces (an item's front, and a seated guest's eyes).
local FACING = {
	[0] = { x = 0, z = -1 },
	[1] = { x = -1, z = 0 },
	[2] = { x = 0, z = 1 },
	[3] = { x = 1, z = 0 },
}

local function owned(): { [string]: boolean }
	local keys: { [string]: boolean } = {}
	for _, key in ShowcaseCinema.land do
		keys[key] = true
	end
	return keys
end

local function reserved(): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	for _, name in SETTINGS.clearMarkers do
		local spot = (MARKERS :: any)[name]
		local x, z = BuildGrid.cellAt(PARAMS, spot.x, spot.z)
		BuildGrid.reserveAround(PARAMS, cells, x, z, SETTINGS.keepClear)
	end
	return cells
end

local function loaded(): { BuildGrid.Placement }
	local layout =
		BuildGrid.sanitize(PARAMS, CATALOG, ShowcaseCinema.layout, owned(), reserved(), SETTINGS.maxItems)
	return layout
end

-- What guests can't get to: "seat x,z", "line ticket_booth", "exit".
local function unreachable(layout: { BuildGrid.Placement }): { string }
	local occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout)
	local doors: { GuestPath.Door } = {}
	for _, rect in BuildGrid.walkways(CATALOG, layout) do
		table.insert(doors, { x0 = rect.x0, z0 = rect.z0, x1 = rect.x1, z1 = rect.z1 })
	end
	local grid: GuestPath.Grid = {
		cols = PARAMS.cols,
		rows = PARAMS.rows,
		blocked = BuildGrid.blockedForGuests(PARAMS, CATALOG, layout, occupancy),
		doors = doors,
	}
	local function cell(x: number, z: number): GuestPath.Cell
		local cx, cz = BuildGrid.cellAt(PARAMS, x, z)
		return { x = cx, z = cz }
	end
	local reach = GuestPath.reachable(grid, cell(MARKERS.GuestEntrance.x, MARKERS.GuestEntrance.z))
	local missing: { string } = {}
	if not GuestPath.canReach(grid, reach, cell(MARKERS.GuestExit.x, MARKERS.GuestExit.z)) then
		table.insert(missing, "exit")
	end
	for _, placement in layout do
		local item = CATALOG[placement.itemId]
		if item.lane then
			local spots = BuildGrid.lineSpots(
				PARAMS,
				item,
				placement,
				SETTINGS.lineSpots,
				SETTINGS.lineSpacing,
				SETTINGS.lineGap
			)
			if spots[1] == nil or not GuestPath.canReach(grid, reach, cell(spots[1].x, spots[1].z)) then
				table.insert(missing, `line {placement.itemId}`)
			end
		end
		for _, seat in BuildGrid.seatSpots(PARAMS, item, placement) do
			local facing = FACING[seat.rotation]
			local x = seat.x - facing.x * SEAT_APPROACH_STUDS
			local z = seat.z - facing.z * SEAT_APPROACH_STUDS
			if not GuestPath.canReach(grid, reach, cell(x, z)) then
				table.insert(missing, `seat {placement.itemId} {placement.x},{placement.z}`)
			end
		end
	end
	return missing
end

return function(t: TestKit.Suite)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the showcase cinema", function()
		it("loads whole: every item fits the rules a saved layout is checked with", function()
			local layout = loaded()
			expect(#layout).toBe(#ShowcaseCinema.layout)
			for index, placement in layout do
				local entry = ShowcaseCinema.layout[index]
				expect(`{placement.itemId} {placement.x},{placement.z},{placement.rotation}`).toBe(
					`{entry.itemId} {entry.x},{entry.z},{entry.rotation}`
				)
			end
		end)

		it("leaves room to build: at most 160 of the 200 things a cinema holds", function()
			expect(#ShowcaseCinema.layout <= 160).toBe(true)
			expect(SETTINGS.maxItems).toBe(200)
		end)

		it("has 4 screens and 96 seats, so every seat can fill", function()
			local layout = loaded()
			expect(BuildGrid.count(layout, "screen")).toBe(4)
			expect(BuildGrid.seatCount(CATALOG, layout)).toBe(96)
			expect(BuildGrid.guestSeats(CATALOG, layout)).toBe(96)
			expect(BuildGrid.count(layout, "ticket_booth")).toBe(1)
			expect(BuildGrid.count(layout, "snack_bar")).toBe(1)
		end)

		it("lets guests walk to every seat, both lines and the exit", function()
			expect(unreachable(loaded())).toEqual({})
		end)

		it("uses only colours and materials from the paint box", function()
			local bad: { string } = {}
			for _, entry in ShowcaseCinema.layout do
				local def = BuildCatalog.byId[entry.itemId]
				if (entry.color or entry.finish) and not def.paintable then
					table.insert(bad, `{entry.itemId} can't be painted`)
				end
				if entry.color and BuildCatalog.colorById[entry.color] == nil then
					table.insert(bad, `{entry.itemId}: no colour {entry.color}`)
				end
				if entry.finish and BuildCatalog.finishById[entry.finish] == nil then
					table.insert(bad, `{entry.itemId}: no material {entry.finish}`)
				end
			end
			expect(bad).toEqual({})
		end)
	end)
end
