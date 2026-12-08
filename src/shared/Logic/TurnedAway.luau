--!strict
-- Guests who find the ticket line full walk away (GuestQueue `turnedAway`;
-- docs/20-GUEST-ARRIVALS.md, "Busy cinemas"). This says what the owner is
-- told about it, and when. Pure: BoxOffice feeds it the facts and the time.
--
--   * Only with something to do about it (`advice`). A full house with a
--     full-length line, or a booth already selling as fast as a top Cashier
--     can, is a busy cinema, not a mistake: no notice.
--   * Not for one guest: after NOTICE_AFTER have walked away since the last
--     notice, and at most once every NOTICE_SECONDS.

local TurnedAway = {}

TurnedAway.NOTICE_AFTER = 3
TurnedAway.NOTICE_SECONDS = 120

-- What the owner reads (an amber toast). They name the buttons the player
-- sees: Sell ticket at the booth, HIRE and TRAIN on the Cashier's card.
TurnedAway.TEXT = table.freeze({
	noSeats = "Your line is full, so guests walk away. Build seats in front of a screen.",
	noRoom = "Guests walk away: there's no room for a line in front of your ticket booth.",
	moreRoom = "Your line is full, so guests walk away. Leave more room in front of the booth.",
	hire = "Your line is full, so guests walk away. Sell tickets, or hire a Cashier.",
	train = "Your line is full, so guests walk away. Train your Cashier to sell faster.",
} :: { [string]: string })

export type Facts = {
	soldOut: string?, -- why the booth can't sell now (Shows.soldOut: "noSeats", "trash", "full"), or nil
	lineMax: number, -- how many guests the ticket line holds now (the lobby you left free, up to queueMax)
	queueMax: number, -- the most it ever holds (Config.GUEST_QUEUE_MAX)
	cashierLevel: number, -- 0 = no Cashier
	cashierMaxLevel: number,
}

-- What would stop guests walking away, as the notice's text; nil when
-- nothing would (see the header).
function TurnedAway.advice(facts: Facts): string?
	if facts.soldOut == "noSeats" then
		return TurnedAway.TEXT.noSeats
	end
	if facts.lineMax <= 0 then
		return TurnedAway.TEXT.noRoom
	end
	if facts.soldOut ~= nil then
		-- Every seat has its guest: the line holds the next film's audience,
		-- and only a longer line holds more of them.
		return if facts.lineMax < facts.queueMax then TurnedAway.TEXT.moreRoom else nil
	end
	-- Seats to sell, so the booth is the hold-up.
	if facts.cashierLevel <= 0 then
		return TurnedAway.TEXT.hire
	end
	if facts.cashierLevel < facts.cashierMaxLevel then
		return TurnedAway.TEXT.train
	end
	return nil
end

export type Tally = {
	away: number, -- guests who walked away since the last notice
	lastNotice: number, -- when it was (-math.huge: none yet)
}

function TurnedAway.newTally(): Tally
	return { away = 0, lastNotice = -math.huge }
end

-- Counts `count` more guests who walked away at time `now` (seconds), and
-- returns the notice to show now, or nil. `advice` is TurnedAway.advice's
-- answer for this moment.
function TurnedAway.count(tally: Tally, count: number, now: number, advice: string?): string?
	tally.away += count
	if advice == nil or tally.away < TurnedAway.NOTICE_AFTER then
		return nil
	end
	if now - tally.lastNotice < TurnedAway.NOTICE_SECONDS then
		return nil
	end
	tally.away = 0
	tally.lastNotice = now
	return advice
end

return TurnedAway
