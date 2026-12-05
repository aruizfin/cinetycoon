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
	staff: boolean,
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
		staff = false,
	},
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn Machine",
		baseCost = 40,
		costGrowth = 1.5,
		maxLevel = 10,
		order = 2,
		staff = false,
	},
	Cashier = {
		id = "Cashier",
		displayName = "Cashier",
		baseCost = 750,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 3,
		staff = true,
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
		staff = true,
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
		staff = true,
		rateBase = 10,
		ratePerLevel = 6,
	},
}

local LIST: { UpgradeRows.Def } = {}
for _, def in DEFS do
	table.insert(LIST, { id = def.id, displayName = def.displayName, order = def.order, staff = def.staff })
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
		end
		return nil
	end,
	money = Format.price,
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
		it("puts counters first, then staff, each cheapest first", function()
			local rows = UpgradeRows.build(LIST, {}, 0, DEPS)
			expect(ids(rows)).toBe("PopcornMachine,TicketBooth,Cleaner,Cashier,SnackWorker")
			expect(rows[1].section).toBe("Counters")
			expect(rows[3].section).toBe("Staff")
		end)
		it("re-sorts as levels make things dearer", function()
			-- Next levels: Ticket Booth at Lv 3 costs $205; Popcorn Machine
			-- at Lv 4 costs $203, at Lv 5 $304.
			local rows = UpgradeRows.build(LIST, { TicketBooth = 3, PopcornMachine = 4 }, 0, DEPS)
			expect(find(rows, "TicketBooth").price).toBe(205)
			expect(find(rows, "PopcornMachine").price).toBe(203)
			expect(ids(rows)).toBe("PopcornMachine,TicketBooth,Cleaner,Cashier,SnackWorker")
			rows = UpgradeRows.build(LIST, { TicketBooth = 3, PopcornMachine = 5 }, 0, DEPS)
			expect(ids(rows)).toBe("TicketBooth,PopcornMachine,Cleaner,Cashier,SnackWorker")
		end)
		it("puts maxed rows last in their section, with MAX and no price", function()
			local rows = UpgradeRows.build(LIST, { PopcornMachine = 10, Cleaner = 10 }, 1e9, DEPS)
			expect(ids(rows)).toBe("TicketBooth,PopcornMachine,Cashier,SnackWorker,Cleaner")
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
		it("explains what the next level gives", function()
			local rows = UpgradeRows.build(LIST, { TicketBooth = 3, Cashier = 2 }, 0, DEPS)
			expect(find(rows, "TicketBooth").detail).toBe("$11 a ticket, next $13")
			expect(find(rows, "TicketBooth").levelText).toBe("Lv 3")
			expect(find(rows, "PopcornMachine").detail).toBe("$3 a popcorn, next $4")
			expect(find(rows, "Cashier").detail).toBe("Sells 11 tickets a minute, next 16")
			expect(find(rows, "Cashier").levelText).toBe("Lv 2")
			expect(find(rows, "Cleaner").detail).toBe("Cleans 10 seats a minute")
			expect(find(rows, "Cleaner").levelText).toBe("Not hired")
			expect(find(rows, "SnackWorker").detail).toBe("Serves 5 popcorn a minute")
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
				Cashier = 10,
				SnackWorker = 10,
				Cleaner = 10,
			}
			expect(UpgradeRows.anyAffordable(UpgradeRows.build(LIST, maxed, 1e12, DEPS))).toBe(false)
		end)
	end)
end
