--!strict
-- CONCEPT species sheet: OCCHIO OCCHIO TARSIO (Rare). Not in the game yet.
-- A tiny tarsier whose huge eyes ARE a pair of cardboard 3D cinema glasses:
-- a red lens and a cyan lens. Served: "OCCHIO!" and the glasses pop out
-- toward you, like something flying out of a 3D film. Seated: it ducks
-- whatever flies out of the screen. Design card: docs/creatures/ROSTER.md.
--
-- Same format as src/shared/Creatures/CiakCiakPellicano.luau: studs, rest
-- pose, the floor at y = 0, facing -Z, right side at +X. To put it in the
-- game, move this file into src/shared/Creatures and list it in init.luau.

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

local FUR = "B07A4C"
local FUR_DARK = "8A5A34"
local BELLY = "E8CFA4"
local EAR_INNER = "E9A0A0"
local FRAME = "F4F1E6" -- white cardboard, like real 3D glasses
local RED_LENS = "E5343A" -- left eye, as on real anaglyph glasses
local CYAN_LENS = "1FC8DC" -- right eye
local PUPIL = "15131A"
local GLINT = "FFFFFF"
local NOSE = "6B3E2A"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY: small and round, so the head and the glasses do the talking.
add({ name = "Hips", size = { 1.9, 1.1, 1.6 }, position = { 0, 2.0, 0.1 }, color = FUR })
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 1.4, 0.8, 0.12 },
	position = { 0, 2.0, -0.72 },
	color = BELLY,
})
add({ name = "Spine", size = { 1.7, 0.95, 1.45 }, position = { 0, 2.95, 0.05 }, color = FUR })
add({
	name = "Chest",
	attachTo = "Spine",
	size = { 1.1, 0.7, 0.12 },
	position = { 0, 2.95, -0.7 },
	color = BELLY,
})
add({ name = "Neck", size = { 0.7, 0.35, 0.7 }, position = { 0, 3.55, -0.05 }, color = FUR_DARK })

-- HEAD: huge for the body, like a real tarsier.
add({ name = "Head", size = { 2.3, 1.85, 1.9 }, position = { 0, 4.55, -0.15 }, color = FUR })
add({
	name = "Muzzle",
	attachTo = "Head",
	size = { 0.8, 0.45, 0.25 },
	position = { 0, 3.95, -1.15 },
	color = BELLY,
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.28, 0.16, 0.1 },
	position = { 0, 4.08, -1.31 },
	color = NOSE,
})
add({
	name = "Smile",
	attachTo = "Head",
	size = { 0.4, 0.06, 0.06 },
	position = { 0, 3.86, -1.29 },
	color = NOSE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Ear`, -- big round-topped ears, tops leaning out
		attachTo = "Head",
		size = { 0.8, 1.0, 0.22 },
		position = { 1.0 * sign, 5.7, 0.05 },
		rotation = { 0, 0, -18 * sign },
		color = FUR,
	})
	add({
		name = `{name}EarInner`,
		attachTo = `{name}Ear`,
		size = { 0.5, 0.65, 0.06 },
		position = { 1.0 * sign, 5.72, -0.08 },
		rotation = { 0, 0, -18 * sign },
		color = EAR_INNER,
	})
end

-- 3D GLASSES = THE EYES. Bone "Mouth", so they can pop out toward you.
add({ name = "Mouth", size = { 2.45, 1.05, 0.14 }, position = { 0, 4.72, -1.17 }, color = FRAME })
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Lens`,
		attachTo = "Mouth",
		shape = "Cylinder", -- axis turned to face forward
		size = { 0.12, 0.92, 0.92 },
		position = { 0.6 * sign, 4.72, -1.27 },
		rotation = { 0, 90, 0 },
		color = if sign < 0 then RED_LENS else CYAN_LENS,
	})
	add({
		name = `{name}Pupil`, -- a little cross-eyed: it is watching a 3D film
		attachTo = "Mouth",
		shape = "Cylinder",
		size = { 0.1, 0.42, 0.42 },
		position = { 0.5 * sign, 4.66, -1.35 },
		rotation = { 0, 90, 0 },
		color = PUPIL,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Mouth",
		size = { 0.13, 0.13, 0.04 },
		position = { 0.5 * sign - 0.1, 4.78, -1.41 },
		color = GLINT,
	})
	add({
		name = `{name}Temple`, -- the glasses' arms, over the ears
		attachTo = "Mouth",
		size = { 0.08, 0.14, 1.5 },
		position = { 1.2 * sign, 4.85, -0.45 },
		color = FRAME,
	})
end

-- ARMS AND LEGS: short arms, long feet (tarsier = "ankle").
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 0.3, 1.15, 0.3 },
		position = { 1.07 * sign, 2.7, -0.05 },
		color = FUR_DARK,
	})
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.42, 0.3, 0.42 },
		position = { 1.07 * sign, 2.02, -0.1 },
		color = BELLY,
	})
	add({
		name = `{name}Leg`,
		size = { 0.45, 1.35, 0.45 },
		position = { 0.5 * sign, 0.9, 0.1 },
		color = FUR_DARK,
	})
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.7, 0.22, 1.25 },
		position = { 0.5 * sign, 0.11, -0.12 },
		color = BELLY,
	})
end

-- TAIL: long and thin with a tuft, curving up behind.
add({
	name = "Tail",
	size = { 0.2, 0.2, 1.7 },
	position = { 0, 2.21, 1.57 },
	rotation = { -25, 0, 0 },
	color = FUR_DARK,
})
add({
	name = "TailTuft",
	attachTo = "Tail",
	shape = "Ball",
	size = { 0.5, 0.5, 0.5 },
	position = { 0, 2.59, 2.39 },
	color = FUR,
})

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.0, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2.55, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 3.42, -0.05 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 3.7, -0.1 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 4.72, -1.05 } }, -- the glasses
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.0, 3.25, 0 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.0, 3.25, 0 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.5, 1.5, 0.1 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.5, 1.5, 0.1 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 1.85, 0.8 } },
}

return {
	id = "OcchioOcchioTarsio",
	displayName = "Occhio Occhio Tarsio",
	rarity = "Rare",
	-- Root centre at 2.0 studs. Body bottom 0.55 below it; seated it drops
	-- 0.45 more, onto a cushion 1.0 below the root.
	rootSize = { 1.6, 1.6, 0.8 },
	hipHeight = 1.2,
	seatHeight = 1.0,
	sitDrop = 0.45,
	parts = parts,
	joints = joints,
	labels = {},
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0, -0.3 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.9, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.8 } },
	},
	sounds = { arrival = "", snap = "" },
}
