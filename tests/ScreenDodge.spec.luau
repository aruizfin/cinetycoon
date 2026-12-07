--!strict
local TestKit = require("./TestKit")
local ScreenDodge = require("../src/shared/Logic/ScreenDodge")

type Rect = ScreenDodge.Rect

local M = ScreenDodge.MARGIN
local SCREEN = 1530 -- px: Andres's Studio window

-- Roblox's chat on a PC, measured in PR 47's Studio test (1530 x 607 window):
-- the messages, and the box you type in under them.
local CHAT: Rect = { x = 8, y = 12, w = 475, h = 137 }
local INPUT: Rect = { x = 16, y = 149, w = 459, h = 47 }

-- The snack bar's bubble from where you start in that test: 146 x 60 px
-- (its pad included) round (448, 70), under the chat.
local SNACK_BUBBLE: Rect = { x = 375, y = 40, w = 146, h = 60 }

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function moved(rect: Rect, dx: number): Rect
	return { x = rect.x + dx, y = rect.y, w = rect.w, h = rect.h }
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("shift", function()
		it("leaves a bubble alone when nothing covers it", function()
			expect(ScreenDodge.shift(SNACK_BUBBLE, {}, SCREEN)).toBe(0)
			local clear: Rect = { x = 1000, y = 40, w = 146, h = 60 }
			expect(ScreenDodge.shift(clear, { CHAT, INPUT }, SCREEN)).toBe(0)
		end)

		it("slides the snack bar's bubble out from under the chat, to its right", function()
			local dx = ScreenDodge.shift(SNACK_BUBBLE, { CHAT, INPUT }, SCREEN)
			expect(dx).toBe(CHAT.x + CHAT.w + M - SNACK_BUBBLE.x)
			expect(overlaps(moved(SNACK_BUBBLE, dx), CHAT)).toBe(false)
		end)

		it("clears the box you type in as well as the messages", function()
			-- Lower down, the bubble covers both: it clears the wider one.
			local low: Rect = { x = 300, y = 120, w = 146, h = 60 }
			local dx = ScreenDodge.shift(low, { CHAT, INPUT }, SCREEN)
			expect(dx).toBe(CHAT.x + CHAT.w + M - low.x)
			expect(overlaps(moved(low, dx), CHAT)).toBe(false)
			expect(overlaps(moved(low, dx), INPUT)).toBe(false)
		end)

		it("ignores a chat that is hidden (it measures 0 x 0)", function()
			local hidden: Rect = { x = 8, y = 12, w = 0, h = 0 }
			expect(ScreenDodge.shift(SNACK_BUBBLE, { hidden }, SCREEN)).toBe(0)
		end)

		it("goes the short way when both ways fit", function()
			local blocker: Rect = { x = 700, y = 0, w = 200, h = 200 }
			local nearLeft: Rect = { x = 720, y = 40, w = 100, h = 60 }
			expect(ScreenDodge.shift(nearLeft, { blocker }, SCREEN)).toBe(
				blocker.x - M - nearLeft.w - nearLeft.x
			)
			local nearRight: Rect = { x = 820, y = 40, w = 100, h = 60 }
			expect(ScreenDodge.shift(nearRight, { blocker }, SCREEN)).toBe(
				blocker.x + blocker.w + M - nearRight.x
			)
		end)

		it("goes left when the chat is at the right", function()
			local rightChat: Rect = { x = SCREEN - 483, y = 12, w = 475, h = 137 }
			local bubble: Rect = { x = SCREEN - 400, y = 40, w = 146, h = 60 }
			local dx = ScreenDodge.shift(bubble, { rightChat }, SCREEN)
			expect(dx).toBe(rightChat.x - M - bubble.w - bubble.x)
			expect(dx < 0).toBe(true)
		end)

		it("keeps the bubble on screen: left when right would leave it", function()
			local narrow = 600
			local blocker: Rect = { x = 380, y = 0, w = 200, h = 200 }
			local bubble: Rect = { x = 450, y = 40, w = 100, h = 60 }
			local dx = ScreenDodge.shift(bubble, { blocker }, narrow)
			expect(dx).toBe(blocker.x - M - bubble.w - bubble.x)
			expect(bubble.x + dx >= 0).toBe(true)
		end)

		it("never leaves a bubble under the chat, wherever it starts", function()
			for x = -60, 700, 7 do
				for y = -30, 260, 11 do
					local bubble: Rect = { x = x, y = y, w = 146, h = 60 }
					local dx = ScreenDodge.shift(bubble, { CHAT, INPUT }, SCREEN)
					local at = moved(bubble, dx)
					expect(overlaps(at, CHAT)).toBe(false)
					expect(overlaps(at, INPUT)).toBe(false)
				end
			end
		end)

		it("lets go smoothly as the bubble leaves the chat sideways", function()
			-- Just inside the grown chat it moves 1 px; just outside, not at all.
			local edge = CHAT.x + CHAT.w + M
			local inside: Rect = { x = edge - 1, y = 40, w = 146, h = 60 }
			local outside: Rect = { x = edge, y = 40, w = 146, h = 60 }
			expect(ScreenDodge.shift(inside, { CHAT, INPUT }, SCREEN)).toBe(1)
			expect(ScreenDodge.shift(outside, { CHAT, INPUT }, SCREEN)).toBe(0)
		end)
	end)
end
