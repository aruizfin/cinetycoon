--!strict
-- Pure rules for how the red carpet in front of a cinema comes and goes on a
-- player's screen, and for the fans behind its ropes (D-103, "Catch it on
-- camera"; docs/36-STAR-PHOTOS.md). RedCarpetController moves the parts. No
-- Roblox APIs: runs in CI tests.
--
-- It pops up out of the street, from the wall to the camera: the wall jumps
-- up, the carpet rolls out of it, one post after another stands up beside it
-- with its rope, the lights come on and the fans arrive. When the star has
-- walked off, all of it goes the other way round.
--
-- Places are in the carpet's own frame (shared/RedCarpet): the star's mark is
-- 0, the camera stands at -Z and the wall at +Z. The star comes round the
-- wall from +X, so no fan stands in that corner.

local CarpetShow = {}

-- What moves together. A "light" is a studio light or the camera on its
-- tripod; the "mark" is the gold star on the floor.
export type Kind = "wall" | "carpet" | "light" | "post" | "rope" | "mark" | "fan"

type Beat = {
	from: number, -- seconds: the first of its kind starts
	gap: number, -- seconds: and each one after it, this much later
	seconds: number, -- how long one takes
	bounces: boolean, -- it jumps a little too high, then settles
}

local UP: { [Kind]: Beat } = {
	wall = { from = 0, gap = 0, seconds = 0.55, bounces = true },
	carpet = { from = 0.3, gap = 0, seconds = 0.6, bounces = false },
	light = { from = 0.35, gap = 0.08, seconds = 0.5, bounces = true },
	post = { from = 0.4, gap = 0.07, seconds = 0.35, bounces = true },
	rope = { from = 0.62, gap = 0.07, seconds = 0.25, bounces = false },
	fan = { from = 0.7, gap = 0.07, seconds = 0.4, bounces = true },
	mark = { from = 0.95, gap = 0, seconds = 0.25, bounces = false },
}
-- The star is off the carpet about a second after its last pose, so nothing
-- it walks over or past goes before that.
local DOWN: { [Kind]: Beat } = {
	mark = { from = 0.3, gap = 0, seconds = 0.3, bounces = false },
	fan = { from = 0.8, gap = 0.05, seconds = 0.35, bounces = false },
	rope = { from = 1, gap = 0.05, seconds = 0.2, bounces = false },
	post = { from = 1.1, gap = 0.05, seconds = 0.3, bounces = false },
	light = { from = 1.2, gap = 0.05, seconds = 0.4, bounces = false },
	carpet = { from = 1.3, gap = 0, seconds = 0.5, bounces = false },
	wall = { from = 1.7, gap = 0, seconds = 0.45, bounces = false },
}

local OVERSHOOT = 1.4 -- how far past its place a jump goes: about 8% of the way

CarpetShow.UP_SECONDS = 2.1 -- everything stands
CarpetShow.DOWN_SECONDS = 2.3 -- everything is gone: the server keeps the carpet longer than this
CarpetShow.LIGHTS_ON = 1 -- seconds: the studio lights come on
CarpetShow.LIGHTS_OFF = 0.3 -- seconds after the star has gone

-- How much of a thing is there `t` seconds into the show: 0 is nothing (still
-- under the street, or not unrolled), 1 is in its place; a jump goes a little
-- past 1 before it settles. `order` counts the things of a kind from the first
-- to move (0). `leaving`: the show the other way round.
function CarpetShow.share(kind: Kind, order: number, t: number, leaving: boolean): number
	local beat = (if leaving then DOWN else UP)[kind]
	local x = math.clamp((t - beat.from - beat.gap * order) / beat.seconds, 0, 1)
	if leaving then
		return 1 - x * x
	elseif beat.bounces then
		local back = x - 1
		return 1 + (OVERSHOOT + 1) * back ^ 3 + OVERSHOOT * back ^ 2
	end
	return 1 - (1 - x) ^ 2
end

-- THE FANS -------------------------------------------------------------------

export type FanKind = "phone" | "cheer" | "sign"

