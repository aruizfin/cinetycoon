--!strict
-- Pure description of a creature rig (Decisions D-010 to D-012).
-- No Roblox APIs and no requires, so it runs in Studio and in Lune tests.
--
-- A species sheet (src/shared/Creatures/<Species>.luau) lists Parts in the
-- REST POSE, in model space: studs, the floor at y = 0, the creature facing
-- -Z (Roblox "forward"), its right side at +X. Creatures/init.luau turns the
-- sheet into a Model: one invisible HumanoidRootPart, the parts, a Motor6D per
-- joint (the "bones") and a Weld for every decoration part.
--
-- Every species uses the SAME skeleton (docs/03-ART-PIPELINE.md, "one shared
-- skeleton"), so one set of poses and, later, one set of Blender animations
-- works for all of them:
--
--   HumanoidRootPart
--   +- Hips --+- Spine --+- Neck -- Head -- Mouth (optional)
--             |          +- LeftArm, RightArm
--             +- LeftLeg, RightLeg
--             +- Tail (optional)

export type Vec3 = { number } -- { x, y, z }

export type PartSpec = {
	name: string,
	size: Vec3,
	position: Vec3, -- centre, rest pose, model space
	rotation: Vec3?, -- degrees around X, Y, Z (CFrame.Angles order)
	color: string, -- hex, e.g. "F5F3EC"
	material: string?, -- a key of CreatureSpec.MATERIALS; default SmoothPlastic
	shape: string?, -- "Block" (default), "Ball", "Cylinder" or "Wedge"
	attachTo: string?, -- decoration: welded to this part. Bones leave it nil.
}

export type JointSpec = {
	bone: string, -- the part that moves (Motor6D.Part1); also the pose key
	parent: string, -- the part it hangs from (Motor6D.Part0)
	pivot: Vec3, -- the hinge point, rest pose, model space
}

export type LabelSpec = {
	part: string,
	face: string, -- "Left", "Right", "Front", "Back", "Top" or "Bottom"
	title: string,
	subtitle: string,
	color: string,
}

export type PointSpec = {
	name: string, -- becomes an Attachment; effects come out of it
	part: string,
	offset: Vec3, -- from the part's centre, in the part's space
}

export type Sounds = {
	-- Sound asset IDs ("rbxassetid://123"). Empty string = no sound yet.
	arrival: string, -- the spawn fanfare
	snap: string, -- the "CIAK!" when served
}

export type Species = {
	id: string, -- also the Model's name, e.g. "CiakCiakPellicano"
	displayName: string,
	rarity: string, -- "Rare", "Epic", "Legendary" or "Mythic"
	rootSize: Vec3,
	hipHeight: number, -- floor to the bottom of HumanoidRootPart
	seatHeight: number, -- seat cushion to the root's centre when seated (GuestNpcs SIT_HEIGHT)
	sitDrop: number, -- how far the body lowers, relative to the root, when seated
	parts: { PartSpec },
	joints: { JointSpec },
	labels: { LabelSpec },
	points: { PointSpec },
	sounds: Sounds,
}

local CreatureSpec = {}

CreatureSpec.ROOT = "HumanoidRootPart"

-- Bone -> the bone it must hang from. Required bones first.
CreatureSpec.SKELETON = table.freeze({
	Hips = "HumanoidRootPart",
	Spine = "Hips",
	Neck = "Spine",
	Head = "Neck",
	LeftArm = "Spine",
	RightArm = "Spine",
	LeftLeg = "Hips",
	RightLeg = "Hips",
	Mouth = "Head",
	Tail = "Hips",
} :: { [string]: string })

CreatureSpec.OPTIONAL_BONES = table.freeze({ Mouth = true, Tail = true } :: { [string]: boolean })

-- Parts other code looks for by name: nametags and effects on "Head", the
-- popcorn bucket in "RightHand" (GuestNpcs, D-018).
CreatureSpec.REQUIRED_PARTS = table.freeze({ "Head", "RightHand" })

CreatureSpec.MATERIALS =
	table.freeze({ "SmoothPlastic", "Plastic", "Metal", "Fabric", "Neon", "Wood", "Glass", "Foil" })
CreatureSpec.SHAPES = table.freeze({ "Block", "Ball", "Cylinder", "Wedge" })
CreatureSpec.FACES = table.freeze({ "Left", "Right", "Front", "Back", "Top", "Bottom" })

local function contains(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function isVec3(value: Vec3): boolean
	return #value == 3
		and type(value[1]) == "number"
		and type(value[2]) == "number"
		and type(value[3]) == "number"
end

local function isHex(value: string): boolean
	return string.match(value, "^%x%x%x%x%x%x$") ~= nil
end

-- Root centre height above the floor when standing.
function CreatureSpec.rootCentreY(species: Species): number
	return species.hipHeight + species.rootSize[2] / 2
end

-- Lowest and highest point of a part (its box, rotated like CFrame.Angles).
function CreatureSpec.verticalExtent(part: PartSpec): (number, number)
	local rotation = part.rotation or { 0, 0, 0 }
	local rx, ry, rz = math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])
	local sx, cx = math.sin(rx), math.cos(rx)
	local sy, cy = math.sin(ry), math.cos(ry)
	local sz, cz = math.sin(rz), math.cos(rz)
	-- Second row of Rx * Ry * Rz: how much each local axis points up.
	local up1 = sx * sy * cz + cx * sz
	local up2 = -sx * sy * sz + cx * cz
	local up3 = -sx * cy
	local half = (math.abs(up1) * part.size[1] + math.abs(up2) * part.size[2] + math.abs(up3) * part.size[3])
		/ 2
	return part.position[2] - half, part.position[2] + half
