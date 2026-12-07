--!strict
-- What holds up a floor laid upstairs (FloorSupport, D-044,
-- docs/16-FLOORS.md): walls, pillars and stairs below, a balcony's reach
-- past them, walled rooms, and the room a tap of the floor tool fills.
local TestKit = require("./TestKit")
local FloorSupport = require("../src/shared/Logic/FloorSupport")

local COLS, ROWS = 40, 30

local function cell(x: number, z: number): number
	return z * COLS + x
end

-- Holding cells from rectangles of cells [x0, x1) x [z0, z1).
local function holdsOf(rects: { { number } }): { [number]: boolean }
	local holds: { [number]: boolean } = {}
	for _, r in rects do
		for z = r[2], r[4] - 1 do
			for x = r[1], r[3] - 1 do
				holds[cell(x, z)] = true
			end
		end
	end
	return holds
end

-- A room walled all round: walls on the cells of the ring from (x0, z0) to
-- (x1, z1) inclusive, less any cell in `gaps`.
local function ringOf(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	gaps: { { number } }?
): { [number]: boolean }
	local holds: { [number]: boolean } = {}
	for x = x0, x1 do
		holds[cell(x, z0)] = true
		holds[cell(x, z1)] = true
	end
	for z = z0, z1 do
		holds[cell(x0, z)] = true
		holds[cell(x1, z)] = true
	end
	for _, gap in gaps or {} do
		holds[cell(gap[1], gap[2])] = nil
	end
	return holds
end

local function size(set: { [number]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("what holds a floor", function()
		it("holds nothing over open ground", function()
			expect(size(FloorSupport.held(COLS, ROWS, {}))).toBe(0)
		end)

		it("holds a floor 3 cells round a pillar, the square round it", function()
			local held = FloorSupport.held(COLS, ROWS, holdsOf({ { 20, 15, 21, 16 } }))
			expect(size(held)).toBe(7 * 7)
			expect(held[cell(20, 15)]).toBe(true)
			expect(held[cell(23, 18)]).toBe(true) -- a diagonal corner
			expect(held[cell(17, 12)]).toBe(true)
			expect(held[cell(24, 15)]).toBeNil()
			expect(held[cell(20, 11)]).toBeNil()
		end)

		it("reaches as far as it is told", function()
			local held = FloorSupport.held(COLS, ROWS, holdsOf({ { 20, 15, 21, 16 } }), 1)
			expect(size(held)).toBe(9)
		end)

		it("holds a balcony 3 cells out from a wall, on both sides", function()
			local held = FloorSupport.held(COLS, ROWS, holdsOf({ { 10, 10, 20, 11 } }))
			expect(held[cell(15, 13)]).toBe(true)
			expect(held[cell(15, 14)]).toBeNil()
			expect(held[cell(15, 7)]).toBe(true)
			expect(held[cell(7, 10)]).toBe(true)
			expect(held[cell(6, 10)]).toBeNil()
		end)

		it("holds all of a walled room, however big, but not past its walls' reach", function()
			local held = FloorSupport.held(COLS, ROWS, ringOf(2, 2, 30, 25))
			expect(held[cell(16, 13)]).toBe(true) -- 11 cells from the nearest wall
			expect(held[cell(33, 13)]).toBe(true) -- 3 out: a balcony
			expect(held[cell(34, 13)]).toBeNil()
		end)

		it("holds no more than a balcony's reach inside a room with a hole in its walls", function()
			local held = FloorSupport.held(COLS, ROWS, ringOf(2, 2, 30, 25, { { 16, 25 } }))
			expect(held[cell(16, 13)]).toBeNil()
			expect(held[cell(5, 5)]).toBe(true)
		end)

		it("closes a room whose walls only touch at a corner", function()
			-- Corner cells (10,10) and (20,20) left out: the walls meet only
			-- corner to corner there, which no side step gets through.
			local holds = ringOf(10, 10, 20, 20, { { 10, 10 }, { 20, 20 } })
			holds[cell(11, 11)] = true
			holds[cell(19, 19)] = true
			holds[cell(11, 10)] = nil
			holds[cell(10, 11)] = nil
			holds[cell(20, 19)] = nil
			holds[cell(19, 20)] = nil
			local held = FloorSupport.held(COLS, ROWS, holds, 0)
			expect(held[cell(15, 15)]).toBe(true)
		end)

		it("counts a room against the plot's edge as open", function()
			-- Three walls and the plot's edge: no room, so only the reach.
			local holds = holdsOf({ { 0, 5, 20, 6 }, { 19, 0, 20, 6 } })
			local held = FloorSupport.held(COLS, ROWS, holds)
			expect(held[cell(9, 2)]).toBe(true) -- 3 from the wall at z 5
			expect(held[cell(9, 1)]).toBeNil()
			local deep = FloorSupport.held(COLS, ROWS, holds, 0)
			expect(deep[cell(9, 2)]).toBeNil()
		end)
	end)

	describe("the room a tap fills", function()
		it("is the room's inside and the walls round it, corners too", function()
			local room = FloorSupport.roomAt(COLS, ROWS, ringOf(5, 5, 12, 10), 8, 7)
			expect(room ~= nil).toBe(true)
			local cells = room :: { [number]: boolean }
			expect(size(cells)).toBe(8 * 6)
			expect(cells[cell(5, 5)]).toBe(true)
			expect(cells[cell(12, 10)]).toBe(true)
			expect(cells[cell(13, 10)]).toBeNil()
		end)

		it("takes only the walls next to the room, not a second wall behind them", function()
			local holds = ringOf(5, 5, 12, 10)
			for z = 4, 11 do
				holds[cell(13, z)] = true -- a wall leaning on the room's east wall
			end
			local cells = FloorSupport.roomAt(COLS, ROWS, holds, 8, 7) :: { [number]: boolean }
			expect(cells[cell(12, 7)]).toBe(true)
			expect(cells[cell(13, 7)]).toBeNil()
		end)

		it("is nothing on a wall, outside, or in a room open to the edge", function()
			local holds = ringOf(5, 5, 12, 10)
			expect(FloorSupport.roomAt(COLS, ROWS, holds, 5, 7)).toBeNil()
			expect(FloorSupport.roomAt(COLS, ROWS, holds, 20, 20)).toBeNil()
			expect(FloorSupport.roomAt(COLS, ROWS, ringOf(5, 5, 12, 10, { { 12, 7 } }), 8, 7)).toBeNil()
			expect(FloorSupport.roomAt(COLS, ROWS, holds, -1, 7)).toBeNil()
		end)

		it("fills an L-shaped room whole", function()
			local holds = holdsOf({
				{ 2, 2, 20, 3 }, -- north
				{ 2, 2, 3, 20 }, -- west
				{ 2, 19, 10, 20 }, -- south of the leg
				{ 9, 10, 10, 20 }, -- the leg's east side
				{ 9, 10, 20, 11 }, -- the inner corner
				{ 19, 2, 20, 11 }, -- east of the bar
			})
			local cells = FloorSupport.roomAt(COLS, ROWS, holds, 15, 5) :: { [number]: boolean }
			expect(cells[cell(5, 15)]).toBe(true) -- down in the leg
			expect(cells[cell(15, 15)]).toBeNil() -- outside the L
		end)
	end)
end
