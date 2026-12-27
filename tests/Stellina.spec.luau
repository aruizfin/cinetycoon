--!strict
-- Muah Muah Stellina, the second Legendary, and Diamond Stellina, her Mythic
-- (D-081): their sheets, their gags, and their game-ready model (D-087).
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")
local DiamondStellina = require("../src/shared/Creatures/DiamondStellina")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local GoldenPellicano = require("../src/shared/Creatures/GoldenPellicano")

type Species = CreatureSpec.Species

local function near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

-- A deep copy, so a test can break a sheet without touching the real one.
local function copy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value :: any do
		result[key] = copy(item)
	end
	return result :: any
end

-- True if `point` is inside `part` (its box, turned like CFrame.Angles),
-- `margin` studs at most outside it.
local function isInside(point: { number }, part: CreatureSpec.PartSpec, margin: number): boolean
	local x, y, z = point[1] - part.position[1], point[2] - part.position[2], point[3] - part.position[3]
	local rotation = part.rotation
	if rotation then
		-- Undo Rx * Ry * Rz: Rz' * Ry' * Rx', applied right to left.
		local rx, ry, rz = -math.rad(rotation[1]), -math.rad(rotation[2]), -math.rad(rotation[3])
		y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
		x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	end
	local half = { part.size[1] / 2, part.size[2] / 2, part.size[3] / 2 }
	return math.abs(x) <= half[1] + margin
		and math.abs(y) <= half[2] + margin
		and math.abs(z) <= half[3] + margin
end

-- The highest point of the parts that move with `bone`, whose names have `has` in them.
local function topOf(species: Species, bone: string, has: string): number
	local top = -math.huge
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == bone and string.find(part.name, has, 1, true) then
			local _, high = CreatureSpec.verticalExtent(part)
			top = math.max(top, high)
		end
	end
	return top
end

-- Where a point of the rest pose that moves with `bone` is in `pose`: turned
-- and moved round each joint up to the hips, as the client's bones do.
local function posed(species: Species, pose: CreaturePose.Pose, bone: string, point: { number }): { number }
	local x, y, z = point[1], point[2], point[3]
	local current: string? = bone
	while current and current ~= CreatureSpec.ROOT do
		local joint = CreatureSpec.findJoint(species, current)
		assert(joint, `no {current} joint`)
		local pivot, turn = joint.pivot, pose[current]
		x, y, z = x - pivot[1], y - pivot[2], z - pivot[3]
		-- CFrame.Angles(pitch, yaw, roll) = Rx * Ry * Rz: the roll turns first.
		x, y =
			x * math.cos(turn.roll) - y * math.sin(turn.roll),
			x * math.sin(turn.roll) + y * math.cos(turn.roll)
		x, z =
			x * math.cos(turn.yaw) + z * math.sin(turn.yaw), -x * math.sin(turn.yaw) + z * math.cos(turn.yaw)
		y, z =
			y * math.cos(turn.pitch) - z * math.sin(turn.pitch),
			y * math.sin(turn.pitch) + z * math.cos(turn.pitch)
		x, y, z = x + pivot[1] + turn.x, y + pivot[2] + turn.y, z + pivot[3] + turn.z
		current = joint.parent
	end
	return { x, y, z }
end

