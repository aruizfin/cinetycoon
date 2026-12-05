--!strict
-- StaffWork: how fast hired staff work (Decision D-022; docs/ECONOMY.md
-- sections 4 and 5). Pure: the server (Systems/Staff) runs it, the HUD shows
-- the same rate, and the unit tests (tests/StaffWork.spec.luau) check it.
--
-- A staff member at level L (1 = just hired) does rateBase + ratePerLevel x
-- (L - 1) jobs a minute: tickets for the cashier, popcorn for the snack
-- worker, seats for the cleaner. Their progress toward the next job grows
-- by rate / 60 every second. At 1 the next job is ready and is done as soon
-- as there is one; a staff member with nothing to do waits ready, without
-- saving up work for later (no burst of ten sales when the line comes back).

local StaffWork = {}

export type RateDef = {
	rateBase: number?,
	ratePerLevel: number?,
}

-- Jobs a minute at `level` (0 = not hired: none).
function StaffWork.rate(def: RateDef, level: number): number
	if level < 1 then
		return 0
	end
	return (def.rateBase or 0) + (def.ratePerLevel or 0) * (level - 1)
end

-- Progress after `dt` seconds of work at `ratePerMinute`, never past one
-- job ready.
function StaffWork.advance(progress: number, dt: number, ratePerMinute: number): number
	if ratePerMinute <= 0 or dt <= 0 then
		return progress
	end
	return math.min(1, progress + dt * ratePerMinute / 60)
end

-- Whether the next job is ready.
function StaffWork.ready(progress: number): boolean
	return progress >= 1
end

-- Progress after doing a job.
function StaffWork.done(progress: number): number
	return math.max(0, progress - 1)
end

-- Seconds a job takes at `ratePerMinute` (math.huge when not hired).
function StaffWork.secondsPerJob(ratePerMinute: number): number
	return if ratePerMinute > 0 then 60 / ratePerMinute else math.huge
end

return StaffWork
