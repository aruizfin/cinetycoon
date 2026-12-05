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
				Cashier = { baseCost = 750, rateBase = 6, ratePerLevel = 5, top = 51 },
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
			local progress = StaffWork.advance(0, 600, 6) -- 10 minutes with no guests
			expect(progress).toBe(1)
			progress = StaffWork.done(progress)
			expect(StaffWork.ready(progress)).toBe(false) -- one job, then the normal pace
		end)

		it("does not work before the hire", function()
			expect(StaffWork.advance(0.5, 10, 0)).toBe(0.5)
		end)
	end)
end
