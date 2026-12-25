--!strict
-- SeatAim: which way build mode turns new things, and the warning for seats
-- that see no screen (playtest round 4, 2026-12-25: a Row of 8 by the 2nd
-- screen started sideways, one R turned it the wrong way round, it went in
-- green, and its guests sat with their backs to the picture saying CAN'T
-- SEE!). Client only, and only while building.
--
-- A seat's ghost faces the nearest screen it can see, and turns with it as
-- it moves around the plot, until R (or ROTATE) turns it by hand: then it
-- keeps that turn until another card is picked. COPY keeps the turn of the
-- one copied. A ghost, or a dragged line, whose seats would see no screen
-- turns amber and says so, with PLACE still on: where seats face is the
-- player's call, and those seats still sell (Showtimes.assignScreens).
--
-- The rule is Logic/SeatFacing's, with CrowdReactions.sees: the same eyes
-- that make guests say CAN'T SEE!. Nothing here changes what the server
-- checks or what the save holds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local CrowdReactions = require(Logic:WaitForChild("CrowdReactions"))
local SeatFacing = require(Logic:WaitForChild("SeatFacing"))

type Params = BuildGrid.Params
type Placement = BuildGrid.Placement
type ItemDef = BuildCatalog.ItemDef

local SeatAim = {}

local handTurned = false
-- The screens of the layout last asked about (build mode reads the plot into
-- a new layout table whenever it changes).
local screensFor: { Placement }? = nil
local screens: { SeatFacing.Screen } = {}
local screenPlacements: { Placement } = {} -- the same screens as placed, in the same order

-- Every Cinema Screen of `layout`, where its picture is.
local function screensOf(params: Params, layout: { Placement }): { SeatFacing.Screen }
	if layout == screensFor then
		return screens
	end
	local list: { SeatFacing.Screen } = {}
	local placements: { Placement } = {}
	for _, placement in layout do
		local def = BuildCatalog.byId[placement.itemId]
		if def and def.audience then
			local x, z = BuildGrid.centreStuds(params, def, placement)
			table.insert(list, {
				x = x,
				z = z,
				rotation = placement.rotation,
				level = BuildGrid.levelOf(placement),
				-- The plain screen's picture is as wide as the screen; a style's
				-- can be a little narrower (BuildItems): the wider one never
				-- warns about seats that do see.
				halfWidth = def.width * params.cellSize / 2,
			})
			table.insert(placements, placement)
		end
	end
	screensFor, screens, screenPlacements = layout, list, placements
	return list
end

-- The screens of `layout`, and each as placed, in the same order (StartAim).
function SeatAim.screens(params: Params, layout: { Placement }): ({ SeatFacing.Screen }, { Placement })
	return screensOf(params, layout), screenPlacements
end

-- Which way a new `itemId` starts, before R or a screen turns it: seats
-- toward the back of the plot, where the starter screen is; everything
-- else toward the street. (Here, not in BuildController: that file is at
-- Luau's 200 locals.)
function SeatAim.defaultRotation(itemId: string): number
	local def = BuildCatalog.byId[itemId]
	return if def and def.seats then 2 else 0
end

-- A card was picked: its seats face a screen again.
function SeatAim.picked()
	handTurned = false
end

-- R turned the ghost, or COPY gave it the turn of the one copied: it keeps
-- that turn until another card is picked.
function SeatAim.turnedByHand()
	handTurned = true
end

-- The turn for the ghost of `def` aimed at cell (aimX, aimZ) on `level`,
-- turned `rotation` now: for seats no R has turned, facing the nearest screen
-- they can see (Logic/SeatFacing); otherwise, or with no screen in front of
-- them, `rotation`.
function SeatAim.turn(
	params: Params,
	layout: { Placement },
	def: ItemDef,
	rotation: number,
	aimX: number,
	aimZ: number,
	level: number
): number
	if handTurned or def.seats == nil then
		return rotation
	end
	-- Its middle on the cell aimed at, turned `turn` (as ghostPlacement puts it).
	local function middleAt(turn: number): (number, number)
		local x, z = BuildGrid.anchorAt(def, turn, aimX, aimZ)
		local placement: Placement = { placedId = 0, itemId = def.id, x = x, z = z, rotation = turn }
		return BuildGrid.centreStuds(params, def, placement)
	end
	return SeatFacing.turnToward(screensOf(params, layout), middleAt, level, CrowdReactions.sees) or rotation
end

-- Whether none of the seats of `def` at `placement` would see a screen of
-- `layout` (false for things without seats, and with no screen at all).
function SeatAim.blind(params: Params, layout: { Placement }, def: ItemDef, placement: Placement): boolean
	if def.seats == nil then
		return false
	end
	return SeatFacing.blind(
		screensOf(params, layout),
		BuildGrid.seatSpots(params, def, placement),
		BuildGrid.levelOf(placement),
		CrowdReactions.sees
	)
end

-- What a ghost whose seats see no screen says: R turns it, if a turn would
-- let them see one; else that none is in view from there.
function SeatAim.hint(params: Params, layout: { Placement }, def: ItemDef, placement: Placement): string
	local turn = SeatFacing.turnThatSees(
		screensOf(params, layout),
		function(rotation: number): { SeatFacing.Spot }
			local turned = BuildGrid.rotatedInPlace(def, placement, (rotation - placement.rotation) % 4)
			return BuildGrid.seatSpots(params, def, turned)
		end,
		BuildGrid.levelOf(placement),
		CrowdReactions.sees,
		placement.rotation
	)
	if turn == nil then
		return "Can't see a screen from here"
	end
	return `Not facing a screen: {if UserInputService.KeyboardEnabled then "R" else "ROTATE"} turns it`
end

return SeatAim
