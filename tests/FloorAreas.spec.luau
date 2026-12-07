--!strict
-- The areas of floor players lay upstairs (FloorAreas, D-044,
-- docs/16-FLOORS.md): laying, erasing, painting, and saving them.
local TestKit = require("./TestKit")
local FloorAreas = require("../src/shared/Logic/FloorAreas")

type Rect = FloorAreas.Rect
type Area = FloorAreas.Area

-- Same land as Config.Land: 4 x 4 tiles of 16 cells.
local PLOT: FloorAreas.Plot = { cols = 64, rows = 64, cellsPerTile = 16 }

local function rect(x0: number, z0: number, x1: number, z1: number): Rect
	return { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }
end

-- Every cell the areas hold on `level`, "x,z" -> how many areas hold it.
local function cellsOn(areas: { Area }, level: number): { [string]: number }
	local cells: { [string]: number } = {}
	for _, area in areas do
		if area.level == level then
			for _, r in area.rects do
				for z = r.z0, r.z1 - 1 do
					for x = r.x0, r.x1 - 1 do
						cells[`{x},{z}`] = (cells[`{x},{z}`] or 0) + 1
					end
				end
			end
		end
	end
	return cells
end

local function count(cells: { [string]: number }): number
	local n = 0
	for _ in cells do
		n += 1
	end
	return n
end

local function everyCellOnce(cells: { [string]: number }): boolean
	for _, times in cells do
		if times ~= 1 then
			return false
		end
	end
	return true
end

