--!strict
-- CONCEPT species sheet: CLIC CLIC LUCCIOLA (Rare). Not in the game yet.
-- A firefly paparazzo whose glowing tail IS an old press-camera flash: it
-- curls up over its head and ends in a silver reflector dish and a bulb.
-- Served: "CLIC!" and the bulb flashes. When a Legendary walks in, every
-- Lucciola in the cinema turns and snaps it. A press pass on a lanyard; no
-- camera head. Design card: docs/creatures/ROSTER.md.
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

local BODY = "33384A"
local SHELL = "E0562F" -- thorax
local WING = "A83A24" -- wing covers
local LANYARD = "2F6FD6"
local EYE = "FFFFFF"
local PUPIL = "15131A"
local INK = "2A2522"
local CARD = "F4F1E6"
local SILVER = "D9DDE3"
local BULB = "FFF6A8"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY: a dark beetle body, an orange thorax, red wing covers.
add({ name = "Hips", size = { 1.7, 1.2, 1.6 }, position = { 0, 2.2, 0.2 }, color = BODY })
add({ name = "Spine", size = { 1.8, 1.1, 1.5 }, position = { 0, 3.25, 0.05 }, color = SHELL })
for _, side in SIDES do
	add({
		name = `{side.name}WingCover`,
		attachTo = "Spine",
		size = { 0.85, 1.5, 0.2 },
		position = { 0.45 * side.sign, 2.95, 0.9 },
		rotation = { -25, 0, 0 },
		color = WING,
	})
end
add({
	name = "PressPass",
	attachTo = "Spine",
	size = { 0.55, 0.4, 0.05 },
	position = { 0, 3.05, -0.76 },
	color = CARD,
})
for _, side in SIDES do
	add({
		name = `{side.name}Lanyard`,
		attachTo = "Spine",
		size = { 0.07, 0.62, 0.04 },
		position = { 0.2 * side.sign, 3.48, -0.74 },
		rotation = { 0, 0, 22 * side.sign },
		color = LANYARD,
	})
end
add({ name = "Neck", size = { 0.8, 0.3, 0.8 }, position = { 0, 3.9, 0 }, color = BODY })

-- HEAD: big eyes, glowing antennae.
add({ name = "Head", size = { 1.8, 1.5, 1.6 }, position = { 0, 4.7, -0.1 }, color = BODY })
add({
	name = "Smile",
	attachTo = "Head",
	size = { 0.35, 0.06, 0.04 },
	position = { 0, 4.25, -0.92 },
	color = EYE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.1, 0.7, 0.7 },
		position = { 0.45 * sign, 4.75, -0.92 },
		rotation = { 0, 90, 0 },
		color = EYE,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.1, 0.36, 0.36 },
		position = { 0.42 * sign, 4.72, -0.98 },
		rotation = { 0, 90, 0 },
		color = PUPIL,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Head",
		size = { 0.12, 0.12, 0.04 },
		position = { 0.42 * sign - 0.08, 4.8, -1.04 },
		color = EYE,
	})
	add({
		name = `{name}Antenna`,
		attachTo = "Head",
		size = { 0.08, 0.8, 0.08 },
		position = { 0.7 * sign, 5.65, -0.55 },
		rotation = { 0, 0, -35 * sign },
		color = BODY,
	})
	add({
		name = `{name}AntennaTip`,
		attachTo = `{name}Antenna`,
		shape = "Ball",
		size = { 0.2, 0.2, 0.2 },
		position = { 0.93 * sign, 5.98, -0.55 },
		color = BULB,
		material = "Neon",
	})
end
-- ARMS AND LEGS: thin insect limbs.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 0.25, 1.2, 0.25 },
		position = { 1.0 * sign, 2.85, -0.2 },
		color = BODY,
	})
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.35, 0.3, 0.35 },
		position = { 1.0 * sign, 2.15, -0.25 },
		color = BODY,
	})
	add({ name = `{name}Leg`, size = { 0.3, 1.42, 0.3 }, position = { 0.45 * sign, 0.91, 0.2 }, color = BODY })
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.5, 0.22, 0.8 },
		position = { 0.45 * sign, 0.11, 0.05 },
		color = BODY,
	})
end

-- ABDOMEN (bone "Tail") = THE FLASH: it curls up behind the back and over
-- the head, and ends in a reflector dish and a glowing bulb.
add({ name = "Tail", size = { 1.3, 1.1, 1.5 }, position = { 0, 2.45, 1.7 }, color = BODY })
add({
	name = "TailStalk",
	attachTo = "Tail",
	size = { 0.32, 2.4, 0.32 },
	position = { 0, 3.8, 2.3 },
	color = BODY,
})
add({
	name = "TailCurl",
	attachTo = "Tail",
	size = { 0.32, 1.45, 0.32 },
	position = { 0, 5.38, 1.85 },
	rotation = { -50, 0, 0 },
	color = BODY,
})
add({
	name = "Reflector",
	attachTo = "Tail",
	shape = "Cylinder", -- a dish facing forward, above the head
	size = { 0.16, 1.1, 1.1 },
	position = { 0, 5.9, 1.05 },
	rotation = { 0, 90, 0 },
	color = SILVER,
	material = "Metal",
})
add({
	name = "Bulb",
	attachTo = "Tail",
	shape = "Ball",
	size = { 0.55, 0.55, 0.55 },
	position = { 0, 5.9, 0.82 },
	color = BULB,
	material = "Neon",
})

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.2, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2.8, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 3.75, 0 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 4.0, -0.05 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -0.95, 3.4, -0.2 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 0.95, 3.4, -0.2 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.45, 1.7, 0.2 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.45, 1.7, 0.2 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 2.4, 1.0 } },
}

return {
	id = "ClicClicLucciola",
	displayName = "Clic Clic Lucciola",
	rarity = "Rare",
	-- Root centre at 2.2 studs. Body bottom 0.6 below it; seated it drops
	-- 0.5 more, onto a cushion 1.1 below the root.
	rootSize = { 1.6, 1.6, 0.8 },
	hipHeight = 1.4,
	seatHeight = 1.1,
	sitDrop = 0.5,
	parts = parts,
	joints = joints,
	labels = {
		{ part = "PressPass", face = "Front", title = "PRESS", subtitle = "", color = INK },
	},
	points = {
		{ name = "BeakTip", part = "Bulb", offset = { 0, 0, -0.3 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.6, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.9 } },
	},
	sounds = { arrival = "", snap = "" },
}
