--!strict
local TestKit = require("./TestKit")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")
local Tricheco = require("../src/shared/Creatures/GluGluTricheco")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")

local SPECIES: CreatureSpec.Species = Pellicano
local BODY: CreaturePose.Body = CreatureSpec.body(SPECIES)

type Vec = { x: number, y: number, z: number }

local function vec(values: { number }): Vec
	return { x = values[1], y = values[2], z = values[3] }
end

-- Rotates v like CFrame.Angles(pitch, yaw, roll): Rx * Ry * Rz.
local function rotate(v: Vec, pitch: number, yaw: number, roll: number): Vec
	local cz, sz = math.cos(roll), math.sin(roll)
	local x, y, z = v.x * cz - v.y * sz, v.x * sz + v.y * cz, v.z
	local cy, sy = math.cos(yaw), math.sin(yaw)
	x, z = x * cy + z * sy, -x * sy + z * cy
	local cx, sx = math.cos(pitch), math.sin(pitch)
	y, z = y * cx - z * sx, y * sx + z * cx
	return { x = x, y = y, z = z }
end

-- Height of the lowest sole corner of one foot, by forward kinematics through
-- the Hips joint and the leg joint (independent of footDip's shortcut).
local function lowestSole(pose: CreaturePose.Pose, side: string): number
	local hipsJoint = CreatureSpec.findJoint(SPECIES, "Hips")
	local legJoint = CreatureSpec.findJoint(SPECIES, `{side}Leg`)
	local foot = CreatureSpec.findPart(SPECIES, `{side}Foot`)
	assert(hipsJoint and legJoint and foot, "missing hips, leg or foot")
	local hipsPivot, legPivot = vec(hipsJoint.pivot), vec(legJoint.pivot)
	local hips, leg = pose.Hips, pose[`{side}Leg`]
	local lowest = math.huge
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			local corner = {
				x = foot.position[1] + dx * foot.size[1] / 2,
				y = foot.position[2] - foot.size[2] / 2,
				z = foot.position[3] + dz * foot.size[3] / 2,
			}
			-- Leg joint: rotate the corner around the leg pivot.
			local fromLeg = rotate(
				{ x = corner.x - legPivot.x, y = corner.y - legPivot.y, z = corner.z - legPivot.z },
				leg.pitch,
				leg.yaw,
				leg.roll
			)
			-- Hips joint: rotate around the hips pivot, then add its offset.
			local fromHips = rotate({
				x = legPivot.x - hipsPivot.x + fromLeg.x,
				y = legPivot.y - hipsPivot.y + fromLeg.y,
				z = legPivot.z - hipsPivot.z + fromLeg.z,
			}, hips.pitch, hips.yaw, hips.roll)
			lowest = math.min(lowest, hipsPivot.y + hips.y + fromHips.y)
		end
	end
	return lowest
end

-- The lowest corner of every part on one leg bone, for any species (parts
-- turned as their sheet says), through the leg joint and the Hips joint.
-- Box corners, so a little low for a rounded part: fine for a floor check.
local function lowestLeg(species: CreatureSpec.Species, pose: CreaturePose.Pose, side: string): number
	local hipsJoint = CreatureSpec.findJoint(species, "Hips")
	local legJoint = CreatureSpec.findJoint(species, `{side}Leg`)
	assert(hipsJoint and legJoint, "missing hips or leg")
	local hipsPivot, legPivot = vec(hipsJoint.pivot), vec(legJoint.pivot)
	local hips, leg = pose.Hips, pose[`{side}Leg`]
	local lowest = math.huge
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == `{side}Leg` then
			local turn = part.rotation or { 0, 0, 0 }
			for _, dx in { -1, 1 } do
				for _, dy in { -1, 1 } do
					for _, dz in { -1, 1 } do
						local offset = rotate({
							x = dx * part.size[1] / 2,
							y = dy * part.size[2] / 2,
							z = dz * part.size[3] / 2,
						}, math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
						local fromLeg = rotate({
							x = part.position[1] + offset.x - legPivot.x,
							y = part.position[2] + offset.y - legPivot.y,
							z = part.position[3] + offset.z - legPivot.z,
						}, leg.pitch, leg.yaw, leg.roll)
						local fromHips = rotate({
							x = legPivot.x - hipsPivot.x + fromLeg.x,
							y = legPivot.y - hipsPivot.y + fromLeg.y,
							z = legPivot.z - hipsPivot.z + fromLeg.z,
						}, hips.pitch, hips.yaw, hips.roll)
						lowest = math.min(lowest, hipsPivot.y + hips.y + fromHips.y)
					end
				end
			end
		end
	end
	return lowest
end

local function near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

local function isFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("newPose", function()
		it("has every shared-skeleton joint at rest", function()
			local pose = CreaturePose.newPose()
			for _, joint in CreaturePose.JOINTS do
				local p = pose[joint]
				expect(p.pitch + p.yaw + p.roll + p.x + p.y + p.z).toBe(0)
			end
		end)
	end)

	describe("snapCurve", function()
		it("starts shut, opens wide, slams shut, ends shut", function()
			expect(CreaturePose.snapCurve(0)).toBe(0)
			expect(CreaturePose.snapCurve(0.25)).toBe(1)
			expect(near(CreaturePose.snapCurve(CreaturePose.SNAP_SLAM_TIME), 0, 1e-9)).toBe(true)
			expect(CreaturePose.snapCurve(CreaturePose.SNAP_SECONDS)).toBe(0)
			expect(CreaturePose.snapCurve(-1)).toBe(0)
		end)
		it("never opens past 1 or below 0", function()
			for step = 0, 70 do
				local value = CreaturePose.snapCurve(step / 100)
				expect(value >= 0 and value <= 1).toBe(true)
			end
		end)
		it("slams fast: from wide open to shut in under 0.1 s", function()
			expect(CreaturePose.SNAP_SLAM_TIME - 0.3 < 0.1).toBe(true)
		end)
	end)

	describe("honkCurve", function()
		it("rises, holds and fades", function()
			expect(CreaturePose.honkCurve(0)).toBe(0)
			expect(CreaturePose.honkCurve(0.5)).toBe(1)
			expect(CreaturePose.honkCurve(CreaturePose.HONK_SECONDS)).toBe(0)
		end)
	end)

	describe("base", function()
		it("walks with the legs in opposite swing", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Walk", 0.1, 1, BODY)
			expect(math.abs(pose.LeftLeg.pitch) > 0.1).toBe(true)
			expect(near(pose.LeftLeg.pitch, -pose.RightLeg.pitch, 1e-9)).toBe(true)
		end)
		it("keeps the legs still when the walk amount is 0", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Walk", 0.1, 0, BODY)
			expect(pose.LeftLeg.pitch).toBe(0)
		end)
		it("spreads the wings outward on both sides while walking", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Walk", 0.3, 1, BODY)
			expect(pose.RightArm.roll > 0).toBe(true)
			expect(pose.LeftArm.roll < 0).toBe(true)
		end)
		it("sits: body drops by sitDrop and the legs swing forward", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Sit", 3, 0, BODY)
			expect(pose.Hips.y).toBe(-BODY.sitDrop)
			expect(pose.LeftLeg.pitch > 1.2).toBe(true)
			expect(pose.RightLeg.pitch > 1.2).toBe(true)
		end)
		it("clears the previous pose (no leftovers from walking)", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Walk", 0.1, 1, BODY)
			CreaturePose.base(pose, "Idle", 0.1, 0, BODY)
			expect(pose.LeftLeg.pitch).toBe(0)
			expect(pose.Hips.roll).toBe(0)
		end)
		it("keeps both soles on or above the floor through a whole waddle", function()
			local pose = CreaturePose.newPose()
			local worst = math.huge
			for _, walk in { 0.25, 0.5, 1 } do
				for step = 0, 240 do
					CreaturePose.base(pose, "Walk", step / 240, walk, BODY)
					worst = math.min(worst, lowestSole(pose, "Left"), lowestSole(pose, "Right"))
				end
			end
			if worst < -0.01 then
				error(`a sole goes {-worst} studs into the floor`)
			end
		end)
		it("does not hop: the body lifts less than 0.2 studs while walking", function()
			local pose = CreaturePose.newPose()
			for step = 0, 240 do
				CreaturePose.base(pose, "Walk", step / 240, 1, BODY)
				expect(pose.Hips.y < 0.2).toBe(true)
			end
		end)
		it("stands flat on the floor when idle or not moving", function()
			local pose = CreaturePose.newPose()
			for _, state in { "Idle", "Walk" } do
				CreaturePose.base(pose, state :: CreaturePose.State, 1.234, 0, BODY)
				expect(math.abs(lowestSole(pose, "Left")) < 1e-9).toBe(true)
				expect(math.abs(lowestSole(pose, "Right")) < 1e-9).toBe(true)
			end
		end)
		it("is the same pose for Idle and for Walk at speed 0", function()
			local idle = CreaturePose.newPose()
			local still = CreaturePose.newPose()
			CreaturePose.base(idle, "Idle", 2.5, 0, BODY)
			CreaturePose.base(still, "Walk", 2.5, 0, BODY)
			for name, joint in idle do
				local other = still[name]
				expect(joint.pitch).toBe(other.pitch)
				expect(joint.yaw).toBe(other.yaw)
				expect(joint.roll).toBe(other.roll)
				expect(joint.y).toBe(other.y)
			end
		end)
		it("never produces NaN or infinity", function()
			local pose = CreaturePose.newPose()
			for _, state in { "Idle", "Walk", "Sit" } do
				for step = 0, 200 do
					CreaturePose.base(pose, state :: CreaturePose.State, step * 0.137, 1, BODY)
					for _, joint in pose do
						for _, value in { joint.pitch, joint.yaw, joint.roll, joint.x, joint.y, joint.z } do
							expect(isFinite(value)).toBe(true)
						end
					end
				end
			end
		end)
	end)

	describe("liftFeet (blending between poses)", function()
		-- Like CreatureController: blend the pose for 0.4 s at 60 frames a
		-- second, smoothing rate 10, and return the deepest sole on the way.
		local function deepestWhileBlending(
			from: CreaturePose.State,
			to: CreaturePose.State,
			lift: boolean
		): number
			local pose = CreaturePose.newPose()
			local target = CreaturePose.newPose()
			CreaturePose.base(pose, from, 0, 0, BODY)
			local alpha = CreaturePose.smoothingAlpha(1 / 60, 10)
			local deepest = math.huge
			for frame = 1, 24 do
				CreaturePose.base(target, to, frame / 60, 0, BODY)
				CreaturePose.smooth(pose, target, alpha)
				if lift then
					CreaturePose.liftFeet(pose, BODY)
				end
				deepest = math.min(deepest, lowestSole(pose, "Left"), lowestSole(pose, "Right"))
			end
			return deepest
		end

		it("standing up from a seat dipped the feet into the floor without it", function()
			-- Studio, PR #9 re-test: about 0.12 studs, 0.3 s after standing up.
			expect(deepestWhileBlending("Sit", "Walk", false) < -0.05).toBe(true)
		end)
		it("keeps both soles on or above the floor while standing up", function()
			local deepest = deepestWhileBlending("Sit", "Walk", true)
			if deepest < -0.01 then
				error(`a sole goes {-deepest} studs into the floor while standing up`)
			end
		end)
		it("keeps both soles on or above the floor while sitting down", function()
			local deepest = deepestWhileBlending("Walk", "Sit", true)
			if deepest < -0.01 then
				error(`a sole goes {-deepest} studs into the floor while sitting down`)
			end
		end)
		-- The root is not always at standing height: on a seat it sits 0.1
		-- stud lower, and after standing up it takes about 0.25 s to rise
		-- (Studio, PR #13). `shortfall(frame)` is how far below it is.
		local function deepestWithShortfall(
			from: CreaturePose.State,
			to: CreaturePose.State,
			shortfall: (number) -> number,
			lift: boolean
		): number
			local pose = CreaturePose.newPose()
			local target = CreaturePose.newPose()
			CreaturePose.base(pose, from, 0, 0, BODY)
			local alpha = CreaturePose.smoothingAlpha(1 / 60, 10)
			local deepest = math.huge
			for frame = 1, 30 do
				local low = shortfall(frame)
				CreaturePose.base(target, to, frame / 60, 0, BODY)
				CreaturePose.smooth(pose, target, if frame <= 24 then alpha else 1)
				CreaturePose.liftFeet(pose, BODY, if lift then low else 0)
				deepest = math.min(deepest, lowestSole(pose, "Left") - low, lowestSole(pose, "Right") - low)
			end
			return deepest
		end
		-- Studio: the root stays 0.1 low for 0.25 s (15 frames), then rises.
		local function risingRoot(frame: number): number
			return if frame <= 15 then 0.1 else math.max(0, 0.1 - (frame - 15) * 0.02)
		end
		local function seatedRoot(_frame: number): number
			return 0.1
		end

		it("standing up with the root still low dipped the feet without the shortfall", function()
			-- Studio, PR #13 test: 0.10 studs for 0.25 s.
			expect(deepestWithShortfall("Sit", "Walk", risingRoot, false) < -0.05).toBe(true)
		end)
		it("keeps both soles out of the floor while the root rises after standing up", function()
			local deepest = deepestWithShortfall("Sit", "Walk", risingRoot, true)
			if deepest < -0.01 then
				error(`a sole goes {-deepest} studs into the floor while standing up`)
			end
		end)
		it("keeps both soles out of the floor while sitting down onto a lower seat", function()
			local deepest = deepestWithShortfall("Walk", "Sit", seatedRoot, true)
			if deepest < -0.01 then
				error(`a sole goes {-deepest} studs into the floor while sitting down`)
			end
		end)
		it("lifts a standing pose just enough for a low root, not more", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Idle", 0, 0, BODY)
			CreaturePose.liftFeet(pose, BODY, 0.1)
			local lowest = math.min(lowestSole(pose, "Left"), lowestSole(pose, "Right")) - 0.1
			expect(near(lowest, 0, 0.01)).toBe(true)
		end)
		it("leaves a seated pose alone on a seat lower than standing", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Sit", 0, 0, BODY)
			local before = pose.Hips.y
			CreaturePose.liftFeet(pose, BODY, 0.1)
			expect(pose.Hips.y).toBe(before)
		end)
		it("leaves a pose alone when its feet are already clear", function()
			for _, state in { "Sit", "Idle", "Walk" } do
				local pose = CreaturePose.newPose()
				for step = 0, 60 do
					CreaturePose.base(pose, state :: CreaturePose.State, step / 60, 1, BODY)
					local before = pose.Hips.y
					CreaturePose.liftFeet(pose, BODY)
					if math.abs(pose.Hips.y - before) > 1e-9 then
						error(`{state} moved the body by {pose.Hips.y - before}`)
					end
				end
			end
		end)
	end)

	describe("footDip", function()
		it("is 0 for a leg straight down", function()
			expect(CreaturePose.footDip(BODY, 0, 0)).toBe(0)
		end)
		it("grows when a long toe swings back, and a raised hip cancels it", function()
			local body = table.clone(BODY)
			body.toeReach = 1.2
			local dip = CreaturePose.footDip(body, -0.55, 0)
			expect(dip > 0.2).toBe(true)
			expect(CreaturePose.footDip(body, -0.55, dip)).toBe(0)
		end)
	end)

	describe("overlay", function()
		it("opens the beak wide in the middle of a Snap", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Snap", 0.25)
			expect(near(out.Mouth.pitch, 0.75, 1e-9)).toBe(true)
		end)
		it("flares the wings on the slam", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Snap", CreaturePose.SNAP_SLAM_TIME + 0.01)
			expect(out.RightArm.roll > 0.3).toBe(true)
			expect(out.LeftArm.roll < -0.3).toBe(true)
		end)
		it("spreads the wings wide during a Honk", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Honk", 0.5)
			expect(out.RightArm.roll > 0.9).toBe(true)
			expect(out.Mouth.pitch > 0.4).toBe(true)
		end)
		it("copies the base pose when no action or a finished one plays", function()
			local base = CreaturePose.newPose()
			CreaturePose.base(base, "Walk", 0.4, 1, BODY)
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, nil, 0)
			expect(out.LeftLeg.pitch).toBe(base.LeftLeg.pitch)
			CreaturePose.overlay(out, base, "Snap", 5)
			expect(out.Mouth.pitch).toBe(base.Mouth.pitch)
		end)
		it("never changes the base pose", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Honk", 0.5)
			expect(base.Mouth.pitch).toBe(0)
			expect(base.RightArm.roll).toBe(0)
		end)
	end)

	describe("Stellina's Kiss and StarPose (D-081)", function()
		local STELLINA: CreatureSpec.Species = Stellina
		local STELLINA_BODY = CreatureSpec.body(STELLINA)

		it("has a Shades joint for her heart sunglasses, under the head", function()
			expect(table.find(CreaturePose.JOINTS, "Shades") ~= nil).toBe(true)
			expect(CreatureSpec.SKELETON.Shades).toBe("Head")
		end)

		it("plays exactly the actions a sheet's gags can name", function()
			expect(CreaturePose.ACTIONS).toEqual(CreatureSpec.ACTIONS)
		end)

		it("kissCurve: glove to the lips, then thrown, then back", function()
			local lips, throw = CreaturePose.kissCurve(0)
			expect(lips + throw).toBe(0)
			lips, throw = CreaturePose.kissCurve(0.35)
			expect(lips).toBe(1)
			expect(throw).toBe(0)
			lips, throw = CreaturePose.kissCurve(0.7)
			expect(lips).toBe(0)
			expect(throw).toBe(1)
			lips, throw = CreaturePose.kissCurve(CreaturePose.KISS_SECONDS)
			expect(lips + throw).toBe(0)
			lips, throw = CreaturePose.kissCurve(-0.1)
			expect(lips + throw).toBe(0)
		end)

		it("kissCurve stays between 0 and 1 and moves smoothly (no pops)", function()
			local lastLips, lastThrow = CreaturePose.kissCurve(0)
			for step = 1, 240 do
				local lips, throw = CreaturePose.kissCurve(step / 200)
				expect(lips >= 0 and lips <= 1 and throw >= 0 and throw <= 1).toBe(true)
				expect(math.abs(lips - lastLips) < 0.12 and math.abs(throw - lastThrow) < 0.12).toBe(true)
				lastLips, lastThrow = lips, throw
			end
		end)

		it("throws the kiss at its moment: the hearts fly as the glove leaves the lips", function()
			local lips, throw = CreaturePose.kissCurve(CreaturePose.KISS_BLOW_TIME)
			expect(lips > 0 and throw > 0).toBe(true)
			expect(CreaturePose.hitTime("Kiss")).toBe(CreaturePose.KISS_BLOW_TIME)
		end)

		it("starPoseCurve: strikes the pose, then peeks over the shades and back", function()
			local pose, peek = CreaturePose.starPoseCurve(0)
			expect(pose + peek).toBe(0)
			pose, peek = CreaturePose.starPoseCurve(CreaturePose.STARPOSE_HIT_TIME)
			expect(pose).toBe(1)
			expect(peek).toBe(0) -- the shades stay on for the landing
			pose, peek = CreaturePose.starPoseCurve(CreaturePose.STARPOSE_WINK_TIME + 0.2)
			expect(pose).toBe(1)
			expect(peek).toBe(1)
			pose, peek = CreaturePose.starPoseCurve(1.9)
			expect(peek).toBe(0) -- shades back up before the pose lets go
			pose, peek = CreaturePose.starPoseCurve(CreaturePose.STARPOSE_SECONDS)
			expect(pose + peek).toBe(0)
		end)

		it("starPoseCurve stays between 0 and 1 and moves smoothly", function()
			local lastPose, lastPeek = CreaturePose.starPoseCurve(0)
			for step = 1, 300 do
				local pose, peek = CreaturePose.starPoseCurve(step / 100)
				expect(pose >= 0 and pose <= 1 and peek >= 0 and peek <= 1).toBe(true)
				expect(math.abs(pose - lastPose) < 0.15 and math.abs(peek - lastPeek) < 0.15).toBe(true)
				lastPose, lastPeek = pose, peek
			end
		end)

		it("Kiss: the glove goes up to her lips, which pucker, then reaches out to you", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Kiss", 0.4)
			expect(out.RightArm.roll > 1).toBe(true) -- up and across
			expect(out.Mouth.z < -0.05).toBe(true) -- the pucker pushes the lips out
			CreaturePose.overlay(out, base, "Kiss", 0.7)
			expect(out.RightArm.pitch < -1).toBe(true) -- forward, toward you (-Z)
			expect(out.LeftArm.pitch < 0).toBe(true) -- the signed photo held out too
		end)

		it("Kiss and StarPose: she looks at you, not around the room", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			base.Head.yaw = 0.4 -- the idle look-around, at its furthest
			for step = 30, 85, 5 do
				CreaturePose.overlay(out, base, "Kiss", step / 100)
				expect(near(out.Head.yaw, 0, 1e-9)).toBe(true)
			end
			CreaturePose.overlay(out, base, "StarPose", 1.2)
			expect(near(out.Head.yaw, 0, 1e-9)).toBe(true)
			-- And back to where she was looking, without a jump at the end.
			CreaturePose.overlay(out, base, "Kiss", CreaturePose.KISS_SECONDS - 0.001)
			expect(near(out.Head.yaw, 0.4, 0.001)).toBe(true)
			CreaturePose.overlay(out, base, "StarPose", CreaturePose.STARPOSE_SECONDS - 0.001)
			expect(near(out.Head.yaw, 0.4, 0.001)).toBe(true)
		end)

		it("StarPose: one arm up, one on the hip, then the shades slide down", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "StarPose", 0.5)
			expect(out.RightArm.roll > 0.5).toBe(true)
			expect(out.LeftArm.roll > 0.5).toBe(true) -- a left arm turned +roll swings down
			expect(out.Shades.y).toBe(0)
			CreaturePose.overlay(out, base, "StarPose", 1.2)
			expect(out.Shades.y < -0.25).toBe(true) -- down her nose
			expect(out.Shades.z < 0).toBe(true) -- and out from her face, so it never cuts in
			expect(out.Head.pitch < 0).toBe(true) -- chin down, to look over them
		end)

		it("peeks exactly as the v02 model's clearance test did (D-087)", function()
			-- CFrame.new(0, -0.3, -0.15) * CFrame.Angles(math.rad(-20), 0, 0) at the
			-- full peek. The model's frames clear her face down to a 0.35 slide
			-- and touch her top lip at 0.4.
			expect(CreaturePose.PEEK_SLIDE >= 0.3 and CreaturePose.PEEK_SLIDE <= 0.35).toBe(true)
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			local deepest = 0
			for step = 0, 260 do
				CreaturePose.overlay(out, base, "StarPose", step / 100)
				local shades = out.Shades
				deepest = math.min(deepest, shades.y)
				if shades.y < 0 then -- the slide, the push out and the tilt move as one
					expect(near(shades.z / shades.y, CreaturePose.PEEK_OUT / CreaturePose.PEEK_SLIDE, 1e-9)).toBe(
						true
					)
					expect(
						near(shades.pitch / shades.y, CreaturePose.PEEK_TILT / CreaturePose.PEEK_SLIDE, 1e-9)
					).toBe(true)
				end
				expect(shades.x == 0 and shades.yaw == 0 and shades.roll == 0).toBe(true)
			end
			expect(near(deepest, -CreaturePose.PEEK_SLIDE, 1e-9)).toBe(true) -- all the way, never past it
			CreaturePose.overlay(out, base, "StarPose", 1.2) -- held from the wink to 1.6 s
			expect(near(out.Shades.y, -0.3, 1e-9)).toBe(true)
			expect(near(out.Shades.z, -0.15, 1e-9)).toBe(true)
			expect(near(out.Shades.pitch, -math.rad(20), 1e-9)).toBe(true) -- the frames' top tips forward
		end)

		it("keeps her wide-set heels on or above the floor through both", function()
			local base = CreaturePose.newPose()
			CreaturePose.base(base, "Idle", 0, 0, STELLINA_BODY)
			expect(near(lowestLeg(STELLINA, base, "Left"), 0, 0.05)).toBe(true)
			local out = CreaturePose.newPose()
			local worst = math.huge
			for _, action in { "Kiss", "StarPose" } do
				for step = 0, 260 do
					CreaturePose.overlay(out, base, action, step / 100)
					worst =
						math.min(worst, lowestLeg(STELLINA, out, "Left"), lowestLeg(STELLINA, out, "Right"))
				end
			end
			if worst < lowestLeg(STELLINA, base, "Left") - 0.01 then
				error(`a heel goes {-worst} studs into the floor`)
			end
		end)

		it("moves nothing on the Pellicano's own actions but what it did before", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			for _, action in { "Snap", "Honk" } do
				for step = 0, 140 do
					CreaturePose.overlay(out, base, action, step / 100)
					expect(out.Shades.y).toBe(0)
					expect(out.Mouth.z).toBe(0)
				end
			end
		end)

		it("never changes the base pose", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "Kiss", 0.7)
			CreaturePose.overlay(out, base, "StarPose", 1.2)
			for _, joint in base do
				expect(joint.pitch + joint.yaw + joint.roll + joint.x + joint.y + joint.z).toBe(0)
			end
		end)

		it("never produces NaN or infinity", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			for _, action in { "Kiss", "StarPose" } do
				for step = -10, 300 do
					CreaturePose.overlay(out, base, action, step * 0.0137)
					for _, joint in out do
						for _, value in { joint.pitch, joint.yaw, joint.roll, joint.x, joint.y, joint.z } do
							expect(isFinite(value)).toBe(true)
						end
					end
				end
			end
		end)
	end)

	describe("Glu Glu Tricheco's Brrr and BrainFreeze (D-090)", function()
		local TRICHECO: CreatureSpec.Species = Tricheco
		local TRICHECO_BODY = CreatureSpec.body(TRICHECO)
		local GULP = CreaturePose.FREEZE_GULP_TIME
		local FROZEN = GULP + CreaturePose.FREEZE_UP -- the paddles land on its temples
		local MIDWAY = GULP + CreaturePose.FREEZE_UP / 2 -- the arms' middle key

		-- Turns v by `angle` about a unit axis: Rodrigues' formula on a vector
		-- (turnAbout builds matrices, so this checks it another way).
		local function aboutAxis(v: Vec, axis: { number }, angle: number): Vec
			local length = math.sqrt(axis[1] ^ 2 + axis[2] ^ 2 + axis[3] ^ 2)
			local x, y, z = axis[1] / length, axis[2] / length, axis[3] / length
			local c, s = math.cos(angle), math.sin(angle)
			local dot = x * v.x + y * v.y + z * v.z
			return {
				x = v.x * c + (y * v.z - z * v.y) * s + x * dot * (1 - c),
				y = v.y * c + (z * v.x - x * v.z) * s + y * dot * (1 - c),
				z = v.z * c + (x * v.y - y * v.x) * s + z * dot * (1 - c),
			}
		end

		-- Where the model's paddle tip is in model space with this pose, the
		-- body at rest: `side` -1 = left, 1 = right (Tricheco_specs_v01.json).
		local function paddleTip(pose: CreaturePose.Pose, side: number): Vec
			local arm = if side < 0 then pose.LeftArm else pose.RightArm
			local shoulder = { x = 1.72 * side, y = 3.9, z = -0.25 }
			local tip = { x = 2.192 * side, y = 2.301, z = -2.299 }
			local turned = rotate(
				{ x = tip.x - shoulder.x, y = tip.y - shoulder.y, z = tip.z - shoulder.z },
				arm.pitch,
				arm.yaw,
				arm.roll
			)
			return { x = shoulder.x + turned.x, y = shoulder.y + turned.y, z = shoulder.z + turned.z }
		end

		local function expectNear(got: Vec, wanted: { number }, tolerance: number)
			if
				not (
					near(got.x, wanted[1], tolerance)
					and near(got.y, wanted[2], tolerance)
					and near(got.z, wanted[3], tolerance)
				)
			then
				error(`at {got.x}, {got.y}, {got.z}, not within {tolerance} of {table.concat(wanted, ", ")}`)
			end
		end

		it("brrrCurve: on at its moment, held, then it warms up", function()
			expect(CreaturePose.brrrCurve(0)).toBe(0)
			expect(CreaturePose.brrrCurve(CreaturePose.BRRR_HIT_TIME)).toBe(1)
			expect(CreaturePose.brrrCurve(1)).toBe(1)
			expect(CreaturePose.brrrCurve(CreaturePose.BRRR_SECONDS)).toBe(0)
			expect(CreaturePose.brrrCurve(-1)).toBe(0)
		end)

		it("brainFreezeCurve: slurp, gulp, paddles up, frozen, thaw, paddles down", function()
			local slurp, arms, shiver = CreaturePose.brainFreezeCurve(0)
			expect(slurp + arms + shiver).toBe(0)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(0.5)
			expect(slurp).toBe(1)
			expect(arms + shiver).toBe(0)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(GULP) -- gone: GLU GLU!
			expect(slurp + arms + shiver).toBe(0)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(FROZEN)
			expect(slurp).toBe(0)
			expect(arms).toBe(1)
			expect(shiver).toBe(1)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(CreaturePose.FREEZE_THAW_TIME - 0.01)
			expect(arms).toBe(1)
			expect(shiver).toBe(1)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(CreaturePose.FREEZE_THAW_TIME)
			expect(shiver).toBe(0) -- the cap is gone, so it stops shivering
			slurp, arms, shiver =
				CreaturePose.brainFreezeCurve(CreaturePose.FREEZE_THAW_TIME + CreaturePose.FREEZE_DOWN)
			expect(near(arms, 0, 1e-9)).toBe(true)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(CreaturePose.FREEZE_SECONDS)
			expect(slurp + arms + shiver).toBe(0)
			slurp, arms, shiver = CreaturePose.brainFreezeCurve(-0.1)
			expect(slurp + arms + shiver).toBe(0)
		end)

		it("both curves stay between 0 and 1 and move smoothly (no pops)", function()
			local lastBrrr = CreaturePose.brrrCurve(0)
			local lastSlurp, lastArms = CreaturePose.brainFreezeCurve(0)
			for step = 1, 600 do
				local time = step / 200
				local brrr = CreaturePose.brrrCurve(time)
				local slurp, arms = CreaturePose.brainFreezeCurve(time)
				for _, value in { brrr, slurp, arms } do
					expect(value >= 0 and value <= 1).toBe(true)
				end
				expect(math.abs(brrr - lastBrrr) < 0.12).toBe(true)
				expect(math.abs(slurp - lastSlurp) < 0.12 and math.abs(arms - lastArms) < 0.12).toBe(true)
				lastBrrr, lastSlurp, lastArms = brrr, slurp, arms
			end
		end)

		it("turnAbout turns a joint about an axis after the turn it already has", function()
			local axes = { { 0.415, -0.408, 0.813 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { -2, 3, 0.5 } }
			local v = { x = 0.3, y = -1.2, z = -2 }
			for _, axis in axes do
				for _, own in { { 0, 0, 0 }, { 0.3, -0.2, 0.5 }, { -1.1, 1.2, 2.5 } } do
					for degrees = -360, 360, 15 do
						local joint =
							{ pitch = own[1], yaw = own[2], roll = own[3], x = 0.1, y = 0.2, z = 0.3 }
						local wanted = aboutAxis(rotate(v, own[1], own[2], own[3]), axis, math.rad(degrees))
						CreaturePose.turnAbout(joint, axis[1], axis[2], axis[3], math.rad(degrees))
						local got = rotate(v, joint.pitch, joint.yaw, joint.roll)
						expectNear(got, { wanted.x, wanted.y, wanted.z }, 1e-6)
						-- Only the turn changes, never the offset.
						expect(joint.x == 0.1 and joint.y == 0.2 and joint.z == 0.3).toBe(true)
					end
				end
			end
		end)

		it("turnAbout with no axis or no angle leaves the joint's turn alone", function()
			local joint = { pitch = 0.3, yaw = -0.2, roll = 0.5, x = 0, y = 0, z = 0 }
			CreaturePose.turnAbout(joint, 0, 0, 0, 1)
			expect(joint.pitch == 0.3 and joint.yaw == -0.2 and joint.roll == 0.5).toBe(true)
			CreaturePose.turnAbout(joint, 0, 1, 0, 0)
			expect(near(joint.pitch, 0.3, 1e-9) and near(joint.yaw, -0.2, 1e-9)).toBe(true)
			expect(near(joint.roll, 0.5, 1e-9)).toBe(true)
		end)

		it("hits the model's arm keys: straight out at the middle, then on its temples", function()
			-- The tip of each paddle at the model's keys (TRICHECO-GAMEREADY.md): -103.8 and
			-- +152.4 (= -207.6) degrees about each arm's axis.
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "BrainFreeze", GULP)
			expectNear(paddleTip(out, -1), { -2.192, 2.301, -2.299 }, 0.001) -- still on the cup
			CreaturePose.overlay(out, base, "BrainFreeze", MIDWAY)
			expectNear(paddleTip(out, -1), { -4.303, 4.439, -0.148 }, 0.01)
			expectNear(paddleTip(out, 1), { 4.303, 4.439, -0.148 }, 0.01)
			CreaturePose.overlay(out, base, "BrainFreeze", FROZEN)
			expectNear(paddleTip(out, -1), { -1.259, 6.464, -0.685 }, 0.01)
			expectNear(paddleTip(out, 1), { 1.259, 6.464, -0.685 }, 0.01)
		end)

		it("keeps the paddles out of its face, up and back down (the short way goes through it)", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			for step = 0, 280 do
				CreaturePose.overlay(out, base, "BrainFreeze", step / 100)
				for _, side in { -1, 1 } do
					-- The muzzle and the head are inside 1.25 studs of the middle.
					local tip = paddleTip(out, side)
					if tip.x * side < 1.25 then
						error(`the paddle is {tip.x * side} from the middle at {step / 100} s`)
					end
				end
			end
			-- The check can fail: the short way, +152.4 degrees, goes through.
			local axis = CreaturePose.FREEZE_ARM_AXIS
			local closest = math.huge
			for step = 0, 100 do
				CreaturePose.overlay(out, base, nil, 0)
				CreaturePose.turnAbout(out.LeftArm, axis[1], axis[2], axis[3], math.rad(152.4) * step / 100)
				closest = math.min(closest, -paddleTip(out, -1).x)
			end
			expect(closest < 0.8).toBe(true)
		end)

		it("looks straight ahead while its paddles are on its temples, jolted back, shivering", function()
			local base = CreaturePose.newPose()
			base.Head.yaw = 0.12 -- it was looking around
			base.Head.pitch = 0.05
			base.Neck.pitch = 0.06
			local out = CreaturePose.newPose()
			local widest = 0
			for step = 0, 90 do
				CreaturePose.overlay(out, base, "BrainFreeze", FROZEN + step / 100)
				widest = math.max(widest, math.abs(out.Head.yaw))
				expect(near(out.Head.pitch, CreaturePose.FREEZE_HEAD_JOLT, 1e-9)).toBe(true)
				expect(out.Neck.pitch).toBe(0)
			end
			expect(widest > math.rad(1) and widest <= CreaturePose.FREEZE_SHIVER + 1e-9).toBe(true)
			-- And back to looking around once it has thawed.
			CreaturePose.overlay(out, base, "BrainFreeze", CreaturePose.FREEZE_SECONDS - 0.05)
			expect(near(out.Head.yaw, 0.12, 1e-9)).toBe(true)
		end)

		it("leans into its straws to slurp, and shivers with its shoulders up in the Brrr", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			CreaturePose.overlay(out, base, "BrainFreeze", 0.5)
			expect(out.Spine.pitch < 0 and out.Head.pitch < 0).toBe(true)
			CreaturePose.overlay(out, base, "Brrr", 0.5)
			expect(out.Spine.y > 0.1).toBe(true)
			local left, right = 0, 0
			for step = 0, 50 do
				CreaturePose.overlay(out, base, "Brrr", 0.3 + step / 100)
				left = math.min(left, out.Head.roll)
				right = math.max(right, out.Head.roll)
			end
			expect(left < -0.03 and right > 0.03).toBe(true) -- side to side
		end)

		it("keeps its flippers on or above the floor through both", function()
			local base = CreaturePose.newPose()
			CreaturePose.base(base, "Idle", 0, 0, TRICHECO_BODY)
			expect(near(lowestLeg(TRICHECO, base, "Left"), 0, 0.01)).toBe(true)
			local out = CreaturePose.newPose()
			for _, action in { "Brrr", "BrainFreeze" } do
				for step = 0, 280 do
					CreaturePose.overlay(out, base, action, step / 100)
					expect(lowestLeg(TRICHECO, out, "Left") > -0.01).toBe(true)
					expect(lowestLeg(TRICHECO, out, "Right") > -0.01).toBe(true)
				end
			end
		end)

		it("never changes the base pose and never produces NaN, on top of any pose", function()
			local base = CreaturePose.newPose()
			local out = CreaturePose.newPose()
			for _, state in { "Idle", "Walk", "Sit" } do
				for step = -10, 300 do
					local time = step * 0.0137
					CreaturePose.base(base, state :: CreaturePose.State, time, 1, TRICHECO_BODY)
					local yaw, roll = base.Head.yaw, base.LeftArm.roll
					for _, action in { "Brrr", "BrainFreeze" } do
						CreaturePose.overlay(out, base, action, time)
						for _, joint in out do
							for _, value in { joint.pitch, joint.yaw, joint.roll, joint.x, joint.y, joint.z } do
								expect(isFinite(value)).toBe(true)
							end
						end
					end
					expect(base.Head.yaw == yaw and base.LeftArm.roll == roll).toBe(true)
				end
			end
		end)

		it("moves less around its slushies: small steps, a short look around, its arms in", function()
			expect(TRICHECO_BODY.carries).toBe(true)
			expect(BODY.carries).toBe(false)
			expect(CreatureSpec.body(Stellina :: CreatureSpec.Species).carries).toBe(false)
			local mine, other = CreaturePose.newPose(), CreaturePose.newPose()
			local yaw, lift = 0, 0
			for step = 0, 1500 do
				local time = step / 50
				CreaturePose.base(mine, "Idle", time, 0, TRICHECO_BODY)
				yaw = math.max(yaw, math.abs(mine.Head.yaw))
				CreaturePose.base(mine, "Walk", time, 1, TRICHECO_BODY)
				CreaturePose.base(other, "Walk", time, 1, BODY)
				lift = math.max(lift, mine.Hips.y)
				expect(math.abs(mine.LeftLeg.pitch) <= math.abs(other.LeftLeg.pitch)).toBe(true)
				expect(math.abs(mine.RightArm.roll) <= 0.15).toBe(true)
				expect(lowestLeg(TRICHECO, mine, "Left") > -0.01).toBe(true)
				expect(lowestLeg(TRICHECO, mine, "Right") > -0.01).toBe(true)
			end
			expect(yaw > 0.1 and yaw < 0.13).toBe(true)
			expect(lift < 0.25).toBe(true)
		end)

		it("sits on its rump as it stands: its flippers don't swing up like legs", function()
			local pose = CreaturePose.newPose()
			CreaturePose.base(pose, "Sit", 3, 0, TRICHECO_BODY)
			expect(pose.LeftLeg.pitch > 0 and pose.LeftLeg.pitch < 0.3).toBe(true)
			expect(near(pose.Hips.y, 0, 1e-9)).toBe(true)
			CreaturePose.base(pose, "Sit", 3, 0, BODY)
			expect(pose.LeftLeg.pitch > 1).toBe(true) -- the Pellicano's still do
		end)
	end)

	describe("key poses and arms that carry (D-094)", function()
		-- Where a joint's turn takes a direction.
		local function turned(joint: CreaturePose.JointPose, direction: Vec): Vec
			return rotate(direction, joint.pitch, joint.yaw, joint.roll)
		end
		local function key(x: number, y: number, z: number, degrees: number): CreaturePose.Key
			return { x = x, y = y, z = z, angle = math.rad(degrees) }
		end
		local function angleBetween(a: Vec, b: Vec): number
			return math.deg(math.acos(math.clamp(a.x * b.x + a.y * b.y + a.z * b.z, -1, 1)))
		end
		local UP = { x = 0, y = 1, z = 0 }

		it("turnBetween starts at one key, ends at the other, and goes there evenly", function()
			local from, to = key(1, 0, 0, 30), key(1, 0, 0, 110)
			for step = 0, 4 do
				local joint = CreaturePose.newPose().LeftArm
				CreaturePose.turnBetween(joint, from, to, step / 4)
				expect(near(angleBetween(turned(joint, UP), UP), 30 + 20 * step, 1e-4)).toBe(true)
			end
		end)

		it("turnBetween takes the short way between turns about different axes", function()
			-- The fox's left arm, from its shrug to the hanky at its eye.
			local from, to = CreaturePose.MAH_SHRUG.LeftArm, CreaturePose.MAH_SNIFFLE.LeftArm
			local last: Vec? = nil
			local total = 0
			for step = 0, 40 do
				local joint = CreaturePose.newPose().LeftArm
				CreaturePose.turnBetween(joint, from, to, step / 40)
				local down = turned(joint, { x = 0, y = -1, z = 0 }) -- along the hanging arm
				if last then
					total += angleBetween(last, down)
				end
				last = down
			end
			local first = CreaturePose.newPose().LeftArm
			CreaturePose.turnBetween(first, from, to, 0)
			local straight = angleBetween(turned(first, { x = 0, y = -1, z = 0 }), last :: Vec)
			expect(total < 120 and total >= straight - 1e-3).toBe(true)
			-- The same turn written the other way round is the same place.
			local joint, other = CreaturePose.newPose().LeftArm, CreaturePose.newPose().LeftArm
			CreaturePose.turnBetween(joint, from, to, 0.5)
			CreaturePose.turnBetween(other, from, key(-to.x, -to.y, -to.z, 360 - math.deg(to.angle)), 0.5)
			expect(angleBetween(turned(joint, UP), turned(other, UP)) < 1e-3).toBe(true)
		end)

		it("raises an arm for each snack it carries, first the right one, and keeps it still", function()
			local body = CreatureSpec.body(Volpe :: CreatureSpec.Species)
			for _, state in { "Idle", "Walk", "Sit" } :: { CreaturePose.State } do
				for snacks = 0, 2 do
					local early = CreaturePose.base(CreaturePose.newPose(), state, 0.4, 1, body, snacks)
					local late = CreaturePose.base(CreaturePose.newPose(), state, 0.9, 1, body, snacks)
					local habits = body.habits
					local carry = if habits then habits.carry else nil
					assert(carry)
					for index, name in { "RightArm", "LeftArm" } do
						local arm = early[name]
						if index <= snacks then
							expect(arm).toEqual(late[name])
							-- Exactly its turn: GuestNpcs leans the snack back by
							-- the same one, so it stands up straight.
							local turn = carry[index]
							local wanted = CreaturePose.newPose().LeftArm
							CreaturePose.turnAbout(
								wanted,
								turn.axis[1],
								turn.axis[2],
								turn.axis[3],
								math.rad(turn.degrees)
							)
							expect(angleBetween(turned(arm, UP), turned(wanted, UP)) < 1e-3).toBe(true)
							expect(turn.bone).toBe(name)
						elseif state == "Walk" then
							expect(arm.roll ~= late[name].roll).toBe(true)
						end
					end
				end
			end
		end)

		it("leaves a creature with no habits as it was, whatever it carries", function()
			for _, sheet in { Pellicano, Stellina, Tricheco } do
				local body = CreatureSpec.body(sheet :: CreatureSpec.Species)
				for _, state in { "Idle", "Walk", "Sit" } :: { CreaturePose.State } do
					local plain = CreaturePose.base(CreaturePose.newPose(), state, 0.7, 1, body)
					local carrying = CreaturePose.base(CreaturePose.newPose(), state, 0.7, 1, body, 2)
					expect(carrying).toEqual(plain)
				end
			end
		end)
	end)

	describe("smooth", function()
		it("alpha 1 jumps to the target, alpha 0 stays", function()
			local current = CreaturePose.newPose()
			local target = CreaturePose.newPose()
			target.Head.yaw = 1
			CreaturePose.smooth(current, target, 0)
			expect(current.Head.yaw).toBe(0)
			CreaturePose.smooth(current, target, 1)
			expect(current.Head.yaw).toBe(1)
		end)
		it("moves part of the way for alpha in between", function()
			local current = CreaturePose.newPose()
			local target = CreaturePose.newPose()
			target.Hips.y = -0.6
			CreaturePose.smooth(current, target, 0.5)
			expect(near(current.Hips.y, -0.3, 1e-9)).toBe(true)
		end)
		it("smoothingAlpha is 0 for no time and near 1 for a long frame", function()
			expect(CreaturePose.smoothingAlpha(0, 10)).toBe(0)
			expect(CreaturePose.smoothingAlpha(1, 10) > 0.99).toBe(true)
			expect(CreaturePose.smoothingAlpha(-1, 10)).toBe(0)
		end)
	end)

	describe("actions", function()
		it("parses the server attribute", function()
			local name, serial = CreaturePose.parseAction("Snap:12")
			expect(name).toBe("Snap")
			expect(serial).toBe(12)
		end)
		it("rejects unknown or malformed values", function()
			expect((CreaturePose.parseAction("Dance:1"))).toBeNil()
			expect((CreaturePose.parseAction("Snap"))).toBeNil()
			expect((CreaturePose.parseAction("Snap:-1"))).toBeNil()
			expect((CreaturePose.parseAction(7))).toBeNil()
			expect((CreaturePose.parseAction(nil))).toBeNil()
		end)
		it("parses Stellina's actions too (D-081)", function()
			expect((CreaturePose.parseAction("Kiss:3"))).toBe("Kiss")
			expect((CreaturePose.parseAction("StarPose:4"))).toBe("StarPose")
		end)
		it("parses the walrus's actions too (D-090)", function()
			expect((CreaturePose.parseAction("Brrr:5"))).toBe("Brrr")
			expect((CreaturePose.parseAction("BrainFreeze:6"))).toBe("BrainFreeze")
		end)
		it("parses the Rares' and the Epics' actions too (D-094, D-096)", function()
			for index, action in
				{ "Blink", "Occhio", "Tiptoe", "PlayDead", "Review", "Mah", "Posters", "Hop" }
			do
				local name, serial = CreaturePose.parseAction(`{action}:{index}`)
				expect(name).toBe(action)
				expect(serial).toBe(index)
			end
		end)
		it("knows how long each action lasts", function()
			expect(CreaturePose.actionSeconds("Snap")).toBe(CreaturePose.SNAP_SECONDS)
			expect(CreaturePose.actionSeconds("Honk")).toBe(CreaturePose.HONK_SECONDS)
			expect(CreaturePose.actionSeconds("Kiss")).toBe(CreaturePose.KISS_SECONDS)
			expect(CreaturePose.actionSeconds("StarPose")).toBe(CreaturePose.STARPOSE_SECONDS)
			expect(CreaturePose.actionSeconds("Brrr")).toBe(CreaturePose.BRRR_SECONDS)
			expect(CreaturePose.actionSeconds("BrainFreeze")).toBe(CreaturePose.FREEZE_SECONDS)
			expect(CreaturePose.actionSeconds("Blink")).toBe(CreaturePose.BLINK_SECONDS)
			expect(CreaturePose.actionSeconds("Occhio")).toBe(CreaturePose.OCCHIO_SECONDS)
			expect(CreaturePose.actionSeconds("Tiptoe")).toBe(CreaturePose.TIPTOE_SECONDS)
			expect(CreaturePose.actionSeconds("PlayDead")).toBe(CreaturePose.DEAD_SECONDS)
			expect(CreaturePose.actionSeconds("Review")).toBe(CreaturePose.REVIEW_SECONDS)
			expect(CreaturePose.actionSeconds("Mah")).toBe(CreaturePose.MAH_SECONDS)
			expect(CreaturePose.actionSeconds("Posters")).toBe(CreaturePose.POSTERS_SECONDS)
			expect(CreaturePose.actionSeconds("Hop")).toBe(CreaturePose.HOP_SECONDS)
			expect(CreaturePose.actionSeconds(nil)).toBe(0)
		end)
		it("knows each action's moment: the slam, the thrown kiss, the pose landing", function()
			expect(CreaturePose.hitTime("Snap")).toBe(CreaturePose.SNAP_SLAM_TIME)
			expect(CreaturePose.hitTime("Honk")).toBe(0) -- the honk starts at once
			expect(CreaturePose.hitTime("StarPose")).toBe(CreaturePose.STARPOSE_HIT_TIME)
			expect(CreaturePose.hitTime("Brrr")).toBe(CreaturePose.BRRR_HIT_TIME)
			expect(CreaturePose.hitTime("BrainFreeze")).toBe(CreaturePose.FREEZE_GULP_TIME) -- the last gulp
			for _, action in CreaturePose.ACTIONS do
				local hit = CreaturePose.hitTime(action)
				expect(hit >= 0 and hit < CreaturePose.actionSeconds(action)).toBe(true)
			end
			expect(CreaturePose.hitTime(nil)).toBe(0)
		end)
	end)
end
