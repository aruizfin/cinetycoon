--!strict
-- CrowdReactions: how an audience acts out its film's big moments (Decision
-- D-064, docs/30-AUDIENCE-REACTIONS.md). FilmMoments says when; this says
-- who and how: which guests of an audience react, the word over a few
-- heads, and each act as numbers over time (a bounce, a lean, a turn of the
-- head, arms up). Each client acts it out (AudienceController): people
-- through their joints, seated figures by moving their parts.
--
-- Pure: no Roblox APIs and no requires, so the unit tests
-- (tests/CrowdReactions.spec.luau) run it. The same guest, show and moment
-- give the same answer on every client, so two players watching one room
-- see the same guests react and the same guest doze off.
--
-- UNITS: lift in studs; every angle in radians. A pose is the change from
-- how the guest sits (Roblox's sit animation, or a figure's still pose), in
-- the guest's own frame: x to their right, y up, -z forward (toward the
-- screen).

local CrowdReactions = {}

-- What a guest does: a film moment's kind (FilmMoments.Kind), or nodding
-- off, waking with a start, spilling their popcorn, or (a guest whose seat
-- faces away from the screen) looking round for the film everyone else saw.
export type Act = "laugh" | "gasp" | "boo" | "aww" | "cheer" | "doze" | "wake" | "spill" | "lost"

export type Pose = {
	lift: number, -- studs: the body bounces up in its seat
	lean: number, -- at the waist: + leans back, - forward
	sway: number, -- at the waist: + tips the upper body toward the guest's left
	headPitch: number, -- + looks up, - nods down
	headTurn: number, -- + turns the head to the guest's left
	headTilt: number, -- + tips the head toward the guest's left shoulder
	rightUp: number, -- the right arm raised forward from where it rests
	leftUp: number,
	rightOut: number, -- the right arm raised out to the side
	leftOut: number,
}

-- How long each act lasts, in seconds (a doze lasts until it is woken or
-- its film ends, then eases out over DOZE_OUT_SECONDS).
CrowdReactions.SECONDS = table.freeze({
	laugh = 1.6,
	gasp = 1.5,
	boo = 1.8,
	aww = 2.0,
	cheer = 1.7,
	wake = 1.4,
	spill = 1.7,
	lost = 1.8,
} :: { [string]: number })
CrowdReactions.DOZE_IN_SECONDS = 1.5 -- nodding off
CrowdReactions.DOZE_OUT_SECONDS = 0.5 -- the film ends: they sit up

-- The share of an audience that reacts to each kind of moment: never all of
-- it, so a room looks like people, not a drill.
CrowdReactions.SHARE = table.freeze({
	laugh = 0.7,
	gasp = 0.85,
	boo = 0.6,
	aww = 0.65,
	cheer = 0.75,
} :: { [string]: number })

-- Guests don't all react on the same frame: each one starts up to this
-- many seconds after the moment.
CrowdReactions.MAX_DELAY = 0.25

-- The words over a few heads, by act. One time in RARE_ONE_IN, a reaction
-- says its odd one out instead.
CrowdReactions.WORDS = table.freeze({
	laugh = table.freeze({ "HAHA", "HA HA!", "LOL", "HEHEHE" }),
	gasp = table.freeze({ "OOH!", "WHOA!", "EEK!", "!!" }),
	boo = table.freeze({ "BOO!", "BOOO!", "NOOO!" }),
	aww = table.freeze({ "AWW", "AWWW!", "SO CUTE" }),
	cheer = table.freeze({ "YAY!", "WOO!", "YEAH!" }),
	wake = table.freeze({ "!?", "HUH?!", "WHA-?" }),
	spill = table.freeze({ "OOPS!", "MY POPCORN!" }),
	lost = table.freeze({ "CAN'T SEE!", "WHERE?!" }),
	doze = table.freeze({ "Z" }),
} :: { [string]: { string } })
CrowdReactions.RARE_WORDS = table.freeze({
	laugh = "*SNORT*",
	gasp = "MY HEART!",
	boo = "BOOOOOO",
	aww = "*SNIFF*",
	cheer = "ENCORE!",
} :: { [string]: string })
CrowdReactions.RARE_ONE_IN = 8

