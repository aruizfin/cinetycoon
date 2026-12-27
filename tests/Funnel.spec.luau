--!strict
local TestKit = require("./TestKit")
local Funnel = require("../src/shared/Logic/Funnel")
local Tutorial = require("../src/shared/Logic/Tutorial")

-- A brand-new save: nothing done yet.
local function fresh(): Funnel.Facts
	return {
		ticketsSold = 0,
		snacksSold = 0,
		levels = {},
		staffHired = 0,
		cleaned = false,
		buildOpened = false,
		itemsBought = 0,
		landBought = 0,
		screens = 1,
	}
end

-- Plays one server tick: the steps to log now, and the new "logged".
local function step(logged: number, facts: Funnel.Facts): ({ number }, number)
	local reached = Funnel.reached(facts)
	return Funnel.toLog(logged, reached), math.max(logged, reached)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Funnel steps", function()
		it("has ten steps in the order of the guide and the goal chain", function()
			local ids: { string } = {}
			for _, entry in Funnel.STEPS do
				table.insert(ids, entry.id)
			end
			expect(table.concat(ids, ",")).toBe(
				"joined,ticket,snack,clean,upgrade,build,item,hire,land,screen2"
			)
		end)
		it("gives every step a short name of its own", function()
			local seen: { [string]: boolean } = {}
			for index, entry in Funnel.STEPS do
				assert(#entry.name > 0 and #entry.name <= 30, `step {index} name is {#entry.name} characters`)
				assert(not seen[entry.name], `step {index} name repeats`)
				seen[entry.name] = true
			end
		end)
		it("names the guide's five steps as the guide does", function()
			for index = 2, 6 do
				local name = Funnel.STEPS[index].name
				expect(string.sub(name, 1, 8)).toBe(`Guide {index - 1}:`)
				expect(Funnel.STEPS[index].id).toBe(Tutorial.STEPS[index - 1])
			end
		end)
	end)

	describe("Funnel.reached", function()
		it("is 1 for a save that only joined", function()
			expect(Funnel.reached(fresh())).toBe(1)
		end)
		it("counts each step done in order", function()
			local facts = fresh()
			facts.ticketsSold = 1
			expect(Funnel.reached(facts)).toBe(2)
			facts.snacksSold = 1
			expect(Funnel.reached(facts)).toBe(3)
			facts.cleaned = true
			expect(Funnel.reached(facts)).toBe(4)
			facts.levels = { TicketBooth = 1 }
			expect(Funnel.reached(facts)).toBe(5)
			facts.buildOpened = true
			expect(Funnel.reached(facts)).toBe(6)
			facts.itemsBought = 1
			expect(Funnel.reached(facts)).toBe(7)
			facts.staffHired = 1
			expect(Funnel.reached(facts)).toBe(8)
			facts.landBought = 1
			expect(Funnel.reached(facts)).toBe(9)
			facts.screens = 2
			expect(Funnel.reached(facts)).toBe(10)
		end)
		it("stops at the first step not done, whatever comes after it", function()
			local facts = fresh()
			facts.ticketsSold = 5
			facts.snacksSold = 3
			facts.levels = { TicketBooth = 1 }
			facts.cleaned = true
			facts.buildOpened = true
			facts.itemsBought = 4
			facts.landBought = 2 -- land bought before any hire
			facts.screens = 2
			expect(Funnel.reached(facts)).toBe(7)
			facts.staffHired = 1
			expect(Funnel.reached(facts)).toBe(10)
		end)
		it("does not count a step done early before the ones before it", function()
			local facts = fresh()
			facts.cleaned = true
			facts.buildOpened = true
			expect(Funnel.reached(facts)).toBe(1)
			facts.ticketsSold = 1
			expect(Funnel.reached(facts)).toBe(2)
		end)
		it("counts hiring the Cashier, Snack Worker or Cleaner for that job's guide step", function()
			local facts = fresh()
			facts.levels = { Cashier = 1 }
			facts.staffHired = 1
			expect(Funnel.isDone("ticket", facts)).toBe(true)
			expect(Funnel.isDone("snack", facts)).toBe(false)
			facts.levels = { SnackWorker = 1 }
			expect(Funnel.isDone("snack", facts)).toBe(true)
			facts.levels = { Cleaner = 1 }
			expect(Funnel.isDone("clean", facts)).toBe(true)
			expect(Funnel.isDone("upgrade", facts)).toBe(true)
		end)
		it("takes an item bought in build mode as build mode opened", function()
			local facts = fresh()
			expect(Funnel.isDone("build", facts)).toBe(false)
			facts.itemsBought = 1
			expect(Funnel.isDone("build", facts)).toBe(true)
			expect(Funnel.isDone("item", facts)).toBe(true)
			facts.itemsBought = 0
			facts.buildOpened = true
			expect(Funnel.isDone("build", facts)).toBe(true)
			expect(Funnel.isDone("item", facts)).toBe(false)
		end)
		it("needs an upgrade level of 1 or more, not a level 0 entry", function()
			local facts = fresh()
			facts.levels = { TicketBooth = 0 }
			expect(Funnel.isDone("upgrade", facts)).toBe(false)
		end)
		it("counts the second screen, not the first", function()
			local facts = fresh()
			expect(Funnel.isDone("screen2", facts)).toBe(false)
			facts.screens = 3
			expect(Funnel.isDone("screen2", facts)).toBe(true)
		end)
	end)

	describe("Funnel.alreadyLogged and toLog", function()
		it("logs Joined for a save that did nothing yet", function()
			expect(Funnel.alreadyLogged(1)).toBe(0)
			expect(Funnel.alreadyLogged(0)).toBe(0)
			expect(table.concat(Funnel.toLog(0, 1), ",")).toBe("1")
		end)
		it("sends nothing again for a save that got further in an earlier session", function()
			expect(Funnel.alreadyLogged(4)).toBe(4)
			expect(#Funnel.toLog(4, 4)).toBe(0)
		end)
		it("sends a save from before the funnel none of the steps it already had", function()
			expect(Funnel.alreadyLogged(10)).toBe(10)
			expect(#Funnel.toLog(10, 10)).toBe(0)
		end)
		it("logs every step between, in order, when several are done at once", function()
			expect(table.concat(Funnel.toLog(6, 9), ",")).toBe("7,8,9")
			expect(#Funnel.toLog(9, 7)).toBe(0)
			expect(table.concat(Funnel.toLog(8, 99), ",")).toBe("9,10")
		end)
	end)

	describe("a new player's sessions", function()
		it("logs each step once, in order, through two sessions", function()
			local sent: { number } = {}
			local function send(steps: { number })
				for _, number in steps do
					table.insert(sent, number)
				end
			end
			-- Session 1: joins, sells, serves, cleans, buys an upgrade, leaves.
			local facts = fresh()
			local logged = Funnel.alreadyLogged(Funnel.reached(facts))
			local steps: { number }
			steps, logged = step(logged, facts)
			send(steps)
			facts.ticketsSold = 1
			steps, logged = step(logged, facts)
			send(steps)
			facts.snacksSold = 2
			facts.cleaned = true
			steps, logged = step(logged, facts)
			send(steps)
			facts.levels = { TicketBooth = 1 }
			steps, logged = step(logged, facts)
			send(steps)
			expect(table.concat(sent, ",")).toBe("1,2,3,4,5")
			-- Session 2: the save shows steps 1 to 3 (a clean leaves no mark).
			local saved = fresh()
			saved.ticketsSold = 30
			saved.snacksSold = 20
			saved.levels = { TicketBooth = 2 }
			logged = Funnel.alreadyLogged(Funnel.reached(saved))
			expect(logged).toBe(3)
			steps, logged = step(logged, saved)
			expect(#steps).toBe(0) -- "Joined" is not sent again
			saved.cleaned = true -- cleans again: steps 4 and 5 again, which Roblox counts once
			saved.buildOpened = true
			saved.itemsBought = 1
			steps, logged = step(logged, saved)
			send(steps)
			expect(table.concat(sent, ",")).toBe("1,2,3,4,5,4,5,6,7")
		end)
	end)

	describe("Funnel.sends", function()
		it("never sends from Studio", function()
			expect(Funnel.sends({ isStudio = true, privateServerId = "", privateServerOwnerId = 0 })).toBe(
				false
			)
		end)
		it("never sends from a Team Test server (a private server nobody owns)", function()
			expect(Funnel.sends({ isStudio = false, privateServerId = "abc", privateServerOwnerId = 0 })).toBe(
				false
			)
		end)
		it("sends from public servers and players' private servers", function()
			expect(Funnel.sends({ isStudio = false, privateServerId = "", privateServerOwnerId = 0 })).toBe(
				true
			)
			expect(Funnel.sends({ isStudio = false, privateServerId = "abc", privateServerOwnerId = 42 })).toBe(
				true
			)
		end)
	end)

	describe("Funnel.versionField", function()
		it("names the place version and nothing else", function()
			expect(Funnel.versionField(42)).toBe("v42")
			expect(Funnel.versionField(0)).toBe("v0")
			expect(Funnel.versionField(-3)).toBe("v0")
			expect(Funnel.versionField(7.9)).toBe("v7")
		end)
	end)
end
