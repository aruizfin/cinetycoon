--!strict
-- FilmReels: the films that play on the screens during a show (Decision
-- D-033, PROPOSED; docs/12-PROJECTOR-AND-FILMS.md). One film for each title
-- in Config.FILM_TITLES (fictional, D-002), drawn in code from flat shapes
-- like a paper cut-out cartoon: no footage, no uploads, no real films or
-- characters.
--
-- Plain data with no Roblox types and no requires, so the unit tests load it
-- (tests/FilmReel.spec.luau checks every film). The client draws it
-- (Ui/FilmPlayer); Logic/FilmReel has the maths.
--
-- A film is a 3-2-1 leader, a title card, its scenes, then THE END
-- (FilmReel.parts). A scene is a sky (a gradient, top to bottom) and shapes
-- ("actors") drawn in list order, so a later one covers an earlier one: a
-- nacho listed before the skyline rises from behind it.
--
-- UNITS: x runs across the picture (0 = left edge, 1 = right edge) and y
-- down it (0 = top, 1 = bottom). Sizes are in picture heights (the picture
-- is about 4 heights wide). An actor's keys say where its anchor is (`kinds`:
-- the feet of a person, the middle of a moon) at moments of its scene, 0 to 1.

export type Key = { t: number, x: number, y: number, s: number?, r: number?, a: number? }

export type Actor = {
	kind: string, -- one of `kinds`
	keys: { Key }, -- at least one; between two keys the shape glides (eased unless `linear`)
	linear: boolean?,
	color: string?, -- "#RRGGBB"; nil = the kind's own
	color2: string?, -- a second colour: windows, a ring, spots, a caption's outline...
	color3: string?, -- a third: a hat, a planet's ring
	text: string?, -- caption, speech bubble or a building's sign
	face: number?, -- 1 = faces right (default), -1 = left
	hat: string?, -- person: "cap", "cowboy", "bow" or "helmet"
	helmet: boolean?, -- pelican: a space helmet
	bob: number?, -- bobs up and down this much (picture heights), twice a second: walking, floating
	spin: number?, -- turns this many degrees a second
	roll: number?, -- car: the wheels turn this many times a second on top of how far it moves
	from: number?, -- shown from this moment of the scene (nil = 0)
	to: number?, -- until this moment (nil = 1)
	w: number?, -- rect: width (picture heights)
	h: number?, -- rect: height
	count: number?, -- stars: how many
	seed: number?, -- stars, skyline: which layout
	beats: { number }?, -- moments of the kind's own action: a beak's snap, a rocket's engine stopping
}

export type Scene = {
	sky: { string }, -- 2 or 3 colours, top to bottom
	actors: { Actor },
	flashes: { number }?, -- white flashes at these moments (lightning, a splash)
	shake: { number }?, -- { from, to, amount }: the picture shakes
}

export type Film = {
	title: string, -- exactly as in Config.FILM_TITLES
	font: string, -- an Enum.Font name: the title card's and the captions' lettering
	ink: string, -- the title's colour
	paper: { string }, -- the title card's gradient, top to bottom
	tagline: string,
	scenes: { Scene },
}

