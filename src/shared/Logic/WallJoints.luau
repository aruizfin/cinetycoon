--!strict
-- WallJoints: how far each end of a wall piece reaches, so walls meet with
-- no gap (D-099, docs/36-BUILDING-REBUILD.md; Andres's playtest of
-- 2026-12-27: "I can't put them together").
--
-- A wall piece fills whole cells, 2 studs deep, but the wall itself is 1
-- stud thick in their middle. So where a wall ended against the side of
-- another, half a stud stayed open and light showed through, and the wall
-- that passed the corner stuck out half a stud past the other one's face.
-- Nothing about where a piece stands is wrong: only how it is drawn. This
-- module looks at a piece's neighbours and says how much longer (above 0)
-- or shorter (below 0) each of its two ends is drawn:
--
--   * its end comes up against the side of a crossing wall, or a pillar:
--     longer, up to that wall's face (into the pillar's shaft);
--   * another wall comes up against the side of its last cell and nothing
--     goes on past it, a corner: shorter, flush with that wall's far face;
--   * the corner's own cell is empty, two walls meeting only by their
--     points: the one along X fills the corner and the other reaches it.
--     Guests can't squeeze through there (GuestPath takes no such step), and
--     FloorSupport calls such a room closed, so it looks closed too.
--
-- Railings (`thin`) reach walls and meet each other; no wall moves for one.
-- Only what stands side by side counts: a window on top of a half wall
-- joins the windows on top of the next one and walls as tall as it sits.
--
-- Worked out, never saved: Build draws a piece again when its ends change.
-- Pure: no Roblox APIs and no requires, so it runs in Studio and in Lune.

local WallJoints = {}

-- A wall piece as it stands (BuildGrid.wallPieces).
export type Piece = {
	x0: number, -- its cells: [x0, x1) x [z0, z1), one cell deep
	z0: number,
	x1: number,
	z1: number,
	alongX: boolean, -- which way it runs
	post: boolean, -- a pillar, one cell square: walls reach it, it has no ends of its own
	thin: boolean, -- a railing
	level: number, -- its floor
	low: number, -- studs over that floor from its lowest part...
	high: number, -- ...to its top
}

-- Every piece by the cells it stands on.
export type Index = { cols: number, rows: number, cells: { [number]: { Piece } } }

-- In studs, for cells of 2 and walls 1 thick (BuildCatalog, BuildItems).
local FACE = 0.5 -- from a cell's edge to the face of the wall in it
local MIDDLE = 0.85 -- to the middle of a railing, less half its rail
local ACROSS = 1.5 -- right across an empty corner cell, to the far face
local HALFWAY = 1 -- to the middle of it, where a wall comes from the other side too
local SHARED = 0.25 -- two pieces stand side by side when they share more than this height

local function key(index: Index, x: number, z: number, level: number): number
	return (level * index.rows + z) * index.cols + x
end

function WallJoints.index(cols: number, rows: number, pieces: { Piece }): Index
	local index: Index = { cols = cols, rows = rows, cells = {} }
	for _, piece in pieces do
		for z = piece.z0, piece.z1 - 1 do
			for x = piece.x0, piece.x1 - 1 do
				local cell = key(index, x, z, piece.level)
				local there = index.cells[cell]
				if there then
					table.insert(there, piece)
				else
					index.cells[cell] = { piece }
				end
			end
		end
	end
	return index
end

-- The piece on cell (x, z) that stands beside `piece`, if any. A piece the
-- index holds under the same cells is the piece itself.
local function beside(index: Index, piece: Piece, x: number, z: number): Piece?
	if x < 0 or z < 0 or x >= index.cols or z >= index.rows then
		return nil
	end
	local there = index.cells[key(index, x, z, piece.level)]
	if there == nil then
		return nil
	end
	for _, other in there do
		if math.min(piece.high, other.high) - math.max(piece.low, other.low) > SHARED then
			return other
		end
	end
	return nil
end

-- How far the end of `piece` in cell (x, z) reaches, `step` cells on being
-- away from it (-1 or 1 along the way it runs).
local function reach(
	index: Index,
	piece: Piece,
	x: number,
	z: number,
	step: number,
	isEmpty: (x: number, z: number, level: number) -> boolean
): number
	local alongX = piece.alongX
	local aheadX, aheadZ = if alongX then x + step else x, if alongX then z else z + step
	local ahead = beside(index, piece, aheadX, aheadZ)
	if ahead then
		if ahead.post then
			return FACE -- into its shaft
		elseif ahead.alongX == alongX then
			return 0 -- it goes on in line
		elseif ahead.thin then
			return if piece.thin then MIDDLE else 0
		end
		return FACE
	end
	-- What comes up against the side of its last cell, on either side.
	for side = -1, 1, 2 do
		local other = beside(index, piece, if alongX then x else x + side, if alongX then z + side else z)
		if other and not other.post and other.alongX ~= alongX and other.thin == piece.thin then
			return if piece.thin then -MIDDLE else -FACE
		end
	end
	-- An empty corner: a wall that ends beside it, running the other way.
	if not piece.thin and isEmpty(aheadX, aheadZ, piece.level) then
		for side = -1, 1, 2 do
			local other =
				beside(index, piece, if alongX then aheadX else x + side, if alongX then z + side else aheadZ)
			if other and not other.post and not other.thin and other.alongX ~= alongX then
				if not alongX then
					return FACE
				end
				local beyond = beside(index, piece, aheadX + step, aheadZ)
				return if beyond
						and beyond.alongX
						and not beyond.post
						and not beyond.thin
					then HALFWAY
					else ACROSS
			end
		end
	end
	return 0
end

-- How much longer (or shorter, below 0) each end of `piece` is drawn, in
-- studs: its end at the lower cell (x0, or z0) and the one at the higher.
-- `isEmpty` says whether nothing at all is on a cell of the plot.
function WallJoints.ends(
	index: Index,
	piece: Piece,
	isEmpty: (x: number, z: number, level: number) -> boolean
): (number, number)
	if piece.post then
		return 0, 0
	end
	return reach(index, piece, piece.x0, piece.z0, -1, isEmpty),
		reach(index, piece, piece.x1 - 1, piece.z1 - 1, 1, isEmpty)
end

-- The same two ends as the item's model has them, turned `rotation` quarter
-- turns (BuildGrid.rotate): the one at its own -X, then the one at its +X.
function WallJoints.turned(rotation: number, low: number, high: number): (number, number)
	if rotation == 1 or rotation == 2 then
		return high, low
	end
	return low, high
end

-- A part of a wall's model when the end near it moves from `from` to `to`
-- (studs from the model's middle, on that end's side): where the part
-- starts and stops along the wall after that. An end that moves out takes
-- along the parts that reach it; one that moves in cuts them, and narrow
-- parts near it (a frame's post, a lamp) move in with it. `stiff`: a part
-- that can't be drawn longer or shorter (a ball, an upright post).
local TOUCH = 0.21 -- a part that stops this near the end reaches it (a rail's rounded tip)
local NARROW = 0.35 -- a post this thin never grows with the end
local TINY = 1e-3

function WallJoints.fit(
	start: number,
	stop: number,
	from: number,
	to: number,
	stiff: boolean
): (number, number)
	local width, out = stop - start, to - from
	if out > 0 then
		if not stiff and width > NARROW and stop >= from - TOUCH then
			return start, to
		end
	elseif stop > to + TINY then
		if stiff or width <= TINY - out then
			return start + out, stop + out
		end
		return start, to
	end
	return start, stop
end

return WallJoints
