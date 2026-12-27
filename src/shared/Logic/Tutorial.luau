--!strict
-- Tutorial: the guided first minutes for a new player (D-029; the order and
-- the counts: D-100, docs/37-EARLY-GAME.md; docs/08-ONBOARDING.md). Five
-- steps, one at a time, each ended by doing it, a few times over so that it
-- is learned before the next one comes:
--
--   1. ticket   sell 3 tickets at your booth
--   2. snack    serve 2 snack orders at your snack bar
--   3. clean    clean 3 seats with trash, when the first film ends
--   4. upgrade  buy something in the Upgrades panel
--   5. build    open build mode, and come out of it again
--
-- That is the order in which the cinema itself brings them: the first
-- guests only want a ticket (Config.Crowd.ordersFrom), the next ones order
-- a snack, the film ends and leaves trash, and by then there is money for
-- an upgrade, and a minute later for a seat. Doing a later step early
-- counts it (a seat cleaned before a snack is served is one less later).
--
-- Each step has two hints: one for when you can do it now, and one for
-- while you can't yet (nobody in line, no trash, not enough cash). While
-- you can't, the hand points at the work there is (Tutorial.target), so
-- nobody stands still waiting for a step. Pure: the client's
-- TutorialController feeds it what happened; tests/Tutorial.spec.luau
-- checks it.
--
-- Hints name the prompt the player sees ("Sell ticket", "Clean"), not a key:
-- the prompt shows E on a keyboard, a button on a gamepad, and is a button
-- to tap on a phone, and every one of them can be pressed or held.

local Tutorial = {}

export type Step = "ticket" | "snack" | "clean" | "upgrade" | "build"

export type State = {
	counts: { [Step]: number }, -- how many times each was done, up to NEEDED
	skipped: boolean,
}

-- The work waiting in the cinema right now.
export type Jobs = {
	ticket: boolean, -- a guest at the booth
	snack: boolean, -- an order at the snack bar
	clean: boolean, -- a seat with trash
}

local STEPS: { Step } = { "ticket", "snack", "clean", "upgrade", "build" }
Tutorial.STEPS = table.freeze(STEPS)

-- How many times each is done before the next one shows.
Tutorial.NEEDED = table.freeze({
	ticket = 3,
	snack = 2,
	clean = 3,
	upgrade = 1,
	build = 1,
} :: { [Step]: number })

-- What the hint card says for each step when you can do it now...
Tutorial.HINTS = table.freeze({
	ticket = "A guest is waiting! Press Sell ticket at your ticket booth.",
	snack = "Your guest wants popcorn: hold Serve popcorn at your snack bar.",
	clean = "Guests left trash! Hold Clean on a seat: nobody sits on trash.",
	upgrade = "You can afford an upgrade! Press Upgrades and buy one.",
	build = "You can afford a new seat! Press Build and add one.",
} :: { [Step]: string })

-- ...and while you can't yet. PRICE is what the step's purchase costs.
Tutorial.WAITING_HINTS = table.freeze({
	ticket = "Walk to your ticket booth. Your first guest is on the way!",
	snack = "Keep selling tickets. Soon a guest will want popcorn too.",
	clean = "When the film ends, guests leave trash. Keep selling until then.",
	upgrade = "Keep selling! Your first upgrade costs PRICE.",
	build = "Keep selling! Your next buy is a new seat, for PRICE.",
} :: { [Step]: string })

-- The first step again, after the first ticket.
Tutorial.NEXT_GUEST_HINT = "Well done! Stay at your booth: the next guest is on the way."

-- The longest hint the card fits on the smallest phone (two lines).
Tutorial.MAX_HINT_LENGTH = 70

-- The last card hands over to the NEXT GOAL chip under the cash (D-054).
Tutorial.DONE_TEXT = "You're running a cinema! Your next goal is up top, under your cash."

function Tutorial.new(): State
	return { counts = {}, skipped = false }
end

-- How many times `step` was done, up to what it needs.
function Tutorial.count(state: State, step: Step): number
	return state.counts[step] or 0
end

function Tutorial.isDone(state: State, step: Step): boolean
	return Tutorial.count(state, step) >= Tutorial.NEEDED[step]
end

