--!strict
-- Species sheet: BU BU OPOSSUM, one of the first two Rares (D-094; card in
-- docs/creatures/FUNNIER-PASS.md, game-ready model in
-- docs/creatures/OPOSSUM-GAMEREADY.md). A plump, nervous opossum hugging a
-- striped box of popcorn, its tail a strip of ADMIT ONE tickets. "Bu!" is
-- Italian for "boo!". It sneaks in on tiptoe, with a glance over each
-- shoulder ("Tiptoe"). Served: BU! It gets such a fright that it plays
-- dead: flat on its back with X eyes, its popcorn everywhere and a little
-- ghost floating out of it, then up again as if nothing happened
-- ("PlayDead").
--
-- Players see its game-ready Blender model (`mesh` at the bottom), one
-- skinned mesh with a second texture for its play-dead face. These parts are
-- its blocky stand-in, built from Parts by Creatures/init.luau on the model's
-- exact joints, for when Roblox can't load the model.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/Opossum.spec.luau checks the numbers.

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
local FUR = "9C98B4" -- its lavender-grey fur
local BELLY = "E4E2E8"
local FACE = "FCFAF6" -- the white face
local EAR = "3A3448" -- dark ears and legs
local EAR_TIP = "B4A8C0"
local PINK = "FC9CB0" -- its nose, paws and feet
local INK = "2A1C24" -- eyes and brows
local SWEAT = "9CE0FC" -- the drop on its brow: it is always nervous
local RED = "E42C40" -- the tickets and the box's stripes
local WHITE = "FFFFFF"
local POPCORN = "FCEAA8"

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

-- BODY: round all over.
add({ name = "Hips", size = { 2.15, 1.15, 1.95 }, position = { 0, 1.018, 0 }, color = FUR })
add({ name = "Spine", size = { 2.2, 1.3, 1.95 }, position = { 0, 2.18, 0 }, color = FUR })
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 1.45, 1.05, 0.14 },
	position = { 0, 1.1, -0.98 },
	color = BELLY,
})
add({ name = "Neck", size = { 1.35, 0.4, 1.0 }, position = { 0, 2.92, -0.1 }, color = FUR })
add({ name = "Head", size = { 1.7, 1.2, 1.62 }, position = { 0, 3.5, -0.48 }, color = FACE })
add({
	name = "Nape", -- the grey fur over the back of its head
	attachTo = "Head",
	size = { 1.74, 1.1, 0.5 },
	position = { 0, 3.57, 0.16 },
	color = FUR,
})

-- FACE ------------------------------------------------------------------------
add({
	name = "Snout",
	attachTo = "Head",
	size = { 0.8, 0.52, 0.75 },
	position = { 0, 3.14, -1.42 },
	color = FACE,
})
-- The Mouth bone: the tip of its long snout, whiskers, nose and all.
add({ name = "Mouth", size = { 0.54, 0.4, 0.5 }, position = { 0, 3.08, -1.9 }, color = FACE })
add({
	name = "Nose",
	attachTo = "Mouth",
	shape = "Ball",
	size = { 0.3, 0.3, 0.3 },
	position = { 0, 3.14, -2.19 },
	color = PINK,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	for index, tilt in { 8, -8 } do
		add({
			name = `{name}Whisker{index}`,
			attachTo = "Mouth",
			size = { 0.5, 0.03, 0.03 },
			position = { 0.52 * sign, 3.1 + 0.04 * (if tilt > 0 then 1 else -1), -1.98 },
			rotation = { 0, 0, tilt * sign },
			color = INK,
		})
	end
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.3, 0.38, 0.06 },
		position = { 0.42 * sign, 3.62, -1.3 },
		color = INK,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Head",
		size = { 0.11, 0.12, 0.03 },
		position = { 0.42 * sign + 0.06, 3.72, -1.335 },
		color = WHITE,
	})
	add({
		name = `{name}Brow`, -- the inner ends up: worried
		attachTo = "Head",
		size = { 0.4, 0.07, 0.05 },
		position = { 0.44 * sign, 3.93, -1.3 },
		rotation = { 0, 0, -16 * sign },
		color = INK,
	})
	add({
		name = `{name}Ear`,
		attachTo = "Head",
		size = { 0.46, 0.56, 0.14 },
		position = { 0.66 * sign, 4.06, -0.05 },
		rotation = { 0, 0, -12 * sign },
		color = EAR,
	})
	add({
		name = `{name}EarTip`,
		attachTo = "Head",
		size = { 0.3, 0.16, 0.15 },
		position = { 0.7 * sign, 4.28, -0.05 },
		rotation = { 0, 0, -12 * sign },
		color = EAR_TIP,
	})
end
add({
	name = "Sweat",
	attachTo = "Head",
	shape = "Ball",
	size = { 0.26, 0.26, 0.26 },
	position = { 0.86, 3.92, -0.75 },
	color = SWEAT,
})

