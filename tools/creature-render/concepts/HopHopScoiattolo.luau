--!strict
-- CONCEPT species sheet: HOP HOP SCOIATTOLO (Epic). Not in the game yet.
-- A flying squirrel stunt double whose gliding skin IS a pull-down cinema
-- screen: white, black border, a roller bar on top and a pull tab below.
-- Arrives gliding in with the screens open; served: "HOP!" and a backflip.
-- No helmet, goggles or headband: those belong to famous stunt heroes.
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

local FUR = "C9834A"
local FUR_DARK = "9A5E30"
local FUR_LIGHT = "F1DDBF"
local SCREEN = "F7F7F2"
local SCREEN_EDGE = "1D1D22"
local ROLLER = "8A8F99"
local EYE = "17141C"
local WHITE = "FFFFFF"
local NOSE = "3C2A20"
local EAR_INNER = "E9A0A0"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY
add({ name = "Hips", size = { 1.8, 1.3, 1.5 }, position = { 0, 2.6, 0.15 }, color = FUR, material = "Fabric" })
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 1.3, 1.0, 0.12 },
	position = { 0, 2.65, -0.62 },
	color = FUR_LIGHT,
})
add({
	name = "Spine",
	size = { 1.9, 1.4, 1.5 },
	position = { 0, 3.85, 0.05 },
	color = FUR,
	material = "Fabric",
})
add({
	name = "Chest",
	attachTo = "Spine",
	size = { 1.3, 1.0, 0.12 },
	position = { 0, 3.8, -0.72 },
	color = FUR_LIGHT,
})
add({ name = "Neck", size = { 0.9, 0.35, 0.9 }, position = { 0, 4.7, 0 }, color = FUR })

-- HEAD: huge dark night eyes, buck teeth.
add({ name = "Head", size = { 1.9, 1.6, 1.6 }, position = { 0, 5.5, -0.1 }, color = FUR, material = "Fabric" })
add({
	name = "Muzzle",
	attachTo = "Head",
	size = { 0.7, 0.45, 0.2 },
	position = { 0, 5.05, -0.95 },
	color = FUR_LIGHT,
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.24, 0.16, 0.08 },
	position = { 0, 5.2, -1.06 },
	color = NOSE,
})
add({
	name = "Teeth",
	attachTo = "Head",
	size = { 0.22, 0.16, 0.05 },
	position = { 0, 4.85, -1.03 },
	color = WHITE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.1, 0.62, 0.62 },
		position = { 0.45 * sign, 5.62, -0.92 },
		rotation = { 0, 90, 0 },
		color = EYE,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Head",
		size = { 0.15, 0.15, 0.04 },
		position = { 0.45 * sign - 0.12, 5.76, -0.99 },
		color = WHITE,
	})
	add({
		name = `{name}Ear`,
		attachTo = "Head",
		size = { 0.5, 0.6, 0.15 },
		position = { 0.65 * sign, 6.45, -0.05 },
		rotation = { 0, 0, -15 * sign },
		color = FUR,
	})
	add({
		name = `{name}EarInner`,
		attachTo = `{name}Ear`,
		size = { 0.28, 0.36, 0.04 },
		position = { 0.65 * sign, 6.43, -0.14 },
		rotation = { 0, 0, -15 * sign },
		color = EAR_INNER,
	})
end

-- ARMS WITH THE SCREENS (the gliding skin), LEGS.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Arm`,
		size = { 0.35, 1.7, 0.35 },
		position = { 1.15 * sign, 3.65, 0 },
		color = FUR_DARK,
	})
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.4, 0.32, 0.42 },
		position = { 1.15 * sign, 2.72, -0.05 },
		color = FUR_LIGHT,
	})
	add({
		name = `{name}Screen`,
		attachTo = `{name}Arm`,
		size = { 0.85, 2.4, 0.1 },
		position = { 1.65 * sign, 3.0, 0.2 },
		color = SCREEN,
	})
	add({
		name = `{name}ScreenEdge`, -- the black border, seen round the white
		attachTo = `{name}Arm`,
		size = { 0.95, 2.5, 0.06 },
		position = { 1.65 * sign, 3.0, 0.27 },
		color = SCREEN_EDGE,
	})
	add({
		name = `{name}Roller`,
		attachTo = `{name}Arm`,
		shape = "Cylinder",
		size = { 1.0, 0.16, 0.16 },
		position = { 1.65 * sign, 4.28, 0.22 },
		color = ROLLER,
		material = "Metal",
	})
	add({
		name = `{name}PullTab`,
		attachTo = `{name}Arm`,
		size = { 0.2, 0.15, 0.06 },
		position = { 1.65 * sign, 1.72, 0.15 },
		color = SCREEN_EDGE,
	})
	add({
		name = `{name}Leg`,
		size = { 0.45, 1.5, 0.45 },
		position = { 0.55 * sign, 1.0, 0.2 },
		color = FUR_DARK,
	})
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.6, 0.25, 1.0 },
		position = { 0.55 * sign, 0.125, 0 },
		color = FUR_LIGHT,
	})
end

-- TAIL: flat and bushy, rising behind the back like a squirrel's.
add({
	name = "Tail",
	size = { 1.1, 0.45, 3.6 },
	position = { 0, 4.41, 1.41 },
	rotation = { -72, 0, 0 },
	color = FUR,
	material = "Fabric",
})
add({
	name = "TailTip", -- curls forward over the top, behind the ears
	attachTo = "Tail",
	size = { 1.15, 0.5, 1.3 },
	position = { 0, 6.45, 1.75 },
	rotation = { 20, 0, 0 },
	color = FUR_DARK,
	material = "Fabric",
})

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 2.7, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.2, 0.05 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.55, 0 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 4.8, -0.05 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.05, 4.35, 0 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.05, 4.35, 0 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.55, 1.95, 0.2 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.55, 1.95, 0.2 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 2.7, 0.85 } },
}

return {
	id = "HopHopScoiattolo",
	displayName = "Hop Hop Scoiattolo",
	rarity = "Epic",
	-- Root centre at 2.7 studs. Body bottom 0.75 below it; seated it drops
	-- 0.55 more, onto a cushion 1.3 below the root.
	rootSize = { 2, 2, 1 },
	hipHeight = 1.7,
	seatHeight = 1.3,
	sitDrop = 0.55,
	parts = parts,
	joints = joints,
	labels = {
		{
			part = "RightScreen",
			face = "Front",
			title = "HOP!",
			subtitle = "STUNT DOUBLE",
			color = SCREEN_EDGE,
		},
		{ part = "LeftScreen", face = "Front", title = "HOP!", subtitle = "IN CINEMAS", color = SCREEN_EDGE },
	},
	points = {
		{ name = "BeakTip", part = "Head", offset = { 0, -0.5, -0.95 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.6, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.9 } },
	},
	sounds = { arrival = "", snap = "" },
}
