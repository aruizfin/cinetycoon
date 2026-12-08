--!strict
-- Sprint: how fast a player's character goes (D-049,
-- docs/22-BUILDING-PASS.md). [MVP]
--
-- Andres's playtest #2: the walk (Config.PLAYER_WALK_SPEED) is fine; add a
-- sprint on Shift, and something for phones. SprintController sets the
-- speed on the player's own client; this says which speed to set. Pure
-- maths, unit tested (tests/Sprint.spec.luau).

local Sprint = {}

-- Speeds this close count as the same (WalkSpeed is a float property).
local SAME = 0.01

local function near(a: number, b: number): boolean
	return math.abs(a - b) < SAME
end

-- The speed to give a character going at `current` now, or nil to leave it
-- as it is: `sprint` while running, `walk` otherwise. A speed that is
-- neither is someone else's (0 while build mode holds the character still,
-- BuildCamera) and is left alone; build mode gives back the speed it took,
-- and the next call puts it right.
function Sprint.speedFor(current: number, running: boolean, walk: number, sprint: number): number?
	if not near(current, walk) and not near(current, sprint) then
		return nil
	end
	local want = if running then sprint else walk
	return if near(current, want) then nil else want
end

-- Is this key (an Enum.KeyCode's Name) held down to run? Shift is.
-- Anything else that runs the action (the RUN button on a phone, the left
-- stick pressed in on a gamepad) turns running on and off with each press.
function Sprint.isHeldKey(keyName: string): boolean
	return keyName == "LeftShift" or keyName == "RightShift"
end

return Sprint
