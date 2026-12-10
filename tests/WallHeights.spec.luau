--!strict
-- Wall heights and pieces on top of walls (D-053, docs/23-WALL-HEIGHTS.md):
-- a wall piece stands as tall as the player makes it (`tall`, whole studs
-- up to the top of its floor), another goes on top of it (`lift` = the
-- top of the one under it, filling up to the ceiling), lights and decor
-- hang over a wall whose top is under them, and nothing is left in the air
-- (HoldsUp).
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")

type Placement = BuildGrid.Placement
type Rect = BuildGrid.Rect

local params = BuildGrid.paramsFor(4, 4, 32, 2) -- 64 x 64 cells, 16 to a land tile
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end
local tools = BuildCatalog.tools
local LEVEL = BuildCatalog.settings.levelHeight -- 16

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

-- Floor 2 (level 1) unlocked over the four tiles at x 0-31, z 0-31, the
-- basement (level -1) dug under them, floor laid upstairs on `laid` only.
local function upperWith(laid: { Rect }): BuildGrid.Upper
	local land: { [string]: boolean } = {}
	for _, tile in { { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 } } do
		land[BuildGrid.upperKey(tile[1], tile[2], 1)] = true
		land[BuildGrid.upperKey(tile[1], tile[2], -1)] = true
	end
	local areas: { BuildGrid.LaidArea } = {}
	for _, area in laid do
		table.insert(areas, { level = 1, rects = { area } })
	end
	return { land = land, top = 1, bottom = -1, laid = BuildGrid.laidCells(params, areas) }
end

local function contextFor(layout: { Placement }, upper: BuildGrid.Upper?): BuildGrid.Context
	return {
		owned = allLand(),
		occupancy = BuildGrid.occupancy(params, catalog, layout),
		reserved = {},
		upper = upper,
	}
end

local nextId = 900
local function placed(
	itemId: string,
	x: number,
	z: number,
	options: { rotation: number?, level: number?, lift: number?, tall: number? }?
): Placement
	nextId += 1
	local o = options or {}
	return {
		placedId = nextId,
		itemId = itemId,
		x = x,
		z = z,
		rotation = o.rotation or 0,
		level = o.level,
		lift = o.lift,
		tall = o.tall,
	}
end

local function verdict(layout: { Placement }, upper: BuildGrid.Upper?, placement: Placement): string
	local ok, reason = BuildGrid.check(params, catalog, contextFor(layout, upper), placement, nil)
	return if ok then "ok" else reason or "?"
end

local function def(id: string): BuildCatalog.ItemDef
	local found = BuildCatalog.byId[id]
	assert(found, `no item {id}`)
	return found
end

