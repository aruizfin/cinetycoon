--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local SnackOrders = require("../src/shared/Logic/SnackOrders")

-- The same menu as Config.SnackMenu (Config itself needs Roblox types; the
-- last test checks the two agree).
local MENU: SnackOrders.Menu = {
	hungryShare = 0.75,
	settleShare = 0.5,
	drinkAddOn = 0.5,
	items = {
		{
			id = "Popcorn",
			name = "Popcorn",
			plural = "popcorn",
			upgrade = "PopcornMachine",
			craving = 50,
			basePrice = 3,
			pricePerLevel = 1,
			starter = true,
		},
		{
			id = "Soda",
			name = "Soda",
			plural = "sodas",
			upgrade = "Soda",
			craving = 0,
			basePrice = 4,
			pricePerLevel = 1,
		},
		{
			id = "HotDog",
			name = "Hot Dog",
			plural = "hot dogs",
			upgrade = "HotDog",
			craving = 24,
			basePrice = 14,
			pricePerLevel = 2,
		},
		{
			id = "Nachos",
			name = "Nachos",
			plural = "nachos",
			upgrade = "Nachos",
			craving = 16,
			basePrice = 20,
			pricePerLevel = 3,
		},
		{
			id = "Wings",
			name = "Wings",
			plural = "wings",
			upgrade = "Wings",
			craving = 10,
			basePrice = 32,
			pricePerLevel = 5,
		},
	},
}

-- Hands out the given numbers in order (and fails the test if it runs out).
local function numbers(list: { number }): () -> number
	local index = 0
	return function(): number
		index += 1
		local value = list[index]
		assert(value ~= nil, `the roll asked for number {index}, the test gave {#list}`)
		return value
	end
end

