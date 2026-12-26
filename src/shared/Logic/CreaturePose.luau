--!strict
-- Pure procedural poses for creature rigs: idle, waddle, sit, and the
-- one-shot actions their gags play (CreatureSpec.Gags): the Pellicano's
-- "Snap" (served) and "Honk" (arrival), Muah Muah Stellina's "Kiss"
-- (served) and "StarPose" (arrival, D-081), Glu Glu Tricheco's
-- "BrainFreeze" (served) and "Brrr" (arrival, D-090). The Rares and the Epics
-- (D-094, D-096), served and arrival: Occhio Occhio Tarsio's "Occhio" and
-- "Blink", Bu Bu Opossum's "PlayDead" and "Tiptoe", Mah Mah Volpe's "Mah" and
-- "Review", Hop Hop Scoiattolo's "Hop" and "Posters". Stand-in for real
-- Blender animations (docs/creatures/PELLICANO-BLENDER-BRIEF.md).
-- No Roblox APIs and no requires, so it runs in Lune tests.
--
-- Joint names are the shared skeleton's bones (Logic/CreatureSpec.luau).
-- Angles are radians around the joint's pivot, in model space (facing -Z):
--   pitch (around X): + lifts the front up; + swings a leg forward
--   yaw   (around Y): + turns to the left
--   roll  (around Z): + swings a RIGHT limb outward, - swings a LEFT one out
-- Offsets x, y, z are studs. The client applies each joint as
--   Motor6D.Transform = CFrame.new(x, y, z) * CFrame.Angles(pitch, yaw, roll)

export type JointPose = {
	pitch: number,
	yaw: number,
	roll: number,
	x: number,
	y: number,
	z: number,
}
export type Pose = { [string]: JointPose }
export type State = "Idle" | "Walk" | "Sit"
export type Action =
	"Snap"
	| "Honk"
	| "Kiss"
	| "StarPose"
	| "Brrr"
	| "BrainFreeze"
	| "Blink"
	| "Occhio"
	| "Tiptoe"
	| "PlayDead"
	| "Review"
	| "Mah"
	| "Posters"
	| "Hop"

-- What a creature does in its own way (CreatureSpec.Habits, which says what
-- each field is).
export type Habits = {
	armsStill: boolean?,
	munch: { mouth: number, head: number }?,
	sit: { Turn }?,
	holds: string?,
	carry: { Turn }?,
}
export type Turn = { bone: string, axis: { number }, degrees: number }

-- A joint's turn in a key pose: `angle` radians about the axis (x, y, z), in
-- the model's axes.
export type Key = { x: number, y: number, z: number, angle: number }

-- A joint's turn in a key pose with no more than two small turns to it:
-- radians of pitch and roll, as in the words at the top.
export type Lean = { pitch: number, roll: number }

-- The body measurements the poses need, from CreatureSpec.body(species).
export type Body = {
	sitDrop: number, -- how far the body lowers onto a seat (0 = it already sits on its rump)
	carries: boolean, -- some of its parts stand still in front of it: it moves less around them
	legLength: number, -- hip joint down to the sole
	toeReach: number, -- how far the toe sticks out in front of the hip joint
	heelReach: number, -- how far the heel sticks out behind it
	soleHalfWidth: number, -- half the sole's width, from the leg's centre line
	hipSpread: number, -- sideways distance from the Hips pivot to each hip joint
	hipDepth: number, -- how far the hip joints sit below the Hips pivot
	hipForward: number, -- how far the hip joints sit behind the Hips pivot (+Z)
	habits: Habits?, -- what it does in its own way (D-094)
}

local CreaturePose = {}

CreaturePose.JOINTS = table.freeze({
	"Hips",
	"Spine",
	"Neck",
	"Head",
	"Mouth",
	"Shades",
	"Glasses",
	"LeftArm",
	"RightArm",
	"LeftLeg",
	"RightLeg",
	"Tail",
})

CreaturePose.ACTIONS = table.freeze({
	"Snap",
	"Honk",
	"Kiss",
	"StarPose",
	"Brrr",
	"BrainFreeze",
	"Blink",
	"Occhio",
	"Tiptoe",
	"PlayDead",
	"Review",
	"Mah",
	"Posters",
	"Hop",
})

-- Snap: the beak (a clapperboard) opens, holds, then slams shut. The "CIAK!"
-- sound and the chalk-dust puff fire at SNAP_SLAM_TIME.
CreaturePose.SNAP_SECONDS = 0.6
CreaturePose.SNAP_SLAM_TIME = 0.36
-- Honk: head up, beak open, wings wide. Plays on arrival.
CreaturePose.HONK_SECONDS = 1.4
-- Kiss (Stellina, served): the right glove to the puckered lips, then the
-- kiss thrown out toward you. "MUAH!", its sound and the hearts fire at
-- KISS_BLOW_TIME, as the glove leaves the lips.
CreaturePose.KISS_SECONDS = 1.2
CreaturePose.KISS_BLOW_TIME = 0.5
-- StarPose (Stellina, arrival): a red-carpet pose, a hand on the hip and
-- one up, then she peeks over her heart shades and winks (the Shades bone
-- slides down her nose: the wink is painted under them). Her lip smack and
-- "MUAH MUAH!" fire at STARPOSE_HIT_TIME, when the pose lands.
CreaturePose.STARPOSE_SECONDS = 2.6
CreaturePose.STARPOSE_HIT_TIME = 0.3
CreaturePose.STARPOSE_WINK_TIME = 0.95 -- the shades are down: the wink shows
-- The peek, at its fullest: the Shades bone's Transform is
-- CFrame.new(0, -PEEK_SLIDE, -PEEK_OUT) * CFrame.Angles(-PEEK_TILT, 0, 0),
-- the slide the v02 model's clearance test checked (D-087): 0.3 down her
-- nose, 0.15 out, the top of the frames tipped 20 degrees forward. Keep the
-- slide between 0.3 and 0.35: at 0.4 the frames touch her top lip.
CreaturePose.PEEK_SLIDE = 0.3
CreaturePose.PEEK_OUT = 0.15
CreaturePose.PEEK_TILT = math.rad(20)
-- Brrr (Glu Glu Tricheco, arrival, D-090): it walks in shivering, shoulders
-- up, teeth chattering. "BRRR!" and its snow come at BRRR_HIT_TIME.
CreaturePose.BRRR_SECONDS = 1.6
CreaturePose.BRRR_HIT_TIME = 0.2
-- BrainFreeze (Glu Glu Tricheco, served, D-090;
-- docs/creatures/TRICHECO-GAMEREADY.md): it slurps both slushies up its
-- straws, "GLU GLU!" as they're gone (FREEZE_GULP_TIME, its moment: the cups
-- crumple), its paddles fly to its temples (FREEZE_UP seconds) as the ice
-- cap freezes on, it shivers, then thaws (FREEZE_THAW_TIME) and its paddles
-- go back to the cups (FREEZE_DOWN seconds). The sheet's cues swap the cups
-- and show the cap at those times.
CreaturePose.FREEZE_SECONDS = 2.8
CreaturePose.FREEZE_GULP_TIME = 0.9
CreaturePose.FREEZE_UP = 0.3
CreaturePose.FREEZE_THAW_TIME = 2.2
CreaturePose.FREEZE_DOWN = 0.4
-- The paddles' path, the game-ready model's keys: each arm turns about one
-- axis (model axes; the left arm's here, the right arm's is its mirror
-- image), the long way round, through the middle key with the arm straight
-- out to the side (-103.8 degrees) to the key pose on the temple (-207.6).
-- The short way, +152.4 degrees, swings the paddle through the muzzle.
CreaturePose.FREEZE_ARM_AXIS = table.freeze({ 0.415, -0.408, 0.813 })
CreaturePose.FREEZE_ARM_ANGLE = math.rad(-207.6)
CreaturePose.FREEZE_HEAD_JOLT = math.rad(6) -- the head jolts back as the cold hits
CreaturePose.FREEZE_SHIVER = math.rad(2) -- then shivers, side to side
CreaturePose.FREEZE_SHIVER_HZ = 10

