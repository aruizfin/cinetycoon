--!strict
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Logic/Tutorial")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Tutorial", function()
		it("starts at selling a ticket", function()
			local state = Tutorial.new()
			expect(Tutorial.current(state)).toBe("ticket")
			expect(Tutorial.number("ticket")).toBe(1)
			expect(Tutorial.finished(state)).toBe(false)
		end)
		it("goes through the five steps in order", function()
			local state = Tutorial.new()
			local seen: { string } = {}
			for _ = 1, 5 do
				local step = Tutorial.current(state)
				assert(step, "a step")
				table.insert(seen, step)
				expect(Tutorial.record(state, step)).toBe(true)
			end
			expect(table.concat(seen, ",")).toBe("ticket,snack,upgrade,clean,build")
			expect(Tutorial.current(state)).toBe(nil)
			expect(Tutorial.finished(state)).toBe(true)
		end)
		it("counts a later step done early, and skips it later", function()
			local state = Tutorial.new()
			Tutorial.record(state, "clean")
			expect(Tutorial.current(state)).toBe("ticket")
			Tutorial.record(state, "ticket")
			Tutorial.record(state, "snack")
			Tutorial.record(state, "upgrade")
			expect(Tutorial.current(state)).toBe("build")
		end)
		it("does not count the same step twice", function()
			local state = Tutorial.new()
			expect(Tutorial.record(state, "ticket")).toBe(true)
			expect(Tutorial.record(state, "ticket")).toBe(false)
			expect(Tutorial.current(state)).toBe("snack")
		end)
		it("stops showing steps after Skip, and is not finished", function()
			local state = Tutorial.new()
			Tutorial.record(state, "ticket")
			Tutorial.skip(state)
			expect(Tutorial.current(state)).toBe(nil)
			expect(Tutorial.record(state, "snack")).toBe(false)
			expect(Tutorial.finished(state)).toBe(false)
		end)
		it("has both hints for every step, short enough for a phone", function()
			for index, step in Tutorial.STEPS do
				for _, ready in { true, false } do
					local hint = Tutorial.hint(step, ready)
					expect(type(hint)).toBe("string")
					assert(
						#hint > 0 and #hint <= Tutorial.MAX_HINT_LENGTH,
						`{step} hint is {#hint} characters`
					)
				end
				expect(Tutorial.number(step)).toBe(index)
			end
			assert(#Tutorial.DONE_TEXT <= Tutorial.MAX_HINT_LENGTH, "the last card fits too")
		end)
		it("says what to do now, or what to wait for", function()
			expect(Tutorial.hint("ticket", true)).toBe(Tutorial.HINTS.ticket)
			expect(Tutorial.hint("ticket", false)).toBe(Tutorial.WAITING_HINTS.ticket)
			expect(Tutorial.hint("upgrade", false) ~= Tutorial.hint("upgrade", true)).toBe(true)
		end)
	end)
end
