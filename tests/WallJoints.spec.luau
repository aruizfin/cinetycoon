--!strict
-- Walls that meet (D-099, docs/36-BUILDING-REBUILD.md): how far each end of
-- a wall piece is drawn past its own squares, or short of them, so there is
-- never a gap at a corner, a T or a pillar and nothing sticks out.
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local WallJoints = require("../src/shared/Logic/WallJoints")

type Placement = BuildGrid.Placement
type Segment = { x0: number, z0: number, x1: number, z1: number }

local params = BuildGrid.paramsFor(4, 4, 32, 2) -- 64 x 64 squares, 16 to a land tile
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end
local CELL = params.cellSize
local HALF = 0.5 -- studs: half a wall's thickness

local nextId = 0
-- A piece at (x, z), running along X, or along Z with `alongZ`.
local function put(
	itemId: string,
	x: number,
	z: number,
	alongZ: boolean?,
	extra: { [string]: any }?
): Placement
	nextId += 1
	local placement: any =
		{ placedId = nextId, itemId = itemId, x = x, z = z, rotation = if alongZ then 1 else 0 }
	if extra then
		for key, value in extra do
			placement[key] = value
		end
	end
	return placement
end

-- The two ends of `placement` in `layout`: at its lower square, then its higher.
local function endsOf(layout: { Placement }, placement: Placement): (number, number)
	local pieces: { WallJoints.Piece } = {}
	for _, entry in layout do
		local piece = BuildGrid.wallPiece(catalog[entry.itemId], entry)
		if piece then
			table.insert(pieces, piece)
		end
	end
	local occupancy = BuildGrid.occupancy(params, catalog, layout)
	local own = BuildGrid.wallPiece(catalog[placement.itemId], placement)
	assert(own, `{placement.itemId} is no wall piece`)
	return WallJoints.ends(
		WallJoints.index(params.cols, params.rows, pieces),
		own,
		function(x: number, z: number, level: number): boolean
			return BuildGrid.isBare(params, occupancy, x, z, level)
		end
	)
end

local function ends(layout: { Placement }, placement: Placement): { number }
	return { endsOf(layout, placement) }
end

-- The wall itself as it is drawn, in studs from the plot's first corner.
local function drawn(layout: { Placement }, placement: Placement): Segment
	local rect = BuildGrid.footprint(catalog[placement.itemId], placement)
	local low, high = endsOf(layout, placement)
	if placement.rotation % 2 == 0 then
		local middle = (rect.z0 + rect.z1) * CELL / 2
		return {
			x0 = rect.x0 * CELL - low,
			x1 = rect.x1 * CELL + high,
			z0 = middle - HALF,
			z1 = middle + HALF,
		}
	end
	local middle = (rect.x0 + rect.x1) * CELL / 2
	return {
		x0 = middle - HALF,
		x1 = middle + HALF,
		z0 = rect.z0 * CELL - low,
		z1 = rect.z1 * CELL + high,
	}
end

-- Do two drawn walls meet face to face: they touch, and don't run into each other?
local function meet(a: Segment, b: Segment): boolean
	local overX = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
	local overZ = math.min(a.z1, b.z1) - math.max(a.z0, b.z0)
	return (overX == 0 and overZ > 0) or (overZ == 0 and overX > 0)
end