-- Counts `step` done once more. Returns true if that changed anything.
function Tutorial.record(state: State, step: Step): boolean
	if state.skipped or Tutorial.isDone(state, step) then
		return false
	end
	state.counts[step] = Tutorial.count(state, step) + 1
	return true
end

-- Counts all of `step` as done: somebody was hired for that job. Returns
-- true if that changed anything.
function Tutorial.complete(state: State, step: Step): boolean
	if state.skipped or Tutorial.isDone(state, step) then
		return false
	end
	state.counts[step] = Tutorial.NEEDED[step]
	return true
end

-- The step to show now: the first one not done yet. Nil when every step is
-- done, or after Skip.
function Tutorial.current(state: State): Step?
	if state.skipped then
		return nil
	end
	for _, step: Step in STEPS do -- annotated: the old solver widens "ticket" to string otherwise
		if not Tutorial.isDone(state, step) then
			return step
		end
	end
	return nil
end

-- The hint for `step`. `ready`: the player can do it right now (a guest in
-- line, an order, trash on a seat, the cash for an upgrade or a seat).
-- `count`: how many times they did it already. `price`: what the thing the
-- step buys costs, for the steps that buy something.
function Tutorial.hint(step: Step, ready: boolean, count: number, price: number): string
	if ready then
		return Tutorial.HINTS[step]
	end
	if step == "ticket" and count > 0 then
		return Tutorial.NEXT_GUEST_HINT
	end
	local text = string.gsub(Tutorial.WAITING_HINTS[step], "PRICE", `${price}`)
	return text
end

-- What the card's red tag says: "Step 1 of 5 · 2/3", with how far along a
-- step is that takes doing more than once.
function Tutorial.title(state: State, step: Step): string
	local text = `Step {Tutorial.number(step)} of {#STEPS}`
	local needed = Tutorial.NEEDED[step]
	return if needed > 1 then `{text} · {Tutorial.count(state, step)}/{needed}` else text
end

-- What the hand points at during `step`: the step itself when it can be
-- done now, else the work that waits in the cinema meanwhile, whatever
-- runs out of patience first. Nil: there is nothing to do for a moment.
function Tutorial.target(step: Step, ready: boolean, jobs: Jobs): Step?
	if ready or step == "ticket" then
		return step -- the booth too while the first guest is on the way
	elseif jobs.ticket then
		return "ticket"
	elseif jobs.snack then
		return "snack"
	elseif jobs.clean then
		return "clean"
	end
	return nil
end

-- 1-based number of a step, for "Step 2 of 5".
function Tutorial.number(step: Step): number
	return table.find(Tutorial.STEPS, step) or 0
end

function Tutorial.skip(state: State)
	state.skipped = true
end

-- Whether the player saw it through (every step done, no Skip).
function Tutorial.finished(state: State): boolean
	return not state.skipped and Tutorial.current(state) == nil
end

-- Steps that turn the camera toward your screen as they start. "clean" is
-- about the room, and it starts where the step before it left the camera:
-- behind the snack bar, a wall filling half the view (playtest 2026-12-24,
-- finding 6). So the player also sees the film they sold tickets for.
Tutorial.LOOK_AT_SCREEN = table.freeze({ clean = true } :: { [Step]: boolean })

-- The camera turns only when it looks further away than this.
Tutorial.TURN_FROM_DEGREES = 45

-- How far to turn a camera that looks along (lookX, lookZ) so it looks
-- along (toX, toZ), seen from above: the angle CFrame.Angles(0, angle, 0)
-- turns it by, in radians, the short way. Nil when it already looks within
-- TURN_FROM_DEGREES of it, or either way is straight up or down.
function Tutorial.cameraTurn(lookX: number, lookZ: number, toX: number, toZ: number): number?
	local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
	local toLength = math.sqrt(toX * toX + toZ * toZ)
	if lookLength < 1e-3 or toLength < 1e-3 then
		return nil
	end
	local lx, lz = lookX / lookLength, lookZ / lookLength
	local tx, tz = toX / toLength, toZ / toLength
	local angle = math.atan2(lz * tx - lx * tz, lx * tx + lz * tz)
	if math.abs(angle) <= math.rad(Tutorial.TURN_FROM_DEGREES) then
		return nil
	end
	return angle
end

return Tutorial
