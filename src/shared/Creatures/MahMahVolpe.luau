--!strict
-- Species sheet: MAH MAH VOLPE, the first Epic (D-094; card in
-- docs/creatures/WAVE-2.md, the second beat of its joke in
-- docs/creatures/FUNNIER-PASS.md, game-ready model in
-- docs/creatures/VOLPE-GAMEREADY.md). The film critic nobody can please: a
-- fox in a red beret, a gold monocle and a striped scarf, with a pencil, a
-- notepad and ears that are rating cards (five stars on one, one of five on
-- the other). "Mah!" is the Italian "meh". It walks in taking notes:
-- "HMM..." ("Review"). Served: MAH! A big shrug, and its notepad falls out
-- of its paw with five stars on the back. Then, when it thinks nobody sees,
-- a sniffle into a hanky: it loved the film ("Mah").
--
-- Players see its game-ready Blender model (`mesh` at the bottom): a skinned
-- body and three rigid props on one texture, the notepad, the wet eyes with
-- the five-star ear, and the hanky. These parts are its blocky stand-in,
-- built from Parts by Creatures/init.luau on the model's exact joints, for
-- when Roblox can't load the model. The stand-in's notepad, eyes and hanky
-- have the props' names, so the served gag's cues work the same way.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/Volpe.spec.luau checks the numbers.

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
local FUR = "E86C24" -- its orange fur
local FUR_DARK = "C85420"
local CREAM = "FCF6E8" -- cheeks, jaw, bib, the tip of its tail, the ear cards
local DARK = "3C2824" -- ear tips, socks and paws
local INK = "241814"
local BERET = "B4142C"
local GOLD = "FCC43C" -- the monocle, stars, the pencil
local NO_STAR = "9C98C0" -- a star it didn't give
local SCARF = "2C2A3C"
local EYE = "F4D488" -- half-closed amber eyes
local PINK = "FC84B4" -- the pencil's eraser
local WET = "8CD0FC" -- tears
local PAPER = "FCFCFC"
local BINDING = "B4142C"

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

-- BODY: slim, with a cream bib.
add({ name = "Hips", size = { 1.4, 0.77, 1.25 }, position = { 0, 1.609, -0.03 }, color = FUR })
add({ name = "Spine", size = { 1.5, 1.3, 1.35 }, position = { 0, 2.6, -0.03 }, color = FUR })
add({
	name = "Bib",
	attachTo = "Spine",
	size = { 0.85, 1.05, 0.12 },
	position = { 0, 2.45, -0.72 },
	color = CREAM,
})
-- Its scarf is wound round the Neck bone, one end hanging on its left.
add({ name = "Neck", size = { 1.5, 0.46, 1.35 }, position = { 0, 3.3, -0.12 }, color = SCARF })
add({
	name = "ScarfBand",
	attachTo = "Neck",
	size = { 1.54, 0.15, 1.39 },
	position = { 0, 3.3, -0.12 },
	color = GOLD,
})
add({
	name = "ScarfEnd",
	attachTo = "Neck",
	size = { 0.34, 0.85, 0.14 },
	position = { -0.46, 2.75, -0.82 },
	color = SCARF,
})
for index, y in { 2.95, 2.65 } do
	add({
		name = `ScarfEndBand{index}`,
		attachTo = "Neck",
		size = { 0.36, 0.13, 0.16 },
		position = { -0.46, y, -0.82 },
		color = GOLD,
	})
end

