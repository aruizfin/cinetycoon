--!strict
-- Bu Bu Opossum, one of the first two Rares (D-094): its sheet, its
-- game-ready model's numbers with the second texture of its play-dead face,
-- and its two moments, the tiptoe at the door and BU!, when it plays dead.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureKit = require("./CreatureKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Opossum = require("../src/shared/Creatures/BuBuOpossum")

local ROOT = CreatureSpec.ROOT
local near = CreatureKit.near

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: CreatureKit.Species = Opossum
	local gags = CreatureSpec.gagsOf(species)

	CreatureKit.sheet(t, species, {
		id = "BuBuOpossum",
		displayName = "Bu Bu Opossum",
		rarity = "Rare",
		tall = { 4, 5.2 },
		wide = 3.1,
		version = "v02",
		-- docs/creatures/OPOSSUM-GAMEREADY.md.
		bones = {
			Hips = { ROOT, { 0, 1.176, 0 } },
			Spine = { "Hips", { 0, 1.68, 0 } },
			Neck = { "Spine", { 0, 2.912, -0.224 } },
			Head = { "Neck", { 0, 3.192, -0.336 } },
			Mouth = { "Head", { 0, 2.968, -1.624 } },
			LeftArm = { "Spine", { -0.694, 2.576, -0.504 } },
			RightArm = { "Spine", { 0.694, 2.576, -0.504 } },
			LeftLeg = { "Hips", { -0.47, 1.008, 0.056 } },
			RightLeg = { "Hips", { 0.47, 1.008, 0.056 } },
			Tail = { "Hips", { 0, 1.12, 0.896 } },
		},
		points = {
			BeakTip = "Mouth",
			AboveHead = "Head",
			ChestFx = "Spine",
			Palm = "RightHand",
			LeftPalm = "LeftHand",
		},
		faces = { "DeadFace" },
	})

	-- The middle of a part, posed.
	local function middle(name: string, pose: CreaturePose.Pose): { number }
		local part = CreatureSpec.findPart(species, name)
		assert(part, name)
		return CreatureKit.posed(species, pose, CreatureSpec.boneOf(species, name), part.position)
	end

	describe("BU! (D-094)", function()
		it("sneaks in on tiptoe without a word, then BU!, and you gave it the fright", function()
			expect(gags.arrival.action).toBe("Tiptoe")
			expect(gags.arrival.text).toBe("")
			expect(gags.served.action).toBe("PlayDead")
			expect(gags.served.text).toBe("BU!")
			expect(gags.served.atYou).toBe(true)
		end)

		it("glances over its left shoulder, then its right, as it sneaks in", function()
			local _, left = CreaturePose.tiptoeCurve(0.5)
			local _, right = CreaturePose.tiptoeCurve(1.1)
			expect(near(left, 1, 1e-9) and near(right, -1, 1e-9)).toBe(true)
			expect(CreatureKit.acting(species, "Tiptoe", 0.5).Head.yaw > 0.3).toBe(true)
			expect(CreatureKit.acting(species, "Tiptoe", 1.1).Head.yaw < -0.3).toBe(true)
		end)

		it("cues its face, its popcorn and its ghost when the pose does", function()
			local cues = CreatureSpec.cuesOf(gags.served)
			expect(#cues).toBe(3)
			expect(cues[1].at).toBe(CreaturePose.DEAD_DOWN_TIME) -- it hits the floor
			expect(cues[1].effect).toBe("popcorn")
			expect(cues[1].point).toBe("ChestFx") -- out of its box
			expect(cues[1].sound ~= nil).toBe(true) -- a thud
			expect(cues[2].effect).toBe("ghost")
			expect(cues[2].point).toBe("BeakTip")
			expect(cues[2].at > cues[1].at and cues[2].at < CreaturePose.DEAD_UP_TIME - 0.4).toBe(true)
			expect(cues[3].at).toBe(CreaturePose.DEAD_UP_TIME)
		end)

		it("wears its X eyes only while it plays dead, stand-in and model alike", function()
			for _, name in { "DeadFace", "DeadLeftEye1", "DeadRightEye2", "DeadTongue" } do
				for _, time in { -1, 0, 0.37, 1.2, 1.6 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBe(true)
				end
				for _, time in { 0.38, 0.8, 1.19 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBeNil()
				end
			end
			-- Its own face never hides: the X eyes go over it.
			expect(CreatureSpec.hiddenAt(species, gags.served, 0.8).LeftEye).toBeNil()
		end)

		it("has its second texture fetched at join, so the first play-dead face is there in time", function()
			local ready = CreatureKit.withIds(species, true)
			expect(CreatureSpec.textureIds({ ready })).toEqual({ 102, 201 })
			expect(CreatureSpec.faceAttribute("DeadFace")).toBe("Face_DeadFace")
		end)

		it("lies flat on its back with its legs in the air", function()
			local pose = CreatureKit.acting(species, "PlayDead", 0.8)
			local head, hips = middle("Head", pose), middle("Hips", pose)
			expect(head[2] < 1.8 and hips[2] < 1.2).toBe(true) -- down on the floor (3.5 and 1 standing)
			for _, side in { "Left", "Right" } do
				expect(middle(`{side}Foot`, pose)[2] > hips[2] + 0.5).toBe(true)
			end
			-- Its belly faces the ceiling: the popcorn's box is over its middle.
			expect(middle("Box", pose)[2] > middle("Spine", pose)[2] + 0.8).toBe(true)
		end)

		it("falls in about a quarter of a second and never through the floor", function()
			expect(CreaturePose.DEAD_DOWN_TIME - CreaturePose.DEAD_HIT_TIME < 0.3).toBe(true)
			for step = 0, 160 do
				local pose = CreatureKit.acting(species, "PlayDead", step / 100)
				-- The stand-in's boxes stick out a little where the model is round.
				if CreatureKit.lowest(species, pose) < -0.15 then
					error(`{CreatureKit.lowest(species, pose)} at {step / 100} s`)
				end
			end
			-- And without the lift measured on the model it would.
			local pose = CreatureKit.acting(species, "PlayDead", 0.3)
			local _, fall = CreaturePose.playDeadCurve(0.3)
			pose.Hips.y -= CreaturePose.deadLift(fall)
			expect(CreatureKit.lowest(species, pose) < -0.3).toBe(true)
		end)

		it("deadLift goes through each tenth measured on the model, in straight lines", function()
			local lifts = CreaturePose.DEAD_LIFT
			for index, lift in lifts do
				expect(near(CreaturePose.deadLift((index - 1) / (#lifts - 1)), lift, 1e-9)).toBe(true)
			end
			expect(near(CreaturePose.deadLift(0.45), (lifts[5] + lifts[6]) / 2, 1e-9)).toBe(true)
			expect(CreaturePose.deadLift(-1)).toBe(lifts[1])
			expect(near(CreaturePose.deadLift(2), lifts[#lifts], 1e-9)).toBe(true)
		end)

		it("is back on its feet when it is over, as if nothing happened", function()
			local after = CreatureKit.acting(species, "PlayDead", CreaturePose.DEAD_BACK_TIME)
			local body = CreatureSpec.body(species)
			local still =
				CreaturePose.base(CreaturePose.newPose(), "Idle", CreaturePose.DEAD_BACK_TIME, 0, body)
			for name, joint in after do
				for key, value in joint :: any do
					expect(near(value, (still[name] :: any)[key], 1e-6)).toBe(true)
				end
			end
			expect(CreaturePose.DEAD_BACK_TIME < CreaturePose.DEAD_SECONDS).toBe(true)
		end)

		it("moves smoothly: no part of either gag jumps", function()
			for index = 1, 2 do
				CreatureKit.checkCurve(CreaturePose.TIPTOE_SECONDS, function(time)
					return (select(index, CreaturePose.tiptoeCurve(time)))
				end, -1, 1, 0.13)
				CreatureKit.checkCurve(CreaturePose.DEAD_SECONDS, function(time)
					return (select(index, CreaturePose.playDeadCurve(time)))
				end, 0, 1, 0.2)
			end
		end)
	end)

	describe("the opossum's popcorn and its snacks (D-094)", function()
		it("never lets go of its box: standing, walking and sitting its arms stay still", function()
			local body = CreatureSpec.body(species)
			for _, state in { "Idle", "Walk", "Sit" } :: { CreaturePose.State } do
				for step = 0, 40 do
					local pose = CreaturePose.base(CreaturePose.newPose(), state, step / 7, 1, body)
					for _, name in { "LeftArm", "RightArm" } do
						for _, value in pose[name] :: any do
							expect(value).toBe(0)
						end
					end
				end
			end
		end)

		it("buys popcorn like anyone, and isn't drawn with a second box", function()
			local habits = species.habits
			assert(habits)
			-- A snack of the menu, by its id.
			local menu = string.match(fs.readFile("src/shared/Config.luau"), "\nlocal SnackItems.-\n}") or ""
			expect(string.find(menu, `id = "{habits.holds}"`, 1, true) ~= nil).toBe(true)
			expect(CreatureSpec.carried(habits, { "Popcorn" })).toEqual({})
			expect(CreatureSpec.carried(habits, { "Popcorn", "Soda" })).toEqual({ "Soda" })
			expect(CreatureSpec.carried(habits, { "Nachos", "Soda" })).toEqual({ "Nachos", "Soda" })
		end)

		it("balances its first snack on its head, between its ears", function()
			local top = CreatureKit.point(species, "Palm")
			local crown = CreatureSpec.findPart(species, "Nape")
			assert(crown)
			expect(near(top[1], 0, 1e-9)).toBe(true)
			expect(near(top[2], crown.position[2] + crown.size[2] / 2, 0.05)).toBe(true) -- on it, not in it
			for _, pose in CreatureKit.carrying(species, 2) do
				for _, name in CreatureKit.inSnack(species, pose, "Palm", 0.12) do
					error(`its first snack goes through its {name}`)
				end
			end
		end)

		it("holds its second in the curl of its tail, as real opossums do", function()
			local spot = CreatureKit.point(species, "LeftPalm")
			local low, high =
				CreatureKit.boxOf(species, { "Tail", "Ticket2", "Ticket3", "Ticket4", "Ticket5" })
			expect(spot[3] > low[3] + 0.5 and spot[3] < high[3] - 0.5).toBe(true)
			expect(spot[2] < high[2] - 1).toBe(true) -- the hook closes over it
			-- Its hands are only spots: never seen.
			for _, name in { "RightHand", "LeftHand" } do
				local hand = CreatureSpec.findPart(species, name)
				assert(hand)
				expect(hand.hidden).toBe(true)
			end
		end)

		it("dips its snout to munch, and swings its tail out of the backrest", function()
			local body = CreatureSpec.body(species)
			local sitting = CreaturePose.base(CreaturePose.newPose(), "Sit", 0.2, 0, body)
			local chewing = CreaturePose.base(CreaturePose.newPose(), "Sit", 3, 0, body)
			expect(sitting.Mouth.pitch < -0.1).toBe(true)
			expect(chewing.Mouth.pitch).toBe(0) -- a bite now and then
			for _, time in { 0, 1.1, 2.2, 3.3 } do -- its tail wags a little
				local pose = CreaturePose.base(CreaturePose.newPose(), "Sit", time, 0, body)
				expect(CreatureKit.inBackrest(species, pose, 0.1)).toEqual({})
			end
			expect(#CreatureKit.inBackrest(species, CreaturePose.newPose(), 0.02) > 0).toBe(true)
		end)
	end)
end
