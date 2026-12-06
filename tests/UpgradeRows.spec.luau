--!strict
local TestKit = require("./TestKit")
local UpgradeRows = require("../src/shared/Logic/UpgradeRows")
local Economy = require("../src/shared/Logic/Economy")
local StaffWork = require("../src/shared/Logic/StaffWork")
local Format = require("../src/shared/Logic/Format")

-- The same numbers as Config.Upgrades (Config itself needs Roblox types).
type TestDef = {
	id: string,
	displayName: string,
	baseCost: number,
	costGrowth: number,
	maxLevel: number,
	order: number,
	section: UpgradeRows.Section,
	starter: boolean?,
	rateBase: number?,
	ratePerLevel: number?,
}

local DEFS: { [string]: TestDef } = {
	TicketBooth = {
		id = "TicketBooth",
		displayName = "Ticket Booth",
		baseCost = 50,
		costGrowth = 1.6,
		maxLevel = 10,
		order = 1,
		section = "Counters",
	},
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn",
		baseCost = 40,
		costGrowth = 1.5,
		maxLevel = 10,
		order = 1,
		section = "Menu",
		starter = true,
	},
	Soda = {
		id = "Soda",
		displayName = "Soda",
		baseCost = 150,
		costGrowth = 1.6,
		maxLevel = 5,
		order = 2,
		section = "Menu",
	},
	HotDog = {
		id = "HotDog",
		displayName = "Hot Dog",
		baseCost = 500,
		costGrowth = 1.6,
		maxLevel = 5,
		order = 3,
		section = "Menu",
	},
	Cashier = {
		id = "Cashier",
		displayName = "Cashier",
		baseCost = 750,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 3,
		section = "Staff",
		rateBase = 6,
		ratePerLevel = 5,
	},
	SnackWorker = {
		id = "SnackWorker",
		displayName = "Snack Worker",
		baseCost = 1000,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 4,
		section = "Staff",
		rateBase = 5,
		ratePerLevel = 4,
	},
	Cleaner = {
		id = "Cleaner",
		displayName = "Cleaner",
		baseCost = 400,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 5,
		section = "Staff",
		rateBase = 10,
		ratePerLevel = 6,
	},
}

local LIST: { UpgradeRows.Def } = {}
for _, def in DEFS do
	table.insert(LIST, {
		id = def.id,
		displayName = def.displayName,
		order = def.order,
		section = def.section,
		starter = def.starter,
	})
end

local DEPS: UpgradeRows.Deps = {
	cost = function(id: string, level: number): number?
		return Economy.upgradeCost(level, DEFS[id])
	end,
	rate = function(id: string, level: number): number
		return StaffWork.rate(DEFS[id], level)
	end,
	salePrice = function(id: string, level: number): number?
		if id == "TicketBooth" then
			return Economy.salePrice(level, { basePrice = 5, pricePerLevel = 2 })
		elseif id == "PopcornMachine" then
			return Economy.salePrice(level, { basePrice = 3, pricePerLevel = 1 })
		elseif id == "HotDog" then
			return if level >= 1 then 14 + 2 * (level - 1) else nil
		elseif id == "Soda" then
			return if level >= 1 then 4 + (level - 1) else nil
		end
		return nil
	end,
	money = Format.price,
	pitch = function(id: string): string?
		return if id == "HotDog" then "$14 each, 18% want one" else nil
	end,
}

local function ids(rows: { UpgradeRows.Row }): string
	local list: { string } = {}
	for _, row in rows do
		table.insert(list, row.id)
	end
	return table.concat(list, ",")
end

