--!strict
-- When the NEXT GOAL chip folds to its icon (D-098), and where the icon goes.
local TestKit = require("./TestKit")
local GoalFold = require("../src/shared/Logic/GoalFold")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("GoalFold.step", function()
		it("folds after a second of the film, opens half a second after it", function()
			local state = GoalFold.new()
			expect(GoalFold.step(state, 10, false, false)).toBe(false)
			expect(GoalFold.step(state, 11, true, false)).toBe(false)
			expect(GoalFold.step(state, 11 + GoalFold.FOLD_AFTER - 0.01, true, false)).toBe(false)
			expect(GoalFold.step(state, 11 + GoalFold.FOLD_AFTER, true, false)).toBe(true)
			expect(GoalFold.step(state, 50, true, false)).toBe(true)
			expect(GoalFold.step(state, 51, false, false)).toBe(true)
			expect(GoalFold.step(state, 51 + GoalFold.OPEN_AFTER, false, false)).toBe(false)
		end)

		it("doesn't fold for someone walking through, nor open for a step outside", function()
			local state = GoalFold.new()
			GoalFold.step(state, 0, true, false)
			GoalFold.step(state, 0.75, false, false)
			-- In again: the second starts over.
			GoalFold.step(state, 1, true, false)
			expect(GoalFold.step(state, 1.75, true, false)).toBe(false)
			expect(GoalFold.step(state, 2, true, false)).toBe(true)
			GoalFold.step(state, 5, false, false)
			GoalFold.step(state, 5.25, true, false)
			GoalFold.step(state, 9, false, false)
			expect(GoalFold.step(state, 9.25, false, false)).toBe(true)
		end)

		it("opens at once for news, and folds a second after it", function()
			local state = GoalFold.new()
			GoalFold.step(state, 0, true, false)
			expect(GoalFold.step(state, 1, true, false)).toBe(true)
			expect(GoalFold.step(state, 2, true, true)).toBe(false)
			expect(GoalFold.step(state, 6, true, true)).toBe(false)
			expect(GoalFold.step(state, 6.25, true, false)).toBe(false)
			expect(GoalFold.step(state, 7, true, false)).toBe(false)
			expect(GoalFold.step(state, 7.25, true, false)).toBe(true)
		end)
	end)

	describe("GoalFold.place", function()
		it("open: the whole chip, as far from the middle as the chat pushes it", function()
			local offset, width = GoalFold.place(313, 56, 97, false)
			expect(offset).toBe(97)
			expect(width).toBe(313)
		end)

		it("folded: a square at its own right end, clear of the middle", function()
			-- The narrowest and the widest chips GoalController makes.
			for _, size in { { 280, 56 }, { 300, 56 }, { 313, 56 }, { 403, 72 }, { 440, 72 } } do
				for _, shift in { 0, 97 } do
					local offset, width = GoalFold.place(size[1], size[2], shift, true)
					expect(width).toBe(size[2])
					local right = offset + width / 2
					expect(math.abs(right - (shift + size[1] / 2)) <= 1).toBe(true)
					expect(right <= shift + size[1] / 2).toBe(true)
					expect(offset - width / 2 > 80).toBe(true) -- the film's title is in the middle
				end
			end
		end)
	end)
end
