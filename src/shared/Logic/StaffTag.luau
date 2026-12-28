--!strict
-- StaffTag: the name over a worker's head (D-101, docs/36-STAFF.md). From
-- the bottom up:
--   bar     fills once per job, so you see how fast they work (yours only)
--   pill    their job's icon, "Penny", "Lv 1", and a green arrow while you
--           can afford to train them; close to you it also says TRAIN
--   talk    what they say: "7 in line! Train me!" (Logic/StaffTalk)
--   arrow   the gold arrow over someone you just hired
-- Where the goal box or the top bar is in the way it hangs under their chin
-- instead (Place). This has its sizes and rules; StaffController draws it.
--
-- Its size is part studs, part pixels: it shrinks with distance like a sign,
-- but stays readable on a phone, and up close it stops at MAX. Playtest
-- 2026-12-09, finding 8: a tag 150 x 30 px at any distance up to 60 studs
-- away covered a screen's sign. While this one would cover a film
-- (Logic/TagCover) it folds to a round pin with the job's icon: hidden, as
-- it was at first, the Cleaner's name never showed from the lobby, where the
-- screen is always behind them (PR 114's Studio test). While you watch the
-- film in its room even the pin goes (D-098: the film gets the screen).
--
-- Pure and unit tested (tests/StaffTag.spec.luau): no Roblox APIs and no
-- requires. Point and Box are TagCover's.

local StaffTag = {}

export type Size = { w: number, h: number }
export type Point = { x: number, y: number, z: number }
export type Box = { x0: number, y0: number, x1: number, y1: number }

StaffTag.STUDS = table.freeze({ w = 3.4, h = 0.78 } :: Size) -- the pill's size in studs...
StaffTag.PIXELS = table.freeze({ w = 56, h = 13 } :: Size) -- ...plus these px at any distance...
StaffTag.MAX = table.freeze({ w = 150, h = 34 } :: Size) -- ...and never more px than these
StaffTag.WIDE = 1.55 -- the whole tag's width, in pills: room for what they say, and for TRAIN by the name
StaffTag.DISTANCE = 40 -- studs: farther than this it doesn't show...
StaffTag.OWN_DISTANCE = 70 -- ...but yours do: from the booth to the last row of a first cinema
StaffTag.PIN = 1.5 -- the folded tag, a round pin: its height and width in pill heights
StaffTag.PAD = 20 -- px of clear tap room round it (a pill on a phone is about 23 px tall)
StaffTag.OVER_HEAD = 1.5 -- studs from the middle of the head to its bottom edge: clear of a hat
StaffTag.UNDER_HEAD = 0.6 -- studs from there down to its top edge while it hangs under the chin

export type Part = "bar" | "pill" | "talk" | "arrow"
-- Where a part sits, as shares of the whole tag's height: its top edge, its height.
export type Slot = { y: number, h: number }

-- Where the tag is: "over" the hat, or "under" the chin, like the name under
-- a portrait, while the top bar or the NEXT GOAL box covers its place up
-- there. On an iPhone 7 that box lay over the Cashier's name and TRAIN from
-- nearly everywhere (PR 114's Studio test). What they say is under the name
-- then, and there is no gold arrow.
export type Place = "over" | "under"

-- Over the head, bottom to top: each part's height, and the gap over it, in
-- pill heights.
local STACK: { { part: Part, height: number, gap: number } } = {
	{ part = "bar", height = 0.2, gap = 0.1 },
	{ part = "pill", height = 1, gap = 0.16 },
	{ part = "talk", height = 0.95, gap = 0.1 },
	{ part = "arrow", height = 1.2, gap = 0.2 }, -- the gap: room to bob
}
-- Under the chin, top to bottom, HANGING_GAP pill heights apart.
local HANGING: { Part } = { "pill", "bar", "talk" }
local HANGING_GAP = 0.1

local tall = 0
local tops: { [string]: number } = {} -- each part's top edge, in pill heights over the bottom
for _, each in STACK do
	tall += each.height
	tops[each.part] = tall
	tall += each.gap
end

StaffTag.TALL = tall -- the whole tag's height, in pills

local over: { [string]: Slot } = {}
for _, each in STACK do
	over[each.part] = { y = 1 - tops[each.part] / tall, h = each.height / tall }
end
local under: { [string]: Slot } = {}
local lowest = 0
for _, part in HANGING do
	under[part] = { y = lowest, h = over[part].h }
	lowest += over[part].h + HANGING_GAP / tall
end
under.arrow = under.talk -- (it doesn't show there)

function StaffTag.slot(part: Part, place: Place): Slot
	return if place == "over" then over[part] else under[part]
end

-- What shows of the tag, as shares of its height from the top: from the
-- pill to `last`, the part farthest from it that shows now, or only the pin.
function StaffTag.span(place: Place, last: Part, pin: boolean): (number, number)
	local pill, far = StaffTag.slot("pill", place), StaffTag.slot(last, place)
	if pin then
		local high = pill.h * StaffTag.PIN
		local top = if place == "over" then pill.y + pill.h - high else pill.y
		return top, top + high
	end
	return math.min(pill.y, far.y), math.max(pill.y + pill.h, far.y + far.h)
end

-- How the tag shows now. "whole": all of it; "pin": only the job's icon in
-- its ring; "gone".
--   covered   a film's picture is behind the whole tag (TagCover)
--   watching  you are in that room while its film is on
--   wanted    you stand close to them, or they have something to say
--   greeting  someone you just hired says hello: always whole
export type Shape = "whole" | "pin" | "gone"
function StaffTag.shape(covered: boolean, watching: boolean, wanted: boolean, greeting: boolean): Shape
	if not covered or greeting then
		return "whole"
	elseif watching then
		return "gone"
	end
	return if wanted then "whole" else "pin"
end

-- Studs over the middle of the head for the tag's bottom edge: over the hat,
-- or higher where the counter has a roof (`roofLift`, Staff.luau).
function StaffTag.lift(roofLift: number?): number
	return math.max(StaffTag.OVER_HEAD, roofLift or 0)
end

-- The pill's px where a stud covers `pixelsPerStud`.
function StaffTag.pill(pixelsPerStud: number): Size
	return {
		w = math.min(StaffTag.STUDS.w * pixelsPerStud + StaffTag.PIXELS.w, StaffTag.MAX.w),
		h = math.min(StaffTag.STUDS.h * pixelsPerStud + StaffTag.PIXELS.h, StaffTag.MAX.h),
	}
end

-- The box the tag covers on the screen over their head: `at` is the point
-- its bottom edge stands on, projected (z = studs in front of the camera), `pixelsAtOneStud`
-- how many px a stud covers one stud away. `top`: the highest part it shows
-- now; `wide`: whether it shows something as wide as the tag (what they say,
-- or TRAIN). From the pill up: the thin bar under it may lie over anything.
-- Counted in, it folded names that sit right over a window with a film in it
-- (PR 114's Studio test). Nil when it is behind the camera.
function StaffTag.box(at: Point, pixelsAtOneStud: number, top: Part, wide: boolean): Box?
	if at.z <= 0 then
		return nil
	end
	local pill = StaffTag.pill(pixelsAtOneStud / at.z)
	local half = pill.w * (if wide then StaffTag.WIDE else 1) / 2
	local bottom = at.y - StaffTag.PAD / 2
	return {
		x0 = at.x - half,
		x1 = at.x + half,
		y0 = bottom - pill.h * tops[top],
		y1 = bottom - pill.h * (tops.pill - 1),
	}
end

-- THE KEY OF THEIR COUNTER. Roblox puts a prompt's key ("Sell ticket") over
-- the middle of its counter, in front of everything, and that is where a name
-- under the chin hangs. In a window as low as Andres's laptop's the key lay on
-- the name, or on TRAIN, in 8 of 10 looks, and on a phone in all of them. So
-- the key makes way: it goes down until the name is free.

-- Px from the point a tag hangs from down to the lower edge of what shows of
-- it (`last` and `pin`: see `span`), where a stud covers `pixelsPerStud`.
function StaffTag.hangs(pixelsPerStud: number, last: Part, pin: boolean): number
	local _, bottom = StaffTag.span("under", last, pin)
	return StaffTag.PAD / 2 + StaffTag.pill(pixelsPerStud).h * StaffTag.TALL * bottom
end

-- How many px a key `height` px tall goes down when the names before its
-- counter reach `low` px below the middle of its place (less than 0: above
-- it). `was` is what this said last. While that is enough, and not far more
-- than enough, it stays: a key under your thumb shouldn't move each time
-- they say something, or you take a step.
StaffTag.KEY_GAP = 12 -- px between a name and the key: a thumb may miss either by a little
StaffTag.KEY_STEP = 8 -- px: it moves in steps of these...
StaffTag.KEY_SLACK = 64 -- ...and back up once it is this far lower than it has to be: more than what they say takes
function StaffTag.keyDown(low: number, height: number, was: number): number
	local needed = low + StaffTag.KEY_GAP + height / 2
	if was >= needed and was - needed <= StaffTag.KEY_SLACK then
		return was
	end
	return math.max(0, math.ceil(needed / StaffTag.KEY_STEP)) * StaffTag.KEY_STEP
end

-- The arrow on the pill: "train" while the next level is affordable,
-- "urgent" when they can't keep up as well (it bounces), nil otherwise.
-- `price` is the next level's, nil at the top level.
export type Badge = "train" | "urgent"
function StaffTag.badge(price: number?, cash: number, behind: boolean): Badge?
	if price == nil or cash < price then
		return nil
	end
	return if behind then "urgent" else "train"
end

-- A worker who can't keep up, and since when. `urgent`: they can't, and you
-- can afford to train them (badge): they never ask for what you can't pay.
-- It is over once they kept up for QUIET_AFTER seconds in a row, so a line
-- that goes 6, 7, 6, 7 is one trouble and not four.
StaffTag.QUIET_AFTER = 4
export type Trouble = { since: number, last: number } -- when it began, when it was last seen
function StaffTag.trouble(was: Trouble?, urgent: boolean, now: number): Trouble?
	if urgent then
		return { since = if was then was.since else now, last = now }
	end
	return if was and now - was.last < StaffTag.QUIET_AFTER then was else nil
end

-- Whether they say so over their head now: once it has gone on for
-- SPEAK_AFTER seconds, for SPEAK_SECONDS, and again every SPEAK_EVERY
-- seconds. People ask now and then; words that never go away are a sign,
-- and nobody reads it.
StaffTag.SPEAK_AFTER = 2
StaffTag.SPEAK_SECONDS = 6
StaffTag.SPEAK_EVERY = 25
function StaffTag.speaks(trouble: Trouble?, now: number): boolean
	if trouble == nil or trouble.last - trouble.since < StaffTag.SPEAK_AFTER then
		return false
	end
	return (now - trouble.since - StaffTag.SPEAK_AFTER) % StaffTag.SPEAK_EVERY < StaffTag.SPEAK_SECONDS
end

-- Whether the bar under the pill shows: a job was done `since` seconds ago
-- (nil: none yet), more waits, and the next is about due. A worker who
-- waits ready serves the next guest at once: no bar until then.
StaffTag.BAR_LATE = 0.75 -- seconds past the time a job takes before the bar goes
function StaffTag.working(since: number?, rate: number, waiting: number): boolean
	return since ~= nil and rate > 0 and waiting > 0 and since <= 60 / rate + StaffTag.BAR_LATE
end

return StaffTag
