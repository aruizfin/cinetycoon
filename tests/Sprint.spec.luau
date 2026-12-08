--!strict
-- Sprint on Shift, or the RUN button on a phone (D-049, docs/22-BUILDING-PASS.md).
local TestKit = require("./TestKit")
local Sprint = require("../src/shared/Logic/Sprint")

local WALK, SPRINT = 24, 36

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the speed to set (Sprint.speedFor)", function()
		it("runs while running and walks otherwise", function()
			expect(Sprint.speedFor(WALK, true, WALK, SPRINT)).toBe(SPRINT)
			expect(Sprint.speedFor(SPRINT, false, WALK, SPRINT)).toBe(WALK)
		end)

		it("leaves a speed that is already right", function()
			expect(Sprint.speedFor(WALK, false, WALK, SPRINT)).toBe(nil)
			expect(Sprint.speedFor(SPRINT, true, WALK, SPRINT)).toBe(nil)
			expect(Sprint.speedFor(24.004, false, WALK, SPRINT)).toBe(nil) -- a float property's rounding
		end)

		it("leaves build mode's hold and anyone else's speed alone", function()
			expect(Sprint.speedFor(0, true, WALK, SPRINT)).toBe(nil)
			expect(Sprint.speedFor(0, false, WALK, SPRINT)).toBe(nil)
			expect(Sprint.speedFor(16, true, WALK, SPRINT)).toBe(nil)
		end)
	end)

	describe("which input is held (Sprint.isHeldKey)", function()
		it("holds Shift; the RUN button and the gamepad's stick turn running on and off", function()
			expect(Sprint.isHeldKey("LeftShift")).toBe(true)
			expect(Sprint.isHeldKey("RightShift")).toBe(true)
			expect(Sprint.isHeldKey("Unknown")).toBe(false) -- a touch on the RUN button
			expect(Sprint.isHeldKey("ButtonL3")).toBe(false)
		end)
	end)
end
