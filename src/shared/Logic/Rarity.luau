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
-- early and nobody waits forever. A rarer tier (a Mythic) counts as meeting
-- one. The state is per session (the server keeps a Streak per player), so
-- the save format does not change.
export type LuckRules = {
	tier: string, -- the tier these rules can force, e.g. "Legendary"; it or a rarer one resets the streak
	newSaveTickets: number, -- the first-one rule only applies below this many tickets sold
	firstFrom: number, -- the first one comes at a random ticketsSold from here...
	firstBy: number, -- ...to here (keep it below newSaveTickets)
	cap: number, -- never more guests than this in a row without one
}

export type Streak = {
	since: number, -- guests rolled since the last one, or a rarer tier (or since the session began)
	seen: number, -- how many came this session, rarer tiers included
	firstAt: number?, -- the ticketsSold at which the first one is forced, once rolled
}

function Rarity.newStreak(): Streak
	return { since = 0, seen = 0, firstAt = nil }
end

-- Like roll(), but forces `rules.tier` when the luck rules say so, and
-- updates `streak`. `ticketsSold` is the save's lifetime count (math.huge
-- if unknown, which turns the first-one rule off). A tier with weight 0
-- is never forced.
function Rarity.rollWithLuck(
	tiers: { Tier },
	rng: () -> number,
	rules: LuckRules,
	streak: Streak,
	ticketsSold: number
): string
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
		end
	end
	local id = if forced then rules.tier else Rarity.roll(tiers, rng)
	-- Someone who just met a Mythic needs no forced Legendary.
	if Rarity.atLeast(tiers, id, rules.tier) then
		streak.since = 0
		streak.seen += 1
	else
		streak.since += 1
	end
	return id
end

-- Price multiplier for a tier id; unknown ids pay like Common (x1).
function Rarity.multiplier(tiers: { Tier }, id: string): number
	local tier = Rarity.find(tiers, id)
	return if tier then tier.payMultiplier else 1
end

return Rarity
