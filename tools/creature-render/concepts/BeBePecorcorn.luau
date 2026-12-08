--!strict
-- CONCEPT species sheet: BÈ BÈ PECORCORN (Rare). Not in the game yet.
-- A black-faced sheep whose wool IS popcorn, plain and buttered. Served:
-- "BÈÈ!" and it shakes a few kernels loose; seated: it snacks on its own
-- wool. No bucket, no stripes: a popcorn-bucket body is someone else's idea.
-- Design card: docs/creatures/ROSTER.md.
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

local POP = "FFF3D1"
local BUTTER = "F7D774"
local FACE = "2E2A2A"
local MUZZLE = "4A4242"
local EAR = "3A3434"
local EYE = "FFFFFF"
local PUPIL = "111111"
local HOOF = "5A4A3A"
local NOSE = "8E6F6F"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- Popcorn puffs: { attachTo, x, y, z, size, buttered }.
type Puff = { string | number | boolean }
local PUFFS: { Puff } = {
	{ "Hips", -0.75, 1.95, -0.6, 1.05, false },
	{ "Hips", 0.75, 2.0, -0.65, 1.0, true },
	{ "Hips", 0, 2.35, -0.8, 1.0, false },
	{ "Hips", -0.85, 2.35, 0.75, 1.1, true },
	{ "Hips", 0.85, 2.3, 0.8, 1.05, false },
	{ "Hips", 0, 2.55, 1.15, 1.05, false },
	{ "Hips", -1.0, 2.45, 0.05, 1.0, false },
	{ "Hips", 1.0, 2.5, 0, 1.0, true },
	{ "Spine", -0.75, 3.45, -0.65, 1.05, true },
	{ "Spine", 0.75, 3.5, -0.6, 1.0, false },
	{ "Spine", 0, 3.95, 0.2, 1.1, false },
	{ "Spine", -0.9, 3.7, 0.55, 1.0, false },
	{ "Spine", 0.9, 3.65, 0.6, 1.0, true },
	{ "Spine", 0, 3.25, -0.8, 0.95, false },
	{ "Spine", -0.7, 4.0, -0.2, 0.9, false },
	{ "Spine", 0.7, 4.0, -0.15, 0.9, true },
	{ "Head", -0.35, 5.75, -0.5, 0.6, false },
	{ "Head", 0.35, 5.75, -0.5, 0.6, true },
	{ "Head", 0, 5.9, -0.15, 0.6, false },
}

-- BODY: popcorn wool over a cream body.
add({ name = "Hips", size = { 2.2, 1.3, 2.0 }, position = { 0, 2.3, 0.25 }, color = POP })
add({ name = "Spine", size = { 2.3, 1.2, 1.8 }, position = { 0, 3.45, 0.05 }, color = POP })
add({ name = "Neck", size = { 0.9, 0.4, 0.9 }, position = { 0, 4.3, -0.3 }, color = FACE })

-- HEAD: long and black, floppy ears.
add({ name = "Head", size = { 1.3, 1.4, 1.6 }, position = { 0, 5.0, -0.6 }, color = FACE })
add({
	name = "Muzzle",
	attachTo = "Head",
	size = { 0.9, 0.55, 0.2 },
	position = { 0, 4.6, -1.45 },
	color = MUZZLE,
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.3, 0.12, 0.06 },
	position = { 0, 4.72, -1.56 },
	color = NOSE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Ear`,
		attachTo = "Head",
		size = { 0.8, 0.25, 0.45 },
		position = { 0.95 * sign, 5.25, -0.4 },
		rotation = { 0, 0, -20 * sign },
		color = EAR,
	})
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.08, 0.36, 0.32 },
		position = { 0.38 * sign, 5.2, -1.42 },
		color = EYE,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		size = { 0.08, 0.2, 0.2 },
		position = { 0.38 * sign, 5.17, -1.45 },
		color = PUPIL,
	})
end
for index, puff in PUFFS do
	add({
		name = `Popcorn{index}`,
		attachTo = puff[1] :: string,
		shape = "Ball",
		size = { puff[5] :: number, puff[5] :: number, puff[5] :: number },
		position = { puff[2] :: number, puff[3] :: number, puff[4] :: number },
		color = if puff[6] then BUTTER else POP,
	})
end

-- JAW (bone "Mouth"): opens for "BÈÈ!".
add({ name = "Mouth", size = { 0.7, 0.2, 0.4 }, position = { 0, 4.35, -1.25 }, color = FACE })

-- FRONT LEGS AS ARMS (hooves hold the popcorn), BACK LEGS.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 0.38, 1.5, 0.38 },
		position = { 1.45 * sign, 3.2, -0.2 },
		color = FACE,
	})
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.48, 0.3, 0.48 },
		position = { 1.45 * sign, 2.35, -0.2 },
		color = HOOF,
	})
	add({ name = `{name}Leg`, size = { 0.42, 1.4, 0.42 }, position = { 0.6 * sign, 0.85, 0.3 }, color = FACE })
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.55, 0.2, 0.75 },
		position = { 0.6 * sign, 0.1, 0.15 },
		color = HOOF,
	})
end

-- TAIL: one big popcorn puff.
add({ name = "Tail", shape = "Ball", size = { 0.6, 0.6, 0.6 }, position = { 0, 2.6, 1.5 }, color = BUTTER })

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.4, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2.9, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.15, -0.3 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 4.4, -0.5 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 4.45, -1.0 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.35, 3.9, -0.2 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.35, 3.9, -0.2 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.6, 1.7, 0.3 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.6, 1.7, 0.3 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 2.6, 1.3 } },
}

return {
	id = "BeBePecorcorn",
	displayName = "Bè Bè Pecorcorn",
	rarity = "Rare",
	-- Root centre at 2.4 studs. Body bottom 0.75 below it; seated it drops
	-- 0.55 more, onto a cushion 1.3 below the root.
	rootSize = { 2, 2, 1 },
	hipHeight = 1.4,
	seatHeight = 1.3,
	sitDrop = 0.55,
	parts = parts,
	joints = joints,
	labels = {},
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0, -0.3 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.6, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -1.2 } },
	},
	sounds = { arrival = "", snap = "" },
}
