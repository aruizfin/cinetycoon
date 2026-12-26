--!strict
-- Where a new thing's ghost starts (Logic/StartSpot): the order the screens
-- are tried in, the rows in front of one at every turn, and the nearest free
-- spot. tests/StartAim.spec runs the whole of it on real cinemas.
local StartSpot = require("../src/shared/Logic/StartSpot")
local TestKit = require("./TestKit")

type Rect = StartSpot.Rect

local function anywhere(): boolean
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("StartSpot.near", function()
		it("keeps the spot you look at when it fits", function()
			expect({ StartSpot.near(5, 7, anywhere) }).toEqual({ 5, 7 })
		end)
		it("takes the nearest that fits, and none past its reach", function()
			local x, z = StartSpot.near(0, 0, function(cx: number, cz: number): boolean
				return cx >= 3 or cz >= 2
			end)
			expect({ x, z }).toEqual({ 0, 2 })
			local far = StartSpot.REACH + 1
			expect(StartSpot.near(0, 0, function(cx: number): boolean
				return cx >= far
			end)).toBe(nil)
			expect((StartSpot.near(0, 0, function(cx: number): boolean
				return cx >= far - 1
			end))).toBe(far - 1)
		end)
	end)

	describe("StartSpot.roomsFor", function()
		it("tries the nearest with room for all its seats first, and never a full one", function()
			local rooms = {
				{ free = 0, distance = 1 },
				{ free = 4, distance = 2 },
				{ free = 24, distance = 9 },
				{ free = 8, distance = 5 },
			}
			expect(StartSpot.roomsFor(rooms, 8)).toEqual({ 4, 3, 2 })
			expect(StartSpot.roomsFor(rooms, 2)).toEqual({ 2, 4, 3 })
			expect(StartSpot.roomsFor({ { free = 0, distance = 1 } }, 1)).toEqual({})
			expect(StartSpot.roomsFor({}, 1)).toEqual({})
		end)
	end)

	describe("StartSpot.beside", function()
		it("goes right beside the last one, on the side asked first", function()
			expect({ StartSpot.beside(10, 6, true, 2, 4, 1, anywhere) }).toEqual({ 12, 6 })
			expect({ StartSpot.beside(10, 6, true, 2, 4, -1, anywhere) }).toEqual({ 8, 6 })
			expect({ StartSpot.beside(10, 6, false, 8, 4, 1, anywhere) }).toEqual({ 10, 14 })
		end)
		it("takes the nearest free place in the row, on either side", function()
			-- 8 to 15 taken: 6 is nearer than 16.
			local function free(x: number): boolean
				return x + 2 <= 8 or x >= 16
			end
			expect({ StartSpot.beside(10, 6, true, 2, 4, 1, free) }).toEqual({ 6, 6 })
			expect({ StartSpot.beside(12, 6, true, 2, 4, -1, free) }).toEqual({ 16, 6 })
		end)
		it("gives up past its reach, and never leaves the row", function()
			local seen = 0
			local x = StartSpot.beside(10, 6, true, 2, 4, 1, function(cx: number, cz: number): boolean
				seen += 1
				expect(cz).toBe(6)
				expect(math.abs(cx - 10) <= 6).toBe(true)
				return false
			end)
			expect(x).toBe(nil)
			expect(seen).toBe(10)
		end)
	end)

	describe("StartSpot.row", function()
		-- A screen 20 squares wide and 1 deep, turned each way, and where a row
		-- 16 by 2 goes in front of it: 2 squares away, its middle on the
		-- picture's.
		local cases = {
			{ rotation = 0, screen = { x0 = 22, z0 = 30, x1 = 42, z1 = 31 }, x = 24, z = 26 },
			{ rotation = 2, screen = { x0 = 22, z0 = 30, x1 = 42, z1 = 31 }, x = 24, z = 33 },
			{ rotation = 1, screen = { x0 = 30, z0 = 22, x1 = 31, z1 = 42 }, x = 26, z = 24 },
			{ rotation = 3, screen = { x0 = 30, z0 = 22, x1 = 31, z1 = 42 }, x = 33, z = 24 },
		}
		it("starts with the row nearest the picture, in the middle, at every turn", function()
			for _, case in cases do
				local alongX = case.rotation % 2 == 0
				local w, d = if alongX then 16 else 2, if alongX then 2 else 16
				local x, z = StartSpot.row(case.screen, case.rotation, w, d, anywhere, anywhere)
				expect({ x, z }).toEqual({ case.x, case.z })
			end
		end)
		it("stays inside the stalls, which the screen's front opens on", function()
			for _, case in cases do
				local area = StartSpot.stalls(case.screen, case.rotation)
				local alongX = case.rotation % 2 == 0
				local w, d = if alongX then 8 else 2, if alongX then 2 else 8
				local seen = 0
				StartSpot.row(case.screen, case.rotation, w, d, function(x: number, z: number): boolean
					seen += 1
					expect(x >= area.x0 and z >= area.z0 and x + w <= area.x1 and z + d <= area.z1).toBe(true)
					return false
				end, anywhere)
				expect(seen > 0).toBe(true)
			end
		end)
		it("leaves a walk in front of and behind a row, unless there is no other place", function()
			local screen: Rect = { x0 = 0, z0 = 30, x1 = 20, z1 = 31 }
			-- A row on z 26 and 27 already: the next is 3 squares further back.
			local function taken(rect: Rect): boolean
				return rect.z0 < 28 and rect.z1 > 26
			end
			local function fits(x: number, z: number): boolean
				return not taken({ x0 = x, z0 = z, x1 = x + 16, z1 = z + 2 })
			end
			local function walk(rect: Rect): boolean
				return not taken(rect)
			end
			local _, z = StartSpot.row(screen, 0, 16, 2, fits, walk)
			expect(z).toBe(23)
			-- Room for one more right behind it and nowhere else: there.
			local _, tight = StartSpot.row(screen, 0, 16, 2, function(x: number, cz: number): boolean
				return cz >= 24 and fits(x, cz)
			end, walk)
			expect(tight).toBe(24)
		end)
	end)
end
