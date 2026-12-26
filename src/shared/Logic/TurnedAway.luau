--!strict
-- Guests who find the ticket line full walk away (GuestQueue `turnedAway`;
-- docs/20-GUEST-ARRIVALS.md, "Busy cinemas"). This says what the owner is
-- told about it, and when. Pure: BoxOffice feeds it the facts and the time.
--
--   * Only with something to do about it (`advice`). A full house with a
--     full-length line, or a booth already selling as fast as a top Cashier
--     can, is a busy cinema, not a mistake: no notice.
--   * "Train your Cashier" only while the line at the booth is full
--     (`waiting`): guests still walking in from the street are no sign of a
--     slow booth (D-070; the Studio test of PR 67 got that advice with 2
--     guests at the booth, when the line counted the ones on the street).
--   * Seats with trash are a chore, not a full house: their guests wait by
--     them, and each seat cleaned sits one down and sells another ticket. So
--     the notice says to clean (or to hire or train the Cleaner), whatever
--     room the line has; a top Cleaner gets no notice, like a top Cashier
--     (playtest 2026-12-09, finding 5: it used to ask for more room, or
--     say nothing).
--   * A Cleaner who can't keep up is said before guests walk away for it
--     (`behind`): when the dirty seats would take them longer than a whole
--     show, the next films end before they are done and the rest piles up.
--     A Cleaner who keeps up never has that many: with N screens a film
--     ends every 1/N of a show. Before this the notice waited for a line
--     full of guests and a ticket for every seat, dirty or not (playtest
--     2026-12-25, round 4 run 2: 56 of 72 seats dirty, the notice minutes
--     later).
--   * And when more than half of the seats were dirty over a whole show
--     (`countDirt`, `mostlyDirty`): a trained Cleaner's pace says they need
--     less than a show for what is dirty now, but they lose time walking
--     from room to room, and with 4 screens a film ends every 19 s. Seats
--     that wait to be cleaned hold up sales then, not the Cashier, so "train
--     your Cashier" doesn't show (round 4 run 3: a level 7 Cleaner, 54 to 59
--     of 96 seats dirty for 6 minutes, and the one notice named the
--     Cashier, who sold 42 of the 60 tickets a minute they could). A mean
--     over a show, because right after a film every one of its seats is
--     dirty, however good the Cleaner is.
--   * Not for one guest: after NOTICE_AFTER have walked away since the last
--     notice, and at most once every NOTICE_SECONDS.
--   * Not over and over: the same advice shows at most REPEATS times, each
--     wait twice the one before, then waits for the owner to change
--     something it is about: a hire or a training, the room in front of the
--     booth, the cinema's name (`situation`). After such a change every
--     advice may show again, but not for QUIET_SECONDS: the owner just acted
--     (playtest 2026-12-24, finding 2: "Your line is full" came about every
--     2 minutes all game, about 20 times, right after naming the cinema and
--     right after hiring the Cashier). BoxOffice shows each change to
--     `watch` as it happens, so the quiet minute starts then, even if no
--     guest has walked away yet (playtest 2026-12-25, finding 4: the first
--     notice came 36 s after naming, because nobody had walked away before
--     it, so the name was never seen as a change).
--   * The client holds these notices while build mode is open and shows
--     the newest when the player presses DONE (ToastController.hold,
--     TutorialController; same finding: all 5 came in build mode, where
--     nobody sells and the player can't act on them).

local TurnedAway = {}

TurnedAway.NOTICE_AFTER = 3
TurnedAway.NOTICE_SECONDS = 120 -- between any two notices
TurnedAway.REPEATS = 2 -- the same advice, until the owner changes something
TurnedAway.QUIET_SECONDS = 60 -- after the owner changed something
TurnedAway.MOSTLY = 0.5 -- of the seats: more than this dirty over a show, and the Cleaner is the hold-up

-- What the owner reads (an amber toast). They name the buttons the player
-- sees: Sell ticket at the booth, Clean on a seat, HIRE and TRAIN on the
-- Cashier's and the Cleaner's cards.
TurnedAway.TEXT = table.freeze({
	noSeats = "Your line is full, so guests walk away. Build seats in front of a screen.",
	noRoom = "Guests walk away: there's no room for a line in front of your ticket booth.",
	moreRoom = "Your line is full, so guests walk away. Leave more room in front of the booth.",
	hire = "Your line is full, so guests walk away. Sell tickets, or hire a Cashier.",
	train = "Your line is full, so guests walk away. Train your Cashier to sell faster.",
	clean = "Dirty seats stop sales, so guests walk away. Clean seats, or hire a Cleaner.",
	trainCleaner = "Dirty seats stop sales, so guests walk away. Clean seats, or train your Cleaner.",
} :: { [string]: string })

-- The topic the server sends these under (the Announce remote's third
-- value): the client keeps them quiet while the new-player guide runs
-- (TutorialController; playtest 2026-12-09, finding 7).
TurnedAway.TOPIC = "turnedAway"

-- What the owner can change that the advice is about (`situation`).
export type Situation = {
	lineMax: number,
	cashierLevel: number,
	cleanerLevel: number,
	cinemaName: string?,
}

export type Facts = {
	soldOut: string?, -- why the booth can't sell now (Shows.soldOut: "noSeats", "trash", "full"), or nil
	waiting: number?, -- guests at the booth now (GuestQueue.readyCount; nil: not known)
	lineMax: number, -- how many guests the ticket line holds now (the lobby you left free, up to queueMax)
	queueMax: number, -- the most it ever holds (Config.GUEST_QUEUE_MAX)
	cashierLevel: number, -- 0 = no Cashier
	cashierMaxLevel: number,
	cleanerLevel: number, -- 0 = no Cleaner
	cleanerMaxLevel: number,
	cinemaName: string?, -- the name on the sign: naming the cinema is a change too (situation)
	mostlyDirty: boolean?, -- more than half of the seats were dirty over the last show (TurnedAway.mostlyDirty)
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
	if facts.soldOut == "trash" then
		-- Guests hold every seat but wait by dirty ones: cleaning sits them
		-- down, and the booth sells again.
		if facts.cleanerLevel <= 0 then
			return TurnedAway.TEXT.clean
		end
		if facts.cleanerLevel < facts.cleanerMaxLevel then
			return TurnedAway.TEXT.trainCleaner
		end
		return nil
	end
	if facts.soldOut ~= nil then
		-- Every seat has its guest: the line holds the next film's audience,
		-- and only a longer line holds more of them.
		return if facts.lineMax < facts.queueMax then TurnedAway.TEXT.moreRoom else nil
	end
	-- Seats to sell, so the booth is the hold-up, if its line is full.
	local waiting = facts.waiting
	if waiting ~= nil and waiting < facts.lineMax then
		return nil
	end
	if facts.cashierLevel <= 0 then
		return TurnedAway.TEXT.hire
	end
	if facts.mostlyDirty then
		-- Selling faster only fills the line for dirty seats: the Cleaner's
		-- advice, as when every seat is held (above).
		if facts.cleanerLevel <= 0 then
			return TurnedAway.TEXT.clean
		end
		return if facts.cleanerLevel < facts.cleanerMaxLevel then TurnedAway.TEXT.trainCleaner else nil
	end
	if facts.cashierLevel < facts.cashierMaxLevel then
		return TurnedAway.TEXT.train
	end
	return nil
end

-- The Cleaner can't keep up: `toClean` of the `seats` have trash and the
-- Cleaner cleans `rate` a minute, which takes longer than a show
-- (`showSeconds`), or more than half of them were dirty over the last show
-- (`mostly`, TurnedAway.mostlyDirty) and still are. Says so in numbers, or
-- nil: they keep up, nobody is hired (dirty seats are the player's own chore
-- then, and the goals ask for a Cleaner) or training is done (`maxLevel`).
function TurnedAway.behind(
	toClean: number,
	seats: number,
	rate: number,
	level: number,
	maxLevel: number,
	showSeconds: number,
	mostly: boolean
): string?
	if level <= 0 or level >= maxLevel or rate <= 0 then
		return nil
	end
	local slow = toClean * 60 / rate > showSeconds
	if not slow and not (mostly and toClean > seats * TurnedAway.MOSTLY) then
		return nil
	end
	return `{toClean} of your {seats} seats are dirty! Train your Cleaner to keep up.`
end

-- What the owner can change that the advice is about, as one string: the
-- Cashier's and the Cleaner's levels (a hire or a training), the room in
-- front of the booth and the cinema's name. More seats change the advice
-- itself when they matter (no seats to sell). The name is here because
-- naming is goal 1, right after the guide: the notices sent during the
-- guide were kept quiet on the client (TutorialController) but counted
-- here, so the advice starts afresh as the player starts playing. A player
-- who never names their cinema hears that advice again after their next
-- hire or training instead.
function TurnedAway.situation(facts: Situation): string
	return `{facts.cashierLevel}|{facts.cleanerLevel}|{facts.lineMax}|{facts.cinemaName or ""}`
end

-- How often an advice was shown since the last change, and when last.
export type Shown = { times: number, at: number }

-- How dirty the seats were over each show, one after the other.
export type Dirt = {
	seconds: number, -- into the show being measured
	sum: number, -- the share of the seats that was dirty, added up over them
	share: number, -- the mean over the last whole show (0: none measured yet)
}

export type Tally = {
	away: number, -- guests who walked away since the last notice
	lastNotice: number, -- when it was (-math.huge: none yet)
	shown: { [string]: Shown }, -- by advice text, since the owner last changed something
	situation: string?, -- TurnedAway.situation as last seen (nil: not yet)
	quietUntil: number, -- no notice before this (the owner just changed something)
	dirt: Dirt,
}

function TurnedAway.newTally(): Tally
	return {
		away = 0,
		lastNotice = -math.huge,
		shown = {},
		situation = nil,
		quietUntil = -math.huge,
		dirt = { seconds = 0, sum = 0, share = 0 },
	}
end

-- `dt` seconds with `toClean` of `seats` dirty. BoxOffice calls it every
-- tick, before it asks for a notice.
function TurnedAway.countDirt(tally: Tally, dt: number, toClean: number, seats: number, showSeconds: number)
	local dirt = tally.dirt
	dirt.seconds += dt
	dirt.sum += if seats > 0 then dt * toClean / seats else 0
	if dirt.seconds >= showSeconds then
		dirt.share = dirt.sum / dirt.seconds
		dirt.seconds, dirt.sum = 0, 0
	end
end

-- Whether more than half of the seats were dirty over the last whole show.
function TurnedAway.mostlyDirty(tally: Tally): boolean
	return tally.dirt.share > TurnedAway.MOSTLY
end

-- Looks at the owner's `situation` (TurnedAway.situation) at time `now`. A
-- change from the one seen before (a hire or a training, more room, a
-- name) lets every advice show again, once the owner has had a moment:
-- nothing shows for QUIET_SECONDS. The first one seen is the start, not a
-- change. BoxOffice calls this every tick, so the quiet starts the moment
-- the owner acts; `count` calls it too.
function TurnedAway.watch(tally: Tally, now: number, situation: string)
	if situation == tally.situation then
		return
	end
	if tally.situation ~= nil then
		table.clear(tally.shown)
		tally.quietUntil = now + TurnedAway.QUIET_SECONDS
		tally.dirt = { seconds = 0, sum = 0, share = 0 } -- a trained Cleaner is measured afresh
	end
	tally.situation = situation
end

-- Whether `advice` (its text, or for one with numbers in it the text it
-- counts as) may show now: not in the quiet after a change, nor too soon
-- after any other, and each advice REPEATS times until a change. Counts it
-- as shown when it may.
local function allow(tally: Tally, now: number, advice: string): boolean
	if now < tally.quietUntil or now - tally.lastNotice < TurnedAway.NOTICE_SECONDS then
		return false
	end
	local seen = tally.shown[advice]
	if seen then
		if seen.times >= TurnedAway.REPEATS then
			return false -- said enough: it waits for a change
		end
		if now - seen.at < TurnedAway.NOTICE_SECONDS * 2 ^ seen.times then
			return false -- each repeat waits twice as long
		end
	end
	tally.away = 0
	tally.lastNotice = now
	tally.shown[advice] = { times = if seen then seen.times + 1 else 1, at = now }
	return true
end

-- Counts `count` more guests who walked away at time `now` (seconds), and
-- returns the notice to show now, or nil. `advice` is TurnedAway.advice's
-- answer for this moment and `situation` TurnedAway.situation's (nil: no
-- change is looked for).
function TurnedAway.count(
	tally: Tally,
	count: number,
	now: number,
	advice: string?,
	situation: string?
): string?
	tally.away += count
	if situation ~= nil then
		TurnedAway.watch(tally, now, situation)
	end
	if advice == nil or tally.away < TurnedAway.NOTICE_AFTER then
		return nil
	end
	return if allow(tally, now, advice) then advice else nil
end

-- The notice for a Cleaner who can't keep up at time `now`: `text` is
-- TurnedAway.behind's answer for this moment. It counts as the "train your
-- Cleaner" advice, so the two never come one after the other. BoxOffice
-- calls it every tick, after `watch`.
function TurnedAway.fallingBehind(tally: Tally, now: number, text: string?): string?
	if text == nil or not allow(tally, now, TurnedAway.TEXT.trainCleaner) then
		return nil
	end
	return text
end

return TurnedAway
