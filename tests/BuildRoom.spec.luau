--!strict
-- The room tool (D-031 slice 2, docs/10-EASIER-BUILDING.md): drag a
-- rectangle and it is walled all round (BuildGrid.roomOf), each side laid
-- like a drawn wall line, checked by the server like any batch (fitMany).
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")

local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local TOOLS = BuildCatalog.tools
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end
local ALL_LAND: { [string]: boolean } = {}
for row = 1, 4 do
	for col = 1, 4 do
		ALL_LAND[`{col},{row}`] = true
	end
end

local function contextFor(layout: { BuildGrid.Placement }): BuildGrid.Context
	return {
		owned = ALL_LAND,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
		reserved = {},
	}
end

local function room(
	layout: { BuildGrid.Placement },
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	tools: BuildGrid.DragTools?,
	itemId: string?
): { BuildGrid.Placement }
	return BuildGrid.roomOf(
		PARAMS,
		CATALOG,
		tools or TOOLS,
		contextFor(layout),
		itemId or TOOLS.room,
		0,
		fromX,
		fromZ,
		toX,
		toZ
	)
end

-- "itemId x,z,rotation" for each placement, in order.
local function spots(list: { BuildGrid.Placement }): { string }
	local out: { string } = {}
	for _, placement in list do
		table.insert(out, `{placement.itemId} {placement.x},{placement.z},{placement.rotation}`)
	end
	return out
end

-- How many times each cell is covered by `list`, as "x,z" -> count.
local function coverage(list: { BuildGrid.Placement }): { [string]: number }
	local cells: { [string]: number } = {}
	for _, placement in list do
		local rect = BuildGrid.footprint(CATALOG[placement.itemId], placement)
		for z = rect.z0, rect.z1 - 1 do
			for x = rect.x0, rect.x1 - 1 do
				local key = `{x},{z}`
				cells[key] = (cells[key] or 0) + 1
			end
		end
	end
	return cells
end

-- The ring of cells round the rectangle, as "x,z" -> true.
local function ring(x0: number, z0: number, x1: number, z1: number): { [string]: boolean }
	local cells: { [string]: boolean } = {}
	for z = math.min(z0, z1), math.max(z0, z1) do
		for x = math.min(x0, x1), math.max(x0, x1) do
			if x == x0 or x == x1 or z == z0 or z == z1 then
				cells[`{x},{z}`] = true
			end
		end
	end
	return cells
end