-- THE PLAY-DEAD FACE, hidden until BU!: X eyes over its own, and its tongue
-- out. The model wears its second texture instead. ------------------------------
add({
	name = "DeadFace",
	attachTo = "Head",
	hidden = true,
	size = { 1.5, 0.62, 0.05 },
	position = { 0, 3.68, -1.37 },
	color = FACE,
})
for _, side in SIDES do
	local sign = side.sign
	for index, tilt in { 45, -45 } do
		add({
			name = `Dead{side.name}Eye{index}`,
			attachTo = "DeadFace",
			size = { 0.46, 0.1, 0.04 },
			position = { 0.42 * sign, 3.66, -1.41 },
			rotation = { 0, 0, tilt },
			color = INK,
		})
	end
end
add({
	name = "DeadTongue",
	attachTo = "DeadFace",
	size = { 0.2, 0.34, 0.06 },
	position = { 0.12, 2.78, -2.05 },
	color = PINK,
})

-- THE POPCORN it hugs, always with it: it is part of its body, so a box it
-- buys isn't drawn a second time (Habits.holds). -------------------------------
add({
	name = "Box",
	attachTo = "Spine",
	size = { 0.8, 0.82, 0.78 },
	position = { 0, 2.36, -1.46 },
	color = WHITE,
})
for index, x in { -0.3, 0, 0.3 } do
	add({
		name = `BoxStripe{index}`,
		attachTo = "Spine",
		size = { 0.15, 0.84, 0.8 },
		position = { x, 2.36, -1.47 },
		color = RED,
	})
	add({
		name = `Popcorn{index}`,
		attachTo = "Spine",
		shape = "Ball",
		size = { 0.36, 0.36, 0.36 },
		position = { x * 0.8, 2.8, -1.4 - 0.12 * (index % 2) },
		color = POPCORN,
	})
end

-- ARMS, LEGS, TAIL --------------------------------------------------------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	bar(`{name}Arm`, nil, { 0.76 * sign, 2.6, -0.45 }, { 0.6 * sign, 2.28, -1.25 }, 0.34, FUR)
	add({
		name = `{name}Paw`,
		attachTo = `{name}Arm`,
		size = { 0.34, 0.3, 0.34 },
		position = { 0.56 * sign, 2.24, -1.36 },
		color = PINK,
	})
	add({
		name = `{name}Leg`,
		size = { 0.52, 0.85, 0.52 },
		position = { 0.5 * sign, 0.6, 0.05 },
		color = EAR,
	})
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.6, 0.2, 0.85 },
		position = { 0.5 * sign, 0.1, -0.155 },
		color = PINK,
	})
end
-- A strip of five tickets, curling back and up into a hook.
type Ticket = { y: number, z: number, tilt: number }
local TICKETS: { Ticket } = {
	{ y = 0.98, z = 1.2, tilt = 8 },
	{ y = 0.9, z = 1.78, tilt = -4 },
	{ y = 1.18, z = 2.28, tilt = -52 },
	{ y = 1.74, z = 2.46, tilt = -88 },
	{ y = 2.28, z = 2.22, tilt = -140 },
}
for index, ticket in TICKETS do
	local name = if index == 1 then "Tail" else `Ticket{index}`
	add({
		name = name,
		attachTo = if index == 1 then nil else "Tail",
		size = { 0.06, 0.42, if index == 1 then 0.8 else 0.58 },
		position = { 0, ticket.y, ticket.z },
		rotation = { ticket.tilt, 0, 0 },
		color = RED,
	})
	add({
		name = `Stub{index}`, -- its white print
		attachTo = "Tail",
		size = { 0.08, 0.2, 0.26 },
		position = { 0, ticket.y, ticket.z },
		rotation = { ticket.tilt, 0, 0 },
		color = WHITE,
	})
end

-- ITS SNACKS. Its paws are full, so its "hands", where GuestNpcs puts what a
-- guest ordered, are two spots: the first on top of its head, balanced
-- there, the second in the curl of its tail, as real opossums carry things. ----
add({
	name = "RightHand",
	attachTo = "Head",
	hidden = true, -- only a spot: never seen
	size = { 0.2, 0.2, 0.2 },
	position = { 0, 4.0, -0.4 },
	color = FACE,
})
add({
	name = "LeftHand",
	attachTo = "Tail",
	hidden = true,
	size = { 0.2, 0.2, 0.2 },
	position = { 0, 1.05, 1.8 },
	color = RED,
})

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the game-ready model's bones (OPOSSUM-GAMEREADY.md), so the
-- stand-in moves as the model does.
local joints: { Joint } = {
	{ bone = "Hips", parent = ROOT, pivot = { 0, 1.176, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 1.68, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 2.912, -0.224 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 3.192, -0.336 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 2.968, -1.624 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -0.694, 2.576, -0.504 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 0.694, 2.576, -0.504 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.47, 1.008, 0.056 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.47, 1.008, 0.056 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 1.12, 0.896 } },
}

