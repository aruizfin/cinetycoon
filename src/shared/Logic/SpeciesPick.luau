--!strict
-- Which creature species walks in when a creature guest is rolled (D-081,
-- D-103): a new player's first stars are each a new creature, in a set
-- order, and the one everybody wants, the Pellicano, only visits a cinema
-- that has earned him (Logic/Headliner).
-- Pure: no Roblox APIs and no requires, so it runs in Lune tests.
--
-- The rules, per player and per session (BoxOffice keeps a Memory for each
-- player; nothing is saved, so the save format does not change):
--   1. A species that stays away from this cinema (`away`) never comes.
--   2. A new save meets the species of a rarity in the order they are
--      listed (Creatures.speciesList): Glu Glu Tricheco first, Muah Muah
--      Stellina second, Ciak Ciak Pellicano last. `known` says how many of
--      them, from the first, it met in earlier sessions.
--   3. Past those, a species of that rarity this session has not met yet,
--      at random among them.
--   4. Once all of them have come this session, any of them but the last
--      one: never the same creature twice in a row (two take turns).
-- A species a dev command asks for by name is remembered the same way.

local SpeciesPick = {}

export type Memory = {
	met: { [string]: { [string]: boolean } }, -- rarity -> the species that came this session
	last: { [string]: string }, -- rarity -> the species that came last
}

-- What the caller knows of this save and its cinema.
export type Turn = {
	known: number, -- how many of the list, from the first, came before this session (#list or more: no order)
	away: { [string]: boolean }?, -- the species that don't visit this cinema now (nil: they all do)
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

-- Whether `species` came at `rarity` this session.
function SpeciesPick.hasMet(memory: Memory, rarity: string, species: string): boolean
	local met = memory.met[rarity]
	return met ~= nil and met[species] == true
end

-- The species for a guest of `rarity`, from `list` (in the order a new save
-- meets them), and remembers it; nil when the list is empty (a person, not
-- a creature). `rng` returns a number from 0 up to (not including) 1.
function SpeciesPick.pick(
	memory: Memory,
	rarity: string,
	list: { string },
	turn: Turn,
	rng: () -> number
): string?
	local away = turn.away or {}
	local here: { string } = {} -- those who can come to this cinema
	local unmet: { string } = {} -- of them, those this session has not met
	local nextNew: string? = nil -- the first of those the save has never met
	for index, species in list do
		if away[species] then
			continue
		end
		table.insert(here, species)
		if not SpeciesPick.hasMet(memory, rarity, species) then
			table.insert(unmet, species)
			if nextNew == nil and index > turn.known then
				nextNew = species
			end
		end
	end
	if #here == 0 then
		if #list == 0 then
			return nil
		end
		here = { list[1] } -- a creature all the same: the rarity is rolled already
	end
	local choice: string
	if nextNew ~= nil then
		choice = nextNew
	else
		local candidates = unmet
		if #candidates == 0 then
			local last = memory.last[rarity]
			for _, species in here do
				if species ~= last then
					table.insert(candidates, species)
				end
			end
		end
		if #candidates == 0 then
			candidates = here -- the only one there is, again
		end
		local index = math.clamp(math.floor(rng() * #candidates) + 1, 1, #candidates)
		choice = candidates[index]
	end
	SpeciesPick.remember(memory, rarity, choice)
	return choice
end

return SpeciesPick
