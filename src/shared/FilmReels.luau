--!strict
-- FilmReels: the films that play on the screens during a show (Decision
-- D-033; docs/12-PROJECTOR-AND-FILMS.md). One film for each title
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
	hat: string?, -- person: "cap", "cowboy", "bow", "helmet", "fedora", "knight", "crown" or "bun"
	helmet: boolean?, -- pelican: a space helmet
	bob: number?, -- bobs up and down this much (picture heights), twice a second: walking, floating
	spin: number?, -- turns this many degrees a second
	roll: number?, -- car: the wheels turn this many times a second on top of how far it moves
	from: number?, -- shown from this moment of the scene (nil = 0)
	to: number?, -- until this moment (nil = 1)
	w: number?, -- rect: width (picture heights)
	h: number?, -- rect: height
	count: number?, -- stars: how many; bucket: puffs of popcorn on top (nil = 3, 0 = all eaten)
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
	rain = kind(1, 1, 0, 0, 12, true), -- streaks falling across the picture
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
	hero = kind(0.3, 0.5, 0.5, 1, 9), -- an usher in a cape: turn it (r about 75) to fly
	coat = kind(0.3, 0.9, 0.5, 1, 11), -- a "grown-up" in a trench coat
	trex = kind(0.9, 0.8, 0.5, 1, 12),
	dragon = kind(0.9, 0.6, 0.5, 1, 10),
	volcano = kind(1, 0.6, 0.5, 1, 5), -- list the ground after it
	palm = kind(0.4, 0.6, 0.5, 1, 6),
	lamp = kind(0.5, 0.75, 0.5, 1, 5),
	tower = kind(0.45, 0.9, 0.5, 1, 7),
	banner = kind(1.2, 0.5, 0.5, 1, 5), -- START, FINISH: its text
	cup = kind(0.12, 0.2, 0.5, 1, 3),
	-- Props and effects (middle anchored).
	vault = kind(0.8, 0.8, 0.5, 0.5, 4),
	nacho = kind(0.9, 0.9, 0.5, 0.5, 7),
	ghost = kind(0.3, 0.42, 0.5, 0.5, 4),
	heart = kind(0.14, 0.13, 0.5, 0.5, 3),
	kernel = kind(0.09, 0.08, 0.5, 0.5, 2),
	tumbleweed = kind(0.2, 0.2, 0.5, 0.5, 3),
	drip = kind(0.045, 0.08, 0.5, 0.5, 1),
	ticket = kind(0.13, 0.07, 0.5, 0.5, 2),
	phone = kind(0.12, 0.2, 0.5, 0.5, 7), -- rings from beats[1] until beats[2]
	magnifier = kind(0.16, 0.16, 0.5, 0.5, 3),
	shield = kind(0.14, 0.17, 0.5, 0.5, 3),
	shark = kind(0.8, 0.4, 0.5, 0.5, 8), -- list the sea after it to show just the fin
	puddle = kind(0.5, 0.07, 0.5, 0.5, 2),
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

-- THE SECOND REEL (D-073, docs/32-MORE-FILMS.md): seven more films, so a
-- new player doesn't see every film twice by minute 20. Same budget, same
-- three scenes; a few new kinds (hero, phone, coat, trex, dragon...).

local CINEMA_DARK = { "#06040B", "#0D0916", "#161024" }
local SCREEN_GLOW: Actor = { kind = "rect", keys = still(0.5, 0.15), w = 2.6, h = 0.3, color = "#CFE0FF" }
local CINEMA_SEATS: Actor = { kind = "seatrow", keys = still(0, 0.78), color = "#5A1424" }

-- Someone in the dark watching a film: a head over the seat backs.
local function viewer(x: number, body: string, skin: string): Actor
	return { kind = "person", keys = still(x, 1.08, 1.15), color = body, color2 = skin }
end

-- Four of them; the one at 0.62 has a phone.
local function shushCrowd(): { Actor }
	return {
		viewer(0.09, "#2A2F45", "#8C6E5A"),
		viewer(0.27, "#3A2E40", "#5E4636"),
		viewer(0.45, "#2D3A3A", "#A08068"),
		viewer(0.62, "#3B3346", "#7A5A48"),
	}
end

local KID_NIGHT = { "#101A3A", "#26306A", "#4A3E7A" }
local KID_COAT = { cloth = "#B08850", skin = "#F2C9A0", hat = "#3A2E28" }

local function cinemaDoor(x: number, scale: number): { Actor }
	return {
		{
			kind = "building",
			text = "CINEMA",
			keys = still(x, 0.9, scale),
			color = "#2A1838",
			color2 = "#FFD45A",
		},
		{ kind = "ground", keys = still(0, 0.88), color = "#2B2B36", color2 = "#3A3A48" },
	}
end

local DINO_SKY = { "#F28A5B", "#F7B267", "#FCE3B0" }
local DINO_GROUND: Actor = { kind = "ground", keys = still(0, 0.82), color = "#6B8E3A", color2 = "#5A7A30" }
local DINO_SUN: Actor = { kind = "sun", keys = still(0.84, 0.3, 1.1), color = "#FFF0B0", color2 = "#FFB347" }
local REX = { skin = "#5E9E4A", belly = "#D8D49A" }

local NOIR_SKY = { "#0C0E12", "#1E222A", "#343A44" }
local BUTTER = "#F7D560"

local function detective(keys: { Key }, extra: UsherExtra?): Actor
	local more: UsherExtra = extra or {}
	return {
		kind = "person",
		hat = "fedora",
		keys = keys,
		color = "#8A7552", -- a trench coat
		color2 = "#E0B896",
		color3 = "#3A3A3A",
		face = more.face,
		bob = more.bob,
		from = more.from,
		to = more.to,
	}
end

local CASTLE_DUSK = { "#3A1452", "#B04A7A", "#F7A35C" }
local DRAGON = { scales = "#3FA34D", belly = "#F2D16B" }
local TOWER = { stone = "#B7AFA4", window = "#8FD3FF" }

