--!strict
-- Pure session-lock rules for player saves. The DataStore code in
-- server/Systems/PlayerData asks these functions what to do, which keeps the
-- dangerous logic small and unit tested.
--
-- A lock says "server <jobId> owns this player's data, last confirmed at <time>".
-- Only one server may own a save at a time, otherwise a player who hops servers
-- quickly can duplicate or wipe progress.

local SessionLock = {}

export type Lock = {
	jobId: string,
	time: number, -- os.time() when the owner last refreshed the lock
}

-- True when another live server owns the save, so we must NOT load it.
-- A lock older than `staleAfter` seconds is treated as abandoned (its server
-- crashed), and can be taken over.
function SessionLock.isHeldByOther(lock: Lock?, myJobId: string, now: number, staleAfter: number): boolean
	if lock == nil then
		return false
	end
	if lock.jobId == myJobId then
		return false
	end
	return now - lock.time < staleAfter
end

function SessionLock.make(myJobId: string, now: number): Lock
	return { jobId = myJobId, time = now }
end

-- When saving, we may only write if we still own the lock (or nobody does).
-- If another server took over, writing would overwrite newer progress.
function SessionLock.canWrite(lock: Lock?, myJobId: string): boolean
	return lock == nil or lock.jobId == myJobId
end

return SessionLock
