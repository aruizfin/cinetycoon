--!strict
-- Species sheet: MUAH MUAH STELLINA, the second Legendary (D-081; card in
-- docs/creatures/ROSTER.md, funnier pass in docs/creatures/FUNNIER-PASS.md).
-- A gold starfish who is a movie STAR (stella = star): ruby heart
-- sunglasses, red lips, pearls, a violet feather boa, white gloves, red
-- heels and a signed photo of herself in her left glove. She arrives with a
-- red-carpet pose, peeks over her shades and winks ("StarPose"); served, she
-- blows you a kiss: "MUAH!" ("Kiss"). Gold, not pink, and no shorts: she
-- must never read as a famous cartoon starfish.
--
-- Players see her game-ready Blender model, v02 (`mesh` at the bottom, D-087;
-- docs/creatures/STELLINA-GAMEREADY.md), built on these exact joints, its
-- Shades bone included. These parts are her blocky stand-in, built from Parts
-- by Creatures/init.luau: the game shows it if the mesh can't load, and its
-- bone parts and hands stay, invisible, under the mesh. Her signed photo
-- stays in view: the mesh leaves it out.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/CreatureSpec.spec.luau checks the numbers.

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
	hidden: boolean?,
}
type Joint = { bone: string, parent: string, pivot: Vec3 }
type Drop = { prop: string, position: Vec3, rotation: Vec3, seconds: number }
type Pick = { prop: string, seconds: number }
type Cue = {
	at: number,
	show: { string }?,
	hide: { string }?,
	drop: Drop?,
	pick: Pick?,
	effect: string?,
	point: string?,
	color: string?,
	sound: string?,
	play: number?,
}
type Gag = {
	action: string,
	text: string,
	color: string?,
	point: string,
	effect: string?,
	atYou: boolean?,
	cues: { Cue }?,
}
type Gags = { arrival: Gag, served: Gag }
type Turn = { bone: string, axis: Vec3, degrees: number }
type Habits = {
	armsStill: boolean?,
	munch: { mouth: number, head: number }?,
	sit: { Turn }?,
	holds: string?,
	carry: { Turn }?,
}
type MeshPoint = { name: string, part: string, position: Vec3 }
type MeshProp = { name: string, meshId: number, size: Vec3, center: Vec3, part: string, hidden: boolean? }
type MeshFace = { name: string, textureId: number }
type Mesh = {
	meshId: number,
	textureId: number,
	size: Vec3,
	center: Vec3,
	boneTurn: number,
	seatHeight: number,
	points: { MeshPoint },
	shown: { string }?,
	material: string?,
	tint: string?,
	tintTransparency: number?,
	props: { MeshProp }?,
	faces: { MeshFace }?,
	version: string?,
	fallback: Mesh?,
}

-- Palette (hex). DiamondStellina.luau recolours some of these.
local GOLD = "FFC531" -- her body
local FRECKLE = "FFF4D6" -- the starfish bumps, little white freckles
local RUBY = "D3123A" -- the heart frames
local LENS = "2A0F1A" -- dark wine lenses
local GLINT = "FFFFFF"
local LIPS = "E3213E"
local INK = "21161C" -- brows, lashes, the closed eye, the beauty mark
local EYE = "FFFFFF"
local BLUSH = "FF9DB0"
local PEARL = "FFF8EE"
local BOA = "7A5AF0" -- violet feathers
local BOA_LIGHT = "9F86FF" -- and a lighter violet between them
local GLOVE = "F6F6F6"
local HEEL = "D81E3A"
local PHOTO = "FFFDF6" -- the polaroid's frame
local PICTURE = "2E3192" -- her photo: a starry night blue

type Side = { name: string, sign: number } -- sign: -1 = left (-X), 1 = right (+X)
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

