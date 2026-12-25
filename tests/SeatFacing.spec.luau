--!strict
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local CrowdReactions = require("../src/shared/Logic/CrowdReactions")
local SeatFacing = require("../src/shared/Logic/SeatFacing")

type Screen = SeatFacing.Screen
type Spot = SeatFacing.Spot
type Placement = BuildGrid.Placement

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local sees = CrowdReactions.sees

local function place(itemId: string, x: number, z: number, rotation: number, level: number?): Placement
	return { placedId = 1, itemId = itemId, x = x, z = z, rotation = rotation, level = level }
end

-- A Cinema Screen of the layout as build mode sees it (Controllers/SeatAim).
local function screenOf(placement: Placement): Screen
	local def = BuildCatalog.byId[placement.itemId]
	local x, z = BuildGrid.centreStuds(PARAMS, def, placement)
	return {
		x = x,
		z = z,
		rotation = placement.rotation,
		level = BuildGrid.levelOf(placement),
		halfWidth = def.width * PARAMS.cellSize / 2,
	}
end

local function seatsOf(placement: Placement): { Spot }
	return BuildGrid.seatSpots(PARAMS, BuildCatalog.byId[placement.itemId], placement)
end

-- The same item turned about its middle to `turn` (as R turns a ghost).
local function turned(placement: Placement, turn: number): Placement
	local def = BuildCatalog.byId[placement.itemId]
	return BuildGrid.rotatedInPlace(def, placement, (turn - placement.rotation) % 4)
end

local function centreOf(placement: Placement): (number, number)
	return BuildGrid.centreStuds(PARAMS, BuildCatalog.byId[placement.itemId], placement)
end

-- An item aimed at one cell, its middle at every turn (as Controllers/SeatAim).
local function aimedAt(itemId: string, cellX: number, cellZ: number): (turn: number) -> (number, number)
	local def = BuildCatalog.byId[itemId]
	return function(turn: number): (number, number)
		local x, z = BuildGrid.anchorAt(def, turn, cellX, cellZ)
		return BuildGrid.centreStuds(PARAMS, def, place(itemId, x, z, turn))
	end
end

-- A seat whose middle is (x, z) at every turn.
local function at(x: number, z: number): (turn: number) -> (number, number)
	return function(): (number, number)
		return x, z
	end
end

-- A test screen: middle (x, z), turned `rotation`, 10 studs to each end.
local function screen(x: number, z: number, rotation: number, level: number?, halfWidth: number?): Screen
	return { x = x, z = z, rotation = rotation, level = level or 0, halfWidth = halfWidth or 10 }
end

-- The starter cinema's screen and rows (D-056), from the catalog itself.
local starterScreen: Placement? = nil
local starterRows: { Placement } = {}
for _, entry in BuildCatalog.starter do
	if entry.itemId == "screen" then
		starterScreen = place(entry.itemId, entry.x, entry.z, entry.rotation)
	elseif BuildCatalog.byId[entry.itemId].seats then
		table.insert(starterRows, place(entry.itemId, entry.x, entry.z, entry.rotation))
	end
end
assert(starterScreen, "the starter cinema has a screen")
local screen1 = screenOf(starterScreen)

