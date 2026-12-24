--!strict
-- WalkPace: which of Roblox's default R15 strides (its walk or its run) a
-- walker shows, and how fast it plays, so the feet keep pace with the ground
-- instead of sliding over it. Pure: StaffAnimationController (staff) and
-- GuestNpcs (guests) play it, and the unit tests (tests/WalkPace.spec.luau)
-- check it.
--
-- Roblox's own Animate script makes its walk (507777826) cover 6.4 studs a
-- second at 1x and its run (507767714) 12.8, on a rig with a hip height of
-- 2 (its WALK_SPEED, RUN_SPEED and HumanoidHipHeight), and speeds each up
-- with the body. Staff walk at 16 to 24 studs a second (D-072): played at
-- 1x, the walk covered 6.4 of them and the feet slid over the rest. Here a
-- walker takes the stride Roblox's blend shows more of at its speed (the run
-- from 9.6 studs a second) and plays it as fast as the body moves: a cleaner
-- at 16 runs at 1.25x and one at 24 at 1.875x, as a player's own avatar does
-- at the same speed. Guests keep the walk (a stroll suits them better than a
-- run) and play it as fast as they walk: 1.5625x at 10 studs a second.

local WalkPace = {}

export type Stride = "walk" | "run"

WalkPace.WALK_SPEED = 6.4 -- studs a second Roblox's walk covers at 1x
WalkPace.RUN_SPEED = 12.8 -- studs a second Roblox's run covers at 1x
WalkPace.HIP_HEIGHT = 2 -- the hip height those speeds are for

local SWITCH_SPEED = 9.6 -- halfway between: from here Roblox's blend shows more of the run
local MIN_PLAYBACK = 0.25 -- the slowest a stride plays: slower, the legs look stuck
local MAX_PLAYBACK = 3 -- the fastest: faster, the legs blur
local MIN_SCALE = 0.25 -- a rig shorter than this counts as this

local function scaleOf(heightScale: number): number
	if heightScale ~= heightScale then
		return 1 -- not a number: as Roblox made it
	end
	return math.max(heightScale, MIN_SCALE)
end

-- How much further a rig's stride reaches than the one Roblox's speeds are
-- for: legs twice as long cover twice the ground each step.
function WalkPace.heightScale(hipHeight: number): number
	return scaleOf(hipHeight / WalkPace.HIP_HEIGHT)
end

-- The stride a walker moving `speed` studs a second shows.
function WalkPace.stride(speed: number, heightScale: number): Stride
	return if speed / scaleOf(heightScale) >= SWITCH_SPEED then "run" else "walk"
end

-- How fast `stride` plays (1 = as made) so its feet keep pace with a body
-- moving `speed` studs a second.
function WalkPace.playback(stride: Stride, speed: number, heightScale: number): number
	if speed ~= speed or speed <= 0 then
		return MIN_PLAYBACK
	end
	local covers = if stride == "run" then WalkPace.RUN_SPEED else WalkPace.WALK_SPEED
	return math.clamp(speed / (covers * scaleOf(heightScale)), MIN_PLAYBACK, MAX_PLAYBACK)
end

return WalkPace
