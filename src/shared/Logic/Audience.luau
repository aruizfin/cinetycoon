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
-- the figure that later takes their place on a seat wear the same outfit:
-- the person its shirt, trousers and hair (D-062), the figure their main
-- colours and a shell of hair in the hair's colour.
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
-- the plain block body, about 5.2 studs tall): torso 2 x 2 x 1, limbs 1
-- wide and 1 deep, head 1.2. Its sitting pose (GuestNpcs plays Roblox's R15
-- sit animation), measured on 16 sitting guests in the PR 57 Studio test
-- (their joints in their root's frame, scaled to height and width 1): the
-- upper body leans back a little from the hips, the upper arms hang a little
-- forward and the forearms reach forward and down, so the hands rest beside
-- the thighs; the thighs point forward, the shins slant forward from the
-- knees and the feet sit under the ankles.
local TORSO_WIDTH = 2
local TORSO_HEIGHT = 2
local DEPTH = 1 -- torso, limbs and feet: R15's depth (DepthScale 1)
local LIMB_WIDTH = 1
local HEAD_SIZE = 1.2 -- the head keeps its size at every height and width (HeadScale 1)
local LEAN = math.rad(3.7) -- the upper body, back from upright (shoulders 0.12 behind the hips)
local NECK = 0.07 -- between the top of the torso and the head
local UPPER_ARM = 0.88 -- the top of the shoulder to the elbow
local UPPER_ARM_TILT = math.rad(12) -- forward from hanging straight down
local FOREARM = 1.1 -- the elbow to the end of the hand
local FOREARM_TILT = math.rad(36) -- the forearm and hand, forward from hanging straight down
local HAND_AT = 0.84 -- the middle of the hand, along the forearm from the elbow
local HIP_TO_KNEE = 0.91 -- how far in front of the hips the knees are
local THIGH_PAST = 0.1 -- the thighs reach this far behind the hips and past the knees
local KNEE_TO_ANKLE = 0.95
local SHIN_TILT = math.rad(22) -- the shins, forward from hanging straight down
local FOOT_HEIGHT = 0.3
local FOOT_DROP = 0.1 -- the middle of the foot, below the ankle
local FOOT_AHEAD = 0.04 -- and in front of it
-- Where a held snack sits from the middle of the hand holding it, in the
-- hand's own frame (GuestNpcs' attachSnacks: 0.3 down and 0.45 in front of
-- the hand), so it turns with the hand as a person's does.
local SNACK_DOWN = 0.3
local SNACK_AHEAD = 0.45
-- A figure's hair (D-062): a shell of hair over the top and back of the
-- head, in the hair's colour: the head's own round shape (a cylinder lying
-- across it, ear to ear), a little bigger and set up and back, so the face
-- shows from the eyebrows down and the hair covers the top, the back and
-- the sides. Long hair adds a panel down the back of the head to the
-- shoulders. In the head's frame (it leans back with the upper body). The
-- PR 64 Studio test tried a flat cap on top first: it read as a hat, not
-- as hair, from every side.
local CAP_WIDTH = 1.28 -- ear to ear: 0.04 past the head each side
local CAP_ROUND = 1.3 -- across its round ends: a little over the head's 1.2
local CAP_UP = 0.12 -- its middle, over the head's middle
local CAP_BACK = 0.12 -- and behind it
local LONG_WIDTH = 1.1
local LONG_DEPTH = 0.25
local LONG_LENGTH = 1.25 -- from under the shell down past the neck
local LONG_UP = -0.4 -- its middle, below the head's middle
local LONG_BACK = 0.62 -- its middle, behind the head's middle (the head's back is at 0.6)