-- HEAD --------------------------------------------------------------------------
add({ name = "Head", size = { 2.3, 1.45, 1.85 }, position = { 0, 4.3, -0.2 }, color = FUR })
add({
	name = "Cheeks", -- wide cream cheeks
	attachTo = "Head",
	size = { 2.7, 0.6, 1.1 },
	position = { 0, 3.8, -0.5 },
	color = CREAM,
})
add({
	name = "Snout",
	attachTo = "Head",
	size = { 0.78, 0.42, 0.85 },
	position = { 0, 3.86, -1.45 },
	color = FUR,
})
add({
	name = "Nose",
	attachTo = "Head",
	shape = "Ball",
	size = { 0.34, 0.34, 0.34 },
	position = { 0, 3.98, -1.88 },
	color = INK,
})
-- The Mouth bone: its lower jaw.
add({ name = "Mouth", size = { 0.52, 0.2, 0.75 }, position = { 0, 3.52, -1.38 }, color = CREAM })
add({
	name = "Monocle", -- a gold ring round its right eye
	attachTo = "Head",
	shape = "Cylinder",
	size = { 0.05, 0.72, 0.72 },
	position = { 0.5, 4.42, -1.14 },
	rotation = FACING,
	color = GOLD,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.42, 0.34, 0.06 },
		position = { 0.5 * sign, 4.42, -1.16 },
		color = EYE,
	})
	add({
		name = `{name}Pupil`,
		attachTo = "Head",
		size = { 0.17, 0.24, 0.04 },
		position = { 0.47 * sign, 4.38, -1.19 },
		color = INK,
	})
	add({
		name = `{name}Lid`, -- half closed: unimpressed
		attachTo = "Head",
		size = { 0.46, 0.16, 0.1 },
		position = { 0.5 * sign, 4.54, -1.17 },
		color = FUR_DARK,
	})
end
add({
	name = "Brow", -- one eyebrow up, over its left eye
	attachTo = "Head",
	size = { 0.5, 0.09, 0.08 },
	position = { -0.52, 4.84, -1.14 },
	rotation = { 0, 0, -14 },
	color = INK,
})
add({
	name = "Beret",
	attachTo = "Head",
	shape = "Cylinder",
	size = { 0.32, 1.55, 1.55 },
	position = { 0.05, 5.12, -0.15 },
	rotation = { 0, 0, 97 },
	color = BERET,
})
add({
	name = "BeretStem",
	attachTo = "Head",
	size = { 0.1, 0.22, 0.1 },
	position = { 0.08, 5.36, -0.15 },
	color = BERET,
})

-- THE EARS are rating cards. Five stars each: its left has five gold ones,
-- its right one of five, until the sniffle shows what it really thought.
local EAR_TILT = 14 -- degrees, leaning out
local STARS: { Vec3 } = { -- on the card, from its middle: right, up, forward
	{ -0.14, -0.3, 0 },
	{ 0.13, -0.24, 0 },
	{ 0, 0.02, 0 },
	{ -0.13, 0.28, 0 },
	{ 0.12, 0.36, 0 },
}
local EAR: Vec3 = { 0.86, 5.535, -0.25 } -- the right one's middle

-- A spot on an ear's card, `forward` studs in front of the ear's middle.
local function onEar(sign: number, spot: Vec3, forward: number): Vec3
	local tilt = math.rad(-EAR_TILT * sign)
	local x, y = spot[1] * sign, spot[2]
	return {
		EAR[1] * sign + x * math.cos(tilt) - y * math.sin(tilt),
		EAR[2] + x * math.sin(tilt) + y * math.cos(tilt),
		EAR[3] - forward,
	}
end

