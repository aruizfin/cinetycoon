--!strict
-- Species sheet: HOP HOP SCOIATTOLO, the second Epic (D-096; card in
-- docs/creatures/ROSTER.md, the joke's second beat in
-- docs/creatures/FUNNIER-PASS.md, game-ready model in
-- docs/creatures/SCOIATTOLO-GAMEREADY.md). The stunt double: a flying
-- squirrel whose wings are pull-down cinema screens, a HOP! poster on both
-- sides of each, with huge night eyes, buck teeth and cheeks full of
-- popcorn. It hops in and throws both screens open: "HOP HOP!" ("Posters").
-- Served: HOP! A star jump, a stud and a half off the floor, popcorn out of
-- both cheeks and both posters in your face ("Hop").
--
-- Players see its game-ready Blender model (`mesh` at the bottom): a skinned
-- body, whose cloth pulls out flat as its arms go up, and the popcorn, on
-- one texture. These parts are its blocky stand-in, built from Parts by
-- Creatures/init.luau on the model's exact joints, for when Roblox can't
-- load the model. Its screens are stiff boards that turn with its arms, and
-- its popcorn has the prop's name, so the served gag's cues work the same
-- way.
--
-- Units: studs, rest pose, the floor at y = 0, facing -Z, right side at +X.
-- Pure data, no requires (Lune tests read it). The local types below must
-- match Logic/CreatureSpec.luau; the type checker compares them in
-- Creatures/init.luau and tests/Scoiattolo.spec.luau checks the numbers.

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
local FUR = "C06C30"
local FUR_DARK = "A05426" -- its legs, arms and the dark rings of its tail
local CREAM = "FCE4CC" -- belly, cheeks, paws, feet, the tip of its tail
local TUFT = "542418" -- the tufts on its ears, its frown
local EYE = "120A24" -- a night sky...
local EYE_GLOW = "4A3A96" -- ...violet at the bottom
local WHITE = "FCFCFC"
local TEETH = "FCFCF0"
local NOSE = "6C2430"
local MOUTH = "480C18"
local TONGUE = "F07890"
local EAR_PINK = "F4B8A0"
local SCARF = "1890D8"
local SCARF_LIGHT = "48C0FC"
local BLACK = "181818" -- the arm bands, the rollers' caps, the posters' edge
local ROLLER = "E4E4EC"
local POSTER_YELLOW = "FCD848"
local POSTER_PINK = "FF3F7F" -- also the colour of its words
local POPCORN = "FFF2D0"
local POPCORN_GOLD = "FCD884"

type Side = { name: string, sign: number } -- sign: -1 = left (-X), 1 = right (+X)
local SIDES: { Side } = { { name = "Left", sign = -1 }, { name = "Right", sign = 1 } }

local ROOT = "HumanoidRootPart"

local parts: { Part } = {}
local function add(part: Part)
	table.insert(parts, part)
end

-- A bar from `from` to `to` (model space): its local Z runs along it, turned
-- with CFrame.Angles(x, y, 0), `width` across it and `height` the other way.
local function bar(
	name: string,
	attachTo: string?,
	from: Vec3,
	to: Vec3,
	width: number,
	height: number,
	color: string
)
	local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	local ux, uy, uz = dx / length, dy / length, dz / length
	add({
		name = name,
		attachTo = attachTo,
		size = { width, height, length },
		position = { from[1] + dx / 2, from[2] + dy / 2, from[3] + dz / 2 },
		rotation = { math.deg(math.atan2(-uy, uz)), math.deg(math.asin(ux)), 0 },
		color = color,
	})
end

-- The spot `share` of the way from `a` to `b`.
local function along(a: Vec3, b: Vec3, share: number): Vec3
	return { a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share }
end

local FACING: Vec3 = { 0, 90, 0 } -- turns a Cylinder (along X) into a disc that faces front

-- BODY: a pear, with a cream belly.
add({ name = "Hips", size = { 1.34, 0.75, 1.22 }, position = { 0, 1.475, 0.04 }, color = FUR_DARK })
add({ name = "Spine", size = { 1.46, 1.3, 1.3 }, position = { 0, 2.3, 0.02 }, color = FUR_DARK })
add({
	name = "Belly",
	attachTo = "Spine",
	size = { 0.94, 1.36, 0.12 },
	position = { 0, 2.1, -0.65 },
	color = CREAM,
})

