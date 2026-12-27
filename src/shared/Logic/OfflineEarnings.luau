--!strict
-- OfflineEarnings: what a cinema's staff earn while its owner is away
-- (D-023, DECIDED; how it is paid: D-078, PROPOSED; docs/ECONOMY.md section
-- 6). Pure: no Roblox APIs and no requires, so the server
-- (Systems/OfflineEarnings) pays with it and the unit tests
-- (tests/OfflineEarnings.spec.luau) check it.
--
-- The rules, for a player who comes back to the game:
--   1. Time away: from the last moment the save says they were in the game
--      (`lastOnline`, the server's clock) to when their save loaded. Under
--      `minSeconds` nothing is paid (a rejoin or a dropped connection is not
--      a welcome back); above `maxSeconds` only `maxSeconds` count.
--   2. What the staff earn a minute with nobody at the counters (the
--      economy sim's "AFK" income, tools/economy-sim.luau): the seats bring
--      `guestSeats x 60 / showCycleSeconds` guests a minute; the Cashier
--      sells tickets to as many as it can, and only as many as the Cleaner
--      cleans seats for (every guest leaves trash, and nobody sits on it);
--      of those guests, the ones who want a snack get one as fast as the
--      Snack Worker serves. No stars: every guest pays like a Common.
--   3. Paid: `share` of that, a minute, for the time counted, times the
--      owner's cash pass (2x Cash), rounded down to whole dollars.
-- No Cashier or no Cleaner: nothing (the booth can't sell, or every seat is
-- dirty after one show). That is the point: hiring staff pays off while
-- you're away too.

local OfflineEarnings = {}

export type Rules = {
	share: number, -- of the staff's income a minute (D-023: 0.2)
	maxSeconds: number, -- time away counted at most (D-023: 4 hours)
	minSeconds: number, -- away for less pays nothing (D-078: 5 minutes)
}

-- What the cinema has, as its staff would run it alone.
export type Facts = {
	guestSeats: number, -- seats that bring guests (BuildGrid.guestSeats), times a new cinema's share of them (Crowd.share)
	showCycleSeconds: number, -- each seat brings one guest per show (Config.SHOW_CYCLE_SECONDS)
	cashierRate: number, -- tickets a minute (StaffWork.rate; 0 = not hired)
	snackWorkerRate: number, -- snack orders a minute
	cleanerRate: number, -- seats cleaned a minute
	ticketPrice: number, -- what one ticket sells for (Economy.salePrice)
	ordersPerGuest: number, -- snack orders per ticket sold, on average (SnackOrders.buyShare)
	cashPerGuest: number, -- snack cash per ticket sold, on average (SnackOrders.cashShare)
}

-- A minute of the staff's work with nobody at the counters.
export type Rate = {
	tickets: number,
	snacks: number, -- snack orders served
	cash: number, -- before `share` and any cash pass
}

export type Payout = {
	away: number, -- seconds since the save's lastOnline (0 when it has none)
	counted: number, -- seconds paid for: `away` up to maxSeconds, or 0 under minSeconds
	capped: boolean, -- away for longer than maxSeconds
	perMinute: number, -- the staff's cash a minute (Rate.cash), before `share` and the pass
	boost: number, -- the cash pass multiplier it was paid with (2 with 2x Cash, else 1)
	amount: number, -- whole dollars to pay
}

-- A number that is real and not below zero, else 0 (a save or a sum can
-- hold junk: NaN, infinity, a string).
local function amountOf(value: unknown): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return math.max(0, value)
end

-- What the staff earn a minute with nobody at the counters (rule 2).
function OfflineEarnings.rate(facts: Facts): Rate
	local cycle = amountOf(facts.showCycleSeconds)
	local demand = if cycle > 0 then amountOf(facts.guestSeats) * 60 / cycle else 0
	local tickets = math.min(demand, amountOf(facts.cashierRate), amountOf(facts.cleanerRate))
	local ordersPerGuest = amountOf(facts.ordersPerGuest)
	local snacks = math.min(tickets * ordersPerGuest, amountOf(facts.snackWorkerRate))
	-- Whichever orders the worker gets to are worth the average order.
	local perOrder = if ordersPerGuest > 0 then amountOf(facts.cashPerGuest) / ordersPerGuest else 0
	return {
		tickets = tickets,
		snacks = snacks,
		cash = tickets * amountOf(facts.ticketPrice) + snacks * perOrder,
	}
end

-- Seconds between `lastOnline` (the save's, which may be missing or junk)
-- and `now`, both from the server's clock: 0 when it is missing, and 0
-- rather than below it when another server's clock ran ahead.
function OfflineEarnings.awaySeconds(lastOnline: unknown, now: number): number
	if type(lastOnline) ~= "number" or lastOnline ~= lastOnline or math.abs(lastOnline) == math.huge then
		return 0
	end
	return amountOf(now - lastOnline)
end

-- Seconds paid for after `away` seconds away (rule 1).
function OfflineEarnings.counted(rules: Rules, away: number): number
	if away < rules.minSeconds or away <= 0 then
		return 0
	end
	return math.min(away, rules.maxSeconds)
end

-- What to pay a player back after being away since `lastOnline` (the
-- save's), at `now`, whose staff earn `perMinute` (Rate.cash) with nobody
-- at the counters, with a cash pass multiplier of `boost` (1 with none).
function OfflineEarnings.payout(
	rules: Rules,
	lastOnline: unknown,
	now: number,
	perMinute: number,
	boost: number
): Payout
	local away = OfflineEarnings.awaySeconds(lastOnline, now)
	local counted = OfflineEarnings.counted(rules, away)
	local rate = amountOf(perMinute)
	local multiplier = math.max(1, amountOf(boost))
	-- The 1e-6 keeps a sum that is whole on paper whole after float error
	-- ($63 x 0.2 x 60 minutes is 756.0000000000001, but another could be
	-- 755.9999999999999).
	local amount = math.floor(rate * amountOf(rules.share) * counted / 60 * multiplier + 1e-6)
	return {
		away = away,
		counted = counted,
		capped = away > rules.maxSeconds and counted > 0,
		perMinute = rate,
		boost = multiplier,
		amount = amount,
	}
end

-- The time as the card shows it: "45 min", "3 h 12 min", "4 h". Whole
-- minutes, rounded down; "1 min" at the least.
function OfflineEarnings.describeTime(seconds: number): string
	local minutes = math.max(1, math.floor(amountOf(seconds) / 60))
	local hours = minutes // 60
	local rest = minutes % 60
	if hours == 0 then
		return `{rest} min`
	elseif rest == 0 then
		return `{hours} h`
	end
	return `{hours} h {rest} min`
end

-- What to tell a player whose staff earned nothing while they were away,
-- naming who is missing, or nil when both are hired (then the cinema had
-- no seats that bring guests: nothing to suggest).
function OfflineEarnings.hireHint(hasCashier: boolean, hasCleaner: boolean): string?
	local away = "keep your cinema earning while you're away"
	if not hasCashier and not hasCleaner then
		return `Welcome back! Hire a Cashier and a Cleaner: staff {away}.`
	elseif not hasCashier then
		return `Welcome back! Hire a Cashier: with your Cleaner, they {away}.`
	elseif not hasCleaner then
		return `Welcome back! Hire a Cleaner: with your Cashier, they {away}.`
	end
	return nil
end

return OfflineEarnings