-- A heart facing you, from three parts: a square turned 45 degrees (the
-- point at the bottom) and two discs on its upper edges (the lobes).
-- `size` is the square's side and the discs' width; (x, y, z) its centre.
local function heart(
	name: string,
	attachTo: string,
	x: number,
	y: number,
	z: number,
	size: number,
	depth: number,
	color: string
)
	add({
		name = name,
		attachTo = attachTo,
		size = { size, size, depth },
		position = { x, y, z },
		rotation = { 0, 0, 45 },
		color = color,
	})
	local lobe = size * math.sqrt(2) / 4 -- from the centre to the middle of an upper edge, on each axis
	for _, side in SIDES do
		add({
			name = `{name}{side.name}Lobe`,
			attachTo = name,
			shape = "Cylinder", -- along X; turned to face you
			size = { depth, size, size },
			position = { x + lobe * side.sign, y + lobe, z },
			rotation = { 0, 90, 0 },
			color = color,
		})
	end
end

-- BODY: the middle of the star. ---------------------------------------------
add({ name = "Hips", size = { 2.0, 1.1, 1.1 }, position = { 0, 3.05, 0 }, color = GOLD })
add({ name = "Spine", size = { 2.6, 1.3, 1.15 }, position = { 0, 4.2, 0 }, color = GOLD })
add({ name = "Neck", size = { 1.6, 0.3, 1.0 }, position = { 0, 4.95, 0 }, color = GOLD })
add({ name = "Head", size = { 2.3, 1.5, 1.15 }, position = { 0, 5.8, 0 }, color = GOLD })
starPoint("HeadPoint", "Head", { 0, 6.5 }, 0, 1.4, 2.3, GOLD)

-- LEGS AND ARMS: the other four points. ---------------------------------------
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
		color = GLOVE,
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
	-- Freckles: a starfish's bumps, one on each point and two on the body.
	add({
		name = `{name}LegFreckle`,
		attachTo = `{name}Leg`,
		shape = "Ball",
		size = { 0.22, 0.22, 0.22 },
		position = { 1.1 * sign, 1.75, -0.52 },
		color = FRECKLE,
	})
	add({
		name = `{name}ArmFreckle`,
		attachTo = `{name}Arm`,
		shape = "Ball",
		size = { 0.2, 0.2, 0.2 },
		position = { 1.62 * sign, 4.78, -0.52 },
		color = FRECKLE,
	})
	add({
		name = `{name}BodyFreckle`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.2, 0.2, 0.2 },
		position = { 0.95 * sign, 3.75, -0.6 },
		color = FRECKLE,
	})
end
add({
	name = "TopFreckle",
	attachTo = "HeadPoint",
	shape = "Ball",
	size = { 0.22, 0.22, 0.22 },
	position = { 0, 7.15, -0.52 },
	color = FRECKLE,
})

-- FACE ----------------------------------------------------------------------
-- The heart shades hang from their own bone, "Shades" (the bridge): in her
-- StarPose they slide down her nose and she peeks over them. Under them,
-- hidden until then: her left eye open with a lash, her right eye winking.
add({ name = "Shades", size = { 0.34, 0.1, 0.1 }, position = { 0, 6.08, -0.66 }, color = RUBY })
for _, side in SIDES do
	local name, sign = side.name, side.sign
	local x = 0.52 * sign
	heart(`{name}Heart`, "Shades", x, 6.0, -0.645, 0.5, 0.08, RUBY) -- the frame
	heart(`{name}Lens`, "Shades", x, 6.0, -0.7, 0.38, 0.04, LENS) -- the lens, in front
	add({
		name = `{name}Glint`,
		attachTo = "Shades",
		size = { 0.09, 0.09, 0.02 },
		position = { x - 0.13, 6.14, -0.725 },
		rotation = { 0, 0, 45 },
		color = GLINT,
	})
	add({
		name = `{name}Blush`,
		attachTo = "Head",
		size = { 0.35, 0.16, 0.05 },
		position = { 0.82 * sign, 5.5, -0.6 },
		color = BLUSH,
	})
