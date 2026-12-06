--!strict
-- CONCEPT species sheet: RONF RONF BRADIPO (Rare). Not in the game yet.
-- A sleepy sloth whose dark eye stripes ARE two strips of film, sprocket
-- holes and all. Served: a huge yawn ("RONF..."); seated: asleep before the
-- film starts, snoring. No clothes: it must never read as a famous film
-- sloth in a shirt and tie. Design card: docs/creatures/ROSTER.md.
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

local FUR = "9C8366"
local FUR_LIGHT = "D9C8A8"
local FILM = "1E1C22"
local SPROCKET = "EDEBE4"
local NOSE = "3A2A22"
local CLAW = "EADFC4"
local EYE = "FFFFFF"
local PUPIL = "15131A"
local MOUTH_DARK = "6E2E2E"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY: round and shaggy.
add({ name = "Hips", size = { 2.4, 1.4, 2.0 }, position = { 0, 2.0, 0.1 }, color = FUR, material = "Fabric" })
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 1.8, 1.1, 0.15 },
	position = { 0, 2.05, -0.95 },
	color = FUR_LIGHT,
})
add({
	name = "Spine",
	size = { 2.3, 1.3, 1.8 },
	position = { 0, 3.3, 0.05 },
	color = FUR,
	material = "Fabric",
})
add({ name = "Neck", size = { 1.0, 0.3, 1.0 }, position = { 0, 4.0, 0 }, color = FUR })

-- HEAD: a pale face with film-strip eye stripes.
add({ name = "Head", size = { 1.9, 1.5, 1.6 }, position = { 0, 4.8, -0.1 }, color = FUR, material = "Fabric" })
add({
	name = "Face",
	attachTo = "Head",
	size = { 1.6, 0.9, 0.1 },
	position = { 0, 4.85, -0.92 },
	color = FUR_LIGHT,
})
add({
	name = "Tuft",
	attachTo = "Head",
	size = { 1.2, 0.3, 1.0 },
	position = { 0, 5.65, 0 },
	color = FUR,
	material = "Fabric",
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.35, 0.22, 0.1 },
	position = { 0, 4.55, -1.0 },
	color = NOSE,
})
add({
	name = "MouthInside",
	attachTo = "Head",
	size = { 0.55, 0.22, 0.04 },
	position = { 0, 4.3, -0.93 },
	color = MOUTH_DARK,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	local tilt = -12 * sign -- the stripe slants down toward the outside
	local cx, cy = 0.52 * sign, 4.92
	local ux, uy = math.cos(math.rad(tilt)), math.sin(math.rad(tilt)) -- along the strip
	add({
		name = `{name}Film`,
		attachTo = "Head",
		size = { 1.05, 0.46, 0.08 },
		position = { cx, cy, -0.99 },
		rotation = { 0, 0, tilt },
		color = FILM,
	})
	local holes = 0
	for _, along in { -0.38, 0.38, 0 } do
		for _, across in { -0.17, 0.17 } do
			holes += 1
			add({
				name = `{name}Sprocket{holes}`,
				attachTo = `{name}Film`,
				size = { 0.11, 0.07, 0.03 },
				position = { cx + ux * along - uy * across, cy + uy * along + ux * across, -1.04 },
				rotation = { 0, 0, tilt },
				color = SPROCKET,
			})
		end
	end
	-- A sleepy eye in the middle of the strip, the lid half down.
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.3, 0.2, 0.03 },
		position = { cx, cy - 0.02, -1.045 },
		color = EYE,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		size = { 0.14, 0.12, 0.03 },
		position = { cx, cy - 0.05, -1.06 },
		color = PUPIL,
	})
	add({
		name = `{name}Lid`,
		attachTo = "Head",
		size = { 0.34, 0.1, 0.04 },
		position = { cx, cy + 0.06, -1.065 },
		color = FILM,
	})
end

-- JAW (bone "Mouth"): drops for the yawn.
add({ name = "Mouth", size = { 0.7, 0.22, 0.25 }, position = { 0, 4.22, -0.95 }, color = FUR_LIGHT })

-- ARMS: long, with three big claws each.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 0.55, 2.4, 0.55 },
		position = { 1.45 * sign, 2.6, 0 },
		color = FUR,
		material = "Fabric",
	})
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.6, 0.4, 0.6 },
		position = { 1.45 * sign, 1.25, -0.05 },
		color = FUR_LIGHT,
	})
	for index, x in { -0.18, 0, 0.18 } do
		add({
			name = `{name}Claw{index}`,
			attachTo = `{name}Hand`,
			size = { 0.1, 0.55, 0.12 },
			position = { 1.45 * sign + x, 0.88, -0.22 },
			rotation = { 25, 0, 0 },
			color = CLAW,
		})
	end
	add({
		name = `{name}Leg`,
		size = { 0.6, 1.0, 0.6 },
		position = { 0.6 * sign, 0.75, 0.1 },
		color = FUR,
		material = "Fabric",
	})
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.75, 0.25, 1.0 },
		position = { 0.6 * sign, 0.125, -0.1 },
		color = FUR_LIGHT,
	})
end

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.3, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2.7, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 3.9, 0 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 4.1, -0.05 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 4.3, -0.8 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.25, 3.7, 0 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.25, 3.7, 0 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.6, 1.4, 0.1 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.6, 1.4, 0.1 } },
}

return {
	id = "RonfRonfBradipo",
	displayName = "Ronf Ronf Bradipo",
	rarity = "Rare",
	-- Root centre at 2.3 studs. Body bottom 1.0 below it; seated it drops
	-- 0.55 more, onto a cushion 1.55 below the root.
	rootSize = { 2, 2, 1 },
	hipHeight = 1.3,
	seatHeight = 1.55,
	sitDrop = 0.55,
	parts = parts,
	joints = joints,
	labels = {},
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0, -0.2 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.4, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -1.0 } },
	},
	sounds = { arrival = "", snap = "" },
}
