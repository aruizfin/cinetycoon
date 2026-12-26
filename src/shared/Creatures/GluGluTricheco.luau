--!strict
-- Species sheet: GLU GLU TRICHECO, the third Legendary (D-090; card in
-- docs/creatures/WAVE-4.md, game-ready model in
-- docs/creatures/TRICHECO-GAMEREADY.md). A plump walrus whose tusks are two
-- red-and-white bendy straws, each in a mega slushie on the floor in front
-- of it: blue raspberry on its left, cherry on its right. It shivers in:
-- "BRRR!" ("Brrr"). Served: GLU GLU! Both slushies up the straws in one go,
-- the cups crumple, and BRAIN FREEZE: its paddles fly to its temples under
-- a cap of ice, it shivers, then thaws, the cups full again for the next
-- customer ("BrainFreeze").
--
-- Players see its game-ready Blender model (`mesh` at the bottom): a skinned
-- body and three rigid props on one texture, the full cups, the crumpled
-- cups and the ice cap. These parts are its blocky stand-in, built from
-- Parts by Creatures/init.luau on the model's exact joints, for when Roblox
-- can't load the model. The stand-in's cups and cap have the props' names,
-- so the served gag's cues show and hide them the same way.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/Tricheco.spec.luau checks the numbers.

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
local SKIN = "C08460" -- its tan-brown hide
local FLIPPER = "9A6146" -- the flippers and tail, a shade darker
local MUZZLE = "F3D9B8" -- the cream muzzle and chin
local NOSE = "6E3B2C"
local SPOT = "7B4A33" -- the whisker spots on the muzzle
local INK = "24160F" -- eyes and brows
local WHITE = "FFFFFF"
local CHERRY = "E8344E" -- the right cup and the straws' red
local CHERRY_SLUSH = "FF9AAE"
local BLUE = "3FA9F5" -- the left cup
local BLUE_SLUSH = "9CDCFF"
local ICE = "CFF4FF" -- the ice cap
local ICE_DEEP = "8FD8FF" -- its crystals and icicles
local ICE_INK = "2B5C8A" -- the squeezed-shut eyes drawn on the cap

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

local UPRIGHT: Vec3 = { 0, 0, 90 } -- turns a Cylinder (along X) to stand up

-- BODY: a pear on its rump, the head on top. The bone parts (Hips, Spine,
-- Neck, Head) reach their hinges; the blocks welded to them round them out.
add({ name = "Hips", size = { 2.9, 2.7, 2.6 }, position = { 0, 1.35, 0.2 }, color = SKIN })
add({
	name = "Rump",
	attachTo = "Hips",
	size = { 3.3, 0.7, 2.75 },
	position = { 0, 0.75, 0.1 },
	color = SKIN,
})
add({
	name = "Belly",
	attachTo = "Hips",
	size = { 3.9, 1.5, 3.4 },
	position = { 0, 1.8, 0.25 },
	color = SKIN,
})
add({ name = "Spine", size = { 3.5, 2.1, 2.9 }, position = { 0, 3.4, 0.15 }, color = SKIN })
add({
	name = "Chest",
	attachTo = "Spine",
	size = { 4.05, 1.5, 3.3 },
	position = { 0, 3.25, 0.2 },
	color = SKIN,
})
add({ name = "Neck", size = { 2.2, 0.9, 1.85 }, position = { 0, 4.85, 0.2 }, color = SKIN })
add({ name = "Head", size = { 2.5, 1.55, 2.2 }, position = { 0, 5.725, -0.4 }, color = SKIN })
add({
	name = "Crown",
	attachTo = "Head",
	size = { 1.95, 0.45, 1.65 },
	position = { 0, 6.65, -0.4 },
	color = SKIN,
})

