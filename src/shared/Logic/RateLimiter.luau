--!strict
-- Pure per-key cooldown. Used on the server to stop exploiters (or autoclickers)
-- from spamming remotes and prompts. Time is passed in, so tests are exact.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: {
		cooldown: number,
		last: { [any]: number },
	},
	RateLimiter
))

function RateLimiter.new(cooldownSeconds: number): RateLimiter
	return setmetatable({ cooldown = cooldownSeconds, last = {} }, RateLimiter)
end

-- Returns true and records the call if `key` is off cooldown at time `now`.
function RateLimiter.allow(self: RateLimiter, key: any, now: number): boolean
	local previous = self.last[key]
	if previous ~= nil and now - previous < self.cooldown then
		return false
	end
	self.last[key] = now
	return true
end

-- Call when a player leaves so the table does not grow forever.
function RateLimiter.forget(self: RateLimiter, key: any)
	self.last[key] = nil
end

return RateLimiter
