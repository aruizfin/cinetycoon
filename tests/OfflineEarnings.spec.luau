--!strict
-- The rules of offline earnings (D-023, D-078; docs/ECONOMY.md section 6):
-- what the staff earn a minute with nobody at the counters, the time that
-- counts, the payout and the words on the Welcome Back card.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local OfflineEarnings = require("../src/shared/Logic/OfflineEarnings")

local RULES: OfflineEarnings.Rules = { share = 0.2, maxSeconds = 4 * 60 * 60, minSeconds = 5 * 60 }
local NOW = 1_800_000_000
local HOUR = 60 * 60

-- The starter cinema (12 seats) with a level 1 Cashier and Cleaner, a level
-- 0 Ticket Booth ($5) and no Snack Worker.
local function starter(): OfflineEarnings.Facts
	return {
		guestSeats = 12,
		showCycleSeconds = 75,
		cashierRate = 10,
		snackWorkerRate = 0,
		cleanerRate = 10,
		ticketPrice = 5,
		ordersPerGuest = 0.5625, -- popcorn only (SnackOrders.buyShare)
		cashPerGuest = 1.6875, -- $3 popcorn (SnackOrders.cashShare)
	}
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

-- Config uses Roblox types (Color3), so load only its OfflineEarnings table
-- from its text: plain numbers.
local function configRules(): OfflineEarnings.Rules
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "\n\tOfflineEarnings = (%b{})")
	assert(block, "Config's OfflineEarnings table not found")
	return luau.load(`return {block}`)() :: OfflineEarnings.Rules
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("rate", function()
		it("sells a ticket to every guest the seats bring when the staff keep up", function()
			local rate = OfflineEarnings.rate(starter())
			expect(near(rate.tickets, 9.6)).toBe(true) -- 12 seats x 60 / 75 s
			expect(rate.snacks).toBe(0) -- nobody at the snack bar
			expect(near(rate.cash, 48)).toBe(true)
		end)
		it("sells no more tickets than the Cashier sells or the Cleaner cleans seats for", function()
			local facts = starter()
			facts.guestSeats = 48 -- 38.4 guests a minute
			facts.cashierRate = 30
			facts.cleanerRate = 22
			expect(OfflineEarnings.rate(facts).tickets).toBe(22)
			facts.cleanerRate = 46
			expect(OfflineEarnings.rate(facts).tickets).toBe(30)
		end)
		it("serves the snack orders the Snack Worker keeps up with, at the average order", function()
			local facts = starter()
			facts.snackWorkerRate = 9 -- more than the 5.4 orders a minute
			local rate = OfflineEarnings.rate(facts)
			expect(near(rate.snacks, 9.6 * 0.5625)).toBe(true)
			expect(near(rate.cash, 48 + 9.6 * 1.6875)).toBe(true)
			facts.snackWorkerRate = 5 -- fewer: each order still pays $3 on average
			local slow = OfflineEarnings.rate(facts)
			expect(slow.snacks).toBe(5)
			expect(near(slow.cash, 48 + 15)).toBe(true)
		end)
		it("earns nothing without a Cashier, a Cleaner or seats", function()
			for _, key in { "cashierRate", "cleanerRate", "guestSeats" } do
				local facts = starter() :: any
				facts[key] = 0
				local rate = OfflineEarnings.rate(facts)
				expect(rate.tickets).toBe(0)
				expect(rate.cash).toBe(0)
			end
		end)
		it("reads junk as nothing: never NaN, infinite or below zero", function()
			local facts = starter() :: any
			facts.guestSeats = 0 / 0
			expect(OfflineEarnings.rate(facts).cash).toBe(0)
			facts = starter() :: any
			facts.showCycleSeconds = 0
			expect(OfflineEarnings.rate(facts).cash).toBe(0)
			facts = starter() :: any
			facts.ticketPrice = -5
			facts.snackWorkerRate = math.huge
			facts.ordersPerGuest = 0 -- and no division by zero for the average order
			local rate = OfflineEarnings.rate(facts)
			expect(rate.cash).toBe(0)
			expect(rate.snacks).toBe(0)
		end)
	end)

	describe("time away", function()
		it("is the time since lastOnline on the server's clock", function()
			expect(OfflineEarnings.awaySeconds(NOW - 3 * HOUR, NOW)).toBe(3 * HOUR)
		end)
		it("is 0 for a save with no lastOnline, or junk in it", function()
			expect(OfflineEarnings.awaySeconds(nil, NOW)).toBe(0)
			expect(OfflineEarnings.awaySeconds("1799990000", NOW)).toBe(0)
			expect(OfflineEarnings.awaySeconds(0 / 0, NOW)).toBe(0)
			expect(OfflineEarnings.awaySeconds(-math.huge, NOW)).toBe(0)
		end)
		it("is 0, never below, when another server's clock ran ahead", function()
			expect(OfflineEarnings.awaySeconds(NOW + 40, NOW)).toBe(0)
		end)
		it("counts nothing under the minimum, everything up to the cap, then the cap", function()
			expect(OfflineEarnings.counted(RULES, 0)).toBe(0)
			expect(OfflineEarnings.counted(RULES, 299)).toBe(0) -- a rejoin
			expect(OfflineEarnings.counted(RULES, 300)).toBe(300)
			expect(OfflineEarnings.counted(RULES, 3 * HOUR)).toBe(3 * HOUR)
			expect(OfflineEarnings.counted(RULES, 30 * HOUR)).toBe(4 * HOUR)
		end)
	end)

	describe("payout", function()
		it("pays the share of the staff's income for the time counted, in whole dollars", function()
			local payout = OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 48, 1)
			expect(payout.away).toBe(HOUR)
			expect(payout.counted).toBe(HOUR)
			expect(payout.capped).toBe(false)
			expect(payout.amount).toBe(576) -- $48 a minute x 20% x 60 minutes
			expect(OfflineEarnings.payout(RULES, NOW - 7 * 60, NOW, 10.4, 1).amount).toBe(14) -- 14.56
		end)
		it("doubles with 2x Cash", function()
			local payout = OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 48, 2)
			expect(payout.boost).toBe(2)
			expect(payout.amount).toBe(1152)
		end)
		it("pays at most 4 hours, and says it was capped", function()
			local payout = OfflineEarnings.payout(RULES, NOW - 10 * HOUR, NOW, 48, 1)
			expect(payout.counted).toBe(4 * HOUR)
			expect(payout.capped).toBe(true)
			expect(payout.amount).toBe(2304)
		end)
		it("pays nothing for a rejoin, a new save or a cinema whose staff earn nothing", function()
			local rejoin = OfflineEarnings.payout(RULES, NOW - 120, NOW, 48, 1)
			expect(rejoin.amount).toBe(0)
			expect(rejoin.capped).toBe(false)
			expect(OfflineEarnings.payout(RULES, nil, NOW, 48, 2).amount).toBe(0)
			expect(OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 0, 2).amount).toBe(0)
			expect(OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 0 / 0, 1).amount).toBe(0)
		end)
		it("never multiplies by less than 1", function()
			expect(OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 48, 0).amount).toBe(576)
			expect(OfflineEarnings.payout(RULES, NOW - HOUR, NOW, 48, 0 / 0).boost).toBe(1)
		end)
	end)

	describe("words on the card", function()
		it("says the time in hours and minutes, rounded down, 1 min at the least", function()
			expect(OfflineEarnings.describeTime(0)).toBe("1 min")
			expect(OfflineEarnings.describeTime(119)).toBe("1 min")
			expect(OfflineEarnings.describeTime(45 * 60 + 59)).toBe("45 min")
			expect(OfflineEarnings.describeTime(HOUR)).toBe("1 h")
			expect(OfflineEarnings.describeTime(3 * HOUR + 12 * 60)).toBe("3 h 12 min")
			expect(OfflineEarnings.describeTime(4 * HOUR)).toBe("4 h")
			expect(OfflineEarnings.describeTime(0 / 0)).toBe("1 min")
		end)
		it("names who to hire when the staff earned nothing", function()
			expect(OfflineEarnings.hireHint(false, false)).toBe(
				"Welcome back! Hire a Cashier and a Cleaner: staff keep your cinema earning while you're away."
			)
			expect(OfflineEarnings.hireHint(false, true)).toBe(
				"Welcome back! Hire a Cashier: with your Cleaner, they keep your cinema earning while you're away."
			)
			expect(OfflineEarnings.hireHint(true, false)).toBe(
				"Welcome back! Hire a Cleaner: with your Cashier, they keep your cinema earning while you're away."
			)
			expect(OfflineEarnings.hireHint(true, true)).toBeNil()
		end)
	end)

	describe("Config.OfflineEarnings", function()
		it("has D-023's 20% and 4 hours, and D-078's 5 minutes (PROPOSED)", function()
			local rules = configRules()
			expect(rules.share).toBe(0.2)
			expect(rules.maxSeconds).toBe(4 * HOUR)
			expect(rules.minSeconds).toBe(5 * 60)
		end)
	end)
end
