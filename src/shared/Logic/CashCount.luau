--!strict
-- CashCount: what the number on the cash ticket shows while money is still on
-- its way to it (HudController). When a goal is done, or you collect what your
-- staff made while you were away, coins fly to the ticket: the number goes up
-- when they land, not before. Pure logic, so it is unit tested.
--
-- The ticket never lies for long: a purchase shows at once, and whatever is
-- held is let go by land(). Prices and buttons always use your real cash.

local CashCount = {}

-- A goal's money and the news of the goal come from the server in the same
-- moment, in either order: a change this fresh belongs to the coins.
local FRESH_SECONDS = 0.3
-- The ticket pops for a gain of at least this share of what you had. A full
-- cinema sells every second: it would never stop.
local BIG_SHARE = 0.02

export type Count = {
	cash: number, -- what you have
	before: number, -- what was shown when that last changed
	changedAt: number, -- and when that was
	held: number?, -- shown instead, until the coins on their way land
	back: number, -- $ of your cash that still lies on the "Welcome back" card
}

function CashCount.new(cash: number): Count
	return { cash = cash, before = cash, changedAt = -math.huge, held = nil, back = 0 }
end

-- What the number should count to now.
function CashCount.target(count: Count): number
	return count.held or math.max(count.cash - count.back, 0)
end

-- Your cash is `cash` now; the ticket shows `shown`.
function CashCount.changed(count: Count, cash: number, shown: number, now: number)
	if cash < count.cash then
		count.held = nil -- spent: that shows at once
	end
	count.before = shown
	count.changedAt = now
	count.cash = cash
end

-- Coins set off for the ticket, which shows `shown`: the number waits for
-- them (land). If their money has just been counted, it goes back.
function CashCount.wait(count: Count, shown: number, now: number)
	if count.held == nil then
		count.held = if now - count.changedAt <= FRESH_SECONDS then math.min(count.before, shown) else shown
	end
end

-- `amount` of your cash lies on a card: the number leaves it out until land.
function CashCount.setBack(count: Count, amount: number)
	count.back = math.max(amount, 0)
end

-- The coins have landed: everything you have is on the ticket.
function CashCount.land(count: Count)
	count.held = nil
	count.back = 0
end

-- Whether going from `shown` to `cash` is a gain worth a pop.
function CashCount.isBig(shown: number, cash: number): boolean
	return cash > shown and cash - shown >= BIG_SHARE * math.max(shown, 0)
end

return CashCount
