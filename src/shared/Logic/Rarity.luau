--!strict
-- Pure rarity roll for guests (Decision D-010). No Roblox APIs, no requires:
-- runs in Studio and in CI tests. The SERVER rolls; the client never does.

local Rarity = {}

export type Tier = {
	id: string,
	weight: number,
	payMultiplier: number,
	announce: boolean,
}

-- Picks a tier id at random, in proportion to the weights.
-- `rng` returns a number in [0, 1), like math.random(). Tests pass a fixed one.
-- Tiers with weight 0 are never picked.
function Rarity.roll(tiers: { Tier }, rng: () -> number): string
	local total = 0
	for _, tier in tiers do
		if tier.weight > 0 then
			total += tier.weight
		end
	end
	assert(total > 0, "at least one rarity tier needs a weight above 0")

	local pick = rng() * total
	local lastEnabled: string? = nil
	for _, tier in tiers do
		if tier.weight > 0 then
			lastEnabled = tier.id
			if pick < tier.weight then
				return tier.id
			end
			pick -= tier.weight
		end
	end
	-- Only reachable through floating-point rounding when rng() is just under 1.
	return lastEnabled :: string
end

-- The same tiers with the ones that can't come yet (`comes` says no)
-- switched off: a new cinema meets its first creatures one kind at a time
-- (D-100, Logic/Crowd). The very list it was given when every tier comes, and
-- when none does (a roll needs one).
function Rarity.among(tiers: { Tier }, comes: (id: string) -> boolean): { Tier }
	local open: { Tier } = {}
	local all, none = true, true
	for index, tier in tiers do
		if tier.weight > 0 and not comes(tier.id) then
			local off = table.clone(tier)
			off.weight = 0
			open[index] = off
			all = false
		else
			open[index] = tier
			none = none and tier.weight <= 0
		end
	end
	return if all or none then tiers else open
end

function Rarity.find(tiers: { Tier }, id: string): Tier?
	for _, tier in tiers do
		if tier.id == id then
			return tier
		end
	end
	return nil
end

-- Where a tier sits in the list (1 = the most common), or nil if unknown.
-- Config lists the tiers from the most common to the rarest.
function Rarity.rank(tiers: { Tier }, id: string): number?
	for index, tier in tiers do
		if tier.id == id then
			return index
		end
	end
	return nil
end

-- True when `id` is the tier `floorId` or a rarer one (later in the list),
-- e.g. a Mythic is at least a Legendary. Unknown ids are never at least anything.
function Rarity.atLeast(tiers: { Tier }, id: string, floorId: string): boolean
	local rank = Rarity.rank(tiers, id)
	local floor = Rarity.rank(tiers, floorId)
	return rank ~= nil and floor ~= nil and rank >= floor
end

-- Luck rules for one tier (the Legendary), so every new player meets one
-- early and a second about a quarter of an hour later, and nobody waits
-- forever. A rarer tier (a Mythic) counts as meeting one. The state is per
-- session (the server keeps a Streak per player), so the save format does
-- not change.
export type LuckRules = {
	tier: string, -- the tier these rules can force, e.g. "Legendary"; it or a rarer one resets the streak
	newSaveTickets: number, -- the first-one rule only applies below this many tickets sold
	firstFrom: number, -- the first one comes at a random ticketsSold from here...
	firstBy: number, -- ...to here (keep it below newSaveTickets)
	-- D-067: a second one, so a new player's first half hour is not one star
	-- and then nothing, and none by luck before it (D-100). It comes at a
	-- random ticketsSold from here...
	secondFrom: number,
	secondBy: number, -- ...to here (keep it above newSaveTickets): a session that starts at or past it gets none
	secondAfterMinutes: number, -- ...or this long after the first one, if that comes sooner
	cap: number, -- never more guests than this in a row without one
}

export type Streak = {
	since: number, -- guests rolled since the last one, or a rarer tier (or since the session began)
	seen: number, -- how many came this session, rarer tiers included
	firstAt: number?, -- the ticketsSold at which the first one is forced, once rolled
	startTickets: number?, -- D-067: the ticketsSold at the session's first guest
	secondAt: number?, -- D-067: the ticketsSold at which the second one is forced, once rolled
	lastAt: number?, -- D-067: the clock (`now`) at the last one, or at the session's first guest
}

function Rarity.newStreak(): Streak
	return { since = 0, seen = 0, firstAt = nil, startTickets = nil, secondAt = nil, lastAt = nil }
end

-- How many of the early stars this save met before this session, as far as
-- its tickets can tell: one from `firstBy` on, when the first has come to
-- everyone, and both from `secondBy` on. So SpeciesPick (D-103) knows which
-- new creature is next, also for the star that welcomes back a save which
-- left between `firstBy` and `newSaveTickets`. `ticketsSold` is for a
-- session with no guest rolled yet.
function Rarity.metBefore(rules: LuckRules, streak: Streak, ticketsSold: number): number
	local start = streak.startTickets or ticketsSold
	return if start >= rules.secondBy then 2 elseif start >= rules.firstBy then 1 else 0
end

-- How many stars this save has met, as far as this session can tell: the
-- ones that came this session, plus one if it began past the first-one
-- rule (`newSaveTickets`), which gave every save its first one before that.
local function starsMet(rules: LuckRules, streak: Streak): number
	local start = streak.startTickets or 0
	return streak.seen + (if start >= rules.newSaveTickets then 1 else 0)
end

-- Which guest of this save the next one is, counting from 1: the tickets it
-- had sold when the session began, then the guests rolled since. Only until
-- the session's first star, which starts `since` again (D-100: it finds a
-- new cinema's third guest, Crowd.sureTier).
function Rarity.nextGuest(streak: Streak, ticketsSold: number): number
	return (streak.startTickets or ticketsSold) + streak.since + 1
