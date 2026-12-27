--!strict
local TestKit = require("./TestKit")
local GuestPath = require("../src/shared/Logic/GuestPath")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")

type Cell = GuestPath.Cell
type Grid = GuestPath.Grid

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

local function cell(x: number, z: number): Cell
	return { x = x, z = z }
end

local function same(a: Cell, b: Cell): boolean
	return a.x == b.x and a.z == b.z
end

-- Every step moves one cell (diagonals included), onto an open cell, and a
-- diagonal step has both side cells open.
local function isValidPath(grid: Grid, path: { Cell }): boolean
	for index = 2, #path do
		local a, b = path[index - 1], path[index]
		local dx, dz = b.x - a.x, b.z - a.z
		if math.abs(dx) > 1 or math.abs(dz) > 1 or (dx == 0 and dz == 0) then
			return false
		end
		if not GuestPath.isOpen(grid, b.x, b.z) then
			return false
		end
		if dx ~= 0 and dz ~= 0 then
			if not GuestPath.isOpen(grid, a.x + dx, a.z) or not GuestPath.isOpen(grid, a.x, a.z + dz) then
				return false
			end
		end
	end
	return true
end

-- The whole walk (from, the corners, to) in clear straight lines, except
-- the first leg out of a blocked start and the last leg into a blocked end.
local function walkIsClear(grid: Grid, from: Cell, corners: { Cell }, to: Cell): boolean
	local points: { Cell } = { from }
	for _, corner in corners do
		table.insert(points, corner)
	end
	table.insert(points, to)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local outOfBlockedStart = index == 2 and not GuestPath.isOpen(grid, a.x, a.z)
		local intoBlockedEnd = index == #points and not GuestPath.isOpen(grid, b.x, b.z)
		if not outOfBlockedStart and not intoBlockedEnd and not GuestPath.clearLine(grid, a, b) then
			return false
		end
	end
	return true
end

