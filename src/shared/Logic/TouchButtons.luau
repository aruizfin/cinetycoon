--!strict
-- TouchButtons: where our RUN button goes beside Roblox's own jump button on
-- a phone or a tablet, in pixels (D-049, docs/22-BUILDING-PASS.md section
-- 5). Pure and unit tested at real phones' and tablets' sizes
-- (tests/TouchButtons.spec.luau), so the two never share a pixel. [MVP]
--
-- Why: ContextActionService puts its buttons on fixed spots counted from the
-- middle of the screen, and the jump button is counted from the corner. On
-- phones the two meet: RUN lay under JUMP on all 16 of Studio's phones, fully
-- on 5, and a tap on RUN jumped (Claude's playtest, round 4 run 3).
--
-- RUN goes left of JUMP and a little higher, where a right thumb that rests
-- on JUMP reaches next, and clear of the guide's card at the bottom
-- (TutorialController), which ends 6 px from the bottom edge.

local TouchButtons = {}

export type Box = { x0: number, y0: number, x1: number, y1: number }

-- Roblox's jump button, from its PlayerModule (TouchJump).
local SMALL_SCREEN = 500 -- px: a shorter side up to this is a small screen
local JUMP_SMALL, JUMP_LARGE = 70, 120

-- RUN, per pixel of JUMP: smaller, so JUMP stays the main one.
local SIZE = 0.8
local GAP = 0.15 -- between the two
local RAISE = 0.7 -- RUN's bottom edge over JUMP's
local TITLE = 0.36 -- the word's height, per pixel of RUN
local EDGE = 4 -- px from the screen's edges, at least

-- Where the PlayerModule puts the jump button in the game's part of the
-- screen: for when it isn't there to measure.
function TouchButtons.jump(area: Box): Box
	local small = math.min(area.x1 - area.x0, area.y1 - area.y0) <= SMALL_SCREEN
	local size = if small then JUMP_SMALL else JUMP_LARGE
	local x0 = area.x1 - (size * 1.5 - 10)
	local y0 = area.y1 - (if small then size + 20 else size * 1.75)
	return { x0 = x0, y0 = y0, x1 = x0 + size, y1 = y0 + size }
end

-- Where RUN goes beside a jump button at `jump`: a square on whole pixels.
function TouchButtons.run(jump: Box, area: Box): Box
	local across, tall = jump.x1 - jump.x0, jump.y1 - jump.y0
	local size = math.floor(math.min(across, tall) * SIZE)
	local x0 = math.floor(jump.x0 - across * GAP) - size
	local y0 = math.floor(jump.y1 - tall * RAISE) - size
	x0 = math.max(x0, math.ceil(area.x0 + EDGE))
	y0 = math.max(y0, math.ceil(area.y0 + EDGE))
	return { x0 = x0, y0 = y0, x1 = x0 + size, y1 = y0 + size }
end

-- The word RUN's text size on a button `size` px tall.
function TouchButtons.titleSize(size: number): number
	return math.floor(size * TITLE)
end

return TouchButtons
