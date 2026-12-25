--!strict
-- Occhio Occhio Tarsio, one of the first two Rares (D-094): its sheet, its
-- game-ready model's numbers, and its two moments, the hop of its glasses at
-- the door and OCCHIO!, when they spring off its face and show how tiny its
-- real eyes are.
local TestKit = require("./TestKit")
local CreatureKit = require("./CreatureKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Tarsio = require("../src/shared/Creatures/OcchioOcchioTarsio")

local ROOT = CreatureSpec.ROOT
local near = CreatureKit.near

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: CreatureKit.Species = Tarsio
	local gags = CreatureSpec.gagsOf(species)

	CreatureKit.sheet(t, species, {
		id = "OcchioOcchioTarsio",
		displayName = "Occhio Occhio Tarsio",
		rarity = "Rare",
		tall = { 4.5, 5.6 },
		wide = 3.1,
		version = "v02",
		-- docs/creatures/TARSIO-GAMEREADY.md.
		bones = {
			Hips = { ROOT, { 0, 1.35, 0 } },
			Spine = { "Hips", { 0, 1.8, 0 } },
			Neck = { "Spine", { 0, 2.45, -0.05 } },
			Head = { "Neck", { 0, 2.6, -0.1 } },
			Mouth = { "Head", { 0, 3.0, -0.7 } },
			Glasses = { "Head", { 0, 3.72, -1.093 } },
			LeftArm = { "Spine", { -0.72, 2.25, -0.1 } },
			RightArm = { "Spine", { 0.72, 2.25, -0.1 } },
			LeftLeg = { "Hips", { -0.42, 1.25, 0.05 } },
			RightLeg = { "Hips", { 0.42, 1.25, 0.05 } },
			Tail = { "Hips", { 0, 1.5, 0.6 } },
		},
		points = {
			BeakTip = "Mouth",
			AboveHead = "Head",
			ChestFx = "Spine",
			GlassesFx = "Glasses",
			Palm = "RightHand",
			LeftPalm = "LeftHand",
		},
	})

	-- The middle of a part, posed.
	local function middle(name: string, pose: CreaturePose.Pose): { number }
		local part = CreatureSpec.findPart(species, name)
		assert(part, name)
		return CreatureKit.posed(species, pose, CreatureSpec.boneOf(species, name), part.position)
	end
	-- How far, seen from the front, a lens is from covering a real eye: below
	-- 0 while any of the eye is behind it. Both are discs that face front.
	local function uncovered(lens: string, eye: string, pose: CreaturePose.Pose): number
		local lensPart, eyePart = CreatureSpec.findPart(species, lens), CreatureSpec.findPart(species, eye)
		assert(lensPart and eyePart, "no lens or eye")
		local a, b = middle(lens, pose), middle(eye, pose)
		local apart = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
		return apart - lensPart.size[2] / 2 - eyePart.size[2] / 2
	end

	describe("OCCHIO! (D-094)", function()
		it("hops its glasses at the door without a word, then OCCHIO! in the red of its lens", function()
			expect(gags.arrival.action).toBe("Blink")
			expect(gags.arrival.text).toBe("")
			expect(gags.arrival.cues).toBeNil()
			expect(gags.served.action).toBe("Occhio")
			expect(gags.served.text).toBe("OCCHIO!")
			local lens = CreatureSpec.findPart(species, "LeftLens")
			assert(lens, "no lens")
			expect(gags.served.color).toBe(lens.color)
			expect(gags.served.atYou).toBe(true) -- the glasses jump at you
		end)

		it("holds up the snack line for less than a second", function()
			expect(CreaturePose.actionSeconds("Occhio") < 1).toBe(true)
		end)

		it("pops red and cyan the moment the glasses are out", function()
			local cues = CreatureSpec.cuesOf(gags.served)
			expect(#cues).toBe(1)
			expect(cues[1].at).toBe(CreaturePose.OCCHIO_HIT_TIME)
			expect(cues[1].effect).toBe("pop3d")
			expect(cues[1].point).toBe("GlassesFx")
		end)

		it("hides its real eyes behind its lenses at rest, all of them", function()
			local pose = CreaturePose.newPose()
			for _, side in { "Left", "Right" } do
				local lens = CreatureSpec.findPart(species, `{side}Lens`)
				local eye = CreatureSpec.findPart(species, `{side}Eye`)
				assert(lens and eye)
				expect(uncovered(`{side}Lens`, `{side}Eye`, pose) < -eye.size[2]).toBe(true)
				expect(lens.position[3] < eye.position[3]).toBe(true) -- in front of them
			end
		end)

		it("shows them, tiny, for half a second while the glasses are out", function()
			for step = 0, 50 do
				local pose = CreatureKit.acting(species, "Occhio", 0.14 + step / 100)
				for _, lens in { "LeftLens", "RightLens" } do
					for _, eye in { "LeftEye", "RightEye" } do
						expect(uncovered(lens, eye, pose) > 0).toBe(true)
					end
				end
			end
			local real, cartoon =
				CreatureSpec.findPart(species, "LeftEye"), CreatureSpec.findPart(species, "LeftLensEye")
			assert(real and cartoon)
			expect(real.size[2] < cartoon.size[2] * 0.6).toBe(true)
		end)

		it("never pushes the glasses into its face, out or back", function()
			for _, action in { "Blink", "Occhio" } :: { CreaturePose.Action } do
				for step = 0, 100 do
					local pose = CreatureKit.acting(species, action, step / 100)
					expect(pose.Glasses.z <= 1e-9 and pose.Glasses.y >= -1e-9).toBe(true)
				end
			end
		end)

		it("puts them back on its face before it is over", function()
			local pose = CreatureKit.acting(species, "Occhio", CreaturePose.OCCHIO_LAND_TIME)
			for _, value in pose.Glasses :: any do
				expect(near(value, 0, 1e-9)).toBe(true)
			end
			expect(CreaturePose.OCCHIO_LAND_TIME < CreaturePose.OCCHIO_SECONDS).toBe(true)
		end)

		it("reaches the model's key: 0.9 to its right, 0.55 up, 1.3 out", function()
			-- docs/creatures/TARSIO-GAMEREADY.md; a little past it as they bounce.
			local out = CreaturePose.occhioCurve(CreaturePose.OCCHIO_HIT_TIME)
			expect(near(out, 1, 1e-9)).toBe(true)
			local pose = CreatureKit.acting(species, "Occhio", CreaturePose.OCCHIO_HIT_TIME)
			expect(near(pose.Glasses.x, 0.9, 1e-6)).toBe(true)
			expect(near(pose.Glasses.y, 0.55, 1e-6)).toBe(true)
			expect(near(pose.Glasses.z, -1.3, 1e-6)).toBe(true)
			expect(near(pose.Glasses.yaw, math.rad(24), 1e-6)).toBe(true)
			expect(near(pose.Glasses.roll, math.rad(-12), 1e-6)).toBe(true)
		end)

		it("throws its arms up beside its head and jumps off the floor, once", function()
			local pose = CreatureKit.acting(species, "Occhio", 0.18)
			for _, side in { "Left", "Right" } do
				local shoulder = CreatureSpec.findJoint(species, `{side}Arm`)
				assert(shoulder)
				expect(middle(`{side}Hand`, pose)[2] > shoulder.pivot[2] + 1).toBe(true)
			end
			expect(CreatureKit.lowest(species, pose) > 0.25).toBe(true)
			for step = 36, 95 do
				local _, _, hop = CreaturePose.occhioCurve(step / 100)
				expect(hop).toBe(0)
			end
		end)

		it("moves smoothly: no part of either gag jumps", function()
			CreatureKit.checkCurve(CreaturePose.BLINK_SECONDS, CreaturePose.blinkCurve, 0, 1, 0.09)
			for index = 1, 3 do
				CreatureKit.checkCurve(CreaturePose.OCCHIO_SECONDS, function(time)
					return (select(index, CreaturePose.occhioCurve(time)))
				end, 0, 1.15, 0.2)
			end
		end)

		it("hops its glasses twice at the door, the second time half as high", function()
			expect(near(CreaturePose.blinkCurve(CreaturePose.BLINK_HIT_TIME), 1, 1e-9)).toBe(true)
			expect(near(CreaturePose.blinkCurve(0.4), 0, 1e-9)).toBe(true) -- on its face between them
			expect(near(CreaturePose.blinkCurve(0.6), 0.5, 1e-9)).toBe(true)
			local pose = CreatureKit.acting(species, "Blink", CreaturePose.BLINK_HIT_TIME)
			expect(near(pose.Glasses.y, CreaturePose.BLINK_UP, 1e-9)).toBe(true)
		end)
	end)

	describe("the tarsier with its snacks and in its seat (D-094)", function()
		it("holds each snack out on a hand, clear of its glasses, belly, legs and feet", function()
			for _, pose in CreatureKit.carrying(species, 2) do
				for _, side in { "Right", "Left" } do
					local palm = if side == "Right" then "Palm" else "LeftPalm"
					for _, name in CreatureKit.inSnack(species, pose, palm, 0.05) do
						-- Its own arm under it, and a corner of its boxy
						-- stand-in head: the model's is round.
						expect(name == `{side}Arm` or name == "Head").toBe(true)
					end
				end
			end
		end)

		it("keeps an arm with a snack still, and one without it moving", function()
			local body = CreatureSpec.body(species)
			local one = CreaturePose.base(CreaturePose.newPose(), "Walk", 0.3, 1, body, 1)
			local later = CreaturePose.base(CreaturePose.newPose(), "Walk", 0.5, 1, body, 1)
			expect(one.RightArm).toEqual(later.RightArm)
			expect(one.LeftArm.roll == later.LeftArm.roll).toBe(false)
		end)

		it("drops its jaw to munch, and swings its tail out of the backrest", function()
			local body = CreatureSpec.body(species)
			local sitting = CreaturePose.base(CreaturePose.newPose(), "Sit", 0.2, 0, body)
			expect(sitting.Mouth.pitch < -0.1).toBe(true) -- its lower muzzle, down
			expect(middle("TailUp", sitting)[1] > 1).toBe(true) -- beside it, on its right
			for _, time in { 0, 1.1, 2.2, 3.3 } do -- its tail wags a little
				local pose = CreaturePose.base(CreaturePose.newPose(), "Sit", time, 0, body)
				expect(CreatureKit.inBackrest(species, pose, 0.1)).toEqual({})
			end
			-- And as it stands it would go through.
			expect(#CreatureKit.inBackrest(species, CreaturePose.newPose(), 0.1) > 0).toBe(true)
		end)
	end)
end
