--!strict
-- Species sheet: CIAK CIAK PELLICANO, the MVP Legendary (D-010, D-011).
-- A proud pelican whose beak is a film clapperboard: the top stick is the
-- upper beak, the black slate is the lower beak and pouch. When served it
-- snaps "CIAK!". Design: docs/creatures/PELLICANO-DESIGN.md.
--
-- Players see the game-ready Blender model (`mesh` at the bottom: v02 with
-- the big friendly eyes, D-088; v01 behind it, D-066). The parts are the
-- blocky stand-in, built from Parts by Creatures/init.luau: the game shows it
-- if no model can load, and its bone parts and hands stay, invisible, under
-- the mesh (docs/creatures/PELLICANO-BLENDER-BRIEF.md uses the same
-- measurements).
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
	version: string?,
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
	fallback: Mesh?,
}

-- Palette (hex). The Blender texture uses the same colours.
local WHITE = "F5F3EC" -- feathers
local CREAM = "FFE7B8" -- chest and belly
local WING = "E6E8EC" -- wing coverts, a shade cooler than the body
local BLACK = "1C1C21" -- flight feathers, slate, clapper stick
local CHALK = "F2F2F2" -- clapper stripes and slate writing
local ORANGE = "FF8C28" -- legs, feet, beak hook
local BERET = "C81E2D" -- director's beret
local GOLD = "FFC828" -- Legendary gold: film-reel medallion (matches RARITY_COLORS)
local EYE = "FFFFFF"
local EYE_PATCH = "FFB347" -- bare skin around the eye
local PUPIL = "111114"

type Side = { name: string, sign: number } -- sign: -1 = left (-X), 1 = right (+X)
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- BODY ---------------------------------------------------------------------
add({ name = "Hips", size = { 3.2, 1.8, 3.4 }, position = { 0, 3.1, 0.3 }, color = WHITE })
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 2.6, 1.5, 0.3 },
	position = { 0, 3.3, -1.45 },
	color = CREAM,
})
add({ name = "Spine", size = { 2.8, 1.4, 2.8 }, position = { 0, 4.6, 0 }, color = WHITE })
add({
	name = "Chest",
	attachTo = "Spine",
	size = { 2.2, 1.0, 0.3 },
	position = { 0, 4.55, -1.45 },
	color = CREAM,
})
add({
	name = "Tail",
	shape = "Wedge", -- tall end at the back
	size = { 1.8, 0.8, 1.4 },
	position = { 0, 3.55, 2.65 },
	color = WHITE,
})

-- LEGS (short and orange: stubby legs hide animation flaws) ----------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Leg`,
		size = { 0.45, 2.2, 0.45 },
		position = { 0.8 * sign, 1.3, 0.3 },
		color = ORANGE,
	})
	add({
		name = `{name}Foot`, -- mostly under the leg, so the toe does not dig in mid-step
		attachTo = `{name}Leg`,
		size = { 1.0, 0.25, 1.3 },
		position = { 0.8 * sign, 0.125, 0.1 },
		color = ORANGE,
	})
end

-- WINGS (hang at the sides; "RightHand" holds the popcorn bucket) ----------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({ name = `{name}Arm`, size = { 0.4, 2.4, 2.2 }, position = { 1.8 * sign, 3.9, 0.3 }, color = WING })
	add({
		name = `{name}Wingtip`, -- black flight feathers at the back
		attachTo = `{name}Arm`,
		size = { 0.42, 0.7, 1.4 },
		position = { 1.8 * sign, 2.95, 0.75 },
		color = BLACK,
	})
	add({
		name = `{name}Hand`, -- the front tip of the wing, where snacks are held
		attachTo = `{name}Arm`,
		size = { 0.42, 0.5, 0.6 },
		position = { 1.8 * sign, 2.95, -0.5 },
		color = WING,
	})
end

-- NECK AND HEAD ------------------------------------------------------------
add({ name = "Neck", size = { 1.0, 1.4, 1.0 }, position = { 0, 5.7, -1.0 }, color = WHITE })
add({ name = "Head", size = { 1.5, 1.3, 1.7 }, position = { 0, 6.75, -1.05 }, color = WHITE })
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}EyePatch`, -- bare orange skin around the eye, like a real pelican
		attachTo = "Head",
		size = { 0.1, 0.8, 0.85 },
		position = { 0.77 * sign, 6.82, -1.42 },
		color = EYE_PATCH,
	})
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.1, 0.55, 0.55 },
		position = { 0.81 * sign, 6.84, -1.45 },
		color = EYE,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		size = { 0.1, 0.3, 0.3 },
		position = { 0.85 * sign, 6.8, -1.56 },
		color = PUPIL,
	})
	add({
		name = `{name}Brow`, -- slanted down at the front: a serious director
		attachTo = "Head",
		size = { 0.12, 0.15, 0.75 },
		position = { 0.8 * sign, 7.17, -1.45 },
		rotation = { -15, 0, 0 },
		color = BLACK,
	})
