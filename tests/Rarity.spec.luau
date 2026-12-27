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
	local line = string.match(source, "LegendaryLuck = ({%s*tier = [^}]*})") -- the value, not the type
	assert(line, "LegendaryLuck not found in Config.luau")
	local function number(key: string): number
		return tonumber(string.match(line, `{key} = ([%d%.]+)`)) :: number
	end
	return {
		tier = string.match(line, 'tier = "(%w+)"') :: string,
		newSaveTickets = number("newSaveTickets"),
		firstFrom = number("firstFrom"),
		firstBy = number("firstBy"),
		secondFrom = number("secondFrom"),
		secondBy = number("secondBy"),
		secondAfterMinutes = number("secondAfterMinutes"),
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

-- Returns the values in order, then the last one forever: tests pick each
-- roll (the first one's ticket, the second one's ticket, then the guests).
local function sequence(values: { number }): () -> number
	local index = 0
	return function()
		index = math.min(index + 1, #values)
		return values[index]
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
		it("leaves out the tiers that can't come yet, and only those (D-100)", function()
			local list: { Rarity.Tier } = {
				{ id = "Common", weight = 60, payMultiplier = 1, announce = false },
				{ id = "Rare", weight = 30, payMultiplier = 2, announce = false },
				{ id = "Legendary", weight = 10, payMultiplier = 25, announce = true },
			} :: any
			local young = Rarity.among(list, function(id)
				return id == "Common"
			end)
			for _, value in { 0, 0.5, 0.99 } do
				expect(Rarity.roll(young, function()
					return value
				end)).toBe("Common")
			end
			-- The list it was given is untouched, and comes back when all come.
			expect(list[2].weight).toBe(30)
			expect(young[1]).toBe(list[1])
			expect(young[3].payMultiplier).toBe(25)
			expect(Rarity.among(list, function()
				return true
			end)).toBe(list)
		end)
		it("keeps the whole list when nothing may come: a roll needs one (D-100)", function()
			local list: { Rarity.Tier } = {
				{ id = "Common", weight = 60, payMultiplier = 1, announce = false },
				{ id = "Rare", weight = 0, payMultiplier = 2, announce = false },
			}
			expect(Rarity.among(list, function()
				return false
			end)).toBe(list)
			-- The one asked for is switched off in the table itself.
			expect(Rarity.among(list, function(id)
				return id == "Rare"
			end)).toBe(list)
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
		local RULES: Rarity.LuckRules = {
			tier = "Legendary",
			newSaveTickets = 100,
			firstFrom = 30,
			firstBy = 60,
			secondFrom = 270,
			secondBy = 330,
			secondAfterMinutes = 15,
			cap = 400,
		}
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
			-- No first one forced. (A session starting from 100 to 329 tickets
			-- still gets D-067's second one later: tested below.)
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, Rarity.newStreak(), 100)).toBe("Common")
			expect(Rarity.rollWithLuck(MVP, fixed(0), RULES, Rarity.newStreak(), math.huge)).toBe("Common")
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

	describe("the second early star (D-067)", function()
		local RULES: Rarity.LuckRules = {
			tier = "Legendary",
			newSaveTickets = 100,
			firstFrom = 30,
			firstBy = 60,
			secondFrom = 270,
			secondBy = 330,
			secondAfterMinutes = 15,
			cap = 1000,
		}
		local LADDER: { Rarity.Tier } = {
			{ id = "Common", weight = 3989, payMultiplier = 1, announce = false },
			{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
			{ id = "Mythic", weight = 1, payMultiplier = 50, announce = true },
		}
		local MINUTE = 60
		local COMMON = 0 -- an rng value that rolls a Common
		local LEGENDARY = 0.9975 -- one that rolls a Legendary by luck (3,989 to 3,999 of 4,000)
		local MYTHIC = 0.99999

		-- A new save's first star, forced at ticket 30 (rng 0), at clock `now`.
		local function firstStar(streak: Rarity.Streak, now: number?)
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 0, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 30, now)).toBe("Legendary")
		end

		it("comes at a ticket between secondFrom and secondBy", function()
			local streak = Rarity.newStreak()
			firstStar(streak, 60)
			-- rng 0: due at ticket 270 exactly.
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 269, 120)).toBe("Common")
			expect(streak.secondAt).toBe(270)
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 270, 130)).toBe("Legendary")
			-- Only one: after it, the luck is normal again, minutes or not.
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 271, 140)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 400, 60 * MINUTE)).toBe("Common")
			expect(streak.seen).toBe(2)
			for _, value in { 0.5, 0.99999 } do
				local other = Rarity.newStreak()
				firstStar(other, 0)
				Rarity.rollWithLuck(LADDER, sequence({ value, COMMON }), RULES, other, 31, 1)
				local due = other.secondAt :: number
				expect(due >= 270 and due <= 330).toBeTruthy()
			end
		end)
		it("comes secondAfterMinutes after the first one when that is sooner", function()
			local streak = Rarity.newStreak()
			firstStar(streak, 4 * MINUTE) -- the first one at minute 4
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 150, 19 * MINUTE - 1)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 151, 19 * MINUTE)).toBe("Legendary")
			-- Its ticket does not bring another one later.
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 300, 25 * MINUTE)).toBe("Common")
		end)
		it("counts the minutes from the last star, not from the session's start", function()
			local streak = Rarity.newStreak()
			firstStar(streak, 10 * MINUTE) -- a slow start: the first one at minute 10
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 100, 15 * MINUTE)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 120, 25 * MINUTE)).toBe("Legendary")
		end)
		it("is the next star: none comes by luck between the first and it (D-100)", function()
			local streak = Rarity.newStreak()
			firstStar(streak, 0)
			streak.secondAt = 300
			for sold = 31, 299 do
				for _, value in { LEGENDARY, MYTHIC } do
					expect(Rarity.rollWithLuck(LADDER, fixed(value), RULES, streak, sold, MINUTE)).toBe(
						"Common"
					)
				end
			end
			expect(streak.seen).toBe(1)
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 300, MINUTE)).toBe("Legendary")
			-- After it, luck brings them as always.
			expect(Rarity.rollWithLuck(LADDER, fixed(LEGENDARY), RULES, streak, 301, MINUTE)).toBe(
				"Legendary"
			)
			expect(Rarity.rollWithLuck(LADDER, fixed(MYTHIC), RULES, streak, 302, MINUTE)).toBe("Mythic")
		end)
		it("leaves the other rarities' chances as they are while it waits for it (D-100)", function()
			local withRares: { Rarity.Tier } = {
				{ id = "Common", weight = 80, payMultiplier = 1, announce = false },
				{ id = "Rare", weight = 10, payMultiplier = 2, announce = false },
				{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
			}
			local streak = Rarity.newStreak()
			streak.startTickets, streak.seen, streak.secondAt, streak.lastAt = 0, 1, 300, 0
			-- The Common and the Rare share the dice: 8 to 1, as before.
			expect(Rarity.rollWithLuck(withRares, fixed(0.88), RULES, streak, 100, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(withRares, fixed(0.89), RULES, streak, 101, 0)).toBe("Rare")
			expect(Rarity.rollWithLuck(withRares, fixed(0.999), RULES, streak, 102, 0)).toBe("Rare")
		end)
		it("lets luck bring them again from `secondBy` tickets on, second star or not", function()
			-- Back at 300 tickets with the second one's ticket behind it.
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(LADDER, fixed(LEGENDARY), RULES, streak, 300, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, fixed(LEGENDARY), RULES, streak, 329, MINUTE)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, fixed(LEGENDARY), RULES, streak, 330, MINUTE)).toBe(
				"Legendary"
			)
		end)
		it("still takes a star that comes by luck before the first one's ticket as the first", function()
			local streak = Rarity.newStreak()
			expect(Rarity.rollWithLuck(LADDER, fixed(MYTHIC), RULES, streak, 10, 0)).toBe("Mythic")
			expect(Rarity.rollWithLuck(LADDER, fixed(LEGENDARY), RULES, streak, 60, MINUTE)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, fixed(COMMON), RULES, streak, 100, 15 * MINUTE)).toBe(
				"Legendary"
			)
		end)
		it("waits for the first star: no second one before it", function()
			local streak = Rarity.newStreak()
			-- First due at ticket 60 (rng 0.99999); 20 minutes pass before it.
			local rng = sequence({ 0.99999, COMMON })
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 0, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 59, 20 * MINUTE)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 60, 21 * MINUTE)).toBe("Legendary")
			-- The second one counts its minutes from there: no star right after.
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 61, 21 * MINUTE + 1)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 200, 36 * MINUTE)).toBe("Legendary")
		end)
		it("gives a save that comes back past the first-star rule its second", function()
			-- It sold 150 tickets in an earlier session, so it met its first.
			local streak = Rarity.newStreak()
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 150, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 200, 15 * MINUTE - 1)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 201, 15 * MINUTE)).toBe("Legendary")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 270, 16 * MINUTE)).toBe("Common")
		end)
		it("never brings one at the first guest of a save that comes back past its ticket", function()
			local streak = Rarity.newStreak()
			local rng = fixed(COMMON) -- due at ticket 270, already behind a save at 300
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 300, 0)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 320, 10 * MINUTE)).toBe("Common")
			-- The minutes still bring it.
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 400, 15 * MINUTE)).toBe("Legendary")
		end)
		it("still comes after D-039's welcome-back star", function()
			-- Back at ticket 70 without a star this session: D-039 forces one at
			-- the first guest; that is the first, so the second still comes.
			local streak = Rarity.newStreak()
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 70, 0)).toBe("Legendary")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 269, 10 * MINUTE)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 270, 11 * MINUTE)).toBe("Legendary")
		end)
		it("leaves sessions that start at secondBy tickets or more alone", function()
			for _, start in { 330, 5000 } do
				local streak = Rarity.newStreak()
				local rng = fixed(COMMON)
				expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, start, 0)).toBe("Common")
				expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, start + 1, 60 * MINUTE)).toBe("Common")
			end
		end)
		it("uses only the ticket when there is no clock", function()
			local streak = Rarity.newStreak()
			firstStar(streak, nil)
			local rng = fixed(COMMON)
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 269, nil)).toBe("Common")
			expect(Rarity.rollWithLuck(LADDER, rng, RULES, streak, 270, nil)).toBe("Legendary")
		end)
		it("never forces a tier that is switched off", function()
			local off: { Rarity.Tier } = {
				{ id = "Common", weight = 1000, payMultiplier = 1, announce = false },
				{ id = "Legendary", weight = 0, payMultiplier = 15, announce = true },
			}
			local streak = Rarity.newStreak()
			local rng = fixed(COMMON)
			Rarity.rollWithLuck(off, rng, RULES, streak, 150, 0)
			expect(Rarity.rollWithLuck(off, rng, RULES, streak, 300, 30 * MINUTE)).toBe("Common")
		end)

		-- A new save at a steady pace, minute by minute, with the real ladder:
		-- the minute its second star comes (nil: none by `horizon`).
		local function secondStarMinute(rng: () -> number, perMinute: number, horizon: number): number?
			local streak = Rarity.newStreak()
			local tickets = 0
			local stars = 0
			while tickets / perMinute < horizon do
				local now = tickets / perMinute * MINUTE
				if
					Rarity.atLeast(
						LADDER,
						Rarity.rollWithLuck(LADDER, rng, RULES, streak, tickets, now),
						"Legendary"
					)
				then
					stars += 1
					if stars == 2 then
						return now / MINUTE
					end
				end
				tickets += 1
			end
			return nil
		end
		it("brings every new player a second star by about minute 21, fast or slow", function()
			local rng = seeded(31)
			-- 19 a minute: a cinema that sells every guest (the economy sim at
			-- minute 15); 8.6: the playtest's pace selling by hand; 6: slower.
			for _, pace in { { 19, 330 / 19 }, { 8.6, 60 / 8.6 + 15 }, { 6, 60 / 6 + 15 } } do
				local perMinute, latest = pace[1], pace[2]
				for _ = 1, 200 do
					local minute = secondStarMinute(rng, perMinute, 40)
					expect(minute ~= nil and minute <= latest + 0.01).toBeTruthy()
				end
			end
		end)
	end)

	describe("the early stars a save met before this session (D-103)", function()
		local RULES: Rarity.LuckRules = {
			tier = "Legendary",
			newSaveTickets = 100,
			firstFrom = 30,
			firstBy = 60,
			secondFrom = 270,
			secondBy = 330,
			secondAfterMinutes = 15,
			cap = 1000,
		}
		it("are none, then one from firstBy, then both from secondBy", function()
			for start, met in
				{ [0] = 0, [59] = 0, [60] = 1, [99] = 1, [100] = 1, [329] = 1, [330] = 2, [9999] = 2 }
			do
				expect(Rarity.metBefore(RULES, Rarity.newStreak(), start)).toBe(met)
			end
		end)
		it("don't change as this session sells on", function()
			local tiers = { { id = "Common", weight = 1, payMultiplier = 1, announce = false } }
			local streak = Rarity.newStreak()
			Rarity.rollWithLuck(tiers, fixed(0), RULES, streak, 20, 0)
			for _, tickets in { 21, 60, 330, 5000 } do
				expect(Rarity.metBefore(RULES, streak, tickets)).toBe(0)
			end
		end)
		it("count the first star for everyone who left at firstBy or later", function()
			-- Whatever sessions they played before: whoever is at ticket 60 has
			-- met one, since each session under it brings the first by then.
			local tiers: { Rarity.Tier } = {
				{ id = "Common", weight = 399, payMultiplier = 1, announce = false },
				{ id = "Legendary", weight = 1, payMultiplier = 15, announce = true },
			}
			local rng = seeded(1030)
			for _ = 1, 300 do
				local streak, stars = Rarity.newStreak(), 0
				for tickets = 0, RULES.firstBy do
					if tickets % 7 == 6 and rng() < 0.4 then
						streak = Rarity.newStreak() -- they left and came back
					end
					if Rarity.rollWithLuck(tiers, rng, RULES, streak, tickets, tickets * 4) ~= "Common" then
						stars += 1
					end
				end
				expect(stars >= 1).toBe(true)
			end
		end)
	end)

	describe("describeLuck (the /luck dev command)", function()
		local RULES: Rarity.LuckRules = {
			tier = "Legendary",
			newSaveTickets = 100,
			firstFrom = 30,
			firstBy = 60,
			secondFrom = 270,
			secondBy = 330,
			secondAfterMinutes = 15,
			cap = 1000,
		}
		local MVP: { Rarity.Tier } = {
			{ id = "Common", weight = 995, payMultiplier = 1, announce = false },
			{ id = "Legendary", weight = 5, payMultiplier = 15, announce = true },
		}
		local function has(text: string, part: string): boolean
			return string.find(text, part, 1, true) ~= nil
		end
		it("says what comes next at each stage", function()
			local streak = Rarity.newStreak()
			expect(has(Rarity.describeLuck(RULES, streak, 0, 0), "no guest rolled yet")).toBe(true)
			Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 0, 0)
			expect(has(Rarity.describeLuck(RULES, streak, 0, 0), "first star due at ticket 30")).toBe(true)
			Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 30, 60)
			Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 31, 120)
			local text = Rarity.describeLuck(RULES, streak, 31, 6 * 60)
			expect(has(text, "second star due at ticket 270 or in 10.0 min")).toBe(true)
			Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 270, 7 * 60)
			expect(has(Rarity.describeLuck(RULES, streak, 271, 8 * 60), "early stars done")).toBe(true)
		end)
		it("calls a session that starts late an older save", function()
			local streak = Rarity.newStreak()
			Rarity.rollWithLuck(MVP, fixed(0), RULES, streak, 5000, 0)
			expect(has(Rarity.describeLuck(RULES, streak, 5000, 0), "an older save")).toBe(true)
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
		local RULES: Rarity.LuckRules = {
			tier = "Legendary",
			newSaveTickets = 100,
			firstFrom = 30,
			firstBy = 60,
			secondFrom = 270,
			secondBy = 330,
			secondAfterMinutes = 15,
			cap = 1000,
		}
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

	describe("Config.RarityTiers (D-010, D-045, D-094)", function()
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
		it("turns Rare and Epic on at half of D-045's weights: 1 guest in 18 and 1 in 57 (D-094)", function()
			expect(weightOf("Rare")).toBe(440 / 2)
			expect(weightOf("Epic")).toBe(140 / 2)
			expect(math.abs(total / weightOf("Rare") - 18.2) < 0.1).toBeTruthy()
			expect(math.abs(total / weightOf("Epic") - 57.1) < 0.1).toBeTruthy()
			-- They come out of Common's share, so no star is rarer for it.
			expect(total).toBe(4000)
		end)
		it("pays x2 for a Rare and x5 for an Epic, and announces neither", function()
			expect(Rarity.multiplier(tiers, "Rare")).toBe(2)
			expect(Rarity.multiplier(tiers, "Epic")).toBe(5)
			for _, id in { "Common", "Rare", "Epic" } do
				local tier = Rarity.find(tiers, id) :: Rarity.Tier
				expect(tier.announce).toBe(false)
			end
		end)
		it("has a creature for every tier that comes, and none that is a person", function()
			local source = fs.readFile("src/shared/Creatures/init.luau")
			local block = string.match(source, "local BY_RARITY: { %[string%]: { string } } = (%b{})")
			assert(block, "no BY_RARITY in Creatures/init.luau")
			for _, tier in tiers do
				local list = string.match(block, `{tier.id} = (%b\{\})`) or "{}"
				local species = string.match(list, '"%w+"') ~= nil
				expect(species).toBe(tier.id ~= "Common" and tier.weight > 0)
			end
		end)
		it("pays a guest 1.17 times a Common's price on average: +12% over the stars alone", function()
			-- As tools/economy-sim.luau's rarityAverage, without the luck rules.
			local average, before = 0, 0
			for _, tier in tiers do
				average += tier.weight * tier.payMultiplier / total
				before += tier.weight * (if tier.announce then tier.payMultiplier else 1) / total
			end
			expect(math.abs(average - 1.17225) < 1e-9).toBeTruthy()
			expect(math.abs(average / before - 1.119) < 0.001).toBeTruthy()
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
			expect(luck.firstFrom).toBe(45) -- D-100: not among the first guests
			expect(luck.firstBy).toBe(60)
		end)
		it(
			"gives new saves a second star at tickets 270 to 330 or 15 minutes after the first (D-067)",
			function()
				expect(luck.secondFrom).toBe(270)
				expect(luck.secondBy).toBe(330)
				expect(luck.secondAfterMinutes).toBe(15)
				-- In order: the first one's window ends before its rule does, and
				-- the second one's window starts after it.
				expect(luck.firstBy < luck.newSaveTickets).toBeTruthy()
				expect(luck.newSaveTickets < luck.secondFrom).toBeTruthy()
				expect(luck.secondFrom <= luck.secondBy).toBeTruthy()
			end
		)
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
