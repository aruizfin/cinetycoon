--!strict
local TestKit = require("./TestKit")
local fs = require("@lune/fs")
local IslandLayout = require("../src/shared/Logic/IslandLayout")

-- Config uses Roblox types (Color3), so read its numbers from the text.
local function configNumber(name: string): number
	local source = fs.readFile("src/shared/Config.luau")
	local value = tonumber(string.match(source, `\n\t{name} = ([%d%.]+),`))
	assert(value, `Config.{name} not found`)
	return value
end

local Config = {
	GUEST_WALK_SPEED = configNumber("GUEST_WALK_SPEED"),
	GUEST_WALK_IN_SECONDS = configNumber("GUEST_WALK_IN_SECONDS"),
}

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

	describe("guests on the street", function()
		-- Greybox.buildPlot's doors, in the lot's frame: on the plot's front
		-- row of cells, guests in at x = -30 and out at x = 30.
		local ENTRANCE = { x = -30, z = 1 }
		local EXIT = { x = 30, z = 1 }
		local ZEBRA_HALF = 6 -- IslandGreybox draws the crossing 12 studs wide
		local BODY = 1 -- studs: half a guest's root, across the way they walk
		local SIGN_FOOT = 1.7 -- half the sign pylon's 3.4-stud foot (Greybox)
		local LAMP = 0.3 -- a lamp post's radius (IslandGreybox)
		local options = IslandLayout.defaultWalks()
		local walks = IslandLayout.guestWalks(P, ENTRANCE.x, EXIT.x, options)
		local function all(): { { IslandLayout.Point } }
			local list: { { IslandLayout.Point } } = {}
			for _, way in walks.ins do
				table.insert(list, way)
			end
			for _, way in walks.outs do
				table.insert(list, way)
			end
			return list
		end
		-- How near the segment a-b comes to point c.
		local function segmentDistance(
			a: IslandLayout.Point,
			b: IslandLayout.Point,
			c: IslandLayout.Point
		): number
			local dx, dz = b.x - a.x, b.z - a.z
			local length2 = dx * dx + dz * dz
			local t = if length2 > 0
				then math.clamp(((c.x - a.x) * dx + (c.z - a.z) * dz) / length2, 0, 1)
				else 0
			return distance(a.x + dx * t - c.x, a.z + dz * t - c.z)
		end
		local function length(way: { IslandLayout.Point }): number
			local total = 0
			for index = 2, #way do
				total += distance(way[index].x - way[index - 1].x, way[index].z - way[index - 1].z)
			end
			return total
		end

		it("has two ways in and two ways out, each ending or starting at its door", function()
			expect(#walks.ins).toBe(2)
			expect(#walks.outs).toBe(2)
			for _, way in walks.ins do
				local last = way[#way]
				expect(near(last.x, ENTRANCE.x)).toBe(true)
				expect(near(last.z, -options.lane)).toBe(true)
			end
			for _, way in walks.outs do
				expect(near(way[1].x, EXIT.x)).toBe(true)
				expect(near(way[1].z, -options.lane)).toBe(true)
			end
		end)

		it("keeps every point on a sidewalk, off the plot and in front of its own lot", function()
			local plazaFar = -(2 * P.sidewalk + P.roadWidth)
			local plazaNear = -(P.sidewalk + P.roadWidth)
			for _, way in all() do
				for _, point in way do
					local onLotWalk = point.z <= 0 and point.z >= -P.sidewalk
					local onPlazaWalk = point.z <= plazaNear and point.z >= plazaFar
					expect(onLotWalk or onPlazaWalk).toBe(true)
					expect(math.abs(point.x) <= P.lotSize / 2 - 8).toBe(true)
				end
			end
		end)

		it("crosses the road only on the zebra crossing", function()
			for _, way in all() do
				for index = 2, #way do
					local a, b = way[index - 1], way[index]
					local crosses = math.min(a.z, b.z) < -P.sidewalk
						and math.max(a.z, b.z) > -P.sidewalk - P.roadWidth
					if crosses then
						expect(math.abs(a.x) <= ZEBRA_HALF - BODY).toBe(true)
						expect(math.abs(b.x) <= ZEBRA_HALF - BODY).toBe(true)
					end
				end
			end
		end)

		it("keeps guests clear of the sign pylon and the corner lamps", function()
			local sign = IslandLayout.signSpot(P)
			for _, way in all() do
				for index = 2, #way do
					local a, b = way[index - 1], way[index]
					-- the foot is a square: its corner is the nearest it reaches
					expect(segmentDistance(a, b, sign) > SIGN_FOOT * math.sqrt(2) + BODY).toBe(true)
					for _, lamp in IslandLayout.cornerLamps(P) do
						expect(segmentDistance(a, b, lamp) > LAMP + BODY).toBe(true)
					end
				end
			end
		end)

		it("lets guests appear and go well away from the doors", function()
			for _, way in walks.ins do
				expect(distance(way[1].x - ENTRANCE.x, way[1].z - ENTRANCE.z) >= 40).toBe(true)
			end
			for _, way in walks.outs do
				local last = way[#way]
				expect(distance(last.x - EXIT.x, last.z - EXIT.z) >= 40).toBe(true)
			end
		end)

		it("keeps every leg short enough for one MoveTo (8 s)", function()
			for _, way in all() do
				for index = 2, #way do
					local leg = distance(way[index].x - way[index - 1].x, way[index].z - way[index - 1].z)
					expect(leg < 8 * Config.GUEST_WALK_SPEED * 0.9).toBe(true)
				end
			end
		end)

		it("sells a guest a ticket about when they walk in the door (GUEST_WALK_IN_SECONDS)", function()
			local shortest, longest = math.huge, 0
			for _, way in walks.ins do
				-- the way, then the step onto the plot to the entrance marker
				local seconds = (length(way) + (ENTRANCE.z + options.lane)) / Config.GUEST_WALK_SPEED
				shortest = math.min(shortest, seconds)
				longest = math.max(longest, seconds)
			end
			expect(longest <= 8).toBe(true)
			expect(Config.GUEST_WALK_IN_SECONDS >= shortest - 0.5).toBe(true)
			expect(Config.GUEST_WALK_IN_SECONDS <= longest + 0.5).toBe(true)
		end)

		it("comes from beyond the door's side of the plot, either side", function()
			-- the side way in starts farther out than the entrance, the side way out ends farther out than the exit
			expect(walks.ins[1][1].x < ENTRANCE.x).toBe(true)
			expect(walks.outs[1][#walks.outs[1]].x > EXIT.x).toBe(true)
			local mirrored = IslandLayout.guestWalks(P, 30, -30, options)
			expect(mirrored.ins[1][1].x > 30).toBe(true)
			expect(mirrored.outs[1][#mirrored.outs[1]].x < -30).toBe(true)
			-- in on the entrance's half of the crossing, out on the exit's, so the two never meet
			expect(walks.ins[2][1].x < 0 and walks.outs[2][#walks.outs[2]].x > 0).toBe(true)
		end)
	end)

	describe("the red carpet (D-103)", function()
		local set = IslandLayout.photoSet(P)
		local roadNear, roadFar = -P.sidewalk, -(P.sidewalk + P.roadWidth)
		local BIGGEST_STAR = 3.2 -- half of the walrus, across (Creatures/GluGluTricheco)

		it("stands on the ring road, in front of its own lot", function()
			local area = set.area
			expect(area.z - area.depth / 2 >= roadFar).toBe(true)
			expect(area.z + area.depth / 2 <= roadNear).toBe(true)
			expect(math.abs(area.x) + area.width / 2 <= P.lotSize / 2 - 8).toBe(true)
			for _, point in { set.wall, set.mark, set.carpetEnd } do
				expect(IslandLayout.contains(area, point.x, point.z)).toBe(true)
			end
		end)

		it("looks at the cinema: the wall behind the star, the camera in front of it", function()
			expect(set.wall.z < set.mark.z).toBe(true)
			expect(set.mark.z < set.carpetEnd.z).toBe(true)
			expect(set.carpetEnd.z < set.camera.z).toBe(true)
			for _, point in { set.mark, set.carpetEnd, set.camera } do
				expect(point.x).toBe(set.wall.x)
			end
		end)

		it("stands as close as the sidewalk lets it, and moves out with a deeper one", function()
			expect(set.camera).toEqual({ x = -22, z = -9.5 }) -- half a stud in from the kerb
			expect(set.wall).toEqual({ x = -22, z = -34 })
			local deeper = IslandLayout.defaults()
			deeper.sidewalk, deeper.roadWidth = 14, 24 -- the far kerb stays where it is
			local moved = IslandLayout.photoSet(deeper)
			expect(moved.camera.z).toBe(-13)
			expect(moved.carpetEnd.z).toBe(-20)
			expect(moved.mark.z).toBe(-32)
			expect(moved.wall.z).toBe(-37.5) -- the wall never leaves the road
			expect(moved.area.z - moved.area.depth / 2 >= -38).toBe(true)
		end)

		it("keeps everyone who walks the street out of the picture", function()
			local lane = IslandLayout.defaultWalks()
			-- From the camera to the wall, as wide as the picture gets there.
			local depth = set.camera.z - set.wall.z
			for _, doors in { { -30, 30 }, { 30, -30 }, { -9, 7 }, { -60, -44 }, { 60, 80 } } do
				local walks = IslandLayout.guestWalks(P, doors[1], doors[2], lane)
				for _, way in { walks.ins[1], walks.ins[2], walks.outs[1], walks.outs[2] } do
					for index = 2, #way do
						for step = 0, 40 do
							local a, b = way[index - 1], way[index]
							local x = a.x + (b.x - a.x) * step / 40
							local z = a.z + (b.z - a.z) * step / 40
							local ahead = set.camera.z - z
							local wide = math.max(8, ahead * 0.75) -- half of it: a wide phone, 45 degrees tall
							local inPicture = ahead > 0
								and ahead < depth
								and math.abs(x - set.camera.x) < wide
							expect(inPicture).toBe(false)
							expect(IslandLayout.contains(set.area, x, z)).toBe(false)
						end
					end
				end
			end
		end)

		it("brings the star round the wall to its mark, and down the carpet to the door", function()
			local comes, goes = set.comes, set.goes
			expect(comes[#comes]).toEqual(set.mark)
			expect(comes[1].z < roadFar).toBe(true) -- it appears on the plaza's sidewalk
			local wallHalf = 7.7 -- the wall is 15.4 studs wide (Systems/Photos)
			for index = 2, #comes do
				local a, b = comes[index - 1], comes[index]
				for step = 0, 20 do
					local x = a.x + (b.x - a.x) * step / 20
					local z = a.z + (b.z - a.z) * step / 20
					local beside = math.abs(x - set.wall.x) - wallHalf
					local inFront = z - set.wall.z
					expect(math.max(beside, inFront) >= BIGGEST_STAR).toBe(true)
				end
			end
			expect(goes[1].x).toBe(set.carpetEnd.x)
			expect(goes[1].z > set.carpetEnd.z and goes[1].z < roadNear).toBe(true)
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
