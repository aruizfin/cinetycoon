--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GoalChain = require("../src/shared/Logic/GoalChain")
local IconAtlas = require("../src/shared/Logic/IconAtlas")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")

-- Config uses Roblox types (Color3), so read the upgrades from its text.
local function upgradeEntry(id: string): { [string]: number | string }?
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, `\n\t{id} = (%b\{\})`)
	if block == nil then
		return nil
	end
	local entry: { [string]: number | string } = {}
	for key, value in string.gmatch(block, "(%w+) = ([^,\n]+),") do
		local number = tonumber(value)
		entry[key] = if number then number else string.gsub(value, '"', "")
	end
	return entry
end

local function price(amount: number): string
	return `${amount}`
end

-- The starter cinema's seats, screens and decorations (BuildCatalog.starter,
-- as a new save gets it), counted as Systems/Goals counts them: its own
-- decorations are gifts and don't count (D-056).
local function starterCounts(): (number, number, number)
	local seats, screens, decor = 0, 0, 0
	for _, entry in BuildGrid.fromStarter(BuildCatalog.starter, 1) do
		local item = BuildCatalog.byId[entry.itemId]
		if item and item.seats then
			seats += #item.seats
		end
		if entry.itemId == "screen" then
			screens += 1
		end
		if item and (item.category == "Decor" or item.category == "Lights") and not entry.gift then
			decor += 1
		end
	end
	return seats, screens, decor
end

local function facts(
	seats: number,
	screens: number,
	land: number,
	decor: number,
	upgrades: { [string]: number },
	named: boolean?,
	crowd: number?,
	tickets: number?
): GoalChain.Facts
	return {
		seats = seats,
		screens = screens,
		land = land,
		decor = decor,
		upgrades = upgrades,
		named = named == true,
		crowd = crowd or 0,
		tickets = tickets or 0,
	}
end

