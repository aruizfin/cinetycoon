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

	describe("camera turn", function()
		-- CFrame.Angles(0, a, 0) turns a look (x, z) into
		-- (x cos a + z sin a, -x sin a + z cos a): the test turns it back that way.
		local function turned(x: number, z: number, angle: number): (number, number)
			return x * math.cos(angle) + z * math.sin(angle), -x * math.sin(angle) + z * math.cos(angle)
		end

		it("turns step 3 only, the one done on the HUD", function()
			expect(Tutorial.LOOK_AT_SCREEN.upgrade).toBe(true)
			for _, step in Tutorial.STEPS do
				if step ~= "upgrade" then
					expect(Tutorial.LOOK_AT_SCREEN[step]).toBeNil()
				end
			end
		end)
		it("turns the playtest's view along the front toward the screen", function()
			-- Screen 02: looking west (-X) along the lobby's front, the screen to the
			-- north-west of the focus, 9 studs west and 29 in.
			local angle = Tutorial.cameraTurn(-1, 0, -9, 29)
			assert(angle, "no turn")
			local x, z = turned(-1, 0, angle)
			local length = math.sqrt(9 ^ 2 + 29 ^ 2)
			expect(math.abs(x - -9 / length) < 1e-9).toBe(true)
			expect(math.abs(z - 29 / length) < 1e-9).toBe(true)
		end)
		it("turns the short way, either way", function()
			local left = Tutorial.cameraTurn(0, -1, 1, 0)
			local right = Tutorial.cameraTurn(0, -1, -1, 0)
			assert(left and right, "no turn")
			expect(math.abs(math.abs(left) - math.pi / 2) < 1e-9).toBe(true)
			expect(left).toBe(-right)
			local back = Tutorial.cameraTurn(0, -1, 0.01, 1)
			assert(back, "no turn")
			expect(math.abs(back) <= math.pi).toBe(true)
		end)
		it("leaves a camera that already looks toward the screen", function()
			expect(Tutorial.cameraTurn(0, 1, 0, 1)).toBeNil()
			local within = math.rad(Tutorial.TURN_FROM_DEGREES - 1)
			expect(Tutorial.cameraTurn(0, 1, math.sin(within), math.cos(within))).toBeNil()
			local past = math.rad(Tutorial.TURN_FROM_DEGREES + 1)
			expect(Tutorial.cameraTurn(0, 1, math.sin(past), math.cos(past)) ~= nil).toBe(true)
		end)
		it("leaves a camera looking straight down", function()
			expect(Tutorial.cameraTurn(0, 0, 1, 0)).toBeNil()
			expect(Tutorial.cameraTurn(1, 0, 0, 0)).toBeNil()
		end)
	end)
end
