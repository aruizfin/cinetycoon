--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local Audience = require("../src/shared/Logic/Audience")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")
local Opossum = require("../src/shared/Creatures/BuBuOpossum")
local GoldenPellicano = require("../src/shared/Creatures/GoldenPellicano")
local CreaturePose = require("../src/shared/Logic/CreaturePose")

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

local function isInside(point: { number }, part: CreatureSpec.PartSpec, margin: number): boolean
	for axis = 1, 3 do
		if math.abs(point[axis] - part.position[axis]) > part.size[axis] / 2 + margin then
			return false
		end
	end
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: Species = Pellicano

	describe("Ciak Ciak Pellicano sheet", function()
		it("passes every rule", function()
			local problems = CreatureSpec.validate(species)
			if #problems > 0 then
				error(table.concat(problems, "\n"))
			end
		end)

		it("stands on the floor", function()
			local low = CreatureSpec.height(species)
			expect(near(low, 0, 0.01)).toBe(true)
		end)

		it("is Legendary-sized: taller than an avatar, shorter than a doorway", function()
			local low, high = CreatureSpec.height(species)
			local height = high - low
			expect(height >= 6.5 and height <= 8.5).toBe(true)
		end)

		it("keeps the part count phone-friendly", function()
			expect(#species.parts <= 80).toBe(true)
		end)

		it("sits on the cushion: seated body bottom = root centre - seat height", function()
			local hips = CreatureSpec.findPart(species, "Hips")
			assert(hips, "no Hips")
			local hipsBottom = hips.position[2] - hips.size[2] / 2
			local seatedBottom = hipsBottom - species.sitDrop
			local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
			expect(near(seatedBottom, cushion, 0.05)).toBe(true)
		end)

		it("uses the same seat height as GuestNpcs (Logic/Audience, which seated figures use too)", function()
			local source = fs.readFile("src/server/Systems/GuestNpcs.luau")
			assert(
				string.find(source, "local SIT_HEIGHT = Audience.SIT_HEIGHT", 1, true),
				"GuestNpcs' SIT_HEIGHT is not Audience.SIT_HEIGHT"
			)
			expect(Audience.SIT_HEIGHT).toBe(species.seatHeight)
		end)

		it("puts every hinge where its two parts meet", function()
			for _, joint in species.joints do
				local child = CreatureSpec.findPart(species, joint.bone)
				assert(child, joint.bone)
				local touchesChild = isInside(joint.pivot, child, 0.35)
				local touchesParent = joint.parent == CreatureSpec.ROOT
				if not touchesParent then
					local parent = CreatureSpec.findPart(species, joint.parent)
					assert(parent, joint.parent)
					touchesParent = isInside(joint.pivot, parent, 0.35)
				end
				if not (touchesChild and touchesParent) then
					error(`{joint.bone} hinge is not where it meets {joint.parent}`)
				end
			end
		end)

		it("holds the popcorn in the wing, so the bucket moves with it", function()
			local hand = CreatureSpec.findPart(species, "RightHand")
			assert(hand, "no RightHand")
			expect(hand.attachTo).toBe("RightArm")
		end)

		it("writes the slate on both sides", function()
			local faces = {}
			for _, label in species.labels do
				if label.part == "Slate" then
					faces[label.face] = true
				end
			end
			expect(faces.Left).toBe(true)
			expect(faces.Right).toBe(true)
		end)

		it("has the effect points the client uses", function()
			local names = {}
			for _, point in species.points do
				names[point.name] = point.part
			end
			expect(names.BeakTip).toBe("Mouth")
			expect(names.AboveHead).toBe("Head")
			expect(names.ChestFx).toBe("Spine")
		end)

		it("reads its walking measurements off the sheet", function()
			local body = CreatureSpec.body(species)
			expect(near(body.legLength, 2.4, 1e-9)).toBe(true)
			expect(near(body.toeReach, 0.85, 1e-9)).toBe(true)
			expect(near(body.heelReach, 0.45, 1e-9)).toBe(true)
			expect(near(body.soleHalfWidth, 0.5, 1e-9)).toBe(true)
			expect(near(body.hipSpread, 0.8, 1e-9)).toBe(true)
			expect(near(body.hipDepth, 0.8, 1e-9)).toBe(true)
			expect(body.sitDrop).toBe(species.sitDrop)
		end)

		it("finds the bone each decoration moves with", function()
			expect(CreatureSpec.boneOf(species, "RightFoot")).toBe("RightLeg")
			expect(CreatureSpec.boneOf(species, "ReelHole1")).toBe("Spine")
			expect(CreatureSpec.boneOf(species, "Head")).toBe("Head")
			expect(CreatureSpec.boneOf(species, "Nope")).toBeNil()
		end)

		it("is a Legendary with a sing-song name", function()
			expect(species.rarity).toBe("Legendary")
			expect(species.id).toBe("CiakCiakPellicano")
		end)
	end)

	describe("validate catches broken sheets", function()
		it("a missing required bone", function()
			local broken = copy(species)
			for index, joint in broken.joints do
				if joint.bone == "Neck" then
					table.remove(broken.joints, index)
					break
				end
			end
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)

		it("a bone on the wrong parent", function()
			local broken = copy(species)
			for _, joint in broken.joints do
				if joint.bone == "Head" then
					joint.parent = "Spine"
				end
			end
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)

		it("a bad colour, shape or material", function()
			local broken = copy(species)
			broken.parts[1].color = "red"
			broken.parts[2].shape = "Star"
			broken.parts[3].material = "Gold"
			expect(#CreatureSpec.validate(broken) >= 3).toBe(true)
		end)

		it("a decoration attached to nothing", function()
			local broken = copy(species)
			table.insert(
				broken.parts,
				{ name = "Floating", size = { 1, 1, 1 }, position = { 0, 9, 0 }, color = "FFFFFF" }
			)
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)

		it("attachments that loop", function()
			local broken = copy(species)
			table.insert(broken.parts, {
				name = "LoopA",
				attachTo = "LoopB",
				size = { 1, 1, 1 },
				position = { 0, 9, 0 },
				color = "FFFFFF",
			})
			table.insert(broken.parts, {
				name = "LoopB",
				attachTo = "LoopA",
				size = { 1, 1, 1 },
				position = { 0, 9, 0 },
				color = "FFFFFF",
			})
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)

		it("two parts with the same name", function()
			local broken = copy(species)
			table.insert(broken.parts, copy(broken.parts[1]))
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)

		it("a missing RightHand (popcorn needs it)", function()
			local broken = copy(species)
			for index, part in broken.parts do
				if part.name == "RightHand" then
					table.remove(broken.parts, index)
					break
				end
			end
			expect(#CreatureSpec.validate(broken) > 0).toBe(true)
		end)
	end)

	describe("verticalExtent", function()
		it("measures an upright box exactly", function()
			local low, high = CreatureSpec.verticalExtent({
				name = "Box",
				size = { 1, 2, 1 },
				position = { 0, 5, 0 },
				color = "FFFFFF",
			})
			expect(near(low, 4, 1e-9)).toBe(true)
			expect(near(high, 6, 1e-9)).toBe(true)
		end)

		it("turns the X size upright for a 90 degree roll", function()
			local low, high = CreatureSpec.verticalExtent({
				name = "Disc",
				size = { 0.4, 2, 2 },
				position = { 0, 5, 0 },
				rotation = { 0, 0, 90 },
				color = "FFFFFF",
			})
			expect(near(low, 4.8, 1e-9)).toBe(true)
			expect(near(high, 5.2, 1e-9)).toBe(true)
		end)
	end)

	describe("Golden Pellicano, the Mythic (D-045)", function()
		local golden = CreatureSpec.variant(species, GoldenPellicano)

		local function partOf(sheet: Species, name: string): CreatureSpec.PartSpec
			local part = CreatureSpec.findPart(sheet, name)
			assert(part, `no part {name}`)
			return part
		end

		it("passes every rule", function()
			local problems = CreatureSpec.validate(golden)
			if #problems > 0 then
				error(table.concat(problems, "\n"))
			end
		end)

		it("is a Mythic with its own id and name", function()
			expect(golden.rarity).toBe("Mythic")
			expect(golden.id).toBe("GoldenPellicano")
			expect(golden.displayName).toBe("Golden Pellicano")
		end)

		it("is the Pellicano's rig: same parts, bones, points, seat and sounds", function()
			expect(#golden.parts).toBe(#species.parts)
			for index, part in species.parts do
				local other = golden.parts[index]
				expect(other.name).toBe(part.name)
				expect(other.attachTo).toBe(part.attachTo)
				expect(other.shape).toBe(part.shape)
				for axis = 1, 3 do
					expect(other.size[axis]).toBe(part.size[axis])
					expect(other.position[axis]).toBe(part.position[axis])
				end
			end
			expect(golden.joints).toBe(species.joints)
			expect(golden.points).toBe(species.points)
			expect(golden.seatHeight).toBe(species.seatHeight)
			expect(golden.hipHeight).toBe(species.hipHeight)
			expect(golden.sounds).toBe(species.sounds)
		end)

		it("turns the feathers, wings and legs to gold foil and lights the medallion", function()
			for _, name in { "Hips", "Head", "LeftArm", "Belly", "RightLeg" } do
				local part = partOf(golden, name)
				expect(part.material).toBe("Foil")
				expect(part.color == partOf(species, name).color).toBe(false)
			end
			expect(partOf(golden, "Medallion").material).toBe("Neon")
		end)

		it("keeps the beret, slate, flight feathers and eyes, so it still reads as the director", function()
			for _, name in { "Beret", "Slate", "Mouth", "LeftWingtip", "RightEye", "RightPupil" } do
				local part, base = partOf(golden, name), partOf(species, name)
				expect(part.color).toBe(base.color)
				expect(part.material).toBe(base.material)
			end
			for index, label in species.labels do
				expect(golden.labels[index].color).toBe(label.color)
				expect(golden.labels[index].title).toBe(label.title)
			end
		end)

		it("recolours only colours the Pellicano has (a typo would change nothing)", function()
			local used: { [string]: boolean } = {}
			for _, part in species.parts do
				used[string.upper(part.color)] = true
			end
			for _, label in species.labels do
				used[string.upper(label.color)] = true
			end
			for color, swap in GoldenPellicano.recolor do
				if not used[color] then
					error(`recolor key {color} is not a colour of the Pellicano`)
				end
				expect(string.match(swap.color, "^%x%x%x%x%x%x$") ~= nil).toBe(true)
			end
		end)

		it("leaves the Pellicano itself untouched", function()
			expect(species.rarity).toBe("Legendary")
			expect(species.id).toBe("CiakCiakPellicano")
			local hips = partOf(species, "Hips")
			expect(hips.color).toBe("F5F3EC")
			expect(hips.material).toBeNil()
			expect(partOf(species, "Medallion").material).toBe("Metal")
		end)

		it(
			"is the species Creatures sends for a Mythic guest, its headliner (D-081 adds Diamond Stellina)",
			function()
				local source = fs.readFile("src/shared/Creatures/init.luau")
				expect(
					string.find(source, 'Mythic = { "GoldenPellicano", "DiamondStellina" }', 1, true) ~= nil
				).toBe(true)
				expect(
					string.find(source, "CreatureSpec.variant(Pellicano, GoldenPellicano)", 1, true) ~= nil
				).toBe(true)
			end
		)
	end)
	describe("the game-ready models (D-046, D-066, D-088)", function()
		local mesh = species.mesh
		assert(mesh, "the Pellicano has no mesh")
		local v01 = mesh.fallback
		assert(v01, "the Pellicano's model has no fallback")
		local chain = CreatureSpec.meshChain(species)
		local golden = CreatureSpec.variant(species, GoldenPellicano)
		-- The belly's lowest point above the feet: v01's measured in the Studio
		-- import test (2026-12-24, an EditableMesh read of the uploaded mesh);
		-- v02's from its FBX (Pellicano_specs_v02_eyesB.json), the same.
		local BELLY = 1.95
		local V01_MESH, V01_TEXTURE = 88381187413127, 85688487839388

		it("shows v02 with the big friendly eyes, with v01 behind it (D-088)", function()
			expect(mesh.version).toBe("v02")
			expect(v01.version).toBe("v01")
			expect(v01.fallback).toBeNil() -- after v01, the blocky stand-in
			expect(#chain).toBe(2)
			expect(chain[1]).toBe(mesh)
			expect(chain[2]).toBe(v01)
		end)

		it("keeps v01's mesh and texture from the import test", function()
			expect(v01.meshId).toBe(V01_MESH)
			expect(v01.textureId).toBe(V01_TEXTURE)
		end)

		it("gives v02 the mesh and texture its own import uploaded (the eyes are repainted)", function()
			expect(mesh.meshId).toBe(91315539401119)
			expect(mesh.textureId).toBe(126114899951688)
		end)

		it("picks the model with one setting in the sheet", function()
			local sheet = fs.readFile("src/shared/Creatures/CiakCiakPellicano.luau")
			expect(string.find(sheet, 'local MODEL: string = "v02"', 1, true) ~= nil).toBe(true)
			expect(string.find(sheet, 'if MODEL == "v01" then V01 else V02', 1, true) ~= nil).toBe(true)
		end)

		it("measures v02 like its FBX: narrower, a longer tail, the beak where it was", function()
			expect(near(mesh.size[1], 3.83, 0.001)).toBe(true)
			expect(near(mesh.size[2], 8.408, 0.001)).toBe(true)
			expect(near(mesh.size[3], 8.43, 0.001)).toBe(true)
			-- Both beaks reach z = -5.67; v02's tail fan reaches 0.17 further back.
			for _, model in chain do
				expect(near(model.center[3] - model.size[3] / 2, -5.67, 0.01)).toBe(true)
			end
			expect(near(mesh.center[3] + mesh.size[3] / 2, 2.76, 0.01)).toBe(true)
			expect(near(v01.center[3] + v01.size[3] / 2, 2.59, 0.01)).toBe(true)
		end)

		it("stands every model on the floor, Legendary-sized", function()
			for _, model in chain do
				expect(near(model.center[2] - model.size[2] / 2, 0, 0.01)).toBe(true)
				expect(model.size[2] >= 6.5 and model.size[2] <= 8.5).toBe(true)
				expect(near(CreatureSpec.meshTop(model), 8.408, 0.01)).toBe(true)
			end
			expect(near(CreatureSpec.top(species), 8.408, 0.01)).toBe(true)
		end)

		it("is about as big as the stand-in, so lines, seats and lights still fit", function()
			local low, high = CreatureSpec.height(species)
			for _, model in chain do
				expect(math.abs(model.size[2] - (high - low)) < 0.6).toBe(true)
				expect(model.size[1] <= 5.2).toBe(true) -- the brief's widest
			end
		end)

		it("has a bone for every joint, named and placed like the stand-in's, under a Root", function()
			local bones = CreatureSpec.meshBones(species)
			expect(#bones).toBe(#species.joints + 1) -- 11 for the Pellicano
			expect(bones[1].name).toBe("Root")
			expect(bones[1].parent).toBeNil()
			local seen: { [string]: boolean } = {}
			for _, bone in bones do
				local parent = bone.parent
				if parent then
					expect(seen[parent]).toBe(true) -- parents come first
				end
				seen[bone.name] = true
			end
			for _, joint in species.joints do
				local found: CreatureSpec.MeshBone? = nil
				for _, bone in bones do
					if bone.name == joint.bone then
						found = bone
					end
				end
				assert(found, `no bone {joint.bone}`)
				expect(found.parent).toBe(if joint.parent == CreatureSpec.ROOT then "Root" else joint.parent)
				for axis = 1, 3 do
					expect(found.position[axis]).toBe(joint.pivot[axis])
				end
			end
		end)

		it("names its bones after the joints the client poses", function()
			for _, bone in CreatureSpec.meshBones(species) do
				if bone.name ~= "Root" then
					expect(table.find(CreaturePose.JOINTS, bone.name) ~= nil).toBe(true)
				end
			end
		end)

		it("has every bone inside each model's box (a wrong centre would push them out)", function()
			for _, model in chain do
				for _, bone in CreatureSpec.meshBones(species) do
					for axis = 1, 3 do
						local away = math.abs(bone.position[axis] - model.center[axis])
						expect(away <= model.size[axis] / 2 + 0.01).toBe(true)
					end
				end
			end
		end)

		it("keeps only the bone parts and the hands under the mesh", function()
			local kept = CreatureSpec.meshParts(species)
			expect(#kept).toBe(#species.joints + 2)
			local names: { [string]: boolean } = {}
			for _, part in kept do
				names[part.name] = true
			end
			for _, name in { "Head", "Mouth", "Spine", "LeftHand", "RightHand" } do
				expect(names[name]).toBe(true)
			end
			expect(names.Beret).toBeNil()
			expect(names.Slate).toBeNil()
		end)

		it("rests either model's belly on the cushion when seated", function()
			-- Seated, the root is seatHeight over the cushion and the body
			-- drops sitDrop: the belly ends up on the cushion.
			for _, model in chain do
				local belly = model.seatHeight - species.sitDrop - (CreatureSpec.rootCentreY(species) - BELLY)
				expect(near(belly, 0, 0.01)).toBe(true)
			end
		end)

		it("puts the effect points on its beak tip, over its beret and on its film reel", function()
			for _, model in chain do
				local byName: { [string]: CreatureSpec.MeshPoint } = {}
				for _, point in model.points do
					byName[point.name] = point
				end
				for _, point in species.points do
					expect(byName[point.name] ~= nil).toBe(true) -- every point the client looks for
				end
				local tip = byName.BeakTip
				expect(tip.part).toBe("Mouth")
				expect(tip.position[3] <= model.center[3] - model.size[3] / 2 + 0.2).toBe(true)
				expect(byName.AboveHead.position[2] > CreatureSpec.meshTop(model)).toBe(true)
				expect(byName.ChestFx.part).toBe("Spine")
			end
		end)

		it("turns both models' bones like the import (the Root turned round, Blender's axes)", function()
			for _, model in chain do
				expect(model.boneTurn).toBe(180)
			end
		end)

		it("makes the Golden Pellicano gold on every model, on the same meshes and bones", function()
			local goldChain = CreatureSpec.meshChain(golden)
			expect(#goldChain).toBe(#chain)
			for index, goldMesh in goldChain do
				local model = chain[index]
				expect(goldMesh.meshId).toBe(model.meshId)
				expect(goldMesh.textureId).toBe(model.textureId)
				expect(goldMesh.version).toBe(model.version)
				expect(goldMesh.center).toBe(model.center)
				expect(goldMesh.points).toBe(model.points)
				expect(goldMesh.material).toBe("Foil")
				local tint = goldMesh.tint
				assert(tint, "no gold tint")
				expect(string.match(tint, "^%x%x%x%x%x%x$") ~= nil).toBe(true)
				local amount = goldMesh.tintTransparency
				assert(amount, "no tint transparency")
				expect(amount > 0 and amount < 1).toBe(true)
				expect(model.tint).toBeNil() -- the Pellicano itself stays white
				expect(model.material).toBeNil()
			end
			expect(#CreatureSpec.validate(golden)).toBe(0)
		end)

		it("validate catches a broken mesh", function()
			local broken = copy(species)
			local bad = broken.mesh :: CreatureSpec.MeshSpec
			bad.meshId = 0
			bad.tint = "gold"
			table.insert(bad.points, { name = "Hat", part = "Beret", position = { 0, 8, 0 } })
			local problems = table.concat(CreatureSpec.validate(broken), "\n")
			expect(string.find(problems, "asset ids", 1, true) ~= nil).toBe(true)
			expect(string.find(problems, "tint", 1, true) ~= nil).toBe(true)
			expect(string.find(problems, "Beret is not a bone part", 1, true) ~= nil).toBe(true)
		end)

		it("validate catches a broken fallback, one missing a point, or the same mesh twice", function()
			local broken = copy(species)
			local behind = (broken.mesh :: CreatureSpec.MeshSpec).fallback :: CreatureSpec.MeshSpec
			behind.textureId = 1.5
			table.remove(behind.points) -- ChestFx
			local problems = table.concat(CreatureSpec.validate(broken), "\n")
			expect(
				string.find(
					problems,
					"mesh fallback v01: meshId, textureId and the props' meshIds must be asset ids",
					1,
					true
				) ~= nil
			).toBe(true)
			expect(string.find(problems, "mesh fallback v01: no point ChestFx", 1, true) ~= nil).toBe(true)

			local twice = copy(species)
			local front = twice.mesh :: CreatureSpec.MeshSpec
			local back = front.fallback :: CreatureSpec.MeshSpec
			back.meshId = front.meshId
			expect(
				string.find(table.concat(CreatureSpec.validate(twice), "\n"), "a mesh already tried", 1, true)
					~= nil
			).toBe(true)
		end)

		it("follows at most MAX_MESH_CHAIN models, so a loop of fallbacks ends", function()
			local looped = copy(species)
			local front = looped.mesh :: CreatureSpec.MeshSpec
			front.fallback = front -- a loop
			expect(#CreatureSpec.meshChain(looped)).toBe(CreatureSpec.MAX_MESH_CHAIN)
			local problems = table.concat(CreatureSpec.validate(looped), "\n")
			expect(string.find(problems, "(a loop?)", 1, true) ~= nil).toBe(true)
			local golden2 = CreatureSpec.variant(looped, GoldenPellicano)
			expect(#CreatureSpec.meshChain(golden2)).toBe(CreatureSpec.MAX_MESH_CHAIN)
		end)

		it("can keep parts the mesh leaves out in view, hung from a part that stays (D-087)", function()
			local shown = copy(species)
			local with = shown.mesh :: CreatureSpec.MeshSpec
			expect(CreatureSpec.showsPart(mesh, "Beret")).toBe(false) -- the Pellicano's mesh has it all
			with.shown = { "Beret" } -- hangs from the Head, a bone part
			expect(#CreatureSpec.validate(shown)).toBe(0)
			expect(CreatureSpec.showsPart(with, "Beret")).toBe(true)
			expect(#CreatureSpec.meshParts(shown)).toBe(#CreatureSpec.meshParts(species) + 1)
		end)

		it("validate catches parts that can't be kept in view", function()
			local function problemsWith(names: { string }): string
				local broken = copy(species)
				local bad = broken.mesh :: CreatureSpec.MeshSpec
				bad.shown = names
				return table.concat(CreatureSpec.validate(broken), "\n")
			end
			expect(string.find(problemsWith({ "Hat" }), "Hat: not a part", 1, true) ~= nil).toBe(true)
			expect(string.find(problemsWith({ "Beret", "Beret" }), "listed twice", 1, true) ~= nil).toBe(true)
			-- A bone part or a hand: the mesh draws those, so they would show twice.
			expect(string.find(problemsWith({ "Head" }), "Head: the mesh draws it", 1, true) ~= nil).toBe(
				true
			)
			expect(string.find(problemsWith({ "RightHand" }), "RightHand: the mesh draws it", 1, true) ~= nil).toBe(
				true
			)
		end)

		it("lists only the shown model's texture, once, for clients to fetch at join", function()
			local blocky = copy(species)
			blocky.mesh = nil
			local ids = CreatureSpec.textureIds({ species, golden, blocky })
			expect(#ids).toBe(1)
			expect(ids[1]).toBe(mesh.textureId) -- v02's; v01's is fetched only if it walks in
			expect(#CreatureSpec.textureIds({ blocky })).toBe(0)
			expect(#CreatureSpec.meshChain(blocky)).toBe(0)
		end)

		it("builds with the model that loaded: its texture, box, points and seat", function()
			local build = fs.readFile("src/shared/Creatures/init.luau")
			expect(
				string.find(build, "local template, mesh = meshTemplate(species, waitSeconds or 0)", 1, true)
					~= nil
			).toBe(true)
			expect(string.find(build, "for _, mesh in CreatureSpec.meshChain(species) do", 1, true) ~= nil).toBe(
				true
			)
			expect(string.find(build, "top = CreatureSpec.meshTop(mesh)", 1, true) ~= nil).toBe(true)
			expect(
				string.find(build, 'model:SetAttribute("MeshVersion", mesh.version or "")', 1, true) ~= nil
			).toBe(true)
			-- A failed model starts its fallback at once, so the next star finds it ready.
			expect(string.find(build, "meshState(species, fallback)", 1, true) ~= nil).toBe(true)
		end)

		it(
			"is drawn in its body colour, not grey, until its texture shows; clients fetch it at join",
			function()
				expect(CreatureSpec.bodyColor(species)).toBe("F5F3EC") -- a white pelican
				expect(CreatureSpec.bodyColor(golden)).toBe("FFC93C") -- and a gold one
				local build = fs.readFile("src/shared/Creatures/init.luau")
				expect(
					string.find(
						build,
						"body.Color = Color3.fromHex(CreatureSpec.bodyColor(species))",
						1,
						true
					) ~= nil
				).toBe(true)
				local client = fs.readFile("src/client/Controllers/CreatureController.luau")
				expect(string.find(client, "task.spawn(preloadTextures)", 1, true) ~= nil).toBe(true)
				expect(string.find(client, "Creatures.textureIds()", 1, true) ~= nil).toBe(true)
			end
		)

		it("measures the stand-in's top when there is no mesh", function()
			local blocky = copy(species)
			blocky.mesh = nil
			local _, high = CreatureSpec.height(species)
			expect(CreatureSpec.top(blocky)).toBe(high)
		end)
	end)

	describe("props that fall, faces and habits (D-094)", function()
		local fox: CreatureSpec.Species = Volpe
		local opossum: CreatureSpec.Species = Opossum
		local function problems(sheet: CreatureSpec.Species, edit: (any) -> ()): string
			local broken = copy(sheet)
			edit(broken)
			return table.concat(CreatureSpec.validate(broken), "\n")
		end
		local function expectProblem(sheet: CreatureSpec.Species, wanted: string, edit: (any) -> ())
			local found = problems(sheet, edit)
			if string.find(found, wanted, 1, true) == nil then
				error(`no "{wanted}" in: {found}`)
			end
		end

		it("droppedAt: on the floor from its drop to its pick, as often as it is dropped", function()
			local function drop(prop: string): CreatureSpec.Drop
				return { prop = prop, position = { 0, 0, 0 }, rotation = { 0, 0, 0 }, seconds = 0.2 }
			end
			local gag: CreatureSpec.Gag = {
				action = "Mah",
				text = "",
				point = "ChestFx",
				cues = {
					{ at = 0.2, drop = drop("Hat") },
					{ at = 0.4, drop = drop("Cane") },
					{ at = 0.6, pick = { prop = "Hat", seconds = 0.1 } },
					{ at = 0.8, drop = drop("Hat") },
				},
			}
			local function lying(time: number): string
				local names: { string } = {}
				for name in CreatureSpec.droppedAt(gag, time) do
					table.insert(names, name)
				end
				table.sort(names)
				return table.concat(names, " ")
			end
			expect(lying(-1)).toBe("")
			expect(lying(0.1)).toBe("")
			expect(lying(0.2)).toBe("Hat")
			expect(lying(0.5)).toBe("Cane Hat")
			expect(lying(0.7)).toBe("Cane")
			expect(lying(9)).toBe("Cane Hat")
			expect(next(CreatureSpec.droppedAt({ action = "Snap", text = "", point = "BeakTip" }, 1))).toBeNil()
		end)

		it("carried: two snacks at most, without the one that is part of its body", function()
			expect(CreatureSpec.carried(nil, { "Popcorn", "Soda" })).toEqual({ "Popcorn", "Soda" })
			expect(CreatureSpec.carried(nil, { "HotDog", "Soda", "Nachos" })).toEqual({ "HotDog", "Soda" })
			expect(CreatureSpec.carried({ holds = "Popcorn" }, { "Popcorn", "Soda" })).toEqual({ "Soda" })
			expect(CreatureSpec.carried({ holds = "Popcorn" }, { "Popcorn" })).toEqual({})
			expect(CreatureSpec.carried({}, {})).toEqual({})
		end)

		it(
			"validate wants a drop a cue can make: a prop, with numbers, that is picked up only once down",
			function()
				expectProblem(
					fox,
					"gags.served.cues[1]: LeftArm is a bone or a part other code holds on to",
					function(s)
						s.gags.served.cues[1].drop.prop = "LeftArm"
					end
				)
				expectProblem(fox, "gags.served.cues[1]: Hat is not a part of the sheet", function(s)
					s.gags.served.cues[1].drop.prop = "Hat"
				end)
				expectProblem(fox, "a drop's position and rotation need 3 numbers", function(s)
					s.gags.served.cues[1].drop.position = { 1, 2 }
				end)
				expectProblem(fox, "a drop's seconds must be above 0", function(s)
					s.gags.served.cues[1].drop.seconds = 0
				end)
				expectProblem(fox, "a pick's seconds must be above 0", function(s)
					s.gags.served.cues[4].pick.seconds = 0
				end)
				expectProblem(
					fox,
					"gags.served.cues[4]: Hanky is picked up, but no cue before it dropped it",
					function(s)
						s.gags.served.cues[4].pick.prop = "Hanky"
					end
				)
				expectProblem(fox, "mesh: no prop Bib for a cue to drop", function(s)
					s.gags.served.cues[1].drop.prop = "Bib" -- a part of the stand-in only
					s.gags.served.cues[4].pick.prop = "Bib"
				end)
			end
		)

		it("validate wants a face with a name of its own, hidden at rest on the stand-in", function()
			expectProblem(
				opossum,
				"mesh face Body: another part, prop or face of the model has this name",
				function(s)
					s.mesh.faces[1].name = "Body"
				end
			)
			expectProblem(opossum, "mesh face DeadFace: another part, prop or face", function(s)
				table.insert(s.mesh.faces, { name = "DeadFace", textureId = 0 })
			end)
			expectProblem(opossum, "the stand-in's DeadFace must be hidden at rest", function(s)
				for _, part in s.parts do
					if part.name == "DeadFace" then
						part.hidden = nil
					end
				end
			end)
			expectProblem(opossum, "mesh: no prop DeadFace for a cue", function(s)
				s.mesh.faces = nil
			end)
			expectProblem(opossum, "must be asset ids (or all 0", function(s)
				s.mesh.meshId, s.mesh.textureId = 101, 102 -- and the face's still 0
				s.mesh.faces[1].textureId = 0
			end)
			expect(#CreatureSpec.facesOf((species :: any).mesh)).toBe(0) -- the Pellicano has none
		end)

		it("validate wants habits about bones it has, each turned once about a real axis", function()
			expectProblem(fox, "habits.sit Shades: not a bone of this creature", function(s)
				s.habits.sit[1].bone = "Shades"
			end)
			expectProblem(fox, "habits.carry RightArm: turned twice", function(s)
				s.habits.carry[2].bone = "RightArm"
			end)
			expectProblem(fox, "habits.carry LeftArm: axis needs 3 numbers, not all 0", function(s)
				s.habits.carry[2].axis = { 0, 0, 0 }
			end)
			expectProblem(fox, "habits.munch: it has no Mouth bone", function(s)
				for index, joint in s.joints do
					if joint.bone == "Mouth" then
						table.remove(s.joints, index)
						break
					end
				end
			end)
			expect(problems(fox, function(s)
				s.habits = {} -- nothing of its own is fine too
			end)).toBe("")
		end)

		it("gives the poses its habits with its measurements", function()
			expect(CreatureSpec.body(fox).habits).toBe(fox.habits)
			expect(CreatureSpec.body(species).habits).toBeNil()
		end)
	end)
end