for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Ear`,
		attachTo = "Head",
		size = { 0.75, 1.35, 0.18 },
		position = { EAR[1] * sign, EAR[2], EAR[3] },
		rotation = { 0, 0, -EAR_TILT * sign },
		color = DARK,
	})
	add({
		name = `{name}EarCard`,
		attachTo = "Head",
		size = { 0.6, 1.1, 0.06 },
		position = onEar(sign, { 0, -0.06, 0 }, 0.09),
		rotation = { 0, 0, -EAR_TILT * sign },
		color = CREAM,
	})
	for index, spot in STARS do
		add({
			name = `{name}EarStar{index}`,
			attachTo = "Head",
			size = { 0.15, 0.15, 0.04 },
			position = onEar(sign, spot, 0.13),
			rotation = { 0, 0, 45 },
			color = if sign < 0 or index == 1 then GOLD else NO_STAR,
		})
	end
end

-- LOVED, hidden until the sniffle: big wet eyes, a tear, and five gold stars
-- on its right ear too. ---------------------------------------------------------
add({
	name = "Loved",
	attachTo = "Head",
	hidden = true,
	size = { 1.55, 0.5, 0.05 },
	position = { 0, 4.42, -1.25 },
	color = FUR,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `Loved{name}Eye`,
		attachTo = "Loved",
		size = { 0.5, 0.46, 0.05 },
		position = { 0.45 * sign, 4.44, -1.28 },
		color = PAPER,
	})
	add({
		name = `Loved{name}Pupil`,
		attachTo = "Loved",
		size = { 0.32, 0.34, 0.04 },
		position = { 0.43 * sign, 4.42, -1.31 },
		color = INK,
	})
	add({
		name = `Loved{name}Tear`,
		attachTo = "Loved",
		size = { 0.4, 0.12, 0.06 },
		position = { 0.45 * sign, 4.24, -1.31 },
		color = WET,
	})
end
for index, spot in STARS do
	add({
		name = `LovedStar{index}`,
		attachTo = "Loved",
		size = { 0.18, 0.18, 0.04 },
		position = onEar(1, spot, 0.16),
		rotation = { 0, 0, 45 },
		color = GOLD,
	})
end

-- ARMS: bent, the pencil in its right paw, the notepad in its left. ----------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	bar(`{name}Arm`, nil, { 0.68 * sign, 3.05, -0.08 }, { 1.18 * sign, 2.02, -0.46 }, 0.36, FUR)
	bar(`{name}Forearm`, `{name}Arm`, { 1.2 * sign, 2.06, -0.42 }, { 0.88 * sign, 1.56, -1.22 }, 0.34, DARK)
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.36, 0.32, 0.38 },
		position = { 0.85 * sign, 1.5, -1.32 },
		color = DARK,
	})
end
bar("Pencil", "RightHand", { 1.02, 1.56, -1.18 }, { 0.42, 1.42, -1.66 }, 0.11, GOLD)
bar("PencilTip", "RightHand", { 0.44, 1.424, -1.65 }, { 0.315, 1.399, -1.748 }, 0.07, INK)
add({
	name = "Eraser",
	attachTo = "RightHand",
	size = { 0.13, 0.13, 0.13 },
	position = { 1.05, 1.57, -1.15 },
	color = PINK,
})

-- THE NOTEPAD, in its left paw, tilted for reading. The gag drops it on the
-- floor, where it lies flat on its face: the five stars are on its back.
local PAD: Vec3 = { -0.655, 1.703, -1.514 }
local PAD_TURN: Vec3 = { 109.7, -3.4, -9.4 }

-- A spot on the pad, from its middle, in the pad's own axes: x across it, y
-- out of its back, z along it.
local function onPad(x: number, y: number, z: number): Vec3
	local rx, ry, rz = math.rad(PAD_TURN[1]), math.rad(PAD_TURN[2]), math.rad(PAD_TURN[3])
	x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
	y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
	return { PAD[1] + x, PAD[2] + y, PAD[3] + z }
end

add({
	name = "Notepad",
	attachTo = "LeftArm",
	size = { 0.59, 0.1, 0.76 },
	position = PAD,
	rotation = PAD_TURN,
	color = PAPER,
})
add({
	name = "NotepadBinding",
	attachTo = "Notepad",
	size = { 0.61, 0.12, 0.12 },
	position = onPad(0, 0, -0.33),
	rotation = PAD_TURN,
	color = BINDING,
})
for index = 1, 5 do
	add({
		name = `NotepadStar{index}`,
		attachTo = "Notepad",
		size = { 0.08, 0.03, 0.08 },
		position = onPad(0.11 * (index - 3), 0.055, 0.05),
		rotation = PAD_TURN,
		color = GOLD,
	})
end

-- THE HANKY, hidden until the sniffle, in its left paw.
add({
	name = "Hanky",
	attachTo = "LeftArm",
	hidden = true,
	size = { 0.72, 0.5, 0.5 },
	position = { -0.75, 1.62, -1.45 },
	rotation = { 20, 25, 0 },
	color = PAPER,
})

-- LEGS AND TAIL -------------------------------------------------------------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Leg`,
		size = { 0.52, 1.0, 0.56 },
		position = { 0.42 * sign, 1.1, 0 },
		color = FUR,
	})
	add({
		name = `{name}Sock`,
		attachTo = `{name}Leg`,
		size = { 0.54, 0.55, 0.58 },
		position = { 0.42 * sign, 0.42, 0 },
		color = DARK,
	})
	add({
		name = `{name}Foot`,
		attachTo = `{name}Leg`,
		size = { 0.58, 0.2, 0.88 },
		position = { 0.42 * sign, 0.1, -0.1 },
		color = DARK,
	})