local function key(x: number, y: number, z: number, degrees: number): Key
	return { x = x, y = y, z = z, angle = math.rad(degrees) }
end

-- Blink (Occhio Occhio Tarsio, arrival, D-094): its 3D glasses hop on its
-- face, twice, as it walks in. The first hop's top is BLINK_HIT_TIME.
CreaturePose.BLINK_SECONDS = 0.8
CreaturePose.BLINK_HIT_TIME = 0.2
CreaturePose.BLINK_UP = 0.3 -- studs, the first hop; the second is half of it
CreaturePose.BLINK_OUT = 0.25
-- Occhio (Occhio Occhio Tarsio, served, D-094;
-- docs/creatures/TARSIO-GAMEREADY.md): "OCCHIO!", Italian for "watch out!".
-- The glasses spring off its face at you, its arms fly up, it hops, and its
-- real eyes turn out to be tiny. The glasses' key is the model's: they move
-- 0.9 to its right, 0.55 up and 1.3 out, turned 24 degrees and tipped 12.
CreaturePose.OCCHIO_SECONDS = 0.95
CreaturePose.OCCHIO_HIT_TIME = 0.12 -- the glasses are out
CreaturePose.OCCHIO_BACK_TIME = 0.68 -- they fly back...
CreaturePose.OCCHIO_LAND_TIME = 0.86 -- ...and are on its face again
CreaturePose.OCCHIO_MOVE = table.freeze({ 0.9, 0.55, -1.3 })
CreaturePose.OCCHIO_TURN = math.rad(24) -- about the up axis
CreaturePose.OCCHIO_TIP = math.rad(-12) -- then about the front one
CreaturePose.OCCHIO_ARMS = math.rad(140) -- each arm up and out
CreaturePose.OCCHIO_HOP = 0.3 -- studs
-- Tiptoe (Bu Bu Opossum, arrival, D-094): it sneaks in hunched, with a
-- glance over each shoulder.
CreaturePose.TIPTOE_SECONDS = 1.6
CreaturePose.TIPTOE_HIT_TIME = 0.3 -- the first glance
-- PlayDead (Bu Bu Opossum, served, D-094;
-- docs/creatures/OPOSSUM-GAMEREADY.md): "BU!" scares it, and it plays dead:
-- flat on its back, legs in the air, then up again as if nothing happened.
-- The sheet's cues give it its X eyes while it lies there.
CreaturePose.DEAD_SECONDS = 1.6
CreaturePose.DEAD_HIT_TIME = 0.1 -- the fright: "BU!"
CreaturePose.DEAD_DOWN_TIME = 0.38 -- it hits the floor
CreaturePose.DEAD_UP_TIME = 1.2 -- it gets up...
CreaturePose.DEAD_BACK_TIME = 1.55 -- ...and is on its feet
-- The model's play-dead key: every joint turns by the same share of its
-- turn on the way down and up.
CreaturePose.DEAD_KEYS = table.freeze({
	Hips = key(0.5598, -0.6109, 0.5598, 117.16), -- on its back, its head to its left
	Neck = key(0, 1, 0, 12),
	Head = key(0, 1, 0, 23),
	LeftArm = key(1, 0, 0, 80),
	RightArm = key(1, 0, 0, 80),
	LeftLeg = key(0.9898, -0.0866, -0.1129, 75.57),
	RightLeg = key(0.9898, 0.0866, 0.1129, 75.57),
	Tail = key(0, -1, 0, 86), -- the ticket tail flops on the floor beside it
} :: { [string]: Key })
-- How far the body has to rise at each tenth of the fall so nothing goes
-- through the floor (measured on the model, tests/Opossum.spec.luau): it
-- rolls over its round side, and at the end sinks a little onto its back.
CreaturePose.DEAD_LIFT = table.freeze({ 0, 0, 0, 0.09, 0.33, 0.52, 0.65, 0.65, 0.5, 0.23, -0.14 })
-- Review (Mah Mah Volpe, arrival, D-094): the critic studies the lobby and
-- writes something down as it walks in: "HMM...".
CreaturePose.REVIEW_SECONDS = 2.4
CreaturePose.REVIEW_HIT_TIME = 0.45 -- pencil on paper
CreaturePose.REVIEW_ARMS = math.rad(30) -- both arms forward: the pad comes up
CreaturePose.REVIEW_REACH = math.rad(24) -- the pencil's arm in, over the pad
-- Mah (Mah Mah Volpe, served, D-094; docs/creatures/VOLPE-GAMEREADY.md):
-- "MAH!", the Italian "meh". A big shrug, its notepad falls out of its paw
-- (five stars on it), then a secret sniffle into a hanky: it loved the film.
-- And back the same way. The sheet's cues drop the pad and show the hanky
-- and the wet eyes.
CreaturePose.MAH_SECONDS = 2.5
CreaturePose.MAH_HIT_TIME = 0.2 -- the shrug: "MAH!"
CreaturePose.MAH_SNIFFLE_TIME = 0.95 -- it moves on to the sniffle...
CreaturePose.MAH_SNIFFLE_SECONDS = 0.3 -- ...in this long
CreaturePose.MAH_BACK_TIME = 1.85 -- back to the shrug (the same time)...
CreaturePose.MAH_DOWN_TIME = 2.15 -- ...and from there to rest
-- The model's keys for the two poses. Its paw goes from one to the other the
-- short way round, which the maker checked: nothing crosses.
CreaturePose.MAH_SHRUG = table.freeze({
	Head = key(0.485, -0.038, -0.874, 10.3),
	Mouth = key(-1, 0, 0, 26), -- its lower jaw drops
	LeftArm = key(0.681, 0.705, 0.197, 110.6),
	RightArm = key(0.681, -0.705, -0.197, 110.6),
	Tail = key(0, -1, 0, 12),
} :: { [string]: Key })
CreaturePose.MAH_SNIFFLE = table.freeze({
	Head = key(0.919, -0.024, -0.393, 7.6),
	Mouth = key(-1, 0, 0, 5),
	LeftArm = key(0.963, -0.058, 0.262, 98.4), -- the hanky to its eye
	RightArm = key(0.681, -0.705, -0.197, 110.6),
	Tail = key(0, -1, 0, 12),
} :: { [string]: Key })

local function leaning(pitch: number, roll: number?): Lean
	return { pitch = math.rad(pitch), roll = math.rad(roll or 0) }
end

