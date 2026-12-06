--!strict
local TestKit = require("./TestKit")
local IslandLayout = require("../src/shared/Logic/IslandLayout")

local P = IslandLayout.defaults()
local TOWN = IslandLayout.defaultTown()

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or 1e-6)
end

local function distance(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

local function withParams(changes: { [string]: any }): IslandLayout.Params
	local p: any = IslandLayout.defaults()
	for key, value in changes do
		p[key] = value
	end
	return p
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("lots", function()
		local lots = IslandLayout.lots(P)

		it("makes one lot per plot", function()
			expect(#lots).toBe(P.plotCount)
		end)

		it("puts every front edge the same distance from the centre, facing it", function()
			local apothem = IslandLayout.apothem(P)
			for _, lot in lots do
				expect(near(distance(lot.front.x, lot.front.z), apothem)).toBe(true)
				-- local -Z of CFrame.Angles(0, yaw, 0) points at the centre
				local lookX, lookZ = -math.sin(lot.yaw), -math.cos(lot.yaw)
				expect(near(lookX, -lot.out.x)).toBe(true)
				expect(near(lookZ, -lot.out.z)).toBe(true)
			end
		end)

		it("keeps lot 1 off the X and Z axes, so a solo test plays on a turned plot", function()
			local yaw = lots[1].yaw % (math.pi / 2)
			expect(yaw > 0.1 and yaw < math.pi / 2 - 0.1).toBe(true)
		end)

		it("never lets two lots touch, and leaves lotGap between front corners", function()
			for i = 1, #lots do
				for j = i + 1, #lots do
					local a = IslandLayout.lotArea(P, lots[i])
					local b = IslandLayout.lotArea(P, lots[j])
					expect(IslandLayout.overlaps(a, b)).toBe(false)
				end
			end
			-- lot 1's right front corner and lot 2's left front corner
			local c1 = IslandLayout.toWorld(lots[1], P.lotSize / 2, 0)
			local c2 = IslandLayout.toWorld(lots[2], -P.lotSize / 2, 0)
			local gap = distance(c1.x - c2.x, c1.z - c2.z)
			expect(near(gap, P.lotGap, 0.01)).toBe(true)
		end)

		it("fits every lot inside the grass", function()
			local radius = IslandLayout.islandRadius(P)
			for _, lot in lots do
				local far = IslandLayout.reach(IslandLayout.lotArea(P, lot))
				expect(far <= radius - P.backYard + 1e-6).toBe(true)
			end
		end)

		it("is about 1,000 studs across with the beach", function()
			local across = 2 * IslandLayout.beachRadius(P)
			expect(across > 900 and across < 1200).toBe(true)
		end)

		it("keeps a plaza of at least minPlaza for 2 lots, and never divides by zero", function()
			local two = withParams({ plotCount = 2 })
			expect(IslandLayout.plazaRadius(two) >= two.minPlaza - 1e-6).toBe(true)
			local twoLots = IslandLayout.lots(two)
			expect(
				IslandLayout.overlaps(
					IslandLayout.lotArea(two, twoLots[1]),
					IslandLayout.lotArea(two, twoLots[2])
				)
			).toBe(false)
			local one = withParams({ plotCount = 1 })
			expect(#IslandLayout.lots(one)).toBe(1)
		end)

		it("still leaves the gap with 8 smaller lots", function()
			local eight = withParams({ plotCount = 8, lotSize = 128 })
			local list = IslandLayout.lots(eight)
			for i = 1, #list do
				local nextLot = list[i % #list + 1]
				local a = IslandLayout.lotArea(eight, list[i])
				local b = IslandLayout.lotArea(eight, nextLot)
				expect(IslandLayout.overlaps(a, b)).toBe(false)
			end
		end)
	end)

	describe("plots on lots", function()
		it("puts a 4 x 4 plot's front edge on the lot's front edge, in the middle", function()
			local lot = IslandLayout.lots(P)[1]
			local centre = IslandLayout.plotCentre(lot, 128)
			local frontMiddle = IslandLayout.toWorld(lot, 0, 0)
			local back = distance(centre.x - frontMiddle.x, centre.z - frontMiddle.z)
			expect(near(back, 64)).toBe(true)
			-- a 6 x 6 plot fills the whole lot
			local full = IslandLayout.plotCentre(lot, P.lotSize)
			local area = IslandLayout.lotArea(P, lot)
			expect(near(full.x, area.x)).toBe(true)
			expect(near(full.z, area.z)).toBe(true)
		end)
	end)

	describe("roads", function()
		local lots = IslandLayout.lots(P)

		it("runs the ring road between the lots and the plaza", function()
			for _, lot in lots do
				local road = IslandLayout.roadPiece(P, lot)
				local _, nearest = IslandLayout.reach(road)
				expect(nearest >= IslandLayout.plazaRadius(P) + P.sidewalk - 1e-6).toBe(true)
				expect(IslandLayout.overlaps(road, IslandLayout.lotArea(P, lot))).toBe(false)
			end
		end)

		it("leaves no gap at the ring's corners", function()
			-- The middle of the road at a corner of the ring is on both pieces.
			local apothem = IslandLayout.apothem(P) - P.sidewalk - P.roadWidth / 2
			local corner = apothem / math.cos(math.pi / P.plotCount)
			local angle = IslandLayout.wedgeAngle(P, 1)
			local x, z = math.sin(angle) * corner, math.cos(angle) * corner
			expect(IslandLayout.contains(IslandLayout.roadPiece(P, lots[1]), x, z)).toBe(true)
			expect(IslandLayout.contains(IslandLayout.roadPiece(P, lots[2]), x, z)).toBe(true)
		end)

		it("runs each town street between two lots without touching them", function()
			for wedge = 1, P.plotCount do
				local street = IslandLayout.townStreet(P, wedge, TOWN.streetWidth)
				for _, lot in lots do
					expect(IslandLayout.overlaps(street, IslandLayout.lotArea(P, lot))).toBe(false)
				end
				local far = IslandLayout.reach(street)
				expect(far <= IslandLayout.islandRadius(P) + TOWN.streetWidth).toBe(true)
			end
		end)
	end)

	describe("town", function()
		local spots = IslandLayout.townSpots(P, TOWN)
		local lots = IslandLayout.lots(P)

		it("finds room for at least 4 buildings in every gap", function()
			local perWedge: { [number]: number } = {}
			for _, spot in spots do
				perWedge[spot.wedge] = (perWedge[spot.wedge] or 0) + 1
			end
			for wedge = 1, P.plotCount do
				expect((perWedge[wedge] or 0) >= 4).toBe(true)
			end
		end)

		it("never puts a building on a lot, a street, another building or the beach", function()
			local radius = IslandLayout.islandRadius(P)
			for i, spot in spots do
				for _, lot in lots do
					expect(IslandLayout.overlaps(spot, IslandLayout.lotArea(P, lot))).toBe(false)
				end
				for wedge = 1, P.plotCount do
					local street = IslandLayout.townStreet(P, wedge, TOWN.streetWidth)
					expect(IslandLayout.overlaps(spot, street)).toBe(false)
				end
				for j = i + 1, #spots do
					expect(IslandLayout.overlaps(spot, spots[j])).toBe(false)
				end
				local far = IslandLayout.reach(spot)
				expect(far <= radius).toBe(true)
			end
		end)

		it("turns every building's front to its street", function()
			for _, spot in spots do
				local street = IslandLayout.townStreet(P, spot.wedge, TOWN.streetWidth)
				local lookX, lookZ = -math.sin(spot.yaw), -math.cos(spot.yaw)
				local toStreetX, toStreetZ = street.x - spot.x, street.z - spot.z
				-- The street's middle line runs along the gap; the front faces across to it.
				local acrossX, acrossZ = math.cos(street.yaw), -math.sin(street.yaw)
				local side = toStreetX * acrossX + toStreetZ * acrossZ
				local facing = lookX * acrossX + lookZ * acrossZ
				expect(side * facing > 0).toBe(true)
			end
		end)
	end)

	describe("geometry", function()
		it("finds overlaps between turned boxes, and not between touching ones", function()
			local a: IslandLayout.Box = { x = 0, z = 0, width = 10, depth = 10, yaw = 0 }
			local touching: IslandLayout.Box = { x = 10, z = 0, width = 10, depth = 10, yaw = 0 }
			local turned: IslandLayout.Box = { x = 12, z = 0, width = 10, depth = 10, yaw = math.pi / 4 }
			local far: IslandLayout.Box = { x = 13, z = 0, width = 10, depth = 10, yaw = math.pi / 4 }
			expect(IslandLayout.overlaps(a, touching)).toBe(false)
			-- a diamond reaches 7.07 studs from its centre: 12 - 7.07 < 5
			expect(IslandLayout.overlaps(a, turned)).toBe(true)
			expect(IslandLayout.overlaps(a, far)).toBe(false)
		end)

		it("says which points are inside a turned box", function()
			local box: IslandLayout.Box = { x = 5, z = 5, width = 4, depth = 2, yaw = math.pi / 2 }
			-- turned a quarter: its width now runs along Z
			expect(IslandLayout.contains(box, 5, 6.9)).toBe(true)
			expect(IslandLayout.contains(box, 6.9, 5)).toBe(false)
		end)
	end)
end
