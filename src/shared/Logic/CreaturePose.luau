--!strict
-- Pure procedural poses for creature rigs: idle, waddle, sit, and the
-- one-shot actions their gags play (CreatureSpec.Gags): the Pellicano's
-- "Snap" (served) and "Honk" (arrival), Muah Muah Stellina's "Kiss"
-- (served) and "StarPose" (arrival, D-081). Stand-in for real Blender
-- animations (docs/creatures/PELLICANO-BLENDER-BRIEF.md).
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
export type Action = "Snap" | "Honk" | "Kiss" | "StarPose"

-- The body measurements the poses need, from CreatureSpec.body(species).
export type Body = {
	sitDrop: number, -- how far the body lowers onto a seat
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

CreaturePose.ACTIONS = table.freeze({ "Snap", "Honk", "Kiss", "StarPose" })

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

local STRIDE_HZ = 1.7 -- waddle steps per second (each leg)
local LEG_SWING = 0.45 -- radians each way; the waddle is mostly in the body roll
local WADDLE_ROLL = 0.14 -- radians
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
		out.LeftLeg.pitch = 1.35 -- legs forward over the seat edge
		out.RightLeg.pitch = 1.35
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
	out.Head.yaw = 0.4 * look * look * look
	out.Head.pitch = 0.05 * math.sin(time * 0.9)
	out.Neck.pitch = 0.06 * math.sin(time * 1.1)

	if state == "Walk" then
		local w = math.clamp(walk, 0, 1)
		local phase = time * TAU * STRIDE_HZ
		local swing = math.sin(phase)
		local roll = WADDLE_ROLL * w * swing -- the waddle: the body rocks side to side
		out.LeftLeg.pitch = LEG_SWING * w * swing
		out.RightLeg.pitch = -LEG_SWING * w * swing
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
		local flap = w * (0.22 + 0.1 * math.sin(2 * phase))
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
	end
	return 0
end

-- When an action's moment comes, in seconds after it starts: its sound, its
-- word and its burst fire then (the slam, the thrown kiss, the pose landing).
function CreaturePose.hitTime(action: string?): number
	if action == "Snap" then
		return CreaturePose.SNAP_SLAM_TIME
	elseif action == "Kiss" then
		return CreaturePose.KISS_BLOW_TIME
	elseif action == "StarPose" then
		return CreaturePose.STARPOSE_HIT_TIME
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