local function find(rows: { UpgradeRows.Row }, id: string): UpgradeRows.Row
	for _, row in rows do
		if row.id == id then
			return row
		end
	end
	error(`no row {id}`)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("build", function()
		it("puts counters first, then the menu, then staff, each cheapest first", function()
			local rows = UpgradeRows.build(LIST, {}, 0, DEPS)
			expect(ids(rows)).toBe("TicketBooth,PopcornMachine,Soda,HotDog,Cleaner,Cashier,SnackWorker")
			expect(rows[1].section).toBe("Counters")
			expect(rows[2].section).toBe("Menu")
			expect(rows[5].section).toBe("Staff")
		end)
		it("re-sorts as levels make things dearer", function()
			-- Next levels: Popcorn at Lv 2 costs $90, at Lv 4 $203; adding Soda $150.
			local rows = UpgradeRows.build(LIST, { PopcornMachine = 2 }, 0, DEPS)
			expect(find(rows, "PopcornMachine").price).toBe(90)
			expect(ids(rows)).toBe("TicketBooth,PopcornMachine,Soda,HotDog,Cleaner,Cashier,SnackWorker")
			rows = UpgradeRows.build(LIST, { PopcornMachine = 4 }, 0, DEPS)
			expect(find(rows, "PopcornMachine").price).toBe(203)
			expect(ids(rows)).toBe("TicketBooth,Soda,PopcornMachine,HotDog,Cleaner,Cashier,SnackWorker")
		end)
		it("puts maxed rows last in their section, with MAX and no price", function()
			local rows = UpgradeRows.build(LIST, { PopcornMachine = 10, Cleaner = 10 }, 1e9, DEPS)
			expect(ids(rows)).toBe("TicketBooth,Soda,HotDog,PopcornMachine,Cashier,SnackWorker,Cleaner")
			local popcorn = find(rows, "PopcornMachine")
			expect(popcorn.verb).toBe("MAX")
			expect(popcorn.price).toBe(nil)
			expect(popcorn.affordable).toBe(false)
			expect(popcorn.detail).toBe("$13 a popcorn")
		end)
		it("says BUY for counters, HIRE for new staff and TRAIN after that", function()
			local rows = UpgradeRows.build(LIST, { Cashier = 1 }, 0, DEPS)
			expect(find(rows, "TicketBooth").verb).toBe("BUY")
			expect(find(rows, "Cleaner").verb).toBe("HIRE")
			expect(find(rows, "Cashier").verb).toBe("TRAIN")
		end)
		it("says ADD for a snack not on the menu, BUY once it is, and BUY for popcorn (D-032)", function()
			local rows = UpgradeRows.build(LIST, { Soda = 1 }, 0, DEPS)
			expect(find(rows, "HotDog").verb).toBe("ADD")
			expect(find(rows, "HotDog").levelText).toBe("Not on menu")
			expect(find(rows, "HotDog").price).toBe(500)
			expect(find(rows, "HotDog").detail).toBe("$14 each, 18% want one")
			expect(find(rows, "Soda").verb).toBe("BUY")
			expect(find(rows, "Soda").levelText).toBe("Lv 1")
			expect(find(rows, "Soda").detail).toBe("$4 a soda, next $5")
			expect(find(rows, "PopcornMachine").verb).toBe("BUY")
			expect(find(rows, "PopcornMachine").levelText).toBe("Lv 0")
		end)
		it("prices a menu item's levels from its own cost (x1.6 a level)", function()
			local rows = UpgradeRows.build(LIST, { HotDog = 3 }, 0, DEPS)
			-- 500 x 1.6^3 = 2,048.
			expect(find(rows, "HotDog").price).toBe(2048)
			expect(find(rows, "HotDog").detail).toBe("$18 a hot dog, next $20")
			rows = UpgradeRows.build(LIST, { HotDog = 5 }, 1e9, DEPS)
			expect(find(rows, "HotDog").verb).toBe("MAX")
			expect(find(rows, "HotDog").detail).toBe("$22 a hot dog")
		end)
		it("explains what the next level gives", function()
			local rows = UpgradeRows.build(LIST, { TicketBooth = 3, Cashier = 2 }, 0, DEPS)
			expect(find(rows, "TicketBooth").detail).toBe("$11 a ticket, next $13")
			expect(find(rows, "TicketBooth").levelText).toBe("Lv 3")
			expect(find(rows, "PopcornMachine").detail).toBe("$3 a popcorn, next $4")
			expect(find(rows, "Cashier").detail).toBe("Sells 11 tickets a minute, next 16")
			expect(find(rows, "Cashier").levelText).toBe("Lv 2")
			expect(find(rows, "Cleaner").detail).toBe("Cleans 10 seats a minute")
			expect(find(rows, "Cleaner").levelText).toBe("Not hired")
			expect(find(rows, "SnackWorker").detail).toBe("Serves 5 orders a minute")
		end)
		it("shows the top level's numbers without a next", function()
			local rows = UpgradeRows.build(LIST, { Cashier = 10, TicketBooth = 10 }, 0, DEPS)
			expect(find(rows, "Cashier").detail).toBe("Sells 51 tickets a minute")
			expect(find(rows, "TicketBooth").detail).toBe("$25 a ticket")
		end)
		it("marks what the cash can buy, including the exact price", function()
			local rows = UpgradeRows.build(LIST, {}, 400, DEPS)
			expect(find(rows, "Cleaner").affordable).toBe(true)
			expect(find(rows, "Cashier").affordable).toBe(false)
			rows = UpgradeRows.build(LIST, {}, 399, DEPS)
			expect(find(rows, "Cleaner").affordable).toBe(false)
		end)
		it("prices the next level with the game's cost function", function()
			local rows = UpgradeRows.build(LIST, { SnackWorker = 9 }, 0, DEPS)
			-- 1000 x 1.45^9 = 28,334 (rounded).
			expect(find(rows, "SnackWorker").price).toBe(28334)
		end)
	end)

	describe("anyAffordable", function()
		it("is true while any row can be bought", function()
			expect(UpgradeRows.anyAffordable(UpgradeRows.build(LIST, {}, 40, DEPS))).toBe(true)
			expect(UpgradeRows.anyAffordable(UpgradeRows.build(LIST, {}, 39, DEPS))).toBe(false)
		end)
		it("is false when everything is maxed, whatever the cash", function()
			local maxed = {
				TicketBooth = 10,
				PopcornMachine = 10,
				Soda = 5,
				HotDog = 5,
				Cashier = 10,
				SnackWorker = 10,
				Cleaner = 10,
			}
			expect(UpgradeRows.anyAffordable(UpgradeRows.build(LIST, maxed, 1e12, DEPS))).toBe(false)
		end)
	end)
end
