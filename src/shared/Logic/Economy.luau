--!strict
-- Pure economy math. No Roblox APIs and no requires, so it runs in Studio,
-- on the client (to display prices) and in CI unit tests.
-- Every function takes the numbers it needs as arguments.

local Economy = {}

export type PriceParams = {
	basePrice: number,
	pricePerLevel: number,
}

export type CostParams = {
	baseCost: number,
	costGrowth: number,
	maxLevel: number,
}

-- Price of one sale (ticket or snack) at a given upgrade level (0 = not upgraded).
function Economy.salePrice(level: number, params: PriceParams): number
	assert(level >= 0, "level must be >= 0")
	return params.basePrice + params.pricePerLevel * level
end

-- Cost to buy the NEXT level when `ownedLevel` levels are already owned.
-- Returns nil when the upgrade is already maxed.
function Economy.upgradeCost(ownedLevel: number, params: CostParams): number?
	assert(ownedLevel >= 0, "ownedLevel must be >= 0")
	if ownedLevel >= params.maxLevel then
		return nil
	end
	return math.floor(params.baseCost * params.costGrowth ^ ownedLevel + 0.5)
end

-- Adds money safely: rejects NaN, infinity and negative amounts, and caps the
-- balance so a bug can never produce absurd numbers that break saving or UI.
Economy.MAX_CASH = 1e15

function Economy.addCash(balance: number, amount: number): number
	if amount ~= amount or amount < 0 or amount == math.huge then
		error(`invalid cash amount: {amount}`)
	end
	return math.min(balance + amount, Economy.MAX_CASH)
end

-- Returns (true, newBalance) when affordable, otherwise (false, balance).
function Economy.trySpend(balance: number, cost: number): (boolean, number)
	if cost ~= cost or cost < 0 or cost == math.huge then
		return false, balance
	end
	if balance < cost then
		return false, balance
	end
	return true, balance - cost
end

return Economy
