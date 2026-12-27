--!strict
-- HudReveal: a new player's buttons come in one at a time (D-100).

local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local GoalChain = require("../src/shared/Logic/GoalChain")
local HudReveal = require("../src/shared/Logic/HudReveal")
local Tutorial = require("../src/shared/Logic/Tutorial")

local RULES: HudReveal.Rules = GameConfig.HudReveal

-- A brand-new player in the guide's first step.
local function fresh(overrides: { [string]: any }?): HudReveal.Facts
	local facts: HudReveal.Facts = {
		tickets = 0,
		guide = "ticket",
		guideReady = false,
		upgrades = false,
		hired = false,
		stars = 0,
		goal = 1,
		staffGoal = GoalChain.firstHire(),
		starsGoal = GoalChain.firstDecoration(),
	}
	for key, value in overrides or {} do
		(facts :: any)[key] = value
	end
	return facts
end

-- The names on screen, in HudReveal.NAMES' order: "Build,Upgrades".
local function shown(facts: HudReveal.Facts): string
	local names: { string } = {}
	for _, name in HudReveal.NAMES do
		if HudReveal.shows(name, facts, RULES) then
			table.insert(names, name)
		end
	end
	return table.concat(names, ",")
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("A new player's screen", function()
		it("starts with no button at all", function()
			expect(shown(fresh())).toBe("")
			expect(shown(fresh({ tickets = 2 }))).toBe("")
			expect(shown(fresh({ guide = "snack", guideReady = true, tickets = 5 }))).toBe("")
			expect(shown(fresh({ guide = "clean", guideReady = true, tickets = 8 }))).toBe("")
		end)
		it("shows nothing while the save isn't in", function()
			local facts = fresh({ guide = "over" })
			facts.tickets = nil
			expect(shown(facts)).toBe("")
		end)
		it("brings Upgrades in when the first one can be bought, not before", function()
			expect(shown(fresh({ guide = "upgrade", tickets = 8 }))).toBe("")
			expect(shown(fresh({ guide = "upgrade", guideReady = true, tickets = 9 }))).toBe("Upgrades")
		end)
		it("brings Build in when a seat can be bought, not before", function()
			local facts = { guide = "build", tickets = 11, upgrades = true }
			expect(shown(fresh(facts))).toBe("Upgrades")
			facts = { guide = "build", tickets = 13, upgrades = true, guideReady = true } :: any
			expect(shown(fresh(facts))).toBe("Build,Upgrades")
		end)
		it("keeps Upgrades for someone who bought one, whatever step the guide is at", function()
			expect(shown(fresh({ guide = "clean", tickets = 7, upgrades = true }))).toBe("Upgrades")
		end)
		it("leaves only Build and Upgrades when the guide ends", function()
			expect(shown(fresh({ guide = "over", tickets = 15, upgrades = true }))).toBe("Build,Upgrades")
		end)
		it("brings Staff in with the first goal that wants somebody hired", function()
			local before = GoalChain.firstHire() - 1
			expect(shown(fresh({ guide = "over", tickets = 30, goal = before }))).toBe("Build,Upgrades")
			expect(shown(fresh({ guide = "over", tickets = 30, goal = before + 1 }))).toBe(
				"Build,Upgrades,Staff"
			)
		end)
		it("brings the stars chip in with the first goal that wants decorations", function()
			local goal = GoalChain.firstDecoration()
			expect(shown(fresh({ guide = "over", tickets = 40, goal = goal }))).toBe(
				"Build,Upgrades,Staff,Stars"
			)
		end)
		it("brings Shop in last, by the tickets sold", function()
			local goal = GoalChain.firstDecoration() + 1
			expect(shown(fresh({ guide = "over", tickets = RULES.shopFrom - 1, goal = goal }))).toBe(
				"Build,Upgrades,Staff,Stars"
			)
			expect(shown(fresh({ guide = "over", tickets = RULES.shopFrom, goal = goal }))).toBe(
				"Build,Upgrades,Staff,Shop,Stars"
			)
		end)
		it("never brings two of them in at the same moment on the way there", function()
			-- The guide's steps in order, then the goals one by one, with about
			-- the tickets a newcomer has sold at each.
			local states: { HudReveal.Facts } = { fresh() }
			for index, step in Tutorial.STEPS do
				local upgraded = index > Tutorial.number("upgrade")
				for _, ready in { false, true } do
					table.insert(
						states,
						fresh({ guide = step, guideReady = ready, tickets = 3 * index, upgrades = upgraded })
					)
				end
			end
			for goal = 1, 12 do
				table.insert(
					states,
					fresh({ guide = "over", tickets = 14 + 7 * goal, goal = goal, upgrades = true })
				)
			end
			local before = 0
			for _, facts in states do
				local list = shown(facts)
				local count = if list == "" then 0 else #string.split(list, ",")
				assert(count - before <= 1, `{count - before} buttons came in at once: {list}`)
				before = math.max(before, count)
			end
			expect(before).toBe(#HudReveal.NAMES)
		end)
	end)

	describe("A player who does it their own way", function()
		it("gets Upgrades and Build at once for skipping the guide", function()
			expect(shown(fresh({ guide = "over" }))).toBe("Build,Upgrades")
		end)
		it("gets every button by the tickets sold, without doing any goal", function()
			local tickets = math.max(RULES.staffFrom, RULES.shopFrom, RULES.starsFrom)
			expect(shown(fresh({ guide = "over", tickets = tickets, goal = 1 }))).toBe(
				"Build,Upgrades,Staff,Shop,Stars"
			)
		end)
		it("keeps Staff once somebody works here, and Stars once there is a star", function()
			expect(shown(fresh({ guide = "over", tickets = 10, hired = true }))).toBe("Build,Upgrades,Staff")
			expect(shown(fresh({ guide = "over", tickets = 10, stars = 1 }))).toBe("Build,Upgrades,Stars")
		end)
		it("sees everything when the guide never says a word", function()
			expect(shown(fresh({ tickets = 4000 })) == "").toBe(true) -- it said "ticket": still in it
			local facts = fresh({ tickets = 4000 })
			facts.guide = nil
			expect(shown(facts)).toBe("Build,Upgrades,Staff,Shop,Stars")
			facts.tickets = 0
			expect(shown(facts)).toBe("")
		end)
	end)

	describe("A save from before D-100", function()
		it("sees every button at once", function()
			local facts = fresh({
				guide = "over",
				tickets = 2400,
				upgrades = true,
				hired = true,
				stars = 2,
				goal = 28,
			})
			expect(shown(facts)).toBe("Build,Upgrades,Staff,Shop,Stars")
		end)
	end)
end
