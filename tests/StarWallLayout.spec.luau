--!strict
-- The Star Wall (Logic/StarWallLayout, D-103): every creature that can be
-- photographed has one frame on it, and no frame covers another.

local TestKit = require("./TestKit")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")
local StarWallLayout = require("../src/shared/Logic/StarWallLayout")
local BuildCatalog = require("../src/shared/BuildCatalog")

type Box = { name: string, left: number, right: number, bottom: number, top: number }

local function boxOf(name: string, at: { x: number, y: number, width: number, height: number }): Box
	return {
		name = name,
		left = at.x - at.width / 2,
		right = at.x + at.width / 2,
		bottom = at.y - at.height / 2,
		top = at.y + at.height / 2,
	}
end

local function boxes(): { Box }
	local list = { boxOf("the sign", StarWallLayout.SIGN), boxOf("the plate", StarWallLayout.PLATE) }
	for _, spot in StarWallLayout.SPOTS do
		table.insert(list, boxOf(spot.species, spot))
	end
	return list
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the Star Wall", function()
		it("has one frame for every creature with a moment to catch, and no other", function()
			local seen: { [string]: number } = {}
			for _, spot in StarWallLayout.SPOTS do
				seen[spot.species] = (seen[spot.species] or 0) + 1
			end
			for species in PhotoMoments.all() do
				assert(seen[species] == 1, `{species} has {seen[species] or 0} frames`)
				seen[species] = nil
			end
			expect(next(seen)).toBeNil()
		end)

		it("keeps every frame on the wall, clear of the others, the sign and the plate", function()
			local list = boxes()
			for index, box in list do
				assert(box.left >= -StarWallLayout.WIDTH / 2 + 0.3, `{box.name} sticks out on the left`)
				assert(box.right <= StarWallLayout.WIDTH / 2 - 0.3, `{box.name} sticks out on the right`)
				assert(box.bottom >= 1, `{box.name} is too near the floor`)
				assert(box.top <= StarWallLayout.HEIGHT, `{box.name} is over the top`)
				for other = index + 1, #list do
					local two = list[other]
					local across = math.min(box.right, two.right) - math.max(box.left, two.left)
					local up = math.min(box.top, two.top) - math.max(box.bottom, two.bottom)
					assert(across <= -0.12 or up <= -0.08, `{box.name} and {two.name} touch`)
				end
			end
		end)

		it("is the size build mode sells it as", function()
			local def = BuildCatalog.byId[BuildCatalog.STAR_WALL]
			assert(def)
			expect(def.width * BuildCatalog.settings.cellSize).toBe(StarWallLayout.WIDTH)
			expect(def.height).toBe(StarWallLayout.HEIGHT)
		end)

		it(
			"gives the biggest frame to the Pellicano, and the same place left and right to the rest",
			function()
				local big = StarWallLayout.SPOTS[1]
				expect(big.species).toBe("CiakCiakPellicano")
				expect(big.x).toBe(0)
				local balance = 0
				for _, spot in StarWallLayout.SPOTS do
					balance += spot.x
					expect(spot.width <= big.width and spot.height <= big.height).toBe(true)
				end
				expect(math.abs(balance) < 1e-6).toBe(true)
			end
		)
	end)
end
