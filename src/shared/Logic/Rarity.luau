--!strict
-- Pure rarity roll for guests (Decision D-010). No Roblox APIs, no requires:
-- runs in Studio and in CI tests. The SERVER rolls; the client never does.

local Rarity = {}

export type Tier = {
	id: string,
	weight: number,
	payMultiplier: number,
	announce: boolean,
}

-- Picks a tier id at random, in proportion to the weights.
-- `rng` returns a number in [0, 1), like math.random(). Tests pass a fixed one.
-- Tiers with weight 0 are never picked.
function Rarity.roll(tiers: { Tier }, rng: () -> number): string
	local total = 0
	for _, tier in tiers do
		if tier.weight > 0 then
			total += tier.weight
		end
	end
	assert(total > 0, "at least one rarity tier needs a weight above 0")

	local pick = rng() * total
	local lastEnabled: string? = nil
	for _, tier in tiers do
		if tier.weight > 0 then
			lastEnabled = tier.id
			if pick < tier.weight then
				return tier.id
			end
			pick -= tier.weight
		end
	end
	-- Only reachable through floating-point rounding when rng() is just under 1.
	return lastEnabled :: string
end

function Rarity.find(tiers: { Tier }, id: string): Tier?
	for _, tier in tiers do
		if tier.id == id then
			return tier
		end
	end
	return nil
end

-- Price multiplier for a tier id; unknown ids pay like Common (x1).
function Rarity.multiplier(tiers: { Tier }, id: string): number
	local tier = Rarity.find(tiers, id)
	return if tier then tier.payMultiplier else 1
end

return Rarity