local function knight(keys: { Key }, extra: UsherExtra?): Actor
	local more: UsherExtra = extra or {}
	return {
		kind = "person",
		hat = "knight",
		keys = keys,
		color = "#9AA3AF", -- armour
		color3 = "#C0C6CF", -- the helmet
		face = more.face,
		bob = more.bob,
		from = more.from,
		to = more.to,
	}
end

local BEACH_SKY = { "#5BC0F0", "#A8E0F7", "#E8F8FF" }
local BEACH_SUN: Actor = { kind = "sun", keys = still(0.86, 0.2, 0.9), color = "#FFF3B0", color2 = "#FFE38A" }
local BEACH_SEA: Actor = { kind = "sea", keys = still(0, 0.62), color = "#1F7FC4", color2 = "#BFE8FF" }
local SHARK = "#7A8CA0"

-- A kid in a popcorn-bucket boat. List the sea after it: the water hides
-- the bucket's bottom half, so it floats.
local function boat(x: number): { Actor }
	return {
		{
			kind = "person",
			hat = "cap",
			keys = still(x, 0.6, 0.65),
			bob = 0.012,
			color = "#F39C12",
			color2 = "#C99A6B",
			color3 = "#2E86DE",
		},
		{ kind = "bucket", keys = still(x, 0.76, 0.75), bob = 0.012, count = 0, color = "#D64045" },
	}
end

local RACE_SKY = { "#4FA3E0", "#9FD3F5", "#E3F4FD" }
local RACE_HILLS: Actor = { kind = "hills", keys = still(0, 0.52), color = "#7BBF6A" }

-- Granny in her tiny pink car (on `keys`): only her head shows over the
-- roof, so she is listed first and sits a little lower.
local function granny(keys: { Key }, extra: UsherExtra?): { Actor }
	local more: UsherExtra = extra or {}
	local seat: { Key } = {}
	for _, key in keys do
		local size = key.s or 1
		table.insert(seat, k(key.t, key.x - 0.0095 * size, key.y - 0.05 * size, 0.65 * size, key.r, key.a))
	end
	return {
		{
			kind = "person",
			hat = "bun",
			keys = seat,
			color = "#9B59B6",
			color2 = "#F2C9A0",
			color3 = "#D8D8E0",
			from = more.from,
			to = more.to,
		},
		{ kind = "car", keys = keys, color = "#FF8FB1", from = more.from, to = more.to },
	}
