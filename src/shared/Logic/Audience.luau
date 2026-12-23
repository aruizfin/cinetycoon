--!strict
-- Pure rules for the audience you see in a room (D-055,
-- docs/20-GUEST-ARRIVALS.md, "Full rooms"): every guest sitting on a seat
-- shows, so a sold-out room never plays its film to empty seats. A plot
-- draws at most 20 guests as people (Config.MAX_GUEST_NPCS_PER_PLOT, for
-- phones), and a busy cinema keeps most of them in its lines and on its
-- walks. A sitting guest with no person drawn is drawn as a seated figure
-- instead: a still copy of a guest sitting, made of 9 plain parts (head,
-- torso, upper arms, forearms, thighs, shins, feet) in their colours, with a
-- face. It has no Humanoid, no joints, no animation and nothing that
-- collides, so it costs the server nothing a frame and a phone a few hundred
-- triangles where a person costs about 5,000.
--
-- The server's GuestNpcs asks (plan), builds figures with SeatedFigures
-- from figureParts, and dresses its drawn guests in lookFor, so a person and
-- the figure that later takes their place on a seat wear the same colours.
-- Looks only: who sits where, and when, stays Shows'. No Roblox APIs: runs
-- in CI tests.
--
-- The rules:
--   1. A guest sitting on a seat with no person drawn for them (the limit
--      held them back, or they made room for someone coming in) shows as a
--      figure on that seat. One who sits down unseen fades in there, like
--      any guest who appears.
--   2. A drawn guest who has sat a while and makes room for someone coming
--      in (GuestDrawing.whoFades: "figure") stays where they are: their
--      figure takes their place on the seat at once, in their colours and
--      with what they carry, so the room looks the same.
--   3. When the guest's film ends (or their seat goes), the figure fades out
--      there, as their trash appears; drawn guests stand up and walk out.

local Audience = {}

-- Where a figure's parts are, from its root: the point a seated guest's
-- body is centred on, SIT_HEIGHT over the top of the seat's cushion (as
-- GuestNpcs sits a person). Studs; x is to the guest's right, y up, and -z
-- forward, toward the screen they watch.
Audience.SIT_HEIGHT = 1.6

-- A Roblox R15 guest of height and width scale 1 (GuestNpcs' avatars are
-- the plain block body, about 5.2 studs tall): legs 2 studs from the hips
-- to the soles (the knees halfway), torso 2 x 2 x 1, arms 1 x 2 x 1, head
-- 1.2. Sitting, the thighs point forward from the hips at the bottom of the
-- torso and the shins hang from the knees. First numbers from the rig's
-- sizes: the Studio test lines a figure up with a sitting guest.
local TORSO_WIDTH = 2
local TORSO_HEIGHT = 2
local DEPTH = 1 -- torso, arms and legs: R15's depth (DepthScale 1)
local LIMB_WIDTH = 1
local HEAD_SIZE = 1.2 -- the head keeps its size at every height and width (HeadScale 1)
local HIP_TO_KNEE = 1
local KNEE_TO_SOLE = 1
local THIGH_PAST = 0.1 -- the thigh reaches this far behind the hip and past the knee

-- The arms and feet in Roblox's sitting pose (GuestNpcs plays its R15 sit
-- animation): the upper arms hang from the shoulders, the forearms reach
-- forward and down, so the hands rest beside the thighs, and the feet point
-- forward under the knees. From the PR 57 Studio test: a sitting guest's
-- hand is 0.57 in front of their root and 0.63 below it, where an arm
-- hanging straight ended 0.37 lower and right under the shoulder, and their
-- feet reach 0.32 past the shins.
local UPPER_ARM = 1 -- shoulder to elbow
local FOREARM = 1 -- elbow to the end of the hand
local FOREARM_TILT = math.rad(42) -- the forearms, turned forward from hanging straight down
local HAND_AT = 0.85 -- the middle of the hand, along the forearm from the elbow
local FOOT_HEIGHT = 0.3
local FOOT_LENGTH = 1
local FEET_AHEAD = 0.32 -- the middle of the feet, in front of the shins' middle
-- Where a held snack sits from the middle of the hand holding it, in the
-- hand's own frame (GuestNpcs' attachSnacks: 0.3 down and 0.45 in front of
-- the hand), so it turns with the forearm as a person's does.
local SNACK_DOWN = 0.3
local SNACK_AHEAD = 0.45

