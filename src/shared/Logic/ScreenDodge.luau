--!strict
-- ScreenDodge: keeps a counter's bubble out from under Roblox's own chat
-- (docs/19-MENUS.md section 4, found in PR 47's Studio test). Roblox draws
-- its chat over the game (on a PC: the messages and the box you type in, at
-- the top left) and takes every click on it, so a "7 orders" bubble under it
-- could not be tapped: from where you start, the snack bar's bubble sat
-- right under the chat. The bubble slides sideways just far enough to clear
-- it, the short way when there is room on screen.
--
-- Pure and unit tested (tests/ScreenDodge.spec.luau): no Roblox APIs.
-- Rects are px on the screen under the top bar, the space of a GuiObject's
-- AbsolutePosition and of ChatWindowConfiguration.AbsolutePosition.
-- CounterBubbleController measures the bubbles and the chat and moves them.

local ScreenDodge = {}

export type Rect = { x: number, y: number, w: number, h: number }

ScreenDodge.MARGIN = 6 -- px of room between a bubble and what it dodges

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- The blockers that cover something (a hidden chat measures 0 x 0), each
-- grown by the margin.
local function grownBlockers(blockers: { Rect }): { Rect }
	local grown = {}
	local m = ScreenDodge.MARGIN
	for _, b in blockers do
		if b.w > 0 and b.h > 0 then
			table.insert(grown, { x = b.x - m, y = b.y - m, w = b.w + 2 * m, h = b.h + 2 * m })
		end
	end
	return grown
end

-- How far `rect` slides one way (1 right, -1 left) until none of `grown`
-- overlaps it, in px (0: nothing in the way).
local function slide(rect: Rect, grown: { Rect }, way: number): number
	local dx = 0
	for _ = 1, #grown + 1 do
		local at = { x = rect.x + dx, y = rect.y, w = rect.w, h = rect.h }
		local hit = false
		for _, b in grown do
			if overlaps(at, b) then
				hit = true
				if way > 0 then
					dx = math.max(dx, b.x + b.w - rect.x)
				else
					dx = math.min(dx, b.x - rect.w - rect.x)
				end
			end
		end
		if not hit then
			return dx
		end
	end
	return dx
end

-- How many px `rect` moves sideways (+ right, - left) to clear every
-- blocker: 0 when nothing covers it. The shorter way that keeps it on a
-- screen `screenWidth` px wide; to the right when neither way fits (the
-- chat sits at the left). The shift shrinks to 0 smoothly as the bubble
-- leaves a blocker sideways.
function ScreenDodge.shift(rect: Rect, blockers: { Rect }, screenWidth: number): number
	local grown = grownBlockers(blockers)
	local right = slide(rect, grown, 1)
	if right == 0 then
		return 0
	end
	local left = slide(rect, grown, -1)
	local rightFits = rect.x + right + rect.w <= screenWidth
	local leftFits = rect.x + left >= 0
	if rightFits and (not leftFits or right <= -left) then
		return right
	end
	if leftFits then
		return left
	end
	return right
end

return table.freeze(ScreenDodge)
