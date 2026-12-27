--!strict
-- StaffTalk: what a worker says about their work (D-101, docs/36-STAFF.md),
-- on their card in the Staff menu and, when they can't keep up, over their
-- head in the cinema. So a long line says who to train, in plain words:
--
--   not hired yet     "Hire me! I sell tickets." or "7 in line! Hire me!"
--   nothing to do     "No line. All good!", "All clean!"
--   keeping up        "3 in line"
--   falling behind    "7 in line! Train me!" (red)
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

-- Whether `count` jobs waiting are too many for someone with job `role` who
-- does `rate` a minute (0 = not hired: never).
function StaffTalk.behind(role: string, count: number, rate: number): boolean
	local patience = StaffTalk.PATIENCE[role]
	return patience ~= nil and rate > 0 and count * 60 / rate > patience
end

-- What they say with `count` jobs waiting: `rate` jobs a minute is their
-- speed now (0 = not hired), `maxed` that they can't be trained further.
-- With `short`, in fewer words: a phone's row, the bubble over a head. Nil
-- for a job this doesn't know.
function StaffTalk.line(role: string, count: number, rate: number, maxed: boolean, short: boolean?): Line?
	local words = WORDS[role]
	if words == nil then
		return nil
	end
	local n = math.max(0, math.floor(count))
	local one = if short then words.shortOne else words.one
	local many = if short then words.shortMany else words.many
	local waiting = `{n} {if n == 1 then one else many}`
	if rate <= 0 then
		if n >= StaffTalk.CROWD then
			return { text = `{waiting}! Hire me!`, mood = "busy" }
		end
		return { text = if short then "Hire me!" else words.offer, mood = "calm" }
	elseif n == 0 then
		return { text = words.none, mood = "good" }
	elseif StaffTalk.behind(role, n, rate) then
		return { text = if maxed then `{waiting}!` else `{waiting}! Train me!`, mood = "busy" }
	end
	return { text = waiting, mood = "calm" }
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