end

-- D-067: true when a save that has met exactly one star is owed its second
-- now: at its `secondAt` ticket, if this session sold its way up to it (so
-- coming back later never brings one at the first guest), or
-- `secondAfterMinutes` after the first one (or after the session's first
-- guest, if the first came in an earlier session), whichever is sooner.
-- A session that starts at `secondBy` tickets or more never gets one: by
-- then the save has had its chance. `now` is nil when the caller has no
-- clock, which turns the minutes off.
local function secondDue(
	rules: LuckRules,
	streak: Streak,
	rng: () -> number,
	ticketsSold: number,
	now: number?
): boolean
	local start = streak.startTickets or ticketsSold
	if start >= rules.secondBy or starsMet(rules, streak) ~= 1 then
		return false
	end
	-- Rolled once per session, like the first one's ticket.
	local secondAt: number = streak.secondAt
		or rules.secondFrom + math.floor(rng() * (rules.secondBy - rules.secondFrom + 1))
	streak.secondAt = secondAt
	if start < secondAt and ticketsSold >= secondAt then
		return true
	end
	local lastAt = streak.lastAt
	return now ~= nil and lastAt ~= nil and now - lastAt >= rules.secondAfterMinutes * 60
end

-- D-100: true between a save's first star and its second one, when none
-- comes by luck. Played in real time, the second came 30 seconds after the
-- first: 4 in 10 new players would have met one so soon, and two in a minute
-- are just two more guests. From `secondBy` tickets on, luck brings them too.
local function quiet(rules: LuckRules, streak: Streak, ticketsSold: number): boolean
	return ticketsSold < rules.secondBy and starsMet(rules, streak) == 1
end

-- Like roll(), but forces `rules.tier` when the luck rules say so, keeps it
-- and the rarer ones away while they say that (`quiet`), and updates
-- `streak`. `ticketsSold` is the save's lifetime count (math.huge
-- if unknown, which turns the new-save rules off). `now` is a clock in
-- seconds (the server passes os.clock()) for the second one's minutes; nil
-- leaves only its ticket. A tier with weight 0 is never forced.
function Rarity.rollWithLuck(
	tiers: { Tier },
	rng: () -> number,
	rules: LuckRules,
	streak: Streak,
	ticketsSold: number,
	now: number?
): string
	if streak.startTickets == nil then
		-- The session's first guest: where its luck starts (D-067).
		streak.startTickets = ticketsSold
		streak.lastAt = now
	end
	local forced = false
	local tier = Rarity.find(tiers, rules.tier)
	if tier and tier.weight > 0 then
		if streak.since >= rules.cap then
			forced = true
		elseif streak.seen == 0 and ticketsSold < rules.newSaveTickets then
			-- Rolled once per session: when the first one is due.
			local firstAt: number = streak.firstAt
				or rules.firstFrom + math.floor(rng() * (rules.firstBy - rules.firstFrom + 1))
			streak.firstAt = firstAt
			forced = ticketsSold >= firstAt
		else
			forced = secondDue(rules, streak, rng, ticketsSold, now)
		end
	end
	local pool = tiers
	if not forced and quiet(rules, streak, ticketsSold) then
		pool = Rarity.among(tiers, function(id)
			return not Rarity.atLeast(tiers, id, rules.tier)
		end)
	end
	local id = if forced then rules.tier else Rarity.roll(pool, rng)
	-- Someone who just met a Mythic needs no forced Legendary.
	if Rarity.atLeast(tiers, id, rules.tier) then
		streak.since = 0
		streak.seen += 1
		streak.lastAt = now
	else
		streak.since += 1
	end
	return id
end

-- What the luck rules will do next for this save, in a line (the /luck dev
-- command, D-067). `now` is the same clock rollWithLuck gets.
function Rarity.describeLuck(rules: LuckRules, streak: Streak, ticketsSold: number, now: number?): string
	local start = streak.startTickets
	local parts = { `{streak.seen} star(s) this session, {ticketsSold} tickets sold` }
	if start == nil then
		table.insert(parts, "no guest rolled yet this session")
	else
		table.insert(parts, `session began at ticket {start}`)
		local met = starsMet(rules, streak)
		if start >= rules.secondBy then
			table.insert(parts, "an older save: no early stars")
		elseif met == 0 and ticketsSold >= rules.newSaveTickets then
			table.insert(parts, `no star yet, and the first-star rule ended at ticket {rules.newSaveTickets}`)
		elseif met == 0 then
			local due = streak.firstAt
			table.insert(parts, if due then `first star due at ticket {due}` else "first star not rolled yet")
		elseif met == 1 then
			local due = streak.secondAt
			local ticket = if due == nil
				then `ticket {rules.secondFrom}-{rules.secondBy}`
				elseif start < due then `ticket {due}`
				else `no ticket (began past {due})`
			local lastAt = streak.lastAt
			local minutes = if now ~= nil and lastAt ~= nil
				then string.format("%.1f", math.max(0, rules.secondAfterMinutes - (now - lastAt) / 60))
				else "?"
			table.insert(parts, `second star due at {ticket} or in {minutes} min`)
		else
			table.insert(parts, "early stars done: luck and the cap from here")
		end
	end
	table.insert(parts, `{streak.since} guests since the last star (cap {rules.cap})`)
	return table.concat(parts, "; ")
end

-- Price multiplier for a tier id; unknown ids pay like Common (x1).
function Rarity.multiplier(tiers: { Tier }, id: string): number
	local tier = Rarity.find(tiers, id)
	return if tier then tier.payMultiplier else 1
end

return Rarity