-- Posters (Hop Hop Scoiattolo, arrival, D-096;
-- docs/creatures/SCOIATTOLO-GAMEREADY.md): its wings are pull-down cinema
-- screens. It hops in, twice, and throws both of them open: "HOP HOP!".
CreaturePose.POSTERS_SECONDS = 1.4
CreaturePose.POSTERS_HIT_TIME = 0.2 -- both screens are open, at the top of the first hop
CreaturePose.POSTERS_DOWN_TIME = 1 -- its arms start on their way down
CreaturePose.POSTERS_HOP = 0.35 -- studs, each of the two hops
CreaturePose.POSTERS_HOP_SECONDS = 0.4 -- each: the second starts as the first lands
CreaturePose.POSTERS_ARMS = math.rad(55) -- each arm out, a little over level: the screen is flat
CreaturePose.POSTERS_JAW = math.rad(30) -- its lower jaw drops
-- Hop (Hop Hop Scoiattolo, served, D-096): "HOP!". It ducks, then a star
-- jump: up a stud and a half, arms, legs and screens wide open, leaning back
-- so both posters face a player's camera. It hangs there a moment, and lands
-- on its feet. The first gag that really leaves the floor. The sheet's cues
-- fire the popcorn out of its cheeks.
CreaturePose.HOP_SECONDS = 1.6
CreaturePose.HOP_DUCK_TIME = 0.25 -- it has wound up...
CreaturePose.HOP_LEAP_TIME = 0.32 -- ...and leaves the floor
CreaturePose.HOP_HIT_TIME = 0.42 -- "HOP!", four fifths of the way up
CreaturePose.HOP_TOP_TIME = 0.5 -- the star jump
CreaturePose.HOP_FALL_TIME = 1 -- it hangs there until now...
CreaturePose.HOP_LAND_TIME = 1.28 -- ...and is on the floor again
CreaturePose.HOP_UP = 1.5 -- studs
CreaturePose.HOP_HANG = 0.08 -- studs more in the middle of the hang
CreaturePose.HOP_FLUTTER = math.rad(2.5) -- its arms shake: the cloth of the screens flutters
CreaturePose.HOP_FLUTTER_HZ = 9
-- The model's keys for the three poses.
CreaturePose.HOP_DUCK = table.freeze({
	Hips = leaning(-13),
	Head = leaning(-6),
	LeftArm = leaning(-12, 11), -- its wings tucked in
	RightArm = leaning(-12, -11),
	LeftLeg = leaning(13), -- its legs stay upright
	RightLeg = leaning(13),
	Tail = leaning(8),
} :: { [string]: Lean })
CreaturePose.HOP_STAR = table.freeze({
	Hips = leaning(12),
	Head = leaning(3),
	Mouth = leaning(-30), -- a lower jaw: it drops
	LeftArm = leaning(0, -55),
	RightArm = leaning(0, 55),
	LeftLeg = leaning(-14, -20),
	RightLeg = leaning(16, 20),
	Tail = leaning(14),
} :: { [string]: Lean })
CreaturePose.HOP_LAND = table.freeze({
	Hips = leaning(-8),
	Head = leaning(2),
	Mouth = leaning(-10),
	LeftArm = leaning(0, -30),
	RightArm = leaning(0, 30),
	LeftLeg = leaning(8),
	RightLeg = leaning(8),
	Tail = leaning(12),
} :: { [string]: Lean })

local STRIDE_HZ = 1.7 -- waddle steps per second (each leg)
local LEG_SWING = 0.45 -- radians each way; the waddle is mostly in the body roll
local WADDLE_ROLL = 0.14 -- radians
local LOOK_AROUND = 0.4 -- radians each way, standing
-- How much of these a creature that `carries` something does, so the
-- walrus's straws stay in its cups and its paddles on them: small steps and
-- a small waddle, less looking around, its arms in.
local CARRY_STEP = 0.5
local CARRY_LOOK = 0.3
local CARRY_FLAP = 0.2
local SIT_LEGS = 1.35 -- radians: legs forward over the seat edge
local RUMP_LEGS = 0.15 -- on its rump: the flippers in front of it, toes a little up
local MUNCH_EVERY = 7 -- seconds between popcorn munches while seated
local MUNCH_SECONDS = 1.2
local MUNCH_MOUTH = 0.18 -- radians, at the widest (a beak: the top half lifts)
local MUNCH_HEAD = 0.05

local TAU = 2 * math.pi

function CreaturePose.newPose(): Pose
	local pose: Pose = {}
	for _, joint in CreaturePose.JOINTS do
		pose[joint] = { pitch = 0, yaw = 0, roll = 0, x = 0, y = 0, z = 0 }
	end
	return pose
end

local function reset(pose: Pose)
	for _, joint in pose do
		joint.pitch, joint.yaw, joint.roll = 0, 0, 0
		joint.x, joint.y, joint.z = 0, 0, 0
	end
end

-- How open the beak is (0 = shut, 1 = wide) `t` seconds into a Snap.
function CreaturePose.snapCurve(t: number): number
	if t < 0 or t >= CreaturePose.SNAP_SECONDS then
		return 0
	end
	if t < 0.18 then
		local u = t / 0.18
		return 1 - (1 - u) * (1 - u) -- ease out: fast start, soft stop
	end
	if t < 0.3 then
		return 1 -- hold it open: the anticipation
	end
	if t < CreaturePose.SNAP_SLAM_TIME then
		return 1 - (t - 0.3) / (CreaturePose.SNAP_SLAM_TIME - 0.3) -- slam
	end
	local u = (t - CreaturePose.SNAP_SLAM_TIME) / (CreaturePose.SNAP_SECONDS - CreaturePose.SNAP_SLAM_TIME)
	return 0.12 * math.sin(u * math.pi) -- small rebound
end

-- Strength (0 to 1) of a Honk `t` seconds in.
function CreaturePose.honkCurve(t: number): number
	if t < 0 or t >= CreaturePose.HONK_SECONDS then
		return 0
	end
	if t < 0.2 then
		return t / 0.2
	end
	if t < 1 then
		return 1
	end
	return 1 - (t - 1) / (CreaturePose.HONK_SECONDS - 1)
end

local function easeOut(u: number): number
	local v = math.clamp(u, 0, 1)
	return 1 - (1 - v) * (1 - v)
end

