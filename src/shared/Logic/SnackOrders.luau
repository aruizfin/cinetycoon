--!strict
-- SnackOrders: what each guest buys at the snack bar (Decision D-032,
-- DECIDED; docs/11-SNACK-MENU.md). Pure: no Roblox APIs and no requires, so
-- the server (BoxOffice) rolls orders with it, the Upgrades panel shows the
-- same prices, and the unit tests (tests/SnackOrders.spec.luau) check it.
--
-- The rules, for a guest who just bought a ticket:
--   1. Some aren't hungry (1 - hungryShare): no order, straight to the film.
--   2. A hungry guest craves one food, picked by its `craving` weight.
--      On your menu: they order it. Not on it: `settleShare` of them take
--      the starter item (popcorn) instead; the rest order nothing, and the
--      roll says which food they missed (the "🌭?" over their head).
--   3. A food order adds the drink (`craving` 0) with chance `drinkAddOn`,
--      once the drink is on your menu.
--   `always` (Rare, Epic and Legendary guests, and a save that never served
--   a snack) skips both coin flips: always hungry, always settles.
--
-- An item is on the menu when its upgrade's level is at least its first
-- level: 0 for the starter item, 1 for the rest. Its price is basePrice at
-- that level, plus pricePerLevel for each level above it.

local SnackOrders = {}

export type Item = {
	id: string,
	name: string,
	plural: string,
	upgrade: string, -- the Upgrades id whose level says how it sells
	craving: number,
	basePrice: number,
	pricePerLevel: number,
	starter: boolean?,
}

export type Menu = {
	hungryShare: number,
	settleShare: number,
	drinkAddOn: number,
	items: { Item },
}

-- Upgrade id -> level owned (missing = 0).
export type Levels = { [string]: number }

-- Item ids, the food first, then the drink. Empty = no snack.
export type Order = { string }

function SnackOrders.find(menu: Menu, id: string): Item?
	for _, item in menu.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

-- The level at which `item` goes on the menu.
function SnackOrders.firstLevel(item: Item): number
	return if item.starter then 0 else 1
end

-- Whether `item` is on the menu at `level`.
function SnackOrders.sells(item: Item, level: number): boolean
	return level >= SnackOrders.firstLevel(item)
end

-- What `item` sells for at `level`, or nil when it is not on the menu then.
function SnackOrders.price(item: Item, level: number): number?
	local first = SnackOrders.firstLevel(item)
	if level < first then
		return nil
	end
	return item.basePrice + item.pricePerLevel * (level - first)
end

local function levelOf(item: Item, levels: Levels): number
	return levels[item.upgrade] or 0
end

-- Whether `item` is on the menu with these upgrade levels.
function SnackOrders.onMenu(item: Item, levels: Levels): boolean
	return SnackOrders.sells(item, levelOf(item, levels))
end

-- The items on the menu, in menu order.
function SnackOrders.menuItems(menu: Menu, levels: Levels): { Item }
	local list: { Item } = {}
	for _, item in menu.items do
		if SnackOrders.onMenu(item, levels) then
			table.insert(list, item)
		end
	end
	return list
end

local function starterOf(menu: Menu): Item?
	for _, item in menu.items do
		if item.starter then
			return item
		end
	end
	return nil
end

-- The drink on the menu (the first item with craving 0), or nil.
local function drinkOf(menu: Menu, levels: Levels): Item?
	for _, item in menu.items do
		if item.craving <= 0 and SnackOrders.onMenu(item, levels) then
			return item
		end
	end
	return nil
end

local function totalCraving(menu: Menu): number
	local total = 0
	for _, item in menu.items do
		total += math.max(0, item.craving)
	end
	return total
end

-- The food a hungry guest craves, for a roll `r` in [0, 1).
local function pickCraving(menu: Menu, r: number): Item?
	local total = totalCraving(menu)
	if total <= 0 then
		return nil
	end
	local at = r * total
	local last: Item? = nil
	for _, item in menu.items do
		if item.craving > 0 then
			last = item
			if at < item.craving then
				return item
			end
			at -= item.craving
		end
	end
	return last -- r rounded up to 1