end

-- Lowest and highest point of the whole creature, standing.
function CreatureSpec.height(species: Species): (number, number)
	local low, high = math.huge, -math.huge
	for _, part in species.parts do
		local bottom, top = CreatureSpec.verticalExtent(part)
		low = math.min(low, bottom)
		high = math.max(high, top)
	end
	return low, high
end

function CreatureSpec.findPart(species: Species, name: string): PartSpec?
	for _, part in species.parts do
		if part.name == name then
			return part
		end
	end
	return nil
end

function CreatureSpec.findJoint(species: Species, bone: string): JointSpec?
	for _, joint in species.joints do
		if joint.bone == bone then
			return joint
		end
	end
	return nil
end

-- The bone a part moves with: itself for a bone, else the end of its attachTo chain.
function CreatureSpec.boneOf(species: Species, partName: string): string?
	local current = partName
	for _ = 1, #species.parts + 1 do
		local part = CreatureSpec.findPart(species, current)
		if part == nil then
			return nil
		end
		local attachTo = part.attachTo
		if attachTo == nil then
			return current
		end
		current = attachTo
	end
	return nil -- a loop; validate() reports it
end

-- The measurements CreaturePose needs (its Body type), read off the sheet:
-- the right leg and the parts that move with it (feet are not rotated).
-- Call only on a sheet that passes validate().
function CreatureSpec.body(species: Species)
	local hips = CreatureSpec.findJoint(species, "Hips")
	local leg = CreatureSpec.findJoint(species, "RightLeg")
	assert(hips and leg, "body() needs the Hips and RightLeg joints")
	local pivot = leg.pivot

	local lowest = math.huge
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == "RightLeg" then
			lowest = math.min(lowest, (CreatureSpec.verticalExtent(part)))
		end
	end
	-- The sole: every leg part that reaches the floor.
	local front, back, side = math.huge, -math.huge, 0
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == "RightLeg" then
			local bottom = CreatureSpec.verticalExtent(part)
			if bottom <= lowest + 0.05 then
				front = math.min(front, part.position[3] - part.size[3] / 2)
				back = math.max(back, part.position[3] + part.size[3] / 2)
				side = math.max(side, math.abs(part.position[1] - pivot[1]) + part.size[1] / 2)
			end
		end
	end
	return {
		sitDrop = species.sitDrop,
		legLength = pivot[2] - lowest,
		toeReach = pivot[3] - front, -- forward is -Z
		heelReach = back - pivot[3],
		soleHalfWidth = side,
		hipSpread = math.abs(pivot[1] - hips.pivot[1]),
		hipDepth = hips.pivot[2] - pivot[2],
		hipForward = pivot[3] - hips.pivot[3],
	}
end

