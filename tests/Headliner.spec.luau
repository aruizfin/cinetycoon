--!strict
-- The star guest a cinema has to earn (D-103, Logic/Headliner): he stays
-- away until it has 3 cinema stars, comes once as it earns them, and keeps
-- visiting. And what the game says about him (Logic/HeadlinerWords): every
-- line fits where it stands.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local GoalChain = require("../src/shared/Logic/GoalChain")
local Headliner = require("../src/shared/Logic/Headliner")
local HeadlinerWords = require("../src/shared/Logic/HeadlinerWords")

-- The game's own Config, as the game loads it: it makes Color3 values, and may
-- ask for a module next to it.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = {
		Color3 = (roblox :: any).Color3,
		script = { Parent = setmetatable({}, {
			__index = function(_, name)
				return name
			end,
		}) },
		require = function(name: string): any
			return luau.load(fs.readFile(`src/shared/{name}.luau`))() -- a copy of its own
		end,
	},
})()
local RULES: Headliner.Rules = Config.Headliner

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local count, status = Headliner.count, Headliner.status

	describe("the headliner's rules (D-103)", function()
		it("keep him away below his stars", function()
			local state = Headliner.new()
			expect(status(state)).toBe("away")
			for stars = 0, RULES.stars - 1 do
				expect(count(state, RULES, stars, false)).toBe(false)
				expect(status(state)).toBe("away")
			end
			local away = Headliner.away(state, RULES, false)
			expect(away[RULES.species]).toBe(true)
			expect(away[RULES.gold]).toBe(true)
		end)

		it("owe his first visit the moment the cinema earns them", function()
			local state = Headliner.new()
			count(state, RULES, 2, false)
			expect(count(state, RULES, 3, false)).toBe(true)
			expect(status(state)).toBe("coming")
			expect(count(state, RULES, 3, false)).toBe(false) -- once
			expect(count(state, RULES, 5, true)).toBe(false)
			Headliner.arrived(state)
			expect(status(state)).toBe("visits")
		end)

		it("owe no visit to a cinema that has the stars as its owner joins", function()
			local state = Headliner.new()
			expect(count(state, RULES, 4, false)).toBe(false)
			expect(status(state)).toBe("visits") -- he may come as any star does
			expect(Headliner.away(state, RULES, false)[RULES.species]).toBe(false)
		end)

		it("owe one visit at most: selling and buying the third star again brings nobody", function()
			local state = Headliner.new()
			count(state, RULES, 2, false)
			expect(count(state, RULES, 3, false)).toBe(true)
			Headliner.arrived(state)
			for _ = 1, 10 do
				expect(count(state, RULES, 2, false)).toBe(false)
				expect(status(state)).toBe("visits") -- once earned, he keeps visiting
				expect(count(state, RULES, 3, false)).toBe(false)
			end
		end)

		it("keep the visit when the star is sold before he came", function()
			local state = Headliner.new()
			count(state, RULES, 2, false)
			count(state, RULES, 3, false)
			count(state, RULES, 2, false)
			expect(status(state)).toBe("coming")
		end)

		it("let the goal the save keeps stand for the stars", function()
			local state = Headliner.new()
			expect(count(state, RULES, 0, true)).toBe(false)
			expect(status(state)).toBe("visits")
			-- He came long ago, so his gold look may come too.
			local away = Headliner.away(state, RULES, true)
			expect(away[RULES.species]).toBe(false)
			expect(away[RULES.gold]).toBe(false)
		end)

		it("never let his gold look come before him", function()
			local state = Headliner.new()
			count(state, RULES, 2, false)
			count(state, RULES, 3, false)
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
			count(joined, RULES, 3, false)
			expect(Headliner.away(joined, RULES, false)[RULES.gold]).toBe(true)
			Headliner.arrived(joined)
			expect(Headliner.away(joined, RULES, false)[RULES.gold]).toBe(false)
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

		it("tells a builder that he waits, only while he does", function()
			expect(HeadlinerWords.waits(star("coming"))).toBe(
				"Ciak Ciak Pellicano is on the way! Press Done."
			)
			expect(HeadlinerWords.waits(star("away"))).toBeNil()
			expect(HeadlinerWords.waits(star("visits"))).toBeNil()
		end)

		it("says on his first visit's banner what brought him", function()
			expect(HeadlinerWords.came(3)).toBe("came for your 3 stars!")
			expect(HeadlinerWords.came(4)).toBe("came for your 4 stars!")
		end)

		it("says on the CINEMA STARS card what his star brings", function()
			local away = star("away")
			expect(HeadlinerWords.reward(away, 1, "5%")).toBe("1 star (+5%)")
			expect(HeadlinerWords.reward(away, 2, "10%")).toBe("2 stars (+10%)")
			expect(HeadlinerWords.reward(away, 3, "15%")).toBe("3 stars and the Pellicano!")
			expect(HeadlinerWords.reward(away, 4, "20%")).toBe("4 stars (+20%)")
			expect(HeadlinerWords.reward(star("visits"), 3, "15%")).toBe("3 stars (+15%)")
			expect(HeadlinerWords.card(away)).toBe("Ciak Ciak Pellicano only visits 3-star cinemas.")
			expect(HeadlinerWords.card(star("coming"))).toBe("Ciak Ciak Pellicano is on the way!")
			expect(HeadlinerWords.card(star("visits"))).toBe("Ciak Ciak Pellicano visits your cinema.")
		end)

		it("puts his name on the goal's pill until he comes", function()
			expect(HeadlinerWords.pill(star("away"))).toBe("Pellicano")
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
				expect(#(HeadlinerWords.waits(each) or "") <= 53).toBe(true) -- one line on an iPhone 7, as StarWait.notice
				expect(#(HeadlinerWords.pill(each) or "") <= 9).toBe(true) -- NEW FILM has 8
			end
		end)
	end)
end