end
add({
	name = "LeftEye", -- open, under the left lens
	attachTo = "Head",
	shape = "Cylinder",
	size = { 0.03, 0.26, 0.26 },
	position = { -0.52, 6.2, -0.585 },
	rotation = { 0, 90, 0 },
	color = EYE,
})
add({
	name = "LeftPupil",
	attachTo = "Head",
	shape = "Ball",
	size = { 0.13, 0.13, 0.13 },
	position = { -0.5, 6.17, -0.6 },
	color = INK,
})
add({
	name = "LeftLash",
	attachTo = "Head",
	size = { 0.32, 0.05, 0.03 },
	position = { -0.52, 6.32, -0.59 },
	rotation = { 0, 0, -10 },
	color = INK,
})
for _, sign in { -1, 1 } do
	add({
		name = if sign == -1 then "RightWink" else "RightWinkHalf", -- a "^": the closed, winking eye
		attachTo = "Head",
		size = { 0.17, 0.05, 0.03 },
		position = { 0.52 + 0.07 * sign, 6.2, -0.59 },
		rotation = { 0, 0, -25 * sign },
		color = INK,
	})
end
for _, side in SIDES do
	add({
		name = `{side.name}Brow`, -- arched over the shades, the open eye's raised
		attachTo = "Head",
		size = { 0.44, 0.08, 0.04 },
		position = { 0.56 * side.sign, if side.sign == -1 then 6.5 else 6.47, -0.59 },
		rotation = { 0, 0, if side.sign == -1 then 12 else -6 },
		color = INK,
	})
end
-- The lips are the Mouth bone: they pucker for the kiss.
add({ name = "Mouth", size = { 0.42, 0.18, 0.14 }, position = { 0, 5.3, -0.63 }, color = LIPS })
add({
	name = "UpperLip",
	attachTo = "Mouth",
	size = { 0.52, 0.15, 0.13 },
	position = { 0, 5.45, -0.63 },
	color = LIPS,
})
add({
	name = "BeautyMark",
	attachTo = "Head",
	size = { 0.1, 0.1, 0.04 },
	position = { 0.45, 5.22, -0.6 },
	color = INK,
})

-- GLAMOUR: pearls, a feather boa across her like a sash, the signed photo. ---
for index, x in { -0.6, -0.3, 0, 0.3, 0.6 } do
	add({
		name = `Pearl{index}`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.26, 0.26, 0.26 },
		position = { x, 4.62 + 0.18 * (x / 0.6) ^ 2, -0.62 },
		color = PEARL,
	})
end
-- The boa: a row of fluffy feather puffs, two violets, over her left
-- shoulder and down to her right hip (the lowest two ride on her hips).
for index = 0, 7 do
	local t = index / 7
	add({
		name = if index == 0 then "Boa" else `Boa{index + 1}`,
		attachTo = if index >= 6 then "Hips" else "Spine",
		shape = "Ball",
		size = if index % 2 == 0 then { 0.72, 0.72, 0.72 } else { 0.62, 0.62, 0.62 },
		position = { -1.2 + 2.6 * t, 4.55 - 1.55 * t, -0.62 },
		color = if index % 2 == 0 then BOA else BOA_LIGHT,
		material = "Fabric",
	})
end
-- A signed photo of herself in her left glove, a polaroid: her picture
-- (labels: "xoxo") on a white frame. She shows it to you as she blows the
-- kiss. It stays with her game-ready model too (`shown` below), so it sits
-- where that model's round glove holds it: the glove's front behind the photo
-- is z = -0.449, just inside the photo's back.
add({
	name = "Photo",
	attachTo = "LeftHand",
	size = { 0.66, 0.82, 0.05 },
	position = { -2.12, 5.62, -0.46 },
	rotation = { 0, 0, 8 },
	color = PHOTO,
})
add({
	name = "Picture",
	attachTo = "Photo",
	size = { 0.52, 0.56, 0.02 },
	position = { -2.131, 5.7, -0.495 },
	rotation = { 0, 0, 8 },
	color = PICTURE,
})

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the v02 model's bones (D-087), which the mesh's skin is bound to:
-- the eight of v01 (D-060), Mouth (v01's lip bone) and Shades (new in v02,
-- the centre of the frames' bridge on her face). The stand-in's shades turn
-- round the same point, so the peek moves them as it moves the model's.
local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 3.1, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.6, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.85, 0 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 5.05, 0 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 5.03, -0.72 } },
	{ bone = "Shades", parent = "Head", pivot = { 0, 5.78, -0.862 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.05, 4.45, 0 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.05, 4.45, 0 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.6, 2.75, 0 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.6, 2.75, 0 } },
}

