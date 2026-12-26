--!strict
-- StaffWork: how fast hired staff work (Decision D-022; docs/ECONOMY.md
-- sections 4 and 5). Pure: the server (Systems/Staff) runs it, the HUD shows
-- the same rate, and the unit tests (tests/StaffWork.spec.luau) check it.
--
-- A staff member at level L (1 = just hired) does rates[L] jobs a minute
-- (Config.Upgrades: one number per level; D-068): tickets for the cashier,
-- snack orders for the snack worker, seats for the cleaner. Their progress
-- toward the next job grows by rate / 60 every second. At 1 the next job is
-- ready and is done as soon as there is one; the time past 1 counts toward
-- the job after it, so the rate the HUD shows is the rate they work at,
-- however long a server tick is. A staff member with nothing to do waits
-- ready (idle), without saving up work for later (no burst of ten sales
-- when the line comes back). Walking to the next job is not nothing to do:
-- the time counts, up to one job more (`onTheWay`).

local StaffWork = {}

local MAX_PROGRESS = 2 -- one job ready and one more banked, at most

export type RateDef = {
	rates: { number }?, -- jobs a minute at levels 1, 2, 3 ... (nil: not staff)
	walkSpeeds: { number }?, -- studs a second at levels 1, 2, 3 ... (nil: `default` at every level)
}

-- Jobs a minute at `level` (0 = not hired: none). A level past the end of
-- the list works at the last rate in it.
function StaffWork.rate(def: RateDef, level: number): number
	local rates = def.rates
	if level < 1 or rates == nil or #rates == 0 then
		return 0
	end
	return rates[math.min(math.floor(level), #rates)]
end

-- Studs a second a staff member walks at `level` (D-072: the cleaner walks
-- faster from level 6). `default` when the role has no list (the Cashier and
-- Snack Worker stand at their counters) or nobody is hired; a level past the
-- end of the list walks at the last speed in it.
function StaffWork.walkSpeed(def: RateDef, level: number, default: number): number
	local speeds = def.walkSpeeds
	if level < 1 or speeds == nil or #speeds == 0 then
		return default
	end
	return speeds[math.min(math.floor(level), #speeds)]
end

-- Progress after `dt` seconds of work at `ratePerMinute`. It can pass 1
-- (a job is ready, and the time past it counts toward the next), but never
-- 2: a long server hitch banks at most one job more.
function StaffWork.advance(progress: number, dt: number, ratePerMinute: number): number
	if ratePerMinute <= 0 or dt <= 0 then
		return progress
	end
	return math.min(MAX_PROGRESS, progress + dt * ratePerMinute / 60)
end

-- Whether the next job is ready.
function StaffWork.ready(progress: number): boolean
	return progress >= 1
end

-- Progress after doing a job: what was past it counts toward the next.
function StaffWork.done(progress: number): number
	return math.max(0, progress - 1)
end

-- Progress when the next job was ready but there was nothing to do (an
-- empty line, SOLD OUT, no trash): they wait ready and save nothing up.
function StaffWork.idle(progress: number): number
	return math.min(1, progress)
end

-- Progress when the next job is ready but they are still walking to it: it
-- grows on, up to one more job, which they do right after this one. So one
-- long walk (another room, 3 s) is made up for along the next row, and the
-- Cleaner gets closer to the pace on their card. Until D-095 a walk longer
-- than a job was lost: in a 4-screen cinema a level 7 Cleaner cleaned 48 to
-- 51 of its 58 seats a minute (playtest 2026-12-25, round 4 run 3).
function StaffWork.onTheWay(progress: number): number
	return math.min(MAX_PROGRESS, progress)
end

-- Seconds a job takes at `ratePerMinute` (math.huge when not hired).
function StaffWork.secondsPerJob(ratePerMinute: number): number
	return if ratePerMinute > 0 then 60 / ratePerMinute else math.huge
end

return StaffWork
