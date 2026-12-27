--!strict
local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local StaffWork = require("../src/shared/Logic/StaffWork")
local SnackOrders = require("../src/shared/Logic/SnackOrders")
local BuildCatalog = require("../src/shared/BuildCatalog")

local STAFF = { "Cashier", "SnackWorker", "Cleaner" }

-- What levels 9 and 10 each add, before and since D-100: twice what a level
-- added before D-068.
local TOP_STEPS = { Cashier = 10, SnackWorker = 8, Cleaner = 12 }

-- The seats each level is made for (Balance.staffRates).
local ROOMS = {
	{ level = 1, seats = 12 },
	{ level = 2, seats = 24 },
	{ level = 3, seats = 36 },
	{ level = 4, seats = 48 },
	{ level = 8, seats = 72 },
	{ level = 10, seats = 96 },
}

local function staffEntry(id: string): any
	return GameConfig.Upgrades[id]
end

-- Guests a minute a cinema of `seats` gets at a full crowd (D-021).
local function guestsAMinute(seats: number): number
	return seats * 60 / GameConfig.SHOW_CYCLE_SECONDS
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("staff rates (docs/ECONOMY.md section 4, D-068)", function()
		it("does nothing before the hire, then the level's number", function()
			local cashier = { rates = { 10, 15, 20 } }
			expect(StaffWork.rate(cashier, 0)).toBe(0)
			expect(StaffWork.rate(cashier, 1)).toBe(10)
			expect(StaffWork.rate(cashier, 2)).toBe(15)
			expect(StaffWork.rate(cashier, 3)).toBe(20)
			expect(StaffWork.rate(cashier, 4)).toBe(20) -- past the list: its last rate
			expect(StaffWork.rate({}, 3)).toBe(0) -- not staff
			expect(StaffWork.rate({ rates = {} }, 3)).toBe(0)
		end)

		it("Config has the cashier, snack worker and cleaner of the economy plan (D-100)", function()
			local expected = {
				Cashier = { hire = 300, rates = { 15, 20, 30, 40, 45, 50, 55, 60, 70, 80 } },
				SnackWorker = { hire = 400, rates = { 10, 14, 20, 27, 31, 35, 40, 45, 53, 61 } },
				Cleaner = { hire = 200, rates = { 12, 24, 36, 48, 53, 58, 64, 70, 82, 94 } },
			}
			for id, want in expected do
				local entry = staffEntry(id)
				expect(entry.id).toBe(id)
				expect(entry.category).toBe("Staff")
				expect(entry.prices[1]).toBe(want.hire)
				expect(entry.maxLevel).toBe(10)
				expect(#entry.rates).toBe(10) -- one per level
				for level, rate in want.rates do
					expect(StaffWork.rate(entry, level)).toBe(rate)
				end
			end
		end)

		-- "I have this guy who's helping me with the ticket booth, like he's
		-- slow" (Andres's playtest of 2026-12-27): a hire takes over the job in
		-- the starter cinema at its busiest, and one training does in a room of
		-- 24 seats with popcorn and soda on the menu.
		it("a new hire keeps up with 12 seats, and one training with a full screen (D-100)", function()
			local menu = GameConfig.SnackMenu
			local popcorn = SnackOrders.buyShare(menu, {})
			local withSoda = SnackOrders.buyShare(menu, { Soda = 1 })
			local starter, full =
				guestsAMinute(12), guestsAMinute(BuildCatalog.byId.screen.audience :: number)
			expect(StaffWork.rate(staffEntry("Cashier"), 1) >= starter).toBe(true)
			expect(StaffWork.rate(staffEntry("Cleaner"), 1) >= starter).toBe(true)
			expect(StaffWork.rate(staffEntry("SnackWorker"), 1) >= starter * popcorn).toBe(true)
			expect(StaffWork.rate(staffEntry("Cashier"), 2) >= full).toBe(true)
			expect(StaffWork.rate(staffEntry("Cleaner"), 2) >= full).toBe(true)
			expect(StaffWork.rate(staffEntry("SnackWorker"), 2) >= full * withSoda).toBe(true)
		end)

		it("makes every training a step up, and the late ones bigger (D-068)", function()
			for _, id in STAFF do
				local entry = staffEntry(id)
				for level = 2, 10 do
					local step = StaffWork.rate(entry, level) - StaffWork.rate(entry, level - 1)
					expect(step >= 4).toBe(true)
					if level >= 9 then
						expect(step).toBe(TOP_STEPS[id])
					end
				end
			end
		end)

		-- "It is so expensive these guys. To train them and hire them, and
		-- also I do it just so faster" (Andres's playtest of 2026-12-27).
		-- Each room has its level now, so the training a goal asks for empties
		-- the line: every seat brings a guest every show cycle, every guest
		-- leaves a seat to clean, and the hungry ones order a snack.
		it("has a level for each room, and the one before doesn't fill it (D-100)", function()
			local menu = GameConfig.SnackMenu
			local screen = BuildCatalog.byId.screen
			expect((screen.audience :: number) * (screen.maxCount :: number)).toBe(ROOMS[#ROOMS].seats)
			local cashier, snackWorker, cleaner =
				staffEntry("Cashier"), staffEntry("SnackWorker"), staffEntry("Cleaner")
			-- The menu a player has by then, as the goals go.
			local upTo48 = SnackOrders.buyShare(menu, { Soda = 1, HotDog = 1 })
			for _, room in ROOMS do
				local guests = guestsAMinute(room.seats)
				local hungry = if room.seats > 48 then menu.hungryShare else upTo48
				expect(StaffWork.rate(cashier, room.level) >= guests).toBe(true)
				-- The Cleaner has a fifth to spare: they walk between the rooms
				-- (the bot's Cleaner at 42 a minute left 20 of 48 seats dirty).
				expect(StaffWork.rate(cleaner, room.level) >= guests * 1.2).toBe(true)
				expect(StaffWork.rate(snackWorker, room.level) >= guests * hungry).toBe(true)
				-- ...and the level before doesn't: each one is worth training.
				if room.level > 1 then
					expect(StaffWork.rate(cashier, room.level - 1) < guests).toBe(true)
				end
			end
		end)
	end)

	-- Systems/Staff's loop: a tick every 0.25 s; on it the Cleaner grows ready,
	-- sets off for the next seat, or cleans the one they have reached.
	describe("walking to the next job (D-095)", function()
		local TICK = 0.25

		-- Seats cleaned a minute at `rate`, walking `walks` seconds to each in
		-- turn; `onWay` is what a tick on the way does to the progress.
		local function cleans(rate: number, walks: { number }, onWay: (number) -> number): number
			local progress, done, there = 0, 0, nil :: number?
			for tick = 1, 10 * 60 / TICK do
				local now = tick * TICK
				progress = StaffWork.advance(progress, TICK, rate)
				local arrives = there or now + walks[done % #walks + 1]
				there = arrives
				if StaffWork.ready(progress) then
					if now < arrives then
						progress = onWay(progress)
					else
						progress = StaffWork.done(progress)
						done += 1
						there = nil
					end
				end
			end
			return done / 10
		end

		-- Along a row, then 3 s to another room (a level 7 Cleaner, 58 a minute).
		local ROOMS = { 0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 3 }

		it("counts, so a long walk is made up for along the next row", function()
			local before = cleans(58, ROOMS, StaffWork.idle)
			local now = cleans(58, ROOMS, StaffWork.onTheWay)
			expect(before < 50).toBe(true)
			expect(now >= before + 3).toBe(true) -- 46.9 and 50.4
			expect(now <= 58).toBe(true)
		end)

		it("never makes them faster than their level", function()
			for _, rate in { 10, 22, 34, 58, 94 } do
				local pace = cleans(rate, { 0 }, StaffWork.onTheWay)
				expect(pace <= rate + 0.2).toBe(true)
				expect(pace >= rate - 1).toBe(true)
			end
		end)

		it("changes nothing for a young Cleaner, whose walks are shorter than a job", function()
			for _, rate in { 10, 16, 22 } do
				expect(cleans(rate, { 0.4, 0.4, 2 }, StaffWork.onTheWay)).toBe(
					cleans(rate, { 0.4, 0.4, 2 }, StaffWork.idle)
				)
			end
		end)

		it("saves up one job at most, however long the walk", function()
			local progress = 0
			for _ = 1, 100 do
				progress = StaffWork.onTheWay(StaffWork.advance(progress, TICK, 94))
			end
			expect(progress).toBe(2)
			expect(StaffWork.ready(StaffWork.done(progress))).toBe(true)
			expect(StaffWork.ready(StaffWork.done(StaffWork.done(progress)))).toBe(false)
		end)
	end)

	describe("the cleaner's walk (D-072)", function()
		-- Studs a second in Config's entry for `id`, one per level (none: {}).
		local function walkSpeeds(id: string): { number }
			return staffEntry(id).walkSpeeds or {}
		end

		it("walks at the level's speed, else the default", function()
			local cleaner = { walkSpeeds = { 16, 16, 20 } }
			expect(StaffWork.walkSpeed(cleaner, 0, 16)).toBe(16) -- not hired
			expect(StaffWork.walkSpeed(cleaner, 1, 16)).toBe(16)
			expect(StaffWork.walkSpeed(cleaner, 3, 16)).toBe(20)
			expect(StaffWork.walkSpeed(cleaner, 4, 16)).toBe(20) -- past the list: its last speed
			expect(StaffWork.walkSpeed({ rates = { 10 } }, 3, 16)).toBe(16) -- no list
			expect(StaffWork.walkSpeed({ walkSpeeds = {} }, 3, 12)).toBe(12)
		end)

		-- The first hour (levels 1 to 5) walks as before; from level 6 each
		-- level walks 1.6 studs a second faster, up to a player's walk.
		it("keeps levels 1 to 5 at the staff speed, then adds 1.6 a level up to a player's walk", function()
			local speeds = walkSpeeds("Cleaner")
			local staff: number = GameConfig.STAFF_WALK_SPEED
			local player: number = GameConfig.PLAYER_WALK_SPEED
			expect(#speeds).toBe(staffEntry("Cleaner").maxLevel :: number) -- one per level
			for level = 1, 5 do
				expect(StaffWork.walkSpeed({ walkSpeeds = speeds }, level, staff)).toBe(staff)
			end
			for level = 6, 10 do
				local step = speeds[level] - speeds[level - 1]
				expect(math.abs(step - 1.6) < 1e-9).toBe(true)
			end
			expect(speeds[10]).toBe(player) -- a top cleaner keeps up with you, never outwalks you
		end)

		it("leaves the Cashier and the Snack Worker at the staff speed (they stand at a counter)", function()
			expect(#walkSpeeds("Cashier")).toBe(0)
			expect(#walkSpeeds("SnackWorker")).toBe(0)
		end)
	end)

	describe("work", function()
		it("gets a job ready every 60 / rate seconds", function()
			local progress = 0
			for _ = 1, 39 do
				progress = StaffWork.advance(progress, 0.25, 6) -- 9.75 s at 6 a minute
			end
			expect(StaffWork.ready(progress)).toBe(false)
			progress = StaffWork.advance(progress, 0.25, 6)
			expect(StaffWork.ready(progress)).toBe(true)
			expect(StaffWork.secondsPerJob(6)).toBe(10)
			expect(StaffWork.secondsPerJob(0)).toBe(math.huge)
		end)

		it("waits ready with nothing to do, without saving up jobs", function()
			local progress = 0
			for _ = 1, 2400 do -- 10 minutes of 0.25 s ticks with no guests
				progress = StaffWork.advance(progress, 0.25, 6)
				if StaffWork.ready(progress) then
					progress = StaffWork.idle(progress) -- nothing to do
				end
			end
			expect(progress).toBe(1)
			progress = StaffWork.done(progress)
			expect(StaffWork.ready(progress)).toBe(false) -- one job, then the normal pace
			expect(StaffWork.idle(0.4)).toBe(0.4) -- not ready yet: nothing changes
		end)

		-- Server ticks are about 0.25 s but never exact: jobs must still come
		-- at the rate the HUD shows (51 a minute for a level 10 cashier).
		it("works at the rate it shows, whatever the tick length", function()
			for _, tick in { 0.25, 0.2667, 1 / 60, 0.5 } do
				for _, rate in { 6, 51, 64 } do
					local progress, jobs, elapsed = 0, 0, 0
					while elapsed < 600 - 1e-9 do -- 10 minutes, always a guest to serve
						progress = StaffWork.advance(progress, tick, rate)
						elapsed += tick
						while StaffWork.ready(progress) do
							progress = StaffWork.done(progress)
							jobs += 1
						end
					end
					local expected = rate * elapsed / 60
					expect(math.abs(jobs - expected) <= 1).toBe(true)
				end
			end
		end)

		it("banks at most one more job after a long hitch", function()
			local progress = StaffWork.advance(0.5, 30, 51) -- 30 s without a tick
			expect(progress).toBe(2)
			local jobs = 0
			while StaffWork.ready(progress) do
				progress = StaffWork.done(progress)
				jobs += 1
			end
			expect(jobs).toBe(2)
		end)

		it("does not work before the hire", function()
			expect(StaffWork.advance(0.5, 10, 0)).toBe(0.5)
		end)
	end)
end