-- FACE ------------------------------------------------------------------------
add({
	name = "Muzzle",
	attachTo = "Head",
	size = { 2.1, 0.95, 0.7 },
	position = { 0, 5.05, -1.75 },
	color = MUZZLE,
})
add({
	name = "Nose",
	attachTo = "Head",
	size = { 0.7, 0.36, 0.22 },
	position = { 0, 5.42, -2.12 },
	color = NOSE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		size = { 0.34, 0.42, 0.08 },
		position = { 0.5 * sign, 5.98, -1.52 },
		color = INK,
	})
	add({
		name = `{name}Glint`,
		attachTo = "Head",
		size = { 0.12, 0.12, 0.03 },
		position = { 0.5 * sign - 0.07, 6.09, -1.57 },
		color = WHITE,
	})
	add({
		name = `{name}Brow`, -- the inner ends up: friendly, a little worried
		attachTo = "Head",
		size = { 0.46, 0.08, 0.05 },
		position = { 0.52 * sign, 6.32, -1.52 },
		rotation = { 0, 0, -8 * sign },
		color = NOSE,
	})
	-- White bristles hanging off the muzzle, splayed out, and dark spots.
	for index = 1, 3 do
		add({
			name = `{name}Whisker{index}`,
			attachTo = "Head",
			size = { 0.09, 0.42, 0.09 },
			position = { (0.45 + 0.19 * index) * sign, 4.44, -1.95 },
			rotation = { 0, 0, 8 * sign },
			color = WHITE,
		})
	end
	for index, spot in { { 0.55, 5.12 }, { 0.8, 5.02 }, { 0.62, 4.86 } } do
		add({
			name = `{name}Spot{index}`,
			attachTo = "Head",
			size = { 0.1, 0.1, 0.03 },
			position = { spot[1] * sign, spot[2], -2.11 },
			color = SPOT,
		})
	end
end
-- The chin is the Mouth bone: it drops to chatter and to slurp.
add({ name = "Mouth", size = { 0.95, 0.5, 0.95 }, position = { 0, 4.5, -1.3 }, color = MUZZLE })

-- THE STRAWS, its tusks: from its mouth down into the cups, bent in the
-- middle. The top halves move with the head, the bottom halves stay in the
-- cups; they overlap at the bend, so a nod or a look around leaves no gap.
for _, side in SIDES do
	local name, sign = side.name, side.sign
	local mouth: Vec3 = { 0.38 * sign, 4.62, -1.95 }
	local bend: Vec3 = { 0.95 * sign, 3.9, -2.36 }
	local cup: Vec3 = { 1.3 * sign, 2.75, -2.45 }
	-- The point `share` of the way from a to b (above 1: past b).
	local function along(a: Vec3, b: Vec3, share: number): Vec3
		return {
			a[1] + (b[1] - a[1]) * share,
			a[2] + (b[2] - a[2]) * share,
			a[3] + (b[3] - a[3]) * share,
		}
	end
	local upper, lower = along(mouth, bend, 0.5), along(cup, bend, 0.7)
	bar(`{name}StrawTop`, "Head", mouth, upper, 0.17, CHERRY)
	bar(`{name}StrawTopStripe`, "Head", upper, along(mouth, bend, 1.2), 0.17, WHITE)
	bar(`{name}StrawStripe`, ROOT, cup, lower, 0.19, WHITE)
	bar(`{name}Straw`, ROOT, lower, along(cup, bend, 1.2), 0.19, CHERRY)
end

