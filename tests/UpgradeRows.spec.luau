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
	rates: { number }?,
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
		rates = { 10, 15, 20, 25, 30, 40, 50, 60, 70, 80 },
	},
	SnackWorker = {
		id = "SnackWorker",
		displayName = "Snack Worker",
		baseCost = 1000,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 4,
		section = "Staff",
		rates = { 5, 9, 13, 17, 21, 29, 37, 45, 53, 61 },
	},
	Cleaner = {
		id = "Cleaner",
		displayName = "Cleaner",
		baseCost = 400,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 5,
		section = "Staff",
		rates = { 10, 16, 22, 28, 34, 46, 58, 70, 82, 94 },
	},
}

local LIST: { UpgradeRows.Def } = {}
for _, def in DEFS do
	table.insert(LIST, {
		id = def.id,
		displayName = def.displayName,
		order = def.order,
		section = def.section,
		maxLevel = def.maxLevel,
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
	pitch = function(id: string): UpgradeRows.Pitch?
		return if id == "HotDog" then { price = "$14", note = "18% of guests want one" } else nil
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
		it("puts the counters first, then the menu, then staff, each in its fixed order", function()
			local rows = UpgradeRows.build(LIST, {}, 0, DEPS)
			expect(ids(rows)).toBe("TicketBooth,PopcornMachine,Soda,HotDog,Cashier,SnackWorker,Cleaner")
			expect(rows[1].section).toBe("Counters")
			expect(rows[2].section).toBe("Menu")
			expect(rows[5].section).toBe("Staff")
		end)
		it("never moves a card when its price or level changes (D-041)", function()
			local order = "TicketBooth,PopcornMachine,Soda,HotDog,Cashier,SnackWorker,Cleaner"
			-- Popcorn at Lv 4 costs $203, more than adding Soda ($150): it stays put.
			local rows = UpgradeRows.build(LIST, { PopcornMachine = 4 }, 0, DEPS)
			expect(find(rows, "PopcornMachine").price).toBe(203)
			expect(ids(rows)).toBe(order)
			-- Maxed cards stay where they were too.
			rows = UpgradeRows.build(LIST, { PopcornMachine = 10, Cleaner = 10, Cashier = 3 }, 1e9, DEPS)
			expect(ids(rows)).toBe(order)
		end)
		it("says MAX with no price at the top level", function()
			local rows = UpgradeRows.build(LIST, { PopcornMachine = 10 }, 1e9, DEPS)
			local popcorn = find(rows, "PopcornMachine")
			expect(popcorn.verb).toBe("MAX")
			expect(popcorn.price).toBe(nil)
			expect(popcorn.affordable).toBe(false)
			expect(popcorn.progress).toBe(1)
			expect(popcorn.detail).toBe("$13 each")
			expect(popcorn.effect.nextValue).toBe(nil)
			expect(popcorn.maxLevel).toBe(10)
		end)
		it("says BUY for counters, HIRE for new staff and TRAIN after that", function()
			local rows = UpgradeRows.build(LIST, { Cashier = 1 }, 0, DEPS)
			expect(find(rows, "TicketBooth").verb).toBe("BUY")
			expect(find(rows, "Cleaner").verb).toBe("HIRE")
			expect(find(rows, "Cashier").verb).toBe("TRAIN")
		end)
		it("says ADD for a snack not on the menu, BUY once it is, and BUY for popcorn (D-032)", function()
			local rows = UpgradeRows.build(LIST, { Soda = 1 }, 0, DEPS)
			local hotDog = find(rows, "HotDog")
			expect(hotDog.verb).toBe("ADD")
			expect(hotDog.levelText).toBe("Not on menu")
			expect(hotDog.ribbon).toBe("NOT ON MENU")
			expect(hotDog.price).toBe(500)
			expect(hotDog.detail).toBe("$14 each")
			expect(hotDog.effect.now).toBe("$14")
			expect(hotDog.effect.note).toBe("18% of guests want one")
			local soda = find(rows, "Soda")
			expect(soda.verb).toBe("BUY")
			expect(soda.levelText).toBe("Lv 1")
			expect(soda.ribbon).toBe(nil)
			expect(soda.detail).toBe("$4 » $5 each")
			local popcorn = find(rows, "PopcornMachine")
			expect(popcorn.verb).toBe("BUY")
			expect(popcorn.levelText).toBe("Lv 0")
			expect(popcorn.ribbon).toBe(nil) -- popcorn is on the menu from the start
		end)
		it("prices a menu item's levels from its own cost (x1.6 a level)", function()
			local rows = UpgradeRows.build(LIST, { HotDog = 3 }, 0, DEPS)
			-- 500 x 1.6^3 = 2,048.
			expect(find(rows, "HotDog").price).toBe(2048)
			expect(find(rows, "HotDog").detail).toBe("$18 » $20 each")
			rows = UpgradeRows.build(LIST, { HotDog = 5 }, 1e9, DEPS)
			expect(find(rows, "HotDog").verb).toBe("MAX")
			expect(find(rows, "HotDog").detail).toBe("$22 each")
		end)
		it("explains what the next level gives, in parts the card can colour", function()
			local rows = UpgradeRows.build(LIST, { TicketBooth = 3, Cashier = 2 }, 0, DEPS)
			local ticket = find(rows, "TicketBooth")
			expect(ticket.detail).toBe("$11 » $13 a ticket")
			expect(ticket.effect.lead).toBe("")
			expect(ticket.effect.now).toBe("$11")
			expect(ticket.effect.nextValue).toBe("$13")
			expect(ticket.effect.tail).toBe(" a ticket")
			expect(ticket.levelText).toBe("Lv 3")
			expect(find(rows, "PopcornMachine").detail).toBe("$3 » $4 each")
			local cashier = find(rows, "Cashier")
			expect(cashier.detail).toBe("Sells 15 » 20 tickets a minute")
			expect(cashier.effect.lead).toBe("Sells ")
			expect(cashier.effect.nextValue).toBe("20")
			expect(cashier.levelText).toBe("Lv 2")
			expect(cashier.ribbon).toBe(nil)
		end)
		it("says what hiring would give, with a NOT HIRED ribbon", function()
			local rows = UpgradeRows.build(LIST, {}, 0, DEPS)
			local cleaner = find(rows, "Cleaner")
			expect(cleaner.detail).toBe("Cleans 10 seats a minute")
			expect(cleaner.effect.nextValue).toBe(nil)
			expect(cleaner.levelText).toBe("Not hired")
			expect(cleaner.ribbon).toBe("NOT HIRED")
			expect(find(rows, "SnackWorker").detail).toBe("Serves 5 orders a minute")
		end)
		it("shows the top level's numbers without a next", function()
			local rows = UpgradeRows.build(LIST, { Cashier = 10, TicketBooth = 10 }, 0, DEPS)
			expect(find(rows, "Cashier").detail).toBe("Sells 80 tickets a minute")
			expect(find(rows, "TicketBooth").detail).toBe("$25 a ticket")
		end)
		it("marks what the cash can buy, including the exact price", function()
			local rows = UpgradeRows.build(LIST, {}, 400, DEPS)
			expect(find(rows, "Cleaner").affordable).toBe(true)
			expect(find(rows, "Cashier").affordable).toBe(false)
			rows = UpgradeRows.build(LIST, {}, 399, DEPS)
			expect(find(rows, "Cleaner").affordable).toBe(false)
		end)
		it("fills the button as the cash gets close to the price", function()
			local rows = UpgradeRows.build(LIST, {}, 200, DEPS)
			expect(find(rows, "HotDog").progress).toBe(0.4) -- $200 of $500
			expect(find(rows, "Soda").progress).toBe(1) -- $150: affordable
			expect(find(rows, "Cleaner").progress).toBe(0.5) -- $200 of $400
			rows = UpgradeRows.build(LIST, {}, -50, DEPS)
			expect(find(rows, "HotDog").progress).toBe(0)
		end)
		it("prices the next level with the game's cost function", function()
			local rows = UpgradeRows.build(LIST, { SnackWorker = 9 }, 0, DEPS)
			-- 1000 x 1.45^9 = 28,334 (rounded).
			expect(find(rows, "SnackWorker").price).toBe(28334)
		end)
	end)

	describe("inSection", function()
		it("keeps one section's rows in order", function()
			local rows = UpgradeRows.build(LIST, {}, 0, DEPS)
			expect(ids(UpgradeRows.inSection(rows, "Menu"))).toBe("PopcornMachine,Soda,HotDog")
			expect(ids(UpgradeRows.inSection(rows, "Staff"))).toBe("Cashier,SnackWorker,Cleaner")
			expect(ids(UpgradeRows.inSection(rows, "Counters"))).toBe("TicketBooth")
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
		it("counts only the sections asked for (one red dot per rail button)", function()
			local sold = { TicketBooth = 10, PopcornMachine = 10, Soda = 5, HotDog = 5 }
			local rows = UpgradeRows.build(LIST, sold, 400, DEPS)
			expect(UpgradeRows.anyAffordable(rows, { "Counters", "Menu" })).toBe(false)
			expect(UpgradeRows.anyAffordable(rows, { "Staff" })).toBe(true) -- the Cleaner, $400
			rows = UpgradeRows.build(LIST, {}, 45, DEPS)
			expect(UpgradeRows.anyAffordable(rows, { "Counters", "Menu" })).toBe(true) -- popcorn, $40
			expect(UpgradeRows.anyAffordable(rows, { "Staff" })).toBe(false)
		end)
	end)

	describe("hired", function()
		it("counts the staff hired and the kinds of staff", function()
			local hired, total = UpgradeRows.hired(UpgradeRows.build(LIST, {}, 0, DEPS))
			expect(hired).toBe(0)
			expect(total).toBe(3)
			hired, total = UpgradeRows.hired(UpgradeRows.build(LIST, { Cashier = 2, Cleaner = 10 }, 0, DEPS))
			expect(hired).toBe(2)
			expect(total).toBe(3)
		end)
	end)

	describe("staffStatus", function()
		it("says what waits where each one works", function()
			local booth = UpgradeRows.staffStatus("Cashier", 7)
			expect(booth and booth.text).toBe("Booth: 7 waiting")
			expect(booth and booth.busy).toBe(true)
			local bar = UpgradeRows.staffStatus("SnackWorker", 1)
			expect(bar and bar.text).toBe("Snack bar: 1 order")
			expect(bar and bar.busy).toBe(false)
			local seats = UpgradeRows.staffStatus("Cleaner", 0)
			expect(seats and seats.text).toBe("To clean: 0 seats")
			local busy = UpgradeRows.staffStatus("Cleaner", UpgradeRows.BUSY)
			expect(busy and busy.busy).toBe(true)
		end)
		it("is nil for anything that is not staff", function()
			expect(UpgradeRows.staffStatus("TicketBooth", 3)).toBe(nil)
		end)
	end)
end
