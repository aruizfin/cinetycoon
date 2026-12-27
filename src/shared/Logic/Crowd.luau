--!strict
-- Crowd: how many guests come to a young cinema, and what they want
-- (D-100, docs/37-EARLY-GAME.md).
--
-- Every seat brings one guest per show (D-021). A new cinema isn't known
-- yet: at first only a share of its seats do, so there is always a clean
-- seat to sit on and time to learn each job, and word spreads with every
-- ticket sold until all of them do. The same count opens the rest one at a
-- time: a short line that grows, guests who only want a ticket before the
-- first ones order a snack, and the creatures one kind after the other.
--
-- One guest is set: the third of a new cinema is a small creature. They are
-- what the game's icon promises, a new player decides in the first minute
-- whether to stay, and this one asks for nothing new: it buys a ticket like
-- the two before it, in the quiet moment before the first snack order.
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
	patience: number, -- seconds the first guests wait for their snack; the game's own number from `fullAt` on
	tiersFrom: { [string]: number }, -- rarity tier id -> tickets sold before one can come
	hello: { guest: number, tier: string }, -- a new cinema's guest number `guest` is of rarity tier `tier`, for sure
}

-- How known a cinema is: 0 at its first ticket, 1 from `fullAt` on.
local function known(rules: Rules, ticketsSold: number): number
	return if rules.fullAt <= 0 then 1 else math.clamp(ticketsSold / rules.fullAt, 0, 1)
end

-- The share of the cinema's seats that bring a guest each show.
function Crowd.share(rules: Rules, ticketsSold: number): number
	return rules.from + (1 - rules.from) * known(rules, ticketsSold)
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

-- Seconds a guest waits for their snack before they give up on it; `usual`
-- is what they wait in a cinema everybody knows. A new one's goals send its
-- owner into build mode for a minute at a time, with nobody else to serve:
-- in 30 seconds four guests left the snack bar with an angry face.
function Crowd.patience(rules: Rules, ticketsSold: number, usual: number): number
	return usual + math.max(rules.patience - usual, 0) * (1 - known(rules, ticketsSold))
end

-- Whether a guest of this rarity can come yet. A tier with no number comes
-- from the start.
function Crowd.comes(rules: Rules, ticketsSold: number, tier: string): boolean
	return ticketsSold >= (rules.tiersFrom[tier] or 0)
end

-- The rarity the next guest has for sure, or nil to roll it. `guest` counts
-- the save's guests from 1 (Rarity.nextGuest): the tickets it had sold
-- before this session, then everybody who came since. Whoever leaves before
-- selling to that guest meets it again next time; once its ticket is sold,
-- never again.
function Crowd.sureTier(rules: Rules, ticketsSold: number, guest: number): string?
	local hello = rules.hello
	return if guest == hello.guest and ticketsSold < guest then hello.tier else nil
end

return Crowd
