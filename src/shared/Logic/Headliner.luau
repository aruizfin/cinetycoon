--!strict
-- The headliner (D-103, PROPOSED; docs/creatures/STAR-GUESTS.md): the star
-- guest everybody wants, Ciak Ciak Pellicano, whose statue stands on the
-- plaza. In the playtest of 2026-12-27 he walked in as the first star of a
-- new cinema, a gift nobody had asked for. Now he only visits a cinema that
-- has earned him: `stars` cinema stars (D-082), so a pretty cinema has a
-- guest to show for it.
-- Pure: no Roblox APIs and no requires. The server keeps a State for each
-- player (Systems/Headliner), nothing of it is saved, and
-- tests/Headliner.spec.luau checks the rules:
--
--   1. He stays away until the cinema has `stars` stars, or its owner did
--      the NEXT GOAL that asks for them (`goal`, which the save keeps). Then
--      he keeps visiting, whatever is sold or rebuilt: for the rest of the
--      session, and for good once the goal is done.
--   2. The moment it earns them he is on his way: his first visit starts
--      `settleSeconds` after the owner is free to see it. Most stars are
--      earned in build mode, so he waits outside until they close it. An
--      owner whose screen says nothing gets him `silentSeconds` after the
--      star.
--   3. That visit is one more star, on top of the luck rules' (Logic/Rarity).
--      After it he shares the Legendary chance with the others
--      (Logic/SpeciesPick).
--   4. A cinema that has the stars as its owner joins owes no visit: who
--      joins again can't call him. Until the goal is done he is only the
--      next star in the order (SpeciesPick rule 2).
--   5. His gold look, a Mythic, never comes before him.

local Headliner = {}

-- Same shape as Config.Headliner.
export type Rules = {
	species: string, -- who he is (a Creatures species id)
	gold: string, -- his Mythic look
	tier: string, -- the rarity he comes at
	stars: number, -- the cinema stars he wants
	goal: string, -- the goal that asks for as many (a Logic/GoalChain id)
	settleSeconds: number,
	silentSeconds: number,
}

export type State = {
	counted: boolean, -- the cinema's stars were counted since its owner joined
	open: boolean, -- the cinema has earned him
	earnedAt: number?, -- since when his first visit is owed (nil: it isn't)
	heard: boolean, -- the owner's screen said since then whether they are free to see it
	freeAt: number?, -- since when they are (nil: they are not)
	came: boolean, -- he came this session
}

-- For the screen: he wants more stars, he is on his way, he visits.
export type Status = "away" | "coming" | "visits"

function Headliner.new(): State
	return { counted = false, open = false, earnedAt = nil, heard = false, freeAt = nil, came = false }
end

-- The cinema has `stars` stars now, and its owner has done the goal or not.
-- True the moment it earns him. `now` is any clock in seconds.
function Headliner.count(state: State, rules: Rules, stars: number, goalDone: boolean, now: number): boolean
	local first = not state.counted
	state.counted = true
	if state.open or not (goalDone or stars >= rules.stars) then
		return false
	end
	state.open = true
	if first then
		return false -- it had them already as its owner joined
	end
	state.earnedAt = now
	state.heard = false
	state.freeAt = nil
	return true
end

-- The owner's screen says they can see the street now (out of build mode),
-- or that they can't. It only counts while his visit is owed.
function Headliner.setFree(state: State, free: boolean, now: number)
	if state.earnedAt == nil then
		return
	end
	state.heard = true
	if not free then
		state.freeAt = nil
	elseif state.freeAt == nil then
		state.freeAt = now
	end
end

-- Whether the next guest is him: his first visit is owed and it is time.
function Headliner.due(state: State, rules: Rules, now: number): boolean
	local earnedAt, freeAt = state.earnedAt, state.freeAt
	if earnedAt == nil then
		return false
	elseif freeAt ~= nil then
		return now - freeAt >= rules.settleSeconds
	end
	return not state.heard and now - earnedAt >= rules.silentSeconds
end

-- He is walking in.
function Headliner.arrived(state: State)
	state.came = true
	state.earnedAt = nil
	state.freeAt = nil
end

function Headliner.status(state: State): Status
	if not state.open then
		return "away"
	end
	return if state.earnedAt ~= nil then "coming" else "visits"
end

-- The species that don't come when the luck rules bring a star
-- (SpeciesPick's `away`): him before the cinema has earned him and while his
-- own visit is on its way, his gold look until he has come himself.
function Headliner.away(state: State, rules: Rules, goalDone: boolean): { [string]: boolean }
	return {
		[rules.species] = Headliner.status(state) ~= "visits",
		[rules.gold] = not (state.came or (goalDone and state.earnedAt == nil)),
	}
end

return Headliner