local function allUnlocked(): boolean
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("cutting rectangles", function()
		it("leaves a rectangle whole when the cut misses it", function()
			local pieces = FloorAreas.subtract(rect(0, 0, 4, 4), rect(4, 0, 6, 4))
			expect(#pieces).toBe(1)
			expect(pieces[1]).toEqual(rect(0, 0, 4, 4))
		end)

		it("cuts a hole as four pieces that cover the rest exactly once", function()
			local pieces = FloorAreas.subtract(rect(0, 0, 10, 10), rect(3, 4, 5, 7))
			expect(#pieces).toBe(4)
			local cells = cellsOn({ { level = 1, rects = pieces } }, 1)
			expect(count(cells)).toBe(100 - 6)
			expect(everyCellOnce(cells)).toBe(true)
			expect(cells["3,4"]).toBeNil()
			expect(cells["4,6"]).toBeNil()
			expect(cells["2,4"]).toBe(1)
		end)

		it("cuts nothing at all when the cut covers it", function()
			expect(#FloorAreas.subtract(rect(2, 2, 4, 4), rect(0, 0, 8, 8))).toBe(0)
		end)
	end)

	describe("laying a floor", function()
		it("makes one area of the cells laid, with its paint", function()
			local areas, laid = FloorAreas.lay({}, 1, { rect(0, 0, 8, 6) }, "blue", nil)
			expect(laid).toBe(48)
			expect(#areas).toBe(1)
			expect(areas[1].level).toBe(1)
			expect(areas[1].color).toBe("blue")
			expect(areas[1].rects).toEqual({ rect(0, 0, 8, 6) })
		end)

		it("takes only the cells no area has yet, and leaves the old list as it was", function()
			local first = FloorAreas.lay({}, 1, { rect(0, 0, 8, 8) })
			local second, laid = FloorAreas.lay(first, 1, { rect(4, 4, 12, 12) }, "red", nil)
			expect(#first).toBe(1)
			expect(laid).toBe(64 - 16)
			expect(#second).toBe(2)
			expect(second[2].color).toBe("red")
			local cells = cellsOn(second, 1)
			expect(count(cells)).toBe(64 + 48)
			expect(everyCellOnce(cells)).toBe(true)
		end)

		it("lays nothing over a floor already there", function()
			local first = FloorAreas.lay({}, 2, { rect(0, 0, 4, 4) })
			local again, laid = FloorAreas.lay(first, 2, { rect(1, 1, 3, 3) })
			expect(laid).toBe(0)
			expect(again).toBe(first)
		end)

		it("keeps each level apart", function()
			local first = FloorAreas.lay({}, 1, { rect(0, 0, 4, 4) })
			local second, laid = FloorAreas.lay(first, 2, { rect(0, 0, 4, 4) })
			expect(laid).toBe(16)
			expect(count(cellsOn(second, 1))).toBe(16)
			expect(count(cellsOn(second, 2))).toBe(16)
		end)

		it("counts a request's own overlapping rectangles once, and joins them", function()
			local areas, laid = FloorAreas.lay(
				{},
				1,
				{ rect(0, 0, 4, 2), rect(0, 2, 4, 4), rect(1, 1, 3, 3) }
			)
			expect(laid).toBe(16)
			expect(areas[1].rects).toEqual({ rect(0, 0, 4, 4) })
		end)

		it("ignores empty rectangles", function()
			local areas, laid = FloorAreas.lay({}, 1, { rect(3, 3, 3, 6) })
			expect(laid).toBe(0)
			expect(#areas).toBe(0)
		end)
	end)

	describe("erasing a floor", function()
		it("cuts the cells out of every area that holds them, keeping their paint", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 4, 4) }, "blue", "wood")
			areas = FloorAreas.lay(areas, 1, { rect(4, 0, 8, 4) }, "red", nil)
			local cut, taken = FloorAreas.erase(areas, 1, { rect(2, 1, 6, 3) })
			expect(taken).toBe(8)
			expect(#cut).toBe(2)
			expect(cut[1].color).toBe("blue")
			expect(cut[1].finish).toBe("wood")
			expect(cut[2].color).toBe("red")
			local cells = cellsOn(cut, 1)
			expect(count(cells)).toBe(32 - 8)
			expect(cells["3,2"]).toBeNil()
			expect(cells["4,2"]).toBeNil()
			expect(cells["1,2"]).toBe(1)
		end)

		it("drops an area left with nothing, and leaves other levels alone", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 2, 2) })
			areas = FloorAreas.lay(areas, 2, { rect(0, 0, 2, 2) })
			local cut, taken = FloorAreas.erase(areas, 1, { rect(0, 0, 10, 10) })
			expect(taken).toBe(4)
			expect(#cut).toBe(1)
			expect(cut[1].level).toBe(2)
			expect(cut[1]).toBe(areas[2])
		end)

		it("changes nothing where there is no floor", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 2, 2) })
			local cut, taken = FloorAreas.erase(areas, 1, { rect(5, 5, 9, 9) })
			expect(taken).toBe(0)
			expect(cut).toBe(areas)
		end)
	end)

	describe("painting a floor", function()
		it("paints the whole area under the cell, one lay at a time", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 4, 4) })
			areas = FloorAreas.lay(areas, 1, { rect(4, 0, 8, 4) })
			local painted, changed = FloorAreas.paint(areas, 1, 6, 2, "gold", "marble")
			expect(changed).toBe(true)
			expect(painted[1].color).toBeNil()
			expect(painted[2].color).toBe("gold")
			expect(painted[2].finish).toBe("marble")
			expect(areas[2].color).toBeNil() -- the old list is left as it was
		end)

		it("changes nothing with no floor there, or the same paint", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 4, 4) }, "gold", nil)
			local _, missed = FloorAreas.paint(areas, 1, 9, 9, "red", nil)
			local _, same = FloorAreas.paint(areas, 1, 1, 1, "gold", nil)
			local _, otherLevel = FloorAreas.paint(areas, 2, 1, 1, "red", nil)
			expect(missed).toBe(false)
			expect(same).toBe(false)
			expect(otherLevel).toBe(false)
		end)
	end)

	describe("cells to rectangles", function()
		it("covers the cells exactly once, each row's runs joined down", function()
			local cells: { [number]: boolean } = {}
			-- An L: a 4 x 2 bar on top of a 2 x 3 leg.
			for z = 0, 1 do
				for x = 0, 3 do
					cells[z * 10 + x] = true
				end
			end
			for z = 2, 4 do
				for x = 0, 1 do
					cells[z * 10 + x] = true
				end
			end
			local rects = FloorAreas.rectsOf(10, 10, cells)
			expect(rects).toEqual({ rect(0, 0, 4, 2), rect(0, 2, 2, 5) })
		end)

		it("matches any set of cells (random)", function()
			local seed = 12345
			local function roll(n: number): number
				seed = (seed * 1103515245 + 12345) % 2147483648
				return (seed // 65536) % n
			end
			for _ = 1, 40 do
				local cells: { [number]: boolean } = {}
				for _ = 1, roll(61) do
					cells[roll(13) * 13 + roll(13)] = true
				end
				local back: { [string]: number } = {}
				for _, r in FloorAreas.rectsOf(13, 13, cells) do
					for z = r.z0, r.z1 - 1 do
						for x = r.x0, r.x1 - 1 do
							back[`{x},{z}`] = (back[`{x},{z}`] or 0) + 1
						end
					end
				end
				for cell in cells do
					expect(back[`{cell % 13},{cell // 13}`]).toBe(1)
				end
				expect(count(back)).toBe((function()
					local n = 0
					for _ in cells do
						n += 1
					end
					return n
				end)())
			end
		end)
	end)

	describe("saving floors", function()
		it("round-trips areas, rectangles and paint", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 16, 8) }, "blue", "wood")
			areas = FloorAreas.lay(areas, 3, { rect(20, 20, 24, 30) })
			local saved = FloorAreas.encode(areas)
			expect(saved[1].cells).toEqual({ 0, 0, 16, 8 })
			local back = FloorAreas.clean(saved, PLOT, 3, allUnlocked, function(color, finish)
				return color :: string?, finish :: string?
			end)
			expect(back).toEqual(areas)
		end)

		it("drops junk: bad levels, rectangles off the plot or inside out, odd numbers", function()
			local saved: { any } = {
				"junk",
				{ level = 0, cells = { 0, 0, 2, 2 } },
				{ level = 4, cells = { 0, 0, 2, 2 } },
				{ level = 1.5, cells = { 0, 0, 2, 2 } },
				{ level = 1, cells = "0,0,2,2" },
				{
					level = 1,
					cells = { 0, 0, 2, 2, 5, 5, 4, 7, 60, 60, 66, 62, -1, 0, 1, 1, 0.5, 0, 1, 1, 9 },
				},
			}
			local back = FloorAreas.clean(saved, PLOT, 3, allUnlocked)
			expect(#back).toBe(1)
			expect(back[1].rects).toEqual({ rect(0, 0, 2, 2) })
		end)

		it("keeps only the cells on tiles bought on that level", function()
			local saved = { { level = 2, cells = { 8, 8, 24, 12 } } } -- across tiles (1,1) and (2,1)
			local back = FloorAreas.clean(
				saved,
				PLOT,
				3,
				function(col: number, row: number, level: number): boolean
					return col == 2 and row == 1 and level == 2
				end
			)
			expect(#back).toBe(1)
			expect(back[1].rects).toEqual({ rect(16, 8, 24, 12) })
		end)

		it(
			"lets the area saved first keep cells two areas claim, and drops paint without a cleaner",
			function()
				local saved = {
					{ level = 1, cells = { 0, 0, 4, 4 }, color = "blue" },
					{ level = 1, cells = { 2, 0, 6, 4 }, color = "red" },
				}
				local back = FloorAreas.clean(saved, PLOT, 3, allUnlocked)
				expect(#back).toBe(2)
				expect(back[1].color).toBeNil()
				expect(back[2].rects).toEqual({ rect(4, 0, 6, 4) })
				expect(everyCellOnce(cellsOn(back, 1))).toBe(true)
			end
		)

		it("keeps to the most areas a save may hold", function()
			local saved: { any } = {}
			for i = 0, FloorAreas.MAX_AREAS + 9 do
				table.insert(saved, { level = 1, cells = { i % 64, i // 64, i % 64 + 1, i // 64 + 1 } })
			end
			expect(#FloorAreas.clean(saved, PLOT, 3, allUnlocked)).toBe(FloorAreas.MAX_AREAS)
		end)
	end)

	describe("floors as text, for clients", function()
		it("round-trips areas, rectangles and paint", function()
			local areas = FloorAreas.lay({}, 1, { rect(0, 0, 16, 8), rect(20, 0, 22, 4) }, "blue", "wood")
			areas = FloorAreas.lay(areas, 3, { rect(20, 20, 24, 30) })
			local text = FloorAreas.toText(areas)
			expect(text).toBe("1:blue:wood:0,0,16,8;20,0,22,4|3:::20,20,24,30")
			expect(FloorAreas.fromText(text)).toEqual(areas)
		end)

		it("reads nothing from nothing, and skips what does not read", function()
			expect(FloorAreas.fromText(nil)).toEqual({})
			expect(FloorAreas.fromText("")).toEqual({})
			expect(FloorAreas.fromText("x:::1,2,3,4|2:::|1:red::0,0,2,2")).toEqual({
				{ level = 1, rects = { rect(0, 0, 2, 2) }, color = "red" },
			})
		end)
	end)

	describe("a long build session (random)", function()
		it("never lays a cell twice and holds exactly the cells laid minus the ones erased", function()
			local seed = 777
			local function roll(n: number): number
				seed = (seed * 1103515245 + 12345) % 2147483648
				return (seed // 65536) % n
			end
			local areas: { Area } = {}
			local model: { [string]: boolean } = {}
			for _ = 1, 300 do
				local level = 1 + roll(3)
				local x0, z0 = roll(41), roll(41)
				local r = rect(x0, z0, x0 + 1 + roll(11), z0 + 1 + roll(11))
				local before = 0
				for key in model do
					if string.sub(key, 1, 2) == `{level}:` then
						before += 1
					end
				end
				local changed = 0
				if roll(3) == 0 then
					areas, changed = FloorAreas.erase(areas, level, { r })
					for z = r.z0, r.z1 - 1 do
						for x = r.x0, r.x1 - 1 do
							model[`{level}:{x},{z}`] = nil
						end
					end
				else
					areas, changed =
						FloorAreas.lay(areas, level, { r }, if roll(2) == 0 then "blue" else nil, nil)
					for z = r.z0, r.z1 - 1 do
						for x = r.x0, r.x1 - 1 do
							model[`{level}:{x},{z}`] = true
						end
					end
				end
				local after = 0
				for key in model do
					if string.sub(key, 1, 2) == `{level}:` then
						after += 1
					end
				end
				expect(changed).toBe(math.abs(after - before))
				local cells = cellsOn(areas, level)
				expect(everyCellOnce(cells)).toBe(true)
				expect(count(cells)).toBe(after)
				for key in cells do
					expect(model[`{level}:{key}`]).toBe(true)
				end
			end
			expect(FloorAreas.rectCount(areas) > 0).toBe(true)
		end)
	end)
end
