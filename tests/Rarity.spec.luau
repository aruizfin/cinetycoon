--!strict
local TestKit = require("./TestKit")
local Rarity = require("../src/shared/Logic/Rarity")

local TIERS: { Rarity.Tier } = {
	{ id = "Common", weight = 850, payMultiplier = 1, announce = false },
	{ id = "Rare", weight = 110, payMultiplier = 2, announce = false },
	{ id = "Epic", weight = 35, payMultiplier = 5, announce = false },
	{ id = "Legendary", weight = 5, payMultiplier = 15, announce = true },
}

local function fixed(value: number): () -> number
	return function()
		return value
	end
end

-- Small deterministic generator so the distribution test never flakes.
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("roll", function()
		it("maps the bottom of the range to the first tier", function()
			expect(Rarity.roll(TIERS, fixed(0))).toBe("Common")
		end)
		it("maps the top of the range to the last tier", function()
			expect(Rarity.roll(TIERS, fixed(0.99999))).toBe("Legendary")
		end)
		it("respects the boundaries between tiers", function()
			expect(Rarity.roll(TIERS, fixed(0.8499))).toBe("Common")
			expect(Rarity.roll(TIERS, fixed(0.851))).toBe("Rare")
			expect(Rarity.roll(TIERS, fixed(0.961))).toBe("Epic")
			expect(Rarity.roll(TIERS, fixed(0.996))).toBe("Legendary")
		end)
		it("never picks a tier with weight 0", function()
			local mvp: { Rarity.Tier } = {
				{ id = "Common", weight = 995, payMultiplier = 1, announce = false },
				{ id = "Rare", weight = 0, payMultiplier = 2, announce = false },
				{ id = "Epic", weight = 0, payMultiplier = 5, announce = false },
				{ id = "Legendary", weight = 5, payMultiplier = 15, announce = true },
			}
			local rng = seeded(42)
			for _ = 1, 5000 do
				local id = Rarity.roll(mvp, rng)
				expect(id == "Common" or id == "Legendary").toBeTruthy()
			end
		end)
		it("matches the weights over many rolls", function()
			local counts: { [string]: number } = {}
			local rng = seeded(7)
			local rolls = 100000
			for _ = 1, rolls do
				local id = Rarity.roll(TIERS, rng)
				counts[id] = (counts[id] or 0) + 1
			end
			-- Within 1 percentage point of the target share.
			expect(math.abs((counts.Common or 0) / rolls - 0.85) < 0.01).toBeTruthy()
			expect(math.abs((counts.Rare or 0) / rolls - 0.11) < 0.01).toBeTruthy()
			expect(math.abs((counts.Legendary or 0) / rolls - 0.005) < 0.002).toBeTruthy()
		end)
		it("refuses a table where every weight is 0", function()
			expect(function()
				Rarity.roll(
					{ { id = "Common", weight = 0, payMultiplier = 1, announce = false } },
					fixed(0.5)
				)
			end).toThrow()
		end)
	end)

	describe("rollWithLuck", function()
		local RULES: Rarity.LuckRules =
			{ tier = "Legendary", newSaveTickets = 100, firstFrom = 30, firstBy = 60, cap = 400 }
		local MVP: { Rarity.Tier } = {
			{ id = "Common", weight = 995, payMultiplier = 1, announce = false },
			{ id = "Legendary", weight = 5, payMultiplier = 15, announce = true },
		}

		it("rolls normally for an old save with no bad luck", function()
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 5000)).toBe("Common")
			expect(Rarity.rollWithLuck(MVP, fixed(0.99999), RULES, streak, 5000)).toBe("Legendary")
		end)
		it("counts guests since the last one and resets on one", function()
			local streak = Rarity.newStreak()
			for _ = 1, 3 do
				Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 5000)
			end
			expect(streak.since).toBe(3)
			Rarity.rollWithLuck(MVP, fixed(0.99999), RULES, streak, 5000)
			expect(streak.since).toBe(0)
			expect(streak.seen).toBe(1)
		end)
		it("forces one after `cap` guests without one", function()
			local streak = Rarity.newStreak()
			streak.since = 399
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 5000)).toBe("Common")
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 5000)).toBe("Legendary")
			expect(streak.since).toBe(0)
		end)
		it("gives a new save its first one at a ticket count between firstFrom and firstBy", function()
			local streak = Rarity.newStreak()
			-- rng 0: the first one is due at ticket 30 exactly.
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 29)).toBe("Common")
			expect(streak.firstAt).toBe(30)
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 30)).toBe("Legendary")
			-- Only one: after it, rolls are normal again.
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 31)).toBe("Common")
			for _, value in { 0.5, 0.99999 } do
				local other = Rarity.newStreak()
				Rarity.rollWithLuck(MVP, fixed(value), RULES, other, 0)
				local due = other.firstAt :: number
				expect(due >= 30 and due <= 60).toBeTruthy()
			end
		end)
		it("does not force a first one when one already came this session", function()
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(MVP, fixed(0.99999), RULES, streak, 10)).toBe("Legendary")
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 45)).toBe("Common")
		end)
		it("leaves saves past newSaveTickets alone", function()
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 100)).toBe("Common")
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, math.huge)).toBe("Common")
		end)
		it("never forces a tier that is switched off", function()
			local off: { Rarity.Tier } = {
				{ id = "Common", weight = 1000, payMultiplier = 1, announce = false },
				{ id = "Legendary", weight = 0, payMultiplier = 15, announce = true },
			}
			local streak = Rarity.newStreak()
			streak.since = 10000
			expect(Rarity.rollWithLuck(off, fixed(0), RULES, streak, 40)).toBe("Common")
		end)
		it("keeps every gap within the cap and the share near the weight over many rolls", function()
			local streak = Rarity.newStreak()
			local rng = seeded(11)
			local rolls, count, gap, longest = 200000, 0, 0, 0
			for _ = 1, rolls do
				if Rarity.rollWithLuck(MVP, rng, RULES, streak, 5000) == "Legendary" then
					count += 1
					gap = 0
				else
					gap += 1
					longest = math.max(longest, gap)
				end
			end
			expect(longest <= RULES.cap).toBeTruthy() -- at most `cap` other guests in a row
			-- The cap only trims the longest gaps: the share stays near 0.5%
			-- (this generator gives about 0.4% without the cap, 0.47% with it).
			local share = count / rolls
			expect(share > 0.003 and share < 0.0065).toBeTruthy()
		end)
	end)

	describe("multiplier", function()
		it("returns the tier's multiplier", function()
			expect(Rarity.multiplier(TIERS, "Legendary")).toBe(15)
			expect(Rarity.multiplier(TIERS, "Common")).toBe(1)
		end)
		it("pays like Common for an unknown id", function()
			expect(Rarity.multiplier(TIERS, "Mythic")).toBe(1)
		end)
	end)
end
