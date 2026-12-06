--!strict
-- The basement's pit under a plot (Logic/BasementPit, docs/16-FLOORS.md
-- slice F4): where its floor, walls and earth go, and what the map clears.
local TestKit = require("./TestKit")
local BasementPit = require("../src/shared/Logic/BasementPit")

-- The game's plot: 4 x 4 tiles of 32 studs, 16-stud floors with 2-stud
-- slabs, land tiles 0.2 thick lying on the island's grass.
local SIZES: BasementPit.Sizes = {
	width = 128,
	depth = 128,
	tileSize = 32,
	levelHeight = 16,
	slabThickness = 2,
	tileThickness = 0.2,
	islandTop = -0.2,
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

-- A box's bottom and top.
local function span(box: BasementPit.Box): (number, number)
	return box.y - box.sy / 2, box.y + box.sy / 2
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the pit", function()
		it("puts its floor under the basement's slabs, across the plot and its walls", function()
			expect(BasementPit.floorTop(SIZES)).toBe(-18) -- the basement floor at -16, its slab 2 thick
			local floor = BasementPit.shell(SIZES)[1]
			expect(floor.name).toBe("PitFloor")
			local bottom, top = span(floor)
			expect(near(bottom, -20)).toBe(true)
			expect(near(top, -18)).toBe(true)
			expect(floor.sx).toBe(128 + 2 * BasementPit.MARGIN)
			expect(floor.sz).toBe(128 + 2 * BasementPit.MARGIN)
			expect(floor.x).toBe(0)
			expect(floor.z).toBe(0)
		end)

		it("rings the plot with walls from the pit floor's bottom to just under the grass", function()
			local walls = BasementPit.shell(SIZES)
			expect(#walls).toBe(9)
			local m = BasementPit.MARGIN
			for index = 2, 5 do
				local wall = walls[index]
				expect(wall.name).toBe("PitWall")
				local bottom, top = span(wall)
				expect(near(bottom, -20)).toBe(true)
				expect(near(top, -0.2 - BasementPit.WALL_TOP_GAP)).toBe(true)
			end
			-- Along x: the long ones, over the corners too.
			expect({ walls[2].x, walls[2].z, walls[2].sx, walls[2].sz }).toEqual({ 0, -66, 128 + 2 * m, m })
			expect({ walls[3].x, walls[3].z, walls[3].sx, walls[3].sz }).toEqual({ 0, 66, 128 + 2 * m, m })
			-- Along z: between them.
			expect({ walls[4].x, walls[4].z, walls[4].sx, walls[4].sz }).toEqual({ -66, 0, m, 128 })
			expect({ walls[5].x, walls[5].z, walls[5].sx, walls[5].sz }).toEqual({ 66, 0, m, 128 })
			-- Each wall's inner face is the plot's edge.
			expect(walls[2].z + walls[2].sz / 2).toBe(-64)
			expect(walls[5].x - walls[5].sx / 2).toBe(64)
		end)

		it(
			"closes the island cut's slot round the plot with a lip on each wall, up to the ground floor",
			function()
				local shell = BasementPit.shell(SIZES)
				local cut = BasementPit.cut(SIZES, 4)
				local slack = BasementPit.CUT_SLACK
				for index = 6, 9 do
					local lip = shell[index]
					expect(lip.name).toBe("PitLip")
					local bottom, top = span(lip)
					expect(near(bottom, -0.2 - BasementPit.WALL_TOP_GAP)).toBe(true) -- on the wall's top
					expect(near(top, 0)).toBe(true) -- the ground floor, level with the land tiles' top
				end
				-- From the plot's edge out to the cut's edge, all the way round.
				local south, north, west, east = shell[6], shell[7], shell[8], shell[9]
				expect(near(south.z + south.sz / 2, -64)).toBe(true)
				expect(near(south.z - south.sz / 2, -cut.sz / 2)).toBe(true)
				expect(near(north.z - north.sz / 2, 64)).toBe(true)
				expect(near(south.sx, cut.sx)).toBe(true) -- the long ones cover the corners
				expect(near(east.x - east.sx / 2, 64)).toBe(true)
				expect(near(east.x + east.sx / 2, cut.sx / 2)).toBe(true)
				expect(near(west.x + west.sx / 2, -64)).toBe(true)
				expect(west.sz).toBe(128) -- between the long ones
				expect(near(east.sx, slack)).toBe(true)
			end
		)
	end)

	describe("the earth", function()
		it("fills a whole plot with nothing dug as one block, up to the tiles' underside", function()
			local blocks = BasementPit.earth(SIZES, { { col0 = 1, row0 = 1, col1 = 5, row1 = 5 } })
			expect(#blocks).toBe(1)
			local block = blocks[1]
			expect(block.name).toBe("Earth")
			expect({ block.x, block.z, block.sx, block.sz }).toEqual({ 0, 0, 128, 128 })
			local bottom, top = span(block)
			expect(near(bottom, -18)).toBe(true) -- on the pit floor
			expect(near(top, -0.2)).toBe(true) -- under the land tiles
		end)

		it("puts a block over the tiles it covers", function()
			-- Column 2, rows 1 to 3: x -32 to 0, z -64 to 32.
			local block = BasementPit.earth(SIZES, { { col0 = 2, row0 = 1, col1 = 3, row1 = 4 } })[1]
			expect({ block.x, block.z, block.sx, block.sz }).toEqual({ -16, -16, 32, 96 })
			-- The last tile: x 32 to 64, z 32 to 64.
			local corner = BasementPit.earth(SIZES, { { col0 = 4, row0 = 4, col1 = 5, row1 = 5 } })[1]
			expect({ corner.x, corner.z, corner.sx, corner.sz }).toEqual({ 48, 48, 32, 32 })
		end)
	end)

	describe("the map round it", function()
		it("clears the terrain under the pit and its walls, up to the grass", function()
			local carve = BasementPit.carve(SIZES)
			local bottom, top = span(carve)
			expect(near(bottom, -18 - BasementPit.FLOOR_THICKNESS - BasementPit.CARVE_BELOW)).toBe(true)
			expect(near(top, -0.2)).toBe(true)
			expect(carve.sx).toBe(128 + 2 * BasementPit.MARGIN)
			expect(carve.sz).toBe(128 + 2 * BasementPit.MARGIN)
		end)

		it("cuts the island's top over the plot, a hair wider, right through it", function()
			local cut = BasementPit.cut(SIZES, 4) -- the island's top is 4 studs thick
			local bottom, top = span(cut)
			expect(bottom < -0.2 - 4).toBe(true)
			expect(top > -0.2).toBe(true)
			expect(near(cut.sx, 128 + 2 * BasementPit.CUT_SLACK)).toBe(true)
			expect(near(cut.sz, 128 + 2 * BasementPit.CUT_SLACK)).toBe(true)
			-- Inside the walls, so their top hides the cut's edge.
			expect(BasementPit.CUT_SLACK < BasementPit.MARGIN).toBe(true)
		end)
	end)
end