export type Fan = {
	x: number,
	z: number,
	kind: FanKind,
	phase: number, -- radians: no two of them jump together
	pace: number, -- jumps a second
	hop: number, -- studs, at their wildest
}

-- Where they stand and what they do, the ones the photo shows first: beside
-- the star, either side. On the star's way in (+X) they stand nearer to the
-- camera. The signs are where the photo shows all of them, and whoever stands
-- close to the camera keeps their arms out of it.
local SPOTS: { { x: number, z: number, kind: FanKind } } = {
	{ x = -6.6, z = -0.6, kind = "phone" },
	{ x = 6.7, z = -4.5, kind = "sign" },
	{ x = -8.9, z = 0.9, kind = "sign" },
	{ x = -6.7, z = -3.4, kind = "cheer" },
	{ x = 6.6, z = -7.2, kind = "phone" },
	{ x = 9, z = -4.9, kind = "cheer" },
	{ x = -9, z = -2.3, kind = "phone" },
	{ x = 8.8, z = -7.6, kind = "cheer" },
	{ x = -6.6, z = -6.3, kind = "phone" },
	{ x = -8.9, z = -5.4, kind = "cheer" },
	{ x = 6.7, z = -10.1, kind = "phone" },
	{ x = -6.8, z = -9.2, kind = "phone" },
}

CarpetShow.FANS = #SPOTS
CarpetShow.FEW_FANS = 6 -- with Effects: Low

local TAU = 2 * math.pi

-- The first `count` fans. `roll` gives numbers from 0 to 1 (Random).
function CarpetShow.fans(count: number, roll: () -> number): { Fan }
	local fans: { Fan } = {}
	for index = 1, math.min(count, #SPOTS) do
		local spot = SPOTS[index]
		local fan: Fan = {
			x = spot.x,
			z = spot.z,
			kind = spot.kind,
			phase = roll() * TAU,
			pace = 1.5 + 0.7 * roll(),
			hop = 0.7 + 0.5 * roll(),
		}
		table.insert(fans, fan)
	end
	return fans
end

export type Pose = {
	hop: number, -- studs off the ground
	left: number, -- radians each arm is up, forward from hanging straight down
	right: number,
}

-- What a fan does at `t`. `wild` is how excited they are: 0 while they wait,
-- 1 as the star makes its big move.
function CarpetShow.pose(fan: Fan, t: number, wild: number): Pose
	local beat = math.sin(math.pi * fan.pace * t + fan.phase)
	local sway = math.sin(2.2 * t + fan.phase)
	local hop = fan.hop * math.abs(beat) * (0.12 + 0.88 * wild)
	if fan.kind == "phone" then
		-- The phone stays on the star; the other arm goes up when it moves.
		return { hop = hop * 0.6, left = 0.2 + 2.3 * wild + 0.1 * sway, right = 1.72 + 0.05 * sway }
	elseif fan.kind == "sign" then
		return { hop = hop, left = 2.75 + 0.04 * sway, right = 2.75 + 0.04 * sway }
	end
	local swing = (0.16 + 0.3 * wild) * math.sin(TAU * fan.pace * t + fan.phase)
	return { hop = hop, left = 2.35 + swing, right = 2.35 - swing }
end

-- How wild they are, `since` seconds after the star began its big move (nil:
-- it has made none yet).
function CarpetShow.wild(since: number?): number
	if since == nil or since < 0 then
		return 0
	end
	-- They need a moment to see it, and calm down over the next seconds.
	return math.clamp(since / 0.3, 0, 1) * math.clamp((3 - since) / 1.4, 0, 1)
end

-- FLASHES ----------------------------------------------------------------------

-- Never three in a second, whoever's: a photo's own flash included.
CarpetShow.SAFE_GAP = 0.36

local CALM_GAP = { 0.7, 1.6 }
local WILD_GAP = { 0.4, 0.7 }

-- When the next flash in the crowd comes, after one at `now`.
function CarpetShow.nextFlash(now: number, wild: number, roll: () -> number): number
	local gap = if wild > 0.3 then WILD_GAP else CALM_GAP
	return now + math.max(gap[1] + (gap[2] - gap[1]) * roll(), CarpetShow.SAFE_GAP)
end

return CarpetShow