-- THE SCARF is wound round the Neck bone: one end in front, on its right,
-- the other flies behind it, as if it had just landed.
add({ name = "Neck", size = { 1.6, 0.36, 1.46 }, position = { 0, 3, -0.05 }, color = SCARF })
add({
	name = "ScarfKnot",
	attachTo = "Neck",
	size = { 0.34, 0.36, 0.22 },
	position = { 0.3, 2.95, -0.82 },
	color = SCARF_LIGHT,
})
add({
	name = "ScarfFront",
	attachTo = "Neck",
	size = { 0.3, 0.62, 0.12 },
	position = { 0.38, 2.6, -0.77 },
	color = SCARF,
})
add({
	name = "ScarfFrontStripe",
	attachTo = "Neck",
	size = { 0.32, 0.09, 0.14 },
	position = { 0.38, 2.44, -0.77 },
	color = WHITE,
})
local SCARF_FROM: Vec3, SCARF_TO: Vec3 = { 0.6, 3, 0.45 }, { 2.42, 3.55, 1.12 }
bar("ScarfEnd", "Neck", SCARF_FROM, SCARF_TO, 0.1, 0.36, SCARF)
for index, share in { 0.62, 0.8 } do
	bar(
		`ScarfEndStripe{index}`,
		"Neck",
		along(SCARF_FROM, SCARF_TO, share),
		along(SCARF_FROM, SCARF_TO, share + 0.07),
		0.12,
		0.38,
		WHITE
	)
end