-- Her two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- The red-carpet pose and a lip smack, then the peek over the shades and the wink.
	arrival = { action = "StarPose", text = "MUAH MUAH!", point = "AboveHead" },
	-- An air kiss thrown at you, and hearts.
	served = {
		action = "Kiss",
		text = "MUAH!",
		color = "FF4F7B",
		point = "BeakTip",
		effect = "hearts",
		atYou = true,
	},
}

-- THE GAME-READY MODEL (v02, D-087; docs/creatures/STELLINA-GAMEREADY.md):
-- what players see. The parts above stay the stand-in if Roblox can't load
-- it. Its 11 bones have the joints' names and pivots plus "Root" on the floor.
-- Numbers from its Studio import on 2026-12-25 (3D Importer, Scale Unit Stud,
-- World Forward Front), the same as its FBX: it faces -Z, its box is 4.971
-- wide, 7.849 tall and 2.348 deep with the feet on y = 0, and the Root bone
-- came in turned 180 degrees round Y, the other bones not turned under it.
local mesh: Mesh? = {
	meshId = 79782465853762, -- "Stellina", private to the game's group
	textureId = 139311320497947, -- her gold texture (Stellina_Atlas_v02.png), 1024 x 1024
	size = { 4.971, 7.849, 2.348 },
	center = { 0, 3.924, -0.2 },
	boneTurn = 180,
	-- The belly's lowest point is 2.015 above the feet, 1.085 below the root's
	-- centre (3.1): seated, the body drops sitDrop (0.6), so the root sits
	-- 0.6 + 1.085 above the cushion.
	seatHeight = 1.685,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 5.032, -1.184 } }, -- the front of her lips: the kiss
		{ name = "AboveHead", part = "Head", position = { 0, 8.779, 0 } }, -- 0.9 studs over her star point
		{ name = "ChestFx", part = "Spine", position = { 0, 4.0, -1.25 } }, -- in front of the boa
		-- The top of her right glove, a ball 0.82 wide round (2.105, 5.4, 0):
		-- her popcorn stands on it, like a waiter's tray. (Her left glove
		-- holds the photo, so a drink hangs under it.)
		{ name = "Palm", part = "RightHand", position = { 2.105, 5.76, 0 } },
	},
	shown = { "Photo", "Picture" }, -- the mesh leaves out her signed photo: the stand-in's stays
}

return {
	id = "MuahMuahStellina",
	displayName = "Muah Muah Stellina",
	rarity = "Legendary",
	-- Root centre at 3.1 studs. Body bottom 0.6 below it; seated it drops
	-- 0.6 more, onto a cushion 1.2 below the root (the model's SitHeight:
	-- GuestNpcs seats each creature at its own).
	rootSize = { 2, 2, 1 },
	hipHeight = 2.1,
	seatHeight = 1.2,
	sitDrop = 0.6,
	parts = parts,
	joints = joints,
	labels = {
		{ part = "Picture", face = "Front", title = "xoxo", subtitle = "STELLINA", color = "FFD24A" },
	},
	points = {
		{ name = "BeakTip", part = "Head", offset = { 0, -0.42, -0.7 } }, -- her lips: the kiss and its hearts
		{ name = "AboveHead", part = "Head", offset = { 0, 2.6, 0 } }, -- over her star point
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.9 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name and length; swap them if they sound wrong.
		-- Her voice, as the Pellicano's honk is its: the red carpet already
		-- clicks a camera shutter with each flash (Audio.star.shutter).
		arrival = "rbxassetid://9117020115", -- "Mouth Pop Thudding Airy Lip Smacks 6 (SFX)": "MUAH MUAH", 0.6 s
		snap = "rbxassetid://9117020129", -- "Mouth Pop Thudding Airy Lip Smacks 4 (SFX)": the "MUAH", 0.7 s
	},
	gags = gags,
	mesh = mesh,
	habits = nil :: Habits?, -- it moves like every creature
}
