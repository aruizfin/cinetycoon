--!strict
-- Which creature walks in (D-081, D-103, Logic/SpeciesPick): a new save's
-- stars come in their order (Glu Glu Tricheco, Muah Muah Stellina, and the
-- Pellicano last, once the cinema has earned him), then creatures not met
-- this session, never one twice in a row. And, with the real luck rules, on
-- time: the first about minute 8 to 10, the second about minute 23 (D-067,
-- D-100).
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local Rarity = require("../src/shared/Logic/Rarity")
local SpeciesPick = require("../src/shared/Logic/SpeciesPick")

local WALRUS, STELLINA, PELLICANO = "GluGluTricheco", "MuahMuahStellina", "CiakCiakPellicano"
local DIAMOND, GOLDEN = "DiamondStellina", "GoldenPellicano"
local LEGENDARY = { WALRUS, STELLINA, PELLICANO }
local MYTHIC = { DIAMOND, GOLDEN }
local RARE = { "OcchioOcchioTarsio", "BuBuOpossum" }
local EPIC = { "MahMahVolpe", "HopHopScoiattolo" }
local LISTS: { [string]: { string } } = { Rare = RARE, Epic = EPIC, Legendary = LEGENDARY, Mythic = MYTHIC }

-- Before the cinema has its 3 stars (Logic/Headliner).
local AWAY = { [PELLICANO] = true, [GOLDEN] = true }