-- ARMS AND LEGS -----------------------------------------------------------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	-- From the shoulder (the joint's pivot) forward and down to the paddle,
	-- which rests on the side of its cup.
	bar(`{name}Arm`, nil, { 1.75 * sign, 3.8, -0.38 }, { 2.07 * sign, 2.72, -1.77 }, 0.85, SKIN)
	add({
		name = `{name}Paddle`,
		attachTo = `{name}Arm`,
		size = { 0.8, 0.45, 1.0 },
		position = { 2.12 * sign, 2.54, -2.0 },
		color = FLIPPER,
	})
	add({
		name = `{name}Leg`, -- a hind flipper, flat on the floor
		size = { 1.4, 0.28, 1.1 },
		position = { 1.45 * sign, 0.14, -0.75 },
		color = FLIPPER,
	})
end
add({ name = "Tail", size = { 1.5, 0.7, 0.3 }, position = { 0, 0.8, 1.68 }, color = FLIPPER })

-- THE SLUSHIES (hiding "CupsFull" hides both): on the floor, welded to the
-- root, which the poses never move, so they stay put while it waddles (and
-- it waddles and looks around less: CreatureSpec.body `carries`). ---------
type Cup = { side: string, x: number, color: string, slush: string }
local CUPS: { Cup } = {
	{ side = "", x = 1.3, color = CHERRY, slush = CHERRY_SLUSH }, -- its right
	{ side = "Left", x = -1.3, color = BLUE, slush = BLUE_SLUSH },
}
for _, cup in CUPS do
	local name = `CupsFull{cup.side}`
	add({
		name = name,
		attachTo = if cup.side == "" then ROOT else "CupsFull",
		shape = "Cylinder",
		size = { 2.4, 1.5, 1.5 },
		position = { cup.x, 1.65, -2.45 },
		rotation = UPRIGHT,
		color = cup.color,
	})
	add({
		name = `{name}Base`,
		attachTo = name,
		shape = "Cylinder",
		size = { 0.45, 1.4, 1.4 },
		position = { cup.x, 0.225, -2.45 },
		rotation = UPRIGHT,
		color = WHITE,
	})
	add({
		name = `{name}Slush`, -- the slushie heaped over the rim
		attachTo = name,
		shape = "Ball",
		size = { 1.4, 1.4, 1.4 },
		position = { cup.x, 2.62, -2.45 },
		color = cup.slush,
	})
	add({
		name = `{name}Flake`, -- a white snowflake on the front
		attachTo = name,
		size = { 0.55, 0.55, 0.06 },
		position = { cup.x, 1.6, -3.205 },
		rotation = { 0, 0, 45 },
		color = WHITE,
	})
end

-- ITS SNACKS. Its paddles are full, so its "hands", where GuestNpcs puts what
-- a guest ordered, are two spots between the slushies that stand still like
-- them: the first item snug between the two rims, the second under it, on the
-- floor (its "Palm" point). A snack's middle hangs 0.3 under a hand with no
-- Palm and 0.45 in front of it.
type Spot = { hand: string, middle: number } -- middle: a snack's middle, over the floor
local SNACKS: { Spot } = { { hand = "RightHand", middle = 2.4 }, { hand = "LeftHand", middle = 0.55 } }
for _, spot in SNACKS do
	add({
		name = spot.hand,
		attachTo = ROOT,
		hidden = true, -- only a spot: never seen
		size = { 0.2, 0.2, 0.2 },
		position = { 0, spot.middle + 0.3, -2.2 },
		color = SKIN,
	})
end

-- THE CRUMPLED CUPS, hidden until GLU GLU!: pinched in the middle, frost on top.
for _, cup in CUPS do
	local name = `CupsEmpty{cup.side}`
	add({
		name = name,
		attachTo = if cup.side == "" then ROOT else "CupsEmpty",
		hidden = if cup.side == "" then true else nil,
		shape = "Cylinder",
		size = { 1.6, 1.5, 1.5 },
		position = { cup.x, 0.8, -2.45 },
		rotation = UPRIGHT,
		color = cup.color,
	})
	add({
		name = `{name}Waist`,
		attachTo = name,
		shape = "Cylinder",
		size = { 0.55, 1.0, 1.0 },
		position = { cup.x, 1.875, -2.45 },
		rotation = { 0, 0, 100 },
		color = cup.color,
	})
	add({
		name = `{name}Rim`,
		attachTo = name,
		shape = "Cylinder",
		size = { 0.7, 1.45, 1.45 },
		position = { cup.x, 2.5, -2.45 },
		rotation = { 0, 0, 84 },
		color = cup.color,
	})
	add({
		name = `{name}Frost`,
		attachTo = name,
		shape = "Ball",
		size = { 1.25, 1.25, 1.25 },
		position = { cup.x, 2.75, -2.45 },
		color = WHITE,
	})
end

-- THE ICE CAP, hidden until the BRAIN FREEZE: on its head, over its eyes,
-- with ice crystals on top, icicles, its eyes squeezed shut ("> <") drawn on
-- it and its teeth gritted under the muzzle. ----------------------------------
add({
	name = "Freeze",
	attachTo = "Head",
	hidden = true,
	size = { 2.75, 1.25, 2.45 },
	position = { 0, 6.31, -0.4 },
	color = ICE,
	material = "Glass",
})
for index, x in { -0.55, 0, 0.55 } do
	add({
		name = `FreezeCrystal{index}`,
		attachTo = "Freeze",
		size = { 0.3, 0.55, 0.3 },
		position = { x * 1.3, 7.15, if x == 0 then -0.85 else -0.65 },
		rotation = { 0, 45, -25 * x },
		color = ICE_DEEP,
		material = "Glass",
	})
	add({
		name = `FreezeIcicle{index}`,
		attachTo = "Freeze",
		size = { 0.14, 0.34, 0.14 },
		position = { x * 2, 5.58, -1.55 },
		color = ICE_DEEP,
		material = "Glass",
	})
end
for _, side in SIDES do
	local sign = side.sign
	for _, tilt in { 1, -1 } do
		add({
			name = `Freeze{side.name}Squint{if tilt == 1 then "Top" else "Bottom"}`,
			attachTo = "Freeze",
			size = { 0.42, 0.1, 0.05 },
			position = { 0.52 * sign, 5.98 + 0.085 * tilt, -1.64 },
			rotation = { 0, 0, 25 * tilt * sign },
			color = ICE_INK,
		})
	end
end
add({
	name = "FreezeTeeth",
	attachTo = "Freeze",
	size = { 0.62, 0.2, 0.12 },
	position = { 0, 4.5, -1.86 },
	color = WHITE,
})

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the game-ready model's 11 bones (TRICHECO-GAMEREADY.md), which its
-- skin is bound to, so the stand-in moves as the model does.
local joints: { Joint } = {
	{ bone = "Hips", parent = ROOT, pivot = { 0, 1.6, 0.3 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 3.0, 0.3 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 4.7, -0.1 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 5.4, -0.45 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 4.8, -1.6 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -1.72, 3.9, -0.25 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 1.72, 3.9, -0.25 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -1.4, 0.3, -0.5 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 1.4, 0.3, -0.5 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 0.6, 1.8 } },
}

-- The served gag's own sounds (Creator Store, Pro Sound Effects library; the
-- word's gulp and the arrival's are in `sounds` below).
local SLURP = "rbxassetid://9113861348" -- "Comic Slurp 1 (SFX)", 1.4 s
local FREEZE = "rbxassetid://9125611312" -- "Ice Freeze Large Piece Crackles Liquid Nitrogen 2 (SFX)", 6.3 s

