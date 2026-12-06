--!strict
-- CONCEPT species sheet: MUAH MUAH STELLINA (Legendary). Not in the game yet.
-- A gold starfish who is a movie STAR (stella = star): pink sunglasses, red
-- lips, a pearl necklace, a pink feather boa and red wedge heels. Arrives
-- with a red-carpet pose; served: "MUAH!" and an air kiss. Gold, not pink,
-- and no shorts: it must never read as a famous cartoon starfish.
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

local GOLD = "FFC531"
local GOLD_LIGHT = "FFE27A"
local PINK = "FF5FA8"
local BOA = "FF8CC6"
local LENS = "1B1522"
local LIPS = "E3213E"
local WHITE = "F6F6F6"
local PEARL = "FFF8EE"
local HEEL = "D81E3A"
local BLUSH = "FF9DB0"

type Side = { name: string, sign: number }
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- CFrame.Angles angles (degrees) of the turn Rz(angle) * Ry(turn).
local function eulerOf(angle: number, turn: number): Vec3
	local a, b = math.rad(angle), math.rad(turn)
	local ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
	local m11, m12, m13 = ca * cb, -sa, ca * sb
	local m22, m23 = ca, sa * sb
	local m33 = cb
	local ry = math.asin(math.clamp(m13, -1, 1))
	local rx, rz
	if math.abs(m13) < 0.9999 then
		rx = math.atan2(-m23, m33)
		rz = math.atan2(-m12, m11)
	else
		rx = math.atan2(0, m22) -- straight up or down: one turn is enough
		rz = 0
	end
	return { math.deg(rx), math.deg(ry), math.deg(rz) }
end

-- One star point: two mirrored WedgeParts make a triangle with its base
-- centre at (x, y) and its tip `length` studs away, `angle` degrees from
-- straight up (+ turns toward the left side, -X). The first half is named
-- `bone`; the second is welded to it.
local function starPoint(
	bone: string,
	attachTo: string?,
	base: { number },
	angle: number,
	length: number,
	width: number,
	color: string
)
	local a = math.rad(angle)
	local dx, dy = -math.sin(a), math.cos(a) -- base to tip
	local px, py = math.cos(a), math.sin(a) -- across the point
	for _, sign in { 1, -1 } do
		add({
			name = if sign == 1 then bone else `{bone}Half`,
			attachTo = if sign == 1 then attachTo else bone,
			shape = "Wedge", -- its square corner sits on the point's middle line
			size = { 1.0, length, width / 2 },
			position = {
				base[1] + dx * length / 2 + px * width / 4 * sign,
				base[2] + dy * length / 2 + py * width / 4 * sign,
				0,
			},
			rotation = eulerOf(angle, -90 * sign),
			color = color,
		})
	end
end

-- BODY: the middle of the star.
add({ name = "Hips", size = { 2.0, 1.1, 1.1 }, position = { 0, 3.05, 0 }, color = GOLD })
add({ name = "Spine", size = { 2.6, 1.3, 1.15 }, position = { 0, 4.2, 0 }, color = GOLD })
add({ name = "Neck", size = { 1.6, 0.3, 1.0 }, position = { 0, 4.95, 0 }, color = GOLD })
add({ name = "Head", size = { 2.3, 1.5, 1.15 }, position = { 0, 5.8, 0 }, color = GOLD })
starPoint("HeadPoint", "Head", { 0, 6.5 }, 0, 1.4, 2.3, GOLD)

-- LEGS AND ARMS: the other four points.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	starPoint(`{name}Leg`, nil, { 0.65 * sign, 2.85 }, 180 + 22 * sign, 2.5, 1.3, GOLD)
	starPoint(`{name}Arm`, nil, { 1.1 * sign, 4.45 }, -58 * sign, 1.35, 1.2, GOLD)
	add({
		name = `{name}Hand`, -- a white glove at the arm's tip; the right one holds the popcorn
		attachTo = `{name}Arm`,
		shape = "Ball",
		size = { 0.5, 0.5, 0.5 },
		position = { 2.08 * sign, 5.06, -0.05 },
		color = WHITE,
	})
	add({
		name = `{name}Shoe`, -- a red wedge heel under the leg's tip
		attachTo = `{name}Leg`,
		shape = "Wedge",
		size = { 0.7, 0.55, 1.2 },
		position = { 1.59 * sign, 0.275, -0.1 },
		color = HEEL,
	})
	add({
		name = `{name}Strap`,
		attachTo = `{name}Leg`,
		size = { 0.6, 0.22, 0.5 },
		position = { 1.59 * sign, 0.62, 0.2 },
		color = HEEL,
	})
	-- Starfish bumps, one on each point.
	add({
		name = `{name}LegBump`,
		attachTo = `{name}Leg`,
		shape = "Ball",
		size = { 0.24, 0.24, 0.24 },
		position = { 1.1 * sign, 1.75, -0.52 },
		color = GOLD_LIGHT,
	})
	add({
		name = `{name}ArmBump`,
		attachTo = `{name}Arm`,
		shape = "Ball",
		size = { 0.22, 0.22, 0.22 },
		position = { 1.62 * sign, 4.78, -0.52 },
		color = GOLD_LIGHT,
	})
	add({
		name = `{name}BodyBump`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.22, 0.22, 0.22 },
		position = { 0.95 * sign, 3.85, -0.6 },
		color = GOLD_LIGHT,
	})
