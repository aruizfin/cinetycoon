--!strict
local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local GoalChain = require("../src/shared/Logic/GoalChain")
local IconAtlas = require("../src/shared/Logic/IconAtlas")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")

local function upgradeEntry(id: string): any
	return GameConfig.Upgrades[id]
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
	tickets: number?,
	stars: number?,
	upstairs: number?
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
		stars = stars or 0,
		upstairs = upstairs or 0,
	}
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
				-- Cash, or an award instead (D-093): never nothing, never both.
				assert(goal.reward >= 0 and goal.reward == math.floor(goal.reward), `{goal.id} reward`)
				assert(
					(goal.reward > 0) == (goal.award == nil),
					`{goal.id} pays cash and an award, or neither`
				)
				assert(IconAtlas.CELLS[goal.icon] ~= nil, `{goal.id} icon {goal.icon}`)
				assert(goal.target > 0, `{goal.id} target`)
				expect(GoalChain.byId[goal.id]).toBe(goal)
				expect(GoalChain.number(goal.id)).toBe(index)
			end
			expect(GoalChain.number("nope")).toBeNil()
		end)

		it(
			"sends every tap somewhere real: a card, the land, a build tab, Floor 2, the Staff menu or the booth hint",
			function()
				for _, goal in GoalChain.CHAIN do
					local ok = goal.go == "Land"
						or goal.go == "Name"
						or goal.go == "Booth"
						or goal.go == "Staff"
						or goal.go == "Upstairs"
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
					elseif goal.kind == "decor" or goal.kind == "stars" then
						expect(goal.go).toBe("Decor") -- decorations are what earns stars (D-082)
					elseif goal.kind == "crowd" then
						expect(goal.go).toBe("Booth") -- sell tickets yourself (D-083)
					elseif goal.kind == "tickets" then
						-- The booth has levels left to buy at 1,000 tickets. The
						-- early ones (D-100) are for selling, and by the late ones
						-- (D-093) it has them all: they give a hint.
						expect(goal.go).toBe(if goal.target == 1000 then "TicketBooth" else "Booth")
					elseif goal.kind == "staff" then
						expect(goal.go).toBe("Staff")
					elseif goal.kind == "upstairs" then
						expect(goal.go).toBe("Upstairs")
					else
						expect(goal.kind).toBe("screens")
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
				local each = goal.each
				if goal.kind == "staff" then
					assert(each, `{goal.id}: no level to train them to`)
					expect(goal.target).toBe(each * #GoalChain.STAFF)
					for _, id in GoalChain.STAFF do
						local entry = upgradeEntry(id)
						assert(
							entry and (entry.maxLevel :: number) >= each,
							`{goal.id} past {id}'s top level`
						)
						expect(entry.category).toBe("Staff")
					end
				else
					expect(each).toBeNil()
				end
			end
		end)

		it("only asks for land and stars there are (D-093)", function()
			local starCount = #GameConfig.Appeal.stars
			expect(GoalChain.byId.land16.target).toBe(GameConfig.Land.cols * GameConfig.Land.rows)
			expect(GoalChain.byId.stars5.target).toBe(starCount)
			for _, goal in GoalChain.CHAIN do
				if goal.kind == "land" then
					assert(goal.target <= GoalChain.byId.land16.target, goal.id)
				elseif goal.kind == "stars" then
					assert(goal.target <= starCount, goal.id)
				end
			end
		end)

		it("starts with naming the cinema, the moment the guide ends (D-058)", function()
			local first = GoalChain.CHAIN[1]
			expect(first.id).toBe("name")
			expect(first.kind).toBe("name")
			expect(first.text).toBe("Name your cinema")
			expect(first.target).toBe(1)
			expect(first.reward).toBe(25)
			expect(first.upgrade).toBeNil()
			local new = facts(12, 1, 4, 2, ProfileSchema.new().upgrades)
			expect(GoalChain.isDone(first, new)).toBe(false) -- a new save has no name
			expect(GoalChain.isDone(first, facts(12, 1, 4, 2, {}, true))).toBe(true)
		end)

		it("starts just past the starter cinema, so every goal is something to do", function()
			local seats, screens, decor = starterCounts()
			local first = GoalChain.byId.seats16 -- the first thing to build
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
			-- "Fill 3 screens" and "Fill 4 screens" mean every seat of them.
			expect(GoalChain.byId.seats72.target).toBe(audience * 3)
			expect(GoalChain.byId.seats96.target).toBe(audience * screen.maxCount)
		end)

		it("pays what the docs say: $53,225 in all, later goals more", function()
			local total, toScreen3, firstHalf = 0, 0, 0
			local most = 0
			local count = #GoalChain.CHAIN
			for index, goal in GoalChain.CHAIN do
				total += goal.reward
				if index <= GoalChain.number("screen3") :: number then
					toScreen3 += goal.reward
				end
				if index <= count / 2 then
					firstHalf += goal.reward
				end
				most = math.max(most, goal.reward)
			end
			expect(GoalChain.totalReward()).toBe(total)
			expect(toScreen3).toBe(14725) -- about an hour (D-100)
			expect(total).toBe(53225)
			expect(total - firstHalf > firstHalf * 2).toBe(true)
			expect(most).toBe(GoalChain.byId.wings5.reward) -- the last goal that asks for cash
		end)
	end)

	describe("the first half hour (D-100)", function()
		it("starts with selling, not shopping: a name, 25 tickets, then the first seats", function()
			expect(GoalChain.firstIds(3)).toEqual({ "name", "tickets25", "seats16" })
			expect(GoalChain.byId.tickets25.target).toBe(25)
		end)

		it("brings the helpers one at a time, with something to enjoy between them", function()
			local hires: { number } = {}
			for index, goal in GoalChain.CHAIN do
				if
					goal.kind == "level"
					and goal.target == 1
					and table.find(GoalChain.STAFF, goal.upgrade or "")
				then
					table.insert(hires, index)
					expect(goal.film).toBeNil() -- never a hire and a premiere at once
				end
			end
			expect(hires).toEqual({
				GoalChain.number("cleaner"),
				GoalChain.number("cashier"),
				GoalChain.number("snackworker"),
			} :: any)
			for index = 2, #hires do
				expect(hires[index] - hires[index - 1] >= 3).toBe(true)
			end
		end)

		it("asks for decorations, then a star, then land once the first room is full", function()
			local function at(id: string): number
				return GoalChain.number(id) :: number
			end
			expect(at("star1") > at("decor5")).toBe(true)
			-- Two helpers first: your hands are free to decorate, and the
			-- first Legendary (tickets 45 to 60) isn't left alone for it.
			expect(at("decor5") > at("cashier") + 1).toBe(true)
			expect(at("land5") > at("seats24")).toBe(true)
			expect(at("screen2") > at("land6")).toBe(true)
			-- The Cleaner is trained as soon as the room is full, so nobody
			-- cleans up among the guests for long.
			expect(at("cleaner3")).toBe(at("seats24") + 1)
			-- One screen's staff works before the second one opens.
			expect(at("screen2") > at("snackworker")).toBe(true)
			expect(at("screen2") > at("cleaner3")).toBe(true)
		end)

		it("follows every bigger room with the training its staff needs", function()
			-- The bot's first run: half an hour of full lines and dirty rooms
			-- after the 2nd screen, because no goal asked for training until
			-- after the 3rd.
			for _, id in { "staff3", "staff4", "staff5" } do
				local goal = GoalChain.byId[id]
				expect(goal.target).toBe(3 * (goal.each or 0))
			end
			expect(GoalChain.number("staff3")).toBe(GoalChain.number("seats36") :: number + 1)
			expect(GoalChain.number("staff4")).toBe(GoalChain.number("seats48") :: number + 1)
			-- Two full rooms run before the land and the long save for a third.
			expect((GoalChain.number("staff5") :: number) < (GoalChain.number("land10") :: number)).toBe(true)
			-- And the training each goal asks for is the one that room needs:
			-- the level before leaves the line full.
			for goal, level in { seats36 = 3, seats48 = 4 } do
				local guests = GoalChain.byId[goal].target * 60 / GameConfig.SHOW_CYCLE_SECONDS
				for _, role in { "Cashier", "Cleaner" } do
					local rates = GameConfig.Upgrades[role].rates
					expect(rates[level] >= guests).toBe(true)
					expect(rates[level - 1] < guests).toBe(true)
				end
			end
		end)

		it("asks for a star now and then, never two star goals close together", function()
			local stars: { number } = {}
			for index, goal in GoalChain.CHAIN do
				if goal.kind == "stars" then
					table.insert(stars, index)
				end
			end
			expect(stars).toEqual({
				GoalChain.number("star1"),
				GoalChain.number("stars2"),
				GoalChain.number("stars3"),
				GoalChain.number("stars5"),
			} :: any)
			for index = 2, #stars do
				expect(stars[index] - stars[index - 1] >= 6).toBe(true)
			end
			-- The third brings the Pellicano (D-103): before the 3rd screen.
			expect((GoalChain.number("stars3") :: number) < (GoalChain.number("screen3") :: number)).toBe(
				true
			)
		end)

		it("has a goal with nothing to buy now and then: time to look around", function()
			local free: { string } = {}
			for index = 1, GoalChain.number("screen3") :: number do
				local goal = GoalChain.CHAIN[index]
				if goal.kind == "tickets" then
					table.insert(free, goal.id)
				end
			end
			expect(free).toEqual({ "tickets25", "tickets100", "tickets1000" })
		end)

		it("hires the Snack Worker before it sends you away from the snack bar", function()
			-- Played in Studio (D-100). "Sell 100 tickets" came right after Soda:
			-- the Cashier sells those, so minutes 11 to 13 had nothing in them for
			-- the player to do. Then came the star, a minute or two of decorating
			-- with nobody at the snack bar: guests left it with angry faces.
			local snacks = GoalChain.number("snackworker") :: number
			expect(GoalChain.CHAIN[snacks - 1].id).toBe("soda")
			expect(GoalChain.CHAIN[snacks].bar).toBe("cash") -- something to save up for
			expect(GoalChain.CHAIN[snacks + 1].id).toBe("tickets100")
			expect(GoalChain.CHAIN[snacks + 2].id).toBe("star1")
			for _, id in { "cleaner", "cashier" } do
				expect((GoalChain.number(id) :: number) < snacks).toBe(true)
			end
		end)

		it("says when the HUD's STAFF button and stars chip come in (HudReveal)", function()
			expect(GoalChain.firstHire()).toBe(GoalChain.number("cleaner"))
			expect(GoalChain.firstDecoration()).toBe(GoalChain.number("decor5"))
		end)
	end)

	describe("the late goals (D-093)", function()
		it("carry on after the 3rd screen, toward the 4th", function()
			expect(#GoalChain.CHAIN).toBe(57)
			expect(GoalChain.number("screen3")).toBe(35)
			local goal, index = GoalChain.current(GoalChain.firstIds(35))
			expect(index).toBe(36)
			expect(goal and goal.id).toBe("seats72")
			-- Its land comes right before it, and names it.
			expect(GoalChain.number("screen4")).toBe(46)
			expect(GoalChain.CHAIN[45].kind).toBe("land")
			expect(GoalChain.CHAIN[45].text).toBe("Get land for a 4th screen")
			local landNeeded = BuildCatalog.byId.screen.landNeeded
			expect(landNeeded and landNeeded[4]).toBe(GoalChain.CHAIN[45].target)
		end)

		it("train the staff the 4th screen needs before it opens (D-097)", function()
			-- What the goals before "Open a 4th screen" have asked of a role.
			local function trained(role: string): number
				local level = 0
				for index = 1, GoalChain.number("screen4") :: number - 1 do
					local goal = GoalChain.CHAIN[index]
					if goal.kind == "level" and goal.upgrade == role then
						level = math.max(level, goal.target)
					elseif goal.kind == "staff" then
						level = math.max(level, goal.each or 0)
					end
				end
				return level
			end
			-- The guests a minute that `seats` bring (one a seat each show).
			local function guests(seats: number): number
				return seats * 60 / GameConfig.SHOW_CYCLE_SECONDS
			end
			expect(trained("Cashier")).toBe(9)
			expect(trained("Cleaner")).toBe(9)
			local cashier: { number } = GameConfig.Upgrades.Cashier.rates
			local cleaner: { number } = GameConfig.Upgrades.Cleaner.rates
			expect(#cashier).toBe(10)
			expect(#cleaner).toBe(10)
			-- At Lv 8 the Cashier just fills 3 screens, so a 4th adds nothing...
			expect(cashier[8] >= guests(72)).toBe(true)
			expect(cashier[8] < guests(72) * 1.05).toBe(true)
			-- ...and at Lv 9 it sells a fifth more, and the Cleaner keeps up.
			expect(cashier[9] > guests(72) * 1.2).toBe(true)
			expect(cleaner[9] > cashier[9]).toBe(true)
		end)

		it("ask for each level of a role once, going up", function()
			local last: { [string]: number } = {}
			for _, goal in GoalChain.CHAIN do
				local role = goal.upgrade
				if goal.kind == "level" and role then
					assert(
						goal.target > (last[role] or 0),
						`{goal.id} asks for a level the chain already has`
					)
					last[role] = goal.target
				end
			end
		end)

		it("give each award with exactly one goal, and only awards the catalog has", function()
			local given: { [string]: string } = {}
			for _, goal in GoalChain.CHAIN do
				local itemId = goal.award
				if itemId then
					local def = BuildCatalog.byId[itemId]
					assert(def and def.award, `{goal.id} gives {itemId}, not an award in the catalog`)
					assert(given[itemId] == nil, `{itemId} given by {given[itemId]} and {goal.id}`)
					given[itemId] = goal.id
					expect(GoalChain.byAward[itemId]).toBe(goal)
				end
			end
			for _, def in BuildCatalog.items do
				if def.award and not def.photos then -- the Star Wall is won with a photo (D-103)
					assert(given[def.id], `nothing wins {def.id}`)
				else
					expect(GoalChain.byAward[def.id]).toBeNil()
				end
			end
		end)

		it("list the awards in build mode in the order they are won", function()
			local inCatalog = {}
			for _, def in BuildCatalog.items do
				if def.award and not def.photos then
					table.insert(inCatalog, def.id)
				end
			end
			expect(GoalChain.awards(GoalChain.firstIds(#GoalChain.CHAIN))).toEqual(inCatalog)
		end)

		it("win an award with its goal, and not before", function()
			local before = GoalChain.firstIds(45)
			expect(GoalChain.hasAward(before, "award_pellicano")).toBe(false)
			expect(GoalChain.awards(before)).toEqual({ "award_broom", "award_nacho" })
			local after = GoalChain.firstIds(46)
			expect(GoalChain.hasAward(after, "award_pellicano")).toBe(true)
			expect(GoalChain.hasAward(after, "award_wing")).toBe(false)
			expect(GoalChain.awards(after)).toEqual({ "award_broom", "award_nacho", "award_pellicano" })
			-- Not an award, or not anything.
			expect(GoalChain.hasAward(after, "plant")).toBe(false)
			expect(GoalChain.hasAward(after, "nope")).toBe(false)
			expect(GoalChain.awards({})).toEqual({})
		end)

		it("say which awards won are not in the cinema, for the ! on BUILD", function()
			local done = GoalChain.firstIds(46) -- the broom, the nacho and the Pellicano won
			expect(GoalChain.awardsToPlace(done, {})).toEqual(GoalChain.awards(done))
			expect(GoalChain.awardsToPlace(done, { plant = true, award_nacho = true })).toEqual({
				"award_broom",
				"award_pellicano",
			})
			expect(GoalChain.awardsToPlace({}, {})).toEqual({})
		end)

		it("put everything there is to buy before the last tickets, so nothing is held up", function()
			local lastTickets = GoalChain.number("tickets10000") :: number
			for index = lastTickets, #GoalChain.CHAIN do
				expect(GoalChain.CHAIN[index].kind).toBe("tickets")
			end
			expect(#GoalChain.CHAIN - lastTickets).toBe(2)
		end)

		it("count all three staff up to the level asked, so every training shows", function()
			local goal = GoalChain.byId.staff5
			local function levels(cashier: number?, snack: number?, cleaner: number?): number
				local upgrades: any = { Cashier = cashier, SnackWorker = snack, Cleaner = cleaner }
				return GoalChain.progress(goal, facts(72, 3, 10, 3, upgrades))
			end
			expect(levels(nil, nil, nil)).toBe(0)
			expect(levels(2, 1, 3)).toBe(6)
			expect(levels(2, 1, 4)).toBe(7)
			-- One at level 10 doesn't do the others' part.
			expect(levels(10, 1, 3)).toBe(9)
			expect(levels(10, 10, 4)).toBe(14)
			expect(GoalChain.isDone(goal, facts(72, 3, 10, 3, { Cashier = 5, SnackWorker = 5, Cleaner = 4 }))).toBe(
				false
			)
			expect(GoalChain.isDone(goal, facts(72, 3, 10, 3, { Cashier = 5, SnackWorker = 5, Cleaner = 6 }))).toBe(
				true
			)
		end)

		it("name the staff furthest behind, for the tap", function()
			expect(GoalChain.behind({})).toBe("Cashier")
			expect(GoalChain.behind({ Cashier = 5, SnackWorker = 2, Cleaner = 6 })).toBe("SnackWorker")
			expect(GoalChain.behind({ Cashier = 5, SnackWorker = 5, Cleaner = 3 })).toBe("Cleaner")
			expect(GoalChain.behind({ Cashier = 4, SnackWorker = 4, Cleaner = 4 })).toBe("Cashier")
			expect(GoalChain.behind({ Cashier = 1, Cleaner = 1 })).toBe("SnackWorker") -- not hired yet
		end)

		it("read the stars and what stands upstairs", function()
			local f = facts(96, 4, 14, 20, {}, true, 24, 9000, 4, 7)
			expect(GoalChain.progress(GoalChain.byId.stars5, f)).toBe(4)
			expect(GoalChain.isDone(GoalChain.byId.stars3, f)).toBe(true)
			expect(GoalChain.isDone(GoalChain.byId.stars5, f)).toBe(false)
			expect(GoalChain.progress(GoalChain.byId.upstairs, f)).toBe(7)
			expect(GoalChain.isDone(GoalChain.byId.upstairs, f)).toBe(false)
			expect(GoalChain.progress(GoalChain.byId.tickets10000, f)).toBe(9000)
		end)
	end)

	describe("films (D-083)", function()
		it("gives each film not in the opening reel with exactly one goal", function()
			local titles: { string } = GameConfig.FILM_TITLES
			local opening: { string } = GameConfig.OPENING_FILMS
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

		it("gives the first film once the player has settled in, and all of them before screen 3", function()
			local numbers: { number } = {}
			for index, goal in GoalChain.CHAIN do
				if goal.film then
					table.insert(numbers, index)
				end
			end
			-- The first near minute 13, then one every few minutes (D-100; it
			-- was one before minute 3, and four more in the next ten).
			expect(numbers).toEqual({ 12, 15, 21, 22, 26, 28, 30, 34 })
			expect(numbers[#numbers] < GoalChain.number("screen3") :: number).toBe(true)
		end)

		it("has goals you do rather than buy: a packed show and tickets sold", function()
			local packed = GoalChain.byId.packedshow
			expect(packed.kind).toBe("crowd")
			-- Once the Cleaner and the Cashier can fill a show between them.
			expect(GoalChain.number("packedshow") :: number > GoalChain.number("cleaner3") :: number).toBe(
				true
			)
			expect(GoalChain.number("packedshow") :: number > GoalChain.number("cashier2") :: number).toBe(
				true
			)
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
			goal, index = GoalChain.current({ "name", "tickets25", "seats16", "booth3" })
			expect(goal and goal.id).toBe("cleaner")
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
			local f = facts(24, 1, 6, 2, { TicketBooth = 3, Cleaner = 1 }, true, 0, 60)
			local done = GoalChain.catchUp({ "hotdog" }, f)
			expect(done).toEqual({
				"name",
				"tickets25",
				"seats16",
				"cleaner",
				"booth3",
				"seats20",
				"seats24",
				"land5",
				"hotdog",
				"land6",
			})
			expect(table.find(done, "decor5")).toBeNil() -- 2 bought decorations are not 3
			local goal = GoalChain.current(done)
			expect(goal and goal.id).toBe("popcorn3")
		end)

		it("lists the first goals for /goals N", function()
			expect(GoalChain.firstIds(0)).toEqual({})
			expect(GoalChain.firstIds(4)).toEqual({ "name", "tickets25", "seats16", "cleaner" })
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
			expect(words).toBe("640/1,000 tickets")
			_, words = GoalChain.barOf(GoalChain.byId.tickets100000, 25318, 0, 900, price)
			expect(words).toBe("25,318/100,000 tickets")
			_, words = GoalChain.barOf(GoalChain.byId.tickets10000, 999, 0, 900, price)
			expect(words).toBe("999/10,000 tickets")
		end)

		it("puts the count first when more than one step is left to pay for (D-093)", function()
			-- 10 tiles owned, 12 asked for: the price is only the next one's.
			local share, words = GoalChain.barOf(GoalChain.byId.land12, 10, 5695, 3200, price)
			expect(words).toBe("10/12: $3200 / $5695")
			expect(share).toBe(3200 / 5695)
			share, words = GoalChain.barOf(GoalChain.byId.land12, 10, 5695, 6000, price)
			expect(words).toBe("10/12: Ready to buy!")
			expect(share).toBe(1)
			-- The last one: the price is the whole goal.
			_, words = GoalChain.barOf(GoalChain.byId.land12, 11, 8543, 3200, price)
			expect(words).toBe("$3200 / $8543")
			_, words = GoalChain.barOf(GoalChain.byId.wings5, 3, 90000, 4000, price)
			expect(words).toBe("3/5: $4000 / $90000")
			-- No goal of the first 27 has two steps on a cash bar: they read as before.
			for index = 1, 27 do
				local goal = GoalChain.CHAIN[index]
				local before = GoalChain.CHAIN[index - 1]
				if goal.bar == "cash" and before and goal.kind ~= "level" then
					local last = 0
					for earlier = 1, index - 1 do
						if GoalChain.CHAIN[earlier].kind == goal.kind then
							last = GoalChain.CHAIN[earlier].target
						end
					end
					last = math.max(last, if goal.kind == "land" then 4 else 1)
					expect(goal.target - last).toBe(1)
				end
			end
		end)

		it("counts stars, staff levels and things upstairs", function()
			local _, words = GoalChain.barOf(GoalChain.byId.stars5, 3, 0, 900, price)
			expect(words).toBe("3/5 stars")
			_, words = GoalChain.barOf(GoalChain.byId.staff8, 21, 4000, 900, price)
			expect(words).toBe("21/24 levels")
			_, words = GoalChain.barOf(GoalChain.byId.upstairs, 3, 0, 900, price)
			expect(words).toBe("3/10 things")
		end)

		it("shows the way to the star a goal wants, which every decoration moves (D-100)", function()
			local star1 = GoalChain.byId.star1
			local share, words = GoalChain.barOf(star1, 0, 0, 900, price, { points = 150, needed = 250 })
			expect(words).toBe("150/250 appeal")
			expect(share).toBe(0.6)
			share, words = GoalChain.barOf(star1, 0, 0, 900, price, { points = 165, needed = 250 })
			expect(words).toBe("165/250 appeal")
			expect(share).toBe(0.66)
			_, words =
				GoalChain.barOf(GoalChain.byId.stars5, 4, 0, 900, price, { points = 1240, needed = 1500 })
			expect(words).toBe("1,240/1,500 appeal")
			-- Never past the star, and the count once the star is there.
			share, words = GoalChain.barOf(star1, 0, 0, 900, price, { points = 260, needed = 250 })
			expect(words).toBe("250/250 appeal")
			expect(share).toBe(1)
			share, words = GoalChain.barOf(star1, 1, 0, 900, price, { points = 260, needed = 250 })
			expect(words).toBe("1/1 stars")
			expect(share).toBe(1)
			-- Only a star's goal: the others don't look at it.
			_, words =
				GoalChain.barOf(GoalChain.byId.tickets100, 73, 0, 900, price, { points = 150, needed = 250 })
			expect(words).toBe("73/100 tickets")
		end)

		it("falls back to the count when there is nothing to buy", function()
			local _, words = GoalChain.barOf(GoalChain.byId.screen2, 1, 0, 5000, price)
			expect(words).toBe("1/2 screens")
			_, words = GoalChain.barOf(GoalChain.byId.cleaner, 0, 0, 5000, price)
			expect(words).toBe("Lv 0/1")
		end)
	end)
end
