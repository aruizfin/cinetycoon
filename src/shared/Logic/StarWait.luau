--!strict
-- A star guest waits until somebody can see it (D-103;
-- docs/creatures/STAR-GUESTS.md). In the playtest of 2026-12-27 the walrus
-- walked in while its owner was placing walls: the best moment of those
-- minutes, behind the building grid. Now every star waits outside while its
-- owner can't see the street, and walks in as they close build mode.
-- Pure: no Roblox APIs and no requires. The server keeps a State for each
-- player (Systems/StarWait), nothing of it is saved, and
-- tests/StarWait.spec.luau checks the rules:
--
--   1. A star comes in once its owner has been able to see the street for
--      `settleSeconds`: out of build mode, with the guide done. Until their
--      screen has said so they can't: it is still loading.
--   2. Every big banner has `bannerSeconds` to itself. A star's is one, and
--      so is a cinema star's (D-082), which waits for build mode to close
--      too: most are earned there.
--   3. No star waits longer than `maxSeconds`: who builds for an hour meets
--      as many as anybody. Only a patient one does, the headliner on his
--      first visit (Logic/Headliner), and he too gives up on a screen that
--      never says a word.
--   4. They come one at a time, the one that waits longest first.

local StarWait = {}

-- Same shape as Config.StarWait.
export type Rules = {
	settleSeconds: number,
	bannerSeconds: number,
	maxSeconds: number,
}

export type Star = {
	rarity: string, -- a RarityTier id
	species: string?, -- who it is (a Creatures species id); nil: picked as it comes in
	patient: boolean?, -- waits as long as it takes
}

type Waiting = {
	star: Star,
	since: number,
}

export type State = {
	waiting: { Waiting }, -- who waits outside, the longest first
	heard: boolean, -- the owner's screen has said whether they can see the street
	freeAt: number?, -- since when they can (nil: they can't)
	bannerAt: number?, -- when the last big banner went up
	bannerOwed: boolean, -- a cinema star's banner goes up as soon as they can see it
}

function StarWait.new(): State
	return { waiting = {}, heard = false, freeAt = nil, bannerAt = nil, bannerOwed = false }
end

-- The owner's screen says they can see the street now, or that they can't.
-- `now` is any clock in seconds.
function StarWait.setFree(state: State, free: boolean, now: number)
	state.heard = true
	if not free then
		state.freeAt = nil
	elseif state.freeAt == nil then
		state.freeAt = now
		if state.bannerOwed then
			state.bannerOwed = false
			state.bannerAt = now
		end
	end
end

-- The cinema earned a star: its banner goes up, at once or as the owner
-- closes build mode.
function StarWait.banner(state: State, now: number)
	if state.freeAt ~= nil then
		state.bannerAt = now
	else
		state.bannerOwed = true
	end
end

-- A star is at the door.
function StarWait.add(state: State, star: Star, now: number)
	table.insert(state.waiting, { star = star, since = now })
end

-- The star that comes in now, if it is time for one: it waits no more.
function StarWait.next(state: State, rules: Rules, now: number): Star?
	local freeAt, bannerAt = state.freeAt, state.bannerAt
	if bannerAt ~= nil and now - bannerAt < rules.bannerSeconds then
		return nil
	end
	local seen = freeAt ~= nil and now - freeAt >= rules.settleSeconds
	for index, each in state.waiting do
		local late = now - each.since >= rules.maxSeconds and not (each.star.patient and state.heard)
		if seen or late then
			table.remove(state.waiting, index)
			state.bannerAt = now
			return each.star
		end
	end
	return nil
end

-- The rarity of the star that waits longest, for the notice in build mode;
-- nil when none does. A patient one has words of its own.
function StarWait.outside(state: State): string?
	for _, each in state.waiting do
		if not each.star.patient then
			return each.star.rarity
		end
	end
	return nil
end

-- Nobody waits any more (/luck new, /resetdata).
function StarWait.clear(state: State)
	table.clear(state.waiting)
end

-- The notice in build mode while a star of this rarity waits.
function StarWait.notice(rarity: string): string
	return `{string.upper(rarity)} guest outside! Press DONE to let them in.`
end

return StarWait
