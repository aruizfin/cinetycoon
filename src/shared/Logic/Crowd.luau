--!strict
-- Crowd: how many guests come to a young cinema, and what they want
-- (D-100, docs/37-EARLY-GAME.md).
--
-- Every seat brings one guest per show (D-021). A new cinema isn't known
-- yet: at first only a share of its seats do, so there is always a clean
-- seat to sit on and time to learn each job, and word spreads with every
-- ticket sold until all of them do. The same count opens the rest one at a
-- time: a short line that grows, guests who only want a ticket before the
-- first ones order a snack, and plain people before the first creatures.
--
-- It goes by the tickets sold in all (the save's stats), not by the clock:
-- a player who takes their time gets a crowd that waits for them, and a
-- save from before D-100 that sold more than that keeps its full crowd.
-- Pure: tests/Crowd.spec.luau checks it, tools/economy-sim.luau plays it.

local Crowd = {}

export type Rules = {
	from: number, -- share of the seats that bring a guest at the first ticket (0 to 1)
	fullAt: number, -- tickets sold when every seat brings one
	lineFrom: number, -- places in the ticket line at the first ticket
	lineEach: number, -- tickets sold for each place more (up to the lobby's own room)
	ordersFrom: number, -- tickets sold before anyone orders a snack
	sureOrders: number, -- everyone orders until this many orders were served (the guide asks for them)
	tiersFrom: { [string]: number }, -- rarity tier id -> tickets sold before one can come
}

-- The share of the cinema's seats that bring a guest each show.
function Crowd.share(rules: Rules, ticketsSold: number): number
	if rules.fullAt <= 0 then
		return 1
	end
	local grown = math.clamp(ticketsSold / rules.fullAt, 0, 1)
	return rules.from + (1 - rules.from) * grown
end

-- Places in the ticket line: `room` is what the lobby holds. A young
-- cinema's line is shorter, so nobody comes back from build mode to a
-- crowd of twelve.
function Crowd.lineMax(rules: Rules, ticketsSold: number, room: number): number
	return math.min(room, rules.lineFrom + math.floor(math.max(ticketsSold, 0) / rules.lineEach))
end

-- Whether guests order snacks yet.
function Crowd.orders(rules: Rules, ticketsSold: number): boolean
	return ticketsSold >= rules.ordersFrom
end

-- Whether every guest orders: the first few orders come for sure, so the
-- guide's snack step never waits on luck.
function Crowd.surelyOrders(rules: Rules, snacksServed: number): boolean
	return snacksServed < rules.sureOrders
end

-- Whether a guest of this rarity can come yet. A tier with no number comes
-- from the start.
function Crowd.comes(rules: Rules, ticketsSold: number, tier: string): boolean
	return ticketsSold >= (rules.tiersFrom[tier] or 0)
end

return Crowd