-- What a save has met before this session, all of it.
local OLD: SpeciesPick.Turn = { known = 3 }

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
			expect(SpeciesPick.pick(SpeciesPick.new(), "Common", {}, OLD, fixed(0.5))).toBeNil()
		end)

		it("picks the only species when there is one, again and again", function()
			local memory = SpeciesPick.new()
			for _ = 1, 3 do
				expect(SpeciesPick.pick(memory, "Legendary", { WALRUS }, OLD, fixed(0.9))).toBe(WALRUS)
			end
		end)

		it("brings a new save its stars in order, whatever the dice say", function()
			for _, roll in { 0, 0.5, 0.99999 } do
				local memory = SpeciesPick.new()
				for _, expected in LEGENDARY do
					expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 0 }, fixed(roll))).toBe(
						expected
					)
				end
			end
		end)

		it("goes on where the last session stopped", function()
			for _, roll in { 0, 0.5, 0.99999 } do
				-- The first star came in an earlier session: Stellina is next.
				local memory = SpeciesPick.new()
				expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 1 }, fixed(roll))).toBe(
					STELLINA
				)
				expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 1 }, fixed(roll))).toBe(
					PELLICANO
				)
				-- Both did: the Pellicano is, where he visits.
				expect(
					SpeciesPick.pick(SpeciesPick.new(), "Legendary", LEGENDARY, { known = 2 }, fixed(roll))
				).toBe(PELLICANO)
			end
		end)

		it("never brings a species that stays away, and the rest take turns", function()
			local rng = seeded(103)
			for known = 0, 3 do
				local memory = SpeciesPick.new()
				local last: string? = nil
				for _ = 1, 200 do
					local turn = { known = known, away = AWAY }
					local species = SpeciesPick.pick(memory, "Legendary", LEGENDARY, turn, rng)
					expect(species == WALRUS or species == STELLINA).toBe(true)
					expect(species ~= last).toBe(true)
					last = species
					expect(SpeciesPick.pick(memory, "Mythic", MYTHIC, turn, rng)).toBe(DIAMOND)
				end
			end
		end)

		it("lets one that stayed away come as soon as it may, before the others again", function()
			local rng = seeded(7)
			local memory = SpeciesPick.new()
			for _ = 1, 5 do
				SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 0, away = AWAY }, rng)
			end
			expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 0 }, rng)).toBe(PELLICANO)
			expect(SpeciesPick.hasMet(memory, "Legendary", PELLICANO)).toBe(true)
			expect(SpeciesPick.hasMet(memory, "Mythic", GOLDEN)).toBe(false)
		end)

		it("still brings a creature when every species of the rarity stays away", function()
			-- The rarity is rolled already: a star with no creature would be a
			-- person under a LEGENDARY label.
			local turn = { known = 0, away = { [WALRUS] = true } }
			local memory = SpeciesPick.new()
			expect(SpeciesPick.pick(memory, "Legendary", { WALRUS }, turn, fixed(0.5))).toBe(WALRUS)
			expect(SpeciesPick.pick(memory, "Legendary", { WALRUS }, turn, fixed(0.5))).toBe(WALRUS)
		end)

		it("gives an older save's first star of the session to any of them, at random", function()
			local seen: { [string]: boolean } = {}
			for _, roll in { 0, 0.5, 0.99999 } do
				local memory = SpeciesPick.new()
				local came: { [string]: boolean } = {}
				for turn = 1, 3 do
					local species = SpeciesPick.pick(memory, "Legendary", LEGENDARY, OLD, fixed(roll))
					assert(species, "no pick")
					expect(came[species]).toBeNil() -- all three before any repeat
					came[species] = true
					if turn == 1 then
						seen[species] = true
					end
				end
			end
			for _, species in LEGENDARY do
				expect(seen[species]).toBe(true)
			end
		end)

		it("never brings one twice in a row, and shares the visits about evenly", function()
			local rng = seeded(90)
			local memory = SpeciesPick.new()
			local count: { [string]: number } = {}
			local last: string? = nil
			for _ = 1, 3000 do
				local species = SpeciesPick.pick(memory, "Legendary", LEGENDARY, OLD, rng)
				assert(species, "no pick")
				expect(species ~= last).toBe(true)
				count[species] = (count[species] or 0) + 1
				last = species
			end
			for _, species in LEGENDARY do
				if count[species] < 850 or count[species] > 1150 then
					error(`{species} came {count[species]} times in 3,000`)
				end
			end
		end)

		it("keeps each rarity's creatures apart", function()
			local memory = SpeciesPick.new()
			SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 0 }, fixed(0))
			-- Meeting the walrus says nothing about the Mythics.
			expect(SpeciesPick.pick(memory, "Mythic", MYTHIC, OLD, fixed(0))).toBe(DIAMOND)
			expect(SpeciesPick.pick(memory, "Mythic", MYTHIC, OLD, fixed(0))).toBe(GOLDEN)
		end)

		it("remembers a creature a dev command asked for", function()
			local memory = SpeciesPick.new()
			SpeciesPick.remember(memory, "Legendary", WALRUS)
			expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, { known = 0 }, fixed(0.99999))).toBe(
				STELLINA
			)
			expect(memory.last.Legendary).toBe(STELLINA)
		end)

		it("never picks outside the list, even with a die that rolls 1", function()
			local memory = SpeciesPick.new()
			expect(SpeciesPick.pick(memory, "Legendary", LEGENDARY, OLD, fixed(1))).toBe(PELLICANO)
		end)
	end)

	describe("the creatures' lists in the game (D-103)", function()
		it("are in the order a new save meets them, the Pellicano last", function()
			local source = fs.readFile("src/shared/Creatures/init.luau")
			local block = string.match(source, "local BY_RARITY: { %[string%]: { string } } = (%b{})")
			assert(block, "no BY_RARITY in Creatures/init.luau")
			for rarity, list in LISTS do
				local names = string.match(block, `{rarity} = (%b\{\})`)
				assert(names, `no {rarity}`)
				local ids: { string } = {}
				for id in string.gmatch(names, '"(%w+)"') do
					table.insert(ids, id)
				end
				expect(ids).toEqual(list)
			end
		end)
	end)

	-- One session of a cinema: each guest is rolled as BoxOffice does it
	-- (rollRarity, then pickSpecies), a guest every `every` seconds, each one
	-- a ticket. The stars that came, "tickets:species".
	type Session = { start: number, guests: number, every: number, away: { [string]: boolean }? }
	local tiers, luck = configTiers(), configLuck()
	local function session(seed: number, plan: Session): { { tickets: number, species: string } }
		local rng = seeded(seed)
		local streak = Rarity.newStreak()
		local memory = SpeciesPick.new()
		local stars = {}
		for guest = 0, plan.guests - 1 do
			local tickets = plan.start + guest
			local rarity = Rarity.rollWithLuck(tiers, rng, luck, streak, tickets, guest * plan.every)
			local tier = Rarity.find(tiers, rarity)
			local list = LISTS[rarity]
			if list and tier then
				local known = if tier.announce then Rarity.metBefore(luck, streak, tickets) else #list
				local turn = { known = known, away = plan.away }
				local species = SpeciesPick.pick(memory, rarity, list, turn, rng)
				if tier.announce then
					table.insert(stars, { tickets = tickets, species = species :: string })
				end
			end
		end
		return stars
	end

	describe("a new save's first stars, with the real luck rules (D-039, D-067, D-103)", function()
		it("meets the walrus by ticket 60 and Stellina by ticket 330", function()
			local inOrder = 0
			for seed = 1, 300 do
				local stars = session(seed, { start = 0, guests = 400, every = 4, away = AWAY })
				expect(#stars >= 2).toBe(true)
				expect(stars[1].tickets <= luck.firstBy).toBe(true)
				expect(stars[2].tickets <= luck.secondBy).toBe(true)
				-- In diamonds if a 1 in 4,000 Mythic beats the forced one.
				expect(stars[1].species == WALRUS or stars[1].species == DIAMOND).toBe(true)
				if stars[1].species == WALRUS and stars[2].species == STELLINA then
					inOrder += 1
				end
			end
			-- The rest: a Mythic came among the first two.
			expect(inOrder >= 270).toBe(true)
		end)

		it("never meets the Pellicano or his gold look before the cinema earns him", function()
			for seed = 1, 60 do
				for _, star in session(seed, { start = 0, guests = 2500, every = 4, away = AWAY }) do
					expect(star.species ~= PELLICANO and star.species ~= GOLDEN).toBe(true)
				end
			end
		end)

		it("meets Stellina first when it comes back after its first star", function()
			-- Also in the session that starts so early (ticket 60 to 99) that
			-- the first-star rule brings one at once.
			for _, start in { 60, 80, 99, 100, 150 } do
				for seed = 1, 40 do
					local stars = session(seed, { start = start, guests = 300, every = 4, away = AWAY })
					expect(#stars >= 1).toBe(true)
					expect(stars[1].species == STELLINA or stars[1].species == DIAMOND).toBe(true)
				end
			end
		end)

		it("meets either of the two at random later on, while he stays away", function()
			local firsts: { [string]: number } = {}
			for seed = 1, 200 do
				local stars = session(seed, { start = 2000, guests = 1100, every = 4, away = AWAY })
				firsts[stars[1].species] = (firsts[stars[1].species] or 0) + 1
			end
			expect((firsts[WALRUS] or 0) > 50).toBe(true)
			expect((firsts[STELLINA] or 0) > 50).toBe(true)
		end)
	end)

	describe("the Legendary chance (D-010, D-090)", function()
		it("is shared: who may come changes no guest's rarity", function()
			-- The rarity of each guest in turn, as BoxOffice rolls them.
			local function when(seed: number, away: { [string]: boolean }?): string
				local parts: { string } = {}
				for _, star in session(seed, { start = 0, guests = 2500, every = 4, away = away }) do
					table.insert(parts, tostring(star.tickets))
				end
				return table.concat(parts, " ")
			end
			local same = 0
			for seed = 1, 20 do
				-- A random pick takes a die of its own (between two or three), so
				-- the guests after one can differ: the first two stars can't.
				local two = string.match(when(seed, AWAY), "^%d+ %d+")
				local three = string.match(when(seed, nil), "^%d+ %d+")
				expect(two ~= nil and two == three).toBe(true)
				same += 1
			end
			expect(same).toBe(20)
		end)
	end)

	describe("the Rares and the Epics (D-094, D-096)", function()
		it("brings the two of a rarity in turns, and a new session starts with either", function()
			local rng = seeded(94)
			local memory = SpeciesPick.new()
			for rarity, list in { Rare = RARE, Epic = EPIC } do
				local last: string? = nil
				local first: { [string]: boolean } = {}
				for _ = 1, 200 do
					local turn = { known = #list, away = AWAY }
					local species = SpeciesPick.pick(memory, rarity, list, turn, rng)
					expect(species ~= nil and species ~= last).toBe(true)
					last = species
					first[SpeciesPick.pick(SpeciesPick.new(), rarity, list, turn, rng) or ""] = true
				end
				expect(first[list[1]] and first[list[2]]).toBe(true)
			end
		end)

		it("shares the fox's chance with the squirrel: an Epic comes as often as before (D-096)", function()
			-- The rarity is rolled first, from the weights alone; the pick only
			-- names the creature. So half of the Epics are the fox, and half
			-- the squirrel, of about 1 guest in 57.
			local rolls, picks = seeded(96), seeded(960)
			local memory = SpeciesPick.new()
			local count: { [string]: number } = {}
			local guests = 200000
			for _ = 1, guests do
				if Rarity.roll(tiers, rolls) == "Epic" then
					local species = SpeciesPick.pick(memory, "Epic", EPIC, { known = #EPIC }, picks)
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
	end)
end