local function easeInOut(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

-- How far into a Kiss `t` seconds in: `lips` (0 to 1) brings the glove to
-- the puckered lips, `throw` (0 to 1) sends the kiss out. Each is 0 outside
-- the action.
function CreaturePose.kissCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.KISS_SECONDS then
		return 0, 0
	end
	if t < 0.3 then
		return easeOut(t / 0.3), 0 -- the glove to the lips
	end
	if t < 0.45 then
		return 1, 0 -- "mmm"
	end
	if t < 0.6 then
		local u = easeOut((t - 0.45) / 0.15) -- thrown: fast
		return 1 - u, u
	end
	if t < 0.85 then
		return 0, 1 -- holds it out to you
	end
	return 0, 1 - easeInOut((t - 0.85) / (CreaturePose.KISS_SECONDS - 0.85))
end

-- How far into a StarPose `t` seconds in: `pose` (0 to 1) strikes the
-- red-carpet pose, `peek` (0 to 1) slides the shades down for the wink.
function CreaturePose.starPoseCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.STARPOSE_SECONDS then
		return 0, 0
	end
	local pose: number
	if t < CreaturePose.STARPOSE_HIT_TIME then
		pose = easeOut(t / CreaturePose.STARPOSE_HIT_TIME)
	elseif t < 2.0 then
		pose = 1
	else
		pose = 1 - easeInOut((t - 2.0) / (CreaturePose.STARPOSE_SECONDS - 2.0))
	end
	-- The shades stay up for the landing, slide down from 0.7 s, are back
	-- up by 1.85 s.
	local peek = 0
	if t >= 0.7 and t < CreaturePose.STARPOSE_WINK_TIME then
		peek = easeOut((t - 0.7) / (CreaturePose.STARPOSE_WINK_TIME - 0.7))
	elseif t >= CreaturePose.STARPOSE_WINK_TIME and t < 1.6 then
		peek = 1
	elseif t >= 1.6 and t < 1.85 then
		peek = 1 - easeInOut((t - 1.6) / 0.25)
	end
	return pose, peek
end

-- Strength (0 to 1) of a Brrr `t` seconds in: the shiver comes on fast,
-- holds, and fades as it warms up.
function CreaturePose.brrrCurve(t: number): number
	if t < 0 or t >= CreaturePose.BRRR_SECONDS then
		return 0
	end
	if t < 0.15 then
		return easeOut(t / 0.15)
	end
	if t < 1.2 then
		return 1
	end
	return 1 - easeInOut((t - 1.2) / (CreaturePose.BRRR_SECONDS - 1.2))
end

-- How far into a BrainFreeze `t` seconds in: `slurp` (0 to 1) leans it into
-- its straws until the gulp, `arms` (0 at the cups, 1 on the temples) takes
-- its paddles up and back down, `shiver` (0 or 1) while it is frozen solid.
-- Each is 0 outside the action.
function CreaturePose.brainFreezeCurve(t: number): (number, number, number)
	if t < 0 or t >= CreaturePose.FREEZE_SECONDS then
		return 0, 0, 0
	end
	local gulp = CreaturePose.FREEZE_GULP_TIME
	local slurp = 0
	if t < 0.15 then
		slurp = easeOut(t / 0.15)
	elseif t < gulp - 0.1 then
		slurp = 1
	elseif t < gulp then
		slurp = 1 - easeInOut((t - (gulp - 0.1)) / 0.1) -- the last gulp
	end
	local top = gulp + CreaturePose.FREEZE_UP
	local thaw = CreaturePose.FREEZE_THAW_TIME
	local arms = 0
	if t >= gulp and t < top then
		arms = easeInOut((t - gulp) / CreaturePose.FREEZE_UP)
	elseif t >= top and t < thaw then
		arms = 1
	elseif t >= thaw then
		arms = 1 - easeInOut((t - thaw) / CreaturePose.FREEZE_DOWN)
	end
	local shiver = if t >= top and t < thaw then 1 else 0
	return slurp, arms, shiver
end

-- Goes up fast to 1 over `rise` seconds, stays there, and comes down softly
-- from `down` to `finish`. 0 outside.
local function envelope(t: number, rise: number, down: number, finish: number): number
	if t < 0 or t >= finish then
		return 0
	elseif t < rise then
		return easeOut(t / rise)
	elseif t < down then
		return 1
	end
	return 1 - easeInOut((t - down) / (finish - down))
end

-- How high the glasses are `t` seconds into a Blink: 1 at the top of the
-- first hop, 0.5 at the top of the second, 0 on its face.
function CreaturePose.blinkCurve(t: number): number
	local first = CreaturePose.BLINK_HIT_TIME * 2
	if t < 0 or t >= CreaturePose.BLINK_SECONDS then
		return 0
	elseif t < first then
		return math.sin(math.pi * t / first)
	end
	return 0.5 * math.sin(math.pi * (t - first) / (CreaturePose.BLINK_SECONDS - first))
end

-- How far into an Occhio `t` seconds in: `out` takes the glasses off its
-- face (1 = at their key, a little past it as they bounce on their springs),
-- `arms` (0 to 1) throws its arms up, `hop` (0 to 1) lifts it off the floor.
function CreaturePose.occhioCurve(t: number): (number, number, number)
	if t < 0 or t >= CreaturePose.OCCHIO_SECONDS then
		return 0, 0, 0
	end
	local hit = CreaturePose.OCCHIO_HIT_TIME
	local back, land = CreaturePose.OCCHIO_BACK_TIME, CreaturePose.OCCHIO_LAND_TIME
	local out = 0
	if t < hit then
		out = easeOut(t / hit)
	elseif t < back then
		local after = t - hit
		out = 1 + 0.14 * math.sin(after * TAU * 4.5) * math.exp(-after * 6)
	elseif t < land then
		local u = (t - back) / (land - back)
		out = 1 - u * u -- snaps back: faster and faster
	end
	local arms = envelope(t, hit, back, CreaturePose.OCCHIO_SECONDS)
	local hop = if t < 0.36 then 4 * (t / 0.36) * (1 - t / 0.36) else 0
	return out, arms, hop
end

-- How far into a Tiptoe `t` seconds in: `sneak` (0 to 1) hunches it,
-- `glance` looks over its left shoulder (1), then its right (-1).
function CreaturePose.tiptoeCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.TIPTOE_SECONDS then
		return 0, 0
	end
	local sneak = envelope(t, 0.2, 1.3, CreaturePose.TIPTOE_SECONDS)
	local glance = 0
	if t < 0.7 then
		glance = easeInOut((t - 0.1) / 0.2)
	elseif t < 0.95 then
		glance = 1 - 2 * easeInOut((t - 0.7) / 0.25) -- a quick look round to the other side
	elseif t < 1.3 then
		glance = -1
	else
		glance = -1 + easeInOut((t - 1.3) / 0.25)
	end
	return sneak, glance
end

-- How far into a PlayDead `t` seconds in: `fright` (0 to 1) makes it jump,
-- `fall` (0 on its feet, 1 on its back) topples it, with a small bounce.
function CreaturePose.playDeadCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.DEAD_SECONDS then
		return 0, 0
	end
	local hit, down = CreaturePose.DEAD_HIT_TIME, CreaturePose.DEAD_DOWN_TIME
	local up, back = CreaturePose.DEAD_UP_TIME, CreaturePose.DEAD_BACK_TIME
	local fright = if t < hit
		then easeOut(t / hit)
		elseif t < down then 1 - easeInOut((t - hit) / (down - hit))
		else 0
	local fall = 0
	if t >= hit and t < down then
		local u = (t - hit) / (down - hit)
		fall = u * u -- like anything that falls: faster and faster
	elseif t >= down and t < down + 0.14 then
		fall = 1 - 0.06 * math.sin(math.pi * (t - down) / 0.14)
	elseif t >= down and t < up then
		fall = 1
	elseif t >= up then
		fall = 1 - easeInOut((t - up) / (back - up))
	end
	return fright, fall
end

-- How far the body rises with `fall` (0 to 1) of a PlayDead done: DEAD_LIFT,
-- in straight lines between its tenths.
function CreaturePose.deadLift(fall: number): number
	local lifts = CreaturePose.DEAD_LIFT
	local at = math.clamp(fall, 0, 1) * (#lifts - 1)
	local index = math.min(math.floor(at), #lifts - 2)
	return lifts[index + 1] + (lifts[index + 2] - lifts[index + 1]) * (at - index)
end

-- How far into a Review `t` seconds in: `hold` (0 to 1) brings the pad up,
-- `write` (0 or 1) while the pencil moves, `study` (0 to 1) looks up from it.
function CreaturePose.reviewCurve(t: number): (number, number, number)
	if t < 0 or t >= CreaturePose.REVIEW_SECONDS then
		return 0, 0, 0
	end
	local hold = envelope(t, 0.35, 2.0, CreaturePose.REVIEW_SECONDS)
	local study = if t >= 0.95 and t < 1.5 then math.sin(math.pi * (t - 0.95) / 0.55) else 0
	local write = if t >= CreaturePose.REVIEW_HIT_TIME and t < 1.9 and study == 0 then 1 else 0
	return hold, write, study
end

-- How far into a Mah `t` seconds in: `shrug` (0 to 1) from rest to the
-- shrug, `sniffle` (0 to 1) from the shrug on to the sniffle.
function CreaturePose.mahCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.MAH_SECONDS then
		return 0, 0
	end
	local shrug = envelope(t, CreaturePose.MAH_HIT_TIME, CreaturePose.MAH_DOWN_TIME, CreaturePose.MAH_SECONDS)
	local start, back = CreaturePose.MAH_SNIFFLE_TIME, CreaturePose.MAH_BACK_TIME
	local move = CreaturePose.MAH_SNIFFLE_SECONDS
	local sniffle = 0
	if t >= start and t < back then
		sniffle = easeInOut((t - start) / move)
	elseif t >= back then
		sniffle = 1 - easeInOut((t - back) / move)
	end
	return shrug, sniffle
end

-- How far into a Posters `t` seconds in: `open` (0 to 1) throws its screens
-- open, `hop` (0 to 1) is how high it is in one of its two hops.
function CreaturePose.postersCurve(t: number): (number, number)
	if t < 0 or t >= CreaturePose.POSTERS_SECONDS then
		return 0, 0
	end
	local open = envelope(
		t,
		CreaturePose.POSTERS_HIT_TIME,
		CreaturePose.POSTERS_DOWN_TIME,
		CreaturePose.POSTERS_SECONDS
	)
	local each = CreaturePose.POSTERS_HOP_SECONDS
	local hop = if t < 2 * each then math.sin(math.pi * (t % each) / each) else 0
	return open, hop
end

-- How far into a Hop `t` seconds in: its share (0 to 1) of each of its three
-- key poses, the duck, the star and the landing, and how high it is, in
-- studs. The shares add up to 1 from the end of the duck to the landing.
function CreaturePose.hopCurve(t: number): (number, number, number, number)
	if t < 0 or t >= CreaturePose.HOP_SECONDS then
		return 0, 0, 0, 0
	end
	local leap, top = CreaturePose.HOP_LEAP_TIME, CreaturePose.HOP_TOP_TIME
	local fall, land = CreaturePose.HOP_FALL_TIME, CreaturePose.HOP_LAND_TIME
	if t < leap then
		return easeOut(t / CreaturePose.HOP_DUCK_TIME), 0, 0, 0 -- down, and holds it
	elseif t < top then
		local u = easeOut((t - leap) / (top - leap)) -- like a throw: fast, then slower
		return 1 - u, u, 0, CreaturePose.HOP_UP * u
	elseif t < fall then
		local hang = math.sin(math.pi * (t - top) / (fall - top))
		return 0, 1, 0, CreaturePose.HOP_UP + CreaturePose.HOP_HANG * hang
	elseif t < land then
		local u = (t - fall) / (land - fall)
		u *= u -- like anything that falls: faster and faster
		return 0, 1 - u, u, CreaturePose.HOP_UP * (1 - u)
	end
	return 0, 0, 1 - easeInOut((t - land) / (CreaturePose.HOP_SECONDS - land)), 0
end

-- Turns a joint by `angle` radians about the axis (ax, ay, az), in model
-- axes, after the turn it already has (the breath, the waddle): the
-- paddles' path to the temples, which adding to pitch, yaw and roll can't
-- follow. Rewrites its pitch, yaw and roll for that turn.
function CreaturePose.turnAbout(joint: JointPose, ax: number, ay: number, az: number, angle: number)
	local length = math.sqrt(ax * ax + ay * ay + az * az)
	if length == 0 then
		return
	end
	local x, y, z = ax / length, ay / length, az / length
	-- The turn about the axis (Rodrigues' formula).
	local c, s = math.cos(angle), math.sin(angle)
	local k = 1 - c
	local a11, a12, a13 = c + x * x * k, x * y * k - z * s, x * z * k + y * s
	local a21, a22, a23 = y * x * k + z * s, c + y * y * k, y * z * k - x * s
	local a31, a32, a33 = z * x * k - y * s, z * y * k + x * s, c + z * z * k
	-- The joint's own turn: CFrame.Angles(pitch, yaw, roll) = Rx * Ry * Rz.
	local cx, sx = math.cos(joint.pitch), math.sin(joint.pitch)
	local cy, sy = math.cos(joint.yaw), math.sin(joint.yaw)
	local cz, sz = math.cos(joint.roll), math.sin(joint.roll)
	local b11, b12, b13 = cy * cz, -cy * sz, sy
	local b21, b22, b23 = cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy
	local b31, b32, b33 = sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy
	-- The axis turn after the joint's own (A * B): the entries the angles need.
	local m11 = a11 * b11 + a12 * b21 + a13 * b31
	local m12 = a11 * b12 + a12 * b22 + a13 * b32
	local m13 = a11 * b13 + a12 * b23 + a13 * b33
	local m22 = a21 * b12 + a22 * b22 + a23 * b32
	local m23 = a21 * b13 + a22 * b23 + a23 * b33
	local m32 = a31 * b12 + a32 * b22 + a33 * b32
	local m33 = a31 * b13 + a32 * b23 + a33 * b33
	-- Back to angles: in Rx * Ry * Rz, m13 is sin(yaw).
	joint.yaw = math.asin(math.clamp(m13, -1, 1))
	if math.abs(m13) < 0.99999 then
		joint.pitch = math.atan2(-m23, m33)
		joint.roll = math.atan2(-m12, m11)
	else
		joint.pitch = math.atan2(m32, m22) -- yaw a quarter turn: one angle is enough
		joint.roll = 0
	end
end

-- Turns a joint by a turn that is `share` (0 to 1) of the way from one key to
-- another, the short way round between them, after the turn it already has.
-- Two keys about different axes can't be mixed by their angles alone.
function CreaturePose.turnBetween(joint: JointPose, from: Key, to: Key, share: number)
	-- Each key as a quaternion (w, x, y, z).
	local function quaternion(turn: Key): (number, number, number, number)
		local length = math.sqrt(turn.x * turn.x + turn.y * turn.y + turn.z * turn.z)
		local s = math.sin(turn.angle / 2) / math.max(length, 1e-9)
		return math.cos(turn.angle / 2), turn.x * s, turn.y * s, turn.z * s
	end
	local aw, ax, ay, az = quaternion(from)
	local bw, bx, by, bz = quaternion(to)
	local dot = aw * bw + ax * bx + ay * by + az * bz
	if dot < 0 then -- the same turn, the short way
		dot, bw, bx, by, bz = -dot, -bw, -bx, -by, -bz
	end
	local u = math.clamp(share, 0, 1)
	local wa, wb = 1 - u, u
	if dot < 0.9995 then
		local angle = math.acos(dot)
		wa, wb = math.sin((1 - u) * angle) / math.sin(angle), math.sin(u * angle) / math.sin(angle)
	end
	local w = aw * wa + bw * wb
	local x, y, z = ax * wa + bx * wb, ay * wa + by * wb, az * wa + bz * wb
	local sine = math.sqrt(x * x + y * y + z * z)
	if sine > 1e-9 then
		CreaturePose.turnAbout(joint, x, y, z, 2 * math.atan2(sine, w))
	end
end

-- Turns the joints of a key pose by `share` of each one's turn.
local function applyKeys(pose: Pose, keys: { [string]: Key }, share: number)
	for name, turn in keys do
		CreaturePose.turnAbout(pose[name], turn.x, turn.y, turn.z, turn.angle * share)
	end
end

-- The same for a key pose of small turns: they just add up.
local function applyLeans(pose: Pose, leans: { [string]: Lean }, share: number)
	for name, turn in leans do
		pose[name].pitch += turn.pitch * share
		pose[name].roll += turn.roll * share
	end
end

-- Fades what the looping pose does to every joint (looking around, breathing,
-- a step) to `left` of it, for a key pose that has to be exact.
local function calm(pose: Pose, left: number)
	for _, joint in pose do
		joint.pitch *= left
		joint.yaw *= left
		joint.roll *= left
		joint.x *= left
		joint.y *= left
		joint.z *= left
	end
end

-- How far below the floor the sole of a stiff leg swung forward by `swing`
-- radians reaches; negative when it stays above the floor. `rise` is how far
-- the hip joint itself moved up, for example because the body rolled toward
-- the other side. `turn` is the leg's yaw: a foot turned in or out reaches a
-- little further forward and back with its corners.
local function soleDepth(body: Body, swing: number, rise: number, turn: number): number
	local s, c = math.sin(swing), math.cos(swing)
	local corner = body.soleHalfWidth * math.abs(math.sin(turn))
	local heel = body.heelReach * math.cos(turn) + corner
	local toe = body.toeReach * math.cos(turn) + corner
	-- Swinging forward tips the heel down; swinging back tips the toe down.
	local tip = math.max(heel * s, -toe * s)
	return tip - body.legLength * (1 - c) - rise
end

-- How far a stiff leg swung forward by `swing` radians would push its sole
-- below the floor (0 if it would not). `rise` is how far the hip joint itself
-- moved up, for example because the body rolled toward the other side.
function CreaturePose.footDip(body: Body, swing: number, rise: number): number
	return math.max(0, soleDepth(body, swing, rise, 0))
end

-- Raises the body (Hips.y) just enough that neither sole is below the floor,
-- for the pose as it is now: the hips' roll and lean and each leg's swing.
-- For a pose part-way between two others (standing up from a seat), where
-- every joint blends on its own, so the lift each pose had no longer fits:
-- halfway up, the legs are still forward but the body is already low.
-- `shortfall` is how far the creature's root is below its standing height
-- (a seat holds it a little lower, and after standing up it takes a moment
-- to rise): the soles are that much lower than the pose alone says.
function CreaturePose.liftFeet(pose: Pose, body: Body, shortfall: number?)
	local roll = pose.Hips.roll
	local tilt = body.hipDepth * (1 - math.cos(roll)) - body.soleHalfWidth * math.abs(math.sin(roll))
	-- Leaning back swings both legs forward with the body, and moves the hip
	-- joints (below and behind the Hips pivot) a little down.
	local lean = pose.Hips.pitch
	local leanRise = body.hipDepth * (1 - math.cos(lean)) - body.hipForward * math.sin(lean)
	local leftRise = -body.hipSpread * math.sin(roll) + tilt + leanRise
	local rightRise = body.hipSpread * math.sin(roll) + tilt + leanRise
	local needed = math.max(
		soleDepth(body, pose.LeftLeg.pitch + lean, leftRise, pose.LeftLeg.yaw),
		soleDepth(body, pose.RightLeg.pitch + lean, rightRise, pose.RightLeg.yaw)
	) + math.max(0, shortfall or 0)
	if pose.Hips.y < needed then
		pose.Hips.y = needed
	end
end

-- The arms that carry snacks come up, and stay still (Habits.carry).
local function raiseArms(out: Pose, habits: Habits?, carrying: number)
	local turns = if habits then habits.carry else nil
	if turns == nil then
		return
	end
	for index = 1, math.min(carrying, #turns) do
		local turn = turns[index]
		local arm = out[turn.bone]
		arm.pitch, arm.yaw, arm.roll = 0, 0, 0
		CreaturePose.turnAbout(arm, turn.axis[1], turn.axis[2], turn.axis[3], math.rad(turn.degrees))
	end
end

-- Writes the looping pose for `state` at `time` seconds into `out`.
-- `walk` is 0 to 1 (how fast it moves compared to normal walking speed);
-- "Walk" at 0 is the same pose as "Idle", so the two blend without a jump.
-- `carrying` is how many snacks it holds (0 to 2; nil: none).
function CreaturePose.base(
	out: Pose,
	state: State,
	time: number,
	walk: number,
	body: Body,
	carrying: number?
): Pose
	reset(out)
	local breath = math.sin(time * 2)
	local habits = body.habits
	local armsStill = habits ~= nil and habits.armsStill == true

	-- Breathing and looking around, under every state. The chest rises and
	-- falls, not the hips, so the feet stay on the floor.
	out.Spine.pitch = 0.03 * breath
	out.Spine.y = 0.03 * (1 + breath)
	if not armsStill then
		out.LeftArm.roll = -0.04 * breath
		out.RightArm.roll = 0.04 * breath
	end
	out.Tail.yaw = 0.18 * math.sin(time * 3.2)

	if state == "Sit" then
		out.Hips.y = -body.sitDrop
		out.Hips.pitch = 0.1 -- leans back in the seat
		local legs = if body.sitDrop > 0 then SIT_LEGS else RUMP_LEGS
		out.LeftLeg.pitch = legs
		out.RightLeg.pitch = legs
		out.LeftLeg.yaw = 0.12
		out.RightLeg.yaw = -0.12
		out.Neck.pitch = -0.15
		out.Head.pitch = 0.12 -- looks up at the screen
		out.Tail.yaw = 0.08 * math.sin(time * 1.5)
		-- Munches popcorn now and then.
		local munch = time % MUNCH_EVERY
		if munch < MUNCH_SECONDS then
			local chew = math.abs(math.sin(munch * math.pi * 2.5))
			local jaw = if habits then habits.munch else nil
			out.Mouth.pitch = (if jaw then math.rad(jaw.mouth) else MUNCH_MOUTH) * chew
			out.Head.pitch += (if jaw then math.rad(jaw.head) else MUNCH_HEAD) * chew
		end
		-- What this body does to fit in a seat: its tail out of the backrest.
		local turns = if habits then habits.sit else nil
		if turns then
			for _, turn in turns do
				local axis = turn.axis
				CreaturePose.turnAbout(out[turn.bone], axis[1], axis[2], axis[3], math.rad(turn.degrees))
			end
		end
		raiseArms(out, habits, carrying or 0)
		return out
	end

	-- Idle look-around: lingers at each side (sine cubed).
	local look = math.sin(time * 0.45)
	out.Head.yaw = LOOK_AROUND * (if body.carries then CARRY_LOOK else 1) * look * look * look
	out.Head.pitch = 0.05 * math.sin(time * 0.9)
	out.Neck.pitch = 0.06 * math.sin(time * 1.1)

	if state == "Walk" then
		local w = math.clamp(walk, 0, 1)
		local phase = time * TAU * STRIDE_HZ
		local swing = math.sin(phase)
		local step = if body.carries then CARRY_STEP else 1
		local roll = WADDLE_ROLL * step * w * swing -- the waddle: the body rocks side to side
		out.LeftLeg.pitch = LEG_SWING * step * w * swing
		out.RightLeg.pitch = -LEG_SWING * step * w * swing
		out.Hips.roll = roll
		-- Stiff legs have no knees or ankles: lift the body just enough that
		-- neither sole goes through the floor. Rolling raises one hip joint,
		-- lowers the other, and tips each sole onto one edge.
		local tilt = body.hipDepth * (1 - math.cos(roll)) - body.soleHalfWidth * math.abs(math.sin(roll))
		local leftRise = -body.hipSpread * math.sin(roll) + tilt
		local rightRise = body.hipSpread * math.sin(roll) + tilt
		out.Hips.y = math.max(
			CreaturePose.footDip(body, out.LeftLeg.pitch, leftRise),
			CreaturePose.footDip(body, out.RightLeg.pitch, rightRise)
		)
		out.Spine.roll = -0.07 * w * swing
		out.Spine.pitch -= 0.08 * w -- leans into the walk
		out.Neck.pitch += 0.12 * w * math.sin(2 * phase) - 0.05 * w -- head bob
		out.Head.pitch -= 0.08 * w * math.sin(2 * phase)
		out.Head.yaw *= 1 - w -- looks ahead while walking
		if not armsStill then
			local flap = w * (0.22 + 0.1 * math.sin(2 * phase)) * (if body.carries then CARRY_FLAP else 1)
			out.RightArm.roll += flap -- wings out for balance
			out.LeftArm.roll -= flap
		end
		out.Tail.yaw = out.Tail.yaw * (1 - w) + 0.35 * w * swing -- wag turns into a sway
	end
	raiseArms(out, habits, carrying or 0)
	return out
end

-- Moves `current` toward `target` by `alpha` (0 to 1). Smooths state changes.
function CreaturePose.smooth(current: Pose, target: Pose, alpha: number)
	local a = math.clamp(alpha, 0, 1)
	for name, joint in current do
		local goal = target[name]
		if goal then
			joint.pitch += (goal.pitch - joint.pitch) * a
			joint.yaw += (goal.yaw - joint.yaw) * a
			joint.roll += (goal.roll - joint.roll) * a
			joint.x += (goal.x - joint.x) * a
			joint.y += (goal.y - joint.y) * a
			joint.z += (goal.z - joint.z) * a
		end
	end
end

-- Frame-rate independent smoothing factor: rate 10 = about 0.1 s to settle.
function CreaturePose.smoothingAlpha(dt: number, rate: number): number
	return 1 - math.exp(-rate * math.max(dt, 0))
end

-- Writes `base` plus a one-shot action into `out`. Actions are not smoothed,
-- so the slam stays snappy. Unknown or finished actions just copy `base`.
function CreaturePose.overlay(out: Pose, base: Pose, action: string?, elapsed: number): Pose
	for name, joint in base do
		local target = out[name]
		target.pitch, target.yaw, target.roll = joint.pitch, joint.yaw, joint.roll
		target.x, target.y, target.z = joint.x, joint.y, joint.z
	end

	if action == "Snap" then
		local open = CreaturePose.snapCurve(elapsed)
		if elapsed >= 0 and elapsed < CreaturePose.SNAP_SECONDS then
			out.Mouth.pitch = 0.75 * open
			out.Head.pitch += 0.15 * open -- tosses the head back as it opens
			out.Neck.pitch += 0.1 * open
			if elapsed >= CreaturePose.SNAP_SLAM_TIME then
				-- Wings flare and a little hop on the slam.
				local after = 1
					- (elapsed - CreaturePose.SNAP_SLAM_TIME)
						/ (CreaturePose.SNAP_SECONDS - CreaturePose.SNAP_SLAM_TIME)
				out.RightArm.roll += 0.45 * after
				out.LeftArm.roll -= 0.45 * after
				out.Hips.y += 0.08 * after
			end
		end
	elseif action == "Honk" then
		local strength = CreaturePose.honkCurve(elapsed)
		if strength > 0 then
			local flutter = math.sin(elapsed * 40)
			out.Neck.pitch += 0.2 * strength -- stretches up and back
			out.Head.pitch += 0.2 * strength -- beak to the sky
			out.Mouth.pitch = (0.55 + 0.08 * flutter) * strength
			local spread = (1.1 + 0.15 * math.sin(elapsed * 18)) * strength
			out.RightArm.roll += spread
			out.LeftArm.roll -= spread
			out.Hips.y += 0.15 * strength
		end
	elseif action == "Kiss" then
		local lips, throw = CreaturePose.kissCurve(elapsed)
		if lips > 0 or throw > 0 then
			-- A starfish arm is short: across and forward puts the glove to
			-- her lips, on their right half, so the pucker shows beside it;
			-- then, still forward, it swings out and the kiss flies.
			out.RightArm.roll += 1.32 * lips + 0.24 * throw
			out.RightArm.pitch += -1.15 * lips - 1.28 * throw
			out.Mouth.z -= 0.08 * lips + 0.05 * throw -- the pucker, then the "MUAH"
			out.Head.yaw *= 1 - (lips + throw) -- looks at you, not around: the glove finds the lips
			out.Head.roll += 0.12 * lips -- leans into the glove
			out.Head.pitch += 0.1 * throw -- chin up as it flies
			out.LeftArm.roll -= 0.35 * math.max(lips, throw) -- a flourish...
			out.LeftArm.pitch -= 0.45 * throw -- ...that holds her signed photo out to you
			-- A little sway with the throw; the legs stay upright under it, so
			-- her wide-set heels don't tip into the floor (the client lifts
			-- the feet for the base pose only).
			out.Hips.roll += 0.05 * throw
			out.LeftLeg.roll -= 0.05 * throw
			out.RightLeg.roll -= 0.05 * throw
			out.Hips.y += 0.04 * throw
		end
	elseif action == "StarPose" then
		local pose, peek = CreaturePose.starPoseCurve(elapsed)
		if pose > 0 or peek > 0 then
			out.Hips.roll += 0.1 * pose -- one hip out, the legs upright under it,
			out.LeftLeg.roll -= 0.1 * pose -- so her wide-set heels stay flat
			out.RightLeg.roll -= 0.1 * pose
			out.Hips.y += 0.07 * pose -- and the lower one stays out of the floor
			out.Spine.roll -= 0.12 * pose
			out.Head.yaw *= 1 - pose -- straight at the cameras
			out.Head.roll -= 0.18 * pose
			out.RightArm.roll += 0.55 * pose -- one point up: ta-da
			out.LeftArm.roll += 0.85 * pose -- the other on the hip
			-- The peek: the shades slide down her nose and tip out, her chin
			-- dips to look over them, and the wink under them shows.
			out.Shades.y -= CreaturePose.PEEK_SLIDE * peek
			out.Shades.z -= CreaturePose.PEEK_OUT * peek
			out.Shades.pitch -= CreaturePose.PEEK_TILT * peek
			out.Head.pitch -= 0.12 * peek
		end
	elseif action == "Brrr" then
		local strength = CreaturePose.brrrCurve(elapsed)
		if strength > 0 then
			-- Shoulders up to its ears, head tucked in, shaking all over, teeth chattering.
			local shake = math.sin(elapsed * TAU * 12)
			out.Spine.y += 0.12 * strength
			out.Neck.pitch -= 0.1 * strength
			out.Head.roll += 0.06 * strength * shake
			out.Spine.roll += 0.03 * strength * shake
			out.LeftArm.roll += 0.05 * strength * shake
			out.RightArm.roll += 0.05 * strength * shake
			out.Mouth.pitch += 0.06 * strength * math.abs(math.sin(elapsed * TAU * 14))
		end
	elseif action == "BrainFreeze" then
		local slurp, arms, shiver = CreaturePose.brainFreezeCurve(elapsed)
		if slurp > 0 or arms > 0 then
			-- The slurp: it leans into its straws and sucks.
			out.Spine.pitch -= 0.06 * slurp
			out.Head.pitch -= 0.08 * slurp
			out.Mouth.pitch += 0.05 * slurp * (0.5 + 0.5 * math.sin(elapsed * TAU * 5))
			-- The freeze. The paddles go to where the temples are with the
			-- head straight, so the look-around fades out first.
			if arms > 0 then
				local still = 1 - arms
				out.Head.yaw *= still
				out.Head.pitch *= still
				out.Neck.pitch *= still
				local angle = CreaturePose.FREEZE_ARM_ANGLE * arms
				local axis = CreaturePose.FREEZE_ARM_AXIS
				CreaturePose.turnAbout(out.LeftArm, axis[1], axis[2], axis[3], angle)
				CreaturePose.turnAbout(out.RightArm, axis[1], -axis[2], -axis[3], angle) -- the mirror image
				out.Head.pitch += CreaturePose.FREEZE_HEAD_JOLT * arms
			end
			if shiver > 0 then
				out.Head.yaw += CreaturePose.FREEZE_SHIVER * math.sin(
					elapsed * TAU * CreaturePose.FREEZE_SHIVER_HZ
				)
				out.Mouth.pitch += 0.04 * math.abs(math.sin(elapsed * TAU * 12)) -- chattering teeth
			end
		end
	elseif action == "Blink" then
		local hop = CreaturePose.blinkCurve(elapsed)
		if hop > 0 then
			out.Glasses.y += CreaturePose.BLINK_UP * hop
			out.Glasses.z -= CreaturePose.BLINK_OUT * hop
			out.Glasses.roll += 0.16 * hop * math.sin(elapsed * TAU * 5)
			out.Head.pitch += 0.08 * hop -- a little toss
		end
	elseif action == "Occhio" then
		local away, arms, hop = CreaturePose.occhioCurve(elapsed)
		if away ~= 0 or arms > 0 then
			local move = CreaturePose.OCCHIO_MOVE
			out.Glasses.x += move[1] * away
			out.Glasses.y += move[2] * away
			out.Glasses.z += move[3] * away
			out.Glasses.yaw += CreaturePose.OCCHIO_TURN * away
			out.Glasses.roll += CreaturePose.OCCHIO_TIP * away
			out.LeftArm.roll -= CreaturePose.OCCHIO_ARMS * arms
			out.RightArm.roll += CreaturePose.OCCHIO_ARMS * arms
			out.Head.yaw *= 1 - arms -- straight at you
			out.Head.pitch += math.rad(4) * arms
			out.Hips.y += CreaturePose.OCCHIO_HOP * hop
		end
	elseif action == "Tiptoe" then
		local sneak, glance = CreaturePose.tiptoeCurve(elapsed)
		if sneak > 0 then
			out.Spine.pitch -= 0.1 * sneak -- hunched over its popcorn
			out.Head.yaw *= 1 - sneak
			out.Neck.yaw += math.rad(12) * glance -- the glance, shared like the model's head roll
			out.Head.yaw += math.rad(23) * glance
			out.Hips.y += 0.05 * sneak * math.abs(math.sin(elapsed * TAU * 2.5)) -- quick little steps
		end
	elseif action == "PlayDead" then
		local fright, fall = CreaturePose.playDeadCurve(elapsed)
		if fright > 0 or fall > 0 then
			calm(out, 1 - fall)
			out.Hips.y += 0.16 * fright -- it jumps out of its skin
			out.Head.pitch += 0.14 * fright
			applyKeys(out, CreaturePose.DEAD_KEYS, fall)
			out.Hips.y += CreaturePose.deadLift(fall)
		end
	elseif action == "Review" then
		local hold, write, study = CreaturePose.reviewCurve(elapsed)
		if hold > 0 then
			CreaturePose.turnAbout(out.LeftArm, 1, 0, 0, CreaturePose.REVIEW_ARMS * hold)
			CreaturePose.turnAbout(out.RightArm, 1, 0, 0, CreaturePose.REVIEW_ARMS * hold)
			local scribble = write * math.sin(elapsed * TAU * 6)
			CreaturePose.turnAbout(out.RightArm, 0, 1, 0, CreaturePose.REVIEW_REACH * hold + 0.05 * scribble)
			-- Nose in its notes, then a long look round the lobby.
			out.Head.yaw *= 1 - hold
			out.Head.pitch += (-0.14 * (1 - study) + 0.06 * study) * hold
			out.Head.yaw += (0.12 * (1 - study) - 0.35 * study) * hold
			out.Head.roll -= 0.14 * study * hold
		end
	elseif action == "Mah" then
		local shrug, sniffle = CreaturePose.mahCurve(elapsed)
		if shrug > 0 then
			calm(out, 1 - shrug)
			if sniffle > 0 then
				for name, from in CreaturePose.MAH_SHRUG do
					CreaturePose.turnBetween(out[name], from, CreaturePose.MAH_SNIFFLE[name], sniffle)
				end
				-- A sob or two.
				local sob = math.abs(math.sin(elapsed * TAU * 2.2)) * sniffle
				out.Spine.y += 0.05 * sob
				out.Head.pitch += 0.04 * sob
			else
				applyKeys(out, CreaturePose.MAH_SHRUG, shrug)
			end
			out.Spine.y += 0.07 * shrug -- shoulders up
		end
	elseif action == "Posters" then
		local open, hop = CreaturePose.postersCurve(elapsed)
		if open > 0 then
			-- Its arms go to the pose whatever the walk does with them.
			local arms = CreaturePose.POSTERS_ARMS
			out.LeftArm.roll += (-arms - out.LeftArm.roll) * open
			out.RightArm.roll += (arms - out.RightArm.roll) * open
			out.Head.yaw *= 1 - open -- straight ahead
			out.Head.pitch += math.rad(3) * open
			out.Mouth.pitch -= CreaturePose.POSTERS_JAW * open
			out.Hips.y += CreaturePose.POSTERS_HOP * hop
		end
	elseif action == "Hop" then
		local duck, star, land, up = CreaturePose.hopCurve(elapsed)
		local share = duck + star + land
		if share > 0 then
			calm(out, 1 - share)
			applyLeans(out, CreaturePose.HOP_DUCK, duck)
			applyLeans(out, CreaturePose.HOP_STAR, star)
			applyLeans(out, CreaturePose.HOP_LAND, land)
			local flutter = CreaturePose.HOP_FLUTTER
				* math.sin(elapsed * TAU * CreaturePose.HOP_FLUTTER_HZ)
				* star
			out.LeftArm.roll -= flutter
			out.RightArm.roll += flutter
			out.Hips.y += up
		end
	end
	return out
end

-- How long each action lasts, and when its moment comes, in seconds after it
-- starts: its sound, its word and its burst fire then (the slam, the thrown
-- kiss, the pose landing, the walrus's last gulp).
type Timing = { seconds: number, hit: number }
local TIMINGS: { [string]: Timing } = {
	Snap = { seconds = CreaturePose.SNAP_SECONDS, hit = CreaturePose.SNAP_SLAM_TIME },
	Honk = { seconds = CreaturePose.HONK_SECONDS, hit = 0 },
	Kiss = { seconds = CreaturePose.KISS_SECONDS, hit = CreaturePose.KISS_BLOW_TIME },
	StarPose = { seconds = CreaturePose.STARPOSE_SECONDS, hit = CreaturePose.STARPOSE_HIT_TIME },
	Brrr = { seconds = CreaturePose.BRRR_SECONDS, hit = CreaturePose.BRRR_HIT_TIME },
	BrainFreeze = { seconds = CreaturePose.FREEZE_SECONDS, hit = CreaturePose.FREEZE_GULP_TIME },
	Blink = { seconds = CreaturePose.BLINK_SECONDS, hit = CreaturePose.BLINK_HIT_TIME },
	Occhio = { seconds = CreaturePose.OCCHIO_SECONDS, hit = CreaturePose.OCCHIO_HIT_TIME },
	Tiptoe = { seconds = CreaturePose.TIPTOE_SECONDS, hit = CreaturePose.TIPTOE_HIT_TIME },
	PlayDead = { seconds = CreaturePose.DEAD_SECONDS, hit = CreaturePose.DEAD_HIT_TIME },
	Review = { seconds = CreaturePose.REVIEW_SECONDS, hit = CreaturePose.REVIEW_HIT_TIME },
	Mah = { seconds = CreaturePose.MAH_SECONDS, hit = CreaturePose.MAH_HIT_TIME },
	Posters = { seconds = CreaturePose.POSTERS_SECONDS, hit = CreaturePose.POSTERS_HIT_TIME },
	Hop = { seconds = CreaturePose.HOP_SECONDS, hit = CreaturePose.HOP_HIT_TIME },
}

-- How long an action lasts, in seconds (0 for none).
function CreaturePose.actionSeconds(action: string?): number
	local timing = if action then TIMINGS[action] else nil
	return if timing then timing.seconds else 0
end

-- When an action's moment comes, in seconds after it starts (0 for none).
function CreaturePose.hitTime(action: string?): number
	local timing = if action then TIMINGS[action] else nil
	return if timing then timing.hit else 0
end

-- True for action names a client should play.
function CreaturePose.isAction(name: string): boolean
	return table.find(CreaturePose.ACTIONS, name) ~= nil
end

-- Server attribute format "Snap:7" -> "Snap", 7. Nil if malformed.
function CreaturePose.parseAction(value: unknown): (Action?, number?)
	if type(value) ~= "string" then
		return nil, nil
	end
	local name, serial = string.match(value, "^(%a+):(%d+)$")
	if name == nil or serial == nil or not CreaturePose.isAction(name) then
		return nil, nil
	end
	return name :: Action, tonumber(serial)
end

return CreaturePose