-- Every problem with a species sheet, as readable sentences. Empty = valid.
function CreatureSpec.validate(species: Species): { string }
	local problems: { string } = {}
	local function problem(text: string)
		table.insert(problems, text)
	end

	if not isVec3(species.rootSize) then
		problem("rootSize must be { x, y, z }")
	end
	if species.hipHeight <= 0 then
		problem("hipHeight must be above 0")
	end

	local byName: { [string]: PartSpec } = {}
	for _, part in species.parts do
		if part.name == CreatureSpec.ROOT then
			problem(`{part.name}: the root is made by the code, do not list it`)
		elseif byName[part.name] then
			problem(`{part.name}: two parts have this name`)
		end
		byName[part.name] = part
		if not isVec3(part.size) or not isVec3(part.position) then
			problem(`{part.name}: size and position need 3 numbers`)
		elseif part.size[1] <= 0 or part.size[2] <= 0 or part.size[3] <= 0 then
			problem(`{part.name}: size must be above 0`)
		end
		if part.rotation and not isVec3(part.rotation) then
			problem(`{part.name}: rotation needs 3 numbers`)
		end
		if not isHex(part.color) then
			problem(`{part.name}: color "{part.color}" is not a 6-digit hex colour`)
		end
		if part.material and not contains(CreatureSpec.MATERIALS, part.material) then
			problem(`{part.name}: unknown material "{part.material}"`)
		end
		if part.shape and not contains(CreatureSpec.SHAPES, part.shape) then
			problem(`{part.name}: unknown shape "{part.shape}"`)
		end
	end

	local jointOf: { [string]: JointSpec } = {}
	for _, joint in species.joints do
		local wanted = CreatureSpec.SKELETON[joint.bone]
		if wanted == nil then
			problem(`{joint.bone}: not a bone of the shared skeleton`)
		elseif joint.parent ~= wanted then
			problem(`{joint.bone}: must hang from {wanted}, not {joint.parent}`)
		end
		if jointOf[joint.bone] then
			problem(`{joint.bone}: has two joints`)
		end
		jointOf[joint.bone] = joint
		local part = byName[joint.bone]
		if part == nil then
			problem(`{joint.bone}: joint has no part with that name`)
		elseif part.attachTo ~= nil then
			problem(`{joint.bone}: a bone moves on its joint, so it cannot also be attached`)
		end
		if joint.parent ~= CreatureSpec.ROOT and byName[joint.parent] == nil then
			problem(`{joint.bone}: parent {joint.parent} is not a part`)
		end
		if not isVec3(joint.pivot) then
			problem(`{joint.bone}: pivot needs 3 numbers`)
		end
	end
	for bone in CreatureSpec.SKELETON do
		if jointOf[bone] == nil and not CreatureSpec.OPTIONAL_BONES[bone] then
			problem(`{bone}: required bone is missing`)
		end
	end

	-- Every part must hang off the root: through bones, or attached to a part that does.
	for _, part in species.parts do
		local current: string = part.name
		local steps = 0
		while current ~= CreatureSpec.ROOT do
			steps += 1
			if steps > #species.parts + 1 then
				problem(`{part.name}: attachments go round in a loop`)
				break
			end
			local joint = jointOf[current]
			if joint then
				current = joint.parent
			else
				local spec = byName[current]
				if spec == nil or spec.attachTo == nil then
					problem(`{part.name}: not connected to the root (no joint and no attachTo)`)
					break
				end
				if byName[spec.attachTo] == nil then
					problem(`{spec.name}: attachTo {spec.attachTo} is not a part`)
					break
				end
				current = spec.attachTo
			end
		end
	end

	for _, name in CreatureSpec.REQUIRED_PARTS do
		if byName[name] == nil then
			problem(`{name}: required part is missing`)
		end
	end
	for _, label in species.labels do
		if byName[label.part] == nil then
			problem(`label "{label.title}": part {label.part} does not exist`)
		end
		if not contains(CreatureSpec.FACES, label.face) then
			problem(`label "{label.title}": unknown face "{label.face}"`)
		end
		if not isHex(label.color) then
			problem(`label "{label.title}": color is not a 6-digit hex colour`)
		end
	end
	for _, point in species.points do
		if byName[point.part] == nil then
			problem(`point {point.name}: part {point.part} does not exist`)
		end
	end
	return problems
end

-- A recoloured copy of a species (D-045: the Mythic Golden Pellicano is the
-- Pellicano in gold). `recolor` maps a colour of the base sheet (hex) to its
-- new colour, and optionally a new material; parts and labels in any other
-- colour keep theirs. Same parts, joints, points, sizes and sounds, so every
-- rule the base passes still holds. Nothing in `base` changes.
export type Recolor = { color: string, material: string? }
export type Variant = {
	id: string,
	displayName: string,
	rarity: string,
	recolor: { [string]: Recolor }, -- base colour, upper case, e.g. "F5F3EC"
}

function CreatureSpec.variant(base: Species, variant: Variant): Species
	local parts: { PartSpec } = {}
	for _, part in base.parts do
		local copy = table.clone(part)
		local swap = variant.recolor[string.upper(part.color)]
		if swap then
			copy.color = swap.color
			copy.material = swap.material or part.material
		end
		table.insert(parts, copy)
	end
	local labels: { LabelSpec } = {}
	for _, label in base.labels do
		local copy = table.clone(label)
		local swap = variant.recolor[string.upper(label.color)]
		if swap then
			copy.color = swap.color
		end
		table.insert(labels, copy)
	end
	local species = table.clone(base)
	species.id = variant.id
	species.displayName = variant.displayName
	species.rarity = variant.rarity
	species.parts = parts
	species.labels = labels
	return species
end

return CreatureSpec