-- A guest's look: indexes into Config.GuestOutfits' lists, and the body's
-- scales (GuestNpcs' avatars: height 0.92 to 1.05, width 0.9 to 1).
export type Look = {
	skin: number, -- skinTones: head and arms
	shirt: number, -- clothingColors: the torso
	pants: number, -- clothingColors: the legs
	height: number, -- HeightScale
	width: number, -- WidthScale
}

Audience.HEIGHT_MIN = 0.92
Audience.HEIGHT_MAX = 1.05
Audience.WIDTH_MIN = 0.9
Audience.WIDTH_MAX = 1

local TWO_32 = 4294967296

-- (a * b) mod 2^32 for whole numbers below 2^32, exactly: in halves, so no
-- product passes 2^53.
local function mul32(a: number, b: number): number
	local aLow, aHigh = a % 65536, a // 65536
	local bLow, bHigh = b % 65536, b // 65536
	local cross = (aHigh * bLow + aLow * bHigh) % 65536
	return (aLow * bLow + cross * 65536) % TWO_32
end

-- Scrambles a whole number below 2^32 (Chris Wellons' "lowbias32"), so
-- guests 1, 2, 3 look nothing alike.
local function mix(x: number): number
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7feb352d)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846ca68b)
	return bit32.bxor(x, bit32.rshift(x, 16))
end

-- The look of guest `guestId` (any whole number; passers-by count down from
-- -1), the same every time: a skin from `skins` tones, a shirt and trousers
-- from `colors` clothing colours, and the scales. 0 tones or colours give
-- index 0 (the caller's own default).
function Audience.lookFor(guestId: number, skins: number, colors: number): Look
	local h = mix(math.floor(guestId) % TWO_32)
	local function pickOf(count: number): number
		h = mix(h)
		return if count > 0 then h % count + 1 else 0
	end
	local function between(low: number, high: number): number
		h = mix(h)
		return low + (high - low) * (h / (TWO_32 - 1))
	end
	local skin = pickOf(skins)
	local shirt = pickOf(colors)
	local pants = pickOf(colors)
	return {
		skin = skin,
		shirt = shirt,
		pants = pants,
		height = between(Audience.HEIGHT_MIN, Audience.HEIGHT_MAX),
		width = between(Audience.WIDTH_MIN, Audience.WIDTH_MAX),
	}
end

export type Paint = "skin" | "shirt" | "pants"

export type Part = {
	name: string,
	shape: "Block" | "Cylinder", -- a cylinder stands upright
	-- size, in studs (a cylinder: sx and sz its width, sy its height)
	sx: number,
	sy: number,
	sz: number,
	-- its centre from the figure's root
	x: number,
	y: number,
	z: number,
	-- turned about the figure's x axis, in radians: more tips its bottom
	-- forward (-z), as a forearm reaching out
	pitch: number,
	paint: Paint,
	face: boolean, -- wears the face, on its front
}

local function part(
	name: string,
	shape: "Block" | "Cylinder",
	size: { number },
	at: { number },
	paint: Paint,
	face: boolean?
): Part
	return {
		name = name,
		shape = shape,
		sx = size[1],
		sy = size[2],
		sz = size[3],
		x = at[1],
		y = at[2],
		z = at[3],
		pitch = 0,
		paint = paint,
		face = face == true,
	}
end

-- A block `length` long hanging from `joint` (the middle of its top end),
-- turned forward by `pitch` (0: straight down).
local function hanging(
	name: string,
	width: number,
	length: number,
	joint: { number },
	pitch: number,
	paint: Paint
): Part
	local hung = part(name, "Block", { width, length, DEPTH }, {
		joint[1],
		joint[2] - length / 2 * math.cos(pitch),
		joint[3] - length / 2 * math.sin(pitch),
	}, paint)
	hung.pitch = pitch
	return hung
end

-- Where a figure's shoulders and elbows are, from its root (x: the right one).
local function arms(look: Look): (number, number, number)
	local h, w = look.height, look.width
	local x = (TORSO_WIDTH + LIMB_WIDTH) * w / 2
	local shoulder = TORSO_HEIGHT * h / 2 -- the arms' tops, level with the torso's
	return x, shoulder, shoulder - UPPER_ARM * h
end

-- A seated figure's parts for `look`, from its root (rule 1): the torso on
-- the root, the head on the torso, the upper arms hanging from the
-- shoulders and the forearms reaching forward from the elbows, the thighs
-- forward from the hips, the shins down from the knees and the feet forward
-- under them. Height scales the torso, arms and legs; width scales the torso
-- and arms and the legs' width; the head keeps its size (as Roblox scales a
-- body).
function Audience.figureParts(look: Look): { Part }
	local h, w = look.height, look.width
	local half = TORSO_HEIGHT * h / 2 -- root to shoulders, and root to hips
	local armX, shoulder, elbow = arms(look)
	local limb = LIMB_WIDTH * w
	local knee = HIP_TO_KNEE * h -- how far in front of the hips
	local thigh = knee + 2 * THIGH_PAST * h
	local shin = KNEE_TO_SOLE * h
	local sole = -half - shin
	return {
		part("Torso", "Block", { TORSO_WIDTH * w, TORSO_HEIGHT * h, DEPTH }, { 0, 0, 0 }, "shirt"),
		part(
			"Head",
			"Cylinder",
			{ HEAD_SIZE, HEAD_SIZE, HEAD_SIZE },
			{ 0, half + HEAD_SIZE / 2, 0 },
			"skin",
			true
		),
		hanging("LeftUpperArm", limb, UPPER_ARM * h, { -armX, shoulder, 0 }, 0, "skin"),
		hanging("RightUpperArm", limb, UPPER_ARM * h, { armX, shoulder, 0 }, 0, "skin"),
		hanging("LeftForearm", limb, FOREARM * h, { -armX, elbow, 0 }, FOREARM_TILT, "skin"),
		hanging("RightForearm", limb, FOREARM * h, { armX, elbow, 0 }, FOREARM_TILT, "skin"),
		-- Both legs side by side as one block each way: R15 legs touch.
		part("Thighs", "Block", { TORSO_WIDTH * w, DEPTH, thigh }, { 0, -half, -knee / 2 }, "pants"),
		part("Shins", "Block", { TORSO_WIDTH * w, shin, DEPTH }, { 0, -half - shin / 2, -knee }, "pants"),
		part(
			"Feet",
			"Block",
			{ TORSO_WIDTH * w, FOOT_HEIGHT * h, FOOT_LENGTH * h },
			{ 0, sole + FOOT_HEIGHT * h / 2, -knee - FEET_AHEAD * h },
			"pants"
		),
	}
