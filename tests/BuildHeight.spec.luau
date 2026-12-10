--!strict
-- The building pass (D-049, docs/22-BUILDING-PASS.md): walls that stack
-- floor after floor (BuildGrid.floats, BuildGrid.wallReach,
-- BuildCatalog.wallHeight) and lights and decor at a height the player
-- picks (`lift`), up where guests walk under them (overhead).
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

-- Floor 2 and Floor 3 (levels 1 and 2) unlocked over the four tiles at
-- x 0-31, z 0-31, with floor laid on `laid` areas ({ level, rect }) only.
local function upperWith(laid: { { level: number, rect: Rect } }): BuildGrid.Upper
	local land: { [string]: boolean } = {}
	for level = 1, 2 do
		for _, tile in { { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 } } do
			land[BuildGrid.upperKey(tile[1], tile[2], level)] = true
		end
	end
	local areas: { BuildGrid.LaidArea } = {}
	for _, entry in laid do
		table.insert(areas, { level = entry.level, rects = { entry.rect } })
	end
	return { land = land, top = 3, bottom = nil, laid = BuildGrid.laidCells(params, areas) }
end

local function contextFor(layout: { Placement }, upper: BuildGrid.Upper?): BuildGrid.Context
	return {
		owned = allLand(),
		occupancy = BuildGrid.occupancy(params, catalog, layout),
		reserved = {},
		upper = upper,
	}
end

local nextId = 700
local function placed(
	itemId: string,
	x: number,
	z: number,
	rotation: number?,
	level: number?,
	lift: number?
): Placement
	nextId += 1
	return {
		placedId = nextId,
		itemId = itemId,
		x = x,
		z = z,
		rotation = rotation or 0,
		level = level,
		lift = lift,
	}
end

local function verdict(layout: { Placement }, upper: BuildGrid.Upper?, placement: Placement): string
	local ok, reason = BuildGrid.check(params, catalog, contextFor(layout, upper), placement, nil)
	return if ok then "ok" else reason or "?"
end

