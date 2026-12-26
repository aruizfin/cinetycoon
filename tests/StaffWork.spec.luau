--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local StaffWork = require("../src/shared/Logic/StaffWork")
local BuildCatalog = require("../src/shared/BuildCatalog")

-- Config uses Roblox types (Color3), so read the staff numbers from its text.
type Entry = { [string]: number | string, rates: { number } }

local function configSource(): string
	return fs.readFile("src/shared/Config.luau")
end

local function staffEntry(id: string): Entry
	local block = string.match(configSource(), `\n\t{id} = (%b\{\})`)
	assert(block, `Config.Upgrades.{id} not found`)
	local rates: { number } = {}
	local list = string.match(block, "rates = (%b{})")
	assert(list, `Config.Upgrades.{id} has no rates`)
	for number in string.gmatch(list, "[%d%.]+") do
		table.insert(rates, tonumber(number) :: number)
	end
	local entry: Entry = { rates = rates }
	for key, value in string.gmatch(block, "(%w+) = ([^,\n]+),") do
		if key ~= "rates" then
			local number = tonumber(value)
			entry[key] = if number then number else string.gsub(value, '"', "")
		end
	end
	return entry
end

-- A number Config sets as `NAME = 1.5,` (the first one in the file).
local function configNumber(name: string): number
	local value = string.match(configSource(), `\n%s*{name} = ([%d%.]+)`)
	assert(value, `Config {name} not found`)
	return tonumber(value) :: number
end

-- The staff numbers before D-068: rateBase + ratePerLevel x (level - 1).
local BEFORE_D068 = {
	Cashier = { base = 10, perLevel = 5 }, -- 10 at level 1 since D-054
	SnackWorker = { base = 5, perLevel = 4 },
	Cleaner = { base = 10, perLevel = 6 },
}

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

		it("Config has the cashier, snack worker and cleaner of the economy plan", function()
			local expected = {
				Cashier = { baseCost = 750, rates = { 10, 15, 20, 25, 30, 40, 50, 60, 70, 80 } },
				SnackWorker = { baseCost = 1000, rates = { 5, 9, 13, 17, 21, 29, 37, 45, 53, 61 } },
				Cleaner = { baseCost = 400, rates = { 10, 16, 22, 28, 34, 46, 58, 70, 82, 94 } },
			}
			for id, want in expected do
				local entry = staffEntry(id)
				expect(entry.id).toBe(id)
				expect(entry.category).toBe("Staff")
				expect(entry.baseCost).toBe(want.baseCost)
				expect(entry.costGrowth).toBe(1.45)
				expect(entry.maxLevel).toBe(10)
				expect(#entry.rates).toBe(10) -- one per level
				for level, rate in want.rates do
					expect(StaffWork.rate(entry, level)).toBe(rate)
				end
			end
		end)

		-- The first hour (staff up to level 5) plays as before; past it,
		-- training costs x1.45 a level, so a level adds more, not the same.
		it("keeps levels 1 to 5 as before D-068, then each level adds twice as much", function()
			for id, before in BEFORE_D068 do
				local entry = staffEntry(id)
				for level = 1, 5 do
					expect(StaffWork.rate(entry, level)).toBe(before.base + before.perLevel * (level - 1))
				end
				for level = 6, 10 do
					local step = StaffWork.rate(entry, level) - StaffWork.rate(entry, level - 1)
					expect(step).toBe(2 * before.perLevel)
				end
			end
		end)

		-- 2, 3 and 4 full screens at levels 6, 8 and 10: each seat brings a
		-- guest every show cycle, every guest leaves a seat to clean, and with
		-- the whole menu 3 guests in 4 order a snack (SnackMenu.hungryShare).
		it("keeps up with 2 full screens at level 6, 3 at level 8 and 4 at level 10", function()
			local screen = BuildCatalog.byId.screen
			local perScreen = screen.audience :: number
			expect(screen.maxCount).toBe(4)
			local cycle = configNumber("SHOW_CYCLE_SECONDS")
			local hungry = configNumber("hungryShare")
			local cashier, snackWorker, cleaner =
				staffEntry("Cashier"), staffEntry("SnackWorker"), staffEntry("Cleaner")
			for screens, level in { [2] = 6, [3] = 8, [4] = 10 } do
				local guests = screens * perScreen * 60 / cycle
				expect(StaffWork.rate(cashier, level) >= guests).toBe(true)
				expect(StaffWork.rate(cleaner, level) >= guests).toBe(true)
				expect(StaffWork.rate(snackWorker, level) >= guests * hungry).toBe(true)
				-- ...and the level before doesn't: each one is worth training.
				expect(StaffWork.rate(cashier, level - 1) < guests).toBe(true)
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
			local block = string.match(configSource(), `\n\t{id} = (%b\{\})`)
			assert(block, `Config.Upgrades.{id} not found`)
			local speeds: { number } = {}
			local list = string.match(block, "walkSpeeds = (%b{})")
			if list then
				for number in string.gmatch(list, "[%d%.]+") do
					table.insert(speeds, tonumber(number) :: number)
				end
			end
			return speeds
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
			local staff = configNumber("STAFF_WALK_SPEED")
			local player = configNumber("PLAYER_WALK_SPEED")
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
