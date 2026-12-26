--!strict
-- Species sheet: OCCHIO OCCHIO TARSIO, one of the first two Rares (D-094;
-- card in docs/creatures/FUNNIER-PASS.md, game-ready model in
-- docs/creatures/TARSIO-GAMEREADY.md). A little orange tarsier behind
-- enormous red-and-cyan 3D glasses with huge cartoon eyes on the lenses.
-- "Occhio!" is Italian for "watch out!", and "eye". It walks in with its
-- glasses hopping on its face ("Blink"). Served: OCCHIO! The glasses jump
-- off its face at you on two springs, its arms fly up, and its real eyes
-- under them are tiny ("Occhio").
--
-- Players see its game-ready Blender model (`mesh` at the bottom), one
-- skinned mesh whose `Glasses` bone holds the glasses. These parts are its
-- blocky stand-in, built from Parts by Creatures/init.luau on the model's
-- exact joints, for when Roblox can't load the model.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/Tarsio.spec.luau checks the numbers.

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
type Label = { part: string, face: string, title: string, subtitle: string, color: string }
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

-- Palette (hex), from the model's texture.
local FUR = "E78A40" -- its orange fur
local FUR_LIGHT = "FC9C54" -- the crown and the ears' rims
local CREAM = "FCE4C8" -- the muzzle, the belly, the tail's tuft
local SKIN = "FCB49C" -- its long hands and feet
local PINK = "FC90B4" -- its nose, its toe pads, inside its ears
local CARD = "FCFCFC" -- the glasses' white card
local RED = "F03C54" -- the lens on its left
local CYAN = "3CC0E8" -- the lens on its right
local INK = "24160F" -- pupils

type Side = { name: string, sign: number } -- sign: -1 = left (-X), 1 = right (+X)
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local ROOT = "HumanoidRootPart"

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- A square bar from `from` to `to` (model space), `width` thick: its local Z
-- runs along it, turned with CFrame.Angles(x, y, 0).
local function bar(name: string, attachTo: string?, from: Vec3, to: Vec3, width: number, color: string)
	local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	local ux, uy, uz = dx / length, dy / length, dz / length
	add({
		name = name,
		attachTo = attachTo,
		size = { width, width, length },
		position = { from[1] + dx / 2, from[2] + dy / 2, from[3] + dz / 2 },
		rotation = { math.deg(math.atan2(-uy, uz)), math.deg(math.asin(ux)), 0 },
		color = color,
	})
end

local FACING: Vec3 = { 0, 90, 0 } -- turns a Cylinder (along X) into a disc that faces front

-- BODY: a small pear under a big round head.
add({ name = "Hips", size = { 1.5, 0.72, 1.3 }, position = { 0, 1.42, 0 }, color = FUR })
add({ name = "Spine", size = { 1.4, 0.78, 1.2 }, position = { 0, 2.09, 0 }, color = FUR })
add({
	name = "Belly",
	attachTo = "Spine",
	size = { 0.9, 0.95, 0.12 },
	position = { 0, 1.87, -0.62 },
	color = CREAM,
})
add({ name = "Neck", size = { 0.95, 0.35, 0.85 }, position = { 0, 2.55, -0.05 }, color = FUR })
add({ name = "Head", size = { 2.35, 1.75, 1.8 }, position = { 0, 3.5, -0.1 }, color = FUR })
add({
	name = "Crown",
	attachTo = "Head",
	size = { 1.85, 0.32, 1.45 },
	position = { 0, 4.5, -0.1 },
	color = FUR_LIGHT,
})

-- FACE ------------------------------------------------------------------------
add({
	name = "Muzzle",
	attachTo = "Head",
	size = { 0.95, 0.42, 0.24 },
	position = { 0, 2.98, -1.08 },
	color = CREAM,
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.24, 0.14, 0.08 },
	position = { 0, 3.1, -1.23 },
	color = PINK,
})
-- The Mouth bone: the lower muzzle, which drops to munch.
add({ name = "Mouth", size = { 0.62, 0.16, 0.34 }, position = { 0, 2.7, -1.0 }, color = CREAM })
for _, side in SIDES do
	local name, sign = side.name, side.sign
	-- The joke: its real eyes, tiny and shocked, painted on the face where
	-- the glasses hide them until they fly off.
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.05, 0.3, 0.3 },
		position = { 0.5 * sign, 3.72, -1.02 },
		rotation = FACING,
		color = CARD,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.05, 0.1, 0.1 },
		position = { 0.5 * sign, 3.72, -1.04 },
		rotation = FACING,
		color = INK,
	})
	add({
		name = `{name}Ear`, -- tall leaf ears, leaning out
		attachTo = "Head",
		size = { 0.72, 1.3, 0.2 },
		position = { 0.95 * sign, 4.66, 0 },
		rotation = { 0, 0, -18 * sign },
		color = FUR,
	})
	add({
		name = `{name}EarInside`,
		attachTo = "Head",
		size = { 0.42, 0.92, 0.06 },
		position = { 0.96 * sign, 4.68, -0.11 },
		rotation = { 0, 0, -18 * sign },
		color = PINK,
	})