local function apart(a: { number }, b: { number }): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: Species = Stellina
	local diamond: Species = CreatureSpec.variant(species, DiamondStellina)

	describe("Muah Muah Stellina sheet (D-081)", function()
		it("passes every rule", function()
			local problems = CreatureSpec.validate(species)
			if #problems > 0 then
				error(table.concat(problems, "\n"))
			end
		end)

		it("is a Legendary with her own id and name", function()
			expect(species.id).toBe("MuahMuahStellina")
			expect(species.displayName).toBe("Muah Muah Stellina")
			expect(species.rarity).toBe("Legendary")
		end)

		it("stands on the floor and is Legendary-sized, like the Pellicano", function()
			local low, high = CreatureSpec.height(species)
			expect(near(low, 0, 0.01)).toBe(true)
			expect(high - low >= 6.5 and high - low <= 8.5).toBe(true)
		end)

		it("keeps the part count phone-friendly", function()
			expect(#species.parts <= 80).toBe(true)
		end)

		it("sits on the cushion at her own seat height (GuestNpcs reads it off the model)", function()
			local hips = CreatureSpec.findPart(species, "Hips")
			assert(hips, "no Hips")
			local seatedBottom = hips.position[2] - hips.size[2] / 2 - species.sitDrop
			local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
			expect(near(seatedBottom, cushion, 0.05)).toBe(true)
			local npcs = fs.readFile("src/server/Systems/GuestNpcs.luau")
			expect(string.find(npcs, 'model:GetAttribute("SitHeight")', 1, true) ~= nil).toBe(true)
			expect(string.find(npcs, "npc.model:PivotTo(seatedRoot(seat, npc.model))", 1, true) ~= nil).toBe(
				true
			)
		end)

		it("puts every hinge where its two parts meet", function()
			for _, joint in species.joints do
				local child = CreatureSpec.findPart(species, joint.bone)
				assert(child, joint.bone)
				local touchesParent = joint.parent == CreatureSpec.ROOT
				if not touchesParent then
					local parent = CreatureSpec.findPart(species, joint.parent)
					assert(parent, joint.parent)
					touchesParent = isInside(joint.pivot, parent, 0.35)
				end
				if not (isInside(joint.pivot, child, 0.35) and touchesParent) then
					error(`{joint.bone} hinge is not where it meets {joint.parent}`)
				end
			end
		end)

		it("keeps exactly the bones of her game-ready model v02 (D-060, D-087)", function()
			-- Stellina_specs_v02.json: the mesh's skin is bound to these pivots.
			local expected: { [string]: { number } } = {
				Hips = { 0, 3.1, 0 },
				Spine = { 0, 3.6, 0 },
				Neck = { 0, 4.85, 0 },
				Head = { 0, 5.05, 0 },
				Mouth = { 0, 5.03, -0.72 }, -- the lips, since v01
				Shades = { 0, 5.78, -0.862 }, -- the frames' bridge, new in v02
				LeftArm = { -1.05, 4.45, 0 },
				RightArm = { 1.05, 4.45, 0 },
				LeftLeg = { -0.6, 2.75, 0 },
				RightLeg = { 0.6, 2.75, 0 },
			}
			for bone, pivot in expected do
				local joint = CreatureSpec.findJoint(species, bone)
				assert(joint, `no {bone} joint`)
				expect(joint.pivot).toEqual(pivot)
			end
			expect(#species.joints).toBe(10)
			for _, bone in { "Mouth", "Shades" } do
				local joint = CreatureSpec.findJoint(species, bone)
				assert(joint, `no {bone} joint`)
				expect(joint.parent).toBe("Head")
			end
			-- The mesh's bones (Root plus one per joint) are the model's 11.
			expect(#CreatureSpec.meshBones(species)).toBe(11)
		end)

		it("hangs the heart shades on their own bone, and her eyes on her head", function()
			for _, part in species.parts do
				local name = part.name
				if
					string.find(name, "Heart", 1, true)
					or string.find(name, "Lens", 1, true)
					or string.find(name, "Glint", 1, true)
				then
					expect(CreatureSpec.boneOf(species, name)).toBe("Shades")
				end
			end
			for _, name in
				{ "LeftEye", "LeftPupil", "LeftLash", "RightWink", "RightWinkHalf", "LeftBrow", "RightBrow" }
			do
				expect(CreatureSpec.boneOf(species, name)).toBe("Head")
			end
			expect(CreatureSpec.boneOf(species, "UpperLip")).toBe("Mouth") -- the lips pucker together
		end)

		it("hides the wink behind the shades until they slide down in the peek", function()
			local shadesTop = topOf(species, "Shades", "Heart")
			-- At rest: every eye part below the frames' top, inside their width.
			for _, name in { "LeftEye", "LeftPupil", "LeftLash", "RightWink", "RightWinkHalf" } do
				local part = CreatureSpec.findPart(species, name)
				assert(part, name)
				local _, high = CreatureSpec.verticalExtent(part)
				if high >= shadesTop then
					error(`{name} shows over the shades at rest ({high} >= {shadesTop})`)
				end
				expect(math.abs(part.position[1]) > 0.2 and math.abs(part.position[1]) < 0.95).toBe(true)
			end
			-- At the wink: the shades slid down past the middle of each eye.
			local pose = CreaturePose.overlay(
				CreaturePose.newPose(),
				CreaturePose.newPose(),
				"StarPose",
				CreaturePose.STARPOSE_WINK_TIME + 0.1
			)
			local slidTop = shadesTop + pose.Shades.y
			for _, name in { "LeftEye", "RightWink" } do
				local part = CreatureSpec.findPart(species, name)
				assert(part, name)
				if part.position[2] <= slidTop then
					error(`{name} is still behind the shades at the wink`)
				end
			end
		end)

		it("holds the popcorn in her right glove, which moves with her arm", function()
			local hand = CreatureSpec.findPart(species, "RightHand")
			assert(hand, "no RightHand")
			expect(hand.attachTo).toBe("RightArm")
		end)

		it("signs the photo in her left glove", function()
			expect(CreatureSpec.boneOf(species, "Photo")).toBe("LeftArm")
			local signed = false
			for _, label in species.labels do
				if label.part == "Picture" and label.face == "Front" and label.title == "xoxo" then
					signed = true
				end
			end
			expect(signed).toBe(true)
		end)

		it("has the effect points the client uses: her lips, over her star point, her chest", function()
			local names: { [string]: string } = {}
			for _, point in species.points do
				names[point.name] = point.part
			end
			expect(names.BeakTip).toBe("Head")
			expect(names.AboveHead).toBe("Head")
			expect(names.ChestFx).toBe("Spine")
			local head = CreatureSpec.findPart(species, "Head")
			local mouth = CreatureSpec.findPart(species, "Mouth")
			assert(head and mouth, "no Head or Mouth")
			for _, point in species.points do
				if point.name == "BeakTip" then
					local y = head.position[2] + point.offset[2]
					expect(near(y, mouth.position[2], 0.15)).toBe(true) -- the kiss comes off her lips
				end
			end
		end)

		it("arrives in a red-carpet pose and is served an air kiss with hearts", function()
			local gags = CreatureSpec.gagsOf(species)
			expect(gags.arrival.action).toBe("StarPose")
			expect(gags.arrival.text).toBe("MUAH MUAH!")
			expect(gags.served.action).toBe("Kiss")
			expect(gags.served.text).toBe("MUAH!")
			expect(gags.served.effect).toBe("hearts")
			expect(gags.served.point).toBe("BeakTip")
			expect(gags.served.atYou).toBe(true) -- she turns to you for it
		end)

		it(
			"blows kisses with her voice: two Pro Sound Effects lip smacks, not the carpet's shutter",
			function()
				expect(species.sounds.arrival).toBe("rbxassetid://9117020115") -- "... Lip Smacks 6 (SFX)"
				expect(species.sounds.snap).toBe("rbxassetid://9117020129") -- "... Lip Smacks 4 (SFX)"
				local audio = fs.readFile("src/shared/Audio.luau")
				local shutter = string.match(audio, "shutter = cue%((%d+)")
				assert(shutter, "no star shutter in Audio.luau")
				expect(string.find(species.sounds.arrival, shutter, 1, true)).toBeNil()
			end
		)

		it("is never pink and wears no shorts: gold body, ruby shades, violet boa", function()
			local colors: { [string]: boolean } = {}
			for _, part in species.parts do
				colors[part.color] = true
			end
			local head = CreatureSpec.findPart(species, "Head")
			assert(head, "no Head")
			expect(head.color).toBe("FFC531")
			expect(CreatureSpec.findPart(species, "Shorts")).toBeNil()
			expect(colors.FF5FA8).toBeNil() -- the old concept's pink shades
		end)
	end)

	describe("Diamond Stellina, the Mythic (D-081)", function()
		it("passes every rule", function()
			local problems = CreatureSpec.validate(diamond)
			if #problems > 0 then
				error(table.concat(problems, "\n"))
			end
		end)

		it("is a Mythic with her own id and name", function()
			expect(diamond.rarity).toBe("Mythic")
			expect(diamond.id).toBe("DiamondStellina")
			expect(diamond.displayName).toBe("Diamond Stellina")
		end)

		it("is Stellina's rig: same parts, joints, points, seat, sounds and gags", function()
			expect(#diamond.parts).toBe(#species.parts)
			for index, part in diamond.parts do
				local base = species.parts[index]
				expect(part.name).toBe(base.name)
				expect(part.size).toEqual(base.size)
				expect(part.position).toEqual(base.position)
			end
			expect(diamond.joints).toEqual(species.joints)
			expect(diamond.points).toEqual(species.points)
			expect(diamond.seatHeight).toBe(species.seatHeight)
			expect(diamond.sounds).toEqual(species.sounds)
			expect(CreatureSpec.gagsOf(diamond)).toEqual(CreatureSpec.gagsOf(species))
		end)

		it("turns her gold body to ice-blue glass and her freckles to glowing sparkles", function()
			local head = CreatureSpec.findPart(diamond, "Head")
			local freckle = CreatureSpec.findPart(diamond, "TopFreckle")
			assert(head and freckle, "no Head or TopFreckle")
			expect(head.color).toBe("BDEBFF")
			expect(head.material).toBe("Glass")
			expect(freckle.material).toBe("Neon")
		end)

		it("keeps her shades, lips, boa, gloves and heels, so she still reads as Stellina", function()
			for _, name in { "LeftHeart", "LeftLens", "Mouth", "Boa", "RightHand", "RightShoe", "Pearl1" } do
				local mine = CreatureSpec.findPart(diamond, name)
				local hers = CreatureSpec.findPart(species, name)
				assert(mine and hers, name)
				expect(mine.color).toBe(hers.color)
				expect(mine.material).toBe(hers.material)
			end
		end)

		it("recolours only colours Stellina has (a typo would change nothing)", function()
			local colors: { [string]: boolean } = {}
			for _, part in species.parts do
				colors[string.upper(part.color)] = true
			end
			for color in DiamondStellina.recolor do
				if not colors[color] then
					error(`recolor key {color} is not a colour of Stellina's`)
				end
			end
		end)

		it("is not gold: gold is the Golden Pellicano's", function()
			for _, part in diamond.parts do
				expect(part.color ~= "FFC531").toBe(true)
			end
		end)

		it("is the same model in her own diamond texture, with no wash over it (D-087)", function()
			local mesh, hers = diamond.mesh, species.mesh
			assert(mesh and hers, "a Stellina has no mesh")
			expect(mesh.meshId).toBe(hers.meshId)
			expect(mesh.textureId).toBe(76414947529163)
			expect(mesh.material).toBe("Glass")
			expect(mesh.tint).toBeNil() -- the texture is already diamond
			expect(mesh.size).toEqual(hers.size)
			expect(mesh.center).toEqual(hers.center)
			expect(mesh.boneTurn).toBe(hers.boneTurn)
			expect(mesh.seatHeight).toBe(hers.seatHeight)
			expect(mesh.points).toEqual(hers.points)
			expect(mesh.shown).toEqual(hers.shown)
		end)

		it("is ice-blue, not white or gold, while her texture is still on its way", function()
			expect(CreatureSpec.bodyColor(diamond)).toBe("BDEBFF")
			expect(CreatureSpec.bodyColor(species)).toBe("FFC531")
		end)

		it("leaves Stellina herself untouched", function()
			local head = CreatureSpec.findPart(species, "Head")
			assert(head, "no Head")
			expect(head.color).toBe("FFC531")
			expect(head.material).toBeNil()
			local mesh = species.mesh
			assert(mesh, "Stellina has no mesh")
			expect(mesh.textureId).toBe(139311320497947)
			expect(mesh.material).toBeNil()
		end)
	end)

	describe("Stellina's game-ready model v02 (D-087)", function()
		local mesh = species.mesh
		assert(mesh, "Stellina has no mesh")
		local points: { [string]: CreatureSpec.MeshPoint } = {}
		for _, point in mesh.points do
			points[point.name] = point
		end
		-- Measured on the model (specs_v02.json and its FBX): her belly's lowest
		-- point above the feet, and how far forward her left glove reaches
		-- behind the photo.
		local BELLY = 2.015
		local GLOVE_FRONT = -0.449
		-- Her right glove: a ball at the end of her arm.
		local GLOVE = { 2.105, 5.4, 0 }
		local GLOVE_RADIUS = 0.41

		it("uses the mesh and gold texture its import uploaded", function()
			expect(mesh.meshId).toBe(79782465853762)
			expect(mesh.textureId).toBe(139311320497947)
		end)

		it("has the size Studio measured: on the floor, Legendary-sized, no wider than the brief", function()
			expect(mesh.size).toEqual({ 4.971, 7.849, 2.348 })
			expect(near(mesh.center[1], 0, 0.001)).toBe(true)
			expect(near(mesh.center[2] - mesh.size[2] / 2, 0, 0.01)).toBe(true)
			expect(mesh.size[2] >= 6.5 and mesh.size[2] <= 8.5).toBe(true)
			expect(mesh.size[1] <= 5.2).toBe(true)
			expect(near(CreatureSpec.top(species), 7.849, 0.01)).toBe(true)
		end)

		it("is about as big as her stand-in, so lines, seats and lights still fit", function()
			local low, high = CreatureSpec.height(species)
			expect(math.abs(mesh.size[2] - (high - low)) < 0.6).toBe(true)
		end)

		it("has every bone inside its box (a wrong centre would push them out)", function()
			for _, bone in CreatureSpec.meshBones(species) do
				for axis = 1, 3 do
					local away = math.abs(bone.position[axis] - mesh.center[axis])
					expect(away <= mesh.size[axis] / 2 + 0.01).toBe(true)
				end
			end
		end)

		it("came in with its bones turned 180 degrees, like the Pellicano's", function()
			expect(mesh.boneTurn).toBe(180)
		end)

		it("rests its belly on the cushion when seated", function()
			-- Seated, the root is seatHeight over the cushion and the body
			-- drops sitDrop: the belly ends up on the cushion.
			local belly = mesh.seatHeight - species.sitDrop - (CreatureSpec.rootCentreY(species) - BELLY)
			expect(near(belly, 0, 0.01)).toBe(true)
		end)

		it("puts the effect points at her lips, over her star point and in front of her boa", function()
			local front = mesh.center[3] - mesh.size[3] / 2 -- the boa's front, the model's furthest
			local mouth = CreatureSpec.findJoint(species, "Mouth")
			assert(mouth, "no Mouth joint")
			expect(points.BeakTip.part).toBe("Mouth")
			expect(near(points.BeakTip.position[2], mouth.pivot[2], 0.05)).toBe(true)
			expect(points.BeakTip.position[3] < mouth.pivot[3]).toBe(true) -- in front of her face
			expect(points.AboveHead.part).toBe("Head")
			local over = points.AboveHead.position[2] - CreatureSpec.top(species)
			expect(over > 0.5 and over < 1.5).toBe(true)
			expect(points.ChestFx.part).toBe("Spine")
			expect(points.ChestFx.position[3] - front < 0.2).toBe(true)
		end)

		it("keeps her signed photo in view, words and all, for the mesh leaves it out", function()
			local visible: { string } = {}
			for _, part in CreatureSpec.meshParts(species) do
				if CreatureSpec.showsPart(mesh, part.name) then
					table.insert(visible, part.name)
				end
			end
			expect(visible).toEqual({ "Photo", "Picture" }) -- nothing else of the stand-in
			local words = 0
			for _, label in species.labels do
				if CreatureSpec.showsPart(mesh, label.part) then
					words += 1
				end
			end
			expect(words).toBe(1) -- "xoxo", on the picture
			expect(CreatureSpec.boneOf(species, "Picture")).toBe("LeftArm") -- it moves with her arm
		end)

		it("holds the photo against her round glove: touching it, not cut by it", function()
			local photo = CreatureSpec.findPart(species, "Photo")
			local picture = CreatureSpec.findPart(species, "Picture")
			assert(photo and picture, "no Photo or Picture")
			local half = photo.size[3] / 2
			expect(photo.position[3] - half < GLOVE_FRONT).toBe(true) -- its front is clear of the glove
			expect(photo.position[3] + half > GLOVE_FRONT).toBe(true) -- its back touches the glove
			-- The picture lies on the frame's front.
			expect(near(picture.position[3] + picture.size[3] / 2, photo.position[3] - half, 0.001)).toBe(
				true
			)
		end)

		it("carries her popcorn on top of her right glove, clear of her head", function()
			local palm = points.Palm
			assert(palm, "no Palm point")
			expect(palm.part).toBe("RightHand") -- the first snack's hand (GuestNpcs)
			expect(CreatureSpec.boneOf(species, palm.part)).toBe("RightArm")
			local top = GLOVE[2] + GLOVE_RADIUS
			-- Just inside the ball's top: a flat bottom on a round glove shows no gap.
			expect(palm.position[2] < top and palm.position[2] > top - 0.1).toBe(true)
			expect(near(palm.position[1], GLOVE[1], 0.01) and near(palm.position[3], GLOVE[3], 0.01)).toBe(
				true
			)
			local head = CreatureSpec.findPart(species, "Head")
			assert(head, "no Head")
			local BUCKET = 0.84 -- the popcorn bucket's width (GuestNpcs' SNACK_BUILDERS)
			expect(palm.position[1] - BUCKET / 2 > head.size[1] / 2 + 0.2).toBe(true)
		end)

		it("blows the kiss off her lips: the glove meets them, wherever she was looking", function()
			local body = CreatureSpec.body(species)
			local base, out = CreaturePose.newPose(), CreaturePose.newPose()
			for time = 0, 28, 0.5 do -- two turns of the idle look-around, 23 degrees each way
				CreaturePose.base(base, "Walk", time, 0, body)
				for step = 30, 45, 5 do -- "mmm"
					CreaturePose.overlay(out, base, "Kiss", step / 100)
					local glove = posed(species, out, "RightArm", GLOVE)
					local lips = posed(species, out, "Mouth", points.BeakTip.position)
					local gap = apart(glove, lips) - GLOVE_RADIUS
					if gap > 0.12 or gap < -0.15 then
						error(`{time} s, kiss {step / 100}: the glove is {gap} studs from her lips`)
					end
				end
				CreaturePose.overlay(out, base, "Kiss", 0.7) -- thrown: out to the side, as far forward
				local glove = posed(species, out, "RightArm", GLOVE)
				local lips = posed(species, out, "Mouth", points.BeakTip.position)
				expect(glove[1] - lips[1] > 1.2).toBe(true)
				expect(glove[3] < -0.8).toBe(true)
			end
		end)

		it("sends clients her two textures at join, each once, with the Pellicano's", function()
			local golden = CreatureSpec.variant(Pellicano, GoldenPellicano)
			local ids = CreatureSpec.textureIds({ Pellicano, golden, species, diamond })
			expect(#ids).toBe(3)
			expect(table.find(ids, 139311320497947) ~= nil).toBe(true)
			expect(table.find(ids, 76414947529163) ~= nil).toBe(true)
		end)
	end)

	describe("gags", function()
		it("the Pellicano honks in and snaps CIAK! with chalk dust", function()
			local gags = CreatureSpec.gagsOf(Pellicano)
			expect(gags.arrival.action).toBe("Honk")
			expect(gags.arrival.text).toBe("CIAK CIAK!")
			expect(gags.served.action).toBe("Snap")
			expect(gags.served.text).toBe("CIAK!")
			expect(gags.served.effect).toBe("chalk")
		end)

		it("the Golden Pellicano and Diamond Stellina play their base's gags", function()
			local golden = CreatureSpec.variant(Pellicano, GoldenPellicano)
			expect(CreatureSpec.gagsOf(golden)).toEqual(CreatureSpec.gagsOf(Pellicano))
		end)

		it("a sheet without gags plays the default poses with no word", function()
			local plain = copy(species)
			plain.gags = nil
			local gags = CreatureSpec.gagsOf(plain)
			expect(gags.arrival.action).toBe("Honk")
			expect(gags.served.action).toBe("Snap")
			expect(gags.served.text).toBe("")
			expect(#CreatureSpec.validate(plain)).toBe(0)
		end)

		it("every gag action is a CreaturePose action, with a moment inside it", function()
			for _, action in CreatureSpec.ACTIONS do
				expect(CreaturePose.isAction(action)).toBe(true)
				local seconds = CreaturePose.actionSeconds(action)
				expect(seconds > 0).toBe(true)
				local hit = CreaturePose.hitTime(action)
				expect(hit >= 0 and hit < seconds).toBe(true)
			end
		end)

		it("validate catches a broken gag", function()
			local function problemsWith(edit: (Species) -> ()): number
				local broken = copy(species)
				edit(broken)
				return #CreatureSpec.validate(broken)
			end
			expect(problemsWith(function(s)
				local gags = s.gags
				assert(gags)
				gags.served.action = "Moonwalk"
			end) > 0).toBe(true)
			expect(problemsWith(function(s)
				local gags = s.gags
				assert(gags)
				gags.served.point = "Nowhere"
			end) > 0).toBe(true)
			expect(problemsWith(function(s)
				local gags = s.gags
				assert(gags)
				gags.served.effect = "confetti"
			end) > 0).toBe(true)
			expect(problemsWith(function(s)
				local gags = s.gags
				assert(gags)
				gags.arrival.color = "pink"
			end) > 0).toBe(true)
		end)

		it("validate wants a gag's point on the game-ready mesh too", function()
			local withMesh = copy(Pellicano) :: Species
			local mesh = withMesh.mesh
			assert(mesh, "the Pellicano has a mesh")
			for index, point in mesh.points do
				if point.name == "BeakTip" then
					table.remove(mesh.points, index)
					break
				end
			end
			local found = false
			for _, problem in CreatureSpec.validate(withMesh) do
				if string.find(problem, "no point BeakTip", 1, true) then
					found = true
				end
			end
			expect(found).toBe(true)
		end)

		it("the server plays a creature's served gag, the client its word, sound and burst", function()
			local npcs = fs.readFile("src/server/Systems/GuestNpcs.luau")
			expect(
				string.find(npcs, "local seconds, atYou = Creatures.playServed(npc.model)", 1, true) ~= nil
			).toBe(true)
			expect(string.find(npcs, 'playAction(npc.model, "Snap")', 1, true)).toBeNil()
			local client = fs.readFile("src/client/Controllers/CreatureController.luau")
			expect(string.find(client, "CreatureSpec.gagsOf(rig.species)", 1, true) ~= nil).toBe(true)
			expect(string.find(client, "CreatureFx.word(rig, gag.point, gag.text", 1, true) ~= nil).toBe(true) -- the words live in the sheets
		end)
	end)

	describe("a served star's moment at the counter (GuestNpcs)", function()
		local npcs = fs.readFile("src/server/Systems/GuestNpcs.luau")
		local function has(text: string): boolean
			return string.find(npcs, text, 1, true) ~= nil
		end

		local moment = string.match(npcs, "local function starMoment%(.-\nend\n") or ""
		-- Where `text` starts in starMoment; an error if it isn't there.
		local function at(text: string): number
			local found = string.find(moment, text, 1, true)
			assert(found, `starMoment has no "{text}"`)
			return found
		end

		it("takes its snacks after the gag, so the bucket never covers the kiss", function()
			expect(at("Creatures.playServed(npc.model)") < at("task.wait(seconds)")).toBe(true)
			expect(at("task.wait(seconds)") < at("attachSnacks(npc, items)")).toBe(true)
			expect(at("attachSnacks(npc, items)") < at("refresh(owner)")).toBe(true) -- then on to its seat
		end)

		it("gets to the counter first when it is served on the way there", function()
			expect(at("npc.onStage = true") < at("while npc.walking")).toBe(true) -- the line waits from the sale on
			expect(at("while npc.walking") < at("Creatures.playServed(npc.model)")).toBe(true)
			expect(has("local GAG_WAIT_SECONDS = 8")).toBe(true) -- and never waits for ever
		end)

		it("carries every piece of a snack along with it, bands and popcorn", function()
			expect(has("moveSnack(snack, holder.CFrame * at * turn)")).toBe(true)
			expect(has("snack.CFrame = holder")).toBe(false)
		end)

		it("holds the line and its own walk until the gag ends", function()
			expect(has('placeLine(state.snackOrders, snackLine, "Snack", onStage)')).toBe(true)
			expect(has("if present[guestId] or npc.onStage or npc.phase")).toBe(true)
		end)

		it("stands a snack on a hand's Palm, where a mesh has one", function()
			expect(has('holder:FindFirstChild("Palm")')).toBe(true)
		end)
	end)

	describe("variants and the game-ready model", function()
		it("a variant with no look of its own shows its recoloured stand-in, not the base's mesh", function()
			local plain = CreatureSpec.variant(Pellicano, {
				id = "PlainPellicano",
				displayName = "Plain Pellicano",
				rarity = "Mythic",
				recolor = {},
			})
			expect(plain.mesh).toBeNil()
			local golden = CreatureSpec.variant(Pellicano, GoldenPellicano)
			expect(golden.mesh ~= nil).toBe(true) -- the gold wash over the same mesh
		end)
	end)

	describe("in the game", function()
		local source = fs.readFile("src/shared/Creatures/init.luau")

		it("comes as a Legendary after the walrus and before the Pellicano, the headliner (D-103)", function()
			expect(
				string.find(
					source,
					'Legendary = { "GluGluTricheco", "MuahMuahStellina", "CiakCiakPellicano" }',
					1,
					true
				) ~= nil
			).toBe(true)
			expect(string.find(source, 'Mythic = { "DiamondStellina", "GoldenPellicano" }', 1, true) ~= nil).toBe(
				true
			)
		end)

		it("builds the parts her mesh leaves out in view, with their words", function()
			expect(
				string.find(
					source,
					"if template and not CreatureSpec.showsPart(mesh, spec.name) then",
					1,
					true
				) ~= nil
			).toBe(true)
			expect(string.find(source, "if CreatureSpec.showsPart(mesh, label.part) then", 1, true) ~= nil).toBe(
				true
			)
		end)

		it("builds Diamond Stellina from Stellina's sheet", function()
			expect(string.find(source, "CreatureSpec.variant(Stellina, DiamondStellina)", 1, true) ~= nil).toBe(
				true
			)
		end)
	end)
end