local function count(map: { [string]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function placed(
	placedId: number,
	itemId: string,
	x: number,
	z: number,
	rotation: number
): BuildGrid.Placement
	return { placedId = placedId, itemId = itemId, x = x, z = z, rotation = rotation }
end

return function(t: TestKit.Suite)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the room tool", function()
		it("builds with plain Walls, closed with Short Walls and Pillars", function()
			expect(TOOLS.room).toBe("wall")
			expect(TOOLS.line[TOOLS.room]).toBe("follow")
		end)
		it("walls a rectangle all round, every cell of the ring once", function()
			local walls = room({}, 10, 10, 17, 13) -- 8 cells across, 4 deep
			expect(spots(walls)).toEqual({
				"wall 10,10,0",
				"wall 14,10,0",
				"wall_short 17,11,1",
				"wall 14,13,0",
				"wall 10,13,0",
				"wall_short 10,11,1",
			})
			local covered = coverage(walls)
			local wanted = ring(10, 10, 17, 13)
			expect(count(covered)).toBe(count(wanted))
			for key, times in covered do
				expect(wanted[key]).toBe(true)
				expect(times).toBe(1)
			end
		end)
		it("goes round from the corner where the drag began, whichever way it went", function()
			for _, corners in { { 17, 13, 10, 10 }, { 10, 13, 17, 10 }, { 17, 10, 10, 13 } } do
				local walls = room({}, corners[1], corners[2], corners[3], corners[4])
				local first = BuildGrid.footprint(CATALOG[walls[1].itemId], walls[1])
				local x, z = corners[1], corners[2]
				expect(x >= first.x0 and x < first.x1 and z >= first.z0 and z < first.z1).toBe(true)
				local covered = coverage(walls)
				local wanted = ring(corners[1], corners[2], corners[3], corners[4])
				expect(count(covered)).toBe(count(wanted))
				for key, times in covered do
					expect(wanted[key]).toBe(true)
					expect(times).toBe(1)
				end
			end
		end)
		it("uses the walls already there and only fills the gaps", function()
			local layout = { placed(1, "wall", 10, 10, 0) } -- cells 10 to 13 of the near side
			local walls = room(layout, 10, 10, 17, 13)
			expect(spots(walls)[1]).toBe("wall 14,10,0")
			for key in coverage(walls) do
				expect(key ~= "10,10" and key ~= "11,10" and key ~= "12,10" and key ~= "13,10").toBe(true)
			end
			expect(count(coverage(walls))).toBe(count(ring(10, 10, 17, 13)) - 4)
		end)
		it("walls round a seat in its way instead of over it", function()
			local layout = { placed(1, "seat", 13, 13, 0) }
			local walls = room(layout, 10, 10, 17, 13)
			expect(coverage(walls)["13,13"]).toBe(nil)
		end)
		it("is just a line when the rectangle is one cell thin", function()
			local thin = room({}, 10, 10, 17, 10)
			local drawn = BuildGrid.lineOf(PARAMS, CATALOG, TOOLS, contextFor({}), "wall", 0, 10, 10, 17, 10)
			expect(spots(thin)).toEqual(spots(drawn))
		end)
		it("has only its two long sides when it is two cells deep", function()
			local walls = room({}, 10, 10, 17, 11)
			expect(#walls).toBe(4)
			expect(count(coverage(walls))).toBe(16)
		end)
		it("closes a one-cell side with a Pillar", function()
			local walls = room({}, 10, 10, 13, 12) -- 3 deep: one cell between the corners
			local covered = coverage(walls)
			expect(covered["10,11"]).toBe(1)
			expect(covered["13,11"]).toBe(1)
			local pillars = 0
			for _, piece in walls do
				if piece.itemId == "pillar" then
					pillars += 1
				end
			end
			expect(pillars).toBe(2)
		end)
		it("stays on the plot and lays no more than the batch limit", function()
			local small: BuildGrid.DragTools = {
				batchMax = 5,
				line = TOOLS.line,
				lineFill = TOOLS.lineFill,
				area = TOOLS.area,
				swap = TOOLS.swap,
				room = TOOLS.room,
			}
			expect(#room({}, 0, 0, 63, 63, small)).toBe(5)
			local big = room({}, 0, 0, 63, 63)
			expect(#big).toBe(TOOLS.batchMax)
			for _, piece in big do
				local rect = BuildGrid.footprint(CATALOG[piece.itemId], piece)
				expect(rect.x0 >= 0 and rect.z0 >= 0 and rect.x1 <= 64 and rect.z1 <= 64).toBe(true)
			end
		end)
		it("lays nothing for pieces that aren't wall lines", function()
			expect(#room({}, 10, 10, 17, 13, nil, "seat")).toBe(0)
			expect(#room({}, 10, 10, 17, 13, nil, "doorway")).toBe(0)
		end)
		it("fits as one batch, and short on cash it is built from where the drag began", function()
			local walls = room({}, 10, 10, 17, 13)
			local enough = BuildGrid.fitMany(PARAMS, CATALOG, contextFor({}), {}, walls, 16, 200, 10000)
			expect(#enough.ok).toBe(#walls)
			expect(enough.total).toBe(15 * 4 + 10 * 2)
			-- $40: two Walls ($15 each) and the Short Wall ($10) round the corner.
			local short = BuildGrid.fitMany(PARAMS, CATALOG, contextFor({}), {}, walls, 16, 200, 40)
			expect(spots(short.ok)).toEqual({ "wall 10,10,0", "wall 14,10,0", "wall_short 17,11,1" })
			for index = 4, #walls do
				expect(short.reasons[index]).toBe("TooExpensive")
			end
		end)
	end)
end