end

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
	{
		title = "Captain Shush",
		font = "Bangers",
		ink = "#FFD84A",
		paper = { "#0B1E5B", "#1E50B8" },
		tagline = "SILENCE IS HIS SUPERPOWER.",
		scenes = {
			{ -- A phone rings in the dark, and its owner answers it.
				sky = CINEMA_DARK,
				actors = cast(shushCrowd(), {
					SCREEN_GLOW,
					CINEMA_SEATS,
					{
						kind = "phone",
						from = 0.18,
						keys = {
							k(0.18, 0.672, 0.72),
							k(0.22, 0.672, 0.6),
							k(0.62, 0.672, 0.6),
							k(0.68, 0.645, 0.6),
						},
						beats = { 0.2, 0.62 },
					},
					{
						kind = "caption",
						text = "RING RING!",
						from = 0.2,
						to = 0.6,
						keys = pop(0.2, 0.8, 0.34, 0.75),
						color = "#FFFFFF",
						color2 = "#1E50B8",
					},
					{ kind = "bubble", text = "SHHH!", from = 0.38, to = 0.6, keys = still(0.33, 0.33, 0.6) },
					{
						kind = "bubble",
						text = "HELLO? I'M AT THE MOVIES!",
						from = 0.64,
						to = 0.9,
						keys = still(0.79, 0.3, 1.05),
					},
					{
						kind = "caption",
						text = "SHHHHHH!",
						from = 0.86,
						keys = pop(0.86, 0.3, 0.3, 1.05),
						color = "#FFFFFF",
						color2 = "#0B1E5B",
					},
				}),
			},
			{ -- Captain Shush flies to the rescue, overshoots and backs up.
				sky = NIGHT_CITY_SKY,
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 8, seed = 5 },
					{ kind = "moon", keys = still(0.1, 0.22, 0.8), color = "#FFF6D5" },
					{
						kind = "skyline",
						keys = still(0, 0.92),
						seed = 6,
						color = "#151B33",
						color2 = "#F7D774",
					},
					{
						kind = "building",
						text = "CINEMA",
						keys = still(0.6, 0.92, 0.85),
						color = "#2A1838",
						color2 = "#FFD45A",
					},
					{ kind = "ground", keys = still(0, 0.92), color = "#1A1A26", color2 = "#26263A" },
					{
						kind = "hero",
						keys = {
							k(0, -0.12, 0.55, 1, 75),
							k(0.34, 0.9, 0.45, 1, 75),
							k(0.42, 0.9, 0.45, 1, 75),
							k(0.72, 0.6, 0.5, 1, 75),
							k(0.8, 0.6, 0.5, 1, 75),
							k(0.94, 0.62, 1.05, 0.7, 180),
						},
					},
					{
						kind = "caption",
						text = "WHOOSH!",
						from = 0.12,
						to = 0.36,
						keys = pop(0.12, 0.32, 0.62, 0.8),
						color = "#FFD84A",
						color2 = "#0B1E5B",
					},
					{
						kind = "bubble",
						text = "OOPS. MISSED IT.",
						face = -1,
						from = 0.38,
						to = 0.52,
						keys = still(0.66, 0.12, 0.8),
					},
					{
						kind = "caption",
						text = "BEEP... BEEP... BEEP...",
						from = 0.5,
						to = 0.76,
						keys = still(0.76, 0.66, 0.55),
						color = "#FFFFFF",
						color2 = "#0B1E5B",
					},
				},
			},
			{ -- He lands in the cinema and silences the phone with one SHHH!
				sky = CINEMA_DARK,
				shake = { 0.16, 0.24, 0.012 },
				actors = cast(shushCrowd(), {
					SCREEN_GLOW,
					CINEMA_SEATS,
					{ kind = "phone", keys = still(0.672, 0.6), beats = { 0.3, 0.5 } },
					{
						kind = "hero",
						face = -1,
						keys = { k(0, 0.86, -0.3, 1.1), k(0.16, 0.86, 0.98, 1.1) },
					},
					{
						kind = "caption",
						text = "THUD!",
						from = 0.16,
						to = 0.34,
						keys = pop(0.16, 0.86, 0.3, 0.7),
						color = "#FFD84A",
						color2 = "#0B1E5B",
					},
					{
						kind = "caption",
						text = "SHHH!",
						from = 0.46,
						to = 0.58,
						keys = pop(0.46, 0.5, 0.3, 1.3),
						color = "#FFD84A",
						color2 = "#1E50B8",
					},
					{
						kind = "caption",
						text = "sorry...",
						from = 0.58,
						to = 0.78,
						keys = still(0.6, 0.46, 0.4),
						color = "#D9D9FF",
						color2 = "#0B1E5B",
					},
					{
						kind = "bubble",
						text = "ENJOY THE SHOW.",
						face = -1,
						from = 0.78,
						keys = still(0.7, 0.3, 0.9),
					},
				}),
			},
		},
	},
	{
		title = "One Adult, Please",
		font = "PermanentMarker",
		ink = "#FFFFFF",
		paper = { "#3B2A1A", "#8A5A2B" },
		tagline = "TOTALLY A GROWN-UP.",
		scenes = {
			{ -- A very tall "grown-up" in a trench coat wobbles up to the door.
				sky = KID_NIGHT,
				actors = cast(
					{
						{ kind = "stars", keys = still(0, 0), count = 6, seed = 3 },
						{ kind = "lamp", keys = still(0.12, 0.9) },
					},
					cinemaDoor(0.84, 1.1),
					{
						usher(still(0.66, 0.9), { face = -1 }),
						{
							kind = "coat",
							keys = {
								k(0, -0.1, 0.92, 1, -4),
								k(0.2, 0.08, 0.92, 1, 5),
								k(0.4, 0.26, 0.92, 1, -5),
								k(0.58, 0.44, 0.92, 1, 3),
								k(0.68, 0.44, 0.92, 1, 0),
							},
							bob = 0.015,
							color = KID_COAT.cloth,
							color2 = KID_COAT.skin,
							color3 = KID_COAT.hat,
						},
						{
							kind = "bubble",
							text = "ONE ADULT, PLEASE.",
							from = 0.62,
							keys = still(0.64, 0.12, 0.8),
						},
					}
				),
			},
			{ -- The usher isn't sure. Then the coat sneezes from the middle.
				sky = KID_NIGHT,
				shake = { 0.5, 0.56, 0.01 },
				actors = cast(
					{
						{ kind = "stars", keys = still(0, 0), count = 5, seed = 4 },
					},
					cinemaDoor(0.9, 0.9),
					{
						usher({
							k(0, 0.66, 0.98, 1.4),
							k(0.25, 0.64, 0.98, 1.4, -12),
							k(0.5, 0.64, 0.98, 1.4, -12),
							k(0.6, 0.66, 0.98, 1.4),
						}, { face = -1 }),
						{
							kind = "coat",
							keys = {
								k(0, 0.38, 1, 1.05),
								k(0.3, 0.38, 1, 1.05, 3),
								k(0.4, 0.38, 1, 1.05, -3),
								k(0.48, 0.38, 1, 1.05),
								k(0.5, 0.39, 0.97, 1.08, -5),
								k(0.56, 0.38, 1, 1.05),
							},
							color = KID_COAT.cloth,
							color2 = KID_COAT.skin,
							color3 = KID_COAT.hat,
						},
						{
							kind = "bubble",
							text = "HMMM...",
							from = 0.15,
							to = 0.45,
							keys = still(0.76, 0.18, 0.7),
						},
						{
							kind = "caption",
							text = "ACHOO!",
							from = 0.5,
							to = 0.74,
							keys = pop(0.5, 0.33, 0.62, 0.8),
							color = "#FFFFFF",
							color2 = "#8A5A2B",
						},
						{
							kind = "bubble",
							text = "...BLESS YOU?",
							from = 0.74,
							keys = still(0.78, 0.18, 0.8),
						},
					}
				),
			},
			{ -- The coat falls down: three kids. The usher sells them kids' tickets.
				sky = KID_NIGHT,
				actors = cast(
					{
						{ kind = "stars", keys = still(0, 0), count = 5, seed = 4 },
					},
					cinemaDoor(0.9, 0.9),
					{
						usher(still(0.66, 0.98, 1.4), { face = -1 }),
						{
							kind = "coat",
							to = 0.2,
							keys = {
								k(0, 0.38, 1, 1.05),
								k(0.1, 0.38, 1, 1.05, -6),
								k(0.18, 0.38, 1, 1.05, 8),
							},
							color = KID_COAT.cloth,
							color2 = KID_COAT.skin,
							color3 = KID_COAT.hat,
						},
						{
							kind = "rect",
							from = 0.2,
							keys = still(0.38, 0.97),
							w = 0.6,
							h = 0.07,
							color = KID_COAT.cloth,
						},
						{
							kind = "person",
							hat = "fedora",
							from = 0.2,
							keys = {
								k(0.2, 0.29, 0.98, 0.78),
								k(0.8, 0.29, 0.98, 0.78),
								k(0.85, 0.29, 0.9, 0.78),
								k(0.9, 0.29, 0.98, 0.78),
							},
							color = "#E74C3C",
							color2 = "#F2C9A0",
							color3 = KID_COAT.hat,
						},
						{
							kind = "person",
							hat = "cap",
							from = 0.2,
							keys = {
								k(0.2, 0.38, 0.98, 0.72),
								k(0.82, 0.38, 0.98, 0.72),
								k(0.87, 0.38, 0.9, 0.72),
								k(0.92, 0.38, 0.98, 0.72),
							},
							color = "#27AE60",
							color2 = "#8D5524",
							color3 = "#F1C40F",
						},
						{
							kind = "person",
							hat = "bow",
							from = 0.2,
							keys = {
								k(0.2, 0.47, 0.98, 0.75),
								k(0.84, 0.47, 0.98, 0.75),
								k(0.89, 0.47, 0.9, 0.75),
								k(0.94, 0.47, 0.98, 0.75),
							},
							color = "#2E86DE",
							color2 = "#C99A6B",
							color3 = "#FF6B9A",
						},
						{
							kind = "caption",
							text = "FLUMP!",
							from = 0.2,
							to = 0.42,
							keys = pop(0.2, 0.3, 0.5, 0.7),
							color = "#FFFFFF",
							color2 = "#8A5A2B",
						},
						{
							kind = "bubble",
							text = "THAT'S THREE KIDS' TICKETS.",
							from = 0.48,
							keys = still(0.8, 0.17, 1.05),
						},
						{
							kind = "caption",
							text = "YAY!",
							from = 0.8,
							keys = pop(0.8, 0.38, 0.36, 0.9),
							color = "#FFD84A",
							color2 = "#8A5A2B",
						},
					}
				),
			},
		},
	},
	{
		title = "Rex Can't Reach",
		font = "DenkOne",
		ink = "#FFF1C2",
		paper = { "#1F4D2B", "#5E9E3A" },
		tagline = "SO CLOSE. SO TINY.",
		scenes = {
			{ -- A tyrannosaur stomps in and roars. Then its tummy rumbles.
				sky = DINO_SKY,
				shake = { 0.55, 0.7, 0.012 },
				actors = {
					DINO_SUN,
					{ kind = "volcano", keys = still(0.72, 0.86, 1.2), color = "#6E4A3E" },
					{ kind = "palm", keys = still(0.1, 0.86, 1.1) },
					{ kind = "palm", keys = still(0.93, 0.88, 0.9) },
					{
						kind = "bat",
						keys = { k(0, 1.1, 0.24, 1.3), k(1, -0.1, 0.16, 1.3) },
						linear = true,
						color = "#8A4B2A",
					},
					DINO_GROUND,
					{
						kind = "trex",
						keys = { k(0, -0.2, 0.92), k(0.45, 0.36, 0.92) },
						bob = 0.012,
						beats = { 0.55, 0.62 },
						color = REX.skin,
						color2 = REX.belly,
					},
					{
						kind = "caption",
						text = "ROAR!",
						from = 0.55,
						to = 0.8,
						keys = pop(0.55, 0.7, 0.22),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
					{
						kind = "caption",
						text = "grumble...",
						from = 0.82,
						keys = still(0.42, 0.12, 0.5),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
				},
			},
			{ -- Popcorn on a rock, just out of reach of tiny arms.
				sky = DINO_SKY,
				actors = {
					DINO_SUN,
					{ kind = "palm", keys = still(0.08, 0.86, 1) },
					DINO_GROUND,
					{ kind = "rect", keys = still(0.62, 0.61), w = 0.42, h = 0.62, color = "#8A7A6A" },
					{ kind = "bucket", keys = still(0.62, 0.3, 0.45), color = "#D64045", color2 = "#FFFFFF" },
					{
						kind = "trex",
						keys = {
							k(0, 0.44, 0.92, 0.8),
							k(0.25, 0.445, 0.92, 0.8, 6),
							k(0.55, 0.45, 0.9, 0.8, 16),
							k(0.75, 0.45, 0.9, 0.8, 16),
							k(0.85, 0.44, 0.92, 0.8, 2),
						},
						beats = { 0.55 },
						color = REX.skin,
						color2 = REX.belly,
					},
					{
						kind = "bubble",
						text = "SO... CLOSE...",
						face = -1,
						from = 0.22,
						to = 0.5,
						keys = still(0.3, 0.16, 0.8),
					},
					{
						kind = "caption",
						text = "NNNGH!",
						from = 0.55,
						to = 0.8,
						keys = pop(0.55, 0.3, 0.2, 0.8),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
					{
						kind = "drip",
						from = 0.85,
						keys = { k(0.85, 0.49, 0.4, 1.2), k(1, 0.49, 0.6, 1.2) },
						color = "#8FD3FF",
					},
					{
						kind = "caption",
						text = "sniff...",
						from = 0.85,
						keys = still(0.3, 0.2, 0.5),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
				},
			},
			{ -- Ciak Ciak Pellicano drops the popcorn right in. CHOMP! BURP!
				sky = DINO_SKY,
				actors = {
					DINO_SUN,
					{ kind = "volcano", keys = still(0.82, 0.86, 1), color = "#6E4A3E" },
					{ kind = "palm", keys = still(0.08, 0.86, 1) },
					DINO_GROUND,
					{
						kind = "trex",
						keys = {
							k(0, 0.36, 0.92),
							k(0.4, 0.36, 0.92),
							k(0.48, 0.36, 0.92, 1, -8),
							k(0.6, 0.36, 0.92),
						},
						beats = { 0.42, 0.52, 0.62, 0.84 },
						color = REX.skin,
						color2 = REX.belly,
					},
					{
						kind = "pelican",
						face = -1,
						keys = {
							k(0, 1.15, 0.46, 0.7),
							k(0.32, 0.56, 0.42, 0.7),
							k(0.42, 0.56, 0.42, 0.7),
							k(0.75, -0.2, 0.34, 0.7),
						},
						bob = 0.02,
						beats = { 0.36 },
					},
					{
						kind = "bucket",
						to = 0.5,
						keys = {
							k(0, 1.1, 0.44, 0.35),
							k(0.32, 0.51, 0.4, 0.35),
							k(0.36, 0.51, 0.4, 0.35),
							k(0.46, 0.47, 0.45, 0.35, 160),
						},
						bob = 0.02,
						color = "#D64045",
						color2 = "#FFFFFF",
					},
					{
						kind = "caption",
						text = "CHOMP!",
						from = 0.5,
						to = 0.76,
						keys = pop(0.5, 0.68, 0.42, 0.9),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
					{
						kind = "caption",
						text = "BURP!",
						from = 0.84,
						keys = pop(0.84, 0.7, 0.24),
						color = "#FFF1C2",
						color2 = "#5A2A10",
					},
					{
						kind = "kernel",
						from = 0.84,
						keys = { k(0.84, 0.47, 0.32), k(1, 0.56, 0.1, 1, 200) },
					},
					{
						kind = "kernel",
						from = 0.84,
						keys = { k(0.84, 0.47, 0.32), k(1, 0.6, 0.24, 1, -160) },
					},
				},
			},
		},
	},
	{
		title = "The Butter Did It",
		font = "SpecialElite",
		ink = "#F2E6C9",
		paper = { "#101010", "#3A3A3A" },
		tagline = "EVERYONE IS A SUSPECT.",
		scenes = {
			{ -- Rain, a street lamp, a detective with an empty bucket.
				sky = NOIR_SKY,
				flashes = { 0.32 },
				actors = {
					{
						kind = "skyline",
						keys = still(0, 0.86),
						seed = 12,
						color = "#1A1D24",
						color2 = "#C9B26A",
					},
					{ kind = "ground", keys = still(0, 0.86), color = "#22252C", color2 = "#30343D" },
					{ kind = "lamp", keys = still(0.22, 0.88) },
					detective({ k(0, 1.1, 0.9), k(0.45, 0.3, 0.9) }, { face = -1, bob = 0.01 }),
					{
						kind = "bucket",
						count = 0,
						keys = { k(0, 1.07, 0.84, 0.35), k(0.45, 0.27, 0.84, 0.35) },
						bob = 0.01,
						color = "#D64045",
						color2 = "#FFFFFF",
					},
					{ kind = "rain", keys = still(0, 0) },
					{
						kind = "bubble",
						text = "SOMEONE ATE MY POPCORN.",
						from = 0.6,
						keys = still(0.5, 0.2, 1.05),
					},
				},
			},
			{ -- The line-up: an alien, a cowboy, a ghost, a pelican.
				sky = { "#1A1A1A", "#2A2A2A", "#3A3A3A" },
				actors = {
					{ kind = "rect", keys = still(0.5, 0.36), w = 4.2, h = 0.012, color = "#5A5A5A" },
					{ kind = "rect", keys = still(0.5, 0.52), w = 4.2, h = 0.012, color = "#5A5A5A" },
					{ kind = "rect", keys = still(0.5, 0.68), w = 4.2, h = 0.012, color = "#5A5A5A" },
					{ kind = "rect", keys = still(0.5, 0.95), w = 4.2, h = 0.12, color = "#141414" },
					{
						kind = "caption",
						text = "SUSPECTS",
						keys = still(0.13, 0.12, 0.5),
						color = "#F2E6C9",
						color2 = "#000000",
					},
					{ kind = "alien", keys = still(0.2, 0.9, 1.05), color = "#7BD389", color2 = "#2A2A2A" },
					{
						kind = "person",
						hat = "cowboy",
						keys = still(0.38, 0.9, 1.1),
						color = "#4A3423",
						color2 = "#C99A6B",
						color3 = "#2A1A0E",
					},
					{ kind = "ghost", keys = still(0.56, 0.66, 1.1) },
					{ kind = "pelican", face = -1, keys = still(0.76, 0.9, 0.95), beats = { 0.8 } },
					detective(
						{ k(0, -0.08, 0.99, 1.3), k(0.32, 0.3, 0.99, 1.3), k(0.68, 0.62, 0.99, 1.3) },
						{ bob = 0.01 }
					),
					{
						kind = "magnifier",
						keys = { k(0, -0.05, 0.62, 1.3), k(0.32, 0.33, 0.62, 1.3), k(0.68, 0.65, 0.62, 1.3) },
						bob = 0.01,
					},
					{
						kind = "bubble",
						text = "WHO DID IT?!",
						from = 0.4,
						to = 0.7,
						keys = { k(0.4, 0.49, 0.26, 0.8), k(0.68, 0.74, 0.26, 0.8) },
					},
					{
						kind = "caption",
						text = "CIAK!",
						from = 0.8,
						keys = pop(0.8, 0.86, 0.3, 0.8),
						color = "#FFFFFF",
						color2 = "#E04848",
					},
				},
			},
			{ -- Butter all over his own coat. Case closed.
				sky = NOIR_SKY,
				actors = {
					{ kind = "rect", keys = still(0.8, 0.36), w = 0.9, h = 0.56, color = "#1E2A3A" },
					{ kind = "lamp", keys = still(0.62, 0.86, 1.05) },
					{ kind = "rect", keys = still(0.5, 0.94), w = 4.2, h = 0.16, color = "#3A2A1E" },
					detective(still(0.36, 1, 1.45)),
					{ kind = "drip", keys = still(0.348, 0.72, 1.1), color = BUTTER },
					{ kind = "drip", keys = still(0.37, 0.8, 1.3), color = BUTTER },
					{ kind = "drip", keys = still(0.352, 0.88, 1.2), color = BUTTER },
					{ kind = "kernel", keys = still(0.372, 0.66, 0.9, 30) },
					{ kind = "kernel", keys = still(0.346, 0.84, 0.8, -20) },
					{
						kind = "bucket",
						count = 0,
						keys = still(0.16, 0.9, 0.5),
						color = "#D64045",
						color2 = "#FFFFFF",
					},
					{
						kind = "magnifier",
						from = 0.12,
						keys = { k(0.12, 0.56, 0.5, 1.5), k(0.28, 0.39, 0.76, 1.5) },
					},
					{
						kind = "caption",
						text = "...BUTTER?",
						from = 0.3,
						to = 0.56,
						keys = pop(0.3, 0.62, 0.3, 0.8),
						color = BUTTER,
						color2 = "#000000",
					},
					{
						kind = "bubble",
						text = "IT WAS ME.",
						from = 0.58,
						to = 0.84,
						keys = still(0.52, 0.2, 0.85),
					},
					{
						kind = "caption",
						text = "CASE CLOSED.",
						from = 0.86,
						keys = still(0.62, 0.3, 0.85),
						color = "#F2E6C9",
						color2 = "#000000",
					},
				},
			},
		},
	},
	{
		title = "Rescue Me Later",
		font = "Fondamento",
		ink = "#FFE9B0",
		paper = { "#3A1452", "#8C3A8F" },
		tagline = "SHE'S AT THE GOOD PART.",
		scenes = {
			{ -- A knight charges the dragon at the tower. FWOOSH.
				sky = CASTLE_DUSK,
				actors = {
					{ kind = "sun", keys = still(0.14, 0.64, 1.2), color = "#FFD27A", color2 = "#FF9A4D" },
					{ kind = "hills", keys = still(0, 0.7), color = "#4A2A5A" },
					{ kind = "tower", keys = still(0.86, 0.88), color = TOWER.stone, color2 = TOWER.window },
					{ kind = "ground", keys = still(0, 0.86), color = "#3E5A3A", color2 = "#35503A" },
					{
						kind = "dragon",
						face = -1,
						keys = still(0.62, 0.9, 0.9),
						color = DRAGON.scales,
						color2 = DRAGON.belly,
					},
					knight({ k(0, -0.1, 0.9), k(0.38, 0.34, 0.9) }, { bob = 0.015, to = 0.6 }),
					{ -- after the fire: sooty from helmet to toe
						kind = "person",
						hat = "knight",
						from = 0.6,
						keys = still(0.34, 0.9),
						bob = 0.015,
						color = "#3A3A3A",
						color3 = "#2A2A2A",
					},
					{
						kind = "shield",
						keys = { k(0, -0.085, 0.75), k(0.38, 0.355, 0.75) },
						bob = 0.015,
						color = "#3465C4",
					},
					{
						kind = "torch",
						face = -1,
						from = 0.42,
						to = 0.62,
						keys = { k(0.42, 0.53, 0.45, 0.3), k(0.46, 0.53, 0.45, 0.85) },
						color = "#FF7A1A",
					},
					{
						kind = "caption",
						text = "FWOOSH!",
						from = 0.42,
						to = 0.66,
						keys = pop(0.42, 0.5, 0.18, 0.9),
						color = "#FFE9B0",
						color2 = "#8C2A10",
					},
					{
						kind = "burst",
						from = 0.62,
						to = 0.9,
						keys = {
							k(0.62, 0.34, 0.5, 0.2, 0, 0),
							k(0.75, 0.34, 0.46, 0.5, 0, 0.3),
							k(0.9, 0.34, 0.4, 0.6, 0, 1),
						},
						color = "#5A5A5A",
					},
					{
						kind = "bubble",
						text = "...OUCH.",
						face = -1,
						from = 0.7,
						keys = still(0.24, 0.24, 0.7),
					},
				},
			},
			{ -- He climbs the ivy to the window. The dragon circles, curious.
				sky = { "#2A0F40", "#7A3A7A", "#D9825A" },
				actors = {
					{ kind = "stars", keys = still(0, 0), count = 6, seed = 8 },
					{ kind = "hills", keys = still(0, 0.74), color = "#3A1E4A" },
					{
						kind = "dragon",
						face = -1,
						keys = { k(0, 1.2, 0.32, 0.45), k(0.5, -0.15, 0.24, 0.45) },
						linear = true,
						bob = 0.02,
						color = DRAGON.scales,
						color2 = DRAGON.belly,
					},
					{
						kind = "tower",
						keys = still(0.55, 1, 1.2),
						color = TOWER.stone,
						color2 = TOWER.window,
					},
					{
						kind = "rect",
						keys = {
							k(0, 0.55, 0.287, 1, 0, 0.9),
							k(0.5, 0.55, 0.287, 1, 0, 0.4),
							k(1, 0.55, 0.287, 1, 0, 0.9),
						},
						w = 0.13,
						h = 0.16,
						color = "#FFFFFF",
					},
					knight({ k(0, 0.6, 1.3, 0.8), k(0.7, 0.6, 0.62, 0.8) }, { bob = 0.02 }),
					{
						kind = "caption",
						text = "HUFF... PUFF...",
						from = 0.3,
						to = 0.62,
						keys = still(0.82, 0.55, 0.6),
						color = "#FFE9B0",
						color2 = "#3A1452",
					},
					{
						kind = "bubble",
						text = "I'M HERE TO RESCUE YOU!",
						from = 0.72,
						keys = still(0.8, 0.2),
					},
				},
			},
			{ -- Inside: she is watching a film. Not now!
				sky = { "#1A0E24", "#2A1638", "#3A1E4A" },
				actors = {
					{
						kind = "rect",
						keys = {
							k(0, 0.86, 0.42, 1, 0, 0),
							k(0.5, 0.86, 0.42, 1, 0, 0.2),
							k(1, 0.86, 0.42, 1, 0, 0),
						},
						w = 0.9,
						h = 0.56,
						color = "#8FD3FF",
					},
					{
						kind = "dragon",
						from = 0.62,
						keys = { k(0.62, -0.25, 0.8, 0.8), k(0.76, 0.02, 0.8, 0.8) },
						color = DRAGON.scales,
						color2 = DRAGON.belly,
					},
					{ kind = "rect", keys = still(0.5, 0.7), w = 1.3, h = 0.2, color = "#8C3A6A" },
					knight({ k(0, -0.1, 0.92), k(0.14, 0.24, 0.92), k(0.58, 0.24, 0.92), k(0.7, 0.4, 0.86) }),
					{
						kind = "shield",
						to = 0.6,
						keys = { k(0, -0.085, 0.77), k(0.14, 0.255, 0.77), k(0.58, 0.255, 0.77) },
						color = "#3465C4",
					},
					{
						kind = "person",
						hat = "crown",
						keys = still(0.5, 0.86),
						color = "#C0396B",
						color2 = "#F2C9A0",
						color3 = "#6B3A1E",
					},
					{ kind = "rect", keys = still(0.5, 0.82), w = 1.2, h = 0.2, color = "#7A2E5A" },
					{
						kind = "bucket",
						keys = still(0.55, 0.84, 0.35),
						color = "#D64045",
						color2 = "#FFFFFF",
					},
					{
						kind = "caption",
						text = "TA-DA!",
						from = 0.14,
						to = 0.36,
						keys = pop(0.14, 0.22, 0.3, 0.8),
						color = "#FFE9B0",
						color2 = "#3A1452",
					},
					{
						kind = "bubble",
						text = "NOT NOW! IT'S THE BEST PART!",
						from = 0.38,
						to = 0.64,
						keys = still(0.64, 0.2, 1.1),
					},
					{
						kind = "heart",
						from = 0.8,
						keys = { k(0.8, 0.45, 0.5, 0.5, 0, 0), k(1, 0.43, 0.14, 1.2, -10, 0.6) },
						color = "#FF4D7A",
					},
					{
						kind = "heart",
						from = 0.86,
						keys = { k(0.86, 0.12, 0.5, 0.5, 0, 0), k(1, 0.15, 0.2, 1, 12, 0.6) },
						color = "#FF7AA0",
					},
				},
			},
		},
	},
	{
		title = "Don't Feed the Shark",
		font = "LuckiestGuy",
		ink = "#FFFFFF",
		paper = { "#0F6FA8", "#38B6D8" },
		tagline = "HE JUST WANTS A NIBBLE.",
		scenes = {
			{ -- A lazy day afloat in a popcorn bucket. Then: a fin.
				sky = BEACH_SKY,
				actors = cast(
					{
						BEACH_SUN,
						{
							kind = "bat",
							keys = { k(0, -0.1, 0.2, 1.2), k(1, 1.1, 0.14, 1.2) },
							linear = true,
							color = "#FFFFFF",
						},
						{
							kind = "shark",
							from = 0.78,
							keys = {
								k(0.78, 1.05, 0.69, 0.6),
								k(0.86, 0.86, 0.66, 0.6),
								k(1, 0.8, 0.66, 0.6),
							},
							color = SHARK,
						},
						{
							kind = "kernel",
							from = 0.58,
							to = 0.74,
							keys = {
								k(0.58, 0.56, 0.46),
								k(0.66, 0.66, 0.4, 1, 120),
								k(0.74, 0.74, 0.62, 1, 240),
							},
						},
					},
					boat(0.5),
					{
						BEACH_SEA,
						{ kind = "rect", keys = still(0.06, 0.82), w = 1, h = 0.4, color = "#F2D98C" },
						{ kind = "palm", keys = still(0.06, 0.76, 0.9) },
						{
							kind = "bubble",
							text = "AHH... PEACE AND QUIET.",
							from = 0.22,
							to = 0.56,
							keys = still(0.72, 0.2),
						},
						{
							kind = "caption",
							text = "DUN DUN...",
							from = 0.84,
							keys = still(0.8, 0.3, 0.6),
							color = "#FFFFFF",
							color2 = "#0F3F6A",
						},
					}
				),
			},
			{ -- The fin circles closer. BONK.
				sky = BEACH_SKY,
				shake = { 0.8, 0.88, 0.012 },
				actors = cast(
					{
						BEACH_SUN,
						{
							kind = "bat",
							keys = { k(0, 1.1, 0.16, 1.2), k(1, -0.1, 0.24, 1.2) },
							linear = true,
							color = "#FFFFFF",
						},
						{
							kind = "shark",
							keys = {
								k(0, 1.15, 0.66, 0.7),
								k(0.35, 0.15, 0.66, 0.7),
								k(0.45, 0.2, 0.66, 0.7),
								k(0.78, 0.44, 0.66, 0.7),
								k(0.82, 0.42, 0.66, 0.7),
							},
							color = SHARK,
						},
					},
					boat(0.5),
					{
						BEACH_SEA,
						{
							kind = "caption",
							text = "DUN DUN... DUN DUN...",
							from = 0.1,
							to = 0.48,
							keys = still(0.5, 0.14, 0.6),
							color = "#FFFFFF",
							color2 = "#0F3F6A",
						},
						{
							kind = "bubble",
							text = "UH-OH.",
							from = 0.52,
							to = 0.78,
							keys = still(0.64, 0.2, 0.6),
						},
						{
							kind = "caption",
							text = "BONK!",
							from = 0.8,
							keys = pop(0.8, 0.42, 0.3, 0.8),
							color = "#FFFFFF",
							color2 = "#0F3F6A",
						},
					}
				),
			},
			{ -- He leaps out wearing a bib. He only wanted popcorn.
				sky = BEACH_SKY,
				actors = cast(
					{
						BEACH_SUN,
						{
							kind = "shark",
							face = -1,
							keys = {
								k(0, 0.72, 0.9, 1.1, 12),
								k(0.2, 0.72, 0.36, 1.1, 4),
								k(0.32, 0.72, 0.38, 1.1),
							},
							bob = 0.015,
							color = SHARK,
							color3 = "#D64045",
						},
					},
					boat(0.36),
					{
						BEACH_SEA,
						{
							kind = "caption",
							text = "SPLASH!",
							from = 0.2,
							to = 0.42,
							keys = pop(0.2, 0.84, 0.8, 0.7),
							color = "#FFFFFF",
							color2 = "#0F3F6A",
						},
						{
							kind = "bubble",
							text = "CAN I HAVE SOME?",
							face = -1,
							from = 0.46,
							to = 0.74,
							keys = still(0.5, 0.16, 0.85),
						},
						{
							kind = "kernel",
							from = 0.72,
							keys = {
								k(0.72, 0.38, 0.5),
								k(0.79, 0.5, 0.34, 1, 160),
								k(0.86, 0.64, 0.48, 1, 300),
							},
						},
						{
							kind = "kernel",
							from = 0.76,
							keys = {
								k(0.76, 0.38, 0.5),
								k(0.83, 0.52, 0.32, 1, -160),
								k(0.9, 0.64, 0.48, 1, -300),
							},
						},
						{
							kind = "heart",
							from = 0.8,
							keys = { k(0.8, 0.6, 0.3, 0.5, 0, 0), k(1, 0.58, 0.06, 1.2, -10, 0.6) },
							color = "#FF4D7A",
						},
						{
							kind = "heart",
							from = 0.86,
							keys = { k(0.86, 0.4, 0.4, 0.5, 0, 0), k(1, 0.42, 0.14, 1, 12, 0.6) },
							color = "#FF7AA0",
						},
						{
							kind = "caption",
							text = "YUM!",
							from = 0.86,
							keys = pop(0.86, 0.86, 0.24, 0.8),
							color = "#FFFFFF",
							color2 = "#0F3F6A",
						},
					}
				),
			},
		},
	},
	{
		title = "Granny's Grand Prix",
		font = "Arcade",
		ink = "#FFD84A",
		paper = { "#1A1A1A", "#C0392B" },
		tagline = "NEVER UNDERESTIMATE GRANNY.",
		scenes = {
			{ -- Ready, steady, GO! Two race cars zoom off. Granny putters.
				sky = RACE_SKY,
				actors = cast(
					{
						RACE_HILLS,
						{ kind = "road", keys = still(0, 0.74) },
						{ kind = "banner", text = "START", keys = still(0.3, 0.98) },
						{
							kind = "car",
							keys = { k(0, 0.28, 0.86), k(0.42, 0.28, 0.86), k(0.62, 1.4, 0.86) },
							color = "#D63031",
						},
					},
					granny({ k(0, 0.08, 0.93, 0.85), k(0.45, 0.08, 0.93, 0.85), k(1, 0.24, 0.93, 0.85) }),
					{
						{
							kind = "car",
							keys = { k(0, 0.3, 1, 1.1), k(0.44, 0.3, 1, 1.1), k(0.62, 1.5, 1, 1.1) },
							color = "#0984E3",
						},
						{
							kind = "caption",
							text = "READY...",
							from = 0.14,
							to = 0.4,
							keys = still(0.66, 0.26, 0.7),
							color = "#FFD84A",
							color2 = "#1A1A1A",
						},
						{
							kind = "caption",
							text = "GO!",
							from = 0.42,
							to = 0.68,
							keys = pop(0.42, 0.66, 0.26, 1.2),
							color = "#FFFFFF",
							color2 = "#C0392B",
						},
						{
							kind = "bubble",
							text = "WAIT FOR ME, DEARS!",
							from = 0.7,
							keys = still(0.36, 0.3, 0.9),
						},
					}
				),
			},
			{ -- A soda spills on the track. The race cars spin out.
				sky = RACE_SKY,
				actors = cast(
					{
						RACE_HILLS,
						{ kind = "road", keys = { k(0, 0, 0.74), k(1, 6, 0.74) }, linear = true },
						{
							kind = "cup",
							from = 0.22,
							to = 0.36,
							keys = { k(0.22, 0.86, -0.1), k(0.32, 0.86, 0.9, 1, 120) },
							color = "#D63031",
						},
						{
							kind = "puddle",
							from = 0.32,
							to = 0.6,
							keys = {
								k(0.32, 0.86, 0.92, 0.3),
								k(0.34, 0.84, 0.92, 1.3),
								k(0.6, -0.4, 0.92, 1.3),
							},
							linear = true,
							color = "#3FA9F5",
						},
						{
							kind = "car",
							keys = {
								k(0, 0.34, 0.86),
								k(0.42, 0.34, 0.86),
								k(0.6, 0.18, 0.8, 1, 360),
								k(0.75, -0.4, 0.8, 1, 540),
							},
							roll = 2,
							color = "#D63031",
						},
						{
							kind = "car",
							keys = {
								k(0, 0.5, 1, 1.1),
								k(0.44, 0.5, 1, 1.1),
								k(0.62, 0.3, 1.04, 1.1, -360),
								k(0.78, -0.4, 1.04, 1.1, -540),
							},
							roll = 2,
							color = "#0984E3",
						},
					},
					granny({ k(0, -0.4, 0.93, 0.85), k(0.66, -0.3, 0.93, 0.85), k(1, 0.5, 0.93, 0.85) }),
					{
						{
							kind = "caption",
							text = "WHOOPS!",
							from = 0.42,
							to = 0.7,
							keys = pop(0.42, 0.56, 0.28, 1.1),
							color = "#FFFFFF",
							color2 = "#C0392B",
						},
						{
							kind = "caption",
							text = "TOOT TOOT!",
							from = 0.8,
							keys = pop(0.8, 0.6, 0.3, 0.8),
							color = "#FFD84A",
							color2 = "#1A1A1A",
						},
					}
				),
			},
			{ -- Granny wins. "Now, where's my popcorn?"
				sky = RACE_SKY,
				actors = cast(
					{
						RACE_HILLS,
						{ kind = "road", keys = still(0, 0.74) },
						{ kind = "banner", text = "FINISH", keys = still(0.62, 0.98, 1.1) },
					},
					granny({ k(0, -0.2, 0.93, 0.85), k(0.5, 0.62, 0.93, 0.85), k(1, 0.8, 0.93, 0.85) }),
					{
						{
							kind = "burst",
							from = 0.52,
							to = 0.76,
							keys = firework(0.52, 0.84, 0.22),
							color = "#FF6B9A",
						},
						{
							kind = "car",
							from = 0.64,
							keys = { k(0.64, -0.35, 0.98, 1, 8), k(1, 0.22, 0.98, 1, -6) },
							color = "#D63031",
						},
						{
							kind = "caption",
							text = "GRANNY WINS!",
							from = 0.5,
							to = 0.78,
							keys = pop(0.5, 0.42, 0.24, 1.1),
							color = "#FFD84A",
							color2 = "#C0392B",
						},
						{
							kind = "bubble",
							text = "NOW, WHERE'S MY POPCORN?",
							face = -1,
							from = 0.78,
							keys = still(0.6, 0.3, 1),
						},
					}
				),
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