-- A small seeded generator, so the share tests give the same result every run.
local function seeded(seed: number): () -> number
	local state = seed
	return function(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function item(id: string): SnackOrders.Item
	return SnackOrders.find(MENU, id) :: SnackOrders.Item
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("prices", function()
		it("sells popcorn from level 0, $3 plus $1 a level", function()
			expect(SnackOrders.price(item("Popcorn"), 0)).toBe(3)
			expect(SnackOrders.price(item("Popcorn"), 2)).toBe(5)
			expect(SnackOrders.price(item("Popcorn"), 10)).toBe(13)
		end)
		it("sells the other items from level 1 only", function()
			expect(SnackOrders.price(item("HotDog"), 0)).toBeNil()
			expect(SnackOrders.price(item("HotDog"), 1)).toBe(14)
			expect(SnackOrders.price(item("HotDog"), 5)).toBe(22)
			expect(SnackOrders.price(item("Wings"), 1)).toBe(32)
			expect(SnackOrders.price(item("Wings"), 5)).toBe(52)
		end)
		it("lists the menu from the upgrade levels", function()
			local function ids(levels: SnackOrders.Levels): string
				local list = {}
				for _, entry in SnackOrders.menuItems(MENU, levels) do
					table.insert(list, entry.id)
				end
				return table.concat(list, ",")
			end
			expect(ids({})).toBe("Popcorn")
			expect(ids({ HotDog = 1, Soda = 3 })).toBe("Popcorn,Soda,HotDog")
		end)
		it("totals an order at each item's level", function()
			local levels = { PopcornMachine = 2, Soda = 1, HotDog = 3 }
			expect(SnackOrders.total(MENU, { "Popcorn", "Soda" }, levels)).toBe(9)
			expect(SnackOrders.total(MENU, { "HotDog", "Soda" }, levels)).toBe(22)
			expect(SnackOrders.total(MENU, {}, levels)).toBe(0)
		end)
		it("still pays for an item no longer on the menu (at its first price)", function()
			expect(SnackOrders.total(MENU, { "Nachos" }, {})).toBe(20)
		end)
		it("says an order in words", function()
			expect(SnackOrders.describe(MENU, { "Popcorn" })).toBe("popcorn")
			expect(SnackOrders.describe(MENU, { "HotDog", "Soda" })).toBe("hot dog + soda")
		end)
	end)

	describe("roll", function()
		it("orders nothing for a guest who isn't hungry", function()
			local order, missed = SnackOrders.roll(MENU, {}, numbers({ 0.75 }), false)
			expect(#order).toBe(0)
			expect(missed).toBeNil()
		end)
		it("picks the craving by weight: popcorn 50, hot dog 24, nachos 16, wings 10", function()
			local all = { Soda = 0, HotDog = 1, Nachos = 1, Wings = 1 }
			local function craving(r: number): string
				local order = SnackOrders.roll(MENU, all, numbers({ 0, r }), false)
				return order[1]
			end
			expect(craving(0)).toBe("Popcorn")
			expect(craving(0.4999)).toBe("Popcorn")
			expect(craving(0.5)).toBe("HotDog")
			expect(craving(0.7399)).toBe("HotDog")
			expect(craving(0.74)).toBe("Nachos")
			expect(craving(0.9)).toBe("Wings")
			expect(craving(0.9999)).toBe("Wings")
		end)
		it("orders the craving when you sell it", function()
			local order, missed = SnackOrders.roll(MENU, { HotDog = 1 }, numbers({ 0.1, 0.6 }), false)
			expect(order).toEqual({ "HotDog" })
			expect(missed).toBeNil()
		end)
		it("takes popcorn instead for half of the cravings you don't sell", function()
			local order, missed = SnackOrders.roll(MENU, {}, numbers({ 0.1, 0.6, 0.49 }), false)
			expect(order).toEqual({ "Popcorn" })
			expect(missed).toBeNil()
		end)
		it("orders nothing and says what was missed for the other half", function()
			local order, missed = SnackOrders.roll(MENU, {}, numbers({ 0.1, 0.6, 0.5 }), false)
			expect(#order).toBe(0)
			expect(missed).toBe("HotDog")
		end)
		it("adds a soda to half of the food orders once soda is on the menu", function()
			local levels = { Soda = 1 }
			local withDrink = SnackOrders.roll(MENU, levels, numbers({ 0.1, 0.1, 0.49 }), false)
			expect(withDrink).toEqual({ "Popcorn", "Soda" })
			local without = SnackOrders.roll(MENU, levels, numbers({ 0.1, 0.1, 0.5 }), false)
			expect(without).toEqual({ "Popcorn" })
		end)
		it("never adds a soda you don't sell", function()
			local order = SnackOrders.roll(MENU, {}, numbers({ 0.1, 0.1 }), false)
			expect(order).toEqual({ "Popcorn" })
		end)
		it("always orders for creatures and new players: hungry, and they settle", function()
			-- Not asked whether hungry; the craving (wings) isn't sold, so popcorn.
			local order, missed = SnackOrders.roll(MENU, {}, numbers({ 0.95 }), true)
			expect(order).toEqual({ "Popcorn" })
			expect(missed).toBeNil()
		end)
	end)

	describe("shares", function()
		it("gives the share of hungry guests who crave each food", function()
			expect(SnackOrders.cravingShare(MENU, item("HotDog"))).toBe(0.24)
			expect(SnackOrders.cravingShare(MENU, item("Soda"))).toBe(0)
		end)
		it("says 56% of guests buy a snack at the start and 75% with every food", function()
			expect(math.abs(SnackOrders.buyShare(MENU, {}) - 0.5625) < 1e-9).toBe(true)
			expect(math.abs(SnackOrders.buyShare(MENU, { HotDog = 1 }) - 0.6525) < 1e-9).toBe(true)
			local all = { HotDog = 1, Nachos = 2, Wings = 1 }
			expect(math.abs(SnackOrders.buyShare(MENU, all) - 0.75) < 1e-9).toBe(true)
		end)
		it("rolls about as many orders as buyShare says", function()
			for _, levels in { {}, { Soda = 1, HotDog = 1 } :: SnackOrders.Levels } do
				local nextNumber = seeded(7)
				local count = 20000
				local ordered = 0
				for _ = 1, count do
					local order = SnackOrders.roll(MENU, levels, nextNumber, false)
					if #order > 0 then
						ordered += 1
					end
				end
				local expected = SnackOrders.buyShare(MENU, levels)
				expect(math.abs(ordered / count - expected) < 0.02).toBe(true)
			end
		end)
		it(
			"says the snack cash a guest brings: $1.69 at the start, more with each food and the soda",
			function()
				-- Popcorn only: 56.25% of guests buy one at $3.
				expect(math.abs(SnackOrders.cashShare(MENU, {}) - 1.6875) < 1e-9).toBe(true)
				-- Soda and hot dog at level 1: half the orders add a $4 soda.
				-- (0.5 x $5 + 0.24 x $16 + 0.26 x 0.5 x $5) x 0.75 = $5.2425
				local some = { Soda = 1, HotDog = 1 }
				expect(math.abs(SnackOrders.cashShare(MENU, some) - 5.2425) < 1e-9).toBe(true)
				-- Every food: (0.5 x $5 + 0.24 x $16 + 0.16 x $22 + 0.1 x $34) x 0.75
				local all = { Soda = 1, HotDog = 1, Nachos = 1, Wings = 1 }
				expect(math.abs(SnackOrders.cashShare(MENU, all) - 9.945) < 1e-9).toBe(true)
			end
		)
		it("rolls orders worth about what cashShare says", function()
			for _, levels in { {}, { Soda = 2, HotDog = 1, Wings = 3 } :: SnackOrders.Levels } do
				local nextNumber = seeded(11)
				local count = 20000
				local cash = 0
				for _ = 1, count do
					cash += SnackOrders.total(MENU, SnackOrders.roll(MENU, levels, nextNumber, false), levels)
				end
				local expected = SnackOrders.cashShare(MENU, levels)
				expect(math.abs(cash / count - expected) / expected < 0.03).toBe(true)
			end
		end)
	end)

	describe("Config.SnackMenu", function()
		-- Config uses Roblox types (Color3), so read its text instead of requiring it.
		local source = fs.readFile("src/shared/Config.luau")

		it("has the same items and numbers as this test's menu", function()
			local block = string.match(source, "local SnackItems: { SnackItem } = (%b{})")
			assert(block, "SnackItems not found in Config.luau")
			local index = 0
			for entry in string.gmatch(string.sub(block, 2, -2), "%b{}") do
				index += 1
				local expected = MENU.items[index]
				assert(expected, `Config has more items than the test ({index})`)
				expect(string.match(entry, 'id = "(%w+)"')).toBe(expected.id)
				expect(string.match(entry, 'upgrade = "(%w+)"')).toBe(expected.upgrade)
				expect(tonumber(string.match(entry, "craving = ([%d%.]+)"))).toBe(expected.craving)
				expect(tonumber(string.match(entry, "basePrice = ([%d%.]+)"))).toBe(expected.basePrice)
				expect(tonumber(string.match(entry, "pricePerLevel = ([%d%.]+)"))).toBe(
					expected.pricePerLevel
				)
			end
			expect(index).toBe(#MENU.items)
		end)
		it("gives every item a Menu upgrade (popcorn: the Popcorn Machine)", function()
			for _, entry in MENU.items do
				local def = string.match(source, `\n\t{entry.upgrade} = (%b\{\})`)
				assert(def, `Config.Upgrades has no {entry.upgrade}`)
				expect(string.find(def, 'category = "Menu"', 1, true) ~= nil).toBe(true)
			end
		end)
		it("has the shares the economy plan simulated", function()
			local block = string.match(source, "local SnackMenu: SnackMenu = (%b{})")
			assert(block, "SnackMenu not found in Config.luau")
			expect(tonumber(string.match(block, "hungryShare = ([%d%.]+)"))).toBe(MENU.hungryShare)
			expect(tonumber(string.match(block, "settleShare = ([%d%.]+)"))).toBe(MENU.settleShare)
			expect(tonumber(string.match(block, "drinkAddOn = ([%d%.]+)"))).toBe(MENU.drinkAddOn)
		end)
	end)
end
