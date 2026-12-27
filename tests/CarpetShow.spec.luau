--!strict
-- The red carpet comes and goes in order, and its fans stand where nobody
-- walks (D-103).
local TestKit = require("./TestKit")
local CarpetShow = require("../src/shared/Logic/CarpetShow")
local IslandLayout = require("../src/shared/Logic/IslandLayout")

-- How many of each kind the carpet has (shared/RedCarpet), at most.
local COUNTS: { [CarpetShow.Kind]: number } = {
	wall = 1,
	carpet = 1,
	light = 3,
	post = 6,
	rope = 5,
	mark = 1,
	fan = CarpetShow.FANS,
}
local STEP = 1 / 60
local ROPE_X = 4.9 -- RedCarpet.ROPE_X
local LIGHTS = { { x = -11, z = -9.5 }, { x = 11, z = -9.5 } } -- RedCarpet's studio lights
local DOOR = { x = 0, z = 0 } -- the lot's frame

type Spot = { x: number, z: number }

local function apart(a: Spot, b: Spot): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- How far `spot` is from the straight line between two others.
local function fromLine(spot: Spot, a: Spot, b: Spot): number
	local dx, dz = b.x - a.x, b.z - a.z
	local along = ((spot.x - a.x) * dx + (spot.z - a.z) * dz) / math.max(dx * dx + dz * dz, 1e-9)
	local share = math.clamp(along, 0, 1)
	return apart(spot, { x = a.x + share * dx, z = a.z + share * dz })
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function check(ok: boolean, why: string)
		if not ok then
			error(why, 2)
		end
	end

	-- The same numbers every time.
	local function roller(): () -> number
		local seed = 7
		return function()
			seed = (seed * 16807) % 2147483647
			return seed / 2147483647
		end
	end

	describe("the show", function()
		it("comes out of nothing and stands in its place in time", function()
			for kind, count in COUNTS do
				for order = 0, count - 1 do
					expect(CarpetShow.share(kind, order, 0, false)).toBe(0)
					expect(CarpetShow.share(kind, order, CarpetShow.UP_SECONDS, false)).toBe(1)
					local time = 0
					while time < CarpetShow.UP_SECONDS do
						local share = CarpetShow.share(kind, order, time, false)
						check(share >= -1e-9 and share <= 1.1, `{kind} {order} at {time}: {share}`)
						time += STEP
					end
				end
			end
		end)

		it("goes away for good, and never comes up again on the way", function()
			for kind, count in COUNTS do
				for order = 0, count - 1 do
					expect(CarpetShow.share(kind, order, 0, true)).toBe(1)
					expect(CarpetShow.share(kind, order, CarpetShow.DOWN_SECONDS, true)).toBe(0)
					local time, last = 0, 1
					while time < CarpetShow.DOWN_SECONDS do
						local share = CarpetShow.share(kind, order, time, true)
						check(share <= last, `{kind} {order} at {time}: {share} after {last}`)
						last = share
						time += STEP
					end
				end
			end
		end)

		it("a rope hangs between posts that stand, both ways", function()
			for order = 0, COUNTS.rope - 1 do
				local time = 0
				while time < CarpetShow.UP_SECONDS do
					if CarpetShow.share("rope", order, time, false) > 0 then
						for _, post in { order, order + 1 } do
							local up = CarpetShow.share("post", post, time, false)
							check(up > 0.85, `rope {order} at {time}: post {post} is only {up} up`)
						end
					end
					time += STEP
				end
				time = 0
				while time < CarpetShow.DOWN_SECONDS do
					if CarpetShow.share("rope", order, time, true) > 0.05 then
						local up = CarpetShow.share("post", order, time, true)
						check(up > 0.6, `rope {order} at {time}: its post is only {up} up`)
					end
					time += STEP
				end
			end
		end)

		it("nothing goes under the star's feet: it needs a second to leave", function()
			local walkedOver: { CarpetShow.Kind } = { "wall", "carpet", "post", "rope", "light" }
			for _, kind in walkedOver do
				expect(CarpetShow.share(kind, 0, 0.95, true)).toBe(1)
			end
		end)

		it("the lights come on when they stand", function()
			for order = 0, COUNTS.light - 1 do
				check(
					CarpetShow.share("light", order, CarpetShow.LIGHTS_ON, false) > 0.97,
					`light {order} is still on its way up`
				)
			end
			check(CarpetShow.LIGHTS_OFF < 0.95, "they go off before they sink")
		end)
	end)

	describe("the fans", function()
		local fans = CarpetShow.fans(CarpetShow.FANS, roller())
		-- The lot's frame looks at the carpet from the door: both ways turn round.
		local set = IslandLayout.photoSet(IslandLayout.defaults())
		local function ours(point: Spot): Spot
			return { x = -(point.x - set.mark.x), z = -(point.z - set.mark.z) }
		end

		it("as many as asked, never more than there is room for", function()
			expect(#CarpetShow.fans(CarpetShow.FEW_FANS, roller())).toBe(CarpetShow.FEW_FANS)
			expect(#fans).toBe(CarpetShow.FANS)
			expect(#CarpetShow.fans(99, roller())).toBe(CarpetShow.FANS)
			expect(#CarpetShow.fans(0, roller())).toBe(0)
		end)

		it("stand behind the ropes, inside the set, and not in each other", function()
			for index, fan in fans do
				check(math.abs(fan.x) >= ROPE_X + 1.2, `fan {index} stands in the ropes`)
				check(math.abs(fan.x) + 1 <= set.area.width / 2, `fan {index} stands outside the set`)
				check(-fan.z <= 12, `fan {index} stands past the carpet's end`)
				for other = index + 1, #fans do
					local studs = apart(fan, fans[other])
					check(studs >= 2.2, `fans {index} and {other} are {studs} studs apart`)
				end
				for _, light in LIGHTS do
					check(apart(fan, light) >= 2.2, `fan {index} stands in a light`)
				end
			end
		end)

		it("leave the star its way in and its way to the door", function()
			local way: { Spot } = {}
			for _, point in set.comes do
				table.insert(way, ours(point))
			end
			for _, point in set.goes do
				table.insert(way, ours(point))
			end
			table.insert(way, ours(DOOR))
			for index, fan in fans do
				for leg = 1, #way - 1 do
					local studs = fromLine(fan, way[leg], way[leg + 1])
					check(studs >= 3.5, `fan {index} is {studs} studs from the star's way (leg {leg})`)
				end
			end
		end)

		it("the first few already look like a crowd: both sides, a phone, a sign", function()
			local left, right = 0, 0
			local kinds: { [string]: number } = {}
			for index = 1, CarpetShow.FEW_FANS do
				local fan = fans[index]
				if fan.x < 0 then
					left += 1
				else
					right += 1
				end
				kinds[fan.kind] = (kinds[fan.kind] or 0) + 1
			end
			check(left >= 2 and right >= 2, `{left} on the left, {right} on the right`)
			check(
				(kinds.phone or 0) >= 2 and (kinds.sign or 0) >= 1 and (kinds.cheer or 0) >= 1,
				"too much alike"
			)
		end)

		it("jump off the ground, never into it, and only when there is something to see", function()
			for _, fan in fans do
				local calm, wildest = 0, 0
				local time = 0
				while time < 6 do
					for _, wild in { 0, 0.5, 1 } do
						local pose = CarpetShow.pose(fan, time, wild)
						check(pose.hop >= 0, "a fan sinks into the street")
						check(pose.left > 0 and pose.left < math.pi, `left arm at {pose.left}`)
						check(pose.right > 0 and pose.right < math.pi, `right arm at {pose.right}`)
						if wild == 0 then
							calm = math.max(calm, pose.hop)
						elseif wild == 1 then
							wildest = math.max(wildest, pose.hop)
						end
					end
					time += STEP
				end
				check(calm < 0.2, `a waiting fan jumps {calm} studs`)
				check(wildest > 0.35, `a wild fan jumps only {wildest} studs`)
			end
		end)

		it("go wild at its big move, and calm down again", function()
			expect(CarpetShow.wild(nil)).toBe(0)
			expect(CarpetShow.wild(0)).toBe(0)
			expect(CarpetShow.wild(0.5)).toBe(1)
			expect(CarpetShow.wild(3)).toBe(0)
			expect(CarpetShow.wild(60)).toBe(0)
		end)
	end)

	describe("flashes", function()
		it("never come three in a second", function()
			local roll = roller()
			for _, wild in { 0, 0.31, 1 } do
				for _ = 1, 500 do
					local gap = CarpetShow.nextFlash(10, wild, roll) - 10
					check(gap >= CarpetShow.SAFE_GAP - 1e-9 and gap <= 1.6, `{gap} s`)
				end
			end
			expect(CarpetShow.nextFlash(0, 1, function()
				return 0
			end) >= 1 / 3).toBe(true)
		end)
	end)
end