end

-- Rolls one guest's order. `nextNumber` returns a number in [0, 1) each
-- call (Random:NextNumber on the server; a fixed list in the tests).
-- Returns the order, and the food they wanted but you don't sell when that
-- is why they order nothing (nil otherwise).
function SnackOrders.roll(
	menu: Menu,
	levels: Levels,
	nextNumber: () -> number,
	always: boolean
): (Order, string?)
	local order: Order = {}
	if not always and nextNumber() >= menu.hungryShare then
		return order, nil -- not hungry: only came for the film
	end
	local craving = pickCraving(menu, nextNumber())
	if craving == nil then
		return order, nil
	end
	local food: Item? = nil
	if SnackOrders.onMenu(craving, levels) then
		food = craving
	else
		local starter = starterOf(menu)
		if
			starter
			and SnackOrders.onMenu(starter, levels)
			and (always or nextNumber() < menu.settleShare)
		then
			food = starter
		else
			return order, craving.id -- wanted it, you don't sell it
		end
	end
	table.insert(order, (food :: Item).id)
	local drink = drinkOf(menu, levels)
	if drink and nextNumber() < menu.drinkAddOn then
		table.insert(order, drink.id)
	end
	return order, nil
end

-- What an order pays before the rarity multiplier: every item at its
-- level's price. Items no longer on the menu still pay their first price.
function SnackOrders.total(menu: Menu, order: Order, levels: Levels): number
	local sum = 0
	for _, id in order do
		local item = SnackOrders.find(menu, id)
		if item then
			local first = SnackOrders.firstLevel(item)
			sum += SnackOrders.price(item, math.max(levelOf(item, levels), first)) :: number
		end
	end
	return sum
end

-- "popcorn", "hot dog + soda": the order in words, for the prompt
-- ("Serve hot dog + soda").
function SnackOrders.describe(menu: Menu, order: Order): string
	local names: { string } = {}
	for _, id in order do
		local item = SnackOrders.find(menu, id)
		table.insert(names, string.lower(if item then item.name else id))
	end
	return table.concat(names, " + ")
end

-- The share of hungry guests who crave `item` (0 for the drink).
function SnackOrders.cravingShare(menu: Menu, item: Item): number
	local total = totalCraving(menu)
	return if total > 0 then math.max(0, item.craving) / total else 0
end

-- The share of guests with a ticket who order a snack, on average, with
-- these levels (Common guests on a save that has served snacks before).
function SnackOrders.buyShare(menu: Menu, levels: Levels): number
	local starter = starterOf(menu)
	local settles = starter ~= nil and SnackOrders.onMenu(starter, levels)
	local share = 0
	for _, item in menu.items do
		if item.craving > 0 then
			local weight = SnackOrders.cravingShare(menu, item)
			if SnackOrders.onMenu(item, levels) then
				share += weight
			elseif settles then
				share += weight * menu.settleShare
			end
		end
	end
	return share * menu.hungryShare
end

-- The snack cash a guest with a ticket brings, on average, with these
-- levels (Common guests on a save that has served snacks before, like
-- buyShare): `roll`'s odds times what `total` charges, the drink included.
-- Offline earnings (D-023, Logic/OfflineEarnings) pay with it.
function SnackOrders.cashShare(menu: Menu, levels: Levels): number
	local starter = starterOf(menu)
	local settles = starter ~= nil and SnackOrders.onMenu(starter, levels)
	local drink = drinkOf(menu, levels)
	local addOn = if drink then menu.drinkAddOn * SnackOrders.total(menu, { drink.id }, levels) else 0
	local cash = 0
	for _, item in menu.items do
		if item.craving > 0 then
			local weight = SnackOrders.cravingShare(menu, item)
			if SnackOrders.onMenu(item, levels) then
				cash += weight * (SnackOrders.total(menu, { item.id }, levels) + addOn)
			elseif settles and starter then
				cash += weight * menu.settleShare * (SnackOrders.total(menu, { starter.id }, levels) + addOn)
			end
		end
	end
	return cash * menu.hungryShare
end

return SnackOrders
