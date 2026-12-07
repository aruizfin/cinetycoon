--!strict
-- The showcase cinema (src/shared/ShowcaseCinema.luau): every item fits the
-- rules the server checks when it loads a layout (BuildGrid.sanitize), and
-- guests can walk to every seat, both lines and the exit, the same way
-- Build's reach check works them out, up the stairs to the balcony too.
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GuestPath = require("../src/shared/Logic/GuestPath")
local BuildCatalog = require("../src/shared/BuildCatalog")
local ShowcaseCinema = require("../src/shared/ShowcaseCinema")
local FloorAreas = require("../src/shared/Logic/FloorAreas")
local FloorSupport = require("../src/shared/Logic/FloorSupport")

local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local SETTINGS = BuildCatalog.settings
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end

-- The plot's markers in plot-local studs (Systems/Greybox.buildPlot: owner
-- spawn at the front middle; guests in at x = -30 and out at x = 30, on your
-- right and left as you face the cinema from the street, on the front row
-- of cells where they step on and off the plot from the sidewalk).
local MARKERS = {
	OwnerSpawn = { x = 0, z = -58 },
	GuestEntrance = { x = -30, z = -63 },
	GuestExit = { x = 30, z = -63 },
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

-- The floor tiles the showcase buys (its balcony) and the floor it lays
-- there (D-044), as the server cleans and reads them.
local function balcony(land: { [string]: boolean }): { FloorAreas.Area }
	return FloorAreas.clean(
		ShowcaseCinema.floorAreas,
		PARAMS,
		SETTINGS.topLevel,
		function(col: number, row: number, level: number): boolean
			return land[BuildGrid.upperKey(col, row, level)] == true
		end
	)
end

local function upper(): BuildGrid.Upper
	local land: { [string]: boolean } = {}
	for _, key in ShowcaseCinema.floors do
		land[key] = true
	end
	return {
		land = land,
		top = SETTINGS.topLevel,
		bottom = SETTINGS.bottomLevel,
		laid = BuildGrid.laidCells(PARAMS, balcony(land)),
	}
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
	local layout = BuildGrid.sanitize(
		PARAMS,
		CATALOG,
		ShowcaseCinema.layout,
		owned(),
		reserved(),
		SETTINGS.maxItems,
		nil,
		upper()
	)
	return layout
end

-- What guests can't get to: "seat x,z", "line ticket_booth", "exit". A walk
-- grid for the ground and one for the balcony, joined by the stairs, as
-- Build builds them (GuestPath over levels).
local function unreachable(layout: { BuildGrid.Placement }): { string }
	local floorsUp = upper()
	local occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout)
	local grids: { [number]: GuestPath.Grid } = {}
	for level = 0, 1 do
		local doors: { GuestPath.Door } = {}
		for _, rect in BuildGrid.walkways(CATALOG, layout, level) do
			table.insert(doors, { x0 = rect.x0, z0 = rect.z0, x1 = rect.x1, z1 = rect.z1 })
		end
		grids[level] = {
			cols = PARAMS.cols,
			rows = PARAMS.rows,
			blocked = BuildGrid.blockedForGuests(PARAMS, CATALOG, layout, occupancy, level, floorsUp),
			doors = doors,
		}
	end
	local floors = GuestPath.floorsOf(grids, BuildGrid.stairsOf(CATALOG, layout))
	local function spot(x: number, z: number, level: number?): GuestPath.Spot
		local cx, cz = BuildGrid.cellAt(PARAMS, x, z)
		return { level = level or 0, x = cx, z = cz }
	end
	local reach = GuestPath.reachableOver(floors, spot(MARKERS.GuestEntrance.x, MARKERS.GuestEntrance.z))
	local missing: { string } = {}
	if not GuestPath.canReachOver(floors, reach, spot(MARKERS.GuestExit.x, MARKERS.GuestExit.z)) then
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
			if
				spots[1] == nil
				or not GuestPath.canReachOver(floors, reach, spot(spots[1].x, spots[1].z, placement.level))
			then
				table.insert(missing, `line {placement.itemId}`)
			end
		end
		for _, seat in BuildGrid.seatSpots(PARAMS, item, placement) do
			local facing = FACING[seat.rotation]
			local x = seat.x - facing.x * SEAT_APPROACH_STUDS
			local z = seat.z - facing.z * SEAT_APPROACH_STUDS
			if not GuestPath.canReachOver(floors, reach, spot(x, z, placement.level)) then
				table.insert(
					missing,
					`seat {placement.itemId} {placement.x},{placement.z},{placement.level or 0}`
				)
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
				expect(
					`{placement.itemId} {placement.x},{placement.z},{placement.rotation} {placement.level or 0}`
				).toBe(`{entry.itemId} {entry.x},{entry.z},{entry.rotation} {entry.level or 0}`)
			end
		end)

		it("leaves room to build: at most 170 of the 200 things a cinema holds", function()
			expect(#ShowcaseCinema.layout <= 170).toBe(true)
			expect(SETTINGS.maxItems).toBe(200)
		end)
		it("lays its balcony where it holds: on walls, the stairs and five pillars (D-044)", function()
			local layout = loaded()
			local areas = balcony(upper().land)
			expect(#areas).toBe(1)
			local held = FloorSupport.held(
				PARAMS.cols,
				PARAMS.rows,
				BuildGrid.holdingCells(PARAMS, CATALOG, layout, 0)
			)
			local context: BuildGrid.Context = {
				owned = owned(),
				occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
				reserved = reserved(),
				upper = {
					land = upper().land,
					top = SETTINGS.topLevel,
					bottom = SETTINGS.bottomLevel,
					laid = {},
				},
			}
			local ok, reason = BuildGrid.checkLay(PARAMS, context, 1, areas[1].rects, held)
			expect(reason).toBeNil()
			expect(ok).toBe(true)
			-- Without the pillars the middle of it would not hold.
			local bare: { BuildGrid.Placement } = {}
			for _, placement in layout do
				if placement.itemId ~= "pillar" or placement.z < 36 or placement.z > 46 then
					table.insert(bare, placement)
				end
			end
			local _, without = BuildGrid.checkLay(
				PARAMS,
				context,
				1,
				areas[1].rects,
				FloorSupport.held(PARAMS.cols, PARAMS.rows, BuildGrid.holdingCells(PARAMS, CATALOG, bare, 0))
			)
			expect(without).toBe("NeedsSupport")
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

		it(
			"has a balcony on Floor 2: two rows up the stairs, the walls under it reaching its floor",
			function()
				local layout = loaded()
				local floorsUp = upper()
				local upstairs, tall, open = 0, 0, 0
				for _, placement in layout do
					local def = BuildCatalog.byId[placement.itemId]
					if placement.level == 1 then
						upstairs += BuildGrid.seatCount(CATALOG, { placement })
					end
					if def.toCeiling then
						if BuildGrid.isUnderFloor(PARAMS, floorsUp, def, placement) then
							tall += 1
						else
							open += 1
						end
					end
				end
				expect(#ShowcaseCinema.floors).toBe(2)
				expect(BuildGrid.count(layout, "stairs")).toBe(1)
				expect(upstairs).toBe(12)
				-- Under the balcony's floor: the Red Room's front wall from x 8 and
				-- its door, the side wall, and the five pillars (D-044).
				expect(tall).toBe(15)
				expect(open > 0).toBe(true)
			end
		)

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