end
add({
	name = "TopBump",
	attachTo = "HeadPoint",
	shape = "Ball",
	size = { 0.24, 0.24, 0.24 },
	position = { 0, 7.15, -0.52 },
	color = GOLD_LIGHT,
})

-- FACE: sunglasses, lips mid-kiss, a beauty mark.
add({
	name = "Shades",
	attachTo = "Head",
	size = { 2.1, 0.62, 0.12 },
	position = { 0, 5.95, -0.63 },
	color = PINK,
})
add({
	name = "UpperLip",
	attachTo = "Head",
	size = { 0.5, 0.14, 0.12 },
	position = { 0, 5.46, -0.62 },
	color = LIPS,
})
add({
	name = "LowerLip",
	attachTo = "Head",
	size = { 0.42, 0.16, 0.12 },
	position = { 0, 5.31, -0.62 },
	color = LIPS,
})
add({
	name = "BeautyMark",
	attachTo = "Head",
	size = { 0.1, 0.1, 0.04 },
	position = { 0.45, 5.28, -0.6 },
	color = LENS,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}ShadeLens`,
		attachTo = "Head",
		size = { 0.85, 0.48, 0.1 },
		position = { 0.5 * sign, 5.95, -0.7 },
		color = LENS,
	})
	add({
		name = `{name}ShadeGlint`,
		attachTo = "Head",
		size = { 0.18, 0.18, 0.04 },
		position = { 0.5 * sign - 0.22, 6.07, -0.76 },
		color = WHITE,
	})
	add({
		name = `{name}Blush`,
		attachTo = "Head",
		size = { 0.35, 0.16, 0.05 },
		position = { 0.82 * sign, 5.5, -0.6 },
		color = BLUSH,
	})
end

-- GLAMOUR: pearls and a feather boa.
for index, x in { -0.6, -0.3, 0, 0.3, 0.6 } do
	add({
		name = `Pearl{index}`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.28, 0.28, 0.28 },
		position = { x, 4.4 + 0.15 * (x / 0.6) ^ 2, -0.62 },
		color = PEARL,
	})
end
add({
	name = "Boa", -- a fluffy collar round the shoulders
	attachTo = "Spine",
	shape = "Cylinder",
	size = { 2.5, 0.55, 0.55 },
	position = { 0, 4.95, -0.32 },
	color = BOA,
	material = "Fabric",
})
for _, side in SIDES do
	add({
		name = `{side.name}BoaEnd`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.72, 0.72, 0.72 },
		position = { 1.3 * side.sign, 4.95, -0.32 },
		color = BOA,
		material = "Fabric",
	})
end

local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 3.1, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.6, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.85, 0 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 5.05, 0 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.05, 4.45, 0 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.05, 4.45, 0 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.6, 2.75, 0 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.6, 2.75, 0 } },
}

return {
	id = "MuahMuahStellina",
	displayName = "Muah Muah Stellina",
	rarity = "Legendary",
	-- Root centre at 3.1 studs. Body bottom 0.6 below it; seated it drops
	-- 0.6 more, onto a cushion 1.2 below the root.
	rootSize = { 2, 2, 1 },
	hipHeight = 2.1,
	seatHeight = 1.2,
	sitDrop = 0.6,
	parts = parts,
	joints = joints,
	labels = {},
	points = {
		{ name = "BeakTip", part = "Head", offset = { 0, -0.42, -0.7 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 2.6, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.9 } },
	},
	sounds = { arrival = "", snap = "" },
}