-- Playtest round 4 (2026-12-25): the 2nd screen went on the land beside the
-- starter, turned 3 (its picture faces +X), and a Row of 8 by it started
-- sideways (turn 2); one R made it turn 3, the screen's own turn: backs to
-- the picture, and its guests said CAN'T SEE!. Seats facing it need turn 1.
local screen2 = screenOf(place("screen", 0, 6, 3)) -- the side land's west edge
local byScreen2 = place("seat_row_8", 4, 8, 1) -- its middle 9 studs in front of the picture

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("SeatFacing turns", function()
		it("face the way BuildGrid turns an item's front", function()
			for turn = 0, 3 do
				local x, z = SeatFacing.direction(turn)
				local bx, bz = BuildGrid.rotate(0, -1, turn)
				expect({ x, z }).toEqual({ bx, bz })
			end
			expect({ SeatFacing.direction(5) }).toEqual({ SeatFacing.direction(1) })
		end)
		it("face a screen squarely at its own turn plus 2", function()
			for turn = 0, 3 do
				expect(SeatFacing.facing(screen(0, 0, turn))).toBe((turn + 2) % 4)
			end
		end)
	end)

	describe("SeatFacing.turnToward", function()
		it("turns the starter cinema's rows the way they come", function()
			expect(#starterRows >= 3).toBe(true)
			for _, row in starterRows do
				expect(SeatFacing.turnToward({ screen1 }, at(centreOf(row)), 0, sees)).toBe(row.rotation)
			end
		end)
		it("turns a row by the 2nd screen to face it (round 4: it started sideways)", function()
			expect(SeatFacing.turnToward({ screen1, screen2 }, at(centreOf(byScreen2)), 0, sees)).toBe(1)
			-- The starter's rows still face the 1st screen, the nearest.
			for _, row in starterRows do
				expect(SeatFacing.turnToward({ screen1, screen2 }, at(centreOf(row)), 0, sees)).toBe(2)
			end
		end)
		it("picks the nearest of two screens it would see", function()
			local screens = { screen(0, 0, 0), screen(0, -40, 2) }
			expect(SeatFacing.turnToward(screens, at(0, -12), 0, sees)).toBe(2) -- 12 from the 1st
			expect(SeatFacing.turnToward(screens, at(0, -30), 0, sees)).toBe(0) -- 10 from the 2nd
		end)
		it("picks a screen it would see over a nearer one it wouldn't", function()
			-- In front of the 1st screen's picture, but far beside it.
			local beside = screen(0, 0, 0, 0, 5)
			local ahead = screen(40, -60, 2)
			expect(SeatFacing.turnToward({ beside }, at(40, -5), 0, sees)).toBe(2)
			expect(SeatFacing.turnToward({ beside, ahead }, at(40, -5), 0, sees)).toBe(0)
		end)
		it("gives a recliner halfway between two screens one turn, not two in turns", function()
			-- A recliner's middle moves half a cell as it turns. Judged from the
			-- middle at the turn it had, this one faced one screen, then the
			-- other, on every frame.
			local screens = { screen1, screen2 }
			local middleAt = aimedAt("recliner", 2, 4)
			local first = SeatFacing.turnToward(screens, at(middleAt(0)), 0, sees)
			assert(first)
			local second = SeatFacing.turnToward(screens, at(middleAt(first)), 0, sees)
			assert(second)
			expect(second ~= first).toBe(true)
			expect(SeatFacing.turnToward(screens, at(middleAt(second)), 0, sees)).toBe(first)
			-- Each screen judged from the middle at the turn that faces it: one
			-- answer, and its seat sees that way.
			local turn = SeatFacing.turnToward(screens, middleAt, 0, sees)
			assert(turn)
			local x, z = BuildGrid.anchorAt(BuildCatalog.byId.recliner, turn, 2, 4)
			expect(SeatFacing.blind(screens, seatsOf(place("recliner", x, z, turn)), 0, sees)).toBe(false)
		end)
		it("never starts a seat blind where a turn would see", function()
			local function check(screens: { Screen }, itemId: string, cellX: number, cellZ: number)
				local def = BuildCatalog.byId[itemId]
				local function blindAt(turn: number): boolean
					local x, z = BuildGrid.anchorAt(def, turn, cellX, cellZ)
					return SeatFacing.blind(screens, seatsOf(place(itemId, x, z, turn)), 0, sees)
				end
				local turn = SeatFacing.turnToward(screens, aimedAt(itemId, cellX, cellZ), 0, sees)
				if turn == nil or not blindAt(turn) then
					return
				end
				for other = 0, 3 do
					if not blindAt(other) then
						error(`{itemId} at {cellX},{cellZ}: turn {turn} is blind, {other} sees`)
					end
				end
			end
			local around = { -- one on each side, facing the middle
				screen(0, 50, 0, 0, 20),
				screen(0, -50, 2, 0, 20),
				screen(50, 0, 1, 0, 20),
				screen(-50, 0, 3, 0, 20),
			}
			for itemId, def in BuildCatalog.byId do
				if def.seats then
					for cellX = 2, PARAMS.cols - 3 do
						for cellZ = 2, PARAMS.rows - 3 do
							check({ screen1, screen2 }, itemId, cellX, cellZ)
							check(around, itemId, cellX, cellZ)
						end
					end
				end
			end
		end)
		it("leaves a seat behind every screen as it is", function()
			expect(SeatFacing.turnToward({ screen1 }, at(0, 10), 0, sees)).toBe(nil)
			expect(SeatFacing.turnToward({}, at(0, -20), 0, sees)).toBe(nil)
			-- Beside the picture, level with it: not in front of it.
			expect(SeatFacing.turnToward({ screen(0, 0, 0) }, at(30, 0), 0, sees)).toBe(nil)
		end)
		it("turns a balcony seat to a screen on the floor below", function()
			expect(SeatFacing.turnToward({ screen(0, 0, 0, 0) }, at(0, -30), 1, sees)).toBe(2)
			expect(SeatFacing.turnToward({ screen(0, 0, 0, 1) }, at(0, -30), 3, sees)).toBe(2)
		end)
		it("prefers a screen on the seat's own floor to one below", function()
			local below = screen(0, -40, 2, 0) -- 10 studs away, on the ground
			local own = screen(0, 0, 0, 1) -- 30 studs away, on the balcony
			expect(SeatFacing.turnToward({ below, own }, at(0, -30), 1, sees)).toBe(2)
			expect(SeatFacing.turnToward({ below, own }, at(0, -30), 0, sees)).toBe(0)
		end)
		it("never turns a seat to a screen upstairs, or the ground's to the basement", function()
			expect(SeatFacing.turnToward({ screen(0, 0, 0, 1) }, at(0, -30), 0, sees)).toBe(nil)
			expect(SeatFacing.turnToward({ screen(0, 0, 0, -1) }, at(0, -30), 0, sees)).toBe(nil)
			expect(SeatFacing.turnToward({ screen(0, 0, 0, -1) }, at(0, -30), -1, sees)).toBe(2)
		end)
	end)

	describe("SeatFacing.blind", function()
		it("sees the screen from every starter seat, and nothing turned away", function()
			for _, row in starterRows do
				local seats = seatsOf(row)
				expect(SeatFacing.seeing({ screen1 }, seats, 0, sees)).toBe(#seats)
				expect(SeatFacing.blind({ screen1 }, seats, 0, sees)).toBe(false)
				for _, turn in { 0, 1, 3 } do
					expect(SeatFacing.blind({ screen1 }, seatsOf(turned(row, turn)), 0, sees)).toBe(true)
				end
			end
		end)
		it("warns about round 4's backwards row, and not once it faces the screen", function()
			local screens = { screen1, screen2 }
			expect(SeatFacing.blind(screens, seatsOf(byScreen2), 0, sees)).toBe(false)
			expect(SeatFacing.seeing(screens, seatsOf(byScreen2), 0, sees)).toBe(8)
			expect(SeatFacing.blind(screens, seatsOf(turned(byScreen2, 3)), 0, sees)).toBe(true) -- backs to it
			expect(SeatFacing.blind(screens, seatsOf(turned(byScreen2, 0)), 0, sees)).toBe(true) -- sideways
			-- The old start (turn 2) looks along the 2nd screen, toward the 1st:
			-- the 3 seats nearest the 1st screen have its end in view (walls
			-- are left out, as for CAN'T SEE!), so that turn sells as before.
			expect(SeatFacing.seeing(screens, seatsOf(turned(byScreen2, 2)), 0, sees)).toBe(3)
		end)
		it("agrees with CAN'T SEE!: the guest's own rule decides", function()
			local never = function(): boolean
				return false
			end
			local always = function(): boolean
				return true
			end
			expect(SeatFacing.blind({ screen1 }, seatsOf(starterRows[1]), 0, never)).toBe(true)
			-- Behind the picture nobody counts it, whatever the rule says.
			local behind = { { x = 0, z = 10, rotation = 0 } }
			expect(SeatFacing.blind({ screen1 }, behind, 0, always)).toBe(true)
		end)
		it("keeps quiet about a wide row that partly sees", function()
			-- 8 seats facing a narrow picture, the row reaching far past its end.
			local seats: { Spot } = {}
			for index = 0, 7 do
				table.insert(seats, { x = 6 + index * 4, z = -6, rotation = 2 })
			end
			local narrow = { screen(0, 0, 0, 0, 5) }
			local count = SeatFacing.seeing(narrow, seats, 0, sees)
			expect(count > 0 and count < #seats).toBe(true)
			expect(SeatFacing.blind(narrow, seats, 0, sees)).toBe(false)
		end)
		it("says nothing with no seats or no screen", function()
			expect(SeatFacing.blind({}, seatsOf(byScreen2), 0, sees)).toBe(false)
			expect(SeatFacing.blind({ screen1 }, {}, 0, sees)).toBe(false)
		end)
		it("counts a ground screen from a balcony seat, not one upstairs from the ground", function()
			local balcony = { { x = 0, z = -30, rotation = 2 } }
			expect(SeatFacing.blind({ screen(0, 0, 0, 0) }, balcony, 1, sees)).toBe(false)
			expect(SeatFacing.blind({ screen(0, 0, 0, 1) }, balcony, 0, sees)).toBe(true)
		end)
	end)

	describe("SeatFacing.turnThatSees", function()
		local screens = { screen1, screen2 }
		local function spotsAt(turn: number): { Spot }
			return seatsOf(turned(byScreen2, turn))
		end
		it("finds the next turn R gives that sees (round 4: three presses from the start)", function()
			expect(SeatFacing.turnThatSees(screens, spotsAt, 0, sees, 2)).toBe(1)
			expect(SeatFacing.turnThatSees(screens, spotsAt, 0, sees, 3)).toBe(1)
			expect(SeatFacing.turnThatSees(screens, spotsAt, 0, sees, 0)).toBe(1)
		end)
		it("finds none when no turn sees a screen", function()
			local far = { screen(0, 0, 0, 0, 5) }
			local function lost(turn: number): { Spot }
				return { { x = 60, z = -2, rotation = turn } }
			end
			expect(SeatFacing.turnThatSees(far, lost, 0, sees, 0)).toBe(nil)
		end)
	end)
end