-- What each kind of actor is: its size at s = 1 (picture heights), the
-- point its keys place (ax, ay: 0.5, 1 = the middle of its bottom edge) and
-- how many shapes it draws (the budget, docs/12 section 4). `full` kinds
-- fill the picture's width (a skyline, the ground): a key's y is their top
-- edge (a skyline's: the street it stands on). Only the road slides
-- sideways: its x scrolls the dashes, and can run past 1 (they repeat);
-- the other backdrops keep x at 0.
export type Kind = { w: number, h: number, ax: number, ay: number, shapes: number, full: boolean? }

local function kind(w: number, h: number, ax: number, ay: number, shapes: number, full: boolean?): Kind
	return { w = w, h = h, ax = ax, ay = ay, shapes = shapes, full = full }
end

local kinds: { [string]: Kind } = {
	-- Backdrops (full width; y = their top edge).
	stars = kind(1, 1, 0, 0, 0, true), -- `count` dots (default 12)
	skyline = kind(1, 1, 0, 0, 14, true),
	hills = kind(1, 1, 0, 0, 3, true),
	mesas = kind(1, 1, 0, 0, 3, true),
	ground = kind(1, 1, 0, 0, 4, true),
	sea = kind(1, 1, 0, 0, 4, true),
	road = kind(1, 1, 0, 0, 9, true),
	seatrow = kind(1, 1, 0, 0, 7, true),
	-- In the sky (middle anchored).
	sun = kind(0.5, 0.5, 0.5, 0.5, 2),
	moon = kind(0.34, 0.34, 0.5, 0.5, 3),
	planet = kind(1.3, 0.9, 0.5, 0.5, 5),
	comet = kind(0.9, 0.16, 0.5, 0.5, 2),
	bat = kind(0.24, 0.1, 0.5, 0.5, 3),
	burst = kind(0.5, 0.5, 0.5, 0.5, 7),
	plane = kind(0.42, 0.16, 0.5, 0.5, 4),
	rocket = kind(0.8, 0.28, 0.5, 0.5, 7),
	-- Standing on the ground (feet anchored).
	person = kind(0.2, 0.5, 0.5, 1, 4),
	pelican = kind(0.5, 0.5, 0.5, 1, 9),
	alien = kind(0.24, 0.42, 0.5, 1, 5),
	car = kind(0.62, 0.26, 0.5, 1, 8),
	police = kind(0.62, 0.26, 0.5, 1, 10),
	building = kind(0.72, 0.62, 0.5, 1, 5),
	bucket = kind(0.42, 0.55, 0.5, 1, 5),
	cactus = kind(0.3, 0.5, 0.5, 1, 5),
	flag = kind(0.3, 0.5, 0.5, 1, 3),
	jar = kind(0.26, 0.34, 0.5, 0.5, 3),
	-- Props and effects (middle anchored).
	vault = kind(0.8, 0.8, 0.5, 0.5, 4),
	nacho = kind(0.9, 0.9, 0.5, 0.5, 7),
	ghost = kind(0.3, 0.42, 0.5, 0.5, 4),
	heart = kind(0.14, 0.13, 0.5, 0.5, 3),
	kernel = kind(0.09, 0.08, 0.5, 0.5, 2),
	tumbleweed = kind(0.2, 0.2, 0.5, 0.5, 3),
	drip = kind(0.045, 0.08, 0.5, 0.5, 1),
	ticket = kind(0.13, 0.07, 0.5, 0.5, 2),
	torch = kind(1.8, 0.24, 0.5, 0.5, 1), -- a torch's light: the hand is its middle, it shines right
	rect = kind(1, 1, 0.5, 0.5, 1), -- size from the actor's w and h
	caption = kind(1.8, 0.28, 0.5, 0.5, 1), -- big comic lettering
	bubble = kind(1.5, 0.26, 0.5, 0.5, 3), -- a speech bubble
}

-- KEY HELPERS ----------------------------------------------------------------

local function k(t: number, x: number, y: number, s: number?, r: number?, a: number?): Key
	return { t = t, x = x, y = y, s = s, r = r, a = a }
end

-- One key: it stays put.
local function still(x: number, y: number, s: number?, r: number?): { Key }
	return { k(0, x, y, s, r) }
end

-- The same keys shifted by (dx, dy): a torch in a walking hand.
local function follow(keys: { Key }, dx: number, dy: number): { Key }
	local moved: { Key } = {}
	for _, key in keys do
		table.insert(moved, k(key.t, key.x + dx, key.y + dy, key.s, key.r, key.a))
	end
	return moved
end

-- A caption that pops in at `t` (a little too big, then settles).
local function pop(t: number, x: number, y: number, size: number?): { Key }
	local s = size or 1
	return { k(t, x, y, 0.5 * s), k(t + 0.05, x, y, 1.15 * s), k(t + 0.1, x, y, s) }
end

-- A firework: it bursts at `t` and fades.
local function firework(t: number, x: number, y: number): { Key }
	return { k(t, x, y, 0.2, 0, 0), k(t + 0.12, x, y, 1, 0, 0.05), k(t + 0.24, x, y + 0.04, 1.15, 0, 1) }
end

-- PEOPLE AND THINGS THAT COME BACK ------------------------------------------

local USHER = { color = "#8B1E2D", skin = "#F2C9A0" }

type UsherExtra = { face: number?, bob: number?, from: number?, to: number? }

local function usher(keys: { Key }, extra: UsherExtra?): Actor
	local more: UsherExtra = extra or {}
	return {
		kind = "person",
		hat = "cap",
		keys = keys,
		color = USHER.color,
		color2 = USHER.skin,
		color3 = USHER.color,
		face = more.face,
		bob = more.bob,
		from = more.from,
		to = more.to,
	}
end

local POPCORN_GROUND: Actor =
	{ kind = "ground", keys = still(0, 0.78), color = "#F6E7B0", color2 = "#E9CF7A" }
local CORRIDOR_SKY = { "#07040C", "#120A1C", "#1E1030" }
local DAY_SKY = { "#7EC8F2", "#BFE6FA", "#F5F9FF" }
local NIGHT_CITY_SKY = { "#050817", "#101A3D", "#23305C" }
local SPACE_SKY = { "#02040F", "#0B1440", "#1A2766" }
local NACHO = { color = "#F2B233", edge = "#D9861C" }

local function posters(): { Actor }
	return {
		{ kind = "rect", keys = still(0.18, 0.38), w = 0.5, h = 0.42, color = "#2A1838" },
		{ kind = "rect", keys = still(0.5, 0.38), w = 0.5, h = 0.42, color = "#2A1838" },
		{ kind = "rect", keys = still(0.82, 0.38), w = 0.5, h = 0.42, color = "#2A1838" },
	}
end

-- A scene's actors: the given lists, in order.
local function cast(...: { Actor }): { Actor }
	local all: { Actor } = {}
	for _, list in { ... } do
		for _, actor in list do
			table.insert(all, actor)
		end
	end
	return all
end

-- THE FILMS -------------------------------------------------------------------

local USHER_STUCK = { k(0, -0.05, 0.86), k(0.45, 0.45, 0.86), k(0.78, 0.46, 0.86), k(1, 1.15, 0.86) }
local USHER_ARRIVES = { k(0, -0.1, 0.9), k(0.65, 0.45, 0.9) }

local films: { Film } = {
	{
		title = "Popcorn Planet 3",
		font = "Michroma",
		ink = "#FFD84A",
		paper = { "#140E3A", "#3A1F6E" },
		tagline = "THE BIGGEST POP IN THE GALAXY",
		scenes = {
			{ -- A rocket crosses a starry sky past the popcorn planet.
				sky = SPACE_SKY,
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 12, seed = 3 },
					{
						kind = "planet",
						keys = { k(0, 0.84, 0.8, 1.2), k(1, 0.8, 0.78, 1.2) },
						color = "#F2C94C",
						color2 = "#FFF1C2",
						color3 = "#F7E7A6",
					},
					{ kind = "planet", keys = still(0.12, 0.25, 0.35), color = "#6FCF97" },
					{
						kind = "rocket",
						keys = {
							k(0.05, -0.12, 0.62, 1, -10),
							k(0.5, 0.48, 0.38, 1, -4),
							k(0.95, 1.12, 0.46, 1, 8),
						},
						color = "#ECEEF6",
						color2 = "#E04848",
					},
				},
			},
			{ -- It lands and the ground pops.
				sky = { "#3A1F6E", "#B0468C", "#F28A5B" },
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 6, seed = 9 },
					{ kind = "kernel", keys = still(0.13, 0.8, 4.5), color = "#FFF4D6" },
					{ kind = "kernel", keys = still(0.88, 0.8, 5), color = "#FFF4D6" },
					{
						kind = "rocket",
						keys = { k(0, 0.5, -0.3, 1, -90), k(0.45, 0.5, 0.5, 1, -90) },
						color = "#ECEEF6",
						color2 = "#E04848",
						beats = { 0.47 }, -- the engine stops once it lands
					},
					POPCORN_GROUND,
					{
						kind = "kernel",
						from = 0.5,
						to = 0.78,
						keys = { k(0.5, 0.36, 0.8), k(0.62, 0.3, 0.3), k(0.76, 0.24, 0.82) },
						spin = 300,
					},
					{
						kind = "kernel",
						from = 0.58,
						to = 0.86,
						keys = { k(0.58, 0.64, 0.8), k(0.7, 0.7, 0.28), k(0.84, 0.76, 0.82) },
						spin = -300,
					},
					{
						kind = "kernel",
						from = 0.64,
						to = 0.94,
						keys = { k(0.64, 0.42, 0.8), k(0.77, 0.4, 0.22), k(0.92, 0.36, 0.82) },
						spin = 260,
					},
					{
						kind = "kernel",
						from = 0.7,
						keys = { k(0.7, 0.58, 0.8), k(0.83, 0.6, 0.3), k(0.98, 0.62, 0.82) },
						spin = -260,
					},
					{
						kind = "caption",
						text = "POP!",
						from = 0.56,
						keys = pop(0.56, 0.74, 0.32),
						color = "#FFFFFF",
						color2 = "#E04848",
					},
				},
			},
			{ -- An alien pops up to say hello.
				sky = { "#B0468C", "#F28A5B", "#FFC36B" },
				actors = {
					{
						kind = "rocket",
						keys = still(0.2, 0.5, 1, -90),
						color = "#ECEEF6",
						color2 = "#E04848",
						beats = { 0 },
					},
					{
						kind = "alien",
						keys = { k(0.12, 0.68, 1.3), k(0.32, 0.68, 0.8) },
						color = "#7BD389",
						bob = 0.012,
					},
					POPCORN_GROUND,
					{
						kind = "person",
						hat = "helmet",
						keys = { k(0, 0.3, 0.82), k(0.15, 0.36, 0.82) },
						color = "#ECEEF6",
						color2 = "#F2C9A0",
						color3 = "#BFE3FF",
					},
					{
						kind = "bubble",
						text = "HI, EARTHLING!",
						from = 0.38,
						to = 0.9,
						keys = still(0.8, 0.28),
					},
					{
						kind = "kernel",
						from = 0.45,
						keys = { k(0.45, 0.54, 0.8), k(0.6, 0.52, 0.25), k(0.75, 0.5, 0.82) },
						spin = 300,
					},
				},
			},
		},
	},
	{
		title = "The Popcorn Heist",
		font = "Bangers",
		ink = "#FFD84A",
		paper = { "#111111", "#3A0D12" },
		tagline = "ONE BUCKET. NO BUTTER LEFT BEHIND.",
		scenes = {
			{ -- The getaway car creeps through the city at night.
				sky = NIGHT_CITY_SKY,
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 8, seed = 5 },
					{ kind = "moon", keys = still(0.88, 0.22, 1), color = "#F4F1D0" },
					{
						kind = "skyline",
						keys = still(0, 0.9),
						color = "#0B1026",
						color2 = "#FFD45A",
						seed = 2,
					},
					{
						kind = "building",
						text = "POPCORN BANK",
						keys = still(0.62, 0.88, 1.1),
						color = "#1A2246",
						color2 = "#FFD45A",
					},
					{ kind = "road", keys = still(0, 0.86), color = "#1C1C22", color2 = "#D8D8D8" },
					{
						kind = "car",
						keys = { k(0, -0.15, 0.96), k(0.45, 0.42, 0.96), k(1, 0.44, 0.96) },
						color = "#D64045",
					},
					{
						kind = "bubble",
						text = "THIS IS IT.",
						from = 0.5,
						to = 0.95,
						keys = still(0.36, 0.42),
					},
				},
			},
			{ -- The vault spins open on a golden bucket.
				sky = { "#2A2D34", "#3B3F48", "#4D525C" },
				actors = {
					{ kind = "ground", keys = still(0, 0.86), color = "#23252B" },
					{
						kind = "burst",
						from = 0.55,
						keys = {
							k(0.55, 0.5, 0.52, 0.4, 0, 0.6),
							k(0.75, 0.5, 0.52, 1.6, 0, 0.45),
							k(1, 0.5, 0.52, 1.8, 0, 0.6),
						},
						color = "#FFE58A",
					},
					{ kind = "bucket", keys = still(0.5, 0.88, 1.2), color = "#F5C542", color2 = "#FFF3C4" },
					{
						kind = "vault",
						keys = {
							k(0, 0.5, 0.5, 1, 0),
							k(0.35, 0.5, 0.5, 1, 360),
							k(0.55, 0.84, 0.5, 1, 470),
							k(1, 0.86, 0.5, 1, 480),
						},
						color = "#9AA3AF",
						color2 = "#5F6875",
					},
					{
						kind = "caption",
						text = "JACKPOT!",
						from = 0.6,
						keys = pop(0.6, 0.27, 0.3),
						color = "#FFD84A",
						color2 = "#3A0D12",
					},
				},
			},
			{ -- The chase: popcorn flies out, the police follow.
				sky = NIGHT_CITY_SKY,
				actors = {
					{
						kind = "skyline",
						keys = still(0, 0.88),
						color = "#0B1026",
						color2 = "#FFD45A",
						seed = 7,
					},
					{
						kind = "road",
						keys = { k(0, 0, 0.84), k(1, 6, 0.84) },
						linear = true,
						color = "#1C1C22",
						color2 = "#D8D8D8",
					},
					{
						kind = "kernel",
						from = 0.1,
						to = 0.35,
						keys = { k(0.1, 0.36, 0.84), k(0.35, 0.04, 0.55) },
						linear = true,
						spin = 400,
					},
					{
						kind = "kernel",
						from = 0.25,
						to = 0.5,
						keys = { k(0.25, 0.37, 0.84), k(0.5, 0.02, 0.6) },
						linear = true,
						spin = -400,
					},
					{
						kind = "kernel",
						from = 0.4,
						to = 0.65,
						keys = { k(0.4, 0.38, 0.84), k(0.65, 0.05, 0.5) },
						linear = true,
						spin = 400,
					},
					{
						kind = "car",
						keys = { k(0, 0.38, 0.96), k(0.8, 0.46, 0.96), k(1, 1.25, 0.96) },
						color = "#D64045",
						bob = 0.006,
						roll = 3,
					},
					{
						kind = "police",
						keys = {
							k(0, -0.35, 0.96),
							k(0.3, -0.35, 0.96),
							k(0.6, 0.12, 0.96),
							k(0.85, 0.2, 0.96),
							k(1, 0.75, 0.96),
						},
						bob = 0.006,
						roll = 3,
					},
					{
						kind = "bubble",
						text = "STOP THAT POPCORN!",
						from = 0.6,
						to = 0.88,
						keys = still(0.2, 0.4),
					},
				},
			},
		},
	},
	{
		title = "Night of the Sticky Floor",
		font = "Creepster",
		ink = "#9BE564",
		paper = { "#07040C", "#2A0F3D" },
		tagline = "SOME SEATS SHOULD STAY EMPTY.",
		scenes = {
			{ -- Bats over a haunted cinema; lightning.
				sky = { "#0A0612", "#2A0F3D", "#4A1B5E" },
				flashes = { 0.3, 0.34, 0.78 },
				actors = {
					{ kind = "moon", keys = still(0.18, 0.3, 1.5), color = "#E7F0B8" },
					{ kind = "hills", keys = still(0, 0.78), color = "#160A22" },
					{
						kind = "building",
						text = "CINEMA",
						keys = still(0.62, 0.9, 1.35),
						color = "#120818",
						color2 = "#C0392B",
					},
					{ kind = "ground", keys = still(0, 0.88), color = "#0D0614" },
					{ kind = "bat", keys = { k(0, 1.1, 0.25), k(1, -0.1, 0.38) }, linear = true },
					{ kind = "bat", keys = { k(0.2, 1.1, 0.42), k(1, 0.05, 0.18) }, linear = true },
					{ kind = "bat", keys = { k(0.4, 1.1, 0.12), k(1, 0.32, 0.3) }, linear = true },
				},
			},
			{ -- The usher's shoes stick to the floor.
				sky = CORRIDOR_SKY,
				shake = { 0.5, 0.58, 0.012 },
				actors = cast(posters(), {
					{ kind = "ground", keys = still(0, 0.82), color = "#5A1020" },
					{ kind = "torch", keys = follow(USHER_STUCK, 0.012, -0.22), color = "#FFF2A8" },
					usher(USHER_STUCK, { bob = 0.015 }),
					{
						kind = "caption",
						text = "SQUELCH!",
						from = 0.5,
						to = 0.8,
						keys = pop(0.5, 0.47, 0.3),
						color = "#9BE564",
						color2 = "#1B0F2A",
					},
				}),
			},
			{ -- A ghost rises: BOO! The usher runs.
				sky = CORRIDOR_SKY,
				flashes = { 0.48 },
				actors = cast(posters(), {
					{
						kind = "ghost",
						keys = {
							k(0.12, 0.66, 1.25, 1, 0, 0.9),
							k(0.45, 0.64, 0.5, 1, 0, 0.15),
							k(1, 0.68, 0.45, 1, 0, 0.15),
						},
						bob = 0.02,
						color = "#F4F4FF",
					},
					{ kind = "ground", keys = still(0, 0.82), color = "#5A1020" },
					usher(
						{ k(0, 0.32, 0.86), k(0.48, 0.32, 0.86), k(0.52, 0.32, 0.72), k(0.56, 0.32, 0.86) },
						{
							to = 0.56,
						}
					),
					usher(
						{ k(0.56, 0.32, 0.86), k(0.85, -0.15, 0.86) },
						{ face = -1, bob = 0.02, from = 0.56 }
					),
					{
						kind = "caption",
						text = "BOO!",
						from = 0.48,
						to = 0.85,
						keys = pop(0.48, 0.64, 0.22, 1.1),
						color = "#FFFFFF",
						color2 = "#2A0F3D",
					},
					{
						kind = "caption",
						text = "hehe",
						from = 0.86,
						keys = still(0.8, 0.3, 0.6),
						color = "#D9D9FF",
						color2 = "#2A0F3D",
					},
				}),
			},
		},
	},
	{
		title = "The Last Usher",
		font = "Antique",
		ink = "#3B1F0E",
		paper = { "#F6D08A", "#D9823B" },
		tagline = "ONE SEAT LEFT. ONE USHER.",
		scenes = {
			{ -- Sunset: a tumbleweed rolls past the cacti.
				sky = { "#2E1A47", "#C2456B", "#F79B4B" },
				actors = {
					{ kind = "sun", keys = still(0.68, 0.7, 1.5), color = "#FFD27A", color2 = "#FF9A4D" },
					{ kind = "mesas", keys = still(0, 0.74), color = "#5A2A2E" },
					{ kind = "ground", keys = still(0, 0.78), color = "#C98A4B", color2 = "#B5763C" },
					{ kind = "cactus", keys = still(0.14, 0.9, 1.1), color = "#2F4A2A" },
					{ kind = "cactus", keys = still(0.9, 0.92, 0.8), color = "#2F4A2A" },
					{
						kind = "tumbleweed",
						keys = { k(0, -0.08, 0.82), k(1, 1.1, 0.82) },
						linear = true,
						spin = 360,
						bob = 0.04,
						color = "#8A6A3A",
					},
				},
			},
			{ -- The usher walks in with a torch.
				sky = { "#1E1233", "#8C3A5E", "#E07A45" },
				actors = {
					{ kind = "sun", keys = still(0.7, 0.8, 1.5), color = "#FFC46B", color2 = "#FF8A4D" },
					{ kind = "mesas", keys = still(0, 0.74), color = "#4A2228" },
					{ kind = "ground", keys = still(0, 0.78), color = "#B57A42", color2 = "#9E6838" },
					{ kind = "cactus", keys = still(0.86, 0.92, 1), color = "#253D22" },
					{
						kind = "torch",
						keys = {
							k(0, -0.088, 0.68),
							k(0.65, 0.462, 0.68),
							k(0.75, 0.462, 0.68, 1, -14),
							k(0.86, 0.462, 0.68, 1, 10),
							k(1, 0.462, 0.68, 1, 0),
						},
						color = "#FFF2A8",
					},
					usher(USHER_ARRIVES, { bob = 0.012 }),
					{ kind = "bubble", text = "SHOWTIME.", from = 0.72, keys = still(0.6, 0.3) },
				},
			},
			{ -- The showdown: "TICKET, PLEASE."
				sky = { "#1E1233", "#6B2E55", "#C8613A" },
				actors = {
					{
						kind = "sun",
						keys = { k(0, 0.5, 0.84, 1.8), k(1, 0.5, 0.98, 1.8) },
						color = "#FFB35C",
						color2 = "#FF7A45",
					},
					{ kind = "mesas", keys = still(0, 0.74), color = "#3E1C24" },
					{ kind = "ground", keys = still(0, 0.78), color = "#A86E3C" },
					usher(still(0.28, 0.9)),
					{
						kind = "person",
						hat = "cowboy",
						face = -1,
						keys = still(0.72, 0.9),
						color = "#4A3423",
						color2 = "#C99A6B",
						color3 = "#2A1A0E",
					},
					{
						kind = "tumbleweed",
						from = 0.1,
						to = 0.5,
						keys = { k(0.1, 0.12, 0.84), k(0.5, 0.88, 0.84) },
						linear = true,
						spin = 360,
						bob = 0.03,
						color = "#8A6A3A",
					},
					{
						kind = "bubble",
						text = "TICKET, PLEASE.",
						from = 0.45,
						to = 0.8,
						keys = still(0.36, 0.3),
					},
					{
						kind = "ticket",
						from = 0.8,
						keys = { k(0.8, 0.68, 0.66), k(0.95, 0.34, 0.66) },
						color = "#FFF3C4",
						color2 = "#C0392B",
					},
				},
			},
		},
	},
	{
		title = "Ciak Ciak in Space",
		font = "FredokaOne",
		ink = "#FFFFFF",
		paper = { "#0B1A3A", "#1F3B73" },
		tagline = "THE BEAK. THE LEGEND. THE SNAP.",
		scenes = {
			{ -- Ciak Ciak Pellicano floats past Earth.
				sky = SPACE_SKY,
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 14, seed = 11 },
					{ kind = "planet", keys = still(0.14, 0.9, 1.4), color = "#2D6CDF", color2 = "#3FA34D" },
					{
						kind = "pelican",
						helmet = true,
						keys = { k(0, -0.02, 0.86, 1, -10), k(0.5, 0.5, 0.72, 1, 8), k(1, 1.05, 0.76, 1, -6) },
						bob = 0.02,
					},
				},
			},
			{ -- It snaps at a comet: CIAK!
				sky = SPACE_SKY,
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 12, seed = 13 },
					{ kind = "moon", keys = still(0.86, 0.26, 0.7), color = "#D9DCE6" },
					{
						kind = "comet",
						from = 0.22,
						to = 0.62,
						keys = { k(0.22, 1.2, 0.3), k(0.62, -0.3, 0.42) },
						linear = true,
						color = "#BFF3FF",
					},
					{
						kind = "pelican",
						helmet = true,
						keys = { k(0, 0.38, 0.86), k(1, 0.44, 0.82) },
						bob = 0.02,
						beats = { 0.4, 0.72 },
					},
					{
						kind = "caption",
						text = "CIAK!",
						from = 0.4,
						to = 0.6,
						keys = pop(0.4, 0.58, 0.22),
						color = "#FFFFFF",
						color2 = "#E04848",
					},
					{
						kind = "caption",
						text = "CIAK!",
						from = 0.72,
						to = 0.92,
						keys = pop(0.72, 0.22, 0.26),
						color = "#FFFFFF",
						color2 = "#E04848",
					},
				},
			},
			{ -- It lands on the moon and plants a popcorn flag.
				sky = { "#000000", "#050A1E", "#0B1440" },
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 10, seed = 17 },
					{ kind = "planet", keys = still(0.8, 0.26, 0.45), color = "#2D6CDF", color2 = "#3FA34D" },
					{
						kind = "flag",
						from = 0.45,
						keys = { k(0.45, 0.56, 1.35), k(0.62, 0.56, 0.84) },
						color = "#FFFFFF",
						color2 = "#E04848",
					},
					{ kind = "ground", keys = still(0, 0.8), color = "#9A9CA5", color2 = "#7D7F88" },
					{
						kind = "burst",
						from = 0.38,
						to = 0.6,
						keys = { k(0.38, 0.36, 0.84, 0.3, 0, 0), k(0.6, 0.36, 0.84, 1, 0, 1) },
						color = "#CFCFD6",
					},
					{
						kind = "pelican",
						helmet = true,
						keys = { k(0, 0.36, -0.15), k(0.4, 0.36, 0.84) },
						beats = { 0.86 },
					},
					{
						kind = "caption",
						text = "CIAK! CIAK!",
						from = 0.86,
						keys = pop(0.86, 0.68, 0.26),
						color = "#FFFFFF",
						color2 = "#E04848",
					},
				},
			},
		},
	},
	{
		title = "Love in Row F",
		font = "Kalam",
		ink = "#FFFFFF",
		paper = { "#5B1A3A", "#E0607E" },
		tagline = "TWO SEATS. ONE BUCKET.",
		scenes = {
			{ -- Two people meet on a pier at sunset.
				sky = { "#3B1C5A", "#E0607E", "#FFB36B" },
				actors = {
					{ kind = "sun", keys = still(0.5, 0.74, 1.4), color = "#FFE29A", color2 = "#FF9E6B" },
					{ kind = "sea", keys = still(0, 0.72), color = "#2C3E7A", color2 = "#F7C0A0" },
					{ kind = "rect", keys = still(0.5, 0.82), w = 4.2, h = 0.07, color = "#3B2416" },
					{
						kind = "person",
						hat = "bow",
						keys = { k(0, -0.06, 0.8), k(0.55, 0.45, 0.8) },
						bob = 0.012,
						color = "#C0392B",
						color2 = "#F2C9A0",
						color3 = "#FF6B9A",
					},
					{
						kind = "person",
						face = -1,
						keys = { k(0, 1.06, 0.8), k(0.55, 0.55, 0.8) },
						bob = 0.012,
						color = "#2C3E50",
						color2 = "#8D5524",
					},
					{
						kind = "heart",
						from = 0.6,
						keys = { k(0.6, 0.5, 0.52, 0.6, 0, 0), k(1, 0.47, 0.05, 1.3, -10, 0.7) },
						color = "#FF4D7A",
					},
					{
						kind = "heart",
						from = 0.7,
						keys = { k(0.7, 0.52, 0.52, 0.5, 0, 0), k(1, 0.56, 0.12, 1, 12, 0.6) },
						color = "#FF7AA0",
					},
				},
			},
			{ -- Row F: two heads lean together.
				sky = { "#08060E", "#120C1E", "#1C1230" },
				actors = {
					{ kind = "rect", keys = still(0.5, 0.2), w = 2.4, h = 0.34, color = "#CFE0FF" },
					{
						kind = "person",
						keys = still(0.16, 1.08, 1.15),
						color = "#3B4A6B",
						color2 = "#C99A6B",
					},
					{
						kind = "person",
						hat = "bow",
						keys = {
							k(0, 0.47, 1.08, 1.15),
							k(0.45, 0.47, 1.08, 1.15),
							k(0.55, 0.475, 1.08, 1.15, 9),
						},
						color = "#C0392B",
						color2 = "#F2C9A0",
						color3 = "#FF6B9A",
					},
					{
						kind = "person",
						face = -1,
						keys = {
							k(0, 0.53, 1.08, 1.15),
							k(0.45, 0.53, 1.08, 1.15),
							k(0.55, 0.525, 1.08, 1.15, -5),
						},
						color = "#2C3E50",
						color2 = "#8D5524",
					},
					{
						kind = "person",
						keys = still(0.84, 1.08, 1.15),
						color = "#5B3B6B",
						color2 = "#F2C9A0",
					},
					{ kind = "seatrow", keys = still(0, 0.78), color = "#6E1423" },
					{ kind = "bucket", keys = still(0.5, 1.02, 0.45), color = "#D64045", color2 = "#FFFFFF" },
					{
						kind = "heart",
						from = 0.58,
						keys = { k(0.58, 0.5, 0.45, 0.5, 0, 0), k(1, 0.5, 0.08, 1.2, 0, 0.6) },
						color = "#FF4D7A",
					},
				},
			},
			{ -- Fireworks over the sea.
				sky = { "#050817", "#121C44", "#24306A" },
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 6, seed = 21 },
					{
						kind = "burst",
						from = 0.06,
						to = 0.3,
						keys = firework(0.06, 0.24, 0.32),
						color = "#FF6B9A",
					},
					{
						kind = "burst",
						from = 0.24,
						to = 0.48,
						keys = firework(0.24, 0.72, 0.26),
						color = "#FFD84A",
					},
					{
						kind = "burst",
						from = 0.42,
						to = 0.66,
						keys = firework(0.42, 0.46, 0.36),
						color = "#6FE0FF",
					},
					{
						kind = "burst",
						from = 0.58,
						to = 0.82,
						keys = firework(0.58, 0.84, 0.3),
						color = "#B388FF",
					},
					{
						kind = "heart",
						from = 0.74,
						keys = {
							k(0.74, 0.5, 0.36, 0.4, 0, 0),
							k(0.86, 0.5, 0.36, 2.6, 0, 0.1),
							k(1, 0.5, 0.34, 2.8, 0, 0.5),
						},
						color = "#FF4D7A",
					},
					{ kind = "sea", keys = still(0, 0.74), color = "#0E1838", color2 = "#3A4E8C" },
					{ kind = "rect", keys = still(0.5, 0.84), w = 4.2, h = 0.07, color = "#05060A" },
					{
						kind = "person",
						hat = "bow",
						keys = still(0.485, 0.82, 0.55),
						color = "#05060A",
						color2 = "#05060A",
						color3 = "#05060A",
					},
					{
						kind = "person",
						face = -1,
						keys = still(0.515, 0.82, 0.55),
						color = "#05060A",
						color2 = "#05060A",
					},
				},
			},
		},
	},
	{
		title = "Revenge of the Nachos",
		font = "LuckiestGuy",
		ink = "#FFC93C",
		paper = { "#7A1010", "#D3401F" },
		tagline = "THIS TIME, IT'S CRUNCHY.",
		scenes = {
			{ -- A giant nacho rises over the city.
				sky = DAY_SKY,
				shake = { 0.45, 0.62, 0.012 },
				actors = {
					{ kind = "sun", keys = still(0.86, 0.22, 0.8), color = "#FFF3B0", color2 = "#FFE38A" },
					{
						kind = "nacho",
						keys = { k(0.05, 0.5, 1.4), k(0.5, 0.5, 0.52), k(1, 0.5, 0.5) },
						color = NACHO.color,
						color2 = NACHO.edge,
					},
					{
						kind = "skyline",
						keys = still(0, 0.92),
						color = "#5D7A99",
						color2 = "#DDE8F2",
						seed = 4,
					},
					{ kind = "ground", keys = still(0, 0.92), color = "#44505E" },
					{
						kind = "caption",
						text = "CRUNCH!",
						from = 0.6,
						to = 0.95,
						keys = pop(0.6, 0.2, 0.25),
						color = "#FFC93C",
						color2 = "#7A1010",
					},
				},
			},
			{ -- It stomps across, cheese dripping, people running.
				sky = { "#F28A5B", "#F7B267", "#FCE3B0" },
				shake = { 0, 1, 0.006 },
				actors = {
					{
						kind = "nacho",
						keys = { k(0, 0.82, 0.54), k(1, 0.26, 0.54) },
						linear = true,
						bob = 0.03,
						color = NACHO.color,
						color2 = NACHO.edge,
					},
					{
						kind = "skyline",
						keys = still(0, 0.92),
						color = "#4B5D78",
						color2 = "#F5E6C8",
						seed = 8,
					},
					{ kind = "ground", keys = still(0, 0.92), color = "#3A434F" },
					{
						kind = "drip",
						from = 0.2,
						to = 0.36,
						keys = { k(0.2, 0.7, 0.5), k(0.36, 0.7, 0.95) },
						color = "#FFD23F",
					},
					{
						kind = "drip",
						from = 0.45,
						to = 0.61,
						keys = { k(0.45, 0.56, 0.5), k(0.61, 0.56, 0.95) },
						color = "#FFD23F",
					},
					{
						kind = "drip",
						from = 0.7,
						to = 0.86,
						keys = { k(0.7, 0.42, 0.5), k(0.86, 0.42, 0.95) },
						color = "#FFD23F",
					},
					{
						kind = "person",
						keys = { k(0, 0.5, 0.98, 0.45), k(1, 1.15, 0.98, 0.45) },
						bob = 0.02,
						color = "#2E86DE",
						color2 = "#F2C9A0",
					},
					{
						kind = "person",
						keys = { k(0.08, 0.44, 0.98, 0.45), k(1, 1.1, 0.98, 0.45) },
						bob = 0.02,
						color = "#E67E22",
						color2 = "#8D5524",
					},
				},
			},
			{ -- Salsa from the sky: the nacho shrinks. To be continued?
				sky = DAY_SKY,
				flashes = { 0.5 },
				actors = {
					{
						kind = "nacho",
						to = 0.6,
						keys = { k(0, 0.42, 0.54), k(0.52, 0.42, 0.54), k(0.6, 0.42, 0.7, 0.5) },
						color = NACHO.color,
						color2 = NACHO.edge,
					},
					{
						kind = "skyline",
						keys = still(0, 0.92),
						color = "#5D7A99",
						color2 = "#DDE8F2",
						seed = 4,
					},
					{ kind = "ground", keys = still(0, 0.92), color = "#44505E" },
					{
						kind = "nacho",
						from = 0.6,
						keys = { k(0.6, 0.42, 0.86, 0.22), k(1, 0.08, 0.86, 0.22) },
						bob = 0.02,
						color = NACHO.color,
						color2 = NACHO.edge,
					},
					{
						kind = "plane",
						keys = { k(0.04, 1.2, 0.14), k(0.6, -0.3, 0.1) },
						linear = true,
						face = -1,
						color = "#C9D3DD",
					},
					{
						kind = "jar",
						from = 0.3,
						to = 0.52,
						keys = { k(0.3, 0.47, 0.12), k(0.5, 0.43, 0.48) },
						spin = 200,
						color = "#C0392B",
						color2 = "#2E7D32",
					},
					{
						kind = "burst",
						from = 0.5,
						to = 0.75,
						keys = {
							k(0.5, 0.43, 0.45, 0.3, 0, 0),
							k(0.62, 0.43, 0.45, 1.5, 0, 0.15),
							k(0.75, 0.43, 0.48, 1.7, 0, 1),
						},
						color = "#D62828",
					},
					{
						kind = "caption",
						text = "SPLASH!",
						from = 0.5,
						to = 0.72,
						keys = pop(0.5, 0.68, 0.28),
						color = "#FFFFFF",
						color2 = "#D62828",
					},
					{
						kind = "caption",
						text = "TO BE CONTINUED?",
						from = 0.76,
						keys = { k(0.76, 0.6, 0.3, 0.8, 0, 1), k(0.84, 0.6, 0.3, 0.8, 0, 0) },
						color = "#FFFFFF",
						color2 = "#7A1010",
					},
				},
			},
		},
	},
}

local byTitle: { [string]: Film } = {}
for _, film in films do
	byTitle[film.title] = film
end

-- Freezes a table and everything in it (the films are shared by every screen).
local function deepFreeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			deepFreeze(child)
		end
		table.freeze(value)
	end
end

local FilmReels = {
	kinds = kinds,
	films = films,
	byTitle = byTitle,
}
deepFreeze(FilmReels)

return FilmReels