local function def(id: string): BuildCatalog.ItemDef
	for _, entry in BuildCatalog.items do
		if entry.id == id then
			return entry
		end
	end
	error(`no item {id}`)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("which items go up and down (D-049)", function()
		it("lets every light and decor item, and the speaker, be raised", function()
			for _, entry in BuildCatalog.items do
				local liftable = entry.category == "Lights"
					or entry.category == "Decor"
					or entry.id == "speaker"
				expect(BuildGrid.canLift(entry)).toBe(liftable)
			end
			expect(BuildGrid.canLift(def("wall"))).toBe(false)
			expect(BuildGrid.canLift(def("seat"))).toBe(false)
			expect(BuildGrid.canLift(def("screen"))).toBe(false)
		end)

		it("keeps each one between its floor and the floor above", function()
			local room = BuildCatalog.settings.levelHeight - BuildCatalog.settings.slabThickness
			for _, entry in BuildCatalog.items do
				local low, high = entry.liftMin, entry.liftMax
				if low ~= nil and high ~= nil then
					expect(low <= 0 and high >= 0).toBe(true)
					expect((entry.bottom or 0) + low >= 0).toBe(true) -- never into the floor
					expect(entry.height + high <= room).toBe(true) -- never into the ceiling
					expect(low % 1 == 0 and high % 1 == 0).toBe(true)
				end
			end
			-- A lamp stands on the floor: up 7 studs at most (8 tall, a 15-stud room).
			expect(def("lamp").liftMin).toBe(0)
			expect(def("lamp").liftMax).toBe(7)
			-- A ticket sign hangs at 6 studs: down to the floor, or up 7 more.
			expect(def("sign_tickets").liftMin).toBe(-6)
			expect(def("sign_tickets").liftMax).toBe(7)
		end)

		it("takes whole studs in range, and nothing for what can't move", function()
			expect(BuildGrid.isLift(def("lamp"), nil)).toBe(true)
			expect(BuildGrid.isLift(def("lamp"), 0)).toBe(true)
			expect(BuildGrid.isLift(def("lamp"), 3)).toBe(true)
			expect(BuildGrid.isLift(def("lamp"), 7)).toBe(true)
			expect(BuildGrid.isLift(def("lamp"), 8)).toBe(false)
			expect(BuildGrid.isLift(def("lamp"), -1)).toBe(false)
			expect(BuildGrid.isLift(def("lamp"), 2.5)).toBe(false)
			expect(BuildGrid.isLift(def("lamp"), "3")).toBe(false)
			expect(BuildGrid.isLift(def("lamp"), 0 / 0)).toBe(false)
			expect(BuildGrid.isLift(def("lamp"), math.huge)).toBe(false)
			expect(BuildGrid.isLift(def("sign_tickets"), -6)).toBe(true)
			expect(BuildGrid.isLift(def("wall"), 0)).toBe(true)
			-- D-053: a wall piece sits on top of another, from 1 stud up with
			-- room for itself under the top of its floor; a doorway stays down.
			expect(BuildGrid.isLift(def("wall"), 2)).toBe(true)
			expect(BuildGrid.isLift(def("wall"), 15)).toBe(false)
			expect(BuildGrid.isLift(def("doorway"), 2)).toBe(false)
			expect(verdict({}, nil, placed("wall", 10, 10, 0, nil, 2))).toBe("NotOnWall")
			expect(verdict({}, nil, placed("doorway", 10, 10, 0, nil, 2))).toBe("Invalid")
			expect(verdict({}, nil, placed("lamp", 10, 10, 0, nil, 9))).toBe("Invalid")
			expect(verdict({}, nil, placed("lamp", 10, 10, 0, nil, 4))).toBe("ok")
		end)

		it("puts what hangs 7 studs up or more overhead", function()
			local sign = def("sign_tickets") -- its board's lowest edge: 6 studs
			expect(BuildGrid.isOverhead(sign, placed("sign_tickets", 4, 4))).toBe(false)
			expect(BuildGrid.isOverhead(sign, placed("sign_tickets", 4, 4, 0, nil, 1))).toBe(true)
			expect(BuildGrid.isOverhead(def("lamp"), placed("lamp", 4, 4, 0, nil, 6))).toBe(false)
			expect(BuildGrid.isOverhead(def("lamp"), placed("lamp", 4, 4, 0, nil, 7))).toBe(true)
			local low, top = BuildGrid.spanOf(sign, placed("sign_tickets", 4, 4, 0, nil, 2))
			expect(low).toBe(8)
			expect(top).toBe(10)
			-- D-053: a wall reaches as high as it stands (it grows to a ceiling
			-- only with nothing over it, BuildGrid.wallReach).
			local _, wallTop = BuildGrid.spanOf(def("wall"), placed("wall", 4, 4))
			expect(wallTop).toBe(10)
		end)
	end)

	describe("overhead items (D-049)", function()
		it("hangs over seats, lines and kept-clear squares, but not over walls", function()
			local seat = placed("seat", 10, 10)
			local wall = placed("wall", 20, 10)
			local layout = { seat, wall }
			expect(verdict(layout, nil, placed("sign_tickets", 10, 10, 0, nil, 1))).toBe("ok") -- over the seat
			expect(verdict(layout, nil, placed("sign_tickets", 10, 10))).toBe("Overlap") -- at 6 studs it clips it
			expect(verdict(layout, nil, placed("sign_tickets", 20, 10, 0, nil, 3))).toBe("Overlap") -- the wall
			expect(verdict(layout, nil, placed("lamp", 10, 10, 0, nil, 7))).toBe("ok")
		end)

		it("keeps one overhead item to a square", function()
			local layout = { placed("sign_tickets", 10, 10, 0, nil, 2) }
			expect(verdict(layout, nil, placed("exit_sign", 10, 10, 0, nil, 4))).toBe("Overlap")
			expect(verdict(layout, nil, placed("exit_sign", 12, 10, 0, nil, 4))).toBe("ok")
		end)

		it("lets only what stays under it go under it", function()
			local layout = { placed("sign_tickets", 10, 10, 0, nil, 1) } -- 7 to 9 studs up
			expect(verdict(layout, nil, placed("seat", 10, 10))).toBe("ok") -- 3 tall
			expect(verdict(layout, nil, placed("lamp", 10, 10))).toBe("Overlap") -- 8 tall
			expect(verdict(layout, nil, placed("pillar", 10, 10))).toBe("Overlap") -- up to the ceiling
			local higher = { placed("sign_tickets", 10, 10, 0, nil, 2) } -- 8 to 10 studs up
			expect(verdict(higher, nil, placed("lamp", 10, 10))).toBe("ok")
		end)

		it("keeps overhead items out of the occupied and line maps", function()
			local sign = placed("sign_tickets", 10, 10, 0, nil, 1)
			local lamp = placed("lamp", 30, 30)
			local occupancy = BuildGrid.occupancy(params, catalog, { sign, lamp })
			local at = BuildGrid.cellIndex(params, 10, 10)
			expect(occupancy.overhead[at]).toBe(sign.placedId)
			expect(occupancy.items[at]).toBe(nil)
			expect(occupancy.lows[sign.placedId]).toBe(7)
			expect(occupancy.items[BuildGrid.cellIndex(params, 30, 30)]).toBe(lamp.placedId)
			expect(occupancy.tops[lamp.placedId]).toBe(8)
			local blocked = BuildGrid.blockedForGuests(params, catalog, { sign, lamp }, occupancy, nil, nil)
			expect(blocked[at]).toBe(nil) -- guests walk under it
			expect(blocked[BuildGrid.cellIndex(params, 30, 30)]).toBe(true)
		end)

		it("keeps stairwells open", function()
			local upper = upperWith({ { level = 1, rect = rect(0, 0, 32, 32) } })
			local stairs = placed("stairs", 4, 20) -- climbs from z 27 to z 20, onto Floor 2
			expect(verdict({}, upper, stairs)).toBe("ok")
			-- Over the stairs, on their own floor: they reach the ceiling.
			expect(verdict({ stairs }, upper, placed("sign_tickets", 4, 24, 0, nil, 3))).toBe("Overlap")
			-- In the stairwell on the floor above.
			expect(verdict({ stairs }, upper, placed("lamp", 5, 22, 0, 1, 7))).toBe("BlocksStairs")
			-- Stairs can't go in under one either.
			local sign = placed("sign_tickets", 4, 22, 0, 1, 7)
			expect(verdict({ sign }, upper, placed("stairs", 4, 20))).toBe("BlocksStairs")
		end)

		it("rotates, copies and saves the height with the item", function()
			local sign = placed("sign_tickets", 10, 10, 0, nil, 3)
			expect(BuildGrid.rotatedInPlace(def("sign_tickets"), sign, 1).lift).toBe(3)
			local saved = {
				{ placedId = 1, itemId = "sign_tickets", x = 10, z = 10, rotation = 0, lift = 3 },
				{ placedId = 2, itemId = "lamp", x = 20, z = 10, rotation = 0, lift = 40 }, -- too high now
				{ placedId = 3, itemId = "wall", x = 30, z = 10, rotation = 0, lift = 2 }, -- walls don't move
				{ placedId = 4, itemId = "plant", x = 40, z = 10, rotation = 0, lift = 0 },
				{ placedId = 5, itemId = "plant", x = 44, z = 10, rotation = 0, lift = "up" },
			}
			local clean = BuildGrid.sanitize(params, catalog, saved, allLand(), {}, 200)
			expect(#clean).toBe(5)
			expect(clean[1].lift).toBe(3)
			expect(clean[2].lift).toBe(nil) -- back down, kept
			expect(clean[3].lift).toBe(nil)
			expect(clean[4].lift).toBe(nil)
			expect(clean[5].lift).toBe(nil)
		end)
	end)

	describe("walls across floors (D-049)", function()
		it("lets wall pieces, lights and decor stand upstairs with no floor laid", function()
			local upper = upperWith({})
			expect(verdict({}, upper, placed("wall", 6, 4, 0, 1))).toBe("ok")
			expect(verdict({}, upper, placed("doorway", 6, 8, 0, 1))).toBe("ok")
			expect(verdict({}, upper, placed("pillar", 12, 4, 0, 1))).toBe("ok")
			expect(verdict({}, upper, placed("sign_snacks", 12, 6, 0, 1, 2))).toBe("ok")
			expect(verdict({}, upper, placed("plant", 14, 6, 0, 1))).toBe("ok")
			expect(verdict({}, upper, placed("seat", 2, 2, 0, 1))).toBe("FloorNotLaid")
			expect(verdict({}, upper, placed("wall_half", 2, 12, 0, 1))).toBe("FloorNotLaid") -- not to the ceiling
			expect(verdict({}, upper, placed("carpet", 2, 14, 0, 1))).toBe("FloorNotLaid")
			expect(verdict({}, upper, placed("wall", 40, 4, 0, 1))).toBe("NeedsFloor") -- not unlocked
			expect(BuildGrid.floats(def("wall"))).toBe(true)
			expect(BuildGrid.floats(def("lamp"))).toBe(true)
			expect(BuildGrid.floats(def("seat"))).toBe(false)
		end)

		it("stacks a wall on the one below, floor after floor", function()
			local upper = upperWith({})
			local ground = placed("wall", 6, 4)
			local middle = placed("wall", 6, 4, 0, 1)
			local layout = { ground, middle }
			expect(verdict({ ground }, upper, middle)).toBe("ok")
			expect(verdict(layout, upper, placed("wall", 6, 4, 0, 2))).toBe("ok")
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			-- The ground piece reaches up to the one on it; that one has nothing on it.
			expect(BuildGrid.wallReach(params, upper, occupancy, def("wall"), ground)).toBe("level")
			expect(BuildGrid.wallReach(params, upper, occupancy, def("wall"), middle)).toBe(nil)
			-- Alone, it is its own height; nothing else reaches.
			local alone = BuildGrid.occupancy(params, catalog, { ground })
			expect(BuildGrid.wallReach(params, upper, alone, def("wall"), ground)).toBe(nil)
			expect(BuildGrid.wallReach(params, upper, nil, def("wall"), ground)).toBe(nil)
			expect(BuildGrid.wallReach(params, upper, occupancy, def("seat"), placed("seat", 6, 4))).toBe(nil)
			-- Half under it is enough: a short piece on a long one.
			local short = placed("wall_short", 6, 4, 0, 1)
			local half = BuildGrid.occupancy(params, catalog, { ground, short })
			expect(BuildGrid.wallReach(params, upper, half, def("wall"), ground)).toBe("level")
		end)

		it("draws a wall to the floor laid over it before the wall on top", function()
			local ground = placed("wall", 6, 4)
			local middle = placed("wall", 6, 4, 0, 1)
			local laid = upperWith({ { level = 1, rect = rect(0, 0, 16, 16) } })
			local occupancy = BuildGrid.occupancy(params, catalog, { ground, middle })
			expect(BuildGrid.wallReach(params, laid, occupancy, def("wall"), ground)).toBe("room")
			expect(BuildGrid.wallReach(params, laid, occupancy, def("wall"), placed("wall", 6, 4, 0, -1))).toBe(
				"room"
			)
		end)

		it("measures each reach in studs", function()
			expect(BuildCatalog.wallHeight(0, "room")).toBe(15) -- under a 1-stud floor
			expect(BuildCatalog.wallHeight(0, "level")).toBe(16) -- right up to the wall on top
			expect(BuildCatalog.wallHeight(-1, "room")).toBe(16 - BuildCatalog.settings.groundThickness)
			expect(BuildCatalog.wallHeight(0, nil)).toBe(nil)
		end)

		it("takes up a floor from under walls, lights and decor, not seats", function()
			local upper = upperWith({ { level = 1, rect = rect(0, 0, 16, 16) } })
			local context = contextFor({ placed("wall", 6, 4, 0, 1), placed("lamp", 2, 8, 0, 1) }, upper)
			local ok = BuildGrid.checkErase(params, context, 1, { rect(0, 0, 16, 16) })
			expect(ok).toBe(true)
			local seated = contextFor({ placed("seat", 2, 2, 0, 1) }, upper)
			local okSeat, reason = BuildGrid.checkErase(params, seated, 1, { rect(0, 0, 16, 16) })
			expect(okSeat).toBe(false)
			expect(reason).toBe("FloorInUse")
		end)
	end)
end
