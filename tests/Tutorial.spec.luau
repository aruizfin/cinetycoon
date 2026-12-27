--!strict
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Logic/Tutorial")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Does `step` as often as it takes.
	local function finish(state: Tutorial.State, step: Tutorial.Step)
		for _ = 1, Tutorial.NEEDED[step] do
			Tutorial.record(state, step)
		end
	end

	describe("Tutorial", function()
		it("starts at selling tickets", function()
			local state = Tutorial.new()
			expect(Tutorial.current(state)).toBe("ticket")
			expect(Tutorial.number("ticket")).toBe(1)
			expect(Tutorial.count(state, "ticket")).toBe(0)
			expect(Tutorial.finished(state)).toBe(false)
		end)
		it("goes through the five steps in the order the cinema brings them (D-100)", function()
			local state = Tutorial.new()
			local seen: { string } = {}
			for _ = 1, 20 do
				local step = Tutorial.current(state)
				if step == nil then
					break
				end
				if seen[#seen] ~= step then
					table.insert(seen, step)
				end
				expect(Tutorial.record(state, step)).toBe(true)
			end
			expect(table.concat(seen, ",")).toBe("ticket,snack,clean,upgrade,build")
			expect(Tutorial.current(state)).toBe(nil)
			expect(Tutorial.finished(state)).toBe(true)
		end)
		it("lets each job be done a few times before the next one comes", function()
			local state = Tutorial.new()
			expect(Tutorial.record(state, "ticket")).toBe(true)
			expect(Tutorial.current(state)).toBe("ticket")
			expect(Tutorial.record(state, "ticket")).toBe(true)
			expect(Tutorial.current(state)).toBe("ticket")
			expect(Tutorial.record(state, "ticket")).toBe(true)
			expect(Tutorial.current(state)).toBe("snack")
			-- Selling goes on, but the step is done: nothing more to count.
			expect(Tutorial.record(state, "ticket")).toBe(false)
			expect(Tutorial.count(state, "ticket")).toBe(3)
		end)
		it("counts a later step done early, and skips it later", function()
			local state = Tutorial.new()
			finish(state, "clean")
			expect(Tutorial.current(state)).toBe("ticket")
			finish(state, "ticket")
			expect(Tutorial.current(state)).toBe("snack")
			finish(state, "snack")
			expect(Tutorial.current(state)).toBe("upgrade")
		end)
		it("counts one seat cleaned early as one less later", function()
			local state = Tutorial.new()
			Tutorial.record(state, "clean")
			finish(state, "ticket")
			finish(state, "snack")
			expect(Tutorial.current(state)).toBe("clean")
			expect(Tutorial.title(state, "clean")).toBe("STEP 3 OF 5 · 1/3")
			Tutorial.record(state, "clean")
			Tutorial.record(state, "clean")
			expect(Tutorial.current(state)).toBe("upgrade")
		end)
		it("takes somebody hired for a job as that job learned", function()
			local state = Tutorial.new()
			expect(Tutorial.complete(state, "ticket")).toBe(true)
			expect(Tutorial.complete(state, "ticket")).toBe(false)
			expect(Tutorial.current(state)).toBe("snack")
		end)
		it("stops showing steps after Skip, and is not finished", function()
			local state = Tutorial.new()
			finish(state, "ticket")
			Tutorial.skip(state)
			expect(Tutorial.current(state)).toBe(nil)
			expect(Tutorial.record(state, "snack")).toBe(false)
			expect(Tutorial.complete(state, "snack")).toBe(false)
			expect(Tutorial.finished(state)).toBe(false)
		end)
	end)

	describe("The guide's words", function()
		it("has both hints for every step, short enough for a phone", function()
			for index, step in Tutorial.STEPS do
				for _, ready in { true, false } do
					for count = 0, Tutorial.NEEDED[step] - 1 do
						-- The dearest thing a step may name: a seat or a first upgrade.
						local hint = Tutorial.hint(step, ready, count, 9999)
						assert(
							#hint > 0 and #hint <= Tutorial.MAX_HINT_LENGTH,
							`{step} hint is {#hint} characters: {hint}`
						)
						expect(string.find(hint, "PRICE")).toBeNil()
					end
				end
				expect(Tutorial.number(step)).toBe(index)
			end
			assert(#Tutorial.DONE_TEXT <= Tutorial.MAX_HINT_LENGTH, "the last card fits too")
		end)
		it("says what to do now, or what to wait for", function()
			expect(Tutorial.hint("ticket", true, 0, 0)).toBe(Tutorial.HINTS.ticket)
			expect(Tutorial.hint("ticket", false, 0, 0)).toBe(Tutorial.WAITING_HINTS.ticket)
			expect(Tutorial.hint("clean", false, 0, 0)).toBe(Tutorial.WAITING_HINTS.clean)
		end)
		it("knows the first guest from the ones after", function()
			expect(Tutorial.hint("ticket", false, 1, 0)).toBe(Tutorial.NEXT_GUEST_HINT)
			expect(Tutorial.hint("ticket", true, 1, 0)).toBe(Tutorial.HINTS.ticket)
		end)
		it("says what the next buy costs while there isn't enough for it", function()
			expect(string.find(Tutorial.hint("upgrade", false, 0, 30), "$30", 1, true) ~= nil).toBe(true)
			expect(string.find(Tutorial.hint("build", false, 0, 50), "$50", 1, true) ~= nil).toBe(true)
			expect(Tutorial.hint("upgrade", true, 0, 30)).toBe(Tutorial.HINTS.upgrade)
		end)
		it("counts a step's times on the card's tab", function()
			local state = Tutorial.new()
			expect(Tutorial.title(state, "ticket")).toBe("STEP 1 OF 5 · 0/3")
			Tutorial.record(state, "ticket")
			expect(Tutorial.title(state, "ticket")).toBe("STEP 1 OF 5 · 1/3")
			expect(Tutorial.title(state, "snack")).toBe("STEP 2 OF 5 · 0/2")
			expect(Tutorial.title(state, "upgrade")).toBe("STEP 4 OF 5") -- once is enough
			expect(Tutorial.title(state, "build")).toBe("STEP 5 OF 5")
		end)
	end)

	describe("What the hand points at", function()
		local function jobs(list: string): Tutorial.Jobs
			return {
				ticket = string.find(list, "ticket") ~= nil,
				snack = string.find(list, "snack") ~= nil,
				clean = string.find(list, "clean") ~= nil,
			}
		end

		it("points at the step when it can be done, whatever else waits", function()
			for _, step in Tutorial.STEPS do
				expect(Tutorial.target(step, true, jobs("ticket snack clean"))).toBe(step)
				expect(Tutorial.target(step, true, jobs(""))).toBe(step)
			end
		end)
		it("points at the booth while the first guests are on the way", function()
			expect(Tutorial.target("ticket", false, jobs(""))).toBe("ticket")
		end)
		it("points at the work there is while a step has to wait", function()
			-- Waiting for the money or the end of the film, there is a guest to
			-- sell to, an order to serve or a seat to clean.
			expect(Tutorial.target("snack", false, jobs("ticket clean"))).toBe("ticket")
			expect(Tutorial.target("clean", false, jobs("ticket snack"))).toBe("ticket")
			expect(Tutorial.target("clean", false, jobs("snack"))).toBe("snack")
			expect(Tutorial.target("upgrade", false, jobs("clean"))).toBe("clean")
			expect(Tutorial.target("build", false, jobs("snack clean"))).toBe("snack")
		end)
		it("points nowhere when there is nothing to do for a moment", function()
			for _, step in { "snack", "clean", "upgrade", "build" } :: { Tutorial.Step } do
				expect(Tutorial.target(step, false, jobs(""))).toBeNil()
			end
		end)
	end)

	describe("camera turn", function()
		-- CFrame.Angles(0, a, 0) turns a look (x, z) into
		-- (x cos a + z sin a, -x sin a + z cos a): the test turns it back that way.
		local function turned(x: number, z: number, angle: number): (number, number)
			return x * math.cos(angle) + z * math.sin(angle), -x * math.sin(angle) + z * math.cos(angle)
		end

		it("turns for the cleaning step only, the one about the room", function()
			expect(Tutorial.LOOK_AT_SCREEN.clean).toBe(true)
			for _, step in Tutorial.STEPS do
				if step ~= "clean" then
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
