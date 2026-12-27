--!strict
-- GhostWalls: how the walls you are about to build will look (WallLook):
-- the ghost, and each wall of a drag, as tall as the server will draw it
-- and with its ends as far as the walls beside it (D-099).
--
-- The plot's walls are sorted by the squares they stand on once, and kept
-- until BuildController reads the plot again, so a moving pointer only
-- looks up the squares round the ghost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Shared:WaitForChild("Logic"):WaitForChild("BuildGrid"))
local WallLook = require(Shared:WaitForChild("WallLook"))

type ItemDef = BuildCatalog.ItemDef
type Placement = BuildGrid.Placement

-- The parts of BuildController's View this needs.
export type View = {
	layout: { Placement },
	grid: BuildGrid.Context,
}

type Kept = {
	view: View,
	without: number?,
	walls: WallLook.Walls,
}

local GhostWalls = {}

local kept: Kept? = nil

local function placeOf(params: BuildGrid.Params, view: View): WallLook.Place
	return { params = params, upper = view.grid.upper, occupancy = view.grid.occupancy }
end

-- The look of one item where it would stand; `moving`: the placed id it has
-- now, when it is being moved (its old place no longer counts).
function GhostWalls.look(
	params: BuildGrid.Params,
	view: View,
	def: ItemDef,
	placement: Placement,
	moving: number?
): WallLook.Look
	if def.joins == nil then
		return {}
	end
	local place = placeOf(params, view)
	local last = kept
	if last and last.view == view and last.without == moving then
		return WallLook.of(place, last.walls, def, placement, moving)
	end
	local walls = WallLook.walls(place, view.layout, nil, moving)
	kept = { view = view, without = moving, walls = walls }
	return WallLook.of(place, walls, def, placement, moving)
end

-- The look of each of `entries`, about to be built together: they meet each
-- other as well as what stands there.
function GhostWalls.looks(params: BuildGrid.Params, view: View, entries: { Placement }): { WallLook.Look }
	local looks: { WallLook.Look } = {}
	local place = placeOf(params, view)
	local walls: WallLook.Walls? = nil
	for index, entry in entries do
		local def = BuildCatalog.byId[entry.itemId]
		if def and def.joins then
			local among = walls or WallLook.walls(place, view.layout, entries)
			walls = among
			looks[index] = WallLook.of(place, among, def, entry)
		else
			looks[index] = {}
		end
	end
	return looks
end

return GhostWalls