local function run(kit: TestKit.Kit)
	local describe, it, expect = kit.describe, kit.it, kit.expect

	describe("WallJoints", function()
		it("leaves a wall on its own, and walls in a line, as they are", function()
			local a, b = put("wall", 10, 10), put("wall", 14, 10)
			expect(ends({ a, b }, a)).toEqual({ 0, 0 })
			expect(ends({ a, b }, b)).toEqual({ 0, 0 })
		end)

		it("carries a wall that ends against another's side up to its face (a T)", function()
			local side = put("wall", 20, 8, true) -- squares z 8 to 11 of column 20
			local inside = put("wall", 16, 10) -- squares x 16 to 19 of row 10
			local layout = { side, inside }
			expect(ends(layout, inside)).toEqual({ 0, 0.5 })
			expect(ends(layout, side)).toEqual({ 0, 0 })
			expect(meet(drawn(layout, inside), drawn(layout, side))).toBe(true)
		end)

		it("closes a corner flush on both faces, whichever wall holds it", function()
			for _, held in { "x", "z" } do
				local along = put("wall", if held == "x" then 10 else 11, 10)
				local down = put("wall", 10, if held == "x" then 11 else 10, true)
				local layout = { along, down }
				local a, d = drawn(layout, along), drawn(layout, down)
				expect(meet(a, d)).toBe(true)
				-- The corner's two outer faces: 0.5 inside its square, both.
				expect(math.min(a.x0, d.x0)).toBe(10 * CELL + 0.5)
				expect(math.min(a.z0, d.z0)).toBe(10 * CELL + 0.5)
			end
		end)

		it("fills a corner nobody holds, once", function()
			-- Along row 10 up to square 13; down column 14 from row 11: they
			-- meet only by their points, at the empty square (14, 10).
			local along, down = put("wall", 10, 10), put("wall", 14, 11, true)
			local layout = { along, down }
			expect(ends(layout, along)).toEqual({ 0, 1.5 })
			expect(ends(layout, down)).toEqual({ 0.5, 0 })
			local a, d = drawn(layout, along), drawn(layout, down)
			expect(meet(a, d)).toBe(true)
			expect(a.x1).toBe(d.x1) -- flush outside
			-- Two walls in a line with one coming down between them: they
			-- meet in the middle of the empty square.
			local beyond = put("wall", 15, 10)
			local three = { along, down, beyond }
			expect(ends(three, along)).toEqual({ 0, 1 })
			expect(ends(three, beyond)).toEqual({ 1, 0 })
			expect(ends(three, down)).toEqual({ 0.5, 0 })
		end)

		it("keeps an empty corner open where something else is, or a line runs", function()
			local along, down = put("wall", 10, 10), put("wall", 14, 11, true)
			local plant = put("plant", 14, 10)
			expect(ends({ along, down, plant }, along)).toEqual({ 0, 0 })
			local carpet = put("carpet", 14, 10)
			expect(ends({ along, down, carpet }, along)).toEqual({ 0, 1.5 }) -- a floor is no reason
			-- A gap in a straight line stays the gap the player left.
			local far = put("wall", 15, 10)
			expect(ends({ along, far }, along)).toEqual({ 0, 0 })
		end)

		it("closes every corner of a closed room, and every turn of it", function()
			local rooms = BuildGrid.roomOf(params, catalog, BuildCatalog.tools, {
				owned = {},
				occupancy = BuildGrid.emptyOccupancy(),
				reserved = {},
			}, "wall", 0, 10, 10, 25, 23)
			local layout: { Placement } = {}
			for _, entry in rooms do
				nextId += 1
				local placement = table.clone(entry)
				placement.placedId = nextId
				table.insert(layout, placement)
			end
			expect(#layout > 8).toBe(true)
			local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
			for _, placement in layout do
				local wall = drawn(layout, placement)
				x0, z0 = math.min(x0, wall.x0), math.min(z0, wall.z0)
				x1, z1 = math.max(x1, wall.x1), math.max(z1, wall.z1)
				-- Each end meets another wall: in line, or face to face.
				local touching = 0
				for _, other in layout do
					if other ~= placement and meet(wall, drawn(layout, other)) then
						touching += 1
					end
				end
				expect(touching).toBe(2)
			end
			-- One clean rectangle, 0.5 inside its squares all round.
			expect(x0).toBe(10 * CELL + 0.5)
			expect(z0).toBe(10 * CELL + 0.5)
			expect(x1).toBe(26 * CELL - 0.5)
			expect(z1).toBe(24 * CELL - 0.5)
		end)

		it("carries a wall into a pillar, and leaves the pillar alone", function()
			local pillar = put("pillar", 14, 10)
			local wall, below = put("wall", 10, 10), put("window_wall", 14, 11, true)
			local layout = { pillar, wall, below }
			expect(ends(layout, wall)).toEqual({ 0, 0.5 })
			expect(ends(layout, below)).toEqual({ 0.5, 0 })
			expect(ends(layout, pillar)).toEqual({ 0, 0 })
		end)

		it("joins windows, doorways and half walls like walls", function()
			local side = put("doorway", 20, 8, true)
			for _, itemId in { "window_wall", "glass_wall", "door_vip", "wall_half", "wall_short" } do
				local width = catalog[itemId].width
				local piece = put(itemId, 20 - width, 10)
				expect(ends({ side, piece }, piece)).toEqual({ 0, 0.5 })
			end
		end)

		it("lets railings reach walls and each other, and moves no wall for them", function()
			local wall = put("wall", 20, 8, true)
			local rail = put("railing_glass", 16, 10)
			expect(ends({ wall, rail }, rail)).toEqual({ 0, 0.5 })
			local corner = put("railing_brass", 16, 11, true) -- comes up under the rail's first square
			local layout = { wall, rail, corner }
			expect(ends(layout, rail)).toEqual({ -0.85, 0.5 })
			expect(ends(layout, corner)).toEqual({ 0.85, 0 })
			local atWall = put("railing_glass", 21, 12, false) -- beside the wall's last square, not touching it
			expect(ends({ wall, atWall }, wall)).toEqual({ 0, 0 })
			-- A rope or a hedge joins nothing.
			expect(BuildGrid.wallPiece(catalog.hedge, put("hedge", 1, 1))).toBeNil()
			expect(BuildGrid.wallPiece(catalog.rope_barrier, put("rope_barrier", 1, 1))).toBeNil()
		end)

		it("joins only what stands side by side: the same floor and height", function()
			local side = put("wall", 20, 8, true)
			local upstairs = put("wall", 16, 10, false, { level = 1 })
			expect(ends({ side, upstairs }, upstairs)).toEqual({ 0, 0 })
			-- A window on top of a half wall reaches a tall wall, not a half one.
			local half = put("wall_half", 20, 8, true)
			local raised = put("window_wall", 16, 10, false, { lift = 4 })
			expect(ends({ half, raised }, raised)).toEqual({ 0, 0 })
			expect(ends({ side, raised }, raised)).toEqual({ 0, 0.5 })
		end)

		it("turns the ends with the model (BuildGrid.rotate)", function()
			for rotation = 0, 3 do
				-- The model's own +X end, on the grid.
				local x, z = BuildGrid.rotate(1, 0, rotation)
				local left, right = WallJoints.turned(rotation, 1, 2) -- 1: the lower square's end
				expect(right).toBe(if x + z > 0 then 2 else 1)
				expect(left + right).toBe(3)
			end
		end)

		it("moves a model's parts with its end", function()
			local function fit(start: number, stop: number, to: number, stiff: boolean?): { number }
				return { WallJoints.fit(start, stop, 4, to, stiff == true) }
			end
			-- Longer: what reaches the end grows; a thin post and what hangs
			-- on the wall don't.
			expect(fit(-4, 4, 4.5)).toEqual({ -4, 4.5 })
			expect(fit(3.6, 4, 4.5)).toEqual({ 3.6, 4.5 })
			expect(fit(3.7, 4, 4.5)).toEqual({ 3.7, 4 })
			expect(fit(-3.8, 3.8, 4.5)).toEqual({ -3.8, 4.5 }) -- a rail's tip
			expect(fit(1.55, 3.75, 4.5)).toEqual({ 1.55, 3.75 }) -- a picture on the wall
			expect(fit(3, 4, 4.5, true)).toEqual({ 3, 4 })
			-- Shorter: cut there; a frame's post moves in and stays the end.
			expect(fit(-4, 4, 3.5)).toEqual({ -4, 3.5 })
			expect(fit(3.5, 4, 3.5)).toEqual({ 3, 3.5 })
			expect(fit(3, 4, 3.5)).toEqual({ 3, 3.5 })
			expect(fit(3.25, 3.75, 3.5, true)).toEqual({ 2.75, 3.25 })
			expect(fit(-2, 3.4, 3.5)).toEqual({ -2, 3.4 })
			expect(fit(3.4, 4, 4)).toEqual({ 3.4, 4 })
		end)

		it("knows every wall, window, doorway, pillar and railing in the catalog", function()
			for _, def in BuildCatalog.items do
				if def.toCeiling then
					expect(def.joins).toBe(if def.width > 1 then "wall" else "post")
					expect(def.depth).toBe(1)
				elseif def.joins then
					expect(def.joins == "rail" or def.id == "wall_half").toBe(true)
					expect(def.depth).toBe(1)
				end
			end
		end)
	end)
end

return run