-- The popcorn spill: kernels that fly out of the bucket, when, how fast
-- (studs a second, in the guest's frame) and how long they stay.
CrowdReactions.KERNELS = 14
CrowdReactions.KERNELS_LOW = 6 -- Settings, Effects: Low
CrowdReactions.SPILL_LAUNCH = 0.1 -- seconds into the spill: the bucket flies up
CrowdReactions.KERNEL_SECONDS = 2.4

-- A seated guest sees their screen when they face its picture's front
-- within FACE_DEGREES (not along it, edge on) and the way they face crosses
-- the picture or one end of it is within SEE_DEGREES of that, flat on the
-- floor. A seat turned further away (sideways to the room, or facing the
-- wall behind it) still sells (Showtimes rule 3), but its guest can't see
-- the film: at the film's moments they look round for it and say so.
CrowdReactions.SEE_DEGREES = 45
CrowdReactions.FACE_DEGREES = 70

-- HASHING ---------------------------------------------------------------------

local TWO_32 = 4294967296

-- (a * b) mod 2^32 for whole numbers below 2^32, exactly (no product passes 2^53).
local function mul32(a: number, b: number): number
	local aLow, aHigh = a % 65536, a // 65536
	local bLow, bHigh = b % 65536, b // 65536
	local cross = (aHigh * bLow + aLow * bHigh) % 65536
	return (aLow * bLow + cross * 65536) % TWO_32
end

-- Scrambles a whole number below 2^32 (Chris Wellons' "lowbias32").
local function mix(x: number): number
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7feb352d)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846ca68b)
	return bit32.bxor(x, bit32.rshift(x, 16))
end

local function whole(value: number): number
	return math.floor(value) % TWO_32
end

-- A number from 0 up to (not including) 1, the same on every client for
-- the same guest, seed and salt, and unrelated for guests 1, 2, 3.
function CrowdReactions.chance(guestId: number, seed: number, salt: number): number
	local h = mix(bit32.bxor(whole(guestId), mix(whole(seed))))
	h = mix(bit32.bxor(h, mix((whole(salt) + 0x9e3779b9) % TWO_32)))
	return h / TWO_32
end

-- The seed of one show on one screen: every client works it out from the
-- screen's id (its PlacedId) and the show's number on its clock.
function CrowdReactions.seedFor(screenId: number, show: number): number
	return whole(whole(screenId) * 7919 + whole(show) * 104729)
end

-- Salts, so each question about a guest gets its own answer.
local SALT_REACTS = 1
local SALT_DELAY = 2
local SALT_WORD = 3
local SALT_RARE = 4
local SALT_DOZE = 5

-- Whether guest `guestId` reacts to moment `index` (1, 2, 3...) of this
-- show, a moment of kind `kind`.
function CrowdReactions.reacts(kind: string, guestId: number, seed: number, index: number): boolean
	local share = CrowdReactions.SHARE[kind] or 0
	return CrowdReactions.chance(guestId, seed, SALT_REACTS * 1000 + index) < share
end

-- How long after the moment this guest starts (0 to MAX_DELAY seconds).
function CrowdReactions.delay(guestId: number, seed: number, index: number): number
	return CrowdReactions.chance(guestId, seed, SALT_DELAY * 1000 + index) * CrowdReactions.MAX_DELAY
end

