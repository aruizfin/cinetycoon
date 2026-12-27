--!strict
-- The star guest a cinema has to earn (D-103, Logic/Headliner): he stays
-- away until it has 3 cinema stars, comes soon after it earns them and once
-- its owner can see him, and keeps visiting. And what the game says about
-- him (Logic/HeadlinerWords): every line fits where it stands.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local GoalChain = require("../src/shared/Logic/GoalChain")
local Headliner = require("../src/shared/Logic/Headliner")
local HeadlinerWords = require("../src/shared/Logic/HeadlinerWords")

-- The game's own Config, which makes Color3 values as it loads.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = { Color3 = (roblox :: any).Color3 },
})()
local RULES: Headliner.Rules = Config.Headliner

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local count, due, status = Headliner.count, Headliner.due, Headliner.status

	describe("the headliner's rules (D-103)", function()
		it("keep him away below his stars", function()
			local state = Headliner.new()
			expect(status(state)).toBe("away")
			for stars = 0, RULES.stars - 1 do
				expect(count(state, RULES, stars, false, stars)).toBe(false)
				expect(status(state)).toBe("away")
			end
			expect(due(state, RULES, 1e6)).toBe(false)
			local away = Headliner.away(state, RULES, false)
			expect(away[RULES.species]).toBe(true)
			expect(away[RULES.gold]).toBe(true)
		end)

		it("bring him soon after the cinema earns them, once its owner is out of build mode", function()
			local state = Headliner.new()
			count(state, RULES, 2, false, 0)
			expect(count(state, RULES, 3, false, 100)).toBe(true)
			expect(status(state)).toBe("coming")
			Headliner.setFree(state, false, 100) -- still building
			expect(due(state, RULES, 100 + 60 * 60)).toBe(false) -- he waits as long as it takes
			Headliner.setFree(state, true, 5000)
			expect(due(state, RULES, 5000 + RULES.settleSeconds - 0.1)).toBe(false)
			expect(due(state, RULES, 5000 + RULES.settleSeconds)).toBe(true)
			-- Hearing it again doesn't start the wait over; building again does.
			Headliner.setFree(state, true, 5004)
			expect(due(state, RULES, 5000 + RULES.settleSeconds)).toBe(true)
			Headliner.setFree(state, false, 5006)
			expect(due(state, RULES, 6000)).toBe(false)
			Headliner.setFree(state, true, 6000)
			expect(due(state, RULES, 6000 + RULES.settleSeconds)).toBe(true)
			Headliner.arrived(state)
			expect(status(state)).toBe("visits")
			expect(due(state, RULES, 1e6)).toBe(false) -- one visit, not one after another
		end)

		it("bring him anyway to an owner whose screen says nothing", function()
			local state = Headliner.new()
			count(state, RULES, 0, false, 0)
			count(state, RULES, 3, false, 10)
			expect(due(state, RULES, 10 + RULES.silentSeconds - 0.1)).toBe(false)
			expect(due(state, RULES, 10 + RULES.silentSeconds)).toBe(true)
		end)

		it("owe no visit to a cinema that has the stars as its owner joins", function()
			local state = Headliner.new()
			expect(count(state, RULES, 4, false, 0)).toBe(false)
			expect(status(state)).toBe("visits") -- he may come as any star does
			Headliner.setFree(state, true, 0)
			expect(due(state, RULES, 1e6)).toBe(false)
			expect(Headliner.away(state, RULES, false)[RULES.species]).toBe(false)
		end)

		it("owe one visit at most: selling and buying the third star again brings nobody", function()
			local state = Headliner.new()
			count(state, RULES, 2, false, 0)
			expect(count(state, RULES, 3, false, 1)).toBe(true)
			Headliner.setFree(state, true, 1)
			Headliner.arrived(state)
			for turn = 1, 10 do
				expect(count(state, RULES, 2, false, turn * 2)).toBe(false)
				expect(status(state)).toBe("visits") -- once earned, he keeps visiting
				expect(count(state, RULES, 3, false, turn * 2 + 1)).toBe(false)
				expect(due(state, RULES, 1e6)).toBe(false)
			end
		end)

		it("keep the visit when the star is sold before he came", function()
			local state = Headliner.new()
			count(state, RULES, 2, false, 0)
			count(state, RULES, 3, false, 1)
			Headliner.setFree(state, false, 1)
			count(state, RULES, 2, false, 2)
			Headliner.setFree(state, true, 3)
			expect(due(state, RULES, 3 + RULES.settleSeconds)).toBe(true)
		end)

		it("let the goal the save keeps stand for the stars", function()
			local state = Headliner.new()
			expect(count(state, RULES, 0, true, 0)).toBe(false)
			expect(status(state)).toBe("visits")
			-- He came long ago, so his gold look may come too.
			local away = Headliner.away(state, RULES, true)
			expect(away[RULES.species]).toBe(false)
			expect(away[RULES.gold]).toBe(false)
		end)

		it("never let his gold look come before him", function()
			local state = Headliner.new()
			count(state, RULES, 2, false, 0)
			count(state, RULES, 3, false, 1)
			for _, goalDone in { false, true } do -- the goal is done half a second after the star
				local away = Headliner.away(state, RULES, goalDone)
				expect(away[RULES.species]).toBe(true) -- his own visit is on its way
				expect(away[RULES.gold]).toBe(true)
			end
			Headliner.arrived(state)
			local away = Headliner.away(state, RULES, true)
			expect(away[RULES.species]).toBe(false)
			expect(away[RULES.gold]).toBe(false)
			-- A cinema with the stars but not the goal yet: maybe he never came.
			local joined = Headliner.new()
			count(joined, RULES, 3, false, 0)
			expect(Headliner.away(joined, RULES, false)[RULES.gold]).toBe(true)
			Headliner.arrived(joined)
			expect(Headliner.away(joined, RULES, false)[RULES.gold]).toBe(false)
		end)

		it("pay no attention to a screen's words while no visit is owed", function()
			local state = Headliner.new()
			Headliner.setFree(state, true, 0)
			count(state, RULES, 0, false, 0)
			count(state, RULES, 3, false, 50)
			expect(due(state, RULES, 50 + RULES.settleSeconds)).toBe(false)
			Headliner.setFree(state, true, 60)
			expect(due(state, RULES, 60 + RULES.settleSeconds)).toBe(true)
		end)
	end)

	describe("Config.Headliner", function()
		it("asks for stars a cinema can earn, with the goal that asks for the same", function()
			expect(RULES.stars >= 1 and RULES.stars <= #Config.Appeal.stars).toBe(true)
			local goal = GoalChain.byId[RULES.goal]
			assert(goal, `no goal {RULES.goal}`)
			expect(goal.kind).toBe("stars")
			expect(goal.target).toBe(RULES.stars)
			expect(goal.film).toBeNil() -- one pill on the chip: his
			local pills = 0
			for _, each in GoalChain.CHAIN do
				if each.headliner then
					pills += 1
					expect(each.id).toBe(RULES.goal)
				end
			end
			expect(pills).toBe(1)
		end)

		it("names creatures of the rarities they come at, last on their lists", function()
			local source = fs.readFile("src/shared/Creatures/init.luau")
			local function lastOf(rarity: string): string?
				local list = string.match(source, `\n\t{rarity} = (%b\{\})`)
				return if list then string.match(list, '"(%w+)" }$') else nil
			end
			expect(lastOf(RULES.tier)).toBe(RULES.species)
			expect(lastOf("Mythic")).toBe(RULES.gold)
			local tier = nil
			for _, each in Config.RarityTiers do
				if each.id == RULES.tier then
					tier = each
				end
			end
			assert(tier, `no tier {RULES.tier}`)
			expect(tier.announce).toBe(true) -- a star: its banner says why he came
		end)

		it("gives the star's own banner time to be read before he comes", function()
			local toasts = fs.readFile("src/client/Controllers/ToastController.luau")
			local seconds = tonumber(string.match(toasts, "local BANNER_SECONDS = ([%d%.]+)"))
			assert(seconds, "no BANNER_SECONDS")
			expect(RULES.settleSeconds > seconds).toBe(true)
			expect(RULES.silentSeconds > RULES.settleSeconds).toBe(true)
		end)
	end)

	describe("what the game says about him (Logic/HeadlinerWords)", function()
		local NAME = "Ciak Ciak Pellicano"
		local function star(standing: HeadlinerWords.Status): HeadlinerWords.Star
			return { name = NAME, stars = 3, status = standing }
		end

		it("reads the server's attribute, and takes anything else for away", function()
			expect(HeadlinerWords.statusOf("coming")).toBe("coming")
			expect(HeadlinerWords.statusOf("visits")).toBe("visits")
			for _, odd in { "away", "", 3, false } :: { any } do
				expect(HeadlinerWords.statusOf(odd)).toBe("away")
			end
			expect(HeadlinerWords.statusOf(nil)).toBe("away")
		end)

		it("says on each star's banner what he wants, then that he is on the way", function()
			local away, coming = star("away"), star("coming")
			expect(HeadlinerWords.banner(away, 1, "5%")).toBe(
				"Sales +5%. Earn 3 stars and Ciak Ciak Pellicano visits!"
			)
			expect(HeadlinerWords.banner(away, 2, "10%")).toBe(
				"Sales +10%. One more star and Ciak Ciak Pellicano visits!"
			)
			for _, each in { away, coming } do
				expect(HeadlinerWords.banner(each, 3, "15%")).toBe(
					"Sales +15%. Ciak Ciak Pellicano is on the way!"
				)
			end
			-- Two stars at once, or he already visits: a star is a star.
			expect(HeadlinerWords.banner(coming, 4, "20%")).toBe(
				"Sales +20%. Ciak Ciak Pellicano is on the way!"
			)
			for stars = 1, 5 do
				expect(HeadlinerWords.banner(star("visits"), stars, "5%")).toBeNil()
			end
		end)

		it("tells a builder that he waits, when their new star is his", function()
			local text = "Ciak Ciak Pellicano is on the way! Press DONE and watch the street."
			for _, standing: HeadlinerWords.Status in { "away", "coming" } :: { any } do
				local each = star(standing)
				expect(HeadlinerWords.waits(each, 2, 3)).toBe(text)
				expect(HeadlinerWords.waits(each, 1, 4)).toBe(text) -- two stars at once
				expect(HeadlinerWords.waits(each, 1, 2)).toBeNil()
				expect(HeadlinerWords.waits(each, 3, 4)).toBeNil()
			end
			expect(HeadlinerWords.waits(star("visits"), 2, 3)).toBeNil()
			-- Build mode's own button, by its name on the screen.
			local build = fs.readFile("src/client/Controllers/BuildController.luau")
			expect(string.find(build, 'text = "DONE"', 1, true) ~= nil).toBe(true)
		end)

		it("says on his first visit's banner what brought him", function()
			expect(HeadlinerWords.came(3)).toBe("came for your 3 stars!")
			expect(HeadlinerWords.came(4)).toBe("came for your 4 stars!")
		end)

		it("says on the CINEMA STARS card what his star brings", function()
			local away = star("away")
			expect(HeadlinerWords.reward(away, 2, "10%")).toBe("+10%")
			expect(HeadlinerWords.reward(away, 3, "15%")).toBe("+15% and the Pellicano!")
			expect(HeadlinerWords.reward(away, 4, "20%")).toBe("+20%")
			expect(HeadlinerWords.reward(star("visits"), 3, "15%")).toBe("+15%")
			expect(HeadlinerWords.card(away)).toBe("Ciak Ciak Pellicano only visits 3-star cinemas.")
			expect(HeadlinerWords.card(star("coming"))).toBe("Ciak Ciak Pellicano is on the way!")
			expect(HeadlinerWords.card(star("visits"))).toBe("Ciak Ciak Pellicano visits your cinema.")
		end)

		it("puts his name on the goal's pill until he comes", function()
			expect(HeadlinerWords.pill(star("away"))).toBe("PELLICANO")
			expect(HeadlinerWords.pill(star("coming"))).toBeNil()
			expect(HeadlinerWords.pill(star("visits"))).toBeNil()
			expect(HeadlinerWords.short("Pellicano")).toBe("Pellicano")
		end)

		it("fits every line where it stands", function()
			for _, standing: HeadlinerWords.Status in { "away", "coming", "visits" } :: { any } do
				local each = star(standing)
				for stars = 1, 5 do
					-- The banner's text: two lines of about 34 letters on a PC
					-- (640 px at 28), one of 60 at 14 px on a small phone.
					expect(#(HeadlinerWords.banner(each, stars, "25%") or "") <= 60).toBe(true)
				end
				-- His own banner, as BoxOffice puts it together.
				expect(#`{NAME} {HeadlinerWords.came(3)} It pays x15.` <= 60).toBe(true)
				expect(#HeadlinerWords.card(each) <= 50).toBe(true) -- the card's other lines have 60
				expect(#HeadlinerWords.plaque(standing) <= 20).toBe(true)
				expect(#(HeadlinerWords.pill(each) or "") <= 9).toBe(true) -- NEW FILM has 8
			end
		end)
	end)
end