-- The starter cinema before D-056, kept here as it was: the walks below
-- (and the PR #14 Studio test they follow) were drawn on it. The starter
-- cinema new players get now has its own tests (StarterCinema.spec.luau).
-- Only the snack bar starts a cell further back than it did: it is 3 deep
-- now (D-102), and its front, where the line starts, is where it was.
local CLASSIC_STARTER: { BuildGrid.StarterEntry } = {
	{ itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
	{ itemId = "snack_bar", x = 37, z = 4, rotation = 2 },
	{ itemId = "screen", x = 22, z = 30, rotation = 0 },
	{ itemId = "seat_row", x = 28, z = 20, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 23, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 26, rotation = 2 },
	{ itemId = "projector", x = 31, z = 10, rotation = 2 },
	{ itemId = "plant", x = 18, z = 2, rotation = 0 },
	{ itemId = "plant", x = 45, z = 2, rotation = 0 },
}

local function starterGrid(): (Grid, BuildGrid.Params, { BuildGrid.Placement })
	local params = BuildGrid.paramsFor(4, 4, 32, 2)
	local catalog: BuildGrid.Catalog = {}
	for _, def in BuildCatalog.items do
		catalog[def.id] = def
	end
	local layout = BuildGrid.fromStarter(CLASSIC_STARTER, 1)
	local occupancy = BuildGrid.occupancy(params, catalog, layout)
	local blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy)
	return { cols = params.cols, rows = params.rows, blocked = blocked }, params, layout
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("isOpen", function()
		it("is false off the grid and on blocked cells", function()
			local grid = draw({ ".#", ".." })
			expect(GuestPath.isOpen(grid, 0, 0)).toBe(true)
			expect(GuestPath.isOpen(grid, 1, 0)).toBe(false)
			expect(GuestPath.isOpen(grid, -1, 0)).toBe(false)
			expect(GuestPath.isOpen(grid, 2, 1)).toBe(false)
			expect(GuestPath.isOpen(grid, 0, 2)).toBe(false)
		end)
	end)

	describe("find", function()
		it("walks straight across open floor", function()
			local grid = draw({ ".....", ".....", "....." })
			local path = GuestPath.find(grid, cell(0, 1), cell(4, 1))
			assert(path, "no path")
			expect(#path).toBe(5)
			expect(isValidPath(grid, path)).toBe(true)
		end)

		it("goes around a wall by the shortest way", function()
			local grid = draw({
				".....",
				".###.",
				".....",
			})
			local path = GuestPath.find(grid, cell(2, 0), cell(2, 2))
			assert(path, "no path")
			expect(same(path[1], cell(2, 0))).toBe(true)
			expect(same(path[#path], cell(2, 2))).toBe(true)
			expect(isValidPath(grid, path)).toBe(true)
			expect(#path).toBe(7) -- 6 steps: no diagonal can clip the wall's corners
		end)

		it("keeps a cell off a wall where there is room (arms stick out)", function()
			local grid = draw({
				"#########",
				".........",
				".........",
				".........",
			})
			local path = GuestPath.find(grid, cell(0, 1), cell(8, 1))
			assert(path, "no path")
			expect(isValidPath(grid, path)).toBe(true)
			for index = 2, #path - 1 do
				expect(path[index].z >= 2).toBe(true) -- never along the wall's own row of cells
			end
		end)

		it("returns nil when the way is walled off", function()
			local grid = draw({ ".#.", ".#.", ".#." })
			expect(GuestPath.find(grid, cell(0, 0), cell(2, 2))).toBeNil()
		end)

		it("never squeezes diagonally between two items", function()
			local grid = draw({ ".#", "#." })
			expect(GuestPath.find(grid, cell(0, 0), cell(1, 1))).toBeNil()
		end)

		it("can start on a blocked cell (standing up from a seat)", function()
			local grid = draw({ "#.", ".." })
			local path = GuestPath.find(grid, cell(0, 0), cell(1, 1))
			assert(path, "no path")
			expect(#path).toBe(2)
		end)

		it("returns nil for a blocked goal or a start off the grid", function()
			local grid = draw({ "..", ".#" })
			expect(GuestPath.find(grid, cell(0, 0), cell(1, 1))).toBeNil()
			expect(GuestPath.find(grid, cell(5, 0), cell(0, 1))).toBeNil()
		end)

		it("returns just the start when already there", function()
			local grid = draw({ "..", ".." })
			local path = GuestPath.find(grid, cell(1, 0), cell(1, 0))
			assert(path, "no path")
			expect(#path).toBe(1)
		end)
	end)

	describe("clearLine", function()
		it("is true across open floor, including diagonals", function()
			local grid = draw({ ".....", ".....", ".....", ".....", "....." })
			expect(GuestPath.clearLine(grid, cell(0, 0), cell(4, 4))).toBe(true)
			expect(GuestPath.clearLine(grid, cell(0, 4), cell(4, 1))).toBe(true)
		end)

		it("is false through a blocked cell", function()
			local grid = draw({ ".....", ".....", "..#..", ".....", "....." })
			expect(GuestPath.clearLine(grid, cell(0, 0), cell(4, 4))).toBe(false)
			expect(GuestPath.clearLine(grid, cell(0, 2), cell(4, 2))).toBe(false)
		end)

		it("is false through a diagonal gap between two items", function()
			local grid = draw({ ".#", "#." })
			expect(GuestPath.clearLine(grid, cell(0, 0), cell(1, 1))).toBe(false)
		end)

		it("is true along a one-cell aisle", function()
			local grid = draw({ "#####", ".....", "#####" })
			expect(GuestPath.clearLine(grid, cell(0, 1), cell(4, 1))).toBe(true)
		end)

		it("is false off the grid", function()
			local grid = draw({ "...", "..." })
			expect(GuestPath.clearLine(grid, cell(0, 0), cell(3, 0))).toBe(false)
		end)
	end)

	describe("straighten", function()
		it("turns a path across open floor into one straight line", function()
			local grid = draw({ "......", "......", "......", "......", "......", "......" })
			local path = GuestPath.find(grid, cell(0, 0), cell(5, 3))
			assert(path, "no path")
			local straight = GuestPath.straighten(grid, path)
			expect(#straight).toBe(2)
			expect(same(straight[1], cell(0, 0))).toBe(true)
			expect(same(straight[2], cell(5, 3))).toBe(true)
		end)

		it("keeps the corners of a winding corridor", function()
			local grid = draw({
				"...##",
				"##.##",
				"##...",
			})
			local path = GuestPath.find(grid, cell(0, 0), cell(4, 2))
			assert(path, "no path")
			local straight = GuestPath.straighten(grid, path)
			expect(#straight).toBe(4)
			expect(same(straight[2], cell(2, 0))).toBe(true)
			expect(same(straight[3], cell(2, 2))).toBe(true)
			for index = 2, #straight do
				expect(GuestPath.clearLine(grid, straight[index - 1], straight[index])).toBe(true)
			end
		end)
	end)

	describe("nearestOpen", function()
		it("returns the cell itself when it is open", function()
			local grid = draw({ "...", "...", "..." })
			local found = GuestPath.nearestOpen(grid, cell(1, 1), 3, cell(0, 0))
			assert(found, "none found")
			expect(same(found, cell(1, 1))).toBe(true)
		end)

		it("picks the side nearer where the guest is going", function()
			local grid = draw({
				".....",
				"#####",
				".....",
			})
			local up = GuestPath.nearestOpen(grid, cell(2, 1), 3, cell(2, 0))
			local down = GuestPath.nearestOpen(grid, cell(2, 1), 3, cell(2, 2))
			assert(up and down, "none found")
			expect(same(up, cell(2, 0))).toBe(true)
			expect(same(down, cell(2, 2))).toBe(true)
		end)

		it("returns nil when nothing is open that close", function()
			local grid = draw({ "#####", "#####", "#####", "#####", "....." })
			expect(GuestPath.nearestOpen(grid, cell(2, 0), 2, cell(2, 4))).toBeNil()
			local far = GuestPath.nearestOpen(grid, cell(2, 0), 4, cell(2, 4))
			assert(far, "none found within 4")
			expect(same(far, cell(2, 4))).toBe(true)
		end)
	end)

	describe("corners", function()
		it("is empty when the straight line is clear", function()
			local grid = draw({ ".....", ".....", "....." })
			expect(#GuestPath.corners(grid, cell(0, 0), cell(4, 2))).toBe(0)
		end)

		it("is empty for a walk that stays in one cell", function()
			local grid = draw({ "#." })
			expect(#GuestPath.corners(grid, cell(0, 0), cell(0, 0))).toBe(0)
		end)

		it("lists the turns of a winding corridor, not its ends", function()
			local grid = draw({
				"...##",
				"##.##",
				"##...",
			})
			local corners = GuestPath.corners(grid, cell(0, 0), cell(4, 2))
			expect(#corners).toBe(2)
			expect(same(corners[1], cell(2, 0))).toBe(true)
			expect(same(corners[2], cell(2, 2))).toBe(true)
			expect(walkIsClear(grid, cell(0, 0), corners, cell(4, 2))).toBe(true)
		end)

		it("goes around a wall in clear straight lines", function()
			local grid = draw({
				".......",
				".......",
				".#####.",
				".......",
				".......",
			})
			local corners = GuestPath.corners(grid, cell(3, 0), cell(3, 4))
			expect(#corners > 0).toBe(true)
			expect(walkIsClear(grid, cell(3, 0), corners, cell(3, 4))).toBe(true)
		end)

		it("steps away from a wall instead of walking along it", function()
			local grid = draw({
				"#########",
				".........",
				".........",
				".........",
			})
			local corners = GuestPath.corners(grid, cell(0, 1), cell(8, 1))
			expect(corners).toEqual({ cell(1, 2), cell(7, 2) })
			expect(walkIsClear(grid, cell(0, 1), corners, cell(8, 1))).toBe(true)
			-- A short walk along it (moving up a line: line spots are 1 or 2 cells
			-- apart) stays one straight step.
			expect(#GuestPath.corners(grid, cell(0, 1), cell(2, 1))).toBe(0)
			expect(#GuestPath.corners(grid, cell(3, 1), cell(5, 1))).toBe(0)
		end)

		it("still walks a one-cell aisle in one straight line", function()
			local grid = draw({ "#########", ".........", "#########" })
			expect(#GuestPath.corners(grid, cell(0, 1), cell(8, 1))).toBe(0)
		end)

		it("is empty when there is no way around (walk straight through)", function()
			local grid = draw({ ".#.", ".#.", ".#." })
			expect(#GuestPath.corners(grid, cell(0, 1), cell(2, 1))).toBe(0)
		end)

		it("steps out of a blocked start on the side it is heading to", function()
			local grid = draw({
				".......",
				".#####.",
				".......",
			})
			-- Seated in the middle of a row (z = 1), leaving toward z = 2.
			local corners = GuestPath.corners(grid, cell(3, 1), cell(6, 2))
			expect(walkIsClear(grid, cell(3, 1), corners, cell(6, 2))).toBe(true)
			local first = corners[1]
			if first then
				expect(first.z).toBe(2) -- never back out the other side of the row
			end
		end)

		it("ends next to a blocked goal, on the guest's side", function()
			local grid = draw({
				".....",
				".....",
				"#####",
				".....",
			})
			local corners = GuestPath.corners(grid, cell(0, 0), cell(4, 2))
			expect(walkIsClear(grid, cell(0, 0), corners, cell(4, 2))).toBe(true)
			for _, corner in corners do
				expect(corner.z < 2).toBe(true)
			end
		end)
	end)

	describe("stillClear (the player builds while guests walk)", function()
		local function ahead(corners: { Cell }, to: Cell): { Cell }
			local points = table.clone(corners)
			table.insert(points, to)
			return points
		end

		it("keeps a walk around a wall when nothing new is in its way", function()
			local grid = draw({
				".......",
				".......",
				".#####.",
				".......",
				".......",
			})
			local corners = GuestPath.corners(grid, cell(3, 0), cell(3, 4))
			expect(GuestPath.stillClear(grid, cell(3, 0), ahead(corners, cell(3, 4)))).toBe(true)
		end)

		it("is not clear once a wall is built across the way ahead", function()
			local before = draw({ ".......", ".......", ".......", ".......", "......." })
			local corners = GuestPath.corners(before, cell(3, 0), cell(3, 4))
			expect(#corners).toBe(0) -- straight across
			local after = draw({ ".......", ".......", ".#####.", ".......", "......." })
			expect(GuestPath.stillClear(after, cell(3, 0), ahead(corners, cell(3, 4)))).toBe(false)
			-- The new walk goes around it.
			local again = GuestPath.corners(after, cell(3, 0), cell(3, 4))
			expect(walkIsClear(after, cell(3, 0), again, cell(3, 4))).toBe(true)
			expect(GuestPath.stillClear(after, cell(3, 0), ahead(again, cell(3, 4)))).toBe(true)
		end)

		it("ignores what is built behind the guest", function()
			local grid = draw({
				".......",
				".#####.",
				".......",
				".......",
			})
			-- Walked from (3, 0) around the wall and is now at (6, 2), heading to (3, 3).
			expect(GuestPath.stillClear(grid, cell(6, 2), { cell(3, 3) })).toBe(true)
		end)

		it("walks to a blocked spot (a seat) from the open cell nearest it", function()
			local grid = draw({
				".....",
				".....",
				"#####",
				".....",
			})
			expect(GuestPath.stillClear(grid, cell(0, 0), { cell(4, 2) })).toBe(true)
			-- A wall between the guest and that open cell: not clear any more.
			local walled = draw({
				".....",
				"..###",
				"#####",
				".....",
			})
			expect(GuestPath.stillClear(walled, cell(0, 0), { cell(4, 2) })).toBe(false)
		end)

		it("is not clear for a guest something was built on top of", function()
			local grid = draw({ "...", ".#.", "..." })
			expect(GuestPath.stillClear(grid, cell(1, 1), { cell(1, 2), cell(2, 2) })).toBe(false)
		end)

		it("is clear with nothing left to walk", function()
			local grid = draw({ "#.." })
			expect(GuestPath.stillClear(grid, cell(1, 0), {})).toBe(true)
			expect(GuestPath.stillClear(grid, cell(1, 0), { cell(1, 0) })).toBe(true)
		end)
	end)

	describe("reachable and canReach", function()
		it("reaches every open cell of an open room", function()
			local grid = draw({ "...", "...", "..." })
			local reach = GuestPath.reachable(grid, cell(0, 0))
			local count = 0
			for _ in reach do
				count += 1
			end
			expect(count).toBe(9)
		end)

		it("stops at a wall and at a diagonal gap", function()
			local grid = draw({
				"..#..",
				"..#..",
				".#...",
			})
			local reach = GuestPath.reachable(grid, cell(0, 0))
			expect(GuestPath.canReach(grid, reach, cell(1, 1))).toBe(true)
			expect(GuestPath.canReach(grid, reach, cell(3, 0))).toBe(false)
			expect(GuestPath.canReach(grid, reach, cell(2, 2))).toBe(false) -- only diagonally past (1, 1)
		end)

		it("counts a blocked spot when an open cell next to it can be reached", function()
			local grid = draw({
				".....",
				".###.",
				".....",
			})
			local reach = GuestPath.reachable(grid, cell(0, 0))
			expect(GuestPath.canReach(grid, reach, cell(2, 1))).toBe(true) -- a seat in a row
		end)

		it("a seat in a walled-in room cannot be reached", function()
			local grid = draw({
				"........",
				"..####..",
				"..#..#..",
				"..####..",
				"........",
			})
			local reach = GuestPath.reachable(grid, cell(0, 0))
			expect(GuestPath.canReach(grid, reach, cell(3, 2))).toBe(false)
			expect(GuestPath.canReach(grid, reach, cell(7, 4))).toBe(true)
		end)

		it("starts from the nearest open cell when the entrance is blocked", function()
			local grid = draw({ "#..", "..." })
			local reach = GuestPath.reachable(grid, cell(0, 0))
			expect(GuestPath.canReach(grid, reach, cell(2, 1))).toBe(true)
		end)
	end)

	describe("with the build grid", function()
		it("a doorway's opening is the middle 2 of its 4 cells, at every turn", function()
			local doorway = BuildCatalog.byId.doorway
			for rotation = 0, 3 do
				local placement = { placedId = 1, itemId = "doorway", x = 10, z = 10, rotation = rotation }
				local rect = BuildGrid.walkwayRect(doorway, placement)
				assert(rect, "no walkway")
				local footprint = BuildGrid.footprint(doorway, placement)
				local width = rect.x1 - rect.x0
				local depth = rect.z1 - rect.z0
				expect(width * depth).toBe(2)
				expect(rect.x0 >= footprint.x0 and rect.x1 <= footprint.x1).toBe(true)
				expect(rect.z0 >= footprint.z0 and rect.z1 <= footprint.z1).toBe(true)
				if rotation % 2 == 0 then
					expect(rect.x0).toBe(footprint.x0 + 1)
				else
					expect(rect.z0).toBe(footprint.z0 + 1)
				end
			end
		end)

		it("items without a walkway have none", function()
			local wall = BuildCatalog.byId.wall
			local placement = { placedId = 1, itemId = "wall", x = 0, z = 0, rotation = 0 }
			expect(BuildGrid.walkwayRect(wall, placement)).toBeNil()
		end)

		it("blocks items, but not carpets, lanes or a doorway's opening", function()
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			local layout: { BuildGrid.Placement } = {
				{ placedId = 1, itemId = "doorway", x = 20, z = 10, rotation = 0 }, -- cells 20..23, z 10
				{ placedId = 2, itemId = "carpet", x = 30, z = 10, rotation = 0 },
				{ placedId = 3, itemId = "ticket_booth", x = 40, z = 10, rotation = 0 }, -- lane in front (z < 10)
			}
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			local blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy)
			local function isBlocked(x: number, z: number): boolean
				return blocked[BuildGrid.cellIndex(params, x, z)] == true
			end
			expect(isBlocked(20, 10)).toBe(true) -- left post
			expect(isBlocked(21, 10)).toBe(false) -- the opening
			expect(isBlocked(22, 10)).toBe(false)
			expect(isBlocked(23, 10)).toBe(true) -- right post
			expect(isBlocked(30, 10)).toBe(false) -- carpet
			expect(isBlocked(41, 10)).toBe(true) -- the booth
			expect(isBlocked(41, 9)).toBe(false) -- its lane
		end)

		it("guests walk through a doorway in a wall across the plot", function()
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			local layout: { BuildGrid.Placement } = {}
			for x = 0, params.cols - 4, 4 do
				local itemId = if x == 32 then "doorway" else "wall"
				table.insert(layout, { placedId = #layout + 1, itemId = itemId, x = x, z = 20, rotation = 0 })
			end
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			local grid: Grid = {
				cols = params.cols,
				rows = params.rows,
				blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy),
			}
			local from, to = cell(10, 10), cell(10, 30)
			local corners = GuestPath.corners(grid, from, to)
			expect(#corners > 0).toBe(true)
			expect(walkIsClear(grid, from, corners, to)).toBe(true)
			local throughDoor = false
			local points = { from }
			for _, corner in corners do
				table.insert(points, corner)
			end
			table.insert(points, to)
			for index = 2, #points do
				local a, b = points[index - 1], points[index]
				if (a.z < 20) ~= (b.z < 20) or a.z == 20 or b.z == 20 then
					-- This leg crosses the wall line: it must do it in the opening.
					local t = (20.5 - (a.z + 0.5)) / (b.z - a.z)
					local x = a.x + 0.5 + (b.x - a.x) * t
					if x >= 33 and x <= 35 then
						throughDoor = true
					end
				end
			end
			expect(throughDoor).toBe(true)
		end)

		-- A wall of 16 items across the plot at z = 20, with a doorway at cells
		-- 32 to 35 (its opening: cells 33 and 34, middle line at x = 34).
		local function wallWithDoorway(blockInFront: boolean?): Grid
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			local layout: { BuildGrid.Placement } = {}
			for x = 0, params.cols - 4, 4 do
				local itemId = if x == 32 then "doorway" else "wall"
				table.insert(layout, { placedId = #layout + 1, itemId = itemId, x = x, z = 20, rotation = 0 })
			end
			if blockInFront then
				-- A plant (1 cell) right in front of the opening's left cell.
				table.insert(
					layout,
					{ placedId = #layout + 1, itemId = "plant", x = 33, z = 19, rotation = 0 }
				)
			end
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			return {
				cols = params.cols,
				rows = params.rows,
				blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy),
				doors = BuildGrid.walkways(catalog, layout),
			}
		end

		-- Where each leg of a walk crosses the wall line (z = 20.5 in cell units).
		local function wallCrossings(from: Cell, corners: { Cell }, to: Cell): { number }
			local points = { from }
			for _, corner in corners do
				table.insert(points, corner)
			end
			table.insert(points, to)
			local crossings: { number } = {}
			for index = 2, #points do
				local a, b = points[index - 1], points[index]
				local az, bz = a.z + 0.5, b.z + 0.5
				if (az < 20.5) ~= (bz < 20.5) then
					local t = (20.5 - az) / (bz - az)
					table.insert(crossings, a.x + 0.5 + (b.x - a.x) * t)
				end
			end
			return crossings
		end

		it("lists every doorway's opening for the walks", function()
			local grid = wallWithDoorway()
			local doors = grid.doors
			assert(doors, "no doors")
			expect(doors).toEqual({ { x0 = 33, z0 = 20, x1 = 35, z1 = 21 } })
		end)

		it("walks a doorway down the middle of its opening, not 1 stud off it", function()
			local grid = wallWithDoorway()
			-- From the side: a walk with turns.
			local from, to = cell(10, 10), cell(10, 30)
			local corners = GuestPath.corners(grid, from, to)
			expect(wallCrossings(from, corners, to)).toEqual({ 34 })
			expect(walkIsClear(grid, from, corners, to)).toBe(true)
			-- Straight at it through one of the opening's cells: still the middle,
			-- lined up 3 cells before the wall so a long beak clears the posts.
			from, to = cell(33, 10), cell(33, 30)
			corners = GuestPath.corners(grid, from, to)
			expect(corners).toEqual({ { x = 33.5, z = 17 }, { x = 33.5, z = 23 } })
			-- And the other way round.
			corners = GuestPath.corners(grid, to, from)
			expect(corners).toEqual({ { x = 33.5, z = 23 }, { x = 33.5, z = 17 } })
			-- Going to a spot 1 cell past the doorway: the whole run-up before it,
			-- and past it only as far as that spot (no walking back).
			corners = GuestPath.corners(grid, from, cell(33, 22))
			expect(corners).toEqual({ { x = 33.5, z = 17 }, { x = 33.5, z = 22 } })
			-- Standing right in front of it: lines up where they stand, no step back.
			corners = GuestPath.corners(grid, cell(33, 18), to)
			expect(corners).toEqual({ { x = 33.5, z = 18 }, { x = 33.5, z = 23 } })
			-- Standing beside it against the wall, far to the side: a little back
			-- out is fine, to line up 3 cells out.
			corners = GuestPath.corners(grid, cell(45, 18), to)
			expect(corners).toEqual({ { x = 33.5, z = 17 }, { x = 33.5, z = 23 } })
		end)

		it("keeps the old way through when the opening's middle is built in front of", function()
			local grid = wallWithDoorway(true)
			local from, to = cell(36, 10), cell(36, 30)
			local corners = GuestPath.corners(grid, from, to)
			local crossings = wallCrossings(from, corners, to)
			expect(#crossings).toBe(1)
			-- Through the opening's right cell (34), clear of the plant, as before.
			expect(crossings[1] > 34.4 and crossings[1] < 34.6).toBe(true)
			expect(walkIsClear(grid, from, corners, to)).toBe(true)
			for _, corner in corners do
				expect(corner.x % 1).toBe(0) -- no half-cell corner on the middle line
			end
		end)

		it("walks the Wide Doorway and the Curtain Door down the middle too (D-030)", function()
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			for _, doorId in { "doorway_wide", "curtain_doorway" } do
				-- A wall across the plot at z = 20: walls on cells 0 to 31, the door
				-- on 32 to 37 (its opening: the middle 4 cells, 33 to 36, middle line
				-- at x = 35), walls on 38 to 61 and a short wall on 62 and 63.
				local layout: { BuildGrid.Placement } = {}
				local function add(itemId: string, x: number)
					table.insert(
						layout,
						{ placedId = #layout + 1, itemId = itemId, x = x, z = 20, rotation = 0 }
					)
				end
				for x = 0, 28, 4 do
					add("wall", x)
				end
				add(doorId, 32)
				for x = 38, 58, 4 do
					add("wall", x)
				end
				add("wall_short", 62)
				local occupancy = BuildGrid.occupancy(params, catalog, layout)
				local grid: Grid = {
					cols = params.cols,
					rows = params.rows,
					blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy),
					doors = BuildGrid.walkways(catalog, layout),
				}
				expect(grid.doors).toEqual({ { x0 = 33, z0 = 20, x1 = 37, z1 = 21 } })
				for _, walk in { { cell(10, 10), cell(10, 30) }, { cell(50, 30), cell(50, 10) } } do
					local from, to = walk[1], walk[2]
					local corners = GuestPath.corners(grid, from, to)
					expect(wallCrossings(from, corners, to)).toEqual({ 35 })
					expect(walkIsClear(grid, from, corners, to)).toBe(true)
				end
			end
		end)

		-- The classic starter cinema with its seats walled in on three sides (the screen
		-- is the fourth) and a doorway in the middle of the front wall, as in the
		-- PR #14 Studio test: front wall z = 18 (x 22..41, the doorway x 30..33,
		-- its opening cells 31 and 32, middle line x = 32), side walls x = 21
		-- and 42 (z 18..29).
		local function walledSeats(): (Grid, BuildGrid.Params, { BuildGrid.Placement })
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			local layout = BuildGrid.fromStarter(CLASSIC_STARTER, 1)
			local function add(itemId: string, x: number, z: number, rotation: number)
				table.insert(
					layout,
					{ placedId = #layout + 1, itemId = itemId, x = x, z = z, rotation = rotation }
				)
			end
			for _, x in { 22, 26, 34, 38 } do
				add("wall", x, 18, 0)
			end
			add("doorway", 30, 18, 0)
			for _, z in { 18, 22, 26 } do
				add("wall", 21, z, 1)
				add("wall", 42, z, 1)
			end
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			return {
				cols = params.cols,
				rows = params.rows,
				blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy),
				doors = BuildGrid.walkways(catalog, layout),
			},
				params,
				layout
		end

		-- Where GuestNpcs sends a guest for each seat: 2.5 studs behind it.
		local function seatApproaches(params: BuildGrid.Params, layout: { BuildGrid.Placement }): { Cell }
			local approaches: { Cell } = {}
			for _, placement in layout do
				local def = BuildCatalog.byId[placement.itemId]
				for _, seat in BuildGrid.seatSpots(params, def, placement) do
					local bx, bz = BuildGrid.rotate(0, 2.5, seat.rotation)
					table.insert(approaches, cell(BuildGrid.cellAt(params, seat.x + bx, seat.z + bz)))
				end
			end
			return approaches
		end

		it("lines up with a doorway 3 cells before it, coming from the side (PR #14 re-check)", function()
			local grid, params, layout = walledSeats()
			local snackBar = BuildCatalog.byId.snack_bar
			local spots: { Cell } = {}
			for _, placement in layout do
				if placement.itemId == "snack_bar" then
					local settings = BuildCatalog.settings
					for _, spot in
						BuildGrid.lineSpots(
							params,
							snackBar,
							placement,
							12,
							settings.lineSpacing,
							settings.lineGap,
							settings.lineFold
						)
					do
						table.insert(spots, cell(BuildGrid.cellAt(params, spot.x, spot.z)))
					end
				end
			end
			expect(#spots).toBe(12)
			local approaches = seatApproaches(params, layout)
			expect(#approaches).toBe(12)
			local walks = 0
			for _, from in { spots[1], spots[6], spots[12] } do
				for _, to in approaches do
					local corners = GuestPath.corners(grid, from, to)
					expect(walkIsClear(grid, from, corners, to)).toBe(true)
					-- On the middle line (cell 31.5 = x 32) 2.5 cells before the
					-- opening, then straight through it: a long beak turning onto the
					-- line there clears the posts (it needs 1.9 cells).
					expect(corners[1]).toEqual({ x = 31.5, z = 15 })
					expect(corners[2].x).toBe(31.5)
					expect(corners[2].z >= 19).toBe(true) -- past the opening (cells z 18)
					walks += 1
				end
			end
			expect(walks).toBe(36)
		end)

		it("walks out of the walled seats a cell clear of the walls outside", function()
			local grid, params, layout = walledSeats()
			local exit = cell(BuildGrid.cellAt(params, 30, -20)) -- Greybox marker
			for _, from in seatApproaches(params, layout) do
				local corners = GuestPath.corners(grid, from, exit)
				expect(walkIsClear(grid, from, corners, exit)).toBe(true)
				-- Out through the middle line...
				local out: number? = nil
				for index, corner in corners do
					if corner.x == 31.5 and corner.z == 15 then
						out = index
					end
				end
				assert(out, "the walk does not leave through the doorway's middle line")
				-- ...and from there on, no arm in a wall.
				local points: { Cell } = {}
				for index = out, #corners do
					table.insert(points, corners[index])
				end
				table.insert(points, exit)
				for index = 2, #points do
					expect(GuestPath.comfortLine(grid, points[index - 1], points[index])).toBe(true)
				end
			end
		end)

		it("in the classic starter cinema, guests reach every seat and the exit in clear lines", function()
			local grid, params, layout = starterGrid()
			local entrance = cell(BuildGrid.cellAt(params, -30, -20)) -- Greybox markers
			local exit = cell(BuildGrid.cellAt(params, 30, -20))
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			local checked = 0
			for _, placement in layout do
				local def = catalog[placement.itemId]
				for _, seat in BuildGrid.seatSpots(params, def, placement) do
					-- GuestNpcs walks to 2.5 studs behind the seat (away from where it faces).
					local bx, bz = BuildGrid.rotate(0, 2.5, seat.rotation)
					local approach = cell(BuildGrid.cellAt(params, seat.x + bx, seat.z + bz))
					local inbound = GuestPath.corners(grid, entrance, approach)
					expect(walkIsClear(grid, entrance, inbound, approach)).toBe(true)
					local seatCell = cell(BuildGrid.cellAt(params, seat.x, seat.z))
					local outbound = GuestPath.corners(grid, seatCell, exit)
					expect(walkIsClear(grid, seatCell, outbound, exit)).toBe(true)
					checked += 1
				end
			end
			expect(checked).toBe(12)
		end)

		it("in the classic starter cinema, the exit, both lines and every seat can be reached", function()
			local grid, params, layout = starterGrid()
			local reach = GuestPath.reachable(grid, cell(BuildGrid.cellAt(params, -30, -20)))
			local function reachable(x: number, z: number): boolean
				return GuestPath.canReach(grid, reach, cell(BuildGrid.cellAt(params, x, z)))
			end
			expect(reachable(30, -20)).toBe(true) -- the exit
			local checked = 0
			for _, placement in layout do
				local def = BuildCatalog.byId[placement.itemId]
				if def.lane then
					local spots = BuildGrid.lineSpots(params, def, placement, 1, 3.5, 2)
					expect(reachable(spots[1].x, spots[1].z)).toBe(true)
					checked += 1
				end
				for _, seat in BuildGrid.seatSpots(params, def, placement) do
					local bx, bz = BuildGrid.rotate(0, 2.5, seat.rotation)
					expect(reachable(seat.x + bx, seat.z + bz)).toBe(true)
					checked += 1
				end
			end
			expect(checked).toBe(14) -- 2 lines and 12 seats
		end)

		it("walling in the seats makes them unreachable", function()
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local catalog: BuildGrid.Catalog = {}
			for _, def in BuildCatalog.items do
				catalog[def.id] = def
			end
			-- One seat at cells 30..31, z 40..41 inside a ring of walls.
			local layout: { BuildGrid.Placement } = {
				{ placedId = 1, itemId = "seat", x = 30, z = 40, rotation = 0 },
			}
			local function wall(x: number, z: number, rotation: number)
				table.insert(
					layout,
					{ placedId = #layout + 1, itemId = "wall", x = x, z = z, rotation = rotation }
				)
			end
			wall(28, 37, 0) -- across the front: cells 28..31, z 37
			wall(32, 37, 0) -- cells 32..35, z 37
			wall(28, 44, 0) -- across the back
			wall(32, 44, 0)
			wall(27, 37, 1) -- down the left: cells x 27, z 37..40
			wall(27, 41, 1) -- z 41..44
			wall(36, 37, 1) -- down the right
			wall(36, 41, 1)
			local occupancy = BuildGrid.occupancy(params, catalog, layout)
			local grid: Grid = {
				cols = params.cols,
				rows = params.rows,
				blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy),
			}
			local reach = GuestPath.reachable(grid, cell(BuildGrid.cellAt(params, -30, -20)))
			expect(GuestPath.canReach(grid, reach, cell(30, 39))).toBe(false)
			-- Swap one wall for a doorway: now they can.
			layout[2] = { placedId = 2, itemId = "doorway", x = 28, z = 37, rotation = 0 }
			occupancy = BuildGrid.occupancy(params, catalog, layout)
			grid.blocked = BuildGrid.blockedForGuests(params, catalog, layout, occupancy)
			reach = GuestPath.reachable(grid, cell(BuildGrid.cellAt(params, -30, -20)))
			expect(GuestPath.canReach(grid, reach, cell(30, 39))).toBe(true)
		end)
	end)
end