end

-- Where a figure holds something: its middle, from the root, and its turn
-- about the figure's x axis (as Part's pitch).
export type Hold = { x: number, y: number, z: number, pitch: number }

-- Where a figure holds what it bought, from its root, as a person holds it
-- (GuestNpcs' attachSnacks: SNACK_DOWN and SNACK_AHEAD from the middle of
-- the hand, in the hand's frame): the first item in the right hand, the
-- second in the left. Two hands.
function Audience.snackSpots(look: Look): { Hold }
	local h = look.height
	local armX, _, elbow = arms(look)
	local along = HAND_AT * FOREARM * h -- the middle of the hand, from the elbow
	local cos, sin = math.cos(FOREARM_TILT), math.sin(FOREARM_TILT)
	-- From the hand's middle: SNACK_DOWN along the forearm, SNACK_AHEAD out
	-- in front of it, both turned with it.
	local y = elbow - along * cos - SNACK_DOWN * cos + SNACK_AHEAD * sin
	local z = -along * sin - SNACK_DOWN * sin - SNACK_AHEAD * cos
	return {
		{ x = armX, y = y, z = z, pitch = FOREARM_TILT },
		{ x = -armX, y = y, z = z, pitch = FOREARM_TILT },
	}
end

export type Seated = { seat: string, guest: number }

export type Plan = {
	show: { Seated }, -- a figure for this guest on this seat (fading in: rule 1)
	hide: { string }, -- seat ids whose figure goes (fading out: rule 3)
}

-- What changes now (rules 1 and 3). `sitting`: seat id -> the guest sitting
-- on it (Shows); `drawn(guest)`: that guest has a person drawn (sitting
-- there, or still walking to it: their own person shows); `shown`: seat id
-- -> the guest whose figure is on it now. A figure whose seat has nobody
-- sitting on it now, or someone else, or its guest drawn, goes; a sitting
-- guest with no person and no figure of theirs on that seat gets one. Both
-- lists come in seat id order.
function Audience.plan(
	sitting: { [string]: number },
	drawn: (guest: number) -> boolean,
	shown: { [string]: number }
): Plan
	local show: { Seated } = {}
	local hide: { string } = {}
	for seat, guest in shown do
		local now = sitting[seat]
		if now ~= guest or drawn(guest) then
			table.insert(hide, seat)
		end
	end
	for seat, guest in sitting do
		if shown[seat] ~= guest and not drawn(guest) then
			table.insert(show, { seat = seat, guest = guest })
		end
	end
	table.sort(hide)
	table.sort(show, function(a: Seated, b: Seated): boolean
		return a.seat < b.seat
	end)
	return { show = show, hide = hide }
end

-- The name of guest `guestId`'s seated figure (GuestNpcs names a guest's
-- person Guest<id>).
function Audience.figureName(guestId: number): string
	return `Seated{guestId}`
end

-- The name of the person a seated figure called `name` stands for, or nil
-- when `name` is no figure's (rule 2: a client hides that person, if it
-- still has them, as the figure arrives).
function Audience.personOf(name: string): string?
	local id = string.match(name, "^Seated(%-?%d+)$")
	return if id then `Guest{id}` else nil
end

return Audience
