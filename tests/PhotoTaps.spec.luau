--!strict
-- Tests for src/shared/Logic/PhotoTaps.luau: which Rares and Epics carry a
-- "Photo" button (D-103).

local PhotoTaps = require("../src/shared/Logic/PhotoTaps")
local TestKit = require("./TestKit")

local function guest(id: number, species: string, studs: number, shown: boolean?): PhotoTaps.Guest
	return { id = id, species = species, studs = studs, shown = shown == true }
end

local function ids(guests: { PhotoTaps.Guest }): { number }
	local out: { number } = {}
	for _, one in guests do
		table.insert(out, one.id)
	end
	return out
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("PhotoTaps.choose", function()
		it("takes the nearest ones, and only so many", function()
			local all = { guest(1, "Fox", 30), guest(2, "Opossum", 8), guest(3, "Tarsier", 15) }
			expect(ids(PhotoTaps.choose(all, 2))).toEqual({ 2, 3 })
			expect(ids(PhotoTaps.choose(all, 5))).toEqual({ 2, 3, 1 })
			expect(ids(PhotoTaps.choose(all, 0))).toEqual({})
			expect(ids(PhotoTaps.choose({}, 2))).toEqual({})
		end)

		it("gives one button for one photo", function()
			local all = { guest(1, "Fox", 12), guest(2, "Fox", 5), guest(3, "Opossum", 40) }
			expect(ids(PhotoTaps.choose(all, 2))).toEqual({ 2, 3 })
		end)

		it("leaves a button where it is while others walk past", function()
			local all = { guest(1, "Fox", 20, true), guest(2, "Opossum", 5), guest(3, "Tarsier", 6) }
			expect(ids(PhotoTaps.choose(all, 2))).toEqual({ 1, 2 })
			local twins = { guest(1, "Fox", 20, true), guest(2, "Fox", 5) }
			expect(ids(PhotoTaps.choose(twins, 2))).toEqual({ 1 })
		end)

		it("does not depend on the order it gets them in, and leaves the list alone", function()
			local a = { guest(1, "Fox", 9), guest(2, "Opossum", 9), guest(3, "Tarsier", 9) }
			local b = { a[3], a[2], a[1] }
			expect(ids(PhotoTaps.choose(a, 2))).toEqual({ 1, 2 })
			expect(ids(PhotoTaps.choose(b, 2))).toEqual({ 1, 2 })
			expect(ids(b)).toEqual({ 3, 2, 1 })
		end)
	end)
end
