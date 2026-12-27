--!strict
-- How the photos are framed (D-103, Logic/PhotoViews): every creature that
-- can be photographed has its picture, and its middle is on the creature.
local TestKit = require("./TestKit")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")
local PhotoViews = require("../src/shared/Logic/PhotoViews")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the photos' views (D-103)", function()
		it("has one for every creature with a moment, on colours of its own", function()
			local rays: { [string]: string } = {}
			for species in PhotoMoments.all() do
				local view = PhotoViews.of(species)
				if view == nil then
					error(`{species} has no view`)
				end
				for _, color in { view.light, view.dark } do
					expect(string.match(color, "^%x%x%x%x%x%x$")).toBe(color)
				end
				expect(rays[view.dark]).toBeNil()
				rays[view.dark] = species
				-- Close to the creature, which is 3 to 10 studs tall.
				expect(view.height >= 4 and view.height <= 9).toBe(true)
				expect(view.up > 1 and view.up < 7).toBe(true)
				expect(math.abs(view.x) <= 1.5 and math.abs(view.z) <= 2.5).toBe(true)
				-- Its face is in it: never from behind, never upside down.
				expect(math.abs(view.turn) <= 60 and math.abs(view.tip) <= 20).toBe(true)
				expect(math.abs(view.roll) <= 8).toBe(true)
			end
		end)

		it("shows a Mythic like its Legendary", function()
			local stellina = PhotoViews.of("MuahMuahStellina") :: PhotoViews.View
			local diamond = PhotoViews.of("DiamondStellina") :: PhotoViews.View
			expect(diamond.up).toBe(stellina.up)
			expect(diamond.dark == stellina.dark).toBe(false)
		end)

		it("has none for a stranger", function()
			expect(PhotoViews.of("NoSuchCreature")).toBeNil()
			expect(PhotoViews.of(nil)).toBeNil()
		end)
	end)
end
