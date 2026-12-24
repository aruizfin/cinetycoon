--!strict
local TestKit = require("./TestKit")
local CrowdReactions = require("../src/shared/Logic/CrowdReactions")

type Pose = CrowdReactions.Pose
type Act = CrowdReactions.Act

local FIELDS = {
	"lift",
	"lean",
	"sway",
	"headPitch",
	"headTurn",
	"headTilt",
	"rightUp",
	"leftUp",
	"rightOut",
	"leftOut",
}
local TIMED: { Act } = { "laugh", "gasp", "boo", "aww", "cheer", "wake", "spill", "lost" }
local MOMENT_KINDS = { "laugh", "gasp", "boo", "aww", "cheer" }

-- The most a pose may turn a joint, and lift a guest: past this a seated
-- guest's arm goes through their head or the seat.
local MAX_ANGLE = math.rad(160)
local MAX_LIFT = 0.5

local function poseAt(act: Act, t: number, mirror: boolean?, from: number?): Pose
	local pose = CrowdReactions.rest()
	CrowdReactions.pose(act, t, pose, mirror, from)
	return pose
end

local function isRest(pose: Pose): boolean
	for _, field in FIELDS do
		if (pose :: any)[field] ~= 0 then
			return false
		end
	end
	return true
end

local function largest(pose: Pose): number
	local most = 0
	for _, field in FIELDS do
		most = math.max(most, math.abs((pose :: any)[field]))
	end
	return most
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("CrowdReactions poses", function()
		it("start and end at rest", function()
			for _, act in TIMED do
				expect(isRest(poseAt(act, 0))).toBe(true)
				expect(isRest(poseAt(act, -0.5))).toBe(true)
				expect(isRest(poseAt(act, CrowdReactions.SECONDS[act]))).toBe(true)
				expect(isRest(poseAt(act, CrowdReactions.SECONDS[act] + 3))).toBe(true)
				expect(CrowdReactions.over(act, CrowdReactions.SECONDS[act])).toBe(true)
				expect(CrowdReactions.over(act, CrowdReactions.SECONDS[act] - 0.01)).toBe(false)
			end
		end)

		it("move in the middle", function()
			for _, act in TIMED do
				expect(largest(poseAt(act, CrowdReactions.SECONDS[act] * 0.4)) > math.rad(5)).toBe(true)
			end
		end)

		it("stay within what a seated body can do", function()
			for _, act in TIMED do
				for step = 0, 100 do
					local pose = poseAt(act, CrowdReactions.SECONDS[act] * step / 100, step % 2 == 0, 3)
					expect(math.abs(pose.lift) <= MAX_LIFT).toBe(true)
					for _, field in FIELDS do
						if field ~= "lift" then
							expect(math.abs((pose :: any)[field]) <= MAX_ANGLE).toBe(true)
						end
					end
				end
			end
			for step = 0, 100 do
				local pose = poseAt("doze", step * 0.3)
				expect(math.abs(pose.lift) <= MAX_LIFT).toBe(true)
				expect(largest(pose) <= MAX_ANGLE).toBe(true)
			end
		end)

		it("move without jumps (fast, but never from one frame to the next)", function()
			-- Sampled 600 times a second: a smooth move, however quick, turns
			-- a joint less than 3 degrees a step (1,800 a second); a jump
			-- would show here at any step.
			local step = 1 / 600
			for _, act in TIMED do
				-- From just after 0: a wake starts from its doze pose, not at rest.
				local t0 = step
				local previous = poseAt(act, t0, false, 4)
				while t0 < CrowdReactions.SECONDS[act] + step do
					t0 += step
					local pose = poseAt(act, t0, false, 4)
					for _, field in FIELDS do
						local jump = math.abs((pose :: any)[field] - (previous :: any)[field])
						local limit = if field == "lift" then 0.03 else math.rad(3)
						if jump > limit then
							error(`{act} {field} jumps {jump} at {t0}`)
						end
					end
					previous = pose
				end
			end
		end)

		it("dozes off slowly and stays asleep", function()
			expect(isRest(poseAt("doze", 0))).toBe(true)
			local nodding = poseAt("doze", CrowdReactions.DOZE_IN_SECONDS / 2)
			local asleep = poseAt("doze", 20)
			expect(asleep.headPitch < 0).toBe(true) -- chin on the chest
			expect(math.abs(nodding.headPitch) < math.abs(asleep.headPitch)).toBe(true)
			expect(CrowdReactions.over("doze", 1000)).toBe(false)
		end)

		it("wakes from where the doze was", function()
			local asleep = poseAt("doze", 6)
			local waking = poseAt("wake", 0.001, false, 6)
			for _, field in FIELDS do
				local gap = math.abs((waking :: any)[field] - (asleep :: any)[field])
				expect(gap < 0.02).toBe(true)
			end
			-- ...and is wide awake (arms out) soon after.
			expect(poseAt("wake", 0.3, false, 6).rightOut > math.rad(30)).toBe(true)
		end)

		it("eases a doze out when its film ends", function()
			expect(CrowdReactions.dozeLeft(0)).toBe(1)
			expect(CrowdReactions.dozeLeft(CrowdReactions.DOZE_OUT_SECONDS)).toBe(0)
			local half = CrowdReactions.dozeLeft(CrowdReactions.DOZE_OUT_SECONDS / 2)
			expect(half > 0 and half < 1).toBe(true)
			local pose = poseAt("doze", 10)
			CrowdReactions.scale(pose, 0)
			expect(largest(pose)).toBe(0)
		end)

		it("mirrors a spill for a guest with the popcorn in the left hand", function()
			local right = poseAt("spill", 0.3)
			local left = poseAt("spill", 0.3, true)
			expect(left.leftUp).toBe(right.rightUp)
			expect(left.rightUp).toBe(right.leftUp)
			expect(left.leftOut).toBe(right.rightOut)
			expect(left.rightOut).toBe(right.leftOut)
			expect(left.sway).toBe(-right.sway)
			expect(left.headTurn).toBe(-right.headTurn)
			expect(left.headTilt).toBe(-right.headTilt)
			expect(left.lean).toBe(right.lean)
			expect(left.lift).toBe(right.lift)
		end)

		it("fills a pose in place (no new tables each frame)", function()
			local pose = CrowdReactions.rest()
			CrowdReactions.pose("cheer", 0.5, pose)
			expect(pose.rightUp > math.rad(90)).toBe(true) -- arms up
			CrowdReactions.pose("cheer", 5, pose)
			expect(isRest(pose)).toBe(true)
		end)
	end)

	describe("CrowdReactions seeing the screen", function()
		-- A screen 40 studs wide, its picture facing -z, its middle 30
		-- studs up the room (+z) from a guest at the origin.
		local function seen(lookX: number, lookZ: number, dx: number?, dz: number?): boolean
			return CrowdReactions.sees(dx or 0, dz or 30, lookX, lookZ, 0, -1, 20)
		end
		local function turned(degrees: number): (number, number)
			return math.sin(math.rad(degrees)), math.cos(math.rad(degrees))
		end

		it("sees a screen in front, and turned a little toward one end", function()
			expect(seen(0, 1)).toBe(true)
			expect(seen(turned(50))).toBe(true)
			-- 30 studs off to one side, facing up the room: the near end is ahead.
			expect(seen(0, 1, 30, 30)).toBe(true)
		end)

		it("can't see it facing sideways across the room, or the wall behind", function()
			expect(seen(1, 0)).toBe(false)
			expect(seen(-1, 0)).toBe(false)
			expect(seen(0, -1)).toBe(false)
			expect(seen(turned(150))).toBe(false)
		end)

		it("can't see it sitting right in front of it, facing along it", function()
			-- 11 studs in front, near one end, facing the far end (16 degrees off
			-- the way they face, but seen edge on).
			expect(CrowdReactions.sees(-17, 11, -1, 0, 0, -1, 20)).toBe(false)
			expect(CrowdReactions.sees(-17, 11, 0, 1, 0, -1, 20)).toBe(true)
		end)

		it("counts the ends of a wide screen, not just its middle", function()
			-- Facing 65 degrees off the middle: past SEE_DEGREES from it, but
			-- the near end of the picture is within it.
			local x, z = turned(65)
			expect(CrowdReactions.sees(0, 30, x, z, 0, -1, 0)).toBe(false)
			expect(seen(x, z)).toBe(true)
			-- A seat in a straight row, 10 studs past the picture's end.
			expect(CrowdReactions.sees(-30, 20, 0, 1, 0, -1, 20)).toBe(true)
			-- A picture along the other axis: in front, then sideways to it.
			expect(CrowdReactions.sees(30, 0, 1, 0, -1, 0, 20)).toBe(true)
			expect(CrowdReactions.sees(30, 0, 0, 1, -1, 0, 20)).toBe(false)
		end)

		it("can't see the back of a picture", function()
			expect(CrowdReactions.sees(0, 30, 0, 1, 0, 1, 20)).toBe(false)
		end)

		it("takes directions of any length, and never sees with no way to face", function()
			expect(CrowdReactions.sees(0, 30, 0, 5, 0, -3, 20)).toBe(true)
			expect(CrowdReactions.sees(0, 30, 7, 0, 0, -0.5, 20)).toBe(false)
			expect(CrowdReactions.sees(0, 30, 0, 0, 0, -1, 20)).toBe(false)
			expect(CrowdReactions.sees(0, 30, 0, 1, 0, 0, 20)).toBe(false)
			-- On the picture's middle, facing it: it fills the view.
			expect(CrowdReactions.sees(0, 0, 0, 1, 0, -1, 20)).toBe(true)
		end)
	end)

	describe("CrowdReactions picks", function()
		it("gives chances from 0 to 1, the same each time, spread evenly", function()
			local sum = 0
			local count = 4000
			for guestId = 1, count do
				local chance = CrowdReactions.chance(guestId, 12345, 1)
				expect(chance >= 0 and chance < 1).toBe(true)
				expect(CrowdReactions.chance(guestId, 12345, 1)).toBe(chance)
				sum += chance
			end
			expect(math.abs(sum / count - 0.5) < 0.03).toBe(true)
			expect(CrowdReactions.chance(1, 12345, 1) ~= CrowdReactions.chance(1, 12345, 2)).toBe(true)
			expect(CrowdReactions.chance(1, 12345, 1) ~= CrowdReactions.chance(1, 12346, 1)).toBe(true)
		end)

		it("takes odd ids and seeds (negative, fractions, huge)", function()
			for _, guestId in { -5, 0, 2.5, 2 ^ 40, -(2 ^ 33) } do
				local chance = CrowdReactions.chance(guestId, -77, 3)
				expect(chance >= 0 and chance < 1).toBe(true)
			end
			local seed = CrowdReactions.seedFor(2 ^ 45, -3)
			expect(seed >= 0 and seed < 2 ^ 32 and seed == math.floor(seed)).toBe(true)
		end)

		it("gives each show on each screen its own seed", function()
			local seen: { [number]: boolean } = {}
			local clashes = 0
			for screenId = 1, 20 do
				for show = 1000, 1050 do
					local seed = CrowdReactions.seedFor(screenId, show)
					if seen[seed] then
						clashes += 1
					end
					seen[seed] = true
				end
			end
			expect(clashes).toBe(0)
		end)

		it("has about the planned share of the audience react", function()
			local count = 4000
			for _, kind in MOMENT_KINDS do
				local reacting = 0
				for guestId = 1, count do
					if CrowdReactions.reacts(kind, guestId, 987654, 2) then
						reacting += 1
					end
				end
				local share = reacting / count
				expect(math.abs(share - CrowdReactions.SHARE[kind]) < 0.04).toBe(true)
			end
			expect(CrowdReactions.reacts("snore", 1, 1, 1)).toBe(false) -- unknown kind: nobody
		end)

		it("picks different guests for different moments", function()
			local same = 0
			for guestId = 1, 1000 do
				if
					CrowdReactions.reacts("laugh", guestId, 55, 1)
					== CrowdReactions.reacts("laugh", guestId, 55, 2)
				then
					same += 1
				end
			end
			-- Independent picks at 70%: about 0.7^2 + 0.3^2 = 58% agree.
			expect(same > 500 and same < 660).toBe(true)
		end)

		it("starts each guest a little late, at most MAX_DELAY", function()
			local latest = 0
			for guestId = 1, 500 do
				local delay = CrowdReactions.delay(guestId, 31, 1)
				expect(delay >= 0 and delay <= CrowdReactions.MAX_DELAY).toBe(true)
				latest = math.max(latest, delay)
			end
			expect(latest > CrowdReactions.MAX_DELAY * 0.9).toBe(true)
		end)

		it("says short words that fit over a head", function()
			local acts: { Act } = { "laugh", "gasp", "boo", "aww", "cheer", "wake", "spill", "lost", "doze" }
			local rare = 0
			for _, act in acts do
				for guestId = 1, 200 do
					local word = CrowdReactions.word(act, guestId, 4242, 1)
					expect(#word > 0 and #word <= 11).toBe(true)
					expect(CrowdReactions.word(act, guestId, 4242, 1)).toBe(word)
					if word == CrowdReactions.RARE_WORDS[act] then
						rare += 1
					end
				end
			end
			-- Five acts have a rare word, about one time in RARE_ONE_IN.
			local expected = 5 * 200 / CrowdReactions.RARE_ONE_IN
			expect(rare > expected * 0.6 and rare < expected * 1.4).toBe(true)
			for act, words in CrowdReactions.WORDS do
				for _, word in words do
					expect(#word <= 11).toBe(true)
				end
				local odd = CrowdReactions.RARE_WORDS[act]
				if odd then
					expect(#odd <= 11).toBe(true)
				end
			end
		end)

		it("gives the words over one audience different words", function()
			for _, act in { "laugh", "gasp", "boo", "aww", "cheer" } :: { Act } do
				for seed = 1, 50 do
					local said: { [string]: boolean } = {}
					local plain = 0
					for nth = 0, #CrowdReactions.WORDS[act] - 1 do
						-- Guests 1000+: high ids whose rare word can still turn up.
						local word = CrowdReactions.word(act, 1000 + nth, seed, 2, nth)
						if word ~= CrowdReactions.RARE_WORDS[act] then
							plain += 1
							if said[word] then
								error(`{act}: "{word}" twice over one audience (seed {seed})`)
							end
							said[word] = true
						end
					end
					expect(plain > 0).toBe(true)
				end
			end
		end)

		it("says the odd word at most once a moment, as often as before", function()
			local odd, moments = 0, 0
			for _, act in { "laugh", "gasp", "boo", "aww", "cheer" } :: { Act } do
				for seed = 1, 400 do
					moments += 1
					local said = 0
					for nth = 0, 2 do
						if
							CrowdReactions.word(act, 7 + nth, seed, 3, nth) == CrowdReactions.RARE_WORDS[act]
						then
							said += 1
						end
					end
					if said > 1 then
						error(`{act}: {said} odd words in one moment (seed {seed})`)
					end
					odd += said
				end
			end
			-- Three words a moment, each odd one time in RARE_ONE_IN.
			local expected = moments * 3 / CrowdReactions.RARE_ONE_IN
			expect(odd > expected * 0.8 and odd < expected * 1.2).toBe(true)
		end)

		it("picks the same dozers whatever order the guests come in", function()
			local guests = { 41, 7, 13, 99, 2, 58, 77, 31 }
			local backwards = table.clone(guests)
			table.sort(backwards, function(a, b)
				return a > b
			end)
			local first = CrowdReactions.dozers(guests, 2, 777)
			expect(#first).toBe(2)
			expect(CrowdReactions.dozers(backwards, 2, 777)).toEqual(first)
			expect(first[1] ~= first[2]).toBe(true)
			for _, guestId in first do
				expect(table.find(guests, guestId) ~= nil).toBe(true)
			end
			expect(#CrowdReactions.dozers({}, 1, 777)).toBe(0)
			expect(#CrowdReactions.dozers({ 5 }, 3, 777)).toBe(1)
			-- The list given is left as it was.
			expect(guests).toEqual({ 41, 7, 13, 99, 2, 58, 77, 31 })
		end)

		it("picks other dozers for another show", function()
			local guests: { number } = {}
			for guestId = 1, 30 do
				table.insert(guests, guestId)
			end
			local picks: { [number]: boolean } = {}
			for show = 1, 10 do
				picks[CrowdReactions.dozers(guests, 1, CrowdReactions.seedFor(3, show))[1]] = true
			end
			local different = 0
			for _ in picks do
				different += 1
			end
			expect(different >= 5).toBe(true)
		end)

		it("throws kernels up and out over the lap, the same on every client", function()
			local velocities = CrowdReactions.kernelVelocities(CrowdReactions.KERNELS, 2024)
			expect(#velocities).toBe(CrowdReactions.KERNELS)
			expect(CrowdReactions.kernelVelocities(CrowdReactions.KERNELS, 2024)).toEqual(velocities)
			for _, velocity in velocities do
				expect(velocity.y >= 24 and velocity.y <= 34).toBe(true)
				local side = math.sqrt(velocity.x ^ 2 + (velocity.z + 2.5) ^ 2)
				expect(side >= 3 - 1e-9 and side <= 8 + 1e-9).toBe(true)
			end
			expect(#CrowdReactions.kernelVelocities(CrowdReactions.KERNELS_LOW, 1)).toBe(
				CrowdReactions.KERNELS_LOW
			)
			expect(CrowdReactions.KERNELS_LOW < CrowdReactions.KERNELS).toBe(true)
		end)
	end)
end
