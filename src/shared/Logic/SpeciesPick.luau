--!strict
-- Which creature species walks in when a creature guest is rolled (D-081):
-- with two Legendaries, a new player's second star (about minute 20, D-067)
-- must be a new creature, not the Pellicano again.
-- Pure: no Roblox APIs and no requires, so it runs in Lune tests.
--
-- The rules, per player and per session (BoxOffice keeps a Memory for each
-- player; nothing is saved, so the save format does not change):
--   1. A save's very first star is its tier's headliner, the first species
--      listed (Creatures.speciesList): Ciak Ciak Pellicano, the face of the
--      game's icon, thumbnails and plaza statue.
--   2. Otherwise a species of that rarity this session has not met yet, at
--      random among them.
--   3. Once all of them have come this session, any of them but the last
--      one: never the same creature twice in a row (two take turns).
-- A species a dev command asks for by name is remembered the same way.

local SpeciesPick = {}

export type Memory = {
	met: { [string]: { [string]: boolean } }, -- rarity -> the species that came this session
	last: { [string]: string }, -- rarity -> the species that came last
}

function SpeciesPick.new(): Memory
	return { met = {}, last = {} }
end

-- Notes that `species` came at `rarity`.
function SpeciesPick.remember(memory: Memory, rarity: string, species: string)
	local met = memory.met[rarity]
	if met == nil then
		met = {}
		memory.met[rarity] = met
	end
	met[species] = true
	memory.last[rarity] = species
end

-- The species for a guest of `rarity`, from `list` (headliner first), and
-- remembers it; nil when the list is empty (a person, not a creature).
-- `firstStar` is true for the save's very first star (rule 1). `rng`
-- returns a number from 0 up to (not including) 1.
function SpeciesPick.pick(
	memory: Memory,
	rarity: string,
	list: { string },
	firstStar: boolean,
	rng: () -> number
): string?
	if #list == 0 then
		return nil
	end
	local choice = list[1]
	if not firstStar and #list > 1 then
		local met = memory.met[rarity] or {}
		local candidates: { string } = {}
		for _, species in list do
			if not met[species] then
				table.insert(candidates, species)
			end
		end
		if #candidates == 0 then
			local last = memory.last[rarity]
			for _, species in list do
				if species ~= last then
					table.insert(candidates, species)
				end
			end
		end
		local index = math.clamp(math.floor(rng() * #candidates) + 1, 1, #candidates)
		choice = candidates[index]
	end
	SpeciesPick.remember(memory, rarity, choice)
	return choice
end

return SpeciesPick
