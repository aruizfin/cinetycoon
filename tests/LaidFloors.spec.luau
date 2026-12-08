--!strict
-- Build rules on floors the player lays upstairs (D-044, docs/16-FLOORS.md):
-- BuildGrid with `Upper.laid`, what holds a floor up (BuildGrid.holdingCells
-- with FloorSupport), and a room taken up a floor (FloorAreas).
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")
local FloorAreas = require("../src/shared/Logic/FloorAreas")
local FloorSupport = require("../src/shared/Logic/FloorSupport")

type Placement = BuildGrid.Placement
type Rect = BuildGrid.Rect

local params = BuildGrid.paramsFor(4, 4, 32, 2) -- 64 x 64 cells, 16 to a land tile
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end

local function allLand(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for row = 1, 4 do
		for col = 1, 4 do
			owned[`{col},{row}`] = true
		end
	end
	return owned
end

local function rect(x0: number, z0: number, x1: number, z1: number): Rect
	return { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }
end

-- Floor 2 (level 1) unlocked over the four tiles at x 0-31, z 0-31 and
-- Floor 3 over tile (1, 1), with floor laid on `laid` areas ({ level, rect }).
-- `laid` nil: every unlocked tile counts as laid (D-037).
local function upperWith(laid: { { level: number, rect: Rect } }?): BuildGrid.Upper
	local land: { [string]: boolean } = {}
	for _, tile in { { 1, 1, 1 }, { 2, 1, 1 }, { 1, 2, 1 }, { 2, 2, 1 }, { 1, 1, 2 } } do
		land[BuildGrid.upperKey(tile[1], tile[2], tile[3])] = true
	end
	local cells: { [number]: boolean }? = nil
	if laid then
		local areas: { BuildGrid.LaidArea } = {}
		for _, entry in laid do
			table.insert(areas, { level = entry.level, rects = { entry.rect } })
		end
		cells = BuildGrid.laidCells(params, areas)
	end
	return { land = land, top = 3, bottom = nil, laid = cells }
end

local function contextFor(layout: { Placement }, upper: BuildGrid.Upper): BuildGrid.Context
	return {
		owned = allLand(),
		occupancy = BuildGrid.occupancy(params, catalog, layout),
		reserved = {},
		upper = upper,
	}
end

local nextId = 500
local function placed(itemId: string, x: number, z: number, rotation: number?, level: number?): Placement
	nextId += 1
	return { placedId = nextId, itemId = itemId, x = x, z = z, rotation = rotation or 0, level = level }
end

local function verdict(layout: { Placement }, upper: BuildGrid.Upper, placement: Placement): string
	local ok, reason = BuildGrid.check(params, catalog, contextFor(layout, upper), placement, nil)
	return if ok then "ok" else reason or "?"
end

-- Pillars on every cell of the ring from (x0, z0) to (x1, z1), inclusive,
-- on `level`, less the cells `skip` says to leave out.
local function pillarRing(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	level: number?,
	skip: ((x: number, z: number) -> boolean)?
): { Placement }
	local layout: { Placement } = {}
	for z = z0, z1 do
		for x = x0, x1 do
			local onRing = x == x0 or x == x1 or z == z0 or z == z1
			if onRing and not (skip and skip(x, z)) then
				table.insert(layout, placed("pillar", x, z, 0, level))
			end
		end
	end
	return layout
end

local function size(set: { [number]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- Where a floor on `level` holds over `layout`.
local function heldOn(layout: { Placement }, level: number): { [number]: boolean }
	return FloorSupport.held(
		params.cols,
		params.rows,
		BuildGrid.holdingCells(params, catalog, layout, level - 1)
	)
end

-- Would taking `gone` out of `layout`, and putting `instead` in, leave laid
-- floor with nothing to hold it (BuildGrid.dropsFloor, as Build.luau asks)?
local function drops(
	layout: { Placement },
	upper: BuildGrid.Upper,
	gone: Placement,
	instead: Placement?
): boolean
	return BuildGrid.dropsFloor(
		params,
		catalog,
		upper,
		layout,
		{ [gone.placedId] = true },
		if instead then { instead } else nil,
		function(holds)
			return FloorSupport.held(params.cols, params.rows, holds)
		end
	)
end

-- `p` somewhere else (a move), or as another item in the same spot (a swap).
local function movedTo(p: Placement, x: number, z: number, level: number?): Placement
	return { placedId = p.placedId, itemId = p.itemId, x = x, z = z, rotation = p.rotation, level = level }
end
local function swappedTo(p: Placement, itemId: string): Placement
	return {
		placedId = p.placedId + 1000,
		itemId = itemId,
		x = p.x,
		z = p.z,
		rotation = p.rotation,
		level = p.level,
	}
end

-- Floor laid on `level` right over item `p`'s own cells.
local function laidOver(p: Placement, level: number): BuildGrid.Upper
	local def = catalog[p.itemId]
	assert(def, p.itemId)
	local fp = BuildGrid.footprint(def, p)
	return upperWith({ { level = level, rect = rect(fp.x0, fp.z0, fp.x1, fp.z1) } })
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("building on a laid floor", function()
		it("builds upstairs only where a floor is laid, once its tile is unlocked", function()
			local laid = upperWith({ { level = 1, rect = rect(0, 0, 8, 8) } })
			expect(verdict({}, laid, placed("seat", 2, 2, 0, 1))).toBe("ok")
			expect(verdict({}, laid, placed("seat", 10, 2, 0, 1))).toBe("FloorNotLaid") -- unlocked, not laid
			expect(verdict({}, laid, placed("rope_barrier", 6, 4, 0, 1))).toBe("FloorNotLaid") -- half on it
			-- A wall piece or pillar stands on any unlocked square: on the one
			-- below, or on its own (D-049); so do the lights and decor.
			expect(verdict({}, laid, placed("wall", 6, 4, 0, 1))).toBe("ok")
			expect(verdict({}, laid, placed("pillar", 12, 4, 0, 1))).toBe("ok")
			expect(verdict({}, laid, placed("lamp", 12, 6, 0, 1))).toBe("ok")
			expect(verdict({}, laid, placed("wall", 40, 4, 0, 1))).toBe("NeedsFloor") -- not unlocked
			expect(verdict({}, laid, placed("seat", 40, 2, 0, 1))).toBe("NeedsFloor") -- not unlocked
			expect(verdict({}, upperWith({}), placed("seat", 2, 2, 0, 1))).toBe("FloorNotLaid")
		end)

		it("treats every unlocked tile as laid when no floor list is given (D-037)", function()
			expect(verdict({}, upperWith(nil), placed("seat", 10, 2, 0, 1))).toBe("ok")
			expect(BuildGrid.isFloorCell(params, upperWith(nil), 10, 2, 1)).toBe(true)
			expect(BuildGrid.isFloorCell(params, upperWith({}), 10, 2, 1)).toBe(false)
			expect(BuildGrid.isFloorCell(params, nil, 10, 2, 1)).toBe(false)
		end)

		it("keeps the basement on its dug tiles, laid floors or not", function()
			local upper = upperWith({})
			upper.bottom = -1
			upper.land[BuildGrid.upperKey(3, 3, -1)] = true
			expect(BuildGrid.isFloorCell(params, upper, 40, 40, -1)).toBe(true)
			expect(verdict({}, upper, placed("seat", 40, 40, 0, -1))).toBe("ok")
			expect(verdict({}, upper, placed("seat", 10, 40, 0, -1))).toBe("NeedsFloor")
		end)

		it(
			"needs floor laid where stairs arrive, and leaves their stairwell open over a laid floor",
			function()
				local stairs = placed("stairs", 4, 20, 0) -- arrives at z 18-19 on Floor 2
				expect(verdict({}, upperWith({}), stairs)).toBe("NoFloorAbove")
				expect(verdict({}, upperWith({ { level = 1, rect = rect(4, 18, 7, 20) } }), stairs)).toBe(
					"ok"
				)
				-- A floor laid over the stair's own cells is cut open by it.
				local over = upperWith({ { level = 1, rect = rect(0, 16, 16, 32) } })
				expect(verdict({}, over, stairs)).toBe("ok")
				local occupancy = BuildGrid.occupancy(params, catalog, { stairs })
				for _, piece in BuildGrid.slabRects(params, over, occupancy, 1) do
					expect(FloorAreas.overlaps(piece, rect(4, 20, 7, 28))).toBe(false)
				end
			end
		)

		it("draws a wall up to the ceiling only under a floor laid above it", function()
			local wall = placed("wall", 10, 10)
			local def = catalog.wall
			expect(BuildGrid.isUnderFloor(params, upperWith({}), def, wall)).toBe(false)
			expect(
				BuildGrid.isUnderFloor(
					params,
					upperWith({ { level = 1, rect = rect(12, 10, 13, 11) } }),
					def,
					wall
				)
			).toBe(true)
			expect(BuildGrid.isUnderFloor(params, upperWith(nil), def, wall)).toBe(true)
		end)

		it("lets guests walk only on laid floor upstairs", function()
			local upper = upperWith({ { level = 1, rect = rect(0, 0, 8, 8) } })
			local blocked = BuildGrid.blockedForGuests(
				params,
				catalog,
				{},
				BuildGrid.occupancy(params, catalog, {}),
				1,
				upper
			)
			expect(blocked[BuildGrid.cellIndex(params, 3, 3)]).toBeNil()
			expect(blocked[BuildGrid.cellIndex(params, 9, 3)]).toBe(true) -- unlocked, not laid
			expect(blocked[BuildGrid.cellIndex(params, 40, 3)]).toBe(true)
		end)
	end)

	describe("slabs of a laid floor", function()
		it("covers every laid cell once, less the stairwells", function()
			local upper = upperWith({ { level = 1, rect = rect(0, 16, 20, 32) } })
			local occupancy = BuildGrid.occupancy(params, catalog, { placed("stairs", 4, 20, 0) })
			local seen: { [number]: number } = {}
			for _, piece in BuildGrid.slabRects(params, upper, occupancy, 1) do
				for z = piece.z0, piece.z1 - 1 do
					for x = piece.x0, piece.x1 - 1 do
						seen[z * 64 + x] = (seen[z * 64 + x] or 0) + 1
					end
				end
			end
			expect(size((seen :: any) :: { [number]: boolean })).toBe(20 * 16 - 3 * 8)
			for _, times in seen do
				expect(times).toBe(1)
			end
		end)

		it("cuts one laid rectangle round a stairwell, at tile edges", function()
			local occupancy = BuildGrid.occupancy(params, catalog, { placed("stairs", 4, 20, 0) })
			local pieces = BuildGrid.slabPieces(params, rect(0, 16, 20, 32), occupancy, 1)
			local cells = 0
			for _, piece in pieces do
				cells += FloorAreas.cellCount(piece)
				expect(FloorAreas.overlaps(piece, rect(4, 20, 7, 28))).toBe(false)
				-- Each piece on one land tile.
				expect(piece.x0 // 16).toBe((piece.x1 - 1) // 16)
			end
			expect(cells).toBe(20 * 16 - 3 * 8)
		end)
	end)

	describe("what holds a floor up", function()
		it("counts walls, doorways, windows, pillars and stairs, on their own level only", function()
			local layout = {
				placed("wall", 0, 0),
				placed("doorway", 0, 2),
				placed("window_wall", 0, 4),
				placed("glass_wall", 0, 6),
				placed("pillar", 0, 8),
				placed("stairs", 10, 20),
				placed("seat", 20, 0),
				placed("rope_barrier", 20, 2),
				placed("wall_half", 20, 4),
				placed("carpet", 20, 6),
				placed("wall", 30, 0, 0, 1),
			}
			local holds = BuildGrid.holdingCells(params, catalog, layout, 0)
			expect(size(holds)).toBe(4 * 4 + 1 + 3 * 8)
			expect(holds[0]).toBe(true)
			expect(holds[8 * 64]).toBe(true)
			expect(holds[20]).toBeNil()
			expect(holds[2 * 64 + 20]).toBeNil()
			expect(holds[4 * 64 + 20]).toBeNil()
			expect(size(BuildGrid.holdingCells(params, catalog, layout, 1))).toBe(4)
		end)

		it("lays a floor where it holds and says which cells don't", function()
			local layout = { placed("pillar", 10, 10) }
			local context = contextFor(layout, upperWith({}))
			local held = heldOn(layout, 1)
			local ok, reason = BuildGrid.checkLay(params, context, 1, { rect(7, 7, 14, 14) }, held)
			expect(ok).toBe(true)
			expect(reason).toBeNil()
			local bad: { [number]: boolean }
			ok, reason, bad = BuildGrid.checkLay(params, context, 1, { rect(7, 7, 15, 14) }, held)
			expect(ok).toBe(false)
			expect(reason).toBe("NeedsSupport")
			expect(size(bad)).toBe(7) -- the column at x 14
			expect(bad[7 * 64 + 14]).toBe(true)
		end)

		it("doesn't mind cells laid already, held or not", function()
			local upper = upperWith({ { level = 1, rect = rect(20, 20, 30, 30) } }) -- nothing holds it (a v7 save)
			local context = contextFor({}, upper)
			local ok = BuildGrid.checkLay(params, context, 1, { rect(22, 22, 26, 26) }, heldOn({}, 1))
			expect(ok).toBe(true)
		end)

		it("needs the tile unlocked first, and says that before support", function()
			local context = contextFor({}, upperWith({}))
			local ok, reason, bad =
				BuildGrid.checkLay(params, context, 1, { rect(28, 0, 36, 2) }, heldOn({}, 1))
			expect(ok).toBe(false)
			expect(reason).toBe("NeedsFloor")
			expect(size(bad)).toBe(16)
			expect(bad[32]).toBe(true)
		end)

		it("refuses levels without a laid floor, bad rectangles and the plot's edge", function()
			local context = contextFor({}, upperWith({}))
			local function why(level: number, rects: { Rect }): string?
				local _, reason = BuildGrid.checkLay(params, context, level, rects, {})
				return reason
			end
			expect(why(0, { rect(0, 0, 2, 2) })).toBe("Invalid")
			expect(why(-1, { rect(0, 0, 2, 2) })).toBe("Invalid")
			expect(why(4, { rect(0, 0, 2, 2) })).toBe("Invalid")
			expect(why(1, {})).toBe("Invalid")
			expect(why(1, { rect(2, 2, 2, 4) })).toBe("Invalid")
			expect(why(1, { rect(0.5, 0, 2, 2) })).toBe("Invalid")
			expect(why(1, { rect(60, 0, 66, 2) })).toBe("OutOfBounds")
			local _, noFloors = BuildGrid.checkLay(
				params,
				contextFor({}, upperWith({})),
				1.5,
				{ rect(0, 0, 2, 2) },
				{}
			)
			expect(noFloors).toBe("Invalid")
		end)
	end)

	describe("taking away what holds a floor up", function()
		it("won't sell the only pillar under a laid floor", function()
			local pillar = placed("pillar", 10, 10)
			local upper = upperWith({ { level = 1, rect = rect(7, 7, 14, 14) } })
			expect(drops({ pillar }, upper, pillar)).toBe(true)
		end)

		it("sells it when something else still holds every square", function()
			local pillar, other = placed("pillar", 10, 10), placed("pillar", 10, 9)
			local upper = upperWith({ { level = 1, rect = rect(8, 8, 13, 13) } })
			expect(drops({ pillar, other }, upper, pillar)).toBe(false)
			-- One row more and the other pillar no longer reaches it.
			upper = upperWith({ { level = 1, rect = rect(8, 8, 13, 14) } })
			expect(drops({ pillar, other }, upper, pillar)).toBe(true)
		end)

		it("never minds floor that held nothing up already, or none laid", function()
			local pillar = placed("pillar", 10, 10)
			-- Laid far from the pillar (a v6 save's floor, laid over every tile).
			local floating = upperWith({ { level = 1, rect = rect(20, 20, 30, 30) } })
			expect(drops({ pillar }, floating, pillar)).toBe(false)
			expect(drops({ pillar }, upperWith({}), pillar)).toBe(false)
			-- No laid map at all: D-037's solid tiles, nothing to check.
			expect(drops({ pillar }, upperWith(nil), pillar)).toBe(false)
			expect(
				BuildGrid.dropsFloor(
					params,
					catalog,
					nil,
					{ pillar },
					{ [pillar.placedId] = true },
					nil,
					function()
						return {}
					end
				)
			).toBe(false)
		end)

		it("works nothing out with no floor laid on the level above", function()
			local pillar = placed("pillar", 5, 5)
			local floor3Only = upperWith({ { level = 2, rect = rect(0, 0, 16, 16) } })
			local function noFlood(): { [number]: boolean }
				error("no support needs working out")
			end
			for _, upper in { floor3Only, upperWith({}) } do
				expect(
					BuildGrid.dropsFloor(
						params,
						catalog,
						upper,
						{ pillar },
						{ [pillar.placedId] = true },
						nil,
						noFlood
					)
				).toBe(false)
			end
		end)

		it("only minds walls, pillars and stairs", function()
			local seat, half = placed("seat", 10, 10), placed("wall_half", 12, 12)
			local upper = upperWith({ { level = 1, rect = rect(0, 0, 32, 32) } })
			expect(drops({ seat, half }, upper, seat)).toBe(false)
			expect(drops({ seat, half }, upper, half)).toBe(false)
		end)

		it("moves it where it still holds the floor, and no further", function()
			local pillar = placed("pillar", 10, 10)
			local upper = upperWith({ { level = 1, rect = rect(9, 9, 12, 12) } })
			expect(drops({ pillar }, upper, pillar, movedTo(pillar, 11, 11))).toBe(false)
			expect(drops({ pillar }, upper, pillar, movedTo(pillar, 30, 30))).toBe(true)
			-- Up onto the floor it holds is away from under it too.
			expect(drops({ pillar }, upper, pillar, movedTo(pillar, 10, 10, 1))).toBe(true)
		end)

		it("won't swap a wall for a half wall under a floor, but will for a doorway", function()
			local wall = placed("wall", 10, 10)
			local upper = laidOver(wall, 1)
			expect(drops({ wall }, upper, wall, swappedTo(wall, "wall_half"))).toBe(true)
			expect(drops({ wall }, upper, wall, swappedTo(wall, "doorway"))).toBe(false)
			expect(drops({ wall }, upper, wall, swappedTo(wall, "window_wall"))).toBe(false)
		end)

		it("counts stairs, and floors higher up", function()
			local stairs = placed("stairs", 10, 20)
			local def = catalog.stairs
			assert(def, "stairs")
			local fp = BuildGrid.footprint(def, stairs)
			local beside = upperWith({ { level = 1, rect = rect(fp.x1, fp.z0, fp.x1 + 2, fp.z0 + 2) } })
			expect(drops({ stairs }, beside, stairs)).toBe(true)
			-- A pillar on Floor 2 holds Floor 3 (unlocked over tile 1, 1).
			local upstairs = placed("pillar", 5, 5, 0, 1)
			local floor3 = upperWith({ { level = 2, rect = rect(4, 4, 7, 7) } })
			expect(drops({ upstairs }, floor3, upstairs)).toBe(true)
			-- Nothing is laid over the top floor or under the ground floor.
			local top = placed("pillar", 5, 5, 0, 3)
			expect(drops({ top }, upperWith({ { level = 1, rect = rect(0, 0, 32, 32) } }), top)).toBe(false)
			local basement = placed("pillar", 5, 5, 0, -1)
			expect(drops({ basement }, upperWith({ { level = 1, rect = rect(0, 0, 32, 32) } }), basement)).toBe(
				false
			)
		end)

		it("won't open a walled room that holds a floor past the walls' reach", function()
			local ring = pillarRing(0, 0, 20, 20)
			local upper = upperWith({ { level = 1, rect = rect(1, 1, 20, 20) } })
			expect(heldOn(ring, 1)[10 * 64 + 10]).toBe(true) -- 7 cells from any pillar: the room holds it
			local gap: Placement? = nil
			for _, p in ring do
				if p.x == 10 and p.z == 0 then
					gap = p
				end
			end
			assert(gap, "a pillar at (10, 0)")
			expect(drops(ring, upper, gap)).toBe(true)
			-- Floor only near the walls is held by their reach alone.
			local edge = upperWith({ { level = 1, rect = rect(1, 1, 20, 3) } })
			expect(drops(ring, edge, gap)).toBe(false)
		end)

		it("says which squares would lose their hold, and on which floor", function()
			local function held(holds: { [number]: boolean }): { [number]: boolean }
				return FloorSupport.held(params.cols, params.rows, holds)
			end
			local function dropped(
				layout: { Placement },
				upper: BuildGrid.Upper,
				gone: Placement,
				firstOnly: boolean?
			): { [number]: { [number]: boolean } }
				return BuildGrid.droppedCells(
					params,
					catalog,
					upper,
					layout,
					{ [gone.placedId] = true },
					nil,
					held,
					firstOnly
				)
			end
			-- The only pillar: every square of the floor it holds, on Floor 2.
			local pillar = placed("pillar", 10, 10)
			local upper = upperWith({ { level = 1, rect = rect(7, 7, 14, 14) } })
			local all = dropped({ pillar }, upper, pillar)
			local cells = all[1]
			assert(cells, "squares on Floor 2")
			expect(size(cells)).toBe(49) -- 3 squares round it, the 7 x 7 square
			expect(cells[10 * 64 + 10]).toBe(true)
			expect(all[2]).toBeNil()
			-- A second pillar a row away keeps all but the row it can't reach.
			local other = placed("pillar", 10, 9)
			local longer = upperWith({ { level = 1, rect = rect(8, 8, 13, 14) } })
			local row = dropped({ pillar, other }, longer, pillar)[1]
			assert(row, "the far row")
			expect(size(row)).toBe(5)
			for x = 8, 12 do
				expect(row[13 * 64 + x]).toBe(true)
			end
			-- Floor laid out of its reach (it floated already) never counts.
			local floating = upperWith({ { level = 1, rect = rect(20, 20, 30, 30) } })
			expect(next(dropped({ pillar }, floating, pillar))).toBeNil()
			-- firstOnly stops at the first square: all a yes or no needs.
			expect(size(dropped({ pillar }, upper, pillar, true)[1] or {})).toBe(1)
		end)
	end)

	describe("taking a floor up", function()
		it("can't take it from under what stands on it, or where stairs arrive", function()
			local upper = upperWith({ { level = 1, rect = rect(0, 0, 32, 32) } })
			local layout =
				{ placed("seat", 2, 2, 0, 1), placed("carpet", 10, 2, 0, 1), placed("stairs", 4, 20, 0) }
			local context = contextFor(layout, upper)
			local ok, reason, bad = BuildGrid.checkErase(params, context, 1, { rect(0, 0, 4, 4) })
			expect(ok).toBe(false)
			expect(reason).toBe("FloorInUse")
			expect(bad[2 * 64 + 2]).toBe(true)
			_, reason = BuildGrid.checkErase(params, context, 1, { rect(10, 2, 11, 3) })
			expect(reason).toBe("FloorInUse") -- a carpet counts
			_, reason = BuildGrid.checkErase(params, context, 1, { rect(4, 18, 7, 20) })
			expect(reason).toBe("BlocksStairs")
			expect((BuildGrid.checkErase(params, context, 1, { rect(20, 0, 30, 10) }))).toBe(true)
			-- Over the stairwell itself is fine: nothing stands there.
			expect((BuildGrid.checkErase(params, context, 1, { rect(4, 22, 7, 26) }))).toBe(true)
			_, reason = BuildGrid.checkErase(params, context, 0, { rect(0, 0, 2, 2) })
			expect(reason).toBe("Invalid")
		end)
	end)

	describe("a room taken up a floor", function()
		-- A room of pillars on the ground at x 2-13, z 2-9 (tile 1,1), with a
		-- doorway in its south wall at x 6-9.
		local function room(): { Placement }
			local layout = pillarRing(2, 2, 13, 9, nil, function(x: number, z: number): boolean
				return z == 9 and x >= 6 and x <= 9
			end)
			table.insert(layout, placed("doorway", 6, 9))
			return layout
		end

		it("fills the room and its walls in one tap, doorway and all", function()
			local layout = room()
			local holds = BuildGrid.holdingCells(params, catalog, layout, 0)
			local cells = FloorSupport.roomAt(params.cols, params.rows, holds, 7, 5)
			expect(cells ~= nil).toBe(true)
			local rects = FloorAreas.rectsOf(params.cols, params.rows, cells :: { [number]: boolean })
			expect(rects).toEqual({ rect(2, 2, 14, 10) })
			local context = contextFor(layout, upperWith({}))
			expect((BuildGrid.checkLay(params, context, 1, rects, heldOn(layout, 1)))).toBe(true)
		end)

		it("is no room with a rope across its door, and holds only near its walls", function()
			local layout = pillarRing(2, 2, 13, 9, nil, function(x: number, z: number): boolean
				return z == 9 and x >= 6 and x <= 9
			end)
			table.insert(layout, placed("rope_barrier", 6, 9))
			local holds = BuildGrid.holdingCells(params, catalog, layout, 0)
			expect(FloorSupport.roomAt(params.cols, params.rows, holds, 7, 5)).toBeNil()
			-- Still, the room is only 6 cells deep, so its walls' reach holds
			-- all of it.
			local ok = BuildGrid.checkLay(
				params,
				contextFor(layout, upperWith({})),
				1,
				{ rect(2, 2, 14, 10) },
				heldOn(layout, 1)
			)
			expect(ok).toBe(true)
		end)

		it("takes walls up onto the new floor, and seats, but not past its edge", function()
			local layout = room()
			local areas = FloorAreas.lay({}, 1, { rect(2, 2, 14, 10) })
			local upper = upperWith({})
			upper.laid = BuildGrid.laidCells(params, areas)
			-- UP: the same pillar one floor up, right on top of the one below.
			expect(verdict(layout, upper, placed("pillar", 2, 2, 0, 1))).toBe("ok")
			expect(verdict(layout, upper, placed("doorway", 6, 9, 0, 1))).toBe("ok")
			expect(verdict(layout, upper, placed("seat", 6, 5, 0, 1))).toBe("ok")
			expect(verdict(layout, upper, placed("seat", 14, 5, 0, 1))).toBe("FloorNotLaid")
		end)

		it("can stack Floor 3 on Floor 2 the same way", function()
			local layout = room()
			for _, pillar in pillarRing(2, 2, 13, 9, 1) do
				table.insert(layout, pillar)
			end
			local areas = FloorAreas.lay({}, 1, { rect(2, 2, 14, 10) })
			local upper = upperWith({})
			upper.laid = BuildGrid.laidCells(params, areas)
			local holds = BuildGrid.holdingCells(params, catalog, layout, 1)
			local cells = FloorSupport.roomAt(params.cols, params.rows, holds, 7, 5) :: { [number]: boolean }
			local rects = FloorAreas.rectsOf(params.cols, params.rows, cells)
			expect((BuildGrid.checkLay(params, contextFor(layout, upper), 2, rects, heldOn(layout, 2)))).toBe(
				true
			)
			-- Floor 3 is unlocked only over tile (1, 1): x 0-15, z 0-15.
			local _, reason = BuildGrid.checkLay(
				params,
				contextFor(layout, upper),
				2,
				{ rect(14, 2, 18, 4) },
				heldOn(layout, 2)
			)
			expect(reason).toBe("NeedsFloor")
		end)
	end)
end