end
-- Big and bushy: back, then up on its left, with a cream tip.
bar("Tail", nil, { 0, 1.78, 0.45 }, { -0.62, 1.45, 1.55 }, 0.72, FUR)
bar("TailUp", "Tail", { -0.7, 1.3, 1.5 }, { -1.2, 2.85, 1.55 }, 0.95, FUR)
add({
	name = "TailTip",
	attachTo = "Tail",
	size = { 0.74, 0.85, 0.74 },
	position = { -1.3, 3.25, 1.5 },
	rotation = { 0, 0, 14 },
	color = CREAM,
})

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the game-ready model's bones (VOLPE-GAMEREADY.md), so the stand-in
-- moves as the model does.
local joints: { Joint } = {
	{ bone = "Hips", parent = ROOT, pivot = { 0, 1.6, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2.1, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 3.3, -0.1 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 3.8, -0.18 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 3.495, -0.985 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -0.72, 2.98, -0.14 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 0.72, 2.98, -0.14 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.42, 1.5, 0 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.42, 1.5, 0 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 1.75, 0.55 } },
}

-- Its gags' own sounds (Creator Store, Pro Sound Effects library; its two
-- hums are in `sounds` below).
local SCRIBBLE = "rbxassetid://9117277763" -- "Pencil Scribbling 3 (SFX)", 4.2 s
local SLAP = "rbxassetid://9113549210" -- "Book Impact 2 (SFX)", a book dropped on a counter, 1.7 s
local SNIFF = "rbxassetid://9119305350" -- "Sniff Breathe In 7 (SFX)", a short double sniff, 1.1 s

