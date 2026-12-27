--!strict
-- WallLook: how each wall piece is drawn where it stands: how tall (up to a
-- floor over it: D-049, D-053) and how far its two ends reach, so walls meet
-- with no gap (D-099, Logic/WallJoints). The server draws the placed walls
-- by it (Build) and build mode the ones you are about to place
-- (BuildController), so a ghost looks like the wall you get.
--
-- Worked out from the layout every time, never saved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local WallJoints = require(Logic:WaitForChild("WallJoints"))

type ItemDef = BuildCatalog.ItemDef
type Placement = BuildGrid.Placement

local WallLook = {}

-- A cinema as its walls see it.
export type Place = {
	params: BuildGrid.Params,
	upper: BuildGrid.Upper?, -- its floors over and under the ground
	occupancy: BuildGrid.Occupancy?, -- what stands where
}

export type Walls = WallJoints.Index

-- What a wall piece's model needs to know (BuildItems.create).
export type Look = {
	ceiling: number?, -- studs tall where that isn't its own height
	ends: Vector2?, -- studs longer (below 0: shorter) at its model's -X (X) and +X (Y); nil: its own length
}

-- How tall a wall that reaches the ceiling is drawn where it stands: the
-- room's height where a floor is over it (slice F3), up to the level above
-- where a wall piece stands on it there (D-049), as tall as the player
-- made it in the open, nil for its own height; on top of another wall,
-- from there up (D-053), never shorter than its model draws right.
function WallLook.ceiling(place: Place, def: ItemDef, placement: Placement): number?
	if not def.toCeiling then
		return nil
	end
	local reach = BuildGrid.wallReach(place.params, place.upper, place.occupancy, def, placement)
	local level = BuildGrid.levelOf(placement)
	return BuildCatalog.wallHeight(level, reach, BuildGrid.liftOf(placement), placement.tall, def.tallMin)
end

-- Every wall piece of `layout`, by the cells it stands on, and the ones of
-- `more` (a drag about to build them). `without`: the placed id of one to
-- leave out (it is being moved).
function WallLook.walls(place: Place, layout: { Placement }, more: { Placement }?, without: number?): Walls
	local pieces: { WallJoints.Piece } = {}
	local function add(placement: Placement)
		local def = BuildCatalog.byId[placement.itemId]
		if def == nil or def.joins == nil then
			return
		end
		local piece = BuildGrid.wallPiece(def, placement, WallLook.ceiling(place, def, placement))
		if piece then
			table.insert(pieces, piece)
		end
	end
	for _, placement in layout do
		if without == nil or placement.placedId ~= without then
			add(placement)
		end
	end
	if more then
		for _, placement in more do
			add(placement)
		end
	end
	return WallJoints.index(place.params.cols, place.params.rows, pieces)
end

-- How `placement` is drawn among `walls`.
function WallLook.of(place: Place, walls: Walls, def: ItemDef, placement: Placement, without: number?): Look
	local ceiling = WallLook.ceiling(place, def, placement)
	local piece = BuildGrid.wallPiece(def, placement, ceiling)
	local occupancy = place.occupancy
	if piece == nil or occupancy == nil then
		return { ceiling = ceiling }
	end
	local low, high = WallJoints.ends(walls, piece, function(x: number, z: number, level: number): boolean
		return BuildGrid.isBare(place.params, occupancy, x, z, level, without)
	end)
	if low == 0 and high == 0 then
		return { ceiling = ceiling }
	end
	local left, right = WallJoints.turned(placement.rotation, low, high)
	return { ceiling = ceiling, ends = Vector2.new(left, right) }
end

return WallLook
