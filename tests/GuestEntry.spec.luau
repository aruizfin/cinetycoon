--!strict
-- Guests come in where the cinema's way in is (D-049, docs/22-BUILDING-PASS.md):
-- GuestPath.stepsFrom, then Logic/GuestEntry picks the front row's door and
-- aims the street's ways at it.
local TestKit = require("./TestKit")
local GuestEntry = require("../src/shared/Logic/GuestEntry")
local GuestPath = require("../src/shared/Logic/GuestPath")
local IslandLayout = require("../src/shared/Logic/IslandLayout")

type Point = GuestEntry.Point

local COLS, ROWS = 64, 64

-- A ground floor with `walls` cells blocked: { { x0, x1, z } } rows of cells x0..x1.
local function grid(walls: { { number } }): GuestPath.Grid
	local blocked: { [number]: boolean } = {}
	for _, wall in walls do
		for x = wall[1], wall[2] do
			blocked[wall[3] * COLS + x] = true
		end
	end
	return { cols = COLS, rows = ROWS, blocked = blocked }
end

-- The front row's open cells from x0 to x1 (the player's land), by x.
local function frontRow(g: GuestPath.Grid, x0: number, x1: number): { number }
	local out: { number } = {}
	for x = x0, x1 do
		if GuestPath.isOpen(g, x, 0) then
			table.insert(out, x)
		end
	end
	return out
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local function length(way: { Point }): number
	local total = 0
	for index = 2, #way do
		total += math.sqrt((way[index].x - way[index - 1].x) ^ 2 + (way[index].z - way[index - 1].z) ^ 2)
	end
	return total
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("how far a walk is (GuestPath.stepsFrom)", function()
		it("counts straight steps as 1 and diagonal ones as the square root of 2", function()
			local steps = GuestPath.stepsFrom(grid({}), { { x = 10, z = 10 } })
			expect(steps[10 * COLS + 10]).toBe(0)
			expect(steps[10 * COLS + 15]).toBe(5)
			expect(near(steps[13 * COLS + 13], 3 * math.sqrt(2))).toBe(true)
		end)

		it("goes round walls and takes the nearest of several starts", function()
			-- A wall across row 5 from x 0 to 20: from (10, 10) to (10, 0) round its end.
			local walled = grid({ { 0, 20, 5 } })
			local steps = GuestPath.stepsFrom(walled, { { x = 10, z = 10 } })
			expect(steps[5 * COLS + 10]).toBe(nil) -- under the wall
			expect(steps[0 * COLS + 10] > 10).toBe(true)
			local two = GuestPath.stepsFrom(grid({}), { { x = 10, z = 10 }, { x = 40, z = 10 } })
			expect(two[10 * COLS + 38]).toBe(2)
		end)

		it("stops once the nearest goal is walked to, when given goals", function()
			local goals = { [0 * COLS + 25] = true, [0 * COLS + 40] = true }
			local steps = GuestPath.stepsFrom(grid({}), { { x = 25, z = 8 } }, goals)
			expect(steps[0 * COLS + 25]).toBe(8)
			expect(steps[0 * COLS + 40]).toBe(nil) -- farther than the nearest goal
			expect(steps[63 * COLS + 63]).toBe(nil)
			-- Goals as near as each other are all walked to.
			local both = GuestPath.stepsFrom(grid({}), { { x = 30, z = 8 } }, { [20] = true, [40] = true })
			expect(both[20]).toBe(both[40])
		end)

		it("reaches nothing from a cell walled in all round", function()
			local boxed = grid({ { 9, 11, 9 }, { 9, 9, 10 }, { 11, 11, 10 }, { 9, 11, 11 } })
			local steps = GuestPath.stepsFrom(boxed, { { x = 10, z = 10 } })
			expect(steps[0]).toBe(nil)
			expect(steps[10 * COLS + 10]).toBe(0)
		end)
	end)

	describe("which door guests use (GuestEntry.pick)", function()
		it("comes in straight in front of the booth when the front is open", function()
			local g = grid({})
			local steps = GuestPath.stepsFrom(g, { { x = 25, z = 8 } })
			expect(GuestEntry.pick(steps, COLS, 0, frontRow(g, 16, 47), 17)).toBe(25)
		end)

		it("comes in through the door in a walled front", function()
			-- A wall along the front row from x 16 to 47, a door's opening at x 40-41.
			local g = grid({ { 16, 39, 0 }, { 42, 47, 0 } })
			local candidates = frontRow(g, 16, 47)
			expect(candidates).toEqual({ 40, 41 })
			local steps = GuestPath.stepsFrom(g, { { x = 25, z = 8 } })
			expect(GuestEntry.pick(steps, COLS, 0, candidates, 17)).toBe(40) -- the side nearer the booth
		end)

		it("goes through a door set back from the street", function()
			-- The cinema's front wall is on row 6 (side to side), its door at x 30-31;
			-- the front row is open ground.
			local g = grid({ { 0, 29, 6 }, { 32, 63, 6 } })
			local steps = GuestPath.stepsFrom(g, { { x = 20, z = 12 } })
			local x = GuestEntry.pick(steps, COLS, 0, frontRow(g, 16, 47), 17)
			expect(x == 30 or x == 31).toBe(true) -- in front of the door, not of the booth
		end)

		it("picks the one nearer the marker between doors as near as each other", function()
			local g = grid({ { 16, 19, 0 }, { 21, 43, 0 }, { 45, 47, 0 } }) -- openings at x 20 and 44
			local steps = GuestPath.stepsFrom(g, { { x = 32, z = 8 } })
			expect(GuestEntry.pick(steps, COLS, 0, frontRow(g, 16, 47), 17)).toBe(20)
			expect(GuestEntry.pick(steps, COLS, 0, frontRow(g, 16, 47), 47)).toBe(44)
		end)

		it("picks the same door when the walk stops at the front row's squares", function()
			local cases = {
				{ walls = {}, from = { x = 25, z = 8 } },
				{ walls = { { 16, 39, 0 }, { 42, 47, 0 } }, from = { x = 25, z = 8 } },
				{ walls = { { 0, 29, 6 }, { 32, 63, 6 } }, from = { x = 20, z = 12 } },
				{ walls = { { 16, 19, 0 }, { 21, 43, 0 }, { 45, 47, 0 } }, from = { x = 32, z = 8 } },
			}
			for _, case in cases do
				local g = grid(case.walls)
				local candidates = frontRow(g, 16, 47)
				local goals: { [number]: boolean } = {}
				for _, x in candidates do
					goals[x] = true
				end
				for _, prefer in { 17, 47 } do
					local all =
						GuestEntry.pick(GuestPath.stepsFrom(g, { case.from }), COLS, 0, candidates, prefer)
					local early = GuestEntry.pick(
						GuestPath.stepsFrom(g, { case.from }, goals),
						COLS,
						0,
						candidates,
						prefer
					)
					expect(early).toBe(all)
				end
			end
		end)

		it("has no door when the front is walled shut", function()
			local g = grid({ { 0, 63, 0 } })
			local steps = GuestPath.stepsFrom(g, { { x = 25, z = 8 } })
			expect(GuestEntry.pick(steps, COLS, 0, frontRow(g, 16, 47), 17)).toBe(nil)
			-- Walled in behind an open front: the open front can't be walked to.
			local boxed = grid({ { 20, 30, 4 }, { 20, 20, 5 }, { 30, 30, 5 }, { 20, 30, 12 } })
			for z = 5, 11 do
				boxed.blocked[z * COLS + 20] = true
				boxed.blocked[z * COLS + 30] = true
			end
			local inside = GuestPath.stepsFrom(boxed, { { x = 25, z = 8 } })
			expect(GuestEntry.pick(inside, COLS, 0, frontRow(boxed, 16, 47), 17)).toBe(nil)
		end)
	end)

	describe("the street's ways, aimed at the door (GuestEntry.aimIn, aimOut)", function()
		-- The game's street (Greybox): doors were at x -30 and 30, in the
		-- lot's frame (z: studs out from the plot's front edge, street < 0).
		local P = IslandLayout.defaults()
		local walks = IslandLayout.guestWalks(P, -30, 30, IslandLayout.defaultWalks())
		local reach = 0
		for _, list in { walks.ins, walks.outs } do
			for _, way in list do
				for _, point in way do
					reach = math.max(reach, math.abs(point.x))
				end
			end
		end

		it("slides the sidewalk way with the door, so it is as long", function()
			local sidewalk = walks.ins[1]
			local aimed = GuestEntry.aimIn(sidewalk, -30, 10, reach)
			expect(near(aimed[#aimed].x, 10)).toBe(true)
			expect(near(length(aimed), length(sidewalk))).toBe(true)
			for _, point in aimed do
				expect(math.abs(point.x) <= reach).toBe(true)
				expect(point.z).toBe(sidewalk[1].z)
			end
		end)

		it("brings it from the other side where sliding would leave the sidewalk", function()
			local sidewalk = walks.ins[1]
			local aimed = GuestEntry.aimIn(sidewalk, -30, -62, reach)
			expect(near(aimed[#aimed].x, -62)).toBe(true)
			expect(aimed[1].x > -62).toBe(true) -- from the right now
			expect(near(length(aimed), length(sidewalk))).toBe(true)
			for _, point in aimed do
				expect(math.abs(point.x) <= reach).toBe(true)
			end
		end)

		it("keeps the zebra crossing and walks the sidewalk to the door", function()
			local crossing = walks.ins[2]
			local aimed = GuestEntry.aimIn(crossing, -30, 40, reach)
			expect(#aimed).toBe(#crossing)
			for index = 1, #crossing - 1 do
				expect(aimed[index].x).toBe(crossing[index].x)
				expect(aimed[index].z).toBe(crossing[index].z)
			end
			expect(aimed[#aimed].x).toBe(40)
			expect(aimed[#aimed].z).toBe(crossing[#crossing].z)
		end)

		it("leaves from the door the same way, backwards", function()
			local sidewalk = walks.outs[1]
			local aimed = GuestEntry.aimOut(sidewalk, 30, -10, reach)
			expect(near(aimed[1].x, -10)).toBe(true)
			expect(near(length(aimed), length(sidewalk))).toBe(true)
			local far = GuestEntry.aimOut(sidewalk, 30, 62, reach)
			expect(near(far[1].x, 62)).toBe(true)
			expect(far[#far].x < 62).toBe(true) -- away to the left: the right runs off the sidewalk
			local crossing = walks.outs[2]
			local out = GuestEntry.aimOut(crossing, 30, -20, reach)
			expect(out[1].x).toBe(-20)
			expect(out[#out].x).toBe(crossing[#crossing].x)
		end)

		it("leaves the ways as they were for the old door", function()
			for _, way in walks.ins do
				local aimed = GuestEntry.aimIn(way, -30, -30, reach)
				for index, point in way do
					expect(near(aimed[index].x, point.x) and near(aimed[index].z, point.z)).toBe(true)
				end
			end
		end)

		it("makes the booth wait as much longer as the ways in grew", function()
			local speed = 10
			expect(GuestEntry.extraSeconds(walks.ins, walks.ins, speed)).toBe(0)
			local far: { { Point } } = {}
			local nearer: { { Point } } = {}
			for _, way in walks.ins do
				table.insert(far, GuestEntry.aimIn(way, -30, 60, reach))
				table.insert(nearer, GuestEntry.aimIn(way, -30, -6, reach))
			end
			local extra = GuestEntry.extraSeconds(walks.ins, far, speed)
			expect(extra > 1 and extra < 4).toBe(true) -- the crossing way's sidewalk walk, halved over 2 ways
			expect(GuestEntry.extraSeconds(walks.ins, nearer, speed)).toBe(0) -- shorter: never below 0
		end)
	end)
end
