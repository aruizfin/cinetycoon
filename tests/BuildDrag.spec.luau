--!strict
-- Easier building (D-031, docs/10-EASIER-BUILDING.md): what a drag lays
-- (BuildGrid.lineOf, areaOf), how a batch is checked (fitMany) and swaps.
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
local START_TILES = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }

local function contextFor(layout: { BuildGrid.Placement }, owned: { [string]: boolean }?): BuildGrid.Context
	return {
		owned = owned or ALL_LAND,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
		reserved = {},
	}
end

-- "itemId x,z,rotation" for each placement, in order.
local function spots(list: { BuildGrid.Placement }): { string }
	local out: { string } = {}
	for _, placement in list do
		table.insert(out, `{placement.itemId} {placement.x},{placement.z},{placement.rotation}`)
	end
	return out
end

local function line(
	layout: { BuildGrid.Placement },
	itemId: string,
	rotation: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	tools: BuildGrid.DragTools?
): { BuildGrid.Placement }
	return BuildGrid.lineOf(
		PARAMS,
		CATALOG,
		tools or TOOLS,
		contextFor(layout),
		itemId,
		rotation,
		fromX,
		fromZ,
		toX,
		toZ
	)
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

	describe("a line of wall pieces", function()
		it("runs along X with whole walls, closed with a Short Wall", function()
			expect(spots(line({}, "wall", 0, 10, 20, 19, 20))).toEqual({
				"wall 10,20,0",
				"wall 14,20,0",
				"wall_short 18,20,0",
			})
		end)
		it("turns to run along Z, and closes an odd stretch with a Pillar", function()
			expect(spots(line({}, "wall", 0, 10, 20, 10, 26))).toEqual({
				"wall 10,20,1",
				"wall_short 10,24,1",
				"pillar 10,26,1",
			})
		end)
		it("follows the pointer the other way too, starting at the first cell", function()
			expect(spots(line({}, "wall", 0, 19, 20, 10, 20))).toEqual({
				"wall 16,20,0",
				"wall 12,20,0",
				"wall_short 10,20,0",
			})
		end)
		it("goes the way you dragged further: across beats a little sideways", function()
			expect(spots(line({}, "wall", 0, 10, 20, 17, 22))).toEqual({ "wall 10,20,0", "wall 14,20,0" })
		end)
		it("keeps your turn when it already runs along the line", function()
			expect(spots(line({}, "wall", 2, 10, 20, 13, 20))).toEqual({ "wall 10,20,2" })
			expect(spots(line({}, "glass_wall", 3, 10, 20, 10, 23))).toEqual({ "glass_wall 10,20,3" })
		end)
		it("skips cells that are taken, so drawing over a wall only fills its gaps", function()
			local layout = { placed(1, "wall", 14, 20, 0) } -- cells 14 to 17
			expect(spots(line(layout, "wall", 0, 10, 20, 25, 20))).toEqual({
				"wall 10,20,0",
				"wall 18,20,0",
				"wall 22,20,0",
			})
		end)
		it("joins a corner: a line from a wall's end cell starts next to it", function()
			local layout = { placed(1, "wall", 10, 20, 0) } -- cells 10 to 13 on row 20
			expect(spots(line(layout, "wall", 0, 10, 20, 10, 25))).toEqual({
				"wall 10,21,1",
				"pillar 10,25,1",
			})
		end)
		it("never fills a Half Wall line with tall pieces", function()
			expect(spots(line({}, "wall_half", 0, 10, 20, 15, 20))).toEqual({ "wall_half 10,20,0" })
		end)
		it("stops at the plot's edge", function()
			expect(#line({}, "wall", 0, 60, 20, 80, 20)).toBe(1) -- cells 60 to 63
		end)
		it("never lays more than the batch limit", function()
			local small: BuildGrid.DragTools = {
				batchMax = 5,
				line = TOOLS.line,
				lineFill = TOOLS.lineFill,
				area = TOOLS.area,
				swap = TOOLS.swap,
				room = TOOLS.room,
			}
			expect(#line({}, "wall", 0, 0, 20, 63, 20, small)).toBe(5)
			expect(#line({}, "pillar", 0, 0, 20, 63, 20, small)).toBe(5)
			expect(#line({}, "pillar", 0, 0, 20, 63, 20)).toBe(TOOLS.batchMax)
		end)
		it("lays nothing for items one at a time (doorways, counters, screens)", function()
			expect(#line({}, "doorway", 0, 10, 20, 30, 20)).toBe(0)
			expect(#line({}, "ticket_booth", 0, 10, 20, 30, 20)).toBe(0)
			expect(#line({}, "screen", 0, 10, 20, 30, 20)).toBe(0)
		end)
	end)

	describe("a line of copies", function()
		it("lays seats side by side from the ghost's spot, turned the way you turned them", function()
			-- A seat is 2 x 2: centred on cell (20, 10) its corner is (19, 9).
			expect(spots(line({}, "seat", 2, 20, 10, 27, 11))).toEqual({
				"seat 19,9,2",
				"seat 21,9,2",
				"seat 23,9,2",
				"seat 25,9,2",
			})
		end)
		it("steps by the item's size along the line (a row of 4 is 8 cells wide)", function()
			expect(spots(line({}, "seat_row", 2, 30, 10, 30 + 17, 10))).toEqual({
				"seat_row 26,9,2",
				"seat_row 34,9,2",
				"seat_row 42,9,2",
			})
		end)
		it("lays one when the pointer has not left the first cell", function()
			expect(#line({}, "plant", 0, 30, 10, 30, 10)).toBe(1)
		end)
	end)

	describe("an area of floor", function()
		local function area(
			layout: { BuildGrid.Placement },
			itemId: string,
			fromX: number,
			fromZ: number,
			toX: number,
			toZ: number,
			owned: { [string]: boolean }?
		): { BuildGrid.Placement }
			return BuildGrid.areaOf(
				PARAMS,
				CATALOG,
				TOOLS,
				contextFor(layout, owned),
				itemId,
				fromX,
				fromZ,
				toX,
				toZ
			)
		end
		it("lays a big tile where a whole one fits and small tiles round it", function()
			expect(spots(area({}, "carpet", 16, 0, 25, 9))).toEqual({
				"carpet_big 16,0,0",
				"carpet 24,0,0",
				"carpet 24,2,0",
				"carpet 24,4,0",
				"carpet 24,6,0",
				"carpet 16,8,0",
				"carpet 18,8,0",
				"carpet 20,8,0",
				"carpet 22,8,0",
				"carpet 24,8,0",
			})
		end)
		it("works the same from the big tile's card and from either corner", function()
			expect(spots(area({}, "carpet_big", 25, 9, 16, 0))).toEqual(
				spots(area({}, "carpet", 16, 0, 25, 9))
			)
		end)
		it("keeps to the plot's 2-cell grid", function()
			expect(spots(area({}, "floor_wood", 17, 1, 17, 1))).toEqual({ "floor_wood 16,0,0" })
		end)
		it("leaves floor that is already there", function()
			local tiles = area({ placed(1, "floor_wood", 16, 0, 0) }, "carpet", 16, 0, 25, 9)
			expect(#tiles).toBe(24) -- 25 small tiles in the area, less the wood one
			for _, tile in tiles do
				expect(tile.itemId).toBe("carpet")
				expect(tile.x == 16 and tile.z == 0).toBe(false)
			end
		end)
		it("lays floor only on your own land", function()
			expect(spots(area({}, "carpet", 10, 0, 17, 1, START_TILES))).toEqual({ "carpet 16,0,0" })
		end)
		it("never lays more than the batch limit, even across the whole plot", function()
			expect(#area({}, "floor_tiles", 0, 0, 63, 63)).toBe(TOOLS.batchMax)
		end)
		it("lays nothing for items that aren't floors", function()
			expect(#area({}, "wall", 16, 0, 25, 9)).toBe(0)
		end)
	end)

	describe("checking a batch", function()
		local function fit(
			layout: { BuildGrid.Placement },
			entries: { BuildGrid.Placement },
			cash: number,
			maxItems: number?
		): BuildGrid.Fit
			return BuildGrid.fitMany(
				PARAMS,
				CATALOG,
				contextFor(layout),
				layout,
				entries,
				16,
				maxItems or BuildCatalog.settings.maxItems,
				cash
			)
		end
		it("adds up the price and stops where the cash runs out", function()
			local walls = line({}, "wall", 0, 10, 20, 21, 20) -- 3 walls at $15
			local result = fit({}, walls, 40)
			expect(#result.ok).toBe(2)
			expect(result.total).toBe(30)
			expect(result.reasons[3]).toBe("TooExpensive")
			expect(#fit({}, walls, 45).ok).toBe(3)
		end)
		it("builds nothing past the first item the cash can't pay for, so a line has no hole", function()
			-- 3 walls ($15), then a Short Wall ($8) and a Pillar ($10) close the line.
			local entries = line({}, "wall", 0, 10, 20, 24, 20)
			expect(#entries).toBe(5)
			expect(entries[4].itemId).toBe("wall_short")
			expect(entries[5].itemId).toBe("pillar")
			-- $40 pays for 2 walls; the Short Wall alone would still fit in the
			-- $10 left, but it would stand apart from them.
			local result = fit({}, entries, 40)
			expect(#result.ok).toBe(2)
			expect(result.total).toBe(30)
			expect(result.reasons[3]).toBe("TooExpensive")
			expect(result.reasons[4]).toBe("TooExpensive")
			expect(result.reasons[5]).toBe("TooExpensive")
		end)
		it("checks each item against the ones before it in the same batch", function()
			local result = fit({}, { placed(0, "wall", 10, 20, 0), placed(0, "wall", 12, 20, 0) }, 1000)
			expect(#result.ok).toBe(1)
			expect(result.reasons[2]).toBe("Overlap")
		end)
		it("keeps to the seats the screens can show to", function()
			-- One screen shows to 24 seats: 12 pairs fit, the 13th doesn't.
			local layout = { placed(1, "screen", 40, 60, 0) }
			local pairs: { BuildGrid.Placement } = {}
			for k = 0, 12 do
				table.insert(pairs, placed(0, "seat_pair", 20, 10 + 2 * k, 2))
			end
			local result = fit(layout, pairs, 100000)
			expect(#result.ok).toBe(12)
			expect(result.reasons[13]).toBe("LimitReached")
		end)
		it("keeps to the cinema's item cap", function()
			local result = fit({}, line({}, "pillar", 0, 10, 20, 12, 20), 1000, 2)
			expect(#result.ok).toBe(2)
			expect(result.reasons[3]).toBe("LimitReached")
		end)
		it("never changes the layout or the occupancy it was given", function()
			local layout = { placed(1, "wall", 30, 30, 0) }
			local context = contextFor(layout)
			local before = 0
			for _ in context.occupancy.items do
				before += 1
			end
			BuildGrid.fitMany(
				PARAMS,
				CATALOG,
				context,
				layout,
				line({}, "wall", 0, 10, 20, 21, 20),
				16,
				200,
				1000
			)
			local after = 0
			for _ in context.occupancy.items do
				after += 1
			end
			expect(#layout).toBe(1)
			expect(after).toBe(before)
		end)
	end)

	describe("doors and windows into walls", function()
		local wall = placed(1, "wall", 10, 20, 0)
		it("swaps wall pieces of the same size, and nothing else", function()
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "doorway")).toBe(true)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "window_wall")).toBe(true)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, placed(2, "doorway", 0, 0, 0), "wall")).toBe(true)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "wall")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "wall_short")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "rope_barrier")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, wall, "doorway_wide")).toBe(false)
		end)
		it("costs the difference, with the wall at its full price", function()
			expect(BuildGrid.swapPrice(CATALOG, { wall }, wall, "doorway")).toBe(30 - 15)
			local door = placed(2, "doorway", 10, 20, 0)
			expect(BuildGrid.swapPrice(CATALOG, { door }, door, "wall")).toBe(15 - 30)
		end)
		it("finds the wall under any of its cells", function()
			local context = contextFor({ wall })
			local target =
				BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, { wall }, "doorway", 12, 20)
			expect(target and target.placedId).toBe(1)
			expect(BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, { wall }, "doorway", 14, 20)).toBeNil()
			expect(BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, { wall }, "pillar", 12, 20)).toBeNil()
			expect(BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, { wall }, "doorway", -1, 20)).toBeNil()
		end)
	end)

	describe("the catalog's tools", function()
		it("only name real items", function()
			for itemId, _ in TOOLS.line do
				expect(BuildCatalog.byId[itemId] ~= nil).toBe(true)
			end
			for itemId, fill in TOOLS.lineFill do
				expect(TOOLS.line[itemId]).toBe("follow")
				for _, fillId in fill do
					expect(TOOLS.line[fillId] ~= nil).toBe(true) -- a filler can be drawn too
				end
			end
			for itemId, pair in TOOLS.area do
				expect(BuildCatalog.byId[itemId].floor).toBe(true)
				expect(BuildCatalog.byId[pair.big].floor).toBe(true)
				expect(BuildCatalog.byId[pair.small].floor).toBe(true)
			end
		end)
		it("never let a drag place counters, screens or doorways", function()
			for _, def in BuildCatalog.items do
				if def.counterTag or def.audience or def.walkway or def.required then
					expect(BuildGrid.dragsAllow(TOOLS, def.id)).toBe(false)
				end
			end
			expect(BuildGrid.dragsAllow(TOOLS, "wall_short")).toBe(true)
			expect(BuildGrid.dragsAllow(TOOLS, "carpet_big")).toBe(true)
		end)
		it("give wall lines 1-cell-thick pieces, closed by narrower ones", function()
			for itemId, kind in TOOLS.line do
				if kind == "follow" then
					expect(BuildCatalog.byId[itemId].depth).toBe(1)
				end
			end
			for itemId, fill in TOOLS.lineFill do
				local width = BuildCatalog.byId[itemId].width
				for _, fillId in fill do
					expect(BuildCatalog.byId[fillId].width < width).toBe(true)
					width = BuildCatalog.byId[fillId].width -- biggest first
				end
			end
		end)
		it("price big floor tiles the same per square, so a drag never changes the cost", function()
			for _, pair in TOOLS.area do
				local big, small = BuildCatalog.byId[pair.big], BuildCatalog.byId[pair.small]
				expect(big.price / (big.width * big.depth)).toBe(small.price / (small.width * small.depth))
				expect(big.width % small.width).toBe(0)
				expect(big.depth % small.depth).toBe(0)
			end
		end)
		it("swap wall pieces that have another of their size to swap with", function()
			local bySize: { [string]: number } = {}
			for itemId in TOOLS.swap do
				local def = BuildCatalog.byId[itemId]
				expect(def.category).toBe("Walls")
				expect(def.depth).toBe(1)
				local size = `{def.width}x{def.depth}`
				bySize[size] = (bySize[size] or 0) + 1
			end
			-- A wall and what swaps into it (4 cells), a short wall and a slim
			-- window (2), and the wide doorways for one another (6, D-043).
			expect(bySize).toEqual({ ["2x1"] = 2, ["4x1"] = 9, ["6x1"] = 5 })
		end)
		it("let one drag floor the whole plot with big tiles", function()
			expect(TOOLS.batchMax >= (PARAMS.cols * PARAMS.rows) // (8 * 8)).toBe(true)
		end)
	end)
end