end

-- THE 3D GLASSES (the Glasses bone; hiding nothing at rest but its real
-- eyes): a white card with a red lens on its left and a cyan one on its
-- right, a big cross-eyed cartoon eye on each. --------------------------------
add({ name = "Glasses", size = { 2.8, 1.12, 0.1 }, position = { 0, 3.72, -1.39 }, color = CARD })
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Lens`,
		attachTo = "Glasses",
		shape = "Cylinder",
		size = { 0.05, 0.96, 0.96 },
		position = { 0.68 * sign, 3.72, -1.45 },
		rotation = FACING,
		color = if sign < 0 then RED else CYAN,
	})
	add({
		name = `{name}LensEye`,
		attachTo = "Glasses",
		shape = "Cylinder",
		size = { 0.05, 0.56, 0.56 },
		position = { 0.54 * sign, 3.72, -1.48 },
		rotation = FACING,
		color = CARD,
	})
	add({
		name = `{name}LensPupil`,
		attachTo = "Glasses",
		shape = "Cylinder",
		size = { 0.05, 0.3, 0.3 },
		position = { 0.45 * sign, 3.72, -1.51 },
		rotation = FACING,
		color = INK,
	})
	add({
		name = `{name}Temple`, -- back along its head to the ear
		attachTo = "Glasses",
		size = { 0.06, 0.14, 1.45 },
		position = { 1.33 * sign, 3.95, -0.62 },
		color = CARD,
	})
end

-- ARMS, LEGS, TAIL --------------------------------------------------------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	bar(`{name}Arm`, nil, { 0.7 * sign, 2.3, -0.08 }, { 0.98 * sign, 1.06, -0.24 }, 0.25, FUR)
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.36, 0.3, 0.18 },
		position = { 0.98 * sign, 0.93, -0.25 },
		color = SKIN,
	})
	add({
		name = `{name}Leg`,
		size = { 0.44, 1.18, 0.46 },
		position = { 0.42 * sign, 0.73, 0.05 },
		color = FUR,
	})
	add({
		name = `{name}Foot`, -- a tarsier's long feet
		attachTo = `{name}Leg`,
		size = { 0.5, 0.16, 1.13 },
		position = { 0.46 * sign, 0.08, -0.3 },
		color = SKIN,
	})
	add({
		name = `{name}Toes`,
		attachTo = `{name}Leg`,
		size = { 0.56, 0.15, 0.2 },
		position = { 0.46 * sign, 0.075, -0.94 },
		color = PINK,
	})
end
-- Long and thin: back, then up, with a cream tuft at the end.
bar("Tail", nil, { 0, 1.52, 0.5 }, { 0, 1.28, 1.72 }, 0.17, FUR)
bar("TailUp", "Tail", { 0, 1.24, 1.68 }, { 0, 3.2, 1.95 }, 0.17, FUR)
add({
	name = "TailTuft",
	attachTo = "Tail",
	shape = "Ball",
	size = { 0.52, 0.52, 0.52 },
	position = { 0, 3.35, 1.95 },
	color = CREAM,
})

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the game-ready model's 12 bones (TARSIO-GAMEREADY.md; Root on the
-- floor is the code's), so the stand-in moves as the model does.
local joints: { Joint } = {
	{ bone = "Hips", parent = ROOT, pivot = { 0, 1.35, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 1.8, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 2.45, -0.05 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 2.6, -0.1 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 3.0, -0.7 } },
	{ bone = "Glasses", parent = "Head", pivot = { 0, 3.72, -1.093 } }, -- the bridge, on the face
	{ bone = "LeftArm", parent = "Spine", pivot = { -0.72, 2.25, -0.1 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 0.72, 2.25, -0.1 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.42, 1.25, 0.05 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.42, 1.25, 0.05 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 1.5, 0.6 } },
}

-- The served gag's timeline, in seconds after it starts. The time is
-- CreaturePose's for "Occhio" (tests/Tarsio.spec.luau checks it matches):
-- the glasses are out at 0.12, and on its face again at 0.86.
local occhioCues: { Cue } = {
	-- A red and cyan pop, and a spring behind each lens until they are back.
	{ at = 0.12, effect = "pop3d", point = "GlassesFx" },
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- Its glasses hop on its face, twice: they are far too big for it.
	arrival = { action = "Blink", text = "", point = "AboveHead" },
	-- OCCHIO!
	served = {
		action = "Occhio",
		text = "OCCHIO!",
		color = RED,
		point = "AboveHead",
		atYou = true, -- the glasses jump at you
		cues = occhioCues,
	},
}

-- What it does in its own way.
local habits: Habits? = {
	munch = { mouth = -10, head = -6 }, -- a jaw, not a beak
	sit = { { bone = "Tail", axis = { 0, 1, 0 }, degrees = 75 } }, -- to its right, out of the backrest
	-- Its hands hang by its knees: up in front of it, and out past its feet
	-- (which stick up in a seat), with a snack in each.
	carry = {
		{ bone = "RightArm", axis = { 0.9082, -0.3866, 0.1601 }, degrees = 49 },
		{ bone = "LeftArm", axis = { 0.9082, 0.3866, -0.1601 }, degrees = 49 },
	},
}

-- THE GAME-READY MODEL v02 (D-091; docs/creatures/TARSIO-GAMEREADY.md): one
-- skinned mesh, 1,952 triangles, and one 1024 x 1024 texture. Its Studio
-- import on 2026-12-25 uploaded both to the game's group (private), and
-- measured this box, the same as the FBX file's: feet on y = 0, facing -Z, the
-- Root bone turned 180 degrees round Y, like every model from the same
-- exporter. To show the stand-in instead, set both ids to 0.
local mesh: Mesh? = {
	version = "v02",
	meshId = 105681672940590,
	textureId = 139264187746265,
	size = { 3.024, 5.39, 3.591 },
	center = { 0, 2.7018, 0.3557 },
	boneTurn = 180,
	-- Its belly's bottom is 0.293 under the Hips pivot (the root's centre),
	-- and it drops 0.3 into the seat (sitDrop).
	seatHeight = 0.593,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 2.86, -1.161 } }, -- its mouth
		{ name = "AboveHead", part = "Head", position = { 0, 5.997, -0.1 } },
		{ name = "ChestFx", part = "Spine", position = { 0, 1.85, -0.98 } },
		{ name = "GlassesFx", part = "Glasses", position = { 0, 3.72, -1.46 } }, -- between the lenses
		-- Its snacks stand on its hands.
		{ name = "Palm", part = "RightHand", position = { 0.98, 0.95, -0.34 } },
		{ name = "LeftPalm", part = "LeftHand", position = { -0.98, 0.95, -0.34 } },
	},
}

return {
	id = "OcchioOcchioTarsio",
	displayName = "Occhio Occhio Tarsio",
	rarity = "Rare",
	-- Root centre at 1.35 studs, the Hips pivot: 0.55 above the floor at its
	-- bottom.
	rootSize = { 1.6, 1.6, 0.8 },
	hipHeight = 0.55,
	seatHeight = 0.59,
	sitDrop = 0.3,
	parts = parts,
	joints = joints,
	labels = {} :: { Label }, -- nothing written on it
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0.16, -0.161 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 2.497, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, -0.24, -0.98 } },
		{ name = "GlassesFx", part = "Glasses", offset = { 0, 0, -0.15 } },
		{ name = "Palm", part = "RightHand", offset = { 0, 0.02, -0.09 } },
		{ name = "LeftPalm", part = "LeftHand", offset = { 0, 0.02, -0.09 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name, length and description (nobody here can
		-- listen); swap either that sounds wrong.
		arrival = "rbxassetid://9113863528", -- "Comic Tube Bounce 2 (SFX)", a hollow little bonk: its glasses hop, 0.6 s
		snap = "rbxassetid://9113854234", -- "Comic Boinks 1 (SFX)", springy: OCCHIO!, the glasses jump out, 1.1 s
	},
	gags = gags,
	mesh = mesh,
	habits = habits,
}