end
add({
	name = "Beret",
	attachTo = "Head",
	shape = "Cylinder", -- a cylinder's axis is X; turned upright, tilted to one side
	size = { 0.35, 1.9, 1.9 },
	position = { 0.15, 7.5, -1.0 },
	rotation = { 0, 0, 78 },
	color = BERET,
	material = "Fabric",
})
add({
	name = "BeretStem",
	attachTo = "Head",
	size = { 0.15, 0.3, 0.15 },
	position = { 0.2, 7.8, -1.0 },
	color = BERET,
})

-- BEAK = CLAPPERBOARD --------------------------------------------------------
-- Upper beak (bone "Mouth"): the clapper stick, black with white stripes.
add({ name = "Mouth", size = { 1.3, 0.35, 3.2 }, position = { 0, 6.55, -3.5 }, color = BLACK })
for index, z in { -2.5, -3.3, -4.1, -4.9 } do
	add({
		name = `MouthStripe{index}`,
		attachTo = "Mouth",
		size = { 1.34, 0.37, 0.4 },
		position = { 0, 6.55, z },
		color = CHALK,
	})
end
add({
	name = "BeakHook",
	attachTo = "Mouth",
	size = { 0.5, 0.35, 0.3 },
	position = { 0, 6.45, -5.2 },
	color = ORANGE,
})
-- Lower beak and pouch: the slate, fixed to the head, chalk writing on both sides.
add({
	name = "Slate",
	attachTo = "Head",
	size = { 1.2, 1.3, 3.1 },
	position = { 0, 5.7, -3.45 },
	color = BLACK,
})
for index, z in { -2.1, -2.9, -3.7, -4.5 } do
	add({
		name = `SlateStripe{index}`, -- opposite to the stick's stripes, like a real clapperboard
		attachTo = "Slate",
		size = { 1.24, 0.25, 0.4 },
		position = { 0, 6.22, z },
		color = CHALK,
	})
end

-- LEGENDARY BLING: a gold film-reel medallion on a chain ---------------------
add({
	name = "Medallion",
	attachTo = "Spine",
	shape = "Cylinder", -- axis turned to face forward
	size = { 0.2, 1.1, 1.1 },
	position = { 0, 4.35, -1.62 },
	rotation = { 0, 90, 0 },
	color = GOLD,
	material = "Metal",
})
for index, offset in { { 0, 0.28 }, { -0.24, -0.14 }, { 0.24, -0.14 } } do
	add({
		name = `ReelHole{index}`,
		attachTo = "Medallion",
		shape = "Cylinder",
		size = { 0.22, 0.28, 0.28 },
		position = { offset[1], 4.35 + offset[2], -1.62 },
		rotation = { 0, 90, 0 },
		color = BLACK,
	})
