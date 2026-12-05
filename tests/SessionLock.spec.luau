--!strict
local TestKit = require("./TestKit")
local SessionLock = require("../src/shared/Logic/SessionLock")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local STALE = 180

	describe("isHeldByOther", function()
		it("is free when there is no lock", function()
			expect(SessionLock.isHeldByOther(nil, "A", 1000, STALE)).toBe(false)
		end)
		it("is free when we own it", function()
			expect(SessionLock.isHeldByOther(SessionLock.make("A", 990), "A", 1000, STALE)).toBe(false)
		end)
		it("is held when another server refreshed it recently", function()
			expect(SessionLock.isHeldByOther(SessionLock.make("B", 990), "A", 1000, STALE)).toBe(true)
		end)
		it("can be taken over once stale (crashed server)", function()
			expect(SessionLock.isHeldByOther(SessionLock.make("B", 1000), "A", 1000 + STALE, STALE)).toBe(
				false
			)
		end)
	end)

	describe("canWrite", function()
		it("allows writing with no lock or our own lock", function()
			expect(SessionLock.canWrite(nil, "A")).toBe(true)
			expect(SessionLock.canWrite(SessionLock.make("A", 1), "A")).toBe(true)
		end)
		it("refuses to overwrite another server's save", function()
			expect(SessionLock.canWrite(SessionLock.make("B", 1), "A")).toBe(false)
		end)
	end)
end
