--!strict
-- StaffTalk: what a worker says about their work (D-101, docs/36-STAFF.md),
-- on their card in the Staff menu and, when they can't keep up, over their
-- head in the cinema. So a long line says who to train, in plain words:
--
--   not hired yet     "Hire me! I sell tickets." or "7 in line! Hire me!"
--   nothing to do     "No line. All good!", "All clean!"
--   keeping up        "3 in line"
--   falling behind    "7 in line! Train me!" (red)
--   can't sell        "Dirty seats! I can't sell." (the booth is held up:
--                     training the Cashier would help nobody)
--   just hired        "Thanks! I start right now!", and over their head
--                     "Hi, I'm Penny! Tap me!"
--   just trained      "Thanks! I'm faster now!"
--
-- Falling behind is about time, not about a number: the work that waits now
-- takes them longer than PATIENCE seconds at their speed. Seven guests are a
-- problem for a level 1 Cashier (28 s) and nothing for a level 5 one.
--
-- Pure and unit tested (tests/StaffTalk.spec.luau): no Roblox APIs and no
-- requires.

local StaffTalk = {}

-- "calm": a plain line; "good": nothing waits (green); "busy": red.
export type Mood = "calm" | "good" | "busy"
export type Line = { text: string, mood: Mood }

type Words = {
	offer: string, -- before they are hired
	none: string, -- nothing waits
	one: string,
	many: string,
	-- The same where there is less room: "12 orders! Train me!"
	shortOne: string,
	shortMany: string,
}

local WORDS: { [string]: Words } = {
	Cashier = {
		offer = "Hire me! I sell tickets.",
		none = "No line. All good!",
		one = "in line",
		many = "in line",
		shortOne = "in line",
		shortMany = "in line",
	},
	SnackWorker = {
		offer = "Hire me! I serve snacks.",
		none = "No orders. All good!",
		one = "snack order",
		many = "snack orders",
		shortOne = "order",
		shortMany = "orders",
	},
	Cleaner = {
		offer = "Hire me! I clean seats.",
		none = "All clean!",
		one = "dirty seat",
		many = "dirty seats",
		shortOne = "dirty",
		shortMany = "dirty",
	},
}

-- What stops a Cashier who has guests waiting (the reasons of
-- Showtimes.soldOut): no training helps there, so they say what does.
local STOPS: { [string]: { text: string, short: string, mood: Mood } } = {
	trash = { text = "Dirty seats! I can't sell.", short = "Dirty seats!", mood = "busy" },
	noSeats = { text = "No seats! I can't sell.", short = "No seats!", mood = "busy" },
	full = { text = "Full house! Sold out!", short = "Sold out!", mood = "good" },
}
-- The Player attribute with that reason, "" for none (Shows publishes it).
StaffTalk.STOP = table.freeze({ Cashier = "SoldOut" } :: { [string]: string })
-- A stop counts for this long after it ended. While the Cleaner frees one
-- seat at a time, the booth sells a ticket and is held up again every few
-- seconds: without this the Cashier would change their mind each time.
StaffTalk.STOP_SECONDS = 6
export type Stop = { why: string, at: number } -- why, and when it was last so

-- The Player attribute that counts the work waiting for each job (BoxOffice
-- and Shows publish them).
StaffTalk.COUNTS = table.freeze({
	Cashier = "GuestsWaiting",
	SnackWorker = "SnackOrders",
	Cleaner = "SeatsToClean",
} :: { [string]: string })

-- Seconds of waiting work that is too much, by job: guests get bored at a
-- counter; a cleaner has until the next film ends (Config.SHOW_CYCLE_SECONDS,
-- as TurnedAway.behind).
StaffTalk.PATIENCE = table.freeze({ Cashier = 25, SnackWorker = 25, Cleaner = 75 } :: { [string]: number })
StaffTalk.CROWD = 3 -- this many waiting and nobody hired: they ask for the job

StaffTalk.HIRED = "Thanks! I start right now!"
StaffTalk.TRAINED = "Thanks! I'm faster now!"
StaffTalk.THANKS_SECONDS = 2.5 -- how long a card says one of these

-- What stops them at `now`: `why` is the attribute's value (STOP) and `was`
-- this function's last answer.
function StaffTalk.stop(was: Stop?, why: unknown, now: number): Stop?
	if type(why) == "string" and STOPS[why] ~= nil then
		return { why = why, at = now }
	end
	return if was and now - was.at < StaffTalk.STOP_SECONDS then was else nil
end

-- Whether `count` jobs waiting are too many for someone with job `role` who
-- does `rate` a minute (0 = not hired: never). `stop`: why they are stopped
-- (Stop.why); being faster wouldn't help, so then never.
function StaffTalk.behind(role: string, count: number, rate: number, stop: string?): boolean
	local patience = StaffTalk.PATIENCE[role]
	if patience == nil or rate <= 0 or (stop ~= nil and STOPS[stop] ~= nil) then
		return false
	end
	return count * 60 / rate > patience
end

-- How someone at work feels, for their face (Shared/StaffOutfit): "busy"
-- when they can't keep up or something stops them.
function StaffTalk.mood(role: string, count: number, rate: number, stop: string?): Mood
	local held = if stop then STOPS[stop] else nil
	if held and count > 0 then
		return held.mood
	end
	return if StaffTalk.behind(role, count, rate, stop) then "busy" elseif count <= 0 then "good" else "calm"
end

-- What they say with `count` jobs waiting: `rate` jobs a minute is their
-- speed now (0 = not hired), `maxed` that they can't be trained further.
-- With `short`, in fewer words: a phone's row, the bubble over a head.
-- `stop`: why they are stopped (Stop.why). Nil for a job this doesn't know.
function StaffTalk.line(
	role: string,
	count: number,
	rate: number,
	maxed: boolean,
	short: boolean?,
	stop: string?
): Line?
	local words = WORDS[role]
	if words == nil then
		return nil
	end
	local n = math.max(0, math.floor(count))
	local one = if short then words.shortOne else words.one
	local many = if short then words.shortMany else words.many
	local waiting = `{n} {if n == 1 then one else many}`
	local held = if stop then STOPS[stop] else nil
	local mood: Mood = StaffTalk.mood(role, n, rate, stop)
	if rate <= 0 then
		if n >= StaffTalk.CROWD and held == nil then
			return { text = `{waiting}! Hire me!`, mood = "busy" }
		end
		return { text = if short then "Hire me!" else words.offer, mood = "calm" }
	elseif n == 0 then
		return { text = words.none, mood = mood }
	elseif held then
		return { text = if short then held.short else held.text, mood = mood }
	elseif mood == "busy" then
		return { text = if maxed then `{waiting}!` else `{waiting}! Train me!`, mood = mood }
	end
	return { text = waiting, mood = mood }
end

-- A finger taps, a mouse clicks.
local function verb(touch: boolean): string
	return if touch then "Tap" else "Click"
end

-- What someone you just hired says over their head: who they are, and that
-- a tap opens their card.
function StaffTalk.hello(name: string, touch: boolean): string
	return `Hi, I'm {name}! {verb(touch)} me!`
end

-- The notice as you hire them.
function StaffTalk.hired(name: string, job: string, touch: boolean): string
	return `{name} is your new {job}! {verb(touch)} {name} to train.`
end

-- The line under YOUR TEAM: the menu's second door, and how many you have.
function StaffTalk.team(hired: number, total: number, touch: boolean): string
	return `{verb(touch)} your staff in the cinema to see their card · {hired} of {total} hired`
end

return StaffTalk
