--!strict
-- Cinema stars (D-082, PROPOSED; docs/33-CINEMA-STARS.md): what each
-- decoration adds, the spam guard, the stars and what they pay, the numbers
-- Config and tools/economy-sim hold, and where the starter cinema stands.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local Appeal = require("../src/shared/Logic/Appeal")
local BuildCatalog = require("../src/shared/BuildCatalog")

-- Config uses Roblox types (Color3), so load only its Appeal table from
-- its text: plain numbers and strings. The sim holds a copy (PROPOSED.appeal).
local function rulesIn(path: string, pattern: string): Appeal.Rules
	local source = fs.readFile(path)
	local block = string.match(source, pattern)
	assert(block, `the Appeal table was not found in {path}`)
	return luau.load(`return {block}`)() :: Appeal.Rules
end

local RULES = rulesIn("src/shared/Config.luau", "\n\tAppeal = (%b{})")
local SIM_RULES = rulesIn("tools/economy-sim.luau", "\n\tappeal = (%b{})")

local function find(itemId: string): Appeal.ItemDef?
	return BuildCatalog.byId[itemId]
end

local function starterIds(): { string }
	local ids = {}
	for _, entry in BuildCatalog.starter do
		table.insert(ids, entry.itemId)
	end
	return ids
end

local function decorations(): { Appeal.ItemDef }
	local list = {}
	for _, def in BuildCatalog.items do
		if Appeal.pointsOf(RULES, def) > 0 then
			table.insert(list, def)
		end
	end
	return list
end

local function with(ids: { string }, ...: string): { string }
	local copy = table.clone(ids)
	for _, id in { ... } do
		table.insert(copy, id)
	end
	return copy
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

-- The least cash that adds `points` to the starter cinema: its gifts already
-- count toward the first few of each item (D-100).
local function leastCash(points: number): number
	local standing: { [string]: number } = {}
	for _, id in starterIds() do
		standing[id] = (standing[id] or 0) + 1
	end
	local best = table.create(points + 1, math.huge) -- best[p + 1]: the least cash for p points or more
	best[1] = 0
	for _, def in decorations() do
		local adds = Appeal.pointsOf(RULES, def)
		for _ = (standing[def.id] or 0) + 1, if def.award then 0 else RULES.perKind do
			for have = points, 0, -1 do
				local to = math.min(points, have + adds)
				best[to + 1] = math.min(best[to + 1], best[have + 1] + def.price)
			end
		end
	end
	return best[points + 1]
end

-- The decorations cash buys: all but the awards (D-093), which cost nothing
-- and are won.
local function bought(): { Appeal.ItemDef }
	local list = {}
	for _, def in decorations() do
		if not def.award then
			table.insert(list, def)
		end
	end
	return list
end

-- A made-up catalog: a $10 decoration, a gold style of it, a $5,000 one
-- and a seat.
local TOY: { [string]: Appeal.ItemDef } = {
	vase = { id = "vase", category = "Decor", price = 10 },
	vase_gold = { id = "vase_gold", category = "Decor", price = 10, styleOf = "vase" },
	statue = { id = "statue", category = "Lights", price = 5000 },
	seat = { id = "seat", category = "Seats", price = 50 },
}

