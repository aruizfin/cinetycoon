--!strict
-- Which creature walks in (D-081, Logic/SpeciesPick): a save's first star is
-- the headliner, then creatures not met this session, never one twice in a
-- row. And, with the real luck rules, a new save's second star (about
-- minute 20, D-067) is Muah Muah Stellina, not the Pellicano again.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local Rarity = require("../src/shared/Logic/Rarity")
local SpeciesPick = require("../src/shared/Logic/SpeciesPick")

local LEGENDARY = { "CiakCiakPellicano", "MuahMuahStellina" }
local MYTHIC = { "GoldenPellicano", "DiamondStellina" }

local function fixed(value: number): () -> number
	return function()
		return value
	end
end

-- Small deterministic generator (as in tests/Rarity.spec.luau), so nothing flakes.
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

-- Config uses Roblox types (Color3), so read its numbers from its text (as
-- tests/Rarity.spec.luau does).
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
	local line = string.match(source, "LegendaryLuck = ({%s*tier = [^}]*})")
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

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("SpeciesPick", function()
		it("picks nothing for a rarity with no creatures (people)", function()
			expect(SpeciesPick.pick(SpeciesPick.new(), "Common", {}, false, fixed(0.5))).toBeNil()
		end)

		it("picks the only species when there is one", function()
			local memory = SpeciesPick.new()
			for _ = 1, 3 do
				expect(SpeciesPick.pick(memory, "Legendary", { "CiakCiakPellicano" }, false, fixed(0.9))).toBe(
					"CiakCiakPellicano"
				)
			end
		end)

		it("makes a save's very first star the headliner, whatever the dice say", function()
			for _, roll in { 0, 0.5, 0.99999 } do
				local memory = SpeciesPick.new()
				expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, true, fixed(roll))).toBe(
					"CiakCiakPellicano"
				)
			end
		end)

		it("then brings a creature this session hasn't met: the second star is Stellina", function()
			for _, roll in { 0, 0.5, 0.99999 } do
				local memory = SpeciesPick.new()
				SpeciesPick.pick(memory, "Legendary", LEGENDARY, true, fixed(roll))
				expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, fixed(roll))).toBe(
					"MuahMuahStellina"
				)
			end
		end)

		it("never brings the same creature twice in a row once both have come", function()
			local rng = seeded(81)
			local memory = SpeciesPick.new()
			local last = SpeciesPick.pick(memory, "Legendary", LEGENDARY, true, rng)
			for _ = 1, 50 do
				local next = SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, rng)
				expect(next ~= last).toBe(true)
				last = next
			end
		end)

		it("gives a returning player's first star of the session to either, at random", function()
			local seen: { [string]: boolean } = {}
			for _, roll in { 0, 0.99999 } do
				local memory = SpeciesPick.new()
				local first = SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, fixed(roll))
				assert(first, "no pick")
				seen[first] = true
				-- ...and the other one next.
				local second = SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, fixed(roll))
				expect(second ~= first).toBe(true)
			end
			expect(seen.CiakCiakPellicano).toBe(true)
			expect(seen.MuahMuahStellina).toBe(true)
		end)

		it("keeps each rarity's creatures apart", function()
			local memory = SpeciesPick.new()
			SpeciesPick.pick(memory, "Legendary", LEGENDARY, true, fixed(0))
			-- Meeting the Pellicano says nothing about the Mythics.
			expect(SpeciesPick.pick(memory, "Mythic", MYTHIC, false, fixed(0))).toBe("GoldenPellicano")
			expect(SpeciesPick.pick(memory, "Mythic", MYTHIC, false, fixed(0))).toBe("DiamondStellina")
		end)

		it("remembers a creature a dev command asked for", function()
			local memory = SpeciesPick.new()
			SpeciesPick.remember(memory, "Legendary", "MuahMuahStellina")
			expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, fixed(0.99999))).toBe(
				"CiakCiakPellicano"
			)
			expect(memory.last.Legendary).toBe("CiakCiakPellicano")
		end)

		it("never picks outside the list, even with a die that rolls 1", function()
			local memory = SpeciesPick.new()
			expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, false, fixed(1))).toBe("MuahMuahStellina")
		end)
	end)

	describe("a new save's first two stars, with the real luck rules (D-039, D-067)", function()
		-- BoxOffice: after each roll, a star picks its species; it is the
		-- save's first when the save has now met exactly one (Rarity.starsMet).
		local tiers = configTiers()
		local luck = configLuck()

		local function firstStars(seed: number, startTickets: number): { string }
			local rng = seeded(seed)
			local streak = Rarity.newStreak()
			local memory = SpeciesPick.new()
			local stars: { string } = {}
			local tickets = startTickets
			local clock = 0
			while #stars < 2 and tickets < startTickets + 5000 do
				local rarity = Rarity.rollWithLuck(tiers, rng, luck, streak, tickets, clock)
				if rarity == "Legendary" or rarity == "Mythic" then
					local list = if rarity == "Mythic" then MYTHIC else LEGENDARY
					local first = Rarity.starsMet(luck, streak) == 1
					local species = SpeciesPick.pick(memory, rarity, list, first, rng)
					table.insert(stars, species :: string)
				end
				tickets += 1
				clock += 4 -- about a guest every 4 seconds
			end
			return stars
		end

		it("meets the Pellicano first and, almost always, Stellina second", function()
			local stellinas = 0
			for seed = 1, 300 do
				local stars = firstStars(seed, 0)
				expect(#stars).toBe(2)
				-- The headliner first; in gold if a 1 in 4,000 Mythic beats the forced one.
				expect(stars[1] == "CiakCiakPellicano" or stars[1] == "GoldenPellicano").toBe(true)
				if stars[1] == "CiakCiakPellicano" then
					expect(stars[2] ~= "CiakCiakPellicano").toBe(true) -- never the same star twice
				end
				if stars[2] == "MuahMuahStellina" then
					stellinas += 1
				end
			end
			-- The rest: a Mythic second star (gold or diamond), each rarity keeps its own memory.
			expect(stellinas >= 270).toBe(true)
		end)

		it("lets a player who comes back later meet either first", function()
			local firsts: { [string]: number } = {}
			for seed = 1, 200 do
				local stars = firstStars(seed, 2000)
				firsts[stars[1]] = (firsts[stars[1]] or 0) + 1
				expect(stars[2] ~= stars[1]).toBe(true)
			end
			expect((firsts.CiakCiakPellicano or 0) > 50).toBe(true)
			expect((firsts.MuahMuahStellina or 0) > 50).toBe(true)
		end)
	end)

	describe("three Legendaries: the Pellicano, Stellina and the walrus (D-090)", function()
		local THREE = { "CiakCiakPellicano", "MuahMuahStellina", "GluGluTricheco" }

		it(
			"still opens a new save with the Pellicano, then brings both new ones before any repeat",
			function()
				local seconds: { [string]: boolean } = {}
				for seed = 1, 100 do
					local rng = seeded(seed)
					local memory = SpeciesPick.new()
					local first = SpeciesPick.pick(memory, "Legendary", THREE, true, rng)
					local second = SpeciesPick.pick(memory, "Legendary", THREE, false, rng)
					local third = SpeciesPick.pick(memory, "Legendary", THREE, false, rng)
					assert(first and second and third, "no pick")
					expect(first).toBe("CiakCiakPellicano")
					expect(second ~= first and third ~= first and third ~= second).toBe(true)
					seconds[second] = true
				end
				-- The second star (about minute 20) is one of the two, at random.
				expect(seconds.MuahMuahStellina).toBe(true)
				expect(seconds.GluGluTricheco).toBe(true)
			end
		)

		it("never brings one twice in a row, and shares the visits about evenly", function()
			local rng = seeded(90)
			local memory = SpeciesPick.new()
			local count: { [string]: number } = {}
			local last: string? = nil
			for _ = 1, 3000 do
				local species = SpeciesPick.pick(memory, "Legendary", THREE, false, rng)
				assert(species, "no pick")
				expect(species ~= last).toBe(true)
				count[species] = (count[species] or 0) + 1
				last = species
			end
			for _, species in THREE do
				if count[species] < 850 or count[species] > 1150 then
					error(`{species} came {count[species]} times in 3,000`)
				end
			end
		end)

		it("shares the Legendary chance: with the same dice, the same guests are stars", function()
			local tiers = configTiers()
			local luck = configLuck()
			-- The rarity of each guest in turn, as BoxOffice rolls them.
			local function rarities(seed: number, legendaries: { string }): string
				local rng = seeded(seed)
				local streak = Rarity.newStreak()
				local memory = SpeciesPick.new()
				local list: { string } = {}
				for tickets = 0, 2500 do
					local rarity = Rarity.rollWithLuck(tiers, rng, luck, streak, tickets, tickets * 4)
					if rarity == "Legendary" or rarity == "Mythic" then
						local species = if rarity == "Mythic" then MYTHIC else legendaries
						local first = Rarity.starsMet(luck, streak) == 1
						SpeciesPick.pick(memory, rarity, species, first, rng)
						table.insert(list, `{tickets}:{rarity}`)
					end
				end
				return table.concat(list, " ")
			end
			for seed = 1, 20 do
				local two, three = rarities(seed, LEGENDARY), rarities(seed, THREE)
				expect(#two > 0).toBe(true)
				expect(three).toBe(two)
			end
		end)
	end)

	describe("the Rares and the Epics (D-094, D-096)", function()
		local RARE = { "OcchioOcchioTarsio", "BuBuOpossum" }
		local EPIC = { "MahMahVolpe", "HopHopScoiattolo" }

		it("brings the two of a rarity in turns, and a new session starts with either", function()
			local rng = seeded(94)
			local memory = SpeciesPick.new()
			for rarity, list in { Rare = RARE, Epic = EPIC } do
				local last: string? = nil
				local first: { [string]: boolean } = {}
				for _ = 1, 200 do
					local species = SpeciesPick.pick(memory, rarity, list, false, rng)
					expect(species ~= nil and species ~= last).toBe(true)
					last = species
					first[SpeciesPick.pick(SpeciesPick.new(), rarity, list, false, rng) or ""] = true
				end
				expect(first[list[1]] and first[list[2]]).toBe(true)
			end
		end)

		it("shares the fox's chance with the squirrel: an Epic comes as often as before (D-096)", function()
			-- The rarity is rolled first, from the weights alone; the pick only
			-- names the creature. So half of the Epics are the fox, and half
			-- the squirrel, of about 1 guest in 57.
			local tiers = configTiers()
			local rolls, picks = seeded(96), seeded(960)
			local memory = SpeciesPick.new()
			local count: { [string]: number } = {}
			local guests = 200000
			for _ = 1, guests do
				if Rarity.roll(tiers, rolls) == "Epic" then
					local species = SpeciesPick.pick(memory, "Epic", EPIC, false, picks)
					assert(species)
					count[species] = (count[species] or 0) + 1
				end
			end
			local fox, squirrel = count.MahMahVolpe, count.HopHopScoiattolo
			expect(math.abs(fox - squirrel) <= 1).toBe(true)
			local oneIn = guests / (fox + squirrel)
			if oneIn < 54 or oneIn > 60 then
				error(`an Epic is 1 guest in {oneIn}`)
			end
		end)

		it("still opens a new save's stars with the Pellicano, on time, whatever came before it", function()
			local tiers, luck = configTiers(), configLuck()
			for seed = 1, 200 do
				local rng = seeded(seed)
				local streak = Rarity.newStreak()
				local memory = SpeciesPick.new()
				local star: string? = nil
				for tickets = 0, luck.firstBy do
					local rarity = Rarity.rollWithLuck(tiers, rng, luck, streak, tickets, tickets * 6)
					local tier = Rarity.find(tiers, rarity)
					assert(tier)
					local list = if rarity == "Rare"
						then RARE
						elseif rarity == "Epic" then EPIC
						elseif rarity == "Legendary" then LEGENDARY
						elseif rarity == "Mythic" then MYTHIC
						else {}
					-- As BoxOffice's pickSpecies.
					local first = tier.announce and Rarity.starsMet(luck, streak) == 1
					local species = SpeciesPick.pick(memory, rarity, list, first, rng)
					if tier.announce then
						star = species
						break
					end
				end
				expect(star == "CiakCiakPellicano" or star == "GoldenPellicano").toBe(true)
			end
		end)
	end)
end
