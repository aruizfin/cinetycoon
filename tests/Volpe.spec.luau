--!strict
-- Mah Mah Volpe, the first Epic (D-094): its sheet, its game-ready model's
-- numbers with its three props, and its two moments, the notes it takes at
-- the door ("HMM...") and MAH!, whose second beat gives it away: the notepad
-- it drops has five stars, and it sniffles into a hanky.
local TestKit = require("./TestKit")
local CreatureKit = require("./CreatureKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")

local ROOT = CreatureSpec.ROOT
local near = CreatureKit.near

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: CreatureKit.Species = Volpe
	local gags = CreatureSpec.gagsOf(species)
	local mesh = species.mesh
	assert(mesh, "the fox has no mesh")

	CreatureKit.sheet(t, species, {
		id = "MahMahVolpe",
		displayName = "Mah Mah Volpe",
		rarity = "Epic",
		tall = { 5.5, 6.5 }, -- between a Rare and a Legendary
		wide = 3.4,
		version = "v01",
		-- docs/creatures/VOLPE-GAMEREADY.md.
		bones = {
			Hips = { ROOT, { 0, 1.6, 0 } },
			Spine = { "Hips", { 0, 2.1, 0 } },
			Neck = { "Spine", { 0, 3.3, -0.1 } },
			Head = { "Neck", { 0, 3.8, -0.18 } },
			Mouth = { "Head", { 0, 3.495, -0.985 } },
			LeftArm = { "Spine", { -0.72, 2.98, -0.14 } },
			RightArm = { "Spine", { 0.72, 2.98, -0.14 } },
			LeftLeg = { "Hips", { -0.42, 1.5, 0 } },
			RightLeg = { "Hips", { 0.42, 1.5, 0 } },
			Tail = { "Hips", { 0, 1.75, 0.55 } },
		},
		points = {
			BeakTip = "Mouth",
			AboveHead = "Head",
			ChestFx = "Spine",
			PencilTip = "RightHand",
			EarStars = "Head",
			Palm = "RightHand",
			LeftPalm = "LeftHand",
		},
		props = { "Notepad", "Loved", "Hanky" },
	})

	-- The middle of a part, posed.
	local function middle(name: string, pose: CreaturePose.Pose): { number }
		local part = CreatureSpec.findPart(species, name)
		assert(part, name)
		return CreatureKit.posed(species, pose, CreatureSpec.boneOf(species, name), part.position)
	end

	describe("HMM... and MAH! (D-094)", function()
		it("takes notes at the door, and gives you a MAH! when served", function()
			expect(gags.arrival.action).toBe("Review")
			expect(gags.arrival.text).toBe("HMM...")
			expect(gags.served.action).toBe("Mah")
			expect(gags.served.text).toBe("MAH!")
			expect(gags.served.atYou).toBe(true)
			expect(gags.arrival.atYou).toBeNil() -- it studies the lobby, not you
		end)

		it("puts its pencil on its notepad to write, and gold stars fly off the tip", function()
			local cues = CreatureSpec.cuesOf(gags.arrival)
			expect(#cues).toBe(1)
			expect(cues[1].at).toBe(CreaturePose.REVIEW_HIT_TIME)
			expect(cues[1].effect).toBe("stars")
			expect(cues[1].point).toBe("PencilTip")
			-- The scribble is heard until the pencil leaves the paper.
			local heard = cues[1].play
			assert(cues[1].sound and heard, "no scribble")
			local _, writing = CreaturePose.reviewCurve(cues[1].at + heard)
			local _, done = CreaturePose.reviewCurve(cues[1].at + heard + 0.1)
			expect(writing).toBe(1)
			expect(done).toBe(0)
			local pad = CreatureSpec.findPart(species, "Notepad")
			assert(pad)
			local reach = pad.size[3] / 2
			local tip = CreatureKit.point(species, "PencilTip")
			-- At rest the pencil waits over a stud from the pad; it writes on it.
			expect(CreatureKit.distance(tip, pad.position) > 1).toBe(true)
			for step = 45, 95 do
				local pose = CreatureKit.acting(species, "Review", step / 100)
				local apart = CreatureKit.distance(
					CreatureKit.posed(species, pose, "RightArm", tip),
					middle("Notepad", pose)
				)
				expect(apart < reach).toBe(true)
			end
		end)

		it("looks down at its notes, up at the lobby, and down again", function()
			local down = CreatureKit.acting(species, "Review", 0.7).Head
			local up = CreatureKit.acting(species, "Review", 1.22).Head
			local again = CreatureKit.acting(species, "Review", 1.7).Head
			expect(down.pitch < -0.05 and again.pitch < -0.05).toBe(true)
			expect(up.pitch > 0 and up.yaw < -0.15).toBe(true)
		end)

		it("cues its props when the pose does", function()
			local cues = CreatureSpec.cuesOf(gags.served)
			expect(#cues).toBe(5)
			-- The pad slips out while it shrugs, and slaps the floor as it lands.
			expect(cues[1].at > CreaturePose.MAH_HIT_TIME and cues[1].at < CreaturePose.MAH_SNIFFLE_TIME).toBe(
				true
			)
			local drop = cues[1].drop
			assert(drop)
			expect(near(cues[2].at, cues[1].at + drop.seconds, 1e-9)).toBe(true)
			expect(cues[2].sound ~= nil and cues[2].effect == nil).toBe(true)
			-- The hanky and the wet eyes come as its paw reaches its eye, and go
			-- as it leaves, a moment (0.06) before the pose is quite there.
			local there = CreaturePose.MAH_SNIFFLE_TIME + CreaturePose.MAH_SNIFFLE_SECONDS
			expect(near(cues[3].at, there, 0.07) and cues[3].at < there).toBe(true)
			expect(cues[3].sound ~= nil).toBe(true) -- a sniff
			expect(near(cues[4].at, CreaturePose.MAH_BACK_TIME, 0.07)).toBe(true)
			expect(cues[4].at > CreaturePose.MAH_BACK_TIME).toBe(true)
			-- And it picks the pad up as its arms come down.
			expect(cues[5].at).toBe(CreaturePose.MAH_DOWN_TIME)
			local pick = cues[5].pick
			assert(pick)
			expect(cues[5].at + pick.seconds <= CreaturePose.MAH_SECONDS).toBe(true)
		end)

		it("shows that it loved the film only during the sniffle: wet eyes, five stars, a hanky", function()
			local starred = 0
			for _, part in CreatureSpec.propParts(species, "Loved") do
				if string.find(part, "LovedStar", 1, true) then
					starred += 1
				end
			end
			expect(starred).toBe(5)
			for _, name in { "Loved", "LovedLeftTear", "LovedStar3", "Hanky" } do
				for _, time in { -1, 0, 1.18, 1.91, 2.5 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBe(true)
				end
				for _, time in { 1.19, 1.5, 1.9 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBeNil()
				end
			end
			-- The notepad never hides: it falls.
			expect(CreatureSpec.hiddenAt(species, gags.served, 1).Notepad).toBeNil()
		end)

		it("rated the film one star of five on its other ear, until then", function()
			local gold, grey = 0, 0
			local first = CreatureSpec.findPart(species, "RightEarStar1")
			assert(first)
			for index = 1, 5 do
				local star = CreatureSpec.findPart(species, `RightEarStar{index}`)
				assert(star)
				if star.color == first.color then
					gold += 1
				else
					grey += 1
				end
				local left = CreatureSpec.findPart(species, `LeftEarStar{index}`)
				assert(left)
				expect(left.color).toBe(first.color) -- five gold ones on the other
			end
			expect(gold).toBe(1)
			expect(grey).toBe(4)
		end)

		it("brings the hanky to its left eye, and leaves its right eye in view", function()
			local pose = CreatureKit.acting(species, "Mah", 1.5)
			expect(CreatureKit.distance(middle("Hanky", pose), middle("LeftEye", pose)) < 0.4).toBe(true)
			expect(CreatureKit.distance(middle("Hanky", pose), middle("RightEye", pose)) > 0.8).toBe(true)
		end)

		it("shrugs with both paws out wide and its jaw down", function()
			local pose = CreatureKit.acting(species, "Mah", 0.4)
			local left, right = middle("LeftHand", pose), middle("RightHand", pose)
			expect(left[1] < -2 and right[1] > 2).toBe(true)
			expect(left[2] > 2.8 and right[2] > 2.8).toBe(true)
			expect(pose.Mouth.pitch < -0.4).toBe(true)
		end)

		it("moves smoothly: no part of either gag jumps", function()
			local names = { "LeftHand", "RightHand", "Head", "TailTip" }
			for _, action in { "Review", "Mah" } :: { CreaturePose.Action } do
				local last: { [string]: { number } } = {}
				for step = 0, math.floor(CreaturePose.actionSeconds(action) * 100) + 5 do
					local pose = CreatureKit.acting(species, action, step / 100)
					for _, name in names do
						local at = middle(name, pose)
						local before = last[name]
						if before and CreatureKit.distance(at, before) > 0.4 then
							error(`{action}: {name} jumps at {step / 100} s`)
						end
						last[name] = at
					end
				end
			end
			CreatureKit.checkCurve(CreaturePose.REVIEW_SECONDS, function(time)
				return (CreaturePose.reviewCurve(time))
			end, 0, 1, 0.07)
			for index = 1, 2 do
				CreatureKit.checkCurve(CreaturePose.MAH_SECONDS, function(time)
					return (select(index, CreaturePose.mahCurve(time)))
				end, 0, 1, 0.11)
			end
		end)
	end)

	describe("the notepad on the floor (D-094)", function()
		local function droppedAt(time: number): CreatureSpec.Drop?
			return CreatureSpec.droppedAt(gags.served, time).Notepad
		end

		it("is in its paw, then on the floor, then back", function()
			expect(droppedAt(-1)).toBeNil()
			expect(droppedAt(0.49)).toBeNil()
			expect(droppedAt(0.5) ~= nil).toBe(true)
			expect(droppedAt(2.14) ~= nil).toBe(true)
			expect(droppedAt(2.15)).toBeNil()
			expect(next(CreatureSpec.droppedAt(gags.arrival, 1))).toBeNil()
		end)

		it("lies flat beside its foot with its five stars up", function()
			local drop = droppedAt(1)
			local pad = CreatureSpec.findPart(species, "Notepad")
			assert(drop and pad)
			-- A point of the pad's rest pose, once it lies there.
			local function lying(point: { number }): { number }
				local turn = drop.rotation
				local from = CreatureKit.rotate(
					{ point[1] - pad.position[1], point[2] - pad.position[2], point[3] - pad.position[3] },
					math.rad(turn[1]),
					math.rad(turn[2]),
					math.rad(turn[3])
				)
				return { drop.position[1] + from[1], drop.position[2] + from[2], drop.position[3] + from[3] }
			end
			local low, high = math.huge, -math.huge
			for _, corner in CreatureKit.corners(species, "Notepad") do
				local at = lying(corner)
				low, high = math.min(low, at[2]), math.max(high, at[2])
				expect(at[1] < 0 and at[3] < -0.9).toBe(true) -- in front of its left foot, not under it
			end
			expect(low >= 0 and low < 0.05).toBe(true) -- on the floor, not in it
			expect(high - low < pad.size[2] + 0.03).toBe(true) -- flat
			for index = 1, 5 do
				local star = CreatureSpec.findPart(species, `NotepadStar{index}`)
				assert(star)
				expect(lying(star.position)[2] > high - 0.02).toBe(true) -- on the side that shows
			end
		end)

		it("is where the model's prop is, in its left paw", function()
			local pad = CreatureSpec.findPart(species, "Notepad")
			local prop = CreatureSpec.propsOf(mesh)[1]
			assert(pad and prop.name == "Notepad")
			expect(CreatureKit.distance(pad.position, prop.center) < 0.01).toBe(true)
			expect(prop.part).toBe("LeftArm")
			expect(CreatureSpec.boneOf(species, "Notepad")).toBe("LeftArm")
		end)
	end)

	describe("the fox with its snacks and in its seat (D-094)", function()
		it("carries like a waiter: one on its paw, one on the notepad", function()
			for _, pose in CreatureKit.carrying(species, 2) do
				for _, name in CreatureKit.inSnack(species, pose, "Palm", 0.05) do
					-- Its own forearm under it, and the pencil in the same paw.
					expect(name == "RightForearm" or name == "Pencil" or name == "PencilTip").toBe(true)
				end
				for _, name in CreatureKit.inSnack(species, pose, "LeftPalm", 0.05) do
					expect(name == "Notepad" or name == "NotepadBinding").toBe(true)
				end
			end
		end)

		it("lifts its forearms over its legs, and swings its big tail out of the backrest", function()
			local body = CreatureSpec.body(species)
			for _, time in { 0, 1.1, 2.2, 3.3 } do -- its tail wags a little
				local pose = CreaturePose.base(CreaturePose.newPose(), "Sit", time, 0, body)
				expect(CreatureKit.inBackrest(species, pose, 0.1)).toEqual({})
				-- The notepad stays off its legs, which are straight out.
				local low = CreatureKit.boxOf(species, { "Notepad", "LeftHand", "RightHand" }, pose)
				local _, legs = CreatureKit.boxOf(species, { "LeftLeg", "RightLeg" }, pose)
				expect(low[2] > legs[2] - 0.05).toBe(true)
			end
			expect(#CreatureKit.inBackrest(species, CreaturePose.newPose(), 0.1) > 0).toBe(true)
		end)

		it("drops its jaw to munch", function()
			local body = CreatureSpec.body(species)
			expect(CreaturePose.base(CreaturePose.newPose(), "Sit", 0.2, 0, body).Mouth.pitch < -0.1).toBe(
				true
			)
		end)
	end)
end
