--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local Rarity = require("../src/shared/Logic/Rarity")

-- Config uses Roblox types (Color3), so read its rarity numbers from its text.
local function configTiers(): { Rarity.Tier }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "local RarityTiers: { RarityTier } = (%b{})")
	assert(block, "RarityTiers not found in Config.luau")
	local tiers: { Rarity.Tier } = {}
	for entry in string.gmatch(string.sub(block, 2, -2), "%b{}") do
		table.insert(tiers, {
			id = string.match(entry, 'id = "(%w+)"') :: string,
			weight = tonumber(string.match(entry, "weight = ([%d%.]+)")) :: number,
			payMultiplier = tonumber(string.match(entry, "payMultiplier = ([%d%.]+)")) :: number,
			announce = string.match(entry, "announce = (%a+)") == "true",
		})
	end
	return tiers
end

local function configLuck(): Rarity.LuckRules
	local source = fs.readFile("src/shared/Config.luau")
	local line = string.match(source, "LegendaryLuck = ({ tier = [^}]*})") -- the value, not the type
	assert(line, "LegendaryLuck not found in Config.luau")
	local function number(key: string): number
		return tonumber(string.match(line, `{key} = ([%d%.]+)`)) :: number
	end
	return {
		tier = string.match(line, 'tier = "(%w+)"') :: string,
		newSaveTickets = number("newSaveTickets"),
		firstFrom = number("firstFrom"),
		firstBy = number("firstBy"),
		cap = number("cap"),
	}
end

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
			expect(Rarity.multiplier(TIERS, "Secret")).toBe(1)
		end)
	end)

	describe("rank and atLeast", function()
		local LADDER: { Rarity.Tier } = {
			{ id = "Common", weight = 3989, payMultiplier = 1, announce = false },
			{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
			{ id = "Mythic", weight = 1, payMultiplier = 50, announce = true },
		}
		it("ranks tiers in list order", function()
			expect(Rarity.rank(LADDER, "Common")).toBe(1)
			expect(Rarity.rank(LADDER, "Mythic")).toBe(3)
			expect(Rarity.rank(LADDER, "Secret")).toBe(nil)
		end)
		it("counts a tier and every rarer one as at least it", function()
			expect(Rarity.atLeast(LADDER, "Legendary", "Legendary")).toBe(true)
			expect(Rarity.atLeast(LADDER, "Mythic", "Legendary")).toBe(true)
			expect(Rarity.atLeast(LADDER, "Common", "Legendary")).toBe(false)
			expect(Rarity.atLeast(LADDER, "Legendary", "Mythic")).toBe(false)
		end)
		it("never counts an unknown id", function()
			expect(Rarity.atLeast(LADDER, "Secret", "Legendary")).toBe(false)
			expect(Rarity.atLeast(LADDER, "Mythic", "Secret")).toBe(false)
		end)
	end)

	describe("a Mythic and the luck rules (D-045)", function()
		local RULES: Rarity.LuckRules =
			{ tier = "Legendary", newSaveTickets = 100, firstFrom = 30, firstBy = 60, cap = 1000 }
		local LADDER: { Rarity.Tier } = {
			{ id = "Common", weight = 3989, payMultiplier = 1, announce = false },
			{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
			{ id = "Mythic", weight = 1, payMultiplier = 50, announce = true },
		}
		it("resets the Legendary streak like a Legendary", function()
			local streak = Rarity.newStreak()
			streak.since = 500
			expect(Rarity.rollWithLuck(LADDER, fixed(0.99999), RULES, streak, 5000)).toBe("Mythic")
			expect(streak.since).toBe(0)
			expect(streak.seen).toBe(1)
		end)
		it("counts as the new save's first star, so no Legendary is forced after it", function()
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(LADDER, fixed(0.99999), RULES, streak, 10)).toBe("Mythic")
			expect(Rarity.rollWithLuck(LADDER, fixed(0), RULES, streak, 45)).toBe("Common")
		end)
		it("is never forced: the cap forces a Legendary", function()
			local streak = Rarity.newStreak()
			streak.since = 1000
			expect(Rarity.rollWithLuck(LADDER, fixed(0), RULES, streak, 5000)).toBe("Legendary")
		end)
	end)

	describe("Config.RarityTiers (D-010, D-045)", function()
		local tiers = configTiers()
		local luck = configLuck()
		local function weightOf(id: string): number
			local tier = Rarity.find(tiers, id)
			return if tier then tier.weight else 0
		end
		local total = 0
		for _, tier in tiers do
			total += tier.weight
		end
		it("lists the tiers from the most common to the rarest", function()
			local order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
			for index, id in order do
				expect(Rarity.rank(tiers, id)).toBe(index)
			end
		end)
		it("makes a Legendary 1 in 400 guests and a Mythic 1 in 4,000", function()
			expect(math.abs(weightOf("Legendary") / total - 1 / 400) < 1e-9).toBeTruthy()
			expect(math.abs(weightOf("Mythic") / total - 1 / 4000) < 1e-9).toBeTruthy()
		end)
		it("keeps Rare and Epic off in the MVP", function()
			expect(weightOf("Rare")).toBe(0)
			expect(weightOf("Epic")).toBe(0)
		end)
		it("pays x50 for a Mythic and announces both stars", function()
			expect(Rarity.multiplier(tiers, "Mythic")).toBe(50)
			local legendary = Rarity.find(tiers, "Legendary") :: Rarity.Tier
			local mythic = Rarity.find(tiers, "Mythic") :: Rarity.Tier
			expect(legendary.announce).toBe(true)
			expect(mythic.announce).toBe(true)
		end)
		it("caps bad luck at 1,000 guests without a star", function()
			expect(luck.cap).toBe(1000)
			expect(luck.tier).toBe("Legendary")
			expect(luck.firstFrom).toBe(30)
			expect(luck.firstBy).toBe(60)
		end)
		it("gives about 1 Legendary in 372 guests and 1 Mythic in 4,000 with the luck rules", function()
			local streak = Rarity.newStreak()
			local rng = seeded(23)
			local rolls = 400000
			local counts: { [string]: number } = {}
			for _ = 1, rolls do
				local id = Rarity.rollWithLuck(tiers, rng, luck, streak, math.huge)
				counts[id] = (counts[id] or 0) + 1
			end
			local legendary = (counts.Legendary or 0) / rolls
			local mythic = (counts.Mythic or 0) / rolls
			-- Exact: 1 in 372 and 1 in 4,001. This generator's low bits are
			-- not perfect, so allow a wide band; the old 1 in 173 is far outside.
			expect(legendary > 1 / 460 and legendary < 1 / 310).toBeTruthy()
			expect(mythic > 1 / 6000 and mythic < 1 / 2800).toBeTruthy()
		end)
	end)
end