local function toy(itemId: string): Appeal.ItemDef?
	return TOY[itemId]
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the numbers", function()
		it("are the same in Config and the economy sim", function()
			expect(SIM_RULES).toEqual(RULES)
		end)

		it("count the Lights and Decor tabs, as the 'Buy 3 decorations' goal does (Systems/Goals)", function()
			expect(RULES.tabs).toEqual({ "Lights", "Decor" })
		end)

		it("go up step by step: pricier items add more, each star needs more", function()
			for index = 2, #RULES.byPrice do
				expect(RULES.byPrice[index].upTo > RULES.byPrice[index - 1].upTo).toBe(true)
				expect(RULES.byPrice[index].points > RULES.byPrice[index - 1].points).toBe(true)
			end
			expect(RULES.byPrice[#RULES.byPrice].upTo).toBe(math.huge)
			for index = 2, #RULES.stars do
				expect(RULES.stars[index] > RULES.stars[index - 1]).toBe(true)
			end
		end)

		it("never pay as much as the 2x Cash pass: five stars are +25%", function()
			expect(near(Appeal.multiplier(RULES, #RULES.stars), 1.25)).toBe(true)
			expect(Appeal.multiplier(RULES, #RULES.stars) < 2).toBe(true)
		end)
	end)

	describe("pointsOf", function()
		it("gives a decoration the appeal of the first price step it fits under", function()
			local function at(price: number): number
				return Appeal.pointsOf(RULES, { id = "x", category = "Decor", price = price })
			end
			expect(at(10)).toBe(5)
			expect(at(15)).toBe(5)
			expect(at(16)).toBe(10)
			expect(at(35)).toBe(10)
			expect(at(80)).toBe(20)
			expect(at(600)).toBe(50)
			expect(at(2500)).toBe(100)
			expect(at(1e9)).toBe(100)
		end)

		it("adds less for each dollar on a pricier decoration", function()
			local bin = BuildCatalog.byId.bin
			local trophy = BuildCatalog.byId.star_trophy
			local binEach = Appeal.pointsOf(RULES, bin) / bin.price
			local trophyEach = Appeal.pointsOf(RULES, trophy) / trophy.price
			expect(binEach > 10 * trophyEach).toBe(true)
		end)

		it("gives every light and decoration in the catalog some appeal", function()
			for _, def in BuildCatalog.items do
				if (def.category == "Lights" or def.category == "Decor") and not def.photos then
					expect(Appeal.pointsOf(RULES, def) > 0).toBe(true)
				end
			end
		end)

		it("gives seats, walls, floors, screens and counters none (seats stay a look, D-030)", function()
			for _, def in BuildCatalog.items do
				if def.category ~= "Lights" and def.category ~= "Decor" then
					expect(Appeal.pointsOf(RULES, def)).toBe(0)
				end
			end
		end)
	end)

	describe("score", function()
		it("counts the first 4 of each item, and the rest add nothing", function()
			local ids = {}
			for _ = 1, 200 do
				table.insert(ids, "vase")
			end
			local score = Appeal.score(RULES, toy, ids)
			expect(score.points).toBe(4 * 5)
			expect(score.counted.vase).toBe(200)
		end)

		it("counts an item's styles with it", function()
			local score = Appeal.score(RULES, toy, { "vase", "vase", "vase", "vase_gold", "vase_gold" })
			expect(score.points).toBe(4 * 5)
			expect(score.counted.vase).toBe(5)
			expect(score.counted.vase_gold).toBeNil()
		end)

		it("skips items it doesn't know and items that add nothing", function()
			local score = Appeal.score(RULES, toy, { "seat", "seat", "gone", "statue" })
			expect(score.points).toBe(100)
			expect(score.counted.seat).toBeNil()
			expect(score.counted.gone).toBeNil()
		end)

		it("gives the starter cinema 130 appeal and no star: its gifts count", function()
			local score = Appeal.score(RULES, find, starterIds())
			expect(score.points).toBe(130)
			expect(score.stars).toBe(0)
		end)

		it("asks for real decorating before the first star: about $280 at the very least (D-100)", function()
			-- It took one $20 plant: "I'm getting them too easy, I already have 1
			-- star" (Andres's playtest of 2026-12-27). Within a tenth: another
			-- gift in the starter cinema, or a new lamp in the catalog, moves
			-- these a little, and that changes nothing for the player.
			local start = Appeal.score(RULES, find, starterIds())
			local least = { 280, 820, 1800, 3385, 6520 } -- docs/33-CINEMA-STARS.md
			for star, at in RULES.stars do
				local cost = leastCash(at - start.points)
				expect(cost >= least[star] * 0.9 and cost <= least[star] * 1.1).toBe(true)
			end
			-- The three decorations the goal before it asks for aren't enough,
			-- unless they are dear ones.
			for _, def in bought() do
				if def.price <= 150 then
					local three = Appeal.score(RULES, find, with(starterIds(), def.id, def.id, def.id))
					expect(three.stars).toBe(0)
				end
			end
		end)

		it("earns no star with cheap items only ($15 or less, as many as you like)", function()
			local ids = starterIds()
			for _, def in bought() do
				if def.price <= 15 then
					for _ = 1, 50 do
						table.insert(ids, def.id)
					end
				end
			end
			expect(Appeal.score(RULES, find, ids).stars).toBe(0)
		end)

		it("has room for five stars in the catalog, without an award", function()
			local ids = {}
			for _, def in bought() do
				for _ = 1, RULES.perKind do
					table.insert(ids, def.id)
				end
			end
			local score = Appeal.score(RULES, find, ids)
			expect(score.points).toBe(2140)
			expect(score.stars).toBe(#RULES.stars)
		end)

		it("gives an award as much as the priciest decoration, though it costs nothing (D-093)", function()
			local awards = {}
			for _, def in BuildCatalog.items do
				if def.award and not def.photos then
					table.insert(awards, def.id)
					expect(def.price).toBe(0)
					expect(Appeal.pointsOf(RULES, def)).toBe(100)
				end
			end
			expect(#awards).toBe(9)
			expect(RULES.award).toBe(Appeal.pointsOf(RULES, BuildCatalog.byId.star_trophy))
			expect(Appeal.score(RULES, find, awards).points).toBe(900)
			-- One of each: the second is not even for sale, and its card says MAX.
			local one = Appeal.score(RULES, find, { awards[1] })
			expect(Appeal.adds(RULES, one, BuildCatalog.byId[awards[2]])).toBe(100)
		end)
	end)

	describe("the Star Wall (D-103)", function()
		it("adds what its photos are worth, once, and nothing by itself", function()
			expect(Appeal.pointsOf(RULES, BuildCatalog.byId.star_wall)).toBe(0)
			local ids = { "plant", "star_wall" }
			local plant = Appeal.score(RULES, find, { "plant" }).points
			expect(Appeal.score(RULES, find, ids).points).toBe(plant)
			expect(Appeal.score(RULES, find, ids, 50).points).toBe(plant + 50)
			-- Photos nobody can see add nothing, and a second wall no more.
			expect(Appeal.score(RULES, find, { "plant" }, 50).points).toBe(plant)
			expect(Appeal.score(RULES, find, { "star_wall", "star_wall" }, 50).points).toBe(50)
			expect(Appeal.score(RULES, find, { "star_wall" }, RULES.stars[1]).stars).toBe(1)
		end)
	end)

	describe("stars", function()
		it("are earned at each step's appeal", function()
			expect(Appeal.starsFor(RULES, 0)).toBe(0)
			expect(Appeal.starsFor(RULES, 249)).toBe(0)
			expect(Appeal.starsFor(RULES, 250)).toBe(1)
			expect(Appeal.starsFor(RULES, 449)).toBe(1)
			expect(Appeal.starsFor(RULES, 450)).toBe(2)
			expect(Appeal.starsFor(RULES, 1499)).toBe(4)
			expect(Appeal.starsFor(RULES, 1500)).toBe(5)
			expect(Appeal.starsFor(RULES, 1e6)).toBe(5)
		end)

		it("make every sale pay 5% more each, whole stars only", function()
			expect(Appeal.multiplier(RULES, 0)).toBe(1)
			expect(near(Appeal.multiplier(RULES, 1), 1.05)).toBe(true)
			expect(near(Appeal.multiplier(RULES, 3), 1.15)).toBe(true)
			expect(near(Appeal.multiplier(RULES, 3.9), 1.15)).toBe(true)
			expect(near(Appeal.multiplier(RULES, 9), 1.25)).toBe(true)
			expect(Appeal.multiplier(RULES, -2)).toBe(1)
		end)

		it("say their bonus as players read it", function()
			expect(Appeal.bonusText(RULES, 0)).toBe("+0%")
			expect(Appeal.bonusText(RULES, 3)).toBe("+15%")
			expect(Appeal.bonusText(RULES, 5)).toBe("+25%")
		end)

		it("read as one star each on the street sign, none at none", function()
			expect(Appeal.starsText(RULES, 0)).toBe("")
			expect(Appeal.starsText(RULES, 1)).toBe("⭐")
			expect(Appeal.starsText(RULES, 3)).toBe("⭐⭐⭐")
			expect(Appeal.starsText(RULES, 9)).toBe("⭐⭐⭐⭐⭐") -- never more than there are
		end)

		it("give the meter its two ends, and none at the top star", function()
			local nextAt, floorAt = Appeal.nextStar(RULES, 0)
			expect(nextAt).toBe(250)
			expect(floorAt).toBe(0)
			nextAt, floorAt = Appeal.nextStar(RULES, 720)
			expect(nextAt).toBe(750)
			expect(floorAt).toBe(450)
			nextAt, floorAt = Appeal.nextStar(RULES, 2140)
			expect(nextAt).toBeNil()
			expect(floorAt).toBe(1500)
		end)
	end)

	describe("wholeDollars", function()
		it("pays a sale's whole dollars and carries the rest to the next one", function()
			local dollars, carry = Appeal.wholeDollars(5.75, 0) -- a $5 ticket at three stars
			expect(dollars).toBe(5)
			expect(near(carry, 0.75)).toBe(true)
			dollars, carry = Appeal.wholeDollars(5.75, carry)
			expect(dollars).toBe(6)
			expect(near(carry, 0.5)).toBe(true)
		end)

		it("pays the whole bonus over many sales", function()
			local paid, carry = 0, 0
			for _ = 1, 100 do
				local dollars
				dollars, carry = Appeal.wholeDollars(5 * Appeal.multiplier(RULES, 1), carry)
				paid += dollars
			end
			expect(paid).toBe(525) -- 100 tickets of $5 at +5%
			expect(carry < 1).toBe(true)
		end)

		it("leaves whole sales whole, even with a float's error", function()
			local dollars, carry = Appeal.wholeDollars(15, 0)
			expect(dollars).toBe(15)
			expect(carry).toBe(0)
			dollars, carry = Appeal.wholeDollars(5 * 1.2, 0) -- 6.000000000000001 or 5.999999999999999
			expect(dollars).toBe(6)
			expect(math.abs(carry) < 1e-6).toBe(true)
			expect((Appeal.wholeDollars(0, 0))).toBe(0)
		end)
	end)

	describe("adds", function()
		it("says what one more adds: its appeal, then nothing past the 4th", function()
			local vase = TOY.vase
			local three = Appeal.score(RULES, toy, { "vase", "vase", "vase" })
			expect(Appeal.adds(RULES, three, vase)).toBe(5)
			local four = Appeal.score(RULES, toy, { "vase", "vase", "vase", "vase_gold" })
			expect(Appeal.adds(RULES, four, vase)).toBe(0)
			expect(Appeal.adds(RULES, four, TOY.vase_gold)).toBe(0)
			expect(Appeal.adds(RULES, four, TOY.statue)).toBe(100)
			expect(Appeal.adds(RULES, four, TOY.seat)).toBe(0)
		end)
	end)
end
