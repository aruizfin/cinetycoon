--!strict
-- BasementPit: the hole under a plot that its basement (level -1, D-037,
-- docs/16-FLOORS.md slice F4) is built in. Numbers only, so they can be
-- tested: Build makes the parts, IslandGreybox clears the map round them.
--
-- Heights are plot-local, in studs from the top of the ground floor (the
-- top of the plot's base, where the land tiles' tops are):
--
--   0                    the ground floor: the land tiles' top
--   -tileThickness       the earth's top: the land tiles lie on it
--   islandTop            the island's grass round the plot
--   -levelHeight         the basement's floor (the top of its slabs, Build)
--   floorTop             the pit floor's top: the slabs and the earth stand on it
--   floorTop - FLOOR_THICKNESS   the pit floor's bottom and the walls' foot
--
-- The pit is as big as the plot. Each land tile's column is earth until its
-- basement tile is dug; the earth is drawn as few blocks as the undug tiles
-- allow (LandGrid.earthRects). The walls stand in a MARGIN-wide ring round
-- the plot, from the pit floor's bottom up to just under the island's grass,
-- so the map's ground (sand terrain in 4-stud voxels, the island part)
-- never shows inside a dug basement; a thin lip on them closes the slot the
-- island's cut leaves round the plot.

local BasementPit = {}

BasementPit.MARGIN = 4 -- studs of wall round the plot: the carved terrain's ragged edge ends inside it
BasementPit.FLOOR_THICKNESS = 2 -- studs: the pit floor under the slabs and the earth
BasementPit.WALL_TOP_GAP = 0.05 -- the walls' top stays this far under the island's grass
BasementPit.CUT_SLACK = 0.2 -- the island part is cut this much wider than the plot on each side
BasementPit.CARVE_BELOW = 4 -- terrain is cleared this far under the pit floor too

-- A box: its centre and its size, plot-local studs.
export type Box = {
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
}

export type Sizes = {
	width: number, -- the plot, along x (studs)
	depth: number, -- the plot, along z
	tileSize: number, -- one land tile's side (studs)
	levelHeight: number, -- one floor to the next (studs)
	slabThickness: number, -- a floor's slab (Build)
	tileThickness: number, -- a land tile (Land)
	islandTop: number, -- the island's grass round the plot, from the ground floor's top (0 or less)
}

-- Undug land tiles, as a rectangle of whole tiles: columns col0 to col1 - 1,
-- rows row0 to row1 - 1 (LandGrid's 1-based numbers, LandGrid.TileRect).
export type TileRect = { col0: number, row0: number, col1: number, row1: number }

local function box(name: string, x: number, y0: number, y1: number, z: number, sx: number, sz: number): Box
	return { name = name, x = x, y = (y0 + y1) / 2, z = z, sx = sx, sy = y1 - y0, sz = sz }
end

-- The top of the pit floor: under the basement's slabs.
function BasementPit.floorTop(s: Sizes): number
	return -s.levelHeight - s.slabThickness
end

-- The parts that stay while the plot has an owner: the pit floor, under
-- the whole plot and the walls, the four walls round it, and a lip on each
-- wall. The island is cut a hair wider than the plot (cut), and the walls
-- stop under the grass, so without the lips the sky showed through that
-- slot as a line along the basement's ceiling (Studio test, PR 34). Each
-- lip fills the slot from the wall's top up to the ground floor, against
-- the land tiles' edge. The walls and lips along x are the long ones and
-- cover the corners.
function BasementPit.shell(s: Sizes): { Box }
	local m = BasementPit.MARGIN
	local slack = BasementPit.CUT_SLACK
	local bottom = BasementPit.floorTop(s) - BasementPit.FLOOR_THICKNESS
	local top = s.islandTop - BasementPit.WALL_TOP_GAP
	local w, d = s.width, s.depth
	return {
		box("PitFloor", 0, bottom, BasementPit.floorTop(s), 0, w + 2 * m, d + 2 * m),
		box("PitWall", 0, bottom, top, -(d + m) / 2, w + 2 * m, m),
		box("PitWall", 0, bottom, top, (d + m) / 2, w + 2 * m, m),
		box("PitWall", -(w + m) / 2, bottom, top, 0, m, d),
		box("PitWall", (w + m) / 2, bottom, top, 0, m, d),
		box("PitLip", 0, top, 0, -(d + slack) / 2, w + 2 * slack, slack),
		box("PitLip", 0, top, 0, (d + slack) / 2, w + 2 * slack, slack),
		box("PitLip", -(w + slack) / 2, top, 0, 0, slack, d),
		box("PitLip", (w + slack) / 2, top, 0, 0, slack, d),
	}
end

-- The earth over undug tiles: one block per rectangle, from the pit floor
-- up to the land tiles' underside.
function BasementPit.earth(s: Sizes, rects: { TileRect }): { Box }
	local boxes: { Box } = {}
	local t = s.tileSize
	for _, r in rects do
		local x = -s.width / 2 + (r.col0 + r.col1 - 2) * t / 2
		local z = -s.depth / 2 + (r.row0 + r.row1 - 2) * t / 2
		table.insert(
			boxes,
			box(
				"Earth",
				x,
				BasementPit.floorTop(s),
				-s.tileThickness,
				z,
				(r.col1 - r.col0) * t,
				(r.row1 - r.row0) * t
			)
		)
	end
	return boxes
end

-- The map's terrain to clear under the plot: the pit and its walls, from a
-- little under the pit floor up to the island's grass.
function BasementPit.carve(s: Sizes): Box
	local m = BasementPit.MARGIN
	local bottom = BasementPit.floorTop(s) - BasementPit.FLOOR_THICKNESS - BasementPit.CARVE_BELOW
	return box("Carve", 0, bottom, s.islandTop, 0, s.width + 2 * m, s.depth + 2 * m)
end

-- The hole to cut in the island's flat top over the pit: the plot, a hair
-- wider (the walls' top covers the gap), `thickness` studs of island deep.
function BasementPit.cut(s: Sizes, thickness: number): Box
	local slack = BasementPit.CUT_SLACK
	return box(
		"Cut",
		0,
		s.islandTop - thickness - 1,
		s.islandTop + 1,
		0,
		s.width + 2 * slack,
		s.depth + 2 * slack
	)
end

return BasementPit