-- HEAD --------------------------------------------------------------------------
add({ name = "Head", size = { 2.36, 1.7, 1.9 }, position = { 0, 4.24, -0.1 }, color = FUR })
add({
	name = "Cheeks", -- stuffed with popcorn
	attachTo = "Head",
	size = { 2.74, 0.86, 1.36 },
	position = { 0, 3.62, -0.56 },
	color = CREAM,
})
add({
	name = "Nose",
	attachTo = "Head",
	shape = "Ball",
	size = { 0.3, 0.3, 0.3 },
	position = { 0, 3.94, -1.28 },
	color = NOSE,
})
add({
	name = "MouthInside",
	attachTo = "Head",
	size = { 0.62, 0.26, 0.06 },
	position = { 0, 3.42, -1.23 },
	color = MOUTH,
})
-- The Mouth bone: its lower jaw.
add({ name = "Mouth", size = { 0.62, 0.2, 0.8 }, position = { 0, 3.22, -0.88 }, color = CREAM })
add({
	name = "Tongue", -- out on its left
	attachTo = "Mouth",
	size = { 0.2, 0.3, 0.06 },
	position = { -0.22, 3.27, -1.31 },
	color = TONGUE,
})
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Tooth`,
		attachTo = "Head",
		size = { 0.17, 0.3, 0.1 },
		position = { 0.093 * sign, 3.45, -1.28 },
		color = TEETH,
	})
	-- Huge, round and dark: it is a night animal.
	add({
		name = `{name}Eye`,
		attachTo = "Head",
		shape = "Cylinder",
		size = { 0.18, 1.12, 1.12 },
		position = { 0.57 * sign, 4.42, -1.07 },
		rotation = FACING,
		color = EYE,
	})
	add({
		name = `{name}EyeGlow`,
		attachTo = "Head",
		size = { 0.62, 0.2, 0.04 },
		position = { 0.57 * sign, 4.08, -1.155 },
		color = EYE_GLOW,
	})
	-- The light shines on both from the same side, its right.
	add({
		name = `{name}Shine`,
		attachTo = "Head",
		size = { 0.26, 0.32, 0.04 },
		position = { 0.57 * sign + 0.2, 4.62, -1.17 },
		color = WHITE,
	})
	add({
		name = `{name}ShineDot`,
		attachTo = "Head",
		size = { 0.14, 0.14, 0.04 },
		position = { 0.57 * sign - 0.22, 4.18, -1.18 },
		color = WHITE,
	})
	-- Its frown: a stunt double is never scared.
	add({
		name = `{name}Brow`,
		attachTo = "Head",
		size = { 0.66, 0.15, 0.2 },
		position = { 0.53 * sign, 5.02, -1.02 },
		rotation = { 0, 0, 13 * sign },
		color = TUFT,
	})
	-- Tall ears with a dark tuft.
	add({
		name = `{name}Ear`,
		attachTo = "Head",
		size = { 0.6, 1, 0.3 },
		position = { 0.84 * sign, 5.45, 0.06 },
		rotation = { 0, 0, -14 * sign },
		color = FUR,
	})
	add({
		name = `{name}EarInside`,
		attachTo = "Head",
		size = { 0.36, 0.7, 0.06 },
		position = { 0.835 * sign, 5.42, -0.11 },
		rotation = { 0, 0, -14 * sign },
		color = EAR_PINK,
	})
	add({
		name = `{name}Tuft`,
		attachTo = "Head",
		size = { 0.36, 0.28, 0.24 },
		position = { 0.96 * sign, 5.94, 0.08 },
		rotation = { 0, 0, -14 * sign },
		color = TUFT,
	})
	add({
		name = `{name}TuftTip`,
		attachTo = "Head",
		size = { 0.14, 0.32, 0.14 },
		position = { 1.01 * sign, 6.14, 0.1 },
		rotation = { 0, 0, -14 * sign },
		color = TUFT,
	})
end

-- THE POPCORN in its cheeks, hidden until HOP!: eight kernels flying out,
-- four on each side.
local KERNELS: { { at: Vec3, size: number } } = {
	{ at = { -1.8, 4.19, -0.86 }, size = 0.36 },
	{ at = { 1.75, 4.34, -0.81 }, size = 0.36 },
	{ at = { -1.58, 3.65, -1.13 }, size = 0.3 },
	{ at = { 1.57, 3.66, -1.15 }, size = 0.3 },
	{ at = { -2.14, 3.9, -1.07 }, size = 0.38 },
	{ at = { 2, 3.76, -1.05 }, size = 0.38 },
	{ at = { -2.1, 4.7, -0.67 }, size = 0.4 },
	{ at = { 2.16, 4.45, -0.68 }, size = 0.4 },
}
for index, kernel in KERNELS do
	add({
		name = if index == 1 then "Popcorn" else `PopcornKernel{index}`,
		attachTo = if index == 1 then "Head" else "Popcorn",
		hidden = index == 1, -- and the others with it: they are welded to it
		shape = "Ball",
		size = { kernel.size, kernel.size, kernel.size },
		position = kernel.at,
		color = if index % 3 == 0 then POPCORN_GOLD else POPCORN,
	})
end

-- ARMS, down and out, each with a screen's roller strapped along it. --------
local SHOULDER: Vec3 = { 0.62, 2.7, -0.04 } -- the right one's; the left mirrors it
local WRIST: Vec3 = { 1.66, 1.63, -0.04 }
local ROLL_TOP: Vec3, ROLL_END: Vec3 = { 1.02, 2.56, 0.03 }, { 1.87, 1.71, 0.03 }

local function mirrored(point: Vec3, sign: number): Vec3
	return { point[1] * sign, point[2], point[3] }
end

-- Its screens, pulled all the way down: a poster on both sides of each. They
-- hang square off their rollers, so they lean in while its arms are down and
-- stand nearly upright, HOP! and all, when it throws its arms out.
local SCREEN_LEAN = 45 -- degrees, at rest: the roller's own slope
local SCREEN: Vec3 = { 0.95, 1.64, 0.12 } -- the right one's middle
local POSTER_UP = -0.18 -- studs: the middle of what its arm leaves in sight

-- A spot on a screen, from its middle: `out` toward its paw, `up` along it.
local function onScreen(sign: number, out: number, up: number): Vec3
	local lean = math.rad(SCREEN_LEAN)
	return {
		(SCREEN[1] + out * math.cos(lean) + up * math.sin(lean)) * sign,
		SCREEN[2] - out * math.sin(lean) + up * math.cos(lean),
		SCREEN[3],
	}
end

for _, side in SIDES do
	local name, sign = side.name, side.sign
	local from, to = mirrored(SHOULDER, sign), mirrored(WRIST, sign)
	bar(`{name}Arm`, nil, from, to, 0.34, 0.34, FUR_DARK)
	bar(`{name}Band`, `{name}Arm`, along(from, to, 0.62), along(from, to, 0.7), 0.4, 0.4, BLACK)
	add({
		name = `{name}Hand`,
		attachTo = `{name}Arm`,
		size = { 0.38, 0.38, 0.34 },
		position = { 1.79 * sign, 1.51, -0.04 },
		color = CREAM,
	})
	local top, tail = mirrored(ROLL_TOP, sign), mirrored(ROLL_END, sign)
	bar(`{name}Roller`, `{name}Arm`, top, tail, 0.18, 0.18, ROLLER)
	bar(`{name}RollerCap`, `{name}Arm`, along(top, tail, -0.06), along(top, tail, 0.06), 0.25, 0.25, BLACK)
	bar(`{name}RollerEnd`, `{name}Arm`, along(top, tail, 0.94), along(top, tail, 1.06), 0.25, 0.25, BLACK)

	local lean: Vec3 = { 0, 0, -SCREEN_LEAN * sign }
	add({
		name = `{name}Screen`, -- its edge is a strip of film
		attachTo = `{name}Arm`,
		size = { 1.24, 1.4, 0.05 },
		position = onScreen(sign, 0, 0),
		rotation = lean,
		color = BLACK,
	})
	add({
		name = `{name}PosterTop`,
		attachTo = `{name}Arm`,
		size = { 1.1, 0.8, 0.07 },
		position = onScreen(sign, 0, POSTER_UP + 0.4),
		rotation = lean,
		color = POSTER_YELLOW,
	})
	add({
		name = `{name}PosterBottom`,
		attachTo = `{name}Arm`,
		size = { 1.1, 0.44, 0.07 },
		position = onScreen(sign, 0, POSTER_UP - 0.22),
		rotation = lean,
		color = POSTER_PINK,
	})
	add({
		name = `{name}Burst`, -- HOP! is written on it (labels, below)
		attachTo = `{name}Arm`,
		size = { 0.98, 0.66, 0.09 },
		position = onScreen(sign, 0, POSTER_UP),
		rotation = lean,
		color = WHITE,
	})
	add({
		name = `{name}PullTab`,
		attachTo = `{name}Arm`,
		size = { 0.24, 0.18, 0.09 },
		position = onScreen(sign, 0, -0.77),
		rotation = lean,
		color = BLACK,
	})
end

-- LEGS --------------------------------------------------------------------------
for _, side in SIDES do
	local name, sign = side.name, side.sign
	add({
		name = `{name}Leg`,
		size = { 0.72, 1.2, 0.76 },
		position = { 0.45 * sign, 0.86, 0.04 },
		color = FUR_DARK,
	})
	add({
		name = `{name}Foot`, -- as long and as wide on the floor as the model's sole
		attachTo = `{name}Leg`,
		size = { 0.48, 0.28, 0.79 },
		position = { 0.48 * sign, 0.14, -0.265 },
		color = CREAM,
	})
end

-- TAIL: a big brush. Back, up behind its head on its left, and over at the
-- top like a wave, with a cream inner side that shows from the front.
bar("Tail", nil, { 0, 1.6, 0.42 }, { -0.12, 1.42, 1.3 }, 0.7, 0.62, FUR_DARK)
bar("TailLow", "Tail", { -0.13, 1.46, 1.2 }, { -0.44, 2.4, 1.98 }, 1.15, 1.05, FUR_DARK)
bar("TailMiddle", "Tail", { -0.42, 2.1, 1.95 }, { -0.72, 3.6, 1.95 }, 1.42, 1.3, FUR)
bar("TailTop", "Tail", { -0.7, 3.5, 1.93 }, { -1.12, 4.75, 1.74 }, 1.25, 1.2, FUR)
bar("TailInside", "Tail", { -0.62, 2.9, 1.34 }, { -1.0, 4.62, 1.2 }, 0.8, 0.2, CREAM)
bar("TailCurl", "Tail", { -1, 4.62, 1.72 }, { -1.9, 5.28, 1.76 }, 0.95, 0.95, CREAM)
bar("TailTip", "Tail", { -1.8, 5.26, 1.77 }, { -2.36, 4.92, 1.86 }, 0.6, 0.6, CREAM)

-- JOINTS (the shared skeleton; pivots are the hinge points) ----------------
-- Exactly the game-ready model's bones (SCOIATTOLO-GAMEREADY.md), so the
-- stand-in moves as the model does.
local joints: { Joint } = {
	{ bone = "Hips", parent = ROOT, pivot = { 0, 1.4, 0 } },
	{ bone = "Spine", parent = "Hips", pivot = { 0, 2, 0 } },
	{ bone = "Neck", parent = "Spine", pivot = { 0, 3, -0.05 } },
	{ bone = "Head", parent = "Neck", pivot = { 0, 3.15, -0.1 } },
	{ bone = "Mouth", parent = "Head", pivot = { 0, 3.461, -0.56 } },
	{ bone = "LeftArm", parent = "Spine", pivot = { -0.66, 2.64, -0.04 } },
	{ bone = "RightArm", parent = "Spine", pivot = { 0.66, 2.64, -0.04 } },
	{ bone = "LeftLeg", parent = "Hips", pivot = { -0.45, 1.3, 0.05 } },
	{ bone = "RightLeg", parent = "Hips", pivot = { 0.45, 1.3, 0.05 } },
	{ bone = "Tail", parent = "Hips", pivot = { 0, 1.5, 0.55 } },
}

local labels: { Label } = {}
for _, side in SIDES do
	for _, face in { "Front", "Back" } do -- it reads the right way round on both
		table.insert(
			labels,
			{ part = `{side.name}Burst`, face = face, title = "HOP!", subtitle = "", color = BLACK }
		)
	end
end

-- Its gags' own sounds (Creator Store, Pro Sound Effects library; the two
-- that come with its words are in `sounds` below). Three of the four start
-- part-way in (START_AT in SoundBank): swap one, and take its line out.
local BOUNCE = "rbxassetid://9113863445" -- "Comic Tube Bounce 4 (SFX)": it lands, 0.4 s
local POPPING = "rbxassetid://9117845085" -- "Popping Corn 4 (SFX)", constant popping, 18 s: its busiest second, from 6.15 s

-- The arrival's timeline, in seconds after it starts (CreaturePose's
-- "Posters"): the screens snap open at 0.2 in a puff of dust each, for they
-- are old, and it lands from its two hops at 0.4 and 0.8.
local postersCues: { Cue } = {
	{ at = 0.2, effect = "puff", point = "LeftPoster" },
	{ at = 0.2, effect = "puff", point = "RightPoster" },
	{ at = 0.4, sound = BOUNCE },
	{ at = 0.8, sound = BOUNCE },
}

-- The served gag's timeline, in seconds after it starts. The times are
-- CreaturePose's for "Hop" (tests/Scoiattolo.spec.luau checks they match):
-- HOP! at 0.42, on its feet again at 1.28.
local hopCues: { Cue } = {
	-- Its cheeks pop: popcorn everywhere, out of both. (Out of its mouth, it
	-- would hide the face.)
	{
		at = 0.42,
		show = { "Popcorn" },
		effect = "popcorn",
		point = "LeftCheek",
		sound = POPPING,
		play = 1.2,
	},
	{ at = 0.42, effect = "popcorn", point = "RightCheek" },
	{ at = 0.42, effect = "puff", point = "LeftCheek" },
	{ at = 0.42, effect = "puff", point = "RightCheek" },
	{ at = 1.15, hide = { "Popcorn" } },
	{ at = 1.28, effect = "puff", point = "Floor", sound = BOUNCE }, -- it lands
}

-- Its two moments (CreatureController plays them; Logic/CreaturePose poses them).
local gags: Gags? = { -- optional in CreatureSpec.Species, so typed optional here too
	-- It hops in, twice, with both screens open.
	arrival = {
		action = "Posters",
		text = "HOP HOP!",
		color = POSTER_PINK,
		point = "AboveHead",
		cues = postersCues,
	},
	-- HOP! The star jump.
	served = {
		action = "Hop",
		text = "HOP!",
		color = POSTER_PINK,
		point = "AboveHead",
		atYou = true, -- both posters are for you
		cues = hopCues,
	},
}

-- What it does in its own way.
local habits: Habits? = {
	munch = { mouth = -10, head = -3 }, -- a jaw, not a beak
	-- Its arms a little out: its paws lie on the armrests, not in them, and
	-- HOP! stays in view during the film.
	sit = {
		{ bone = "LeftArm", axis = { 0, 0, 1 }, degrees = -15 },
		{ bone = "RightArm", axis = { 0, 0, 1 }, degrees = 15 },
	},
	-- A snack comes up in front of it, clear of its cheeks, the armrests and
	-- the next guest.
	carry = {
		{ bone = "RightArm", axis = { 0.0853, 0.9749, 0.2059 }, degrees = 46 },
		{ bone = "LeftArm", axis = { 0.0853, -0.9749, -0.2059 }, degrees = 46 },
	},
}

-- THE GAME-READY MODEL v01 (D-096; docs/creatures/SCOIATTOLO-GAMEREADY.md):
-- the squirrel (2,748 triangles) and the popcorn (240), on one 1024 x 1024
-- texture. Its Studio import on 2026-12-26 uploaded the two meshes and the
-- texture to the game's group (private), and measured these boxes, the same
-- as the FBX files': feet on y = 0, facing -Z, the Root bone turned 180
-- degrees round Y, like every model from the same exporter, the popcorn not
-- turned. To show the stand-in instead, set every id to 0 (all three, or the
-- sheet is refused).
local mesh: Mesh? = {
	version = "v01",
	meshId = 75548887839163,
	textureId = 107626245667511,
	size = { 4.857, 6.319, 4.267 },
	center = { 0.079, 3.16, 0.706 },
	boneTurn = 180,
	-- Its bottom is 0.3 under the Hips pivot (the root's centre), and it
	-- drops 0.3 into the seat (sitDrop).
	seatHeight = 0.6,
	points = {
		{ name = "BeakTip", part = "Mouth", position = { 0, 3.517, -1.277 } }, -- its mouth
		{ name = "AboveHead", part = "Head", position = { 0, 6.719, -0.1 } },
		{ name = "ChestFx", part = "Spine", position = { 0, 2.1, -0.9 } },
		{ name = "LeftCheek", part = "Head", position = { -1.363, 3.571, -1.157 } }, -- the popcorn flies out here
		{ name = "RightCheek", part = "Head", position = { 1.363, 3.571, -1.157 } }, -- and here
		{ name = "LeftPoster", part = "LeftArm", position = { -1.068, 1.579, 0.087 } }, -- the middle of each screen
		{ name = "RightPoster", part = "RightArm", position = { 1.068, 1.579, 0.087 } },
		{ name = "Floor", part = ROOT, position = { 0, 0.1, 0 } }, -- where it lands
		{ name = "Palm", part = "RightHand", position = { 1.989, 1.684, -0.04 } }, -- on its paw, once `carry` has the arm up
		{ name = "LeftPalm", part = "LeftHand", position = { -1.989, 1.684, -0.04 } },
	},
	props = {
		{
			name = "Popcorn",
			meshId = 119492265451352,
			size = { 4.745, 1.515, 0.887 },
			center = { 0.006, 4.154, -0.94 },
			part = "Head",
			hidden = true,
		},
	},
}

return {
	id = "HopHopScoiattolo",
	displayName = "Hop Hop Scoiattolo",
	rarity = "Epic",
	-- Root centre at 1.4 studs, the Hips pivot: 0.4 above the floor at its
	-- bottom.
	rootSize = { 2, 2, 1 },
	hipHeight = 0.4,
	seatHeight = 0.6,
	sitDrop = 0.3,
	parts = parts,
	joints = joints,
	labels = labels,
	points = {
		{ name = "BeakTip", part = "Mouth", offset = { 0, 0.3, -0.42 } },
		{ name = "AboveHead", part = "Head", offset = { 0, 2.479, 0 } },
		{ name = "ChestFx", part = "Spine", offset = { 0, -0.2, -0.92 } },
		{ name = "LeftCheek", part = "Head", offset = { -1.4, -0.669, -1.1 } },
		{ name = "RightCheek", part = "Head", offset = { 1.4, -0.669, -1.1 } },
		{ name = "LeftPoster", part = "LeftBurst", offset = { -0.13, 0.12, 0 } },
		{ name = "RightPoster", part = "RightBurst", offset = { 0.13, 0.12, 0 } },
		{ name = "Floor", part = ROOT, offset = { 0, -1.3, 0 } },
		{ name = "Palm", part = "RightHand", offset = { 0.199, 0.174, 0 } },
		{ name = "LeftPalm", part = "LeftHand", offset = { -0.199, 0.174, 0 } },
	},
	sounds = {
		-- Creator Store, Pro Sound Effects library (free to use in any Roblox
		-- game). Picked by name, length and description (nobody here can
		-- listen); swap any that sounds wrong. Its landings and the popcorn are
		-- in the gags' cues above.
		arrival = "rbxassetid://9125715516", -- "Ninja Robe Swish Cloth Flaps Various Versions 15 (SFX)": both screens fly open, 0.7 s, from 0.14 s
		snap = "rbxassetid://9119197896", -- "Slide Whistle 1 (SFX)", a classic cartoon riff, 1.3 s: HOP!, from 0.64 s, where it slides up
	},
	gags = gags,
	mesh = mesh,
	habits = habits,
}