-- The served gag's timeline, in seconds after it starts. The times are
-- CreaturePose's for "BrainFreeze" (tests/Tricheco.spec.luau checks they
-- match): the last gulp at 0.9, the paddles on its temples at 1.2, the thaw
-- at 2.2, the paddles back on the cups at 2.6.
local freezeCues: { Cue } = {
	-- Both slushies up the straws, one long comic slurp.
	{ at = 0, effect = "slurp", point = "SlushL", color = BLUE, sound = SLURP, play = 0.8 },
	{ at = 0, effect = "slurp", point = "SlushR", color = CHERRY },
	-- GLU GLU! Gone: the cups crumple.
	{ at = 0.9, hide = { "CupsFull" }, show = { "CupsEmpty" }, effect = "puff", point = "SlushL" },
	{ at = 0.9, effect = "puff", point = "SlushR" },
	-- BRAIN FREEZE: the paddles land on its temples as the ice cap freezes
	-- on, crackling until the thaw.
	{ at = 1.2, show = { "Freeze" }, effect = "snow", point = "AboveHead", sound = FREEZE, play = 0.9 },
	-- The thaw: a puff of snow, and the cap is gone.
	{ at = 2.2, hide = { "Freeze" }, effect = "puff", point = "AboveHead", color = ICE },
	-- Full again for the next customer.
	{ at = 2.6, hide = { "CupsEmpty" }, show = { "CupsFull" } },
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- It shivers, shoulders up, teeth chattering, under a flurry of snow.
	arrival = { action = "Brrr", text = "BRRR!", color = ICE_DEEP, point = "AboveHead", effect = "snow" },
	-- GLU GLU! and the BRAIN FREEZE.
	served = {
		action = "BrainFreeze",
		text = "GLU GLU!",
		color = CHERRY,
		point = "BeakTip",
		atYou = true, -- the frozen face, eyes squeezed shut, is on its front
		cues = freezeCues,
	},
}

