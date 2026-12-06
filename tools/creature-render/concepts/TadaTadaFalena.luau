--!strict
-- CONCEPT species sheet: TADA TADA FALENA (Epic). Not in the game yet.
-- A fluffy moth whose wings ARE red velvet theatre curtains with a gold
-- fringe, hanging from a velvet valance at its shoulders. Arrives with a
-- stage bow; served: "TADÀ!" and the curtains swing open. Like any moth it
-- loves the projector's light. Design card: docs/creatures/ROSTER.md.
--
-- Same format as src/shared/Creatures/CiakCiakPellicano.luau: studs, rest
-- pose, the floor at y = 0, facing -Z, right side at +X.

type Vec3 = { number }
type Part = {
	name: string,
	size: Vec3,
	position: Vec3,
	rotation: Vec3?,
	color: string,
	material: string?,
	shape: string?,
	attachTo: string?,
}
type Joint = { bone: string, parent: string, pivot: Vec3 }

local FLUFF = "F2E7CF"
local FLUFF_SHADE = "E3D2AE"
local VELVET = "A3162D"
local VELVET_DARK = "73101F"
local GOLD = "E8B53A"
local EYE = "16131C"
local WHITE = "FFFFFF"
local LEG = "4A3426"
local BLUSH = "F2B8A8"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY: a fluffy cream moth.
add({
	name = "Hips",
	size = { 2.0, 1.3, 1.8 },
	position = { 0, 2.45, 0.15 },
	color = FLUFF,
	material = "Fabric",
})
add({
	name = "Spine",
	size = { 2.2, 1.4, 1.8 },
	position = { 0, 3.75, 0.05 },
	color = FLUFF,
	material = "Fabric",
})
add({
	name = "Ruff", -- seen through the gap in the curtains
	attachTo = "Spine",
	size = { 1.5, 0.9, 0.2 },
	position = { 0, 3.6, -0.92 },
	color = FLUFF_SHADE,
	material = "Fabric",
})
add({
	name = "Valance", -- the pelmet the curtains hang from
	attachTo = "Spine",
	size = { 2.9, 0.55, 2.1 },
	position = { 0, 4.35, 0 },
	color = VELVET,
	material = "Fabric",
})
add({
	name = "ValanceTrim",
	attachTo = "Spine",
	size = { 2.95, 0.14, 2.15 },
	position = { 0, 4.06, 0 },
	color = GOLD,
})
add({ name = "Neck", size = { 1.0, 0.4, 1.0 }, position = { 0, 4.75, -0.05 }, color = FLUFF_SHADE })

-- HEAD: big dark moth eyes, a fluffy tuft, feathery gold antennae.
add({
	name = "Head",
	size = { 2.0, 1.75, 1.8 },
	position = { 0, 5.75, -0.15 },
	color = FLUFF,
	material = "Fabric",
})
add({
	name = "Tuft",
	attachTo = "Head",
	size = { 1.3, 0.45, 1.1 },
	position = { 0, 6.75, -0.1 },
	color = FLUFF_SHADE,
	material = "Fabric",
})
add({
	name = "Smile",
	attachTo = "Head",
	size = { 0.3, 0.07, 0.05 },
	position = { 0, 5.15, -1.08 },
	color = EYE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.14, 0.95, 0.95 },
		position = { 0.53 * sign, 5.85, -1.08 },
		rotation = { 0, 90, 0 },
		color = EYE,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Head",
		size = { 0.2, 0.2, 0.05 },
		position = { 0.53 * sign - 0.17, 6.05, -1.17 },
		color = WHITE,
	})
	add({
		name = `{name}Cheek`,
		attachTo = "Head",
		size = { 0.38, 0.18, 0.05 },
		position = { 0.72 * sign, 5.28, -1.08 },
		color = BLUSH,
	})
	add({
		name = `{name}Antenna`, -- a flat feather, like a moth's
		attachTo = "Head",
		size = { 0.07, 1.35, 0.62 },
		position = { 0.72 * sign, 6.82, -0.3 },
		rotation = { 12, 0, -34 * sign },
		color = GOLD,
	})
end

-- WINGS = CURTAINS (the arms). Closed, they hang in front of the body with a
-- gap in the middle; rolling the arms out opens them.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 1.35, 3.7, 0.3 },
		position = { 0.85 * sign, 2.45, -1.05 },
		color = VELVET,
		material = "Fabric",
	})
	for index, x in { 0.5, 1.15 } do
		add({
			name = `{name}Pleat{index}`,
			attachTo = `{name}Arm`,
			size = { 0.12, 3.7, 0.06 },
			position = { x * sign, 2.45, -1.22 },
			color = VELVET_DARK,
			material = "Fabric",
		})
	end
	add({
		name = `{name}Fringe`,
		attachTo = `{name}Arm`,
		size = { 1.4, 0.22, 0.34 },
		position = { 0.85 * sign, 0.66, -1.05 },
		color = GOLD,
	})
	add({
		name = `{name}Hand`, -- a gold tie-back knob; the right one holds the popcorn
		attachTo = `{name}Arm`,
		shape = "Ball",
		size = { 0.4, 0.4, 0.4 },
		position = { 0.3 * sign, 2.2, -1.35 },
		color = GOLD,
	})
end

-- LEGS: thin and dark.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({ name = `{name}Leg`, size = { 0.4, 1.65, 0.4 }, position = { 0.55 * sign, 1.05, 0.1 }, color = LEG })
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.75, 0.22, 1.0 },
		position = { 0.55 * sign, 0.11, -0.12 },
		color = LEG,
	})
end

-- ABDOMEN (bone "Tail"): fluffy, with two bands.
add({
	name = "Tail",
	size = { 1.5, 1.5, 1.4 },
	position = { 0, 2.75, 1.45 },
	color = FLUFF,
	material = "Fabric",
})
for index, y in { 2.4, 3.1 } do
	add({
		name = `Band{index}`,
		attachTo = "Tail",
		size = { 1.56, 0.18, 1.46 },
		position = { 0, y, 1.45 },
		color = FLUFF_SHADE,
		material = "Fabric",
	})
end

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.6, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.1, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.6, -0.05 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 4.9, -0.1 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.25, 4.2, -0.75 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.25, 4.2, -0.75 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.55, 1.85, 0.1 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.55, 1.85, 0.1 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 2.8, 0.85 } },
}

return {
	id = "TadaTadaFalena",
	displayName = "Tada Tada Falena",
	rarity = "Epic",
	-- Root centre at 2.6 studs. Body bottom 0.8 below it; seated it drops 0.6
	-- more, onto a cushion 1.4 below the root.
	rootSize = { 2, 2, 1 },
	hipHeight = 1.6,
	seatHeight = 1.4,
	sitDrop = 0.6,
	parts = parts,
	joints = joints,
	labels = {
		{ part = "Valance", face = "Front", title = "TADÀ!", subtitle = "", color = GOLD },
	},
	points = {
		{ name = "BeakTip", part = "Head", offset = { 0, -0.6, -0.95 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.75, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -1.3 } },
	},
	sounds = { arrival = "", snap = "" },
}
