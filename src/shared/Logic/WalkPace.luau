--!strict
-- WalkPace: which of Roblox's default R15 strides (its walk or its run) a
-- walker shows, and how fast it plays, so the feet keep pace with the ground
-- instead of sliding over it. Pure: StaffAnimationController (staff) and
-- GuestNpcs (guests) play it, and the unit tests (tests/WalkPace.spec.luau)
-- check it.
--
-- How much ground each stride covers was measured in Studio with a foot
-- probe (docs/testing/PR-074-staff-stride.md). Per 2 studs of hip height,
-- Roblox's walk (507777826) covers 12.6 to 13.1 studs a second at 1x on
-- four rigs, and its run (507767714) 13.2: both about 12.8, the number
-- Roblox's Animate script uses for its run (a player's run plays at speed /
-- 16 x 1.25). That script counts only 6.4 for a walk, which does not fit
-- this walk. Played at 1x, staff at 16 to 24 studs a second (D-072) slid
-- 12% to 43% of the ground and guests at 10 stepped 40% ahead of it. Here
-- each walker's stride plays as fast as its body moves. Staff take the
-- run, as a player's own avatar does from 9.6 studs a second: 1.25x at 16,
-- 1.875x at 24. Guests keep the walk (a stroll suits them), calmer than
-- before: about 0.7x at 10 studs a second.

local WalkPace = {}

export type Stride = "walk" | "run"

WalkPace.WALK_SPEED = 12.8 -- studs a second Roblox's walk covers at 1x (measured 12.6 to 13.1)
WalkPace.RUN_SPEED = 12.8 -- studs a second Roblox's run covers at 1x (measured 13.2)
WalkPace.HIP_HEIGHT = 2 -- the hip height those speeds are for

-- From here a player's own avatar shows more run than walk: Roblox's
-- Animate blends from its walk at 6.4 studs a second to its run at 12.8.
local SWITCH_SPEED = 9.6
local MIN_PLAYBACK = 0.25 -- the slowest a stride plays: slower, the legs look stuck
local MAX_PLAYBACK = 3 -- the fastest: faster, the legs blur
local MIN_SCALE = 0.25 -- a rig shorter than this counts as this

local function scaleOf(heightScale: number): number
	if heightScale ~= heightScale then
		return 1 -- not a number: as Roblox made it
	end
	return math.max(heightScale, MIN_SCALE)
end

-- How much further a rig's stride reaches than one with a hip height of 2:
-- legs twice as long cover twice the ground each step.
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
