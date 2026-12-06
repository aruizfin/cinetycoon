--!strict
-- Guests' walks over floors joined by stairs (GuestPath's floors part,
-- docs/16-FLOORS.md slice F2).
local TestKit = require("./TestKit")
local GuestPath = require("../src/shared/Logic/GuestPath")

type Cell = GuestPath.Cell
type Grid = GuestPath.Grid
type Spot = GuestPath.Spot
type Stair = GuestPath.Stair

-- A grid drawn as text: "#" is blocked, anything else is open. Line 1 is
-- z = 0, character 1 is x = 0.
local function draw(lines: { string }): Grid
	local blocked: { [number]: boolean } = {}
	local cols = #lines[1]
	for z, line in lines do
		assert(#line == cols, "every line needs the same length")
		for x = 1, cols do
			if string.sub(line, x, x) == "#" then
				blocked[(z - 1) * cols + (x - 1)] = true
			end
		end
	end
	return { cols = cols, rows = #lines, blocked = blocked }
end

local function spot(level: number, x: number, z: number): Spot
	return { level = level, x = x, z = z }
end

local function stair(level: number, lowX: number, lowZ: number, highX: number, highZ: number): Stair
	return { level = level, low = { x = lowX, z = lowZ }, high = { x = highX, z = highZ }, length = 8 }
end

-- The ground with a stair's cells (x 3 to 5, z 2 to 5) blocked: its low
-- end faces z 6, so a guest steps on at (4, 6).
local GROUND = {
	"..........",
	"..........",
	"...###....",
	"...###....",
	"...###....",
	"...###....",
	"..........",
	"..........",
}
-- The floor above, open over the stair's cells (the stairwell): a guest
-- steps off at (4, 1).
local UPSTAIRS = {
	"..........",
	"..........",
	"...###....",
	"...###....",
	"...###....",
	"...###....",
	"..........",
	"..........",
}

local function twoFloors(): GuestPath.Floors
	return GuestPath.floorsOf({ [0] = draw(GROUND), [1] = draw(UPSTAIRS) }, { stair(0, 4, 6, 4, 1) })
end

-- Index of the first spot equal to `wanted`, or nil.
local function find(spots: { Spot }, wanted: Spot): number?
	for index, s in spots do
		if s.level == wanted.level and s.x == wanted.x and s.z == wanted.z then
			return index
		end
	end
	return nil
end

-- Every straight leg of the walk on one level keeps clear of what is built
-- (the legs onto and off a stair are the climb itself, not checked).
local function legsAreClear(floors: GuestPath.Floors, from: Spot, spots: { Spot }, to: Spot): boolean
	local points: { Spot } = { from }
	for _, s in spots do
		table.insert(points, s)
	end
	table.insert(points, to)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		if a.level == b.level then
			local grid = floors.grids[a.level]
			local blockedEnd = not GuestPath.isOpen(grid, b.x, b.z) or not GuestPath.isOpen(grid, a.x, a.z)
			if
				not blockedEnd and not GuestPath.clearLine(grid, { x = a.x, z = a.z }, { x = b.x, z = b.z })
			then
				return false
			end
		end
	end
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("GuestPath.stairsBetween", function()
		it("takes no stairs on one floor where the walk joins up", function()
			local floors = twoFloors()
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 0), spot(0, 9, 7))).toEqual({})
			-- ...also in a cinema with no stairs at all.
			local flat = GuestPath.floorsOf({ [0] = draw(GROUND) }, {})
			expect(GuestPath.stairsBetween(flat, spot(0, 0, 0), spot(0, 9, 7))).toEqual({})
		end)

		it("goes up the stair to the floor above", function()
			local floors = twoFloors()
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 7), spot(1, 9, 0))).toEqual({
				{ stair = 1, up = true },
			})
		end)

		it("comes down it the other way", function()
			local floors = twoFloors()
			expect(GuestPath.stairsBetween(floors, spot(1, 9, 7), spot(0, 0, 0))).toEqual({
				{ stair = 1, up = false },
			})
		end)

		it("is nil when no stair joins the floors", function()
			local floors = GuestPath.floorsOf({ [0] = draw(GROUND), [1] = draw(UPSTAIRS) }, {})
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 0), spot(1, 0, 0))).toBeNil()
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 0), spot(2, 0, 0))).toBeNil() -- no such floor
		end)

		it("picks the stair that makes the shorter walk", function()
			-- A second stair at the far right: low end (9, 6), arriving at (9, 1).
			local floors = GuestPath.floorsOf(
				{ [0] = draw(GROUND), [1] = draw(UPSTAIRS) },
				{ stair(0, 4, 6, 4, 1), stair(0, 9, 6, 9, 1) }
			)
			expect(GuestPath.stairsBetween(floors, spot(0, 9, 7), spot(1, 9, 0))).toEqual({
				{ stair = 2, up = true },
			})
			expect(GuestPath.stairsBetween(floors, spot(0, 3, 7), spot(1, 3, 0))).toEqual({
				{ stair = 1, up = true },
			})
		end)

		it("counts a stair's length: a long one loses to a short walk", function()
			local long = stair(0, 9, 6, 9, 1)
			long.length = 100
			local floors = GuestPath.floorsOf(
				{ [0] = draw(GROUND), [1] = draw(UPSTAIRS) },
				{ stair(0, 4, 6, 4, 1), long }
			)
			expect(GuestPath.stairsBetween(floors, spot(0, 9, 7), spot(1, 9, 0))).toEqual({
				{ stair = 1, up = true },
			})
		end)

		it("climbs two stairs to the third floor", function()
			local floors = GuestPath.floorsOf(
				{ [0] = draw(GROUND), [1] = draw(UPSTAIRS), [2] = draw(UPSTAIRS) },
				{ stair(0, 4, 6, 4, 1), stair(1, 8, 6, 8, 1) }
			)
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 7), spot(2, 0, 0))).toEqual({
				{ stair = 1, up = true },
				{ stair = 2, up = true },
			})
		end)

		it("goes up and back down to cross a floor a wall cuts in two", function()
			local cut = {
				".....#.....",
				".....#.....",
				".....#.....",
				".....#.....",
			}
			local floors = GuestPath.floorsOf({
				[0] = draw(cut),
				[1] = draw({ "...........", "...........", "...........", "..........." }),
			}, { stair(0, 1, 3, 1, 0), stair(0, 9, 3, 9, 0) })
			expect(GuestPath.stairsBetween(floors, spot(0, 0, 3), spot(0, 10, 3))).toEqual({
				{ stair = 1, up = true },
				{ stair = 2, up = false },
			})
		end)
	end)

	describe("GuestPath.cornersOver", function()
		it("is the plain corners on one floor", function()
			local floors = twoFloors()
			local over = GuestPath.cornersOver(floors, spot(0, 4, 0), spot(0, 4, 7))
			local plain = GuestPath.cornersOver(floors, spot(0, 4, 0), spot(0, 4, 7))
			local corners = GuestPath.corners(floors.grids[0], { x = 4, z = 0 }, { x = 4, z = 7 })
			expect(#over).toBe(#corners)
			expect(#corners > 0).toBe(true) -- the stair is in the way
			for index, corner in corners do
				expect(over[index]).toEqual({ level = 0, x = corner.x, z = corner.z })
			end
			expect(plain).toEqual(over)
		end)

		it("walks to the stair, steps off upstairs, then on", function()
			local floors = twoFloors()
			local from, to = spot(0, 0, 7), spot(1, 9, 0)
			local walk = GuestPath.cornersOver(floors, from, to)
			local on = find(walk, spot(0, 4, 6))
			local off = find(walk, spot(1, 4, 1))
			expect(on ~= nil and off == on + 1).toBe(true)
			for index, s in walk do
				expect(s.level).toBe(if on and index <= on then 0 else 1)
			end
			expect(legsAreClear(floors, from, walk, to)).toBe(true)
		end)

		it("comes down: steps on upstairs and off at the bottom", function()
			local floors = twoFloors()
			local from, to = spot(1, 9, 7), spot(0, 0, 0)
			local walk = GuestPath.cornersOver(floors, from, to)
			local on = find(walk, spot(1, 4, 1))
			local off = find(walk, spot(0, 4, 6))
			expect(on ~= nil and off == on + 1).toBe(true)
			expect(legsAreClear(floors, from, walk, to)).toBe(true)
		end)

		it("is empty when no stair leads there (the guest heads straight on)", function()
			local floors = GuestPath.floorsOf({ [0] = draw(GROUND), [1] = draw(UPSTAIRS) }, {})
			expect(GuestPath.cornersOver(floors, spot(0, 0, 0), spot(1, 9, 7))).toEqual({})
		end)

		it("reaches a seat upstairs from the open cell next to it", function()
			local upstairs = table.clone(UPSTAIRS)
			upstairs[8] = "........#." -- a seat at (8, 7)
			local floors = GuestPath.floorsOf(
				{ [0] = draw(GROUND), [1] = draw(upstairs) },
				{ stair(0, 4, 6, 4, 1) }
			)
			local walk = GuestPath.cornersOver(floors, spot(0, 0, 7), spot(1, 8, 7))
			expect(find(walk, spot(1, 4, 1)) ~= nil).toBe(true)
		end)
	end)

	describe("GuestPath.stillClearOver", function()
		-- The spots a guest still has ahead: the corners, then where they go.
		local function ahead(walk: { Spot }, to: Spot): { Spot }
			local points = table.clone(walk)
			table.insert(points, to)
			return points
		end

		it("is clear for a walk just planned, up the stair and on", function()
			local floors = twoFloors()
			local from, to = spot(0, 0, 7), spot(1, 9, 0)
			local points = ahead(GuestPath.cornersOver(floors, from, to), to)
			expect(GuestPath.stillClearOver(floors, from, points)).toBe(true)
		end)

		it("isn't once the stair is sold", function()
			local floors = twoFloors()
			local from, to = spot(0, 0, 7), spot(1, 9, 0)
			local points = ahead(GuestPath.cornersOver(floors, from, to), to)
			local sold = GuestPath.floorsOf(floors.grids, {})
			expect(GuestPath.stillClearOver(sold, from, points)).toBe(false)
		end)

		it("isn't once the stair is moved, coming down either", function()
			local floors = twoFloors()
			local from, to = spot(1, 9, 7), spot(0, 0, 0)
			local points = ahead(GuestPath.cornersOver(floors, from, to), to)
			expect(GuestPath.stillClearOver(floors, from, points)).toBe(true)
			local moved = GuestPath.floorsOf(floors.grids, { stair(0, 8, 6, 8, 1) })
			expect(GuestPath.stillClearOver(moved, from, points)).toBe(false)
		end)

		it("isn't when something is built across a leg upstairs", function()
			local floors = twoFloors()
			local from, to = spot(0, 0, 7), spot(1, 9, 0)
			local points = ahead(GuestPath.cornersOver(floors, from, to), to)
			local walled = table.clone(UPSTAIRS)
			for z = 1, #walled do
				walled[z] = string.sub(walled[z], 1, 7) .. "#" .. string.sub(walled[z], 9)
			end
			local after = GuestPath.floorsOf({ [0] = draw(GROUND), [1] = draw(walled) }, floors.stairs)
			expect(GuestPath.stillClearOver(after, from, points)).toBe(false)
		end)

		it("checks a walk on one floor as stillClear does", function()
			local floors = twoFloors()
			local grid = floors.grids[0]
			local wall = { level = 0, x = 4, z = 4 } -- inside the stair's cells
			expect(GuestPath.stillClearOver(floors, spot(0, 0, 0), { spot(0, 9, 7) })).toBe(
				GuestPath.stillClear(grid, { x = 0, z = 0 }, { { x = 9, z = 7 } })
			)
			expect(GuestPath.stillClearOver(floors, spot(0, 4, 0), { spot(0, 4, 7) })).toBe(false)
			-- Ending on a blocked cell (a seat) counts from the open cell nearest it.
			expect(GuestPath.stillClearOver(floors, spot(0, 9, 4), { wall })).toBe(true)
		end)
	end)

	describe("GuestPath.reachableOver", function()
		it("reaches the floor above through a stair", function()
			local floors = twoFloors()
			local reach = GuestPath.reachableOver(floors, spot(0, 0, 0))
			expect(GuestPath.canReachOver(floors, reach, spot(1, 9, 7))).toBe(true)
			expect(GuestPath.canReachOver(floors, reach, spot(0, 9, 7))).toBe(true)
		end)

		it("doesn't reach a floor no stair joins", function()
			local floors = GuestPath.floorsOf({ [0] = draw(GROUND), [1] = draw(UPSTAIRS) }, {})
			local reach = GuestPath.reachableOver(floors, spot(0, 0, 0))
			expect(GuestPath.canReachOver(floors, reach, spot(1, 9, 7))).toBe(false)
			expect(GuestPath.canReachOver(floors, reach, spot(2, 0, 0))).toBe(false) -- no such floor
		end)

		it("doesn't reach upstairs when the stair's bottom is walled off", function()
			local ground = table.clone(GROUND)
			ground[6] = "..######.."
			ground[7] = "..#....#.."
			ground[8] = "..######.."
			local floors = GuestPath.floorsOf(
				{ [0] = draw(ground), [1] = draw(UPSTAIRS) },
				{ stair(0, 4, 6, 4, 1) }
			)
			local reach = GuestPath.reachableOver(floors, spot(0, 0, 0))
			expect(GuestPath.canReachOver(floors, reach, spot(1, 9, 7))).toBe(false)
			-- ...but a guest already up there could still come down to that pen.
			local fromUp = GuestPath.reachableOver(floors, spot(1, 9, 7))
			expect(GuestPath.canReachOver(floors, fromUp, spot(0, 4, 6))).toBe(true)
		end)

		it("reaches a stair's far side only through the parts it joins", function()
			-- Upstairs is cut in two; the stair arrives in the left part.
			local cut = {
				".....#....",
				".....#....",
				"...###....",
				"...###....",
				"...###....",
				"...###....",
				".....#....",
				".....#....",
			}
			local floors = GuestPath.floorsOf(
				{ [0] = draw(GROUND), [1] = draw(cut) },
				{ stair(0, 4, 6, 4, 1) }
			)
			local reach = GuestPath.reachableOver(floors, spot(0, 0, 0))
			expect(GuestPath.canReachOver(floors, reach, spot(1, 0, 0))).toBe(true)
			expect(GuestPath.canReachOver(floors, reach, spot(1, 9, 0))).toBe(false)
		end)
	end)
end