-- The word over this guest's head for `act`. `nth` (0, 1, 2...): the
-- moment's nth word, so the words over one audience differ ("HAHA",
-- "LOL", "HEHEHE"), not three "HAHA"s, and at most one of them is the odd
-- one out (never two "ENCORE!"s); nil picks by the guest alone.
function CrowdReactions.word(act: Act, guestId: number, seed: number, index: number, nth: number?): string
	local rare = CrowdReactions.RARE_WORDS[act]
	if rare then
		local odd
		if nth then
			-- One roll for the whole moment picks which of its words, if
			-- any, is odd: each has the same 1 in RARE_ONE_IN.
			local roll = CrowdReactions.chance(0, seed, SALT_RARE * 1000 + index)
			odd = math.floor(roll * CrowdReactions.RARE_ONE_IN) == math.floor(nth)
		else
			odd = CrowdReactions.chance(guestId, seed, SALT_RARE * 1000 + index)
				< 1 / CrowdReactions.RARE_ONE_IN
		end
		if odd then
			return rare
		end
	end
	local words = CrowdReactions.WORDS[act]
	if words == nil or #words == 0 then
		return ""
	end
	local pick
	if nth then
		-- One start for the whole moment, then the next word for each.
		local start = math.floor(CrowdReactions.chance(0, seed, SALT_WORD * 1000 + index) * #words)
		pick = (start + math.floor(nth)) % #words + 1
	else
		pick = math.floor(CrowdReactions.chance(guestId, seed, SALT_WORD * 1000 + index) * #words) + 1
	end
	return words[math.min(pick, #words)]
end

-- Whether a guest facing (lookX, lookZ) sees a picture whose middle is
-- (dx, dz) from them, facing (frontX, frontZ) (its LookVector), halfWidth
-- studs to each end: they face its front within FACE_DEGREES (not along it,
-- edge on), and the way they face crosses it or one of its ends is within
-- SEE_DEGREES of that. Flat: heights are left out. The directions need not
-- be unit length.
function CrowdReactions.sees(
	dx: number,
	dz: number,
	lookX: number,
	lookZ: number,
	frontX: number,
	frontZ: number,
	halfWidth: number
): boolean
	local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
	local frontLength = math.sqrt(frontX * frontX + frontZ * frontZ)
	if lookLength == 0 or frontLength == 0 then
		return false
	end
	local ux, uz = lookX / lookLength, lookZ / lookLength
	local fx, fz = frontX / frontLength, frontZ / frontLength
	if ux * fx + uz * fz > -math.cos(math.rad(CrowdReactions.FACE_DEGREES)) then
		return false -- facing along the picture, or away from its front
	end
	-- The picture's two ends, from the guest (its right is its front turned
	-- a quarter, as Roblox's RightVector).
	local wx, wz = -fz * halfWidth, fx * halfWidth
	local ax, az = dx - wx, dz - wz
	local bx, bz = dx + wx, dz + wz
	-- Which side of the way they face each end is on: on both sides (or on
	-- it), that line crosses the picture, ahead of them or behind.
	local sideA = ux * az - uz * ax
	local sideB = ux * bz - uz * bx
	if sideA * sideB <= 0 then
		local across = sideA - sideB
		local k = if across ~= 0 then sideA / across else 0
		local px, pz = ax + (bx - ax) * k, az + (bz - az) * k
		if px * ux + pz * uz >= 0 then
			return true
		end
	end
	local limit = math.cos(math.rad(CrowdReactions.SEE_DEGREES))
	local lengthA = math.sqrt(ax * ax + az * az)
	local lengthB = math.sqrt(bx * bx + bz * bz)
	return lengthA == 0
		or lengthB == 0
		or (ax * ux + az * uz) / lengthA >= limit
		or (bx * ux + bz * uz) / lengthB >= limit
end

-- The `count` guests of `candidates` (ids) who doze off this show: the same
-- ones on every client that sees the same audience.
function CrowdReactions.dozers(candidates: { number }, count: number, seed: number): { number }
	local ranked = table.clone(candidates)
	table.sort(ranked, function(a: number, b: number): boolean
		local ca, cb = CrowdReactions.chance(a, seed, SALT_DOZE), CrowdReactions.chance(b, seed, SALT_DOZE)
		if ca ~= cb then
			return ca < cb
		end
		return a < b
	end)
	local chosen: { number } = {}
	for index = 1, math.min(count, #ranked) do
		table.insert(chosen, ranked[index])
	end
	return chosen
end

-- Which way the kernels of a spill fly, in studs a second in the guest's
-- frame (x right, y up, z back): up and out over their lap, a little
-- forward, the same for the same spill on every client.
export type Velocity = { x: number, y: number, z: number }
function CrowdReactions.kernelVelocities(count: number, seed: number): { Velocity }
	local list: { Velocity } = {}
	for index = 1, count do
		local angle = CrowdReactions.chance(index, seed, 11) * 2 * math.pi
		local spread = 3 + CrowdReactions.chance(index, seed, 12) * 5
		local up = 24 + CrowdReactions.chance(index, seed, 13) * 10 -- 1.5 to 2.9 studs high
		table.insert(list, {
			x = math.cos(angle) * spread,
			y = up,
			z = math.sin(angle) * spread - 2.5, -- leaning forward, toward the screen
		})
	end
	return list
end

-- CURVES ----------------------------------------------------------------------

local function smooth(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

-- 0 before `from`, 1 after `to`, smooth between.
local function ramp(t: number, from: number, to: number): number
	if to <= from then
		return if t >= to then 1 else 0
	end
	return smooth((t - from) / (to - from))
end

-- Rises from 0 to 1 over [0, attack], holds until `hold`, falls back to 0
-- at `finish`.
local function envelope(t: number, attack: number, hold: number, finish: number): number
	if t <= 0 or t >= finish then
		return 0
	end
	return ramp(t, 0, attack) * (1 - ramp(t, hold, finish))
end

-- A smooth bump: 0 at t = 0, 1 at `peak`, back to 0 at `peak + width`.
local function bump(t: number, peak: number, width: number): number
	if t <= 0 or t >= peak + width then
		return 0
	end
	if t < peak then
		return smooth(t / peak)
	end
	return 1 - smooth((t - peak) / width)
end

local function wave(t: number, hertz: number, phase: number?): number
	return math.sin(2 * math.pi * hertz * t + (phase or 0))
end

local RAD = math.pi / 180

-- A pose with nothing changed.
function CrowdReactions.rest(): Pose
	return {
		lift = 0,
		lean = 0,
		sway = 0,
		headPitch = 0,
		headTurn = 0,
		headTilt = 0,
		rightUp = 0,
		leftUp = 0,
		rightOut = 0,
		leftOut = 0,
	}
end

local function clear(pose: Pose)
	pose.lift = 0
	pose.lean = 0
	pose.sway = 0
	pose.headPitch = 0
	pose.headTurn = 0
	pose.headTilt = 0
	pose.rightUp = 0
	pose.leftUp = 0
	pose.rightOut = 0
	pose.leftOut = 0
end

-- The guest nodding off `t` seconds after they start to (any t >= 0).
local function doze(pose: Pose, t: number)
	local e = ramp(t, 0, CrowdReactions.DOZE_IN_SECONDS)
	local breath = wave(t, 0.28)
	pose.headPitch = (-32 * RAD + 3 * RAD * breath) * e -- chin on the chest, breathing
	pose.headTilt = 16 * RAD * e
	pose.lean = 5 * RAD * e -- slouched back
	pose.sway = 4 * RAD * e
	pose.lift = -0.04 * e + 0.02 * breath * e
	pose.rightUp = -6 * RAD * e -- the arms go slack
	pose.leftUp = -6 * RAD * e
end

-- Writes into `pose` how a guest doing `act` is `t` seconds in (0 outside
-- the act: before 0 and from SECONDS[act] on, except a doze, which goes on).
-- `mirror` swaps right and left (a spill with the popcorn in the left hand).
-- A wake starts from the doze pose the guest had (`from`, the doze `t` the
-- wake began at) and jolts out of it.
function CrowdReactions.pose(act: Act, t: number, pose: Pose, mirror: boolean?, from: number?)
	clear(pose)
	if act == "doze" then
		if t > 0 then
			doze(pose, t)
		end
	elseif t > 0 and t < (CrowdReactions.SECONDS[act] or 0) then
		if act == "laugh" then
			local e = envelope(t, 0.12, 1.15, 1.6)
			local shake = wave(t, 4.5)
			pose.lift = 0.14 * math.abs(shake) * e
			pose.lean = (10 * RAD + 5 * RAD * shake) * e -- thrown back, rocking
			pose.headPitch = 16 * RAD * e
			pose.rightUp = 14 * RAD * e -- hands to the belly
			pose.leftUp = 14 * RAD * e
		elseif act == "gasp" then
			local e = envelope(t, 0.1, 0.6, 1.5)
			pose.lift = 0.25 * bump(t, 0.08, 0.18)
			pose.lean = 14 * RAD * e -- recoils
			pose.headPitch = 6 * RAD * e
			pose.rightUp = 80 * RAD * e -- hands up
			pose.leftUp = 80 * RAD * e
			pose.rightOut = 18 * RAD * e
			pose.leftOut = 18 * RAD * e
		elseif act == "boo" then
			local e = envelope(t, 0.2, 1.4, 1.8)
			local shake = wave(t, 3)
			pose.lean = -10 * RAD * e -- forward, at the screen
			pose.headTurn = 22 * RAD * shake * e -- shaking the head
			pose.rightUp = (60 * RAD + 12 * RAD * shake) * e -- an arm at the screen, thumbs down
		elseif act == "aww" then
			local e = envelope(t, 0.35, 1.5, 2.0)
			pose.headTilt = 18 * RAD * e
			pose.sway = 6 * RAD * wave(t, 0.75) * e
			pose.lean = 3 * RAD * e
			pose.rightUp = 40 * RAD * e -- hands to the heart
			pose.leftUp = 40 * RAD * e
		elseif act == "cheer" then
			local e = envelope(t, 0.22, 1.3, 1.7)
			local pump = wave(t, 3)
			pose.rightUp = (135 * RAD + 18 * RAD * pump) * e -- both arms up, pumping
			pose.leftUp = (135 * RAD - 18 * RAD * pump) * e
			pose.rightOut = 15 * RAD * e
			pose.leftOut = 15 * RAD * e
			pose.lift = 0.2 * math.abs(pump) * e
			pose.headPitch = 12 * RAD * e
		elseif act == "wake" then
			-- Out of the doze they were in, at once...
			if from then
				doze(pose, from)
				local left = 1 - ramp(t, 0, 0.12)
				pose.lift *= left
				pose.lean *= left
				pose.sway *= left
				pose.headPitch *= left
				pose.headTilt *= left
				pose.rightUp *= left
				pose.leftUp *= left
			end
			-- ...with a start: a jump, arms flung out, a look round.
			local e = envelope(t, 0.06, 0.5, 1.4)
			pose.lift += 0.35 * bump(t, 0.08, 0.2)
			pose.lean += 12 * RAD * e
			pose.headPitch += 10 * RAD * e
			pose.headTurn += 25 * RAD * wave(t, 2.5) * e
			pose.rightOut += 65 * RAD * e
			pose.leftOut += 65 * RAD * e
			pose.rightUp += 30 * RAD * e
			pose.leftUp += 30 * RAD * e
		elseif act == "spill" then
			local e = envelope(t, 0.06, 0.6, 1.7)
			pose.lift = 0.3 * bump(t, 0.08, 0.2)
			pose.lean = 14 * RAD * e
			-- The popcorn hand flings up and comes down; the other goes out.
			pose.rightUp = 110 * RAD * envelope(t, 0.12, 0.3, 0.9) + 20 * RAD * e
			pose.leftUp = 45 * RAD * e
			pose.leftOut = 30 * RAD * e
			-- A look up at it, then down at the mess in their lap.
			pose.headPitch = 8 * RAD * (1 - ramp(t, 0.5, 0.8)) * e - 24 * RAD * ramp(t, 0.6, 0.9) * e
		elseif act == "lost" then
			-- Half up out of the seat, craning round for the screen, then a shrug.
			local e = envelope(t, 0.2, 1.2, 1.8)
			pose.lift = 0.12 * e
			pose.lean = -6 * RAD * e -- forward, peering
			pose.headTurn = 32 * RAD * wave(t, 1.4) * e -- this way, that way
			pose.headPitch = 6 * RAD * e
			pose.rightOut = 40 * RAD * e -- palms out
			pose.leftOut = 40 * RAD * e
			pose.rightUp = 25 * RAD * e
			pose.leftUp = 25 * RAD * e
		end
	end
	if mirror then
		pose.rightUp, pose.leftUp = pose.leftUp, pose.rightUp
		pose.rightOut, pose.leftOut = pose.leftOut, pose.rightOut
		pose.sway = -pose.sway
		pose.headTurn = -pose.headTurn
		pose.headTilt = -pose.headTilt
	end
end

-- Scales every part of `pose` by `k` (0 to 1): a doze easing out as its
-- film ends.
function CrowdReactions.scale(pose: Pose, k: number)
	pose.lift *= k
	pose.lean *= k
	pose.sway *= k
	pose.headPitch *= k
	pose.headTurn *= k
	pose.headTilt *= k
	pose.rightUp *= k
	pose.leftUp *= k
	pose.rightOut *= k
	pose.leftOut *= k
end

-- How much of a doze is left `t` seconds after its film ended (1 to 0).
function CrowdReactions.dozeLeft(t: number): number
	return 1 - ramp(t, 0, CrowdReactions.DOZE_OUT_SECONDS)
end

-- Whether an act is over `t` seconds in (a doze never is).
function CrowdReactions.over(act: Act, t: number): boolean
	if act == "doze" then
		return false
	end
	return t >= (CrowdReactions.SECONDS[act] or 0)
end

return table.freeze(CrowdReactions)
