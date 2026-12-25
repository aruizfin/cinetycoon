--!strict
-- Pure procedural poses for creature rigs: idle, waddle, sit, and the
-- one-shot actions their gags play (CreatureSpec.Gags): the Pellicano's
-- "Snap" (served) and "Honk" (arrival), Muah Muah Stellina's "Kiss"
-- (served) and "StarPose" (arrival, D-081), Glu Glu Tricheco's
-- "BrainFreeze" (served) and "Brrr" (arrival, D-090). Stand-in for real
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
export type Action = "Snap" | "Honk" | "Kiss" | "StarPose" | "Brrr" | "BrainFreeze"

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
}

local CreaturePose = {}

CreaturePose.JOINTS = table.freeze({
	"Hips",
	"Spine",
	"Neck",
	"Head",
	"Mouth",
	"Shades",
	"LeftArm",
	"RightArm",
	"LeftLeg",
	"RightLeg",
	"Tail",
})

CreaturePose.ACTIONS = table.freeze({ "Snap", "Honk", "Kiss", "StarPose", "Brrr", "BrainFreeze" })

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

-- Writes the looping pose for `state` at `time` seconds into `out`.
-- `walk` is 0 to 1 (how fast it moves compared to normal walking speed);
-- "Walk" at 0 is the same pose as "Idle", so the two blend without a jump.
function CreaturePose.base(out: Pose, state: State, time: number, walk: number, body: Body): Pose
	reset(out)
	local breath = math.sin(time * 2)

	-- Breathing and looking around, under every state. The chest rises and
	-- falls, not the hips, so the feet stay on the floor.
	out.Spine.pitch = 0.03 * breath
	out.Spine.y = 0.03 * (1 + breath)
	out.LeftArm.roll = -0.04 * breath
	out.RightArm.roll = 0.04 * breath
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
			out.Mouth.pitch = 0.18 * chew
			out.Head.pitch += 0.05 * chew
		end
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
		local flap = w * (0.22 + 0.1 * math.sin(2 * phase)) * (if body.carries then CARRY_FLAP else 1)
		out.RightArm.roll += flap -- wings out for balance
		out.LeftArm.roll -= flap
		out.Tail.yaw = out.Tail.yaw * (1 - w) + 0.35 * w * swing -- wag turns into a sway
	end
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
	end
	return out
end

-- How long an action lasts, in seconds (0 for none).
function CreaturePose.actionSeconds(action: string?): number
	if action == "Snap" then
		return CreaturePose.SNAP_SECONDS
	elseif action == "Honk" then
		return CreaturePose.HONK_SECONDS
	elseif action == "Kiss" then
		return CreaturePose.KISS_SECONDS
	elseif action == "StarPose" then
		return CreaturePose.STARPOSE_SECONDS
	elseif action == "Brrr" then
		return CreaturePose.BRRR_SECONDS
	elseif action == "BrainFreeze" then
		return CreaturePose.FREEZE_SECONDS
	end
	return 0
end

-- When an action's moment comes, in seconds after it starts: its sound, its
-- word and its burst fire then (the slam, the thrown kiss, the pose landing,
-- the walrus's last gulp).
function CreaturePose.hitTime(action: string?): number
	if action == "Snap" then
		return CreaturePose.SNAP_SLAM_TIME
	elseif action == "Kiss" then
		return CreaturePose.KISS_BLOW_TIME
	elseif action == "StarPose" then
		return CreaturePose.STARPOSE_HIT_TIME
	elseif action == "Brrr" then
		return CreaturePose.BRRR_HIT_TIME
	elseif action == "BrainFreeze" then
		return CreaturePose.FREEZE_GULP_TIME
	end
	return 0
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
