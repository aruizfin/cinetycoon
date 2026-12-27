--!strict
-- Crowd: a new cinema fills up with the tickets it sells (D-100).

local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local Crowd = require("../src/shared/Logic/Crowd")

local RULES: Crowd.Rules = {
	from = 0.4,
	fullAt = 200,
	lineFrom = 3,
	lineEach = 10,
	ordersFrom = 3,
	sureOrders = 2,
	tiersFrom = { Rare = 15, Legendary = 45 },
}

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function near(actual: number, expected: number)
		assert(math.abs(actual - expected) < 1e-9, `expected {expected}, got {actual}`)
	end

	describe("Crowd.share", function()
		it("starts at `from` and reaches every seat at `fullAt`", function()
			near(Crowd.share(RULES, 0), 0.4)
			near(Crowd.share(RULES, 100), 0.7)
			near(Crowd.share(RULES, 200), 1)
		end)
		it("stays whole after that, whatever a save has sold", function()
			near(Crowd.share(RULES, 201), 1)
			near(Crowd.share(RULES, 5_000_000), 1)
			near(Crowd.share(RULES, math.huge), 1)
		end)
		it("never shrinks as tickets are sold", function()
			local before = 0
			for sold = 0, 250 do
				local share = Crowd.share(RULES, sold)
				expect(share >= before).toBe(true)
				before = share
			end
		end)
		it("is whole from the start with the rule switched off", function()
			local off = table.clone(RULES)
			off.fullAt = 0
			near(Crowd.share(off, 0), 1)
		end)
		it("copes with a save that counts below 0", function()
			near(Crowd.share(RULES, -5), 0.4)
		end)
	end)

	describe("Crowd.lineMax", function()
		it("grows by a place every few tickets, up to the lobby's own room", function()
			expect(Crowd.lineMax(RULES, 0, 12)).toBe(3)
			expect(Crowd.lineMax(RULES, 9, 12)).toBe(3)
			expect(Crowd.lineMax(RULES, 10, 12)).toBe(4)
			expect(Crowd.lineMax(RULES, 89, 12)).toBe(11)
			expect(Crowd.lineMax(RULES, 90, 12)).toBe(12)
			expect(Crowd.lineMax(RULES, 100_000, 12)).toBe(12)
		end)
		it("never makes a small lobby's line longer than its room", function()
			expect(Crowd.lineMax(RULES, 0, 2)).toBe(2)
			expect(Crowd.lineMax(RULES, 0, 0)).toBe(0)
		end)
	end)

	describe("Crowd.orders and surelyOrders", function()
		it("nobody orders a snack before the guide's ticket step is learned", function()
			expect(Crowd.orders(RULES, 0)).toBe(false)
			expect(Crowd.orders(RULES, 2)).toBe(false)
			expect(Crowd.orders(RULES, 3)).toBe(true)
			expect(Crowd.orders(RULES, 4000)).toBe(true)
		end)
		it("then everyone does, until the first few orders were served", function()
			expect(Crowd.surelyOrders(RULES, 0)).toBe(true)
			expect(Crowd.surelyOrders(RULES, 1)).toBe(true)
			expect(Crowd.surelyOrders(RULES, 2)).toBe(false)
		end)
	end)

	describe("Crowd.comes", function()
		it("lets a tier in from its own ticket on", function()
			expect(Crowd.comes(RULES, 14, "Rare")).toBe(false)
			expect(Crowd.comes(RULES, 15, "Rare")).toBe(true)
			expect(Crowd.comes(RULES, 15, "Legendary")).toBe(false)
			expect(Crowd.comes(RULES, 45, "Legendary")).toBe(true)
		end)
		it("lets a tier without a number in from the start", function()
			expect(Crowd.comes(RULES, 0, "Common")).toBe(true)
			expect(Crowd.comes(RULES, 0, "Epic")).toBe(true)
		end)
	end)

	describe("The game's own crowd", function()
		local crowd: Crowd.Rules = GameConfig.Crowd
		local function guestsAMinute(seats: number, sold: number): number
			return seats * Crowd.share(crowd, sold) * 60 / GameConfig.SHOW_CYCLE_SECONDS
		end

		it("sends a new 12-seat cinema 4 to 5 guests a minute, half of what it was", function()
			local first = guestsAMinute(12, 0)
			expect(first > 4 and first < 5).toBe(true)
			expect(first <= guestsAMinute(12, crowd.fullAt) / 2).toBe(true)
		end)
		it("stays at what one person can do alone until the first helpers are in", function()
			-- A newcomer sells, serves and cleans for 9 to 10 guests a minute
			-- (measured with the bot). 16 seats and 60 tickets: about when the
			-- Cleaner is hired.
			expect(guestsAMinute(16, 60) < 9).toBe(true)
		end)
		it("keeps the line short while the owner is alone", function()
			expect(Crowd.lineMax(crowd, 0, 12)).toBe(3)
			expect(Crowd.lineMax(crowd, 25, 12) <= 5).toBe(true)
		end)
	end)
end
