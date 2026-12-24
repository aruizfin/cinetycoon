--!strict
-- Tutorial: the guided first minutes for a new player (D-029, PROPOSED;
-- docs/08-ONBOARDING.md). Five steps, one at a time, each ended by doing it:
--
--   1. ticket   sell a ticket at your booth
--   2. snack    serve popcorn at your snack bar
--   3. upgrade  buy something in the Upgrades panel
--   4. clean    clean a seat with trash
--   5. build    open build mode
--
-- Doing a later step early counts it (a player who cleans before buying an
-- upgrade skips the clean step later). Each step has two hints: one for when
-- you can do it now, and one for while you wait (nobody in line yet, not
-- enough cash, no trash yet). Pure: the client's TutorialController feeds it
-- what happened; tests/Tutorial.spec.luau checks it.
--
-- Hints name the prompt the player sees ("Sell ticket", "Clean"), not a key:
-- the prompt shows E on a keyboard, a button on a gamepad, and is a button
-- to tap on a phone, and every one of them can be pressed or held.

local Tutorial = {}

export type Step = "ticket" | "snack" | "upgrade" | "clean" | "build"

export type State = {
	done: { [Step]: boolean },
	skipped: boolean,
}

local STEPS: { Step } = { "ticket", "snack", "upgrade", "clean", "build" }
Tutorial.STEPS = table.freeze(STEPS)

-- What the hint card says for each step when you can do it now...
Tutorial.HINTS = table.freeze({
	ticket = "A guest is waiting! Press Sell ticket at your ticket booth.",
	snack = "Your guest wants popcorn: hold Serve popcorn at your snack bar.",
	upgrade = "You can afford an upgrade! Press Upgrades and buy one.",
	clean = "Guests left trash. Hold Clean on a seat: nobody sits on trash.",
	build = "More seats bring more guests. Press Build to add some.",
} :: { [Step]: string })

-- ...and while you can't yet.
Tutorial.WAITING_HINTS = table.freeze({
	ticket = "Walk to your ticket booth. Your first guest is on the way!",
	snack = "Go to your snack bar: guests with a ticket come for popcorn.",
	upgrade = "Keep serving. When Upgrades shows a red dot, you can buy something.",
	clean = "When the film ends, guests leave trash. Keep serving until then.",
	build = "More seats bring more guests. Press Build to add some.",
} :: { [Step]: string })

-- The longest hint the card fits on the smallest phone (two lines).
Tutorial.MAX_HINT_LENGTH = 70

-- The last card hands over to the NEXT GOAL chip under the cash (D-054).
Tutorial.DONE_TEXT = "You're running a cinema! Your next goal is up top, under your cash."

function Tutorial.new(): State
	return { done = {}, skipped = false }
end

-- Marks `step` done. Returns true if that changed anything.
function Tutorial.record(state: State, step: Step): boolean
	if state.skipped or state.done[step] then
		return false
	end
	state.done[step] = true
	return true
end

-- The step to show now: the first one not done yet. Nil when every step is
-- done, or after Skip.
function Tutorial.current(state: State): Step?
	if state.skipped then
		return nil
	end
	for _, step: Step in STEPS do -- annotated: the old solver widens "ticket" to string otherwise
		if not state.done[step] then
			return step
		end
	end
	return nil
end

-- The hint for `step`: `ready` says whether the player can do it right now
-- (a guest in line, an order, an upgrade they can afford, trash on a seat).
function Tutorial.hint(step: Step, ready: boolean): string
	return if ready then Tutorial.HINTS[step] else Tutorial.WAITING_HINTS[step]
end

-- 1-based number of a step, for "STEP 2 OF 5".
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

-- Steps that turn the camera toward your screen as they start. Step 3 is
-- done on the HUD, so the camera is free to show your cinema; it started
-- where step 2 left it, behind the snack bar, a wall filling half the view
-- (playtest 2026-12-24, finding 6).
Tutorial.LOOK_AT_SCREEN = table.freeze({ upgrade = true } :: { [Step]: boolean })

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