end
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Chain`,
		attachTo = "Spine",
		size = { 0.12, 1.0, 0.12 },
		position = { 0.32 * sign, 4.95, -1.62 },
		rotation = { 0, 0, -28 * sign }, -- tops lean outward to the neck
		color = GOLD,
		material = "Metal",
	})
end

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
local joints: { Joint } = {
	{ bone = "Hips", parent = "HumanoidRootPart", pivot = { 0, 3.2, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.9, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 5.1, -0.9 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 6.2, -1.0 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 6.55, -1.9 } }, -- clapper hinge
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.6, 5.0, -0.1 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.6, 5.0, -0.1 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.8, 2.4, 0.3 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.8, 2.4, 0.3 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 3.4, 2.0 } },
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- Head up, beak open, wings wide, a toy-horn honk: "CIAK CIAK!"
	arrival = { action = "Honk", text = "CIAK CIAK!", point = "AboveHead" },
	-- The clapperboard beak opens and slams: "CIAK!" and chalk dust off the slate.
	served = { action = "Snap", text = "CIAK!", color = CHALK, point = "BeakTip", effect = "chalk" },
}

-- THE GAME-READY MODELS (docs/creatures/PELLICANO-GAMEREADY.md and
-- PELLICANO-GAMEREADY-V02.md): what players see. The parts above stay the
-- stand-in if no model can load. Each model's 11 bones have the joints' names
-- and pivots plus "Root" on the floor, and both models share them, the belly
-- height, the effect points and the texture layout.

-- v01 (D-046, D-066). Numbers from the Studio import test of 2026-12-24 (3D
-- Importer, Scale Unit Stud, World Forward Front): it faces -Z, its box is
-- 4.257 wide, 8.408 tall and 8.262 long with the feet on y = 0, and the Root
-- bone came in turned 180 degrees round Y, the other bones not turned under it.
local V01: Mesh = {
	version = "v01",
	meshId = 88381187413127, -- "Pellicano", private to the game's group
	textureId = 85688487839388, -- "base_color_texture", 1024 x 1024
	size = { 4.257, 8.408, 8.262 },
	center = { 0, 4.204, -1.54 },
	boneTurn = 180,
	-- The belly's lowest point is 1.95 above the feet, 1.25 below the Hips
	-- pivot: seated, the body drops sitDrop (0.6), so the root sits
	-- 0.6 + 1.25 above the cushion.
	seatHeight = 1.85,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 6.45, -5.75 } }, -- the clapper's tip
		{ name = "AboveHead", part = "Head", position = { 0, 9.45, -0.85 } }, -- 1 stud over the beret
		{ name = "ChestFx", part = "Spine", position = { 0, 4.45, -1.6 } }, -- the gold film reel
	},
}

-- v02 with eyes B (D-077 beauty pass, Andres's pick on 2026-12-25; D-088):
-- a round pear body with a cream bib, plump folded wings, a five-feather
-- tail fan, a rounder head, big round brown eyes; 3,768 triangles (v01
-- 3,988). Same exporter and import settings as v01, so the same bones and
-- bone turn (its Studio import on 2026-12-25 showed both). Its box, the same
-- in the FBX and in that import: 3.83 wide (the wings sit closer), 8.408
-- tall, 8.43 long (the tail fan reaches 0.17 further back), the beak front
-- at z = -5.67 like v01's, so its centre is 0.085 further back. The belly is
-- 1.95 above the feet, like v01's, and the beak, the beret and the medallion
-- did not move.
local V02: Mesh = {
	version = "v02",
	meshId = 91315539401119, -- "Pellicano" (v02), private to the game's group
	textureId = 126114899951688, -- its own texture: v01's layout with the eye square repainted
	size = { 3.83, 8.408, 8.43 },
	center = { 0, 4.204, -1.455 },
	boneTurn = 180,
	seatHeight = 1.85, -- the same belly height as v01
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 6.45, -5.75 } },
		{ name = "AboveHead", part = "Head", position = { 0, 9.45, -0.85 } },
		{ name = "ChestFx", part = "Spine", position = { 0, 4.45, -1.6 } },
	},
	-- If Roblox can't load v02 (say its upload is held in moderation), the
	-- server shows v01, and the blocky stand-in only if v01 fails too.
	fallback = V01,
}

-- THE ONE SETTING (D-088): which model players see. "v02" is the friendlier
-- Pellicano, with v01 behind it; "v01" puts the old one back on its own.
local MODEL: string = "v02"
local mesh: Mesh? = if MODEL == "v01" then V01 else V02

return {
	id = "CiakCiakPellicano",
	displayName = "Ciak Ciak Pellicano",
	rarity = "Legendary",
	-- Root centre at 3.2 studs, like a 1.5x avatar's hips. The body bottom is
	-- 1.0 below the root standing; seated it drops 0.6 more, so it rests on
	-- the cushion 1.6 below the root (GuestNpcs SIT_HEIGHT = 1.6).
	rootSize = { 2, 2, 1 },
	hipHeight = 2.2,
	seatHeight = 1.6,
	sitDrop = 0.6,
	parts = parts,
	joints = joints,
	labels = {
		{ part = "Slate", face = "Left", title = "CIAK!", subtitle = "SCENA 1 - CIAK 15", color = CHALK },
		{ part = "Slate", face = "Right", title = "CIAK!", subtitle = "SCENA 1 - CIAK 15", color = CHALK },
	},
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0, -1.6 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.6, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -1.6 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name and length; swap them if they sound wrong.
		arrival = "rbxassetid://9113438365", -- "Bike Horn Squeeze 2 (SFX)": a few toy-horn honks, 1.3 s
		snap = "rbxassetid://9120916820", -- "Wood Impacts 13 (SFX)": one wood-on-wood clunk, 0.5 s
	},
	gags = gags,
	mesh = mesh,
	habits = nil :: Habits?, -- it moves like every creature
}