-- THE GAME-READY MODEL v01 (D-090; docs/creatures/TRICHECO-GAMEREADY.md):
-- the walrus body (3,414 triangles, the straws part of its skin, weighted
-- from the head at the top to the root at the bottom) and three props, all
-- on one 1024 x 1024 texture. Its Studio import on 2026-12-25 uploaded the
-- four meshes and the texture to the game's group (private), and measured
-- these boxes, the same as the FBX files': feet on y = 0, facing -Z, the
-- Root bone turned 180 degrees round Y (like the Pellicano's, from the same
-- exporter), the other bones and the props not turned. To show the stand-in
-- instead, set every id to 0 (all five, or the sheet is refused).
local mesh: Mesh? = {
	meshId = 104020555044309, -- "Tricheco", the body
	textureId = 97850532180991, -- "base_color_texture", for all four meshes
	size = { 5.022, 6.88, 4.589 },
	center = { 0, 3.44, -0.2765 },
	boneTurn = 180,
	-- It sits on its rump, the model's bottom, 1.6 below the Hips pivot (the
	-- root's centre); it doesn't drop into the seat (sitDrop 0).
	seatHeight = 1.6,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 4.72, -1.708 } }, -- its mouth, between the straws
		{ name = "AboveHead", part = "Head", position = { 0, 7.78, -0.45 } }, -- 0.9 over its head
		{ name = "ChestFx", part = "Spine", position = { 0, 3.0, -1.875 } },
		{ name = "SlushL", part = ROOT, position = { -1.3, 3.3, -2.45 } }, -- blue raspberry, on its left
		{ name = "SlushR", part = ROOT, position = { 1.3, 3.3, -2.45 } }, -- cherry, on its right
		{ name = "Palm", part = "LeftHand", position = { 0, 0.03, -2.65 } }, -- its second snack stands here
	},
	props = {
		{
			name = "CupsFull",
			meshId = 128211887790976,
			size = { 4.19, 3.28, 1.55 },
			center = { 0, 1.64, -2.45 },
			part = ROOT,
		},
		{
			name = "CupsEmpty",
			meshId = 93800163449076,
			size = { 4.19, 3.28, 1.55 },
			center = { 0, 1.64, -2.45 },
			part = ROOT,
			hidden = true,
		},
		{
			name = "Freeze",
			meshId = 131997259680296,
			size = { 2.662, 2.966, 2.651 },
			center = { 0, 5.898, -0.5535 },
			part = "Head",
			hidden = true,
		},
	},
}

return {
	id = "GluGluTricheco",
	displayName = "Glu Glu Tricheco",
	rarity = "Legendary",
	-- Root centre at 1.6 studs, the Hips pivot: 0.6 above the floor at its
	-- bottom, where the rump sits. Seated, the rump sits on the cushion, 1.6
	-- below the root, its slushies in its paddles in front of it.
	rootSize = { 2, 2, 1 },
	hipHeight = 0.6,
	seatHeight = 1.6,
	sitDrop = 0,
	parts = parts,
	joints = joints,
	labels = {} :: { Label }, -- nothing written on it
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0.22, -0.408 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 2.055, -0.05 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, -0.4, -2.025 } },
		{ name = "SlushL", part = ROOT, offset = { -1.3, 1.7, -2.45 } },
		{ name = "SlushR", part = ROOT, offset = { 1.3, 1.7, -2.45 } },
		{ name = "Palm", part = "LeftHand", offset = { 0, -0.82, -0.45 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name, length and description (nobody here can
		-- listen); swap any that sounds wrong. The slurp and the freeze are
		-- in the served gag's cues above.
		arrival = "rbxassetid://9113957245", -- "Crab Claw Repetitive Clicks 3 (SFX)", fast comic snaps: its teeth chatter, 2.1 s
		snap = "rbxassetid://9114172114", -- "Drinking Cu Gulping 7 (SFX)", from a soda can: "GLU GLU", 1.1 s
	},
	gags = gags,
	mesh = mesh,
	habits = nil :: Habits?, -- it moves like every creature
}
