--!strict
local TestKit = require("./TestKit")
local Slots = require("../src/shared/Logic/Slots")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("firstFree", function()
		it("returns 1 when nothing is taken", function()
			expect(Slots.firstFree({}, 6)).toBe(1)
		end)
		it("fills gaps first", function()
			expect(Slots.firstFree({ [1] = true, [3] = true }, 6)).toBe(2)
		end)
		it("returns nil when full", function()
			expect(Slots.firstFree({ [1] = true, [2] = true }, 2)).toBeNil()
		end)
		it("ignores taken entries beyond the count", function()
			expect(Slots.firstFree({ [7] = true }, 6)).toBe(1)
		end)
	end)
end