-- The served gag's own sound (Creator Store, Pro Sound Effects library; its
-- two squeaks are in `sounds` below).
local FLOP = "rbxassetid://9113480917" -- "Body Fall Thud 1 (SFX)", 0.5 s

-- The served gag's timeline, in seconds after it starts. The times are
-- CreaturePose's for "PlayDead" (tests/Opossum.spec.luau checks they match):
-- the fright at 0.1, flat on its back at 0.38, up again from 1.2.
local deadCues: { Cue } = {
	-- It hits the floor, a soft thud: X eyes, and the popcorn flies.
	{ at = 0.38, show = { "DeadFace" }, effect = "popcorn", point = "ChestFx", sound = FLOP },
	-- Its ghost floats out of its mouth.
	{ at = 0.55, effect = "ghost", point = "BeakTip" },
	-- Alive again.
	{ at = 1.2, hide = { "DeadFace" } },
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- It sneaks in, hunched, and looks over each shoulder.
	arrival = { action = "Tiptoe", text = "", point = "AboveHead" },
	-- BU!
	served = {
		action = "PlayDead",
		text = "BU!",
		color = "B79CFF", -- a ghostly lavender
		point = "AboveHead",
		atYou = true, -- you gave it the fright
		cues = deadCues,
	},
}

-- What it does in its own way.
local habits: Habits? = {
	armsStill = true, -- it never lets go of its popcorn
	munch = { mouth = -8, head = -5 }, -- its snout dips to the box
	sit = { { bone = "Tail", axis = { 0, 1, 0 }, degrees = 88 } }, -- to its right, out of the backrest
	holds = "Popcorn",
}

-- THE GAME-READY MODEL v02 (D-091; docs/creatures/OPOSSUM-GAMEREADY.md): one
-- skinned mesh, 1,948 triangles, one 1024 x 1024 texture, and a second one
-- with its X eyes. Its Studio import on 2026-12-25 uploaded all three to the
-- game's group (private), and measured this box, the same as the FBX file's:
-- feet on y = 0, facing -Z, the Root bone turned 180 degrees round Y, like
-- every model from the same exporter. To show the stand-in instead, set every
-- id to 0 (all three, or the sheet is refused).
local mesh: Mesh? = {
	version = "v02",
	meshId = 90741404977313,
	textureId = 83118583386959,
	size = { 2.363, 4.365, 5.003 },
	center = { 0, 2.1936, 0.1558 },
	boneTurn = 180,
	-- Its belly's bottom is 0.733 under the Hips pivot (the root's centre),
	-- and it drops 0.3 into the seat (sitDrop).
	seatHeight = 1.033,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 2.834, -2.128 } }, -- under its nose
		{ name = "AboveHead", part = "Head", position = { 0, 4.976, -0.448 } },
		{ name = "ChestFx", part = "Spine", position = { 0, 2.856, -1.434 } }, -- over the popcorn
		{ name = "Palm", part = "RightHand", position = { 0, 4.0, -0.45 } }, -- on its crown
		{ name = "LeftPalm", part = "LeftHand", position = { 0, 1.0, 1.85 } }, -- in the curl of its tail
	},
	faces = {
		{ name = "DeadFace", textureId = 71975026299616 }, -- X eyes, tongue out
	},
}

return {
	id = "BuBuOpossum",
	displayName = "Bu Bu Opossum",
	rarity = "Rare",
	-- Root centre at 1.176 studs, the Hips pivot: 0.426 above the floor at
	-- its bottom.
	rootSize = { 1.6, 1.5, 1.2 },
	hipHeight = 0.426,
	seatHeight = 1.033,
	sitDrop = 0.3,
	parts = parts,
	joints = joints,
	labels = {} :: { Label }, -- nothing written on it
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, -0.246, -0.228 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 1.476, 0.032 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0.78, -1.434 } },
		{ name = "Palm", part = "RightHand", offset = { 0, 0.1, 0 } },
		{ name = "LeftPalm", part = "LeftHand", offset = { 0, 0.05, 0 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name, length and description (nobody here can
		-- listen); swap any that sounds wrong. The thud is in the served
		-- gag's cues above.
		arrival = "rbxassetid://9113863337", -- "Comic Squeak 1 (SFX)", two small squeaks: it sneaks in, 0.6 s
		snap = "rbxassetid://9113863341", -- "Comic Squeak 2 (SFX)", a squeal: BU!, the fright, 1 s
	},
	gags = gags,
	mesh = mesh,
	habits = habits,
}
