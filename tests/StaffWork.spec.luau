--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local StaffWork = require("../src/shared/Logic/StaffWork")

-- Config uses Roblox types (Color3), so read the staff numbers from its text.
local function staffEntry(id: string): { [string]: number | string }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, `\n\t{id} = (%b\{\})`)
	assert(block, `Config.Upgrades.{id} not found`)
	local entry: { [string]: number | string } = {}
	for key, value in string.gmatch(block, "(%w+) = ([^,\n]+),") do
		local number = tonumber(value)
		entry[key] = if number then number else string.gsub(value, '"', "")
	end
	return entry
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("staff rates (docs/ECONOMY.md section 4)", function()
		it("does nothing before the hire, rateBase at level 1, more each level", function()
			local cashier = { rateBase = 6, ratePerLevel = 5 }
			expect(StaffWork.rate(cashier, 0)).toBe(0)
			expect(StaffWork.rate(cashier, 1)).toBe(6)
			expect(StaffWork.rate(cashier, 2)).toBe(11)
			expect(StaffWork.rate(cashier, 10)).toBe(51)
			expect(StaffWork.rate({}, 3)).toBe(0) -- not staff
		end)

		it("Config has the cashier, snack worker and cleaner of the economy plan", function()
			local expected = {
				Cashier = { baseCost = 750, rateBase = 10, ratePerLevel = 5, top = 55 }, -- 10 since D-054
				SnackWorker = { baseCost = 1000, rateBase = 5, ratePerLevel = 4, top = 41 },
				Cleaner = { baseCost = 400, rateBase = 10, ratePerLevel = 6, top = 64 },
			}
			for id, want in expected do
				local entry = staffEntry(id)
				expect(entry.id).toBe(id)
				expect(entry.category).toBe("Staff")
				expect(entry.baseCost).toBe(want.baseCost)
				expect(entry.costGrowth).toBe(1.45)
				expect(entry.maxLevel).toBe(10)
				local def =
					{ rateBase = entry.rateBase :: number, ratePerLevel = entry.ratePerLevel :: number }
				expect(StaffWork.rate(def, 1)).toBe(want.rateBase)
				expect(StaffWork.rate(def, 10)).toBe(want.top)
			end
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