-- Config.FILM_TITLES and Config.OPENING_FILMS, read from Config's text
-- (Config uses Roblox types).
local function titlesIn(name: string): { string }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, `local {name}: \{ string \} = (%b\{\})`)
	assert(block, `{name} not found in Config.luau`)
	local list = {}
	for title in string.gmatch(block, '"([^"]+)"') do
		table.insert(list, title)
	end
	return list
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the chain (D-054)", function()
		it("has unique ids, phone-short texts, whole rewards and icons that exist", function()
			local seen: { [string]: true } = {}
			expect(#GoalChain.CHAIN >= 10).toBe(true)
			for index, goal in GoalChain.CHAIN do
				assert(not seen[goal.id], `{goal.id} twice`)
				seen[goal.id] = true
				assert(#goal.text > 0 and #goal.text <= GoalChain.MAX_TEXT_LENGTH, `{goal.id}: "{goal.text}"`)
				assert(goal.reward > 0 and goal.reward == math.floor(goal.reward), `{goal.id} reward`)
				assert(IconAtlas.CELLS[goal.icon] ~= nil, `{goal.id} icon {goal.icon}`)
				assert(goal.target > 0, `{goal.id} target`)
				expect(GoalChain.byId[goal.id]).toBe(goal)
				expect(GoalChain.number(goal.id)).toBe(index)
			end
			expect(GoalChain.number("nope")).toBeNil()
		end)

		it(
			"sends every tap somewhere real: an upgrade's card, the land, a build tab, the name card or the booth hint",
			function()
				for _, goal in GoalChain.CHAIN do
					local ok = goal.go == "Land"
						or goal.go == "Name"
						or goal.go == "Booth"
						or table.find(BuildCatalog.categories, goal.go) ~= nil
						or upgradeEntry(goal.go) ~= nil
					assert(ok, `{goal.id} goes to {goal.go}`)
					if goal.kind == "name" then
						expect(goal.go).toBe("Name")
					elseif goal.kind == "level" then
						expect(goal.go).toBe(goal.upgrade) -- its own card
					elseif goal.kind == "land" then
						expect(goal.go).toBe("Land")
					elseif goal.kind == "seats" then
						expect(goal.go).toBe("Seating")
					elseif goal.kind == "decor" then
						expect(goal.go).toBe("Decor")
					elseif goal.kind == "crowd" then
						expect(goal.go).toBe("Booth") -- sell tickets yourself (D-083)
					elseif goal.kind == "tickets" then
						expect(goal.go).toBe("TicketBooth")
					else
						expect(goal.go).toBe("Screens")
					end
				end
			end
		)

		it("only asks for upgrade levels that exist", function()
			for _, goal in GoalChain.CHAIN do
				if goal.kind == "level" then
					local id = goal.upgrade
					assert(id, `{goal.id} names no upgrade`)
					local entry = upgradeEntry(id)
					assert(entry, `{goal.id}: no upgrade {id} in Config`)
					expect(entry.id).toBe(id)
					assert((entry.maxLevel :: number) >= goal.target, `{goal.id} past {id}'s top level`)
				else
					expect(goal.upgrade).toBeNil()
				end
			end
		end)

		it("starts with naming the cinema, the moment the guide ends (D-058)", function()
			local first = GoalChain.CHAIN[1]
			expect(first.id).toBe("name")
			expect(first.kind).toBe("name")
			expect(first.text).toBe("Name your cinema")
			expect(first.target).toBe(1)
			expect(first.reward).toBe(50)
			expect(first.upgrade).toBeNil()
			local new = facts(12, 1, 4, 2, ProfileSchema.new().upgrades)
			expect(GoalChain.isDone(first, new)).toBe(false) -- a new save has no name
			expect(GoalChain.isDone(first, facts(12, 1, 4, 2, {}, true))).toBe(true)
		end)

		it("starts just past the starter cinema, so every goal is something to do", function()
			local seats, screens, decor = starterCounts()
			local first = GoalChain.CHAIN[2] -- the first after naming the cinema
			expect(first.kind).toBe("seats")
			expect(first.target).toBe(seats + 4)
			-- Said as a total: the guide's build step adds a seat before it shows.
			expect(first.text).toBe("Reach 16 seats")
			expect(decor).toBe(0) -- the starter's decorations are gifts (D-056)
			expect(GoalChain.byId.decor5.target).toBe(decor + 3) -- "Buy 3 decorations"
			local new = facts(seats, screens, 4, decor, ProfileSchema.new().upgrades)
			expect(#GoalChain.catchUp({}, new)).toBe(0) -- a new save has nothing done
		end)

		it("never asks for more of a thing than an earlier goal of its kind (each goal is new)", function()
			local most: { [string]: number } = {}
			for _, goal in GoalChain.CHAIN do
				local key = if goal.kind == "level" then `level:{goal.upgrade}` else goal.kind
				local before = most[key] or 0
				assert(goal.target > before, `{goal.id} asks for {goal.target}, after {before}`)
				most[key] = goal.target
			end
		end)

		it("asks for the land a screen needs before the screen, and seats a screen room holds", function()
			local screen = BuildCatalog.byId.screen
			local landNeeded = screen.landNeeded
			assert(landNeeded, "the screen's landNeeded")
			local audience = screen.audience
			assert(audience, "the screen's audience")
			local land, screens = 4, 1
			for _, goal in GoalChain.CHAIN do
				if goal.kind == "land" then
					land = math.max(land, goal.target)
				elseif goal.kind == "screens" then
					assert(
						land >= landNeeded[goal.target],
						`{goal.id} before {landNeeded[goal.target]} tiles`
					)
					screens = goal.target
				elseif goal.kind == "seats" then
					assert(
						goal.target <= audience * screens,
						`{goal.id}: {goal.target} seats in {screens} screen(s)`
					)
				end
			end
			expect(GoalChain.byId.seats24.target).toBe(audience) -- "Fill your screen"
		end)

		it("pays what the docs say: $9,725 in all, the most for the last goal", function()
			local total, firstHalf = 0, 0
			local count = #GoalChain.CHAIN
			for index, goal in GoalChain.CHAIN do
				total += goal.reward
				if index <= count / 2 then
					firstHalf += goal.reward
				end
				assert(goal.reward <= GoalChain.CHAIN[count].reward, `{goal.id} pays more than the last goal`)
			end
			expect(GoalChain.totalReward()).toBe(total)
			expect(total).toBe(9725)
			expect(total - firstHalf > firstHalf * 2).toBe(true) -- later goals pay more
		end)
	end)

	describe("films (D-083)", function()
		it("gives each film not in the opening reel with exactly one goal", function()
			local titles = titlesIn("FILM_TITLES")
			local opening = titlesIn("OPENING_FILMS")
			expect(#titles).toBe(14)
			expect(#opening).toBe(6)
			local given: { [string]: string } = {}
			for _, goal in GoalChain.CHAIN do
				local film = goal.film
				if film then
					assert(table.find(titles, film), `{goal.id} gives "{film}", not a film in Config`)
					assert(not table.find(opening, film), `{goal.id} gives "{film}", which a new save owns`)
					assert(given[film] == nil, `"{film}" given by {given[film]} and {goal.id}`)
					given[film] = goal.id
				end
			end
			for _, title in titles do
				local owned = table.find(opening, title) ~= nil
				assert(owned or given[title] ~= nil, `nothing gives "{title}"`)
			end
		end)

		it("gives the first films early, one every few goals, and all of them before screen 3", function()
			local numbers: { number } = {}
			for index, goal in GoalChain.CHAIN do
				if goal.film then
					table.insert(numbers, index)
				end
			end
			expect(numbers).toEqual({ 2, 3, 5, 8, 10, 13, 19, 26 })
			expect(numbers[#numbers] < #GoalChain.CHAIN).toBe(true)
		end)

		it("has goals you do rather than buy: a packed show and tickets sold", function()
			local packed = GoalChain.byId.packedshow
			expect(packed.kind).toBe("crowd")
			expect(GoalChain.number("packedshow")).toBe(GoalChain.number("cleaner3") :: number + 1)
			expect(GoalChain.progress(packed, facts(24, 1, 6, 3, {}, true, 17))).toBe(17)
			expect(GoalChain.isDone(packed, facts(24, 1, 6, 3, {}, true, 20))).toBe(true)
			local sold = GoalChain.byId.tickets1000
			expect(GoalChain.number("tickets1000")).toBe(GoalChain.number("screen3") :: number - 1)
			expect(GoalChain.progress(sold, facts(48, 2, 10, 3, {}, true, 0, 640))).toBe(640)
			expect(GoalChain.isDone(sold, facts(48, 2, 10, 3, {}, true, 0, 1000))).toBe(true)
		end)
	end)

	describe("judging", function()
		it("reads the fact a goal counts", function()
			local f = facts(18, 2, 7, 4, { TicketBooth = 4, Cleaner = 1 })
			expect(GoalChain.progress(GoalChain.byId.decor5, f)).toBe(4)
			expect(GoalChain.progress(GoalChain.byId.seats20, f)).toBe(18)
			expect(GoalChain.progress(GoalChain.byId.screen3, f)).toBe(2)
			expect(GoalChain.progress(GoalChain.byId.land10, f)).toBe(7)
			expect(GoalChain.progress(GoalChain.byId.booth5, f)).toBe(4)
			expect(GoalChain.progress(GoalChain.byId.cashier, f)).toBe(0) -- not hired
			expect(GoalChain.isDone(GoalChain.byId.cleaner, f)).toBe(true)
			expect(GoalChain.isDone(GoalChain.byId.booth5, f)).toBe(false)
			expect(GoalChain.isDone(GoalChain.byId.land6, f)).toBe(true)
		end)

		it("shows the first goal not done, in chain order, and nothing after the last", function()
			local goal, index = GoalChain.current({})
			expect(goal).toBe(GoalChain.CHAIN[1])
			expect(index).toBe(1)
			-- A later goal done early does not skip an earlier one.
			goal, index = GoalChain.current({ "cleaner", "land5" })
			expect(goal).toBe(GoalChain.CHAIN[1])
			goal, index = GoalChain.current({ "seats16", "booth3" })
			expect(goal and goal.id).toBe("name") -- named last: still the goal shown
			expect(index).toBe(1)
			goal, index = GoalChain.current({ "name", "seats16", "booth3" })
			expect(goal and goal.id).toBe("decor5")
			expect(index).toBe(4)
			goal, index = GoalChain.current(GoalChain.firstIds(#GoalChain.CHAIN))
			expect(goal).toBeNil()
			expect(index).toBe(#GoalChain.CHAIN + 1)
		end)

		it("cleans a save: known ids, each once, in chain order", function()
			expect(GoalChain.clean({ "cleaner", "junk", 5, "seats16", "cleaner", "name" })).toEqual({
				"name",
				"seats16",
				"cleaner",
			})
			expect(GoalChain.clean("junk")).toEqual({})
			expect(GoalChain.clean(nil)).toEqual({})
			expect(GoalChain.clean({ cleaner = true })).toEqual({})
		end)

		it("catches up every goal a cinema already meets, and keeps the ones done before", function()
			local f = facts(24, 1, 6, 2, { TicketBooth = 3, Cleaner = 1 }, true)
			local done = GoalChain.catchUp({ "hotdog" }, f)
			expect(done).toEqual({
				"name",
				"seats16",
				"booth3",
				"cleaner",
				"seats20",
				"land5",
				"seats24",
				"hotdog",
				"land6",
			})
			local goal = GoalChain.current(done)
			expect(goal and goal.id).toBe("decor5") -- 2 bought decorations are not 3
		end)

		it("lists the first goals for /goals N", function()
			expect(GoalChain.firstIds(0)).toEqual({})
			expect(GoalChain.firstIds(4)).toEqual({ "name", "seats16", "booth3", "decor5" })
			expect(#GoalChain.firstIds(999)).toBe(#GoalChain.CHAIN)
			expect(GoalChain.firstIds(-2)).toEqual({})
		end)
	end)

	describe("the chip's bar", function()
		it("counts seats, tiles, screens and levels, never past the target", function()
			local share, words = GoalChain.barOf(GoalChain.byId.seats16, 13, 0, 0, price)
			expect(words).toBe("13/16 seats")
			expect(share).toBe(13 / 16)
			_, words = GoalChain.barOf(GoalChain.byId.land10, 6, 1200, 9999, price)
			expect(words).toBe("6/10 tiles") -- a count goal stays a count with cash to spare
			_, words = GoalChain.barOf(GoalChain.byId.booth3, 1, 82, 10, price)
			expect(words).toBe("Lv 1/3")
			share, words = GoalChain.barOf(GoalChain.byId.seats20, 31, 0, 0, price)
			expect(words).toBe("20/20 seats")
			expect(share).toBe(1)
		end)

		it("shows a one-purchase goal as your cash toward its price", function()
			local share, words = GoalChain.barOf(GoalChain.byId.cleaner, 0, 400, 100, price)
			expect(words).toBe("$100 / $400")
			expect(share).toBe(0.25)
			share, words = GoalChain.barOf(GoalChain.byId.cleaner, 0, 400, 400, price)
			expect(words).toBe("Ready to buy!")
			expect(share).toBe(1)
			share, words = GoalChain.barOf(GoalChain.byId.screen2, 1, 2500, -50, price)
			expect(words).toBe("$0 / $2500")
			expect(share).toBe(0)
		end)

		it("asks for a name until the cinema has one", function()
			local share, words = GoalChain.barOf(GoalChain.byId.name, 0, 0, 5000, price)
			expect(words).toBe("Tap to pick a name")
			expect(share).toBe(0)
			share, words = GoalChain.barOf(GoalChain.byId.name, 1, 0, 0, price)
			expect(words).toBe("Named!")
			expect(share).toBe(1)
			expect(GoalChain.progress(GoalChain.byId.name, facts(0, 0, 0, 0, {}, true))).toBe(1)
			expect(GoalChain.progress(GoalChain.byId.name, facts(0, 0, 0, 0, {}))).toBe(0)
		end)

		it("shows a packed show as the best one so far, and tickets as a count", function()
			local share, words = GoalChain.barOf(GoalChain.byId.packedshow, 14, 0, 900, price)
			expect(words).toBe("Best show: 14/20")
			expect(share).toBe(0.7)
			_, words = GoalChain.barOf(GoalChain.byId.tickets1000, 640, 0, 900, price)
			expect(words).toBe("640/1000 tickets")
		end)

		it("falls back to the count when there is nothing to buy", function()
			local _, words = GoalChain.barOf(GoalChain.byId.screen2, 1, 0, 5000, price)
			expect(words).toBe("1/2 screens")
			_, words = GoalChain.barOf(GoalChain.byId.cleaner, 0, 0, 5000, price)
			expect(words).toBe("Lv 0/1")
		end)
	end)
end
