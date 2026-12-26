--!strict
-- Hop Hop Scoiattolo, the second Epic (D-096): its sheet, its game-ready
-- model's numbers with its popcorn, and its two moments, the double hop at
-- the door with both screens open ("HOP HOP!") and HOP!, the star jump, the
-- first gag that leaves the floor.
local TestKit = require("./TestKit")
local CreatureKit = require("./CreatureKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Scoiattolo = require("../src/shared/Creatures/HopHopScoiattolo")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")

local ROOT = CreatureSpec.ROOT
local near = CreatureKit.near

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: CreatureKit.Species = Scoiattolo
	local gags = CreatureSpec.gagsOf(species)
	local mesh = species.mesh
	assert(mesh, "the squirrel has no mesh")

	CreatureKit.sheet(t, species, {
		id = "HopHopScoiattolo",
		displayName = "Hop Hop Scoiattolo",
		rarity = "Epic",
		tall = { 5.5, 6.5 }, -- the fox's size
		wide = 5.2, -- from the end of its scarf to its other paw
		version = "v01",
		-- docs/creatures/SCOIATTOLO-GAMEREADY.md.
		bones = {
			Hips = { ROOT, { 0, 1.4, 0 } },
			Spine = { "Hips", { 0, 2, 0 } },
			Neck = { "Spine", { 0, 3, -0.05 } },
			Head = { "Neck", { 0, 3.15, -0.1 } },
			Mouth = { "Head", { 0, 3.461, -0.56 } },
			LeftArm = { "Spine", { -0.66, 2.64, -0.04 } },
			RightArm = { "Spine", { 0.66, 2.64, -0.04 } },
			LeftLeg = { "Hips", { -0.45, 1.3, 0.05 } },
			RightLeg = { "Hips", { 0.45, 1.3, 0.05 } },
			Tail = { "Hips", { 0, 1.5, 0.55 } },
		},
		points = {
			BeakTip = "Mouth",
			AboveHead = "Head",
			ChestFx = "Spine",
			LeftCheek = "Head",
			RightCheek = "Head",
			LeftPoster = "LeftBurst", -- the model's cloth is its arm's
			RightPoster = "RightBurst",
			Floor = ROOT,
			Palm = "RightHand",
			LeftPalm = "LeftHand",
		},
		props = { "Popcorn" },
	})

	-- The middle of a part, posed.
	local function middle(name: string, pose: CreaturePose.Pose): { number }
		local part = CreatureSpec.findPart(species, name)
		assert(part, name)
		return CreatureKit.posed(species, pose, CreatureSpec.boneOf(species, name), part.position)
	end

	-- Which way a part's own direction points, posed ({ 0, 0, -1 } = out of
	-- its front).
	local function facing(name: string, pose: CreaturePose.Pose, direction: { number }): { number }
		local part = CreatureSpec.findPart(species, name)
		assert(part, name)
		local tip = CreatureKit.posed(
			species,
			pose,
			CreatureSpec.boneOf(species, name),
			CreatureKit.spotOn(part, direction)
		)
		local from = middle(name, pose)
		return { tip[1] - from[1], tip[2] - from[2], tip[3] - from[3] }
	end

	-- How high its feet are.
	local function feet(pose: CreaturePose.Pose): number
		local low = CreatureKit.boxOf(species, { "LeftFoot", "RightFoot" }, pose)
		return low[2]
	end

	-- True while both its posters can be read from in front of it: open, one
	-- on each side of its body, facing you, the right way up.
	local function postersOpen(pose: CreaturePose.Pose): boolean
		for _, side in { "Left", "Right" } do
			local name = `{side}Burst`
			local out = middle(name, pose)[1] * (if side == "Left" then -1 else 1)
			if
				out < 1.4
				or facing(name, pose, { 0, 0, -1 })[3] > -0.9
				or facing(name, pose, { 0, 1, 0 })[2] < 0.9
			then
				return false
			end
		end
		return true
	end

	describe("HOP HOP! at the door (D-096)", function()
		it("throws both screens open as its word comes, in a puff of dust each", function()
			expect(gags.arrival.action).toBe("Posters")
			expect(gags.arrival.text).toBe("HOP HOP!")
			expect(gags.arrival.atYou).toBeNil() -- it walks in: everyone sees them
			local cues = CreatureSpec.cuesOf(gags.arrival)
			expect(#cues).toBe(4)
			for index, point in { "LeftPoster", "RightPoster" } do
				expect(cues[index].at).toBe(CreaturePose.POSTERS_HIT_TIME)
				expect(cues[index].effect).toBe("puff")
				expect(cues[index].point).toBe(point)
			end
			expect(postersOpen(CreaturePose.newPose())).toBe(false) -- half behind it at rest
			for step = 20, 100 do
				local pose = CreatureKit.acting(species, "Posters", step / 100)
				expect(postersOpen(pose)).toBe(true)
				-- Its arms a little over level: that pulls the model's cloth flat.
				for _, side in { "Left", "Right" } do
					local shoulder = CreatureSpec.findJoint(species, `{side}Arm`)
					assert(shoulder)
					local arm = middle(`{side}Hand`, pose)[2] - pose.Hips.y - shoulder.pivot[2]
					expect(arm > 0 and arm < 0.4).toBe(true)
				end
			end
		end)

		it("hops twice, and a bounce is heard each time it lands", function()
			local cues = CreatureSpec.cuesOf(gags.arrival)
			local each = CreaturePose.POSTERS_HOP_SECONDS
			for hop = 1, 2 do
				local top = feet(CreatureKit.acting(species, "Posters", (hop - 0.5) * each))
				expect(near(top, CreaturePose.POSTERS_HOP, 0.02)).toBe(true)
				local landed = cues[2 + hop]
				expect(near(landed.at, hop * each, 1e-9)).toBe(true)
				expect(landed.sound ~= nil and landed.effect == nil).toBe(true)
				expect(near(feet(CreatureKit.acting(species, "Posters", landed.at)), 0, 0.02)).toBe(true)
			end
			for step = 80, 140 do
				expect(near(feet(CreatureKit.acting(species, "Posters", step / 100)), 0, 0.02)).toBe(true)
			end
		end)

		it("keeps its arms out whatever its walk does with them", function()
			local body = CreatureSpec.body(species)
			for _, time in { 0.1, 0.4, 0.7 } do
				local base = CreaturePose.base(CreaturePose.newPose(), "Walk", time, 1, body)
				local pose = CreaturePose.overlay(CreaturePose.newPose(), base, "Posters", 0.5)
				expect(near(pose.LeftArm.roll, -CreaturePose.POSTERS_ARMS, 1e-9)).toBe(true)
				expect(near(pose.RightArm.roll, CreaturePose.POSTERS_ARMS, 1e-9)).toBe(true)
				expect(pose.LeftLeg).toEqual(base.LeftLeg) -- and it walks on
			end
		end)
	end)

	describe("HOP! the star jump (D-096)", function()
		it("shows you both posters", function()
			expect(gags.served.action).toBe("Hop")
			expect(gags.served.text).toBe("HOP!")
			expect(gags.served.atYou).toBe(true)
			for step = 45, 100 do
				local pose = CreatureKit.acting(species, "Hop", step / 100)
				expect(postersOpen(pose)).toBe(true)
			end
			-- Leaning back, toward a camera that looks down at it.
			local pose = CreatureKit.acting(species, "Hop", 0.75)
			for _, side in { "Left", "Right" } do
				expect(facing(`{side}Burst`, pose, { 0, 0, -1 })[2] > 0.1).toBe(true)
			end
		end)

		it("reads HOP! on the front and the back of both screens", function()
			local count = 0
			for _, side in { "Left", "Right" } do
				local front, back = false, false
				for _, label in species.labels do
					if label.part == `{side}Burst` then
						expect(label.title).toBe("HOP!")
						front = front or label.face == "Front"
						back = back or label.face == "Back"
						count += 1
					end
				end
				expect(front and back).toBe(true)
			end
			expect(count).toBe(#species.labels)
			-- Nothing of the screens is in front of the words.
			for _, side in { "Left", "Right" } do
				local burst = CreatureSpec.findPart(species, `{side}Burst`)
				assert(burst)
				for _, behind in { "Screen", "PosterTop", "PosterBottom" } do
					local part = CreatureSpec.findPart(species, `{side}{behind}`)
					assert(part)
					expect(part.size[3] < burst.size[3]).toBe(true)
					expect(part.position[3]).toBe(burst.position[3])
				end
			end
		end)

		it("really leaves the floor: a stud and a half, and back on its feet", function()
			for step = 0, 32 do
				expect(near(feet(CreatureKit.acting(species, "Hop", step / 100)), 0, 0.02)).toBe(true)
			end
			for step = 50, 100 do
				local up = feet(CreatureKit.acting(species, "Hop", step / 100))
				expect(up > 1.4 and up < CreaturePose.HOP_UP + CreaturePose.HOP_HANG).toBe(true)
			end
			for step = 128, 160 do
				expect(near(feet(CreatureKit.acting(species, "Hop", step / 100)), 0, 0.02)).toBe(true)
			end
		end)

		it("stays under a ceiling and between two door posts", function()
			-- Walls are 10 studs high and an opening 6 wide (BuildItems).
			for _, action in { "Posters", "Hop" } :: { CreaturePose.Action } do
				for step = 0, 32 do
					local low, high =
						CreatureKit.boxOf(species, nil, CreatureKit.acting(species, action, step / 20))
					expect(high[2] < 8 and low[1] > -3 and high[1] < 3).toBe(true)
				end
			end
		end)

		it("cues its popcorn as the pose says HOP!, and a puff as it lands", function()
			local cues = CreatureSpec.cuesOf(gags.served)
			expect(#cues).toBe(6)
			expect(CreaturePose.hitTime("Hop")).toBe(CreaturePose.HOP_HIT_TIME)
			expect(cues[1].show).toEqual({ "Popcorn" })
			expect(cues[1].sound ~= nil).toBe(true)
			-- Out of both cheeks, and not out of its mouth: that would hide the
			-- face at its best moment.
			local bursts = {
				{ "popcorn", "LeftCheek" },
				{ "popcorn", "RightCheek" },
				{ "puff", "LeftCheek" },
				{ "puff", "RightCheek" },
			}
			for index, want in bursts do
				expect(cues[index].at).toBe(CreaturePose.HOP_HIT_TIME)
				expect({ cues[index].effect, cues[index].point }).toEqual(want)
			end
			-- The kernels are gone before its cheeks are back down with it.
			expect(cues[5].hide).toEqual({ "Popcorn" })
			expect(cues[5].at > CreaturePose.HOP_FALL_TIME and cues[5].at < CreaturePose.HOP_LAND_TIME).toBe(
				true
			)
			expect(cues[6].at).toBe(CreaturePose.HOP_LAND_TIME)
			expect(cues[6].effect).toBe("puff")
			expect(cues[6].point).toBe("Floor")
			-- One landing sounds like the other.
			expect(cues[6].sound).toBe(CreatureSpec.cuesOf(gags.arrival)[3].sound)
			-- The popping is heard for as long as the kernels are in the air, and
			-- is over soon after the gag.
			local heard = cues[1].play
			assert(heard)
			expect(cues[1].at + heard >= cues[5].at).toBe(true)
			expect(cues[1].at + heard <= CreaturePose.HOP_SECONDS + 0.1).toBe(true)
		end)

		it("has popcorn in the air only then, on both sides of its face", function()
			local kernels = CreatureSpec.propParts(species, "Popcorn")
			expect(#kernels).toBe(8)
			local left = 0
			for _, name in kernels do
				local kernel = CreatureSpec.findPart(species, name)
				assert(kernel)
				left += if kernel.position[1] < 0 then 1 else 0
				for _, time in { -1, 0, 0.41, 1.15, 1.6 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBe(true)
				end
				for _, time in { 0.42, 0.8, 1.14 } do
					expect(CreatureSpec.hiddenAt(species, gags.served, time)[name]).toBeNil()
				end
				expect(CreatureSpec.hiddenAt(species, gags.arrival, 0.5)[name]).toBe(true)
			end
			expect(left).toBe(4)
		end)

		it("ducks first, and its jaw drops on the way up", function()
			local duck = CreatureKit.acting(species, "Hop", CreaturePose.HOP_DUCK_TIME)
			expect(middle("Head", duck)[2] < middle("Head", CreaturePose.newPose())[2] - 0.1).toBe(true)
			local top = CreatureKit.acting(species, "Hop", CreaturePose.HOP_TOP_TIME)
			expect(near(top.Mouth.pitch, math.rad(-30), 1e-6)).toBe(true) -- a jaw: down, not up
			expect(duck.Mouth.pitch > -0.05).toBe(true)
		end)

		it("moves smoothly: no part of either gag jumps", function()
			local names = { "LeftHand", "RightHand", "LeftPullTab", "Head", "TailTip", "LeftFoot" }
			for _, action in { "Posters", "Hop" } :: { CreaturePose.Action } do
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
			for index = 1, 2 do
				CreatureKit.checkCurve(CreaturePose.POSTERS_SECONDS, function(time)
					return (select(index, CreaturePose.postersCurve(time)))
				end, 0, 1, 0.12)
			end
			for index = 1, 3 do
				CreatureKit.checkCurve(CreaturePose.HOP_SECONDS, function(time)
					return (select(index, CreaturePose.hopCurve(time)))
				end, 0, 1, 0.12)
			end
			CreatureKit.checkCurve(CreaturePose.HOP_SECONDS, function(time)
				return (select(4, CreaturePose.hopCurve(time)))
			end, 0, CreaturePose.HOP_UP + CreaturePose.HOP_HANG, 0.18)
		end)

		it("goes from pose to pose without a rest between: their shares add up to 1", function()
			for step = 25, 128 do
				local duck, star, land = CreaturePose.hopCurve(step / 100)
				expect(near(duck + star + land, 1, 1e-9)).toBe(true)
			end
		end)

		it("is no slower than the fox at the counter", function()
			expect(CreaturePose.actionSeconds("Hop") <= CreaturePose.actionSeconds("Mah")).toBe(true)
			expect(CreatureSpec.gagsOf(Volpe :: CreatureKit.Species).served.action).toBe("Mah")
		end)
	end)

	describe("the squirrel with its snacks and in its seat (D-096)", function()
		it("holds each snack out in front, clear of its belly, legs and face", function()
			for snacks = 1, 2 do
				for _, pose in CreatureKit.carrying(species, snacks) do
					for index, side in { "Right", "Left" } do
						if index > snacks then
							continue
						end
						local palm = if side == "Right" then "Palm" else "LeftPalm"
						for _, name in CreatureKit.inSnack(species, pose, palm, 0.05) do
							-- Its own arm under it, and a corner of the boxy
							-- stand-in's face: the model's is round.
							local own = string.sub(name, 1, #side) == side
							if not (own or name == "Cheeks" or name == "Head") then
								error(`{palm}: a snack in {name}`)
							end
						end
					end
				end
			end
		end)

		it("rests its paws on the armrests, HOP! still in view", function()
			local body = CreatureSpec.body(species)
			local pose = CreaturePose.base(CreaturePose.newPose(), "Sit", 0, 0, body)
			-- The armrests' tops are half a stud over the cushion (BuildItems'
			-- ARM_TOP over BuildCatalog's seatTop).
			local armrest = CreatureSpec.rootCentreY(species) - species.seatHeight + 0.5
			for _, side in { "Left", "Right" } do
				local low = CreatureKit.boxOf(species, { `{side}Hand` }, pose)
				expect(near(low[2], armrest, 0.1)).toBe(true)
				expect(math.abs(middle(`{side}Burst`, pose)[1]) > 1).toBe(true)
			end
		end)

		it("puts only its tail through the backrest, by design", function()
			-- As big as it is, a tail like this has nowhere else to go
			-- (docs/creatures/SCOIATTOLO-GAMEREADY.md).
			local body = CreatureSpec.body(species)
			for _, time in { 0, 1.1, 2.2, 3.3 } do
				local pose = CreaturePose.base(CreaturePose.newPose(), "Sit", time, 0, body)
				for _, name in CreatureKit.inBackrest(species, pose, 0.1) do
					expect(string.sub(name, 1, 4)).toBe("Tail")
				end
			end
		end)

		it("drops its jaw to munch", function()
			local body = CreatureSpec.body(species)
			expect(CreaturePose.base(CreaturePose.newPose(), "Sit", 0.2, 0, body).Mouth.pitch < -0.1).toBe(
				true
			)
		end)
	end)
end