-- How tall a wall piece is drawn in `layout` (as Build.luau's ceilingFor):
-- nil for its own height.
local function drawn(layout: { Placement }, upper: BuildGrid.Upper?, placement: Placement): number?
	local item = def(placement.itemId)
	local occupancy = BuildGrid.occupancy(params, catalog, layout)
	local reach = BuildGrid.wallReach(params, upper, occupancy, item, placement)
	return BuildCatalog.wallHeight(
		BuildGrid.levelOf(placement),
		reach,
		BuildGrid.liftOf(placement),
		placement.tall,
		item.tallMin
	)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("which pieces take a height and go on top (D-053)", function()
		it("lets every wall piece stand 2 to 16 studs tall, never shorter than its model draws", function()
			for _, entry in BuildCatalog.items do
				if entry.toCeiling then
					expect(BuildGrid.canTall(entry)).toBe(true)
					expect(entry.tallMax).toBe(LEVEL)
					local shortest = entry.tallMin or 0
					expect(shortest >= 2 and shortest <= entry.height).toBe(true)
					expect(entry.holdsTop).toBe(true)
				else
					expect(BuildGrid.canTall(entry)).toBe(false)
				end
			end
			expect(def("wall").tallMin).toBe(2)
			expect(def("window_wall").tallMin).toBe(9) -- its glass and sill need 9
			expect(def("doorway").tallMin).toBe(9) -- guests walk through: the opening stays
		end)

		it("puts walls, windows and pillars on top of walls, never doorways", function()
			expect(def("wall").stackable).toBe(true)
			expect(def("glass_wall").stackable).toBe(true)
			expect(def("window_slim").stackable).toBe(true)
			expect(def("pillar").stackable).toBe(true)
			expect(def("doorway").stackable).toBe(nil)
			expect(def("door_exit").stackable).toBe(nil)
			expect(def("wall_half").stackable).toBe(nil) -- it doesn't reach a ceiling...
			expect(def("wall_half").holdsTop).toBe(true) -- ...but one goes on top of it
			expect(def("seat").holdsTop).toBe(nil)
		end)

		it("takes whole studs in range as a height, and none on top of another wall", function()
			local wall = def("wall")
			expect(BuildGrid.isTall(wall, nil, nil)).toBe(true)
			expect(BuildGrid.isTall(wall, 15, nil)).toBe(true)
			expect(BuildGrid.isTall(wall, 16, nil)).toBe(true)
			expect(BuildGrid.isTall(wall, 2, nil)).toBe(true)
			expect(BuildGrid.isTall(wall, 17, nil)).toBe(false)
			expect(BuildGrid.isTall(wall, 1, nil)).toBe(false)
			expect(BuildGrid.isTall(wall, 12.5, nil)).toBe(false)
			expect(BuildGrid.isTall(wall, 0 / 0, nil)).toBe(false)
			expect(BuildGrid.isTall(wall, "12", nil)).toBe(false)
			expect(BuildGrid.isTall(wall, 12, 10)).toBe(false) -- on top it fills up to the ceiling
			expect(BuildGrid.isTall(def("doorway"), 8, nil)).toBe(false)
			expect(BuildGrid.isTall(def("seat"), 5, nil)).toBe(false)
		end)
	end)

	describe("a wall as tall as you make it (D-053)", function()
		it("stands 1.5 walls tall on the ground with nothing over it", function()
			local wall = placed("wall", 10, 10, { tall = 15 })
			expect(verdict({}, nil, wall)).toBe("ok")
			local _, top = BuildGrid.spanOf(def("wall"), wall)
			expect(top).toBe(15)
			expect(drawn({ wall }, nil, wall)).toBe(15)
			expect(drawn({}, nil, placed("wall", 10, 10))).toBe(nil) -- its own 10
		end)

		it("refuses a height out of range", function()
			expect(verdict({}, nil, placed("wall", 10, 10, { tall = 17 }))).toBe("Invalid")
			expect(verdict({}, nil, placed("wall", 10, 10, { tall = 1 }))).toBe("Invalid")
			expect(verdict({}, nil, placed("doorway", 10, 10, { tall = 8 }))).toBe("Invalid")
			expect(verdict({}, nil, placed("seat", 10, 10, { tall = 5 }))).toBe("Invalid")
		end)

		it("still grows to a floor laid over it, and to a wall on the floor above", function()
			local upper = upperWith({ rect(0, 0, 32, 32) })
			local wall = placed("wall", 10, 10, { tall = 6 })
			expect(drawn({ wall }, upper, wall)).toBe(LEVEL - BuildCatalog.settings.slabThickness)
			local open = upperWith({})
			local above = placed("wall", 10, 10, { level = 1 })
			expect(drawn({ wall, above }, open, wall)).toBe(LEVEL)
		end)

		it("goes in a drag line as tall as set", function()
			local line: { Placement } = {
				placed("wall", 0, 20, { tall = 15 }),
				placed("wall", 4, 20, { tall = 15 }),
				placed("wall", 8, 20, { tall = 15 }),
			}
			local fit = BuildGrid.fitMany(params, catalog, contextFor({}, nil), {}, line, 16, 200, 1e6)
			expect(#fit.ok).toBe(3)
			line[2].tall = 20
			fit = BuildGrid.fitMany(params, catalog, contextFor({}, nil), {}, line, 16, 200, 1e6)
			expect(#fit.ok).toBe(2)
			expect(fit.reasons[2]).toBe("Invalid")
		end)
	end)

	describe("pieces on top of a wall (D-053)", function()
		it("puts a wall on a wall, filling up to the top of the floor", function()
			local base = placed("wall", 10, 10)
			local onTop = placed("wall", 10, 10, { lift = 10 })
			expect(verdict({ base }, nil, onTop)).toBe("ok")
			expect(BuildGrid.isOnTop(def("wall"), onTop)).toBe(true)
			expect(drawn({ base, onTop }, nil, onTop)).toBe(LEVEL - 10)
			-- It hangs over the wall, so guests and lines don't see it.
			local occupancy = BuildGrid.occupancy(params, catalog, { base, onTop })
			expect(occupancy.overhead[BuildGrid.cellIndex(params, 10, 10, 0)]).toBe(onTop.placedId)
			expect(occupancy.items[BuildGrid.cellIndex(params, 10, 10, 0)]).toBe(base.placedId)
		end)

		it("puts glass, a slim window or a pillar on a shorter wall", function()
			local base = placed("wall", 10, 10, { tall = 6 })
			expect(verdict({ base }, nil, placed("glass_wall", 10, 10, { lift = 6 }))).toBe("ok")
			expect(verdict({ base }, nil, placed("pillar", 11, 10, { lift = 6 }))).toBe("ok")
			local short = placed("wall_short", 30, 10, { tall = 4 })
			expect(verdict({ short }, nil, placed("window_slim", 30, 10, { lift = 4 }))).toBe("ok")
			local half = placed("wall_half", 40, 10)
			expect(verdict({ half }, nil, placed("wall", 40, 10, { lift = 4 }))).toBe("ok")
		end)

		it("needs a wall under all of it, as tall as it sits high", function()
			local base = placed("wall", 10, 10)
			expect(verdict({}, nil, placed("wall", 10, 10, { lift = 10 }))).toBe("NotOnWall")
			expect(verdict({ base }, nil, placed("wall", 12, 10, { lift = 10 }))).toBe("NotOnWall") -- half off
			expect(verdict({ base }, nil, placed("wall", 10, 10, { lift = 8 }))).toBe("NotOnWall") -- in the wall
			expect(verdict({ base }, nil, placed("wall", 10, 10, { lift = 10, rotation = 1 }))).toBe(
				"NotOnWall"
			)
			local seat = placed("seat", 20, 20)
			expect(verdict({ seat }, nil, placed("pillar", 20, 20, { lift = 3 }))).toBe("NotOnWall")
			-- Across two walls of one height it's fine; of two heights it isn't.
			local left, right = placed("wall_short", 30, 30), placed("wall_short", 32, 30)
			expect(verdict({ left, right }, nil, placed("wall", 30, 30, { lift = 10 }))).toBe("ok")
			right.tall = 8
			expect(verdict({ left, right }, nil, placed("wall", 30, 30, { lift = 10 }))).toBe("NotOnWall")
		end)

		it("takes one piece on top, never a doorway", function()
			local base = placed("wall", 10, 10)
			local first = placed("wall", 10, 10, { lift = 10 })
			expect(verdict({ base, first }, nil, placed("glass_wall", 10, 10, { lift = 10 }))).toBe("Overlap")
			expect(verdict({ base }, nil, placed("doorway", 10, 10, { lift = 10 }))).toBe("Invalid")
		end)

		it("says when the piece is too tall for the room left on top", function()
			local base = placed("wall", 10, 10)
			expect(verdict({ base }, nil, placed("window_wall", 10, 10, { lift = 10 }))).toBe("TooTall")
			local tall = placed("wall", 20, 10, { tall = 15 })
			expect(verdict({ tall }, nil, placed("wall", 20, 10, { lift = 15 }))).toBe("TooTall")
			local fourteen = placed("wall", 30, 10, { tall = 14 })
			expect(verdict({ fourteen }, nil, placed("wall", 30, 10, { lift = 14 }))).toBe("ok")
		end)

		it("goes on a wall under a floor or a wall above, which keeps its own height then", function()
			local base = placed("wall", 10, 10)
			local onTop = placed("wall", 10, 10, { lift = 10 })
			local laidOver = upperWith({ rect(0, 0, 32, 32) })
			expect(drawn({ base }, laidOver, base)).toBe(LEVEL - BuildCatalog.settings.slabThickness) -- alone
			expect(verdict({ base }, laidOver, onTop)).toBe("ok")
			expect(drawn({ base, onTop }, laidOver, base)).toBe(nil) -- its own 10
			expect(drawn({ base, onTop }, laidOver, onTop)).toBe(15 - 10) -- up to the floor
			local open = upperWith({})
			local above = placed("wall", 10, 10, { level = 1 })
			expect(verdict({ base, above }, open, onTop)).toBe("ok")
			expect(drawn({ base, above, onTop }, open, base)).toBe(nil)
			expect(drawn({ base, above, onTop }, open, onTop)).toBe(LEVEL - 10) -- up to the wall above
			-- In the basement every wall reaches the ground over it.
			local down = placed("wall", 10, 10, { level = -1 })
			local downTop = placed("glass_wall", 10, 10, { level = -1, lift = 10 })
			expect(verdict({ down }, open, downTop)).toBe("ok")
			expect(drawn({ down, downTop }, open, down)).toBe(nil)
		end)

		it("keeps the wall under it its own height when a floor is laid later", function()
			local base = placed("wall", 10, 10)
			local onTop = placed("wall", 10, 10, { lift = 10 })
			local laidOver = upperWith({ rect(0, 0, 32, 32) })
			expect(drawn({ base, onTop }, laidOver, base)).toBe(nil) -- 10, as before
			expect(drawn({ base, onTop }, laidOver, onTop)).toBe(15 - 10) -- up to the floor
			-- The same as putting it on top with the floor already laid.
			expect(verdict({ base }, laidOver, onTop)).toBe("ok")
		end)
	end)

	describe("nothing left in the air (HoldsUp, D-053)", function()
		it("won't sell, move or reshape a wall with something on top", function()
			local base = placed("wall", 10, 10)
			local onTop = placed("wall", 10, 10, { lift = 10 })
			local occupancy = BuildGrid.occupancy(params, catalog, { base, onTop })
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base)).toBe(true)
			local moved = table.clone(base)
			moved.x = 20
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base, moved)).toBe(true)
			local shorter = table.clone(base)
			shorter.tall = 8
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base, shorter)).toBe(true)
			-- The piece on top holds nothing up; a bare wall neither.
			expect(BuildGrid.holdsUp(params, catalog, occupancy, onTop)).toBe(false)
			local bare = placed("wall", 30, 10)
			expect(BuildGrid.holdsUp(params, catalog, occupancy, bare)).toBe(false)
		end)

		it("lets a swap go ahead for a piece just as tall on the same squares", function()
			local base = placed("wall", 10, 10, { tall = 12 })
			local onTop = placed("pillar", 11, 10, { lift = 12 })
			local occupancy = BuildGrid.occupancy(params, catalog, { base, onTop })
			local glass = table.clone(base)
			glass.itemId = "glass_wall"
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base, glass)).toBe(false)
			local window = table.clone(base)
			window.itemId = "window_wall"
			window.tall = 12
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base, window)).toBe(false)
			local door = table.clone(base)
			door.itemId = "doorway"
			door.tall = 10
			expect(BuildGrid.holdsUp(params, catalog, occupancy, base, door)).toBe(true)
		end)

		it("won't undo a wall's placing or moving while something stands on it", function()
			local base = placed("wall", 10, 10)
			local onTop = placed("wall", 10, 10, { lift = 10 })
			local layout = { base, onTop }
			local context = contextFor(layout, nil)
			local placing: BuildGrid.UndoStep = {
				kind = "place",
				before = {},
				after = { table.clone(base) },
				paid = { 15 },
				cash = 0,
			}
			local plan, reason = BuildGrid.undoPlan(params, catalog, context, layout, placing, 200)
			expect(plan).toBeNil()
			expect(reason).toBe("CantUndo")
			local was = table.clone(base)
			was.x = 30
			local moving: BuildGrid.UndoStep = {
				kind = "move",
				before = { was },
				after = { table.clone(base) },
				paid = {},
				cash = 0,
			}
			plan, reason = BuildGrid.undoPlan(params, catalog, context, layout, moving, 200)
			expect(plan).toBeNil()
			expect(reason).toBe("CantUndo")
			-- The piece on top itself undoes fine.
			local topPlacing: BuildGrid.UndoStep = {
				kind = "place",
				before = {},
				after = { table.clone(onTop) },
				paid = { 15 },
				cash = 0,
			}
			expect(BuildGrid.undoPlan(params, catalog, context, layout, topPlacing, 200)).toBeTruthy()
		end)

		it("puts a move undone back as tall and as high as it was", function()
			local wall = placed("wall", 10, 10, { tall = 13 })
			local layout = { wall }
			local was = table.clone(wall)
			was.x, was.tall = 30, 15
			local step: BuildGrid.UndoStep = {
				kind = "move",
				before = { was },
				after = { table.clone(wall) },
				paid = {},
				cash = 0,
			}
			local plan = BuildGrid.undoPlan(params, catalog, contextFor(layout, nil), layout, step, 200)
			expect(plan).toBeTruthy()
			if plan then
				expect(plan.restore[1].x).toBe(30)
				expect(plan.restore[1].tall).toBe(15)
			end
		end)
	end)

	describe("lights and decor over a wall (D-053)", function()
		it("hang over a wall whose top is under them", function()
			local wall = placed("wall", 10, 10)
			expect(verdict({ wall }, nil, placed("poster", 10, 10, { lift = 10 }))).toBe("ok")
			expect(verdict({ wall }, nil, placed("poster", 10, 10, { lift = 8 }))).toBe("Overlap")
			local low = placed("wall", 20, 10, { tall = 6 })
			expect(verdict({ low }, nil, placed("lamp", 20, 10, { lift = 7 }))).toBe("ok")
		end)

		it("hang over a wall under a floor too, which keeps its own height then", function()
			local wall = placed("wall", 10, 10)
			local poster = placed("poster", 10, 10, { lift = 10 })
			local laidOver = upperWith({ rect(0, 0, 32, 32) })
			expect(verdict({ wall }, laidOver, poster)).toBe("ok")
			expect(drawn({ wall, poster }, laidOver, wall)).toBe(nil) -- its own 10
			expect(verdict({ wall }, laidOver, placed("poster", 10, 10, { lift = 8 }))).toBe("Overlap")
		end)

		it("keep a wall from going in under them taller than they hang", function()
			local poster = placed("poster", 10, 10, { lift = 10 })
			expect(verdict({ poster }, nil, placed("wall", 10, 10))).toBe("ok")
			expect(verdict({ poster }, nil, placed("wall", 10, 10, { tall = 12 }))).toBe("Overlap")
			-- Under a laid floor it keeps its own height under the poster.
			local laidOver = upperWith({ rect(0, 0, 32, 32) })
			expect(verdict({ poster }, laidOver, placed("wall", 10, 10))).toBe("ok")
			expect(verdict({ poster }, laidOver, placed("wall", 10, 10, { tall = 12 }))).toBe("Overlap")
		end)
	end)

	describe("pointing at a wall in build mode (D-053)", function()
		it("finds the wall piece standing at a square, and its top", function()
			local base = placed("wall", 10, 10, { tall = 12 })
			local onTop = placed("pillar", 12, 10, { lift = 12 })
			local seat = placed("seat", 20, 20)
			local context = contextFor({ base, onTop, seat }, nil)
			local under, top = BuildGrid.stackTargetAt(params, catalog, context, 12, 10, 0, nil)
			expect(under and under.placedId).toBe(base.placedId)
			expect(top).toBe(12)
			expect(BuildGrid.stackTargetAt(params, catalog, context, 20, 20, 0, nil)).toBeNil() -- a seat
			expect(BuildGrid.stackTargetAt(params, catalog, context, 40, 40, 0, nil)).toBeNil() -- nothing
			expect(BuildGrid.stackTargetAt(params, catalog, context, 12, 10, 0, base.placedId)).toBeNil()
			expect(BuildGrid.stackTargetAt(params, catalog, context, -1, 10, 0, nil)).toBeNil()
		end)

		it("sits a piece on the wall, turned along it and slid to fit", function()
			local wallRect = rect(10, 10, 14, 11) -- a wall along x
			-- The same wall: right on it, whatever the turn asked.
			local x, z, turn = BuildGrid.stackSpot(def("wall"), wallRect, 0, 13, 10)
			expect({ x, z, turn }).toEqual({ 10, 10, 0 })
			x, z, turn = BuildGrid.stackSpot(def("wall"), wallRect, 1, 11, 10)
			expect({ x, z, turn }).toEqual({ 10, 10, 2 })
			-- A pillar: on the square aimed at.
			x, z = BuildGrid.stackSpot(def("pillar"), wallRect, 0, 12, 10)
			expect({ x, z }).toEqual({ 12, 10 })
			-- A short wall at the end: slid back onto the wall.
			x, z = BuildGrid.stackSpot(def("wall_short"), wallRect, 0, 13, 10)
			expect({ x, z }).toEqual({ 12, 10 })
			-- A wall on a short wall doesn't fit either way.
			expect(BuildGrid.stackSpot(def("wall"), rect(10, 10, 12, 11), 0, 11, 10)).toBeNil()
		end)
	end)

	describe("saves (D-053, save v12)", function()
		it("keeps heights and pieces on top, whatever the order they were saved in", function()
			local base = placed("wall", 10, 10, { tall = 12 })
			local onTop = placed("glass_wall", 10, 10, { lift = 12 })
			local saved = { onTop, base } -- the piece on top first
			local clean = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200)
			expect(#clean).toBe(2)
			local byId: { [number]: Placement } = {}
			for _, entry in clean do
				byId[entry.placedId] = entry
			end
			expect(byId[base.placedId].tall).toBe(12)
			expect(byId[onTop.placedId].lift).toBe(12)
		end)

		it("loads a piece on top and lights over walls built before a floor was laid over them", function()
			-- Found in the Studio test: built in the open, then Floor 2 laid
			-- over it all. Each loads back as it was, in any saved order.
			local base = placed("wall", 10, 10)
			local onTop = placed("glass_wall", 10, 10, { lift = 10 })
			local hungFirst = placed("poster", 20, 10, { lift = 10 })
			local under = placed("wall", 20, 10)
			local wall = placed("wall", 30, 10)
			local hungAfter = placed("poster", 30, 10, { lift = 10 })
			local laidOver = upperWith({ rect(0, 0, 32, 32) })
			local saved = { onTop, base, hungFirst, under, wall, hungAfter }
			local clean = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200, nil, laidOver)
			expect(#clean).toBe(6)
			local byId: { [number]: Placement } = {}
			for _, entry in clean do
				byId[entry.placedId] = entry
			end
			expect(byId[onTop.placedId].lift).toBe(10)
			expect(byId[hungFirst.placedId].lift).toBe(10)
			expect(byId[hungAfter.placedId].lift).toBe(10)
			expect(drawn(clean, laidOver, byId[base.placedId])).toBe(nil) -- its own 10
			expect(drawn(clean, laidOver, byId[onTop.placedId])).toBe(15 - 10)
		end)

		it("puts a piece whose wall is gone back on the floor, and drops bad heights", function()
			local orphan = placed("wall", 10, 10, { lift = 10 })
			local junk = placed("wall", 20, 20, { tall = 40 })
			local fraction = placed("wall", 30, 20, { tall = 12.5 })
			local text = placed("wall", 40, 20)
			local raw = text :: any
			raw.tall = "15"
			local clean = BuildGrid.sanitize(
				params,
				catalog,
				{ orphan, junk, fraction, text },
				allLand(),
				{},
				200
			)
			expect(#clean).toBe(4)
			for _, entry in clean do
				expect(entry.lift).toBeNil()
				expect(entry.tall).toBeNil()
			end
		end)

		it("copies a wall up a floor as tall, but never the piece on top of it", function()
			local base = placed("wall", 10, 10, { tall = 12 })
			local onTop = placed("pillar", 10, 10, { lift = 12 })
			local room: { [number]: boolean } = { [10 * params.cols + 10] = true }
			local up = BuildGrid.wallsUp(params, catalog, { base, onTop }, 1, room, 10)
			expect(#up).toBe(1)
			expect(up[1].itemId).toBe("wall")
			expect(up[1].tall).toBe(12)
			expect(up[1].level).toBe(1)
		end)
	end)

	describe("how tall it is drawn (BuildCatalog.wallHeight)", function()
		it("fills a piece on top up to the floor over it or the top of its floor", function()
			expect(BuildCatalog.wallHeight(0, nil, 10)).toBe(6)
			expect(BuildCatalog.wallHeight(0, "level", 10)).toBe(6)
			expect(BuildCatalog.wallHeight(0, "room", 10)).toBe(5)
			expect(BuildCatalog.wallHeight(0, nil, nil, 15)).toBe(15)
			expect(BuildCatalog.wallHeight(0, nil, nil, nil)).toBe(nil)
			-- Never shorter than its model draws right.
			expect(BuildCatalog.wallHeight(0, "room", 13, nil, 3)).toBe(3)
			expect(BuildCatalog.wallHeight(0, nil, nil, nil, 3)).toBe(nil)
		end)
	end)

	describe("swaps keep the height (D-031 with D-053)", function()
		it("swaps a wall piece in as tall as the old one where it can be", function()
			local wall = placed("wall", 10, 10, { tall = 12 })
			expect(BuildGrid.canSwap(catalog, tools, wall, "glass_wall")).toBe(true)
			expect(BuildGrid.isTall(def("glass_wall"), wall.tall, wall.lift)).toBe(true)
			local short = placed("wall", 20, 10, { tall = 5 })
			expect(BuildGrid.isTall(def("window_wall"), short.tall, short.lift)).toBe(false) -- own 10 then
		end)
	end)
end
