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