-- A guest's look: indexes into Config.GuestOutfits' lists, and the body's
-- scales (GuestNpcs' avatars: height 0.92 to 1.05, width 0.9 to 1). Shirt
-- and pants index `shirts` and `pants` (D-062); when one of those lists is
-- empty they index `clothingColors` instead, for plain coloured "clothes".
export type Look = {
	skin: number, -- skinTones: the head, the arms a shirt leaves bare, the legs under shorts
	shirt: number, -- shirts: what they wear on top (or clothingColors: the torso's colour)
	pants: number, -- pants: their trousers and shoes (or clothingColors: the legs' colour)
	height: number, -- HeightScale
	width: number, -- WidthScale
	hair: number, -- hair (0: none): their one accessory (the Vision's section 6)
}

-- How many of each the lists in Config.GuestOutfits hold, and the share of
-- guests who wear hair (the rest are bald). 0 for a list: index 0 (the
-- caller's own default).
export type Sizes = {
	skins: number,
	shirts: number, -- 0: a plain top in one of `colors`
	pants: number, -- 0: plain legs in one of `colors`
	colors: number,
	hair: number,
	hairShare: number, -- 0 to 1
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
-- -1), the same every time, from lists of `sizes`: a skin tone, a shirt and
-- trousers (from `shirts` and `pants`, or plain colours when those lists are
-- empty), the scales, and hair for `hairShare` of guests. A list of
-- 0 gives index 0 (the caller's own default).
function Audience.lookFor(guestId: number, sizes: Sizes): Look
	local h = mix(math.floor(guestId) % TWO_32)
	local function pickOf(count: number): number
		h = mix(h)
		return if count > 0 then h % count + 1 else 0
	end
	local function between(low: number, high: number): number
		h = mix(h)
		return low + (high - low) * (h / (TWO_32 - 1))
	end
	local skin = pickOf(sizes.skins)
	local shirt = pickOf(if sizes.shirts > 0 then sizes.shirts else sizes.colors)
	local pants = pickOf(if sizes.pants > 0 then sizes.pants else sizes.colors)
	local height = between(Audience.HEIGHT_MIN, Audience.HEIGHT_MAX)
	local width = between(Audience.WIDTH_MIN, Audience.WIDTH_MAX)
	local hair = pickOf(sizes.hair)
	h = mix(h)
	if h / TWO_32 >= sizes.hairShare then -- 0 up to (not quite) 1: a share of 1 is everyone
		hair = 0 -- bald
	end
	return {
		skin = skin,
		shirt = shirt,
		pants = pants,
		height = height,
		width = width,
		hair = hair,
	}
end

-- What paints a figure's part (SeatedFigures picks the colour from the
-- guest's outfit): the shirt paints the torso and upper arms, and "sleeves"
-- (the forearms) are the shirt's under long sleeves, else the skin; "shins"
-- are the trousers' or the skin under shorts, "shoes" the trousers' shoes;
-- "hairBack" is long hair's colour down the back (a beanie's hair under it).
export type Paint = "skin" | "shirt" | "sleeves" | "pants" | "shins" | "shoes" | "hair" | "hairBack"

-- A figure's hair: a shell on the head, or a shell and a panel down the back.
export type HairStyle = "short" | "long"

export type Part = {
	name: string,
	-- "Head": a round head, the size of the block it fills (a cylinder
	-- lying across it, ear to ear: SeatedFigures), with the face upright on
	-- its front; "Cap": the same round shape, for hair
	shape: "Block" | "Head" | "Cap",
	-- size, in studs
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
	shape: "Block" | "Head" | "Cap",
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

-- (y, z) `length` along from (y, z), turned forward by `pitch` from straight
-- down (straight up, for a negative length).
local function along(y: number, z: number, length: number, pitch: number): (number, number)
	return y - length * math.cos(pitch), z - length * math.sin(pitch)
end

export type Point = { x: number, y: number, z: number }

-- Where a seated figure's joints are for `look`, from its root (the right
-- side's x; the left one is its mirror): the points its parts hang from,
-- and the middles of its head, hands and feet.
export type Joints = {
	hips: Point, -- the middle of the bottom of the torso
	shoulder: Point, -- the top of the right upper arm
	elbow: Point,
	hand: Point, -- the middle of the right hand
	knee: Point, -- the middle of the knees, both legs together
	ankle: Point,
	foot: Point, -- the middle of the feet
	head: Point, -- the middle of the head
}

function Audience.joints(look: Look): Joints
	local h, w = look.height, look.width
	local armX = (TORSO_WIDTH + LIMB_WIDTH) * w / 2
	local hipY = -TORSO_HEIGHT * h / 2
	-- The upper body leans back, turned about the hips (its bottom ahead of its top).
	local shoulderY, shoulderZ = along(hipY, 0, -TORSO_HEIGHT * h, LEAN)
	local headY, headZ = along(hipY, 0, -(TORSO_HEIGHT * h + NECK * h + HEAD_SIZE / 2), LEAN)
	local elbowY, elbowZ = along(shoulderY, shoulderZ, UPPER_ARM * h, UPPER_ARM_TILT)
	local handY, handZ = along(elbowY, elbowZ, HAND_AT * FOREARM * h, FOREARM_TILT)
	local kneeZ = -HIP_TO_KNEE * h
	local ankleY, ankleZ = along(hipY, kneeZ, KNEE_TO_ANKLE * h, SHIN_TILT)
	return {
		hips = { x = 0, y = hipY, z = 0 },
		shoulder = { x = armX, y = shoulderY, z = shoulderZ },
		elbow = { x = armX, y = elbowY, z = elbowZ },
		hand = { x = armX, y = handY, z = handZ },
		knee = { x = 0, y = hipY, z = kneeZ },
		ankle = { x = 0, y = ankleY, z = ankleZ },
		foot = { x = 0, y = ankleY - FOOT_DROP * h, z = ankleZ - FOOT_AHEAD * h },
		head = { x = 0, y = headY, z = headZ },
	}
end

-- A part of the head (its hair), `up` along the head's up axis and `back`
-- behind its middle, turned with it.
local function onHead(
	name: string,
	shape: "Block" | "Cap",
	size: { number },
	head: Point,
	up: number,
	back: number,
	paint: Paint
): Part
	local onIt = part(name, shape, size, {
		0,
		head.y + up * math.cos(LEAN) - back * math.sin(LEAN),
		head.z + up * math.sin(LEAN) + back * math.cos(LEAN),
	}, paint)
	onIt.pitch = LEAN
	return onIt
end

-- A seated figure's parts for `look`, from its root (rule 1), hung on its
-- joints (Audience.joints): the torso up from the hips, leaning back a
-- little, and the head on it; the upper arms from the shoulders and the
-- forearms from the elbows; the thighs forward from the hips, the shins from
-- the knees and the feet under them. Height scales the torso, arms and legs;
-- width scales the torso and arms and the legs' width; the head keeps its
-- size (as Roblox scales a body). A guest with hair (D-062) also gets a
-- shell of it over the top and back of their head ("Hair"), and long hair a
-- panel down the back of the head ("HairBack").
function Audience.figureParts(look: Look, hair: HairStyle?): { Part }
	local h, w = look.height, look.width
	local j = Audience.joints(look)
	local limb = LIMB_WIDTH * w
	local torsoY, torsoZ = along(j.hips.y, 0, -TORSO_HEIGHT * h / 2, LEAN)
	local torso = part(
		"Torso",
		"Block",
		{ TORSO_WIDTH * w, TORSO_HEIGHT * h, DEPTH },
		{ 0, torsoY, torsoZ },
		"shirt"
	)
	torso.pitch = LEAN -- its top back, its bottom on the hips
	local head = part(
		"Head",
		"Head",
		{ HEAD_SIZE, HEAD_SIZE, HEAD_SIZE },
		{ 0, j.head.y, j.head.z },
		"skin",
		true
	)
	head.pitch = LEAN
	local thigh = -j.knee.z + 2 * THIGH_PAST * h
	local parts = {
		torso,
		head,
		hanging(
			"LeftUpperArm",
			limb,
			UPPER_ARM * h,
			{ -j.shoulder.x, j.shoulder.y, j.shoulder.z },
			UPPER_ARM_TILT,
			"shirt"
		),
		hanging(
			"RightUpperArm",
			limb,
			UPPER_ARM * h,
			{ j.shoulder.x, j.shoulder.y, j.shoulder.z },
			UPPER_ARM_TILT,
			"shirt"
		),
		hanging(
			"LeftForearm",
			limb,
			FOREARM * h,
			{ -j.elbow.x, j.elbow.y, j.elbow.z },
			FOREARM_TILT,
			"sleeves"
		),
		hanging(
			"RightForearm",
			limb,
			FOREARM * h,
			{ j.elbow.x, j.elbow.y, j.elbow.z },
			FOREARM_TILT,
			"sleeves"
		),
		-- Both legs side by side as one block each way: R15 legs touch.
		part("Thighs", "Block", { TORSO_WIDTH * w, DEPTH, thigh }, { 0, j.hips.y, j.knee.z / 2 }, "pants"),
		hanging("Shins", TORSO_WIDTH * w, KNEE_TO_ANKLE * h, { 0, j.knee.y, j.knee.z }, SHIN_TILT, "shins"),
		part(
			"Feet",
			"Block",
			{ TORSO_WIDTH * w, FOOT_HEIGHT * h, DEPTH },
			{ 0, j.foot.y, j.foot.z },
			"shoes"
		),
	}
	if hair then
		local shell = { CAP_WIDTH, CAP_ROUND, CAP_ROUND }
		table.insert(parts, onHead("Hair", "Cap", shell, j.head, CAP_UP, CAP_BACK, "hair"))
		if hair == "long" then
			local panel = { LONG_WIDTH, LONG_LENGTH, LONG_DEPTH }
			table.insert(parts, onHead("HairBack", "Block", panel, j.head, LONG_UP, LONG_BACK, "hairBack"))
		end
	end
	return parts
end

-- Where a figure holds something: its middle, from the root, and its turn
-- about the figure's x axis (as Part's pitch).
export type Hold = { x: number, y: number, z: number, pitch: number }

-- Where a figure holds what it bought, from its root, as a person holds it
-- (GuestNpcs' attachSnacks: SNACK_DOWN and SNACK_AHEAD from the middle of
-- the hand, in the hand's frame): the first item in the right hand, the
-- second in the left. Two hands.
function Audience.snackSpots(look: Look): { Hold }
	local hand = Audience.joints(look).hand
	local cos, sin = math.cos(FOREARM_TILT), math.sin(FOREARM_TILT)
	-- From the hand's middle: SNACK_DOWN along the forearm, SNACK_AHEAD out
	-- in front of it, both turned with it.
	local y = hand.y - SNACK_DOWN * cos + SNACK_AHEAD * sin
	local z = hand.z - SNACK_DOWN * sin - SNACK_AHEAD * cos
	return {
		{ x = hand.x, y = y, z = z, pitch = FOREARM_TILT },
		{ x = -hand.x, y = y, z = z, pitch = FOREARM_TILT },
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
