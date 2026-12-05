--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")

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

		it("uses the same seat height as GuestNpcs", function()
			local source = fs.readFile("src/server/Systems/GuestNpcs.luau")
			local value = string.match(source, "local SIT_HEIGHT = ([%d%.]+)")
			assert(value, "SIT_HEIGHT not found in GuestNpcs.luau")
			expect(tonumber(value)).toBe(species.seatHeight)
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
end