-- The arrival's timeline, in seconds after it starts: the pencil is on the
-- paper from 0.45 (CreaturePose's "Review"), and scribbles until it goes down.
local reviewCues: { Cue } = {
	{ at = 0.45, effect = "stars", point = "PencilTip", sound = SCRIBBLE, play = 1.4 },
}

-- The served gag's timeline, in seconds after it starts. The times are
-- CreaturePose's for "Mah" (tests/Volpe.spec.luau checks they match): the
-- shrug at 0.2, the sniffle from 0.95 to 1.25 and back from 1.85 to 2.15,
-- its arms down again at 2.5.
local mahCues: { Cue } = {
	-- The notepad slips out of its paw and lands on its face: five stars.
	{
		at = 0.5,
		drop = {
			prop = "Notepad",
			-- Flat on the floor beside its left foot (measured on the model:
			-- its lowest corner is 0.004 over the floor).
			position = { -0.988, 0.068, -1.53 },
			rotation = { -103.1, -18.1, 27.7 },
			seconds = 0.3,
		},
	},
	{ at = 0.8, sound = SLAP, play = 0.4 }, -- it lands
	-- The hanky is at its eye, and it sniffs: it loved it.
	{ at = 1.19, show = { "Loved", "Hanky" }, effect = "stars", point = "EarStars", sound = SNIFF },
	-- Nothing happened.
	{ at = 1.91, hide = { "Loved", "Hanky" } },
	{ at = 2.15, pick = { prop = "Notepad", seconds = 0.3 } },
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- It studies the lobby and writes something down.
	arrival = { action = "Review", text = "HMM...", color = CREAM, point = "AboveHead", cues = reviewCues },
	-- MAH! And the secret sniffle.
	served = {
		action = "Mah",
		text = "MAH!",
		color = "FF9A3C", -- a bright fox orange
		point = "AboveHead",
		atYou = true, -- the shrug, and the wet eyes, are for you
		cues = mahCues,
	},
}

-- What it does in its own way.
local habits: Habits? = {
	munch = { mouth = -12, head = -3 }, -- a jaw, not a beak; its nose stays up
	-- Its big tail swings out past the backrest, and its forearms rise over
	-- its legs.
	sit = {
		{ bone = "Tail", axis = { 0.052, -0.992, 0.112 }, degrees = 56 },
		{ bone = "LeftArm", axis = { 1, 0, 0 }, degrees = 32 },
		{ bone = "RightArm", axis = { 1, 0, 0 }, degrees = 32 },
	},
	-- Like a waiter: a snack on its right paw, one on the notepad, its tray.
	carry = {
		{ bone = "RightArm", axis = { 0.8391, -0.5111, 0.186 }, degrees = 46.9 },
		{ bone = "LeftArm", axis = { 0.8391, 0.5111, -0.186 }, degrees = 46.9 },
	},
}

-- THE GAME-READY MODEL v01 (D-092; docs/creatures/VOLPE-GAMEREADY.md): the
-- fox (2,647 triangles, its pencil part of its skin) and three props, all on
-- one 1024 x 1024 texture. Its Studio import on 2026-12-25 uploaded the four
-- meshes and the texture to the game's group (private), and measured these
-- boxes, the same as the FBX files': feet on y = 0, facing -Z, the Root bone
-- turned 180 degrees round Y, like every model from the same exporter, the
-- props not turned. To show the stand-in instead, set every id to 0 (all
-- five, or the sheet is refused).
local mesh: Mesh? = {
	version = "v01",
	meshId = 120499883457615,
	textureId = 95428480580655,
	size = { 3.323, 6.29, 4.413 },
	center = { -0.1892, 3.1398, 0.1628 },
	boneTurn = 180,
	-- Its belly's bottom is 0.376 under the Hips pivot (the root's centre),
	-- and it drops 0.3 into the seat (sitDrop).
	seatHeight = 0.676,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 3.633, -1.794 } }, -- its mouth
		{ name = "AboveHead", part = "Head", position = { 0, 6.785, -0.18 } },
		{ name = "ChestFx", part = "Spine", position = { 0, 2.6, -0.95 } },
		{ name = "PencilTip", part = "RightArm", position = { 0.315, 1.399, -1.748 } },
		{ name = "EarStars", part = "Head", position = { 0.996, 5.537, -0.379 } }, -- its right ear's card
		{ name = "Palm", part = "RightHand", position = { 0.85, 1.55, -1.42 } }, -- on its paw
		{ name = "LeftPalm", part = "LeftHand", position = { -0.68, 1.72, -1.5 } }, -- on the notepad
	},
	props = {
		{
			name = "Notepad",
			meshId = 109153809210516,
			size = { 0.625, 0.744, 0.431 },
			center = { -0.6548, 1.7027, -1.5135 },
			part = "LeftArm",
		},
		{
			name = "Loved", -- wet eyes, and five gold stars on its right ear
			meshId = 71099296558675,
			size = { 2.095, 2.531, 1.074 },
			center = { 0.2581, 4.7612, -0.799 },
			part = "Head",
			hidden = true,
		},
		{
			name = "Hanky",
			meshId = 100571161141627,
			size = { 0.869, 0.57, 1.106 },
			center = { -0.7468, 1.6024, -1.231 },
			part = "LeftArm",
			hidden = true,
		},
	},
}

return {
	id = "MahMahVolpe",
	displayName = "Mah Mah Volpe",
	rarity = "Epic",
	-- Root centre at 1.6 studs, the Hips pivot: 0.7 above the floor at its
	-- bottom.
	rootSize = { 1.8, 1.8, 0.9 },
	hipHeight = 0.7,
	seatHeight = 0.676,
	sitDrop = 0.3,
	parts = parts,
	joints = joints,
	labels = {} :: { Label }, -- nothing written on it
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0.113, -0.414 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 2.485, 0.02 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, 0, -0.92 } },
		{ name = "PencilTip", part = "RightHand", offset = { -0.535, -0.101, -0.428 } },
		{ name = "EarStars", part = "Head", offset = { 0.996, 1.237, -0.3 } },
		{ name = "Palm", part = "RightHand", offset = { 0, 0.05, -0.1 } },
		{ name = "LeftPalm", part = "LeftHand", offset = { 0.17, 0.22, -0.18 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name, length and description (nobody here can
		-- listen); swap any that sounds wrong. The scribble, the slap and the
		-- sniff are in the gags' cues above.
		arrival = "rbxassetid://9116453396", -- "Male Reaction 1 (SFX)", one man's breathy hum: HMM..., 1.5 s
		snap = "rbxassetid://9116453449", -- "Male Reaction 2 (SFX)", the same man, shorter, nearly a grunt: MAH!, 0.9 s
	},
	gags = gags,
	mesh = mesh,
	habits = habits,
}
