--!strict
-- Economy simulation for the first hours of play (docs/ECONOMY.md).
-- Plays one active player second by second with a simple "best payback first"
-- buying rule, and prints income per minute, what they own, and when they
-- bought each thing.
--
-- Usage (from the repo root):
--   lune run tools/economy-sim             -- proposed numbers, 120 minutes
--   lune run tools/economy-sim -- 360      -- same, 360 minutes
--   lune run tools/economy-sim -- 120 log  -- also print every purchase
--   lune run tools/economy-sim -- 120 casual  -- a player who works half the time
--   lune run tools/economy-sim -- 120 nomenu  -- the plan before the snack menu (D-032):
--                                             every guest buys popcorn, nothing else is sold
--   lune run tools/economy-sim -- 120 eager   -- a player who adds each menu item the moment
--                                             they can afford it (and buys as usual otherwise)
--   lune run tools/economy-sim -- 120 goals   -- the NEXT GOAL chain (D-054, Logic/GoalChain)
--                                             pays its rewards; prints when each goal is met
--   lune run tools/economy-sim -- 120 goals follow  -- and the player buys what the goal
--                                             on the chip asks for first, saving up for it
--   lune run tools/economy-sim -- 240 staff   -- also print what staff alone earn with every
--                                             seat full, by staff level and screens (D-068)
--   lune run tools/economy-sim -- 240 oldstaff  -- the staff rates before D-068 (+5, +4 and
--                                             +6 a level up to level 10)
--   lune run tools/economy-sim -- 360 offline   -- also print what offline earnings (D-023,
--                                             D-078) pay after 1 and 4 hours away, at
--                                             each checkpoint
--   lune run tools/economy-sim -- 240 goals follow casual day=40  -- a player who comes back
--                                             every day for 40 minutes: each night away pays
--                                             the most offline earnings (4 h, D-023) on the
--                                             way back in, and each goal says its day (D-093);
--                                             share=0.2 tries another share of offline pay
--   lune run tools/economy-sim -- 240 goals follow day=40 pass  -- the same with the 2X Cash
--                                             pass (D-059): sales and offline money doubled,
--                                             goal rewards not
--   lune run tools/economy-sim -- 60 goals follow casual films  -- and which film each show
--                                             on the 1st screen plays (D-083, Logic/FilmLoop):
--                                             the films won from goals, then the same with
--                                             every film owned, as before D-083
--   lune run tools/economy-sim -- 240 nostars   -- the game before cinema stars (D-082):
--                                             decorations earn nothing
--   lune run tools/economy-sim -- 240 stars     -- also print what each star costs and when
--                                             it came, and the stars tables of docs/33
--   lune run tools/economy-sim -- 240 stars stars=150,350,650,1000,1400 bonus=0.04 room=40
--                                             -- the same with other star steps, bonus a
--                                             star or room for decorations
--
-- Pure Luau, no Roblox APIs. Every price, the staff rates and the young
-- cinema's crowd are the game's own (src/shared/Balance.luau, D-100, and
-- BuildCatalog.luau). The rest of PROPOSED is a copy of Config.luau's
-- numbers (it makes Roblox colours, so it can't be loaded here): change both.

local fs = require("@lune/fs")
local process = require("@lune/process")
local FilmLoop = require("../src/shared/Logic/FilmLoop")
local GoalChain = require("../src/shared/Logic/GoalChain")
local Appeal = require("../src/shared/Logic/Appeal")
local BuildCatalog = require("../src/shared/BuildCatalog")
local Balance = require("../src/shared/Balance")
local Crowd = require("../src/shared/Logic/Crowd")

-- PROPOSED NUMBERS ---------------------------------------------------------

type Ladder = { number } -- price of the 1st, 2nd, 3rd ... purchase

-- A staff role: what each level costs (the first is the hire) and the jobs
-- a minute they do at it.
type StaffDef = { prices: { number }, rates: { number } }

-- A snack on the menu. Popcorn has no `prices` (it is always sold).
type MenuItem = {
	id: string,
	weight: number, -- share of hungry guests who crave this food; 0 = the drink (an add-on)
	prices: { number }?, -- each level's price; the first puts it on the menu
	base: number?, -- sale price at level 1
	perLevel: number?,
}

local PROPOSED = {
	-- Sales (today's Config values, unchanged)
	ticketBase = 5,
	ticketPerLevel = 2,
	snackBase = 3,
	snackPerLevel = 1,
	priceLevels = 10,
	ticketUpgrade = Balance.prices.TicketBooth,
	snackUpgrade = Balance.prices.PopcornMachine,
	-- Common x1, Rare x2 at 220 in 4,000 and Epic x5 at 70 (D-094), Legendary
	-- x15 at about 1 in 372 (1 in 400, plus D-039's no-star cap), Mythic x50
	-- at 1 in 4,000 (D-045) = x1.17. It was x1.05 before D-094.
	rarityAverage = 1 + 220 / 4000 + 4 * 70 / 4000 + 14 / 372 + 49 / 4000,

	-- Guests: each seat brings one guest per show cycle (film + turnover)
	showCycleSeconds = 75,
	starterSeats = 12,
	seatsPerScreen = 24,
	seatPrice = BuildCatalog.byId.seat.price,
	-- 2nd, 3rd, 4th screen (the 1st is in the starter cinema)
	screenPrices = table.move(BuildCatalog.byId.screen.prices :: Ladder, 2, 4, 1, {} :: Ladder),
	screenLandNeeded = { 6, 10, 14 } :: Ladder, -- tiles owned before that screen fits

	-- Room: seats that fit on your land with aisles, walls and the lobby
	starterRoom = 24, -- the 2 x 2 start area: the starter cinema keeps room for the first screen's 24 (docs/25)
	roomPerTile = 8,

	-- Land
	landTiles = 12,
	landPrices = Balance.landPrices :: Ladder,

	-- The young cinema's crowd (D-100, Logic/Crowd), and the guide: goals
	-- (and buying what they ask for) start when it ends.
	crowd = Balance.crowd :: Crowd.Rules,
	guideSeconds = 210,
	-- The Legendaries every new save gets early (Config.LegendaryLuck): the
	-- middle of each one's window of tickets, or that long after the first.
	earlyLegendaries = { 52, 300 } :: { number },
	secondLegendaryMinutes = 15,

	-- Your own hands: seconds of work per guest, and how much of each minute
	-- an active player actually spends working (walking, camera, chatting)
	handTicketSeconds = 2,
	handSnackSeconds = 3,
	handCleanSeconds = 1,
	activeShare = 0.8,

	-- Staff: one of each role, hired once, then trained level by level.
	-- Level 1 is the hire.
	staffMaxLevel = 10,
	cashier = { prices = Balance.prices.Cashier, rates = Balance.staffRates.Cashier } :: StaffDef, -- tickets
	snackWorker = { prices = Balance.prices.SnackWorker, rates = Balance.staffRates.SnackWorker } :: StaffDef, -- snack orders
	cleaner = { prices = Balance.prices.Cleaner, rates = Balance.staffRates.Cleaner } :: StaffDef, -- guests' trash
	decorPrice = 30, -- a typical decoration (goals mode: "Buy 3 decorations", with `nostars`)

	-- Cinema stars (D-082, PROPOSED; docs/33-CINEMA-STARS.md): Config.Appeal's
	-- numbers (tests/Appeal.spec.luau checks this copy against Config). The
	-- decorations are BuildCatalog's Lights and Decor items, and the player
	-- buys the ones with the most appeal for each dollar first (the cheapest
	-- way to the next star), within `decorRoom`: once that is full, they sell
	-- the decoration with the least appeal for a better one (docs/33
	-- section 4).
	appeal = {
		tabs = { "Lights", "Decor" },
		perKind = 4,
		byPrice = {
			{ upTo = 15, points = 5 },
			{ upTo = 35, points = 10 },
			{ upTo = 60, points = 15 },
			{ upTo = 90, points = 20 },
			{ upTo = 150, points = 25 },
			{ upTo = 250, points = 30 },
			{ upTo = 400, points = 40 },
			{ upTo = 600, points = 50 },
			{ upTo = math.huge, points = 100 },
		},
		award = 100, -- a statue won from a late goal (D-093)
		stars = { 250, 450, 750, 1100, 1500 },
		bonusPerStar = 0.05,
	} :: Appeal.Rules,
	-- Decorations a cinema with 4 screens has room for under the 200-item
	-- cap (BuildCatalog.settings.maxItems): the showcase cinema's 145 other
	-- items leave 55, the starter's 8 gifts in. A planner keeps that room.
	decorRoom = 55,

	-- Offline earnings (Balance.offline; D-023, D-078, D-100): this share of
	-- what the staff earn with nobody at the counters, star guests left out,
	-- for up to this many minutes away. "share=0.2": try another share.
	offlineShare = Balance.offline.share,
	offlineMaxMinutes = Balance.offline.maxSeconds // 60,

	-- The snack menu (D-032, docs/11-SNACK-MENU.md). Not every guest buys a
	-- snack: some aren't hungry, and each hungry guest wants one food (their
	-- craving). On your menu: they buy it. Not on it: some take popcorn
	-- instead, the rest buy nothing. Soda is the drink: when you sell it, a
	-- share of food orders add one (a combo).
	menu = {
		hungryShare = 0.75, -- the rest only came for the film
		settleShare = 0.5, -- craving not on your menu: they take popcorn instead
		drinkAddOn = 0.5, -- a food order adds a soda (when soda is on your menu)
		-- Popcorn is the starter item; its price is snackBase + snackPerLevel x
		-- level (the Popcorn Machine upgrade). The others are added with their
		-- first level and get pricier with each level after it.
		items = {
			{ id = "Popcorn", weight = 50 },
			{ id = "Soda", weight = 0, prices = Balance.prices.Soda, base = 4, perLevel = 1 },
			{ id = "Hot dog", weight = 24, prices = Balance.prices.HotDog, base = 14, perLevel = 2 },
			{ id = "Nachos", weight = 16, prices = Balance.prices.Nachos, base = 20, perLevel = 3 },
			{ id = "Wings", weight = 10, prices = Balance.prices.Wings, base = 32, perLevel = 5 },
		} :: { MenuItem },
	},
}

-- MODEL --------------------------------------------------------------------

type State = {
	t: number, -- seconds played
	cash: number,
	earned: number,
	seats: number,
	screens: number,
	tiles: number, -- purchased land tiles (start area not counted)
	ticketLevel: number,
	snackLevel: number,
	cashier: number, -- staff level, 0 = not hired
	snackWorker: number,
	cleaner: number,
	menu: { [string]: number }, -- menu item id -> level (0 = not on the menu); Popcorn is snackLevel
	decor: number, -- decorations bought (the goal counts these: D-056's gifts don't)
	decorIds: { string }, -- every decoration in the cinema, the starter's gifts too (D-082)
	stars: number, -- the cinema's stars (D-082): Appeal.score of decorIds
	upstairs: number, -- things on Floor 2 ("Put 10 things on Floor 2", D-093)
	tickets: number, -- tickets sold since the start ("Sell 1,000 tickets", D-083)
	log: { string },
}

local P = PROPOSED
-- "nostars": the game before D-082 (decorations earn nothing).
local noStars = false
-- "nomenu": the plan before D-032 (every guest buys a popcorn, nothing else).
local noMenu = false
-- "eager": menu items are added as soon as they can be afforded.
local eager = false
-- "goals": the NEXT GOAL chain pays its rewards (D-054); "follow": the
-- player buys what the goal on the chip asks for before anything else.
local goalsOn = false
local follow = false
local goalsDone: { string } = {}
local goalTimes: { [string]: number } = {}
-- "pass": the 2X Cash pass (D-059) doubles sales and offline money.
local passBoost = 1

-- CINEMA STARS (D-082) --------------------------------------------------------

-- The decorations the catalog sells (the Lights and Decor tabs) and the
-- starter cinema's own, gifts that count for appeal too (D-056). The awards
-- (D-093) are not for sale: a goal wins each one (payGoals).
local DECOR: { BuildCatalog.ItemDef } = {}
for _, def in BuildCatalog.items do
	if not def.award and Appeal.pointsOf(P.appeal, def) > 0 then
		table.insert(DECOR, def)
	end
end
local STARTER_DECOR: { string } = {}
for _, entry in BuildCatalog.starter do
	local def = BuildCatalog.byId[entry.itemId]
	if def and Appeal.pointsOf(P.appeal, def) > 0 then
		table.insert(STARTER_DECOR, entry.itemId)
	end
end

local function findItem(itemId: string): BuildCatalog.ItemDef?
	return BuildCatalog.byId[itemId]
end

local function appealOf(s: State): Appeal.Score
	return Appeal.score(P.appeal, findItem, s.decorIds)
end

-- The decoration with the most appeal for each dollar that still counts
-- (the cheapest of those on a tie), or nil when every kind is at its cap
-- or `placed` decorations fill the room the item cap leaves.
local function bestDecor(score: Appeal.Score, placed: number): BuildCatalog.ItemDef?
	if placed >= P.decorRoom then
		return nil -- no room left for another
	end
	local best: BuildCatalog.ItemDef? = nil
	local bestRatio = 0
	for _, def in DECOR do
		local adds = Appeal.adds(P.appeal, score, def)
		if adds > 0 then
			local ratio = adds / def.price
			if best == nil or ratio > bestRatio or (ratio == bestRatio and def.price < best.price) then
				best, bestRatio = def, ratio
			end
		end
	end
	return best
end

-- What selling one `itemId` from `ids` gives back: half its price, nothing
-- for one of the starter's gifts (D-056; the gifts are the first copies).
local function refundOf(ids: { string }, itemId: string): number
	local copies, gifts = 0, 0
	for _, id in ids do
		if id == itemId then
			copies += 1
		end
	end
	for _, id in STARTER_DECOR do
		if id == itemId then
			gifts += 1
		end
	end
	local def = BuildCatalog.byId[itemId]
	return if copies > gifts and def then def.price * BuildCatalog.settings.sellRefund else 0
end

-- A way to the next star: the decorations after it, how many were bought
-- and sold, and what it costs (refunds taken off).
type DecorPlan = { ids: { string }, bought: number, sold: number, cost: number }

-- The cheapest decorations (most appeal a dollar first) that take `s` to its
-- next star, or nil at the top star or when none can. With no room left, it
-- sells the decoration that adds least for a better one (the upgrade a real
-- player makes once screens fill the item cap).
local function decorToNextStar(s: State): DecorPlan?
	local score = appealOf(s)
	local target = P.appeal.stars[score.stars + 1]
	if target == nil then
		return nil
	end
	local plan: DecorPlan = { ids = table.clone(s.decorIds), bought = 0, sold = 0, cost = 0 }
	while score.points < target do
		local def = bestDecor(score, #plan.ids)
		if def == nil then
			-- Full: sell the one that adds least, if a better one fits.
			local worst, worstPoints = 0, math.huge
			for index, id in plan.ids do
				local points = Appeal.pointsOf(P.appeal, BuildCatalog.byId[id])
				if points < worstPoints then
					worst, worstPoints = index, points
				end
			end
			if worst == 0 then
				return nil
			end
			local soldId = plan.ids[worst]
			local refund = refundOf(plan.ids, soldId)
			local rest = table.clone(plan.ids)
			table.remove(rest, worst)
			local restScore = Appeal.score(P.appeal, findItem, rest)
			local better: BuildCatalog.ItemDef? = nil
			for _, candidate in DECOR do
				local adds = Appeal.adds(P.appeal, restScore, candidate)
				if
					adds > worstPoints
					and (
						better == nil
						or adds / candidate.price
							> Appeal.adds(P.appeal, restScore, better) / better.price
					)
				then
					better = candidate
				end
			end
			if better == nil then
				return nil
			end
			plan.ids = rest
			plan.sold += 1
			plan.cost -= refund
			def = better
		end
		local chosen = def :: BuildCatalog.ItemDef
		table.insert(plan.ids, chosen.id)
		plan.bought += 1
		plan.cost += chosen.price
		score = Appeal.score(P.appeal, findItem, plan.ids)
	end
	return plan
end

local function newState(): State
	return {
		t = 0,
		cash = 0,
		earned = 0,
		seats = P.starterSeats,
		screens = 1,
		tiles = 0,
		ticketLevel = 0,
		snackLevel = 0,
		cashier = 0,
		snackWorker = 0,
		cleaner = 0,
		menu = {},
		decor = 0, -- the starter cinema's decorations are gifts: the goal counts bought ones (D-056)
		tickets = 0,
		decorIds = table.clone(STARTER_DECOR),
		stars = 0,
		upstairs = 0,
		log = {},
	}
end

local function copy(s: State): State
	local c = table.clone(s)
	c.menu = table.clone(s.menu)
	c.decorIds = table.clone(s.decorIds)
	c.log = s.log
	return c
end

-- The price of the next level (or tile) with `owned` of them already.
local function upgradeCost(owned: number, prices: { number }): number
	return prices[owned + 1]
end

local function landCost(owned: number): number
	return P.landPrices[owned + 1]
end

local function room(s: State): number
	return P.starterRoom + P.roomPerTile * s.tiles
end

local function seatCap(s: State): number
	return math.min(room(s), P.seatsPerScreen * s.screens)
end

-- "oldstaff": the rates before D-068, +5, +4 and +6 jobs a minute every
-- level (the Cashier's level 1 is D-054's 10).
local OLD_STAFF: { [string]: StaffDef } = {
	cashier = { prices = P.cashier.prices, rates = { 10, 15, 20, 25, 30, 35, 40, 45, 50, 55 } },
	snackWorker = { prices = P.snackWorker.prices, rates = { 5, 9, 13, 17, 21, 25, 29, 33, 37, 41 } },
	cleaner = { prices = P.cleaner.prices, rates = { 10, 16, 22, 28, 34, 40, 46, 52, 58, 64 } },
}

local function staffRate(def: StaffDef, level: number): number
	if level <= 0 then
		return 0
	end
	return def.rates[math.min(level, #def.rates)]
end

local function staffCost(def: StaffDef, owned: number): number
	return upgradeCost(owned, def.prices)
end

-- Sale price of a menu item at the levels in `s` (nil when not on the menu).
local function menuPrice(s: State, item: MenuItem): number?
	if item.id == "Popcorn" then
		return P.snackBase + P.snackPerLevel * s.snackLevel
	end
	local level = s.menu[item.id] or 0
	if level < 1 then
		return nil
	end
	return (item.base :: number) + (item.perLevel :: number) * (level - 1)
end

-- Per guest with a ticket: how many snack orders (0 to 1) and how much cash
-- they bring on average (D-032). With `noMenu`, every guest buys a popcorn.
local function snackMix(s: State): (number, number)
	local popcorn = P.snackBase + P.snackPerLevel * s.snackLevel
	if not Crowd.orders(P.crowd, s.tickets) then
		return 0, 0
	end
	if noMenu then
		return 1, popcorn
	end
	local m = P.menu
	local total = 0
	local soda: number? = nil
	for _, item in m.items do
		total += item.weight
		if item.weight == 0 then
			soda = menuPrice(s, item)
		end
	end
	local addOn = if soda then m.drinkAddOn * soda else 0
	local orders, value = 0, 0
	for _, item in m.items do
		if item.weight == 0 then
			continue
		end
		local share = item.weight / total
		local price = menuPrice(s, item)
		if price then
			orders += share
			value += share * (price + addOn)
		else
			orders += share * m.settleShare
			value += share * m.settleShare * (popcorn + addOn)
		end
	end
	return orders * m.hungryShare, value * m.hungryShare
end

export type Rates = {
	guests: number, -- guests per minute who buy a ticket
	snacks: number, -- of those, how many get a snack
	income: number, -- cash per minute
}

-- What the average guest pays more for the creatures among them: none come
-- to a cinema that has only just opened (Crowd.comes).
local function rarityBonus(s: State): number
	local bonus = P.rarityAverage
	if not Crowd.comes(P.crowd, s.tickets, "Rare") then
		return 1
	end
	if not Crowd.comes(P.crowd, s.tickets, "Epic") then
		bonus -= 4 * 70 / 4000
	end
	if not Crowd.comes(P.crowd, s.tickets, "Legendary") then
		bonus -= 14 / 372
	end
	if not Crowd.comes(P.crowd, s.tickets, "Mythic") then
		bonus -= 49 / 4000
	end
	return bonus
end

-- Guests and income per minute. `active` = the player is at the counters.
local function rates(s: State, active: boolean): Rates
	local demand = s.seats * 60 / P.showCycleSeconds * Crowd.share(P.crowd, s.tickets)
	local hand = if active then 60 * P.activeShare else 0
	local cashierRate = staffRate(P.cashier, s.cashier)
	local workerRate = staffRate(P.snackWorker, s.snackWorker)
	local cleanerRate = staffRate(P.cleaner, s.cleaner)

	-- Tickets come first (no ticket, no guest). Each ticket the staff cannot
	-- sell costs hand time, and every guest leaves trash someone must clean.
	local guests = 0
	local handLeft = hand
	-- Binary search the largest guest count the hands and staff can carry.
	local lo, hi = 0, demand
	for _ = 1, 40 do
		local g = (lo + hi) / 2
		local need = math.max(0, g - cashierRate) * P.handTicketSeconds
			+ math.max(0, g - cleanerRate) * P.handCleanSeconds
		if need <= hand then
			lo = g
		else
			hi = g
		end
	end
	guests = lo
	handLeft = hand
		- math.max(0, guests - cashierRate) * P.handTicketSeconds
		- math.max(0, guests - cleanerRate) * P.handCleanSeconds
	-- Snack orders: one per guest who wants something (D-032), one hold of
	-- E or one staff job each, however many things are in it.
	local orderShare, valuePerGuest = snackMix(s)
	local wanted = guests * orderShare
	local snacks = math.min(wanted, workerRate + math.max(0, handLeft) / P.handSnackSeconds)
	local orderValue = if orderShare > 0 then valuePerGuest / orderShare else 0

	local ticketPrice = P.ticketBase + P.ticketPerLevel * s.ticketLevel
	-- Every sale pays its stars' bonus too (D-082), staff's and hands' alike.
	local stars = if noStars then 1 else Appeal.multiplier(P.appeal, s.stars)
	local income = (guests * ticketPrice + snacks * orderValue) * rarityBonus(s) * stars
	return { guests = guests, snacks = snacks, income = income }
end

-- One thing the player could buy: a name, a price, and what owning it does.
type Option = { name: string, cost: number, apply: (State) -> () }

local function addSeats(s: State, budget: number): number
	local n = math.max(0, math.min(seatCap(s) - s.seats, math.floor(budget / P.seatPrice)))
	return n
end

-- Whether the new-player guide still runs: it has the player buy one price
-- upgrade, and the goals come after it.
local function inGuide(s: State): boolean
	return goalsOn and s.t < P.guideSeconds
end

local function options(s: State): { Option }
	local list: { Option } = {}
	if inGuide(s) then
		if s.ticketLevel + s.snackLevel == 0 then
			table.insert(list, {
				name = "Ticket price lv1",
				cost = upgradeCost(0, P.ticketUpgrade),
				apply = function(x)
					x.ticketLevel += 1
				end,
			})
		end
		return list
	end
	if s.ticketLevel < P.priceLevels then
		table.insert(list, {
			name = `Ticket price lv{s.ticketLevel + 1}`,
			cost = upgradeCost(s.ticketLevel, P.ticketUpgrade),
			apply = function(x)
				x.ticketLevel += 1
			end,
		})
	end
	if s.snackLevel < P.priceLevels then
		table.insert(list, {
			name = `Popcorn price lv{s.snackLevel + 1}`,
			cost = upgradeCost(s.snackLevel, P.snackUpgrade),
			apply = function(x)
				x.snackLevel += 1
			end,
		})
	end
	-- Snack menu (D-032): add an item, then raise its price level by level.
	if not noMenu then
		for _, item in P.menu.items do
			local prices = item.prices
			if prices == nil then
				continue -- popcorn: the Popcorn Machine above
			end
			local level = s.menu[item.id] or 0
			if level < #prices then
				table.insert(list, {
					name = if level == 0 then `Add {item.id}` else `{item.id} price lv{level + 1}`,
					cost = upgradeCost(level, prices),
					apply = function(x)
						x.menu[item.id] = (x.menu[item.id] or 0) + 1
					end,
				})
			end
		end
	end
	-- Seats in packs of 5 (or what is left of the room)
	local freeSeats = seatCap(s) - s.seats
	if freeSeats > 0 then
		local n = math.min(5, freeSeats)
		table.insert(list, {
			name = `{n} seats`,
			cost = n * P.seatPrice,
			apply = function(x)
				x.seats += n
			end,
		})
	end
	-- Land, judged together with the seats it makes room for
	if s.tiles < P.landTiles then
		local n = 0
		if s.seats >= seatCap(s) and P.seatsPerScreen * s.screens > room(s) then
			n = math.min(P.roomPerTile, P.seatsPerScreen * s.screens - room(s))
		end
		table.insert(list, {
			name = `Land tile {s.tiles + 1}` .. (if n > 0 then ` + {n} seats` else ""),
			cost = landCost(s.tiles) + n * P.seatPrice,
			apply = function(x)
				x.tiles += 1
				x.seats += n
			end,
		})
	end
	-- Next screen, sold as a bundle with the land it needs and 10 seats for
	-- it, because on its own a screen without room adds nothing
	local nextScreen = s.screens -- index into the ladders (2nd screen = 1)
	if nextScreen <= #P.screenPrices then
		local needTiles = math.max(0, P.screenLandNeeded[nextScreen] - 4 - s.tiles)
		if s.tiles + needTiles <= P.landTiles then
			local cost = P.screenPrices[nextScreen]
			for i = 0, needTiles - 1 do
				cost += landCost(s.tiles + i)
			end
			table.insert(list, {
				name = `Screen {s.screens + 1}` .. (if needTiles > 0 then ` + {needTiles} land` else ""),
				cost = cost,
				apply = function(x)
					x.screens += 1
					x.tiles += needTiles
				end,
			})
		end
	end
	local function staff(role: string, def: StaffDef, level: number, apply: (State) -> ())
		if level < P.staffMaxLevel then
			local label = if level == 0 then `Hire {role}` else `{role} lv{level + 1}`
			table.insert(list, { name = label, cost = staffCost(def, level), apply = apply })
		end
	end
	staff("Cashier", P.cashier, s.cashier, function(x)
		x.cashier += 1
	end)
	staff("Snack worker", P.snackWorker, s.snackWorker, function(x)
		x.snackWorker += 1
	end)
	staff("Cleaner", P.cleaner, s.cleaner, function(x)
		x.cleaner += 1
	end)
	-- Decorations (D-082): enough of the cheapest to reach the next star,
	-- bought together, since only the star pays.
	if not noStars then
		local plan = decorToNextStar(s)
		if plan then
			table.insert(list, {
				name = `Decor to {s.stars + 1} star{if s.stars > 0 then "s" else ""} ({plan.bought} bought{if plan.sold
						> 0
					then `, {plan.sold} sold`
					else ""})`,
				cost = math.max(0, plan.cost),
				apply = function(x)
					x.decorIds = table.clone(plan.ids)
					x.decor += plan.bought
					x.stars = appealOf(x).stars
				end,
			})
		end
	end
	-- Floor 2 for the goal that asks (D-093): a tile over the lobby and ten
	-- things on it (a few walls and a carpet, about $30 each).
	if goalsOn and s.upstairs == 0 and s.screens >= 4 then
		table.insert(list, {
			name = "Floor 2 and 10 things on it",
			cost = BuildCatalog.settings.floorPrices[1] + 10 * P.decorPrice,
			apply = function(x)
				x.upstairs += 10
			end,
		})
	end
	-- One decoration for a goal that asks ("Buy 3 decorations"): the one
	-- with the most appeal for its price (with `nostars`, a typical $30 one).
	if goalsOn then
		local def = if noStars then nil else bestDecor(appealOf(s), #s.decorIds)
		table.insert(list, {
			name = "Decoration",
			cost = if def then def.price else P.decorPrice,
			apply = function(x)
				x.decor += 1
				if def then
					table.insert(x.decorIds, def.id)
					x.stars = appealOf(x).stars
				end
			end,
		})
	end
	return list
end

-- Payback in seconds: how long the purchase takes to pay for itself. Things
-- that add no income right now (land before the seats need it, a screen
-- before the room exists) look two steps ahead by also counting the seats
-- that would fill them.
local function payback(s: State, o: Option): number
	if o.name == "Decoration" or string.match(o.name, "^Floor 2") then
		return math.huge -- earns nothing: bought only for a goal
	end
	local before = rates(s, true).income
	local after = copy(s)
	o.apply(after)
	local extraSeats = addSeats(after, math.huge)
	after.seats += math.min(extraSeats, 10)
	local gain = rates(after, true).income - before
	local extraCost = math.min(extraSeats, 10) * P.seatPrice
	if gain <= 0.01 then
		return math.huge
	end
	return (o.cost + extraCost) / (gain / 60)
end

local function fmtTime(t: number): string
	return string.format("%3d:%02d", t // 60, t % 60)
end

local function fmtMoney(n: number): string
	if n >= 1e6 then
		return string.format("$%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("$%.1fk", n / 1e3)
	end
	return string.format("$%d", math.floor(n + 0.5))
end

-- GOALS (D-054) ---------------------------------------------------------------

-- The most guests seated in one show on the 1st screen ("Get 20 guests
-- into one show", D-083): the guests a show brings that the player and
-- their staff sell to, serve and clean up after (rates), the 1st screen's
-- share of them, never more than its seats. Like the server's count, a
-- show's guests: the sim has no seats to watch fill.
local function crowdOf(s: State): number
	local first = math.min(s.seats, P.seatsPerScreen)
	if s.seats <= 0 then
		return 0
	end
	local perShow = rates(s, true).guests * P.showCycleSeconds / 60
	return math.min(first, math.floor(perShow * first / s.seats + 1e-6))
end

-- What the server's Goals system reads from a cinema, for this state.
local function goalFacts(s: State): GoalChain.Facts
	return {
		seats = s.seats,
		screens = s.screens,
		land = s.tiles + 4, -- the start tiles count
		decor = s.decor,
		upgrades = {
			TicketBooth = s.ticketLevel,
			PopcornMachine = s.snackLevel,
			Cashier = s.cashier,
			SnackWorker = s.snackWorker,
			Cleaner = s.cleaner,
			Soda = s.menu["Soda"] or 0,
			HotDog = s.menu["Hot dog"] or 0,
			Nachos = s.menu["Nachos"] or 0,
			Wings = s.menu["Wings"] or 0,
		},
		named = true, -- the first goal (D-058): a player names the cinema when the guide ends
		crowd = crowdOf(s),
		tickets = math.floor(s.tickets),
		stars = s.stars,
		upstairs = s.upstairs,
	}
end

-- Pays each goal met now, in chain order, as the server does.
local function payGoals(s: State)
	while true do
		local goal = GoalChain.current(goalsDone)
		if goal == nil or not GoalChain.isDone(goal, goalFacts(s)) then
			return
		end
		table.insert(goalsDone, goal.id)
		goalTimes[goal.id] = s.t
		s.cash += goal.reward
		s.earned += goal.reward
		local award = goal.award
		if award then
			-- Put up in the cinema right away: free, and it adds appeal (D-093).
			table.insert(s.decorIds, award)
			s.stars = appealOf(s).stars
		end
		table.insert(
			s.log,
			`{fmtTime(s.t)}  GOAL {goal.text}  ({if award
				then `award: {award}`
				else `+{fmtMoney(goal.reward)}`})`
		)
	end
end

-- The cheapest purchase that moves the goal on the chip on ("follow").
local function goalOption(s: State, list: { Option }): Option?
	local goal = GoalChain.current(goalsDone)
	if goal == nil then
		return nil
	end
	local before = GoalChain.progress(goal, goalFacts(s))
	local best: Option? = nil
	for _, o in list do
		local after = copy(s)
		o.apply(after)
		if GoalChain.progress(goal, goalFacts(after)) > before and (best == nil or o.cost < best.cost) then
			best = o
		end
	end
	return best
end

-- RUN ----------------------------------------------------------------------

local args = table.clone(process.args)
if args[1] == "--" then
	table.remove(args, 1)
end
local minutes = tonumber(args[1]) or 120
local showLog = table.find(args, "log") ~= nil
-- "casual" = a player who spends half of each minute working the counters
if table.find(args, "casual") then
	P.activeShare = 0.5
end
noMenu = table.find(args, "nomenu") ~= nil
noStars = table.find(args, "nostars") ~= nil
local showStars = table.find(args, "stars") ~= nil
-- "stars=150,350,...", "bonus=0.04", "room=40": try other star numbers.
for _, arg in args do
	local list = string.match(arg, "^stars=([%d,]+)$")
	if list then
		local steps: { number } = {}
		for n in string.gmatch(list, "%d+") do
			table.insert(steps, tonumber(n) :: number)
		end
		P.appeal.stars = steps
	end
	local bonus = string.match(arg, "^bonus=([%d%.]+)$")
	if bonus then
		P.appeal.bonusPerStar = tonumber(bonus) :: number
	end
	local share = string.match(arg, "^share=([%d%.]+)$")
	if share then
		P.offlineShare = tonumber(share) :: number
	end
	local room = string.match(arg, "^room=(%d+)$")
	if room then
		P.decorRoom = tonumber(room) :: number
	end
end
eager = table.find(args, "eager") ~= nil
goalsOn = table.find(args, "goals") ~= nil
follow = goalsOn and table.find(args, "follow") ~= nil
local showStaff = table.find(args, "staff") ~= nil
local showOffline = table.find(args, "offline") ~= nil
local showFilms = goalsOn and table.find(args, "films") ~= nil
-- "day=40": 40 minutes of play a day, then a night away.
local dayMinutes: number? = nil
for _, arg in args do
	local day = string.match(arg, "^day=(%d+)$")
	if day then
		dayMinutes = tonumber(day)
	end
end
if table.find(args, "pass") then
	passBoost = 2
end
if table.find(args, "oldstaff") then
	P.cashier, P.snackWorker, P.cleaner = OLD_STAFF.cashier, OLD_STAFF.snackWorker, OLD_STAFF.cleaner
end

local s = newState()
local screenTimes: { number } = { 0 } -- when each screen opened ("films"): the cinema opens with one
local checkpoints = { 1, 2, 5, 10, 15, 20, 30, 45, 60, 75, 90, 105, 120, 180, 240, 300, 360 }
local nextCheckpoint = 1
local lastBuy = 0
local longestGap = { from = 0, to = 0 }
local buyTimes: { number } = {}
local milestones: { [string]: number } = {}
-- Cinema stars (D-082): when each star came and what decorations cost so far.
type StarRow = { t: number, spent: number, items: number }
local starRows: { StarRow } = {}
local decorSpent = 0
-- "offline": what coming back after an hour or 4 pays, at each checkpoint
type OfflineRow = { minute: number, afk: number, active: number, earned: number }
local offlineRows: { OfflineRow } = {}
-- "day=40": what each night away paid, and when there was nothing left to
-- buy that earns more.
type NightRow = { day: number, pay: number, goals: number, screens: number, cash: number }
local nights: { NightRow } = {}
local boughtAll: number? = nil
local earlyStars: { number } = {}

-- "3 (0:25 in)": the day of play and the time into it, with "day=40".
local function dayText(t: number): string
	local minutesADay = dayMinutes
	if minutesADay == nil then
		return ""
	end
	local day = math.max(math.ceil(t / (minutesADay * 60)), 1)
	return `  day {day}, {string.gsub(fmtTime(t - (day - 1) * minutesADay * 60), " ", "")} in`
end

print(
	"min | income/min | AFK/min | guests/min | seats | screens | land | ticket/snack lv | staff lv C/S/Cl | menu S/H/N/W | snacks/guest | cash      | earned"
)
print(string.rep("-", 150))

while s.t < minutes * 60 do
	-- Buy: best payback first; save up for it instead of buying worse things.
	-- An "eager" player adds any menu item they can afford first.
	while true do
		local best: Option? = nil
		local bestPayback = math.huge
		local list = options(s)
		local goal = if goalsOn and not inGuide(s) then GoalChain.current(goalsDone) else nil
		if goal ~= nil and GoalChain.isDone(goal, goalFacts(s)) then
			break -- paid (and the next one shown) at the end of this second
		end
		if (follow and goal ~= nil) or (goal and goal.kind == "decor") then
			-- Saved up for before anything else (decorations earn nothing,
			-- so only a goal gets them bought).
			best = goalOption(s, list)
		end
		for _, o in if best then {} else list do
			if eager and string.match(o.name, "^Add ") and o.cost <= s.cash then
				best, bestPayback = o, 0
				break
			end
			local pb = payback(s, o)
			if pb < bestPayback then
				best, bestPayback = o, pb
			end
		end
		if best == nil or best.cost > s.cash then
			break
		end
		s.cash -= best.cost
		best.apply(s)
		table.insert(s.log, `{fmtTime(s.t)}  {best.name}  ({fmtMoney(best.cost)})`)
		if s.t - lastBuy > longestGap.to - longestGap.from then
			longestGap = { from = lastBuy, to = s.t }
		end
		table.insert(buyTimes, s.t)
		lastBuy = s.t
		if string.match(best.name, "^Decor") then
			decorSpent += best.cost
		end
		while #starRows < s.stars do
			table.insert(starRows, { t = s.t, spent = decorSpent, items = s.decor })
		end
		local key = string.match(best.name, "^(%a+)") or best.name
		if milestones[key] == nil then
			milestones[key] = s.t
		end
		if string.match(best.name, "^Add ") then
			milestones[best.name] = s.t
		end
		if string.match(best.name, "^Land tile 1[^%d]") or best.name == "Land tile 1" then
			milestones["FirstLand"] = s.t
		end
		if string.match(best.name, "^Land tile 12") then
			milestones["FullPlot"] = s.t
		end
	end

	if boughtAll == nil and not inGuide(s) then -- the guide lets nothing be bought but its own
		local earns = false
		for _, o in options(s) do
			earns = earns or payback(s, o) < math.huge
		end
		if not earns then
			boughtAll = s.t
		end
	end
	local r = rates(s, true)
	s.cash += r.income * passBoost / 60
	s.earned += r.income * passBoost / 60
	s.tickets += r.guests / 60
	s.t += 1
	-- The early Legendaries every new save gets (Config.LegendaryLuck).
	local due = P.earlyLegendaries[#earlyStars + 1]
	if due then
		local last = earlyStars[#earlyStars]
		if s.tickets >= due or (last ~= nil and s.t - last >= P.secondLegendaryMinutes * 60) then
			local orders, value = snackMix(s)
			local sale = P.ticketBase
				+ P.ticketPerLevel * s.ticketLevel
				+ (if orders > 0 then value / orders else 0)
			table.insert(earlyStars, s.t)
			s.cash += 14 * sale * passBoost
			s.earned += 14 * sale * passBoost
			table.insert(
				s.log,
				`{fmtTime(s.t)}  LEGENDARY {#earlyStars}  (+{fmtMoney(14 * sale * passBoost)})`
			)
		end
	end
	if dayMinutes and s.t % (dayMinutes * 60) == 0 then
		-- The night away, paid as the player comes back the next day (the
		-- server's rule: the staff's sales, no star guests, D-023, D-078).
		local staff = rates(s, false).income / P.rarityAverage
		local pay = math.floor(staff * P.offlineShare * P.offlineMaxMinutes * passBoost)
		s.cash += pay
		s.earned += pay
		table.insert(nights, {
			day = s.t // (dayMinutes * 60) + 1,
			pay = pay,
			goals = #goalsDone,
			screens = s.screens,
			cash = s.cash,
		})
	end
	if goalsOn and not inGuide(s) then
		payGoals(s)
	end
	while #screenTimes < s.screens do
		table.insert(screenTimes, s.t)
	end

	if checkpoints[nextCheckpoint] and s.t == checkpoints[nextCheckpoint] * 60 then
		local afk = rates(s, false)
		table.insert(offlineRows, {
			minute = checkpoints[nextCheckpoint],
			afk = afk.income / P.rarityAverage, -- no stars while you're away
			active = r.income,
			earned = s.earned,
		})
		print(
			string.format(
				"%3d | %10s | %7s | %10.1f | %5d | %7d | %4d | %7d/%-7d | %4d/%d/%d       | %3d/%d/%d/%d      | %12.2f | %-9s | %s",
				checkpoints[nextCheckpoint],
				fmtMoney(r.income),
				fmtMoney(afk.income),
				r.guests,
				s.seats,
				s.screens,
				s.tiles + 4,
				s.ticketLevel,
				s.snackLevel,
				s.cashier,
				s.snackWorker,
				s.cleaner,
				s.menu["Soda"] or 0,
				s.menu["Hot dog"] or 0,
				s.menu["Nachos"] or 0,
				s.menu["Wings"] or 0,
				if r.guests > 0 then r.snacks / r.guests else 0,
				fmtMoney(s.cash),
				fmtMoney(s.earned)
			)
		)
		nextCheckpoint += 1
	end
end

print("")
print(
	`Purchases: {#s.log}. Longest wait between purchases: {fmtTime(longestGap.from)} to {fmtTime(
		longestGap.to
	)}`
)
for _, key in { "Ticket", "Popcorn", "Hire", "FirstLand", "Screen", "FullPlot" } do
	local t = milestones[key]
	print(string.format("  first %-10s %s", key, if t then fmtTime(t) else "  never"))
end
if not noMenu then
	for _, item in P.menu.items do
		if item.prices then
			local t = milestones[`Add {item.id}`]
			print(string.format("  add %-12s %s", item.id, if t then fmtTime(t) else "  never"))
		end
	end
end
if goalsOn then
	print("")
	print(
		`Goals (D-054): {#goalsDone} of {#GoalChain.CHAIN} done{if follow then ", following the chip" else ""}`
	)
	for index, goal in GoalChain.CHAIN do
		local t = goalTimes[goal.id]
		print(
			string.format(
				"  %2d %-30s %8s  %s%s%s",
				index,
				goal.text,
				if goal.award then "award" else "+" .. fmtMoney(goal.reward),
				if t then fmtTime(t) else "  not yet",
				if t then dayText(t) else "",
				if goal.film then `  + film: {goal.film}` else ""
			)
		)
	end
end
if dayMinutes then
	print("")
	print(
		`Nights away ({dayMinutes} minutes of play a day{if passBoost > 1 then ", 2X Cash" else ""}): goals done and screens when they left`
	)
	for _, night in nights do
		print(
			string.format(
				"  back on day %-2d  +%-8s  %2d goals, %d screens, cash %s",
				night.day,
				fmtMoney(night.pay),
				night.goals,
				night.screens,
				fmtMoney(night.cash)
			)
		)
	end
end
print("")
print(
	if boughtAll
		then `Nothing left to buy that earns more: {fmtTime(boughtAll)}{dayText(boughtAll)}`
		else "There is still something to buy that earns more."
)
print(`Tickets sold: {math.floor(s.tickets)}`)
if not noStars then
	local score = appealOf(s)
	print("")
	print(
		`Cinema stars (D-082): {s.stars} star{if s.stars == 1 then "" else "s"} ({score.points} appeal, sales {Appeal.bonusText(
			P.appeal,
			s.stars
		)}); {s.decor} decorations bought for {fmtMoney(decorSpent)}`
	)
	for index, row in starRows do
		print(
			string.format(
				"  star %d  %s  decorations so far %-7s (%d bought)",
				index,
				fmtTime(row.t),
				fmtMoney(row.spent),
				row.items
			)
		)
	end
end

-- "stars" (D-082, docs/33): what the stars cost from the starter cinema.
-- The least money that lifts the starter cinema to `target` appeal with at
-- most `maxItems` decorations bought, or nil when no such set exists: a
-- knapsack over the decorations, each up to perKind copies (the starter's
-- gifts fill their own kind first).
local function cheapestTo(target: number, maxItems: number): number?
	local start = appealOf(newState())
	local need = target - start.points
	if need <= 0 then
		return 0
	end
	local width = need + 1
	local best: { number } = {}
	for _ = 1, (maxItems + 1) * width do
		table.insert(best, math.huge)
	end
	best[1] = 0 -- no items, no points
	for _, def in DECOR do
		local each = Appeal.pointsOf(P.appeal, def)
		local free = P.appeal.perKind - (start.counted[Appeal.kindOf(def)] or 0)
		if free <= 0 then
			continue
		end
		local nextBest = table.clone(best)
		for items = 0, maxItems - 1 do
			for points = 0, need do
				local money = best[items * width + points + 1]
				if money < math.huge then
					for copies = 1, math.min(free, maxItems - items) do
						local slot = (items + copies) * width + math.min(need, points + copies * each) + 1
						local total = money + copies * def.price
						if total < nextBest[slot] then
							nextBest[slot] = total
						end
					end
				end
			end
		end
		best = nextBest
	end
	local least = math.huge
	for items = 0, maxItems do
		least = math.min(least, best[items * width + need + 1])
	end
	return if least < math.huge then least else nil
end

if showStars and not noStars then
	print("")
	print("Appeal of one decoration, by price (the first " .. P.appeal.perKind .. " of each item count):")
	local lower = 0
	for _, step in P.appeal.byPrice do
		local names: { string } = {}
		for _, def in DECOR do
			if def.price > lower and def.price <= step.upTo then
				table.insert(names, def.id)
			end
		end
		print(
			string.format(
				"  %-14s +%-3d %s",
				if step.upTo == math.huge
					then `over {fmtMoney(lower)}`
					else `{fmtMoney(lower + 1)}-{fmtMoney(step.upTo)}`,
				step.points,
				table.concat(names, ", ")
			)
		)
		lower = step.upTo
	end
	local start = appealOf(newState())
	local most = 0
	for _, def in DECOR do
		most += Appeal.pointsOf(P.appeal, def) * P.appeal.perKind
	end
	print(`The starter cinema's gifts: {start.points} appeal. Every item {P.appeal.perKind} times: {most}.`)
	print("")
	print("Least money from the starter cinema to each star (decorations bought):")
	local room = P.decorRoom - #STARTER_DECOR
	print(
		`star | appeal | sales |   any number |  <= 20 items |  <= 35 items | <= {room} items (room at 4 screens)`
	)
	for star, needed in P.appeal.stars do
		local line = string.format("%4d | %6d | %5s", star, needed, Appeal.bonusText(P.appeal, star))
		for _, cap in { 100, 20, 35, room } do
			local money = cheapestTo(needed, cap)
			line ..= string.format(" | %12s", if money then fmtMoney(money) else "can't")
		end
		print(line)
	end
	-- Spam checks: what the cheapest items alone can reach.
	local binsOnly = start.points + Appeal.pointsOf(P.appeal, BuildCatalog.byId.bin) * P.appeal.perKind
	local cheapOnly = start.points
	for _, def in DECOR do
		if def.price <= 15 then
			cheapOnly += Appeal.pointsOf(P.appeal, def) * P.appeal.perKind
		end
	end
	print(
		`Spam check: any number of bins = {binsOnly} appeal ({Appeal.starsFor(P.appeal, binsOnly)} star); every item up to $15 = {cheapOnly} ({Appeal.starsFor(
			P.appeal,
			cheapOnly
		)} star).`
	)
end

-- "staff" (D-068): a cinema with `screens` full screens, every price and
-- menu level bought and all three staff at `level`, long since known in town
-- (its whole crowd comes, D-100).
local function fullCinema(screens: number, level: number): State
	local x = newState()
	x.tickets = 10_000
	x.seats = P.seatsPerScreen * screens
	x.screens = screens
	x.tiles = P.landTiles
	x.ticketLevel = P.priceLevels
	x.snackLevel = P.priceLevels
	x.cashier, x.snackWorker, x.cleaner = level, level, level
	for _, item in P.menu.items do
		if item.prices then
			x.menu[item.id] = #item.prices
		end
	end
	return x
end

if showStaff then
	print("")
	print("Staff alone (AFK), every seat full, prices and menu maxed: income a minute (guests a minute)")
	print("staff lv |       1 screen |      2 screens |      3 screens |      4 screens")
	for level = 3, P.staffMaxLevel do
		local line = string.format("%8d", level)
		for screens = 1, 4 do
			local r = rates(fullCinema(screens, level), false)
			line ..= string.format(" | %7s (%4.1f)", fmtMoney(r.income), r.guests)
		end
		print(line)
	end
	-- The 4th screen with level 10 staff: the screen and its seats, and the
	-- land it needs past the 3rd screen's (screenLandNeeded, start tiles in).
	local top = P.staffMaxLevel
	local gain = rates(fullCinema(4, top), false).income - rates(fullCinema(3, top), false).income
	local screen = P.screenPrices[3] + P.seatsPerScreen * P.seatPrice
	local land = 0
	for bought = P.screenLandNeeded[2] - 4, P.screenLandNeeded[3] - 5 do
		land += landCost(bought)
	end
	if gain > 0.5 then
		print(
			string.format(
				"4th screen with level %d staff: +%s a minute with nobody at the counters. The screen and its %d seats (%s) pay back in %.0f minutes, %.0f with the land it needs after the 3rd screen's (%s).",
				top,
				fmtMoney(gain),
				P.seatsPerScreen,
				fmtMoney(screen),
				screen / gain,
				(screen + land) / gain,
				fmtMoney(land)
			)
		)
	else
		print(
			`4th screen with level {top} staff: nothing more with nobody at the counters, so it never pays back.`
		)
	end
	for _, hours in { 2, 3 } do
		local gap = { from = 0, to = 0 }
		local last = 0
		for _, t in buyTimes do
			if t > hours * 3600 then
				break
			end
			if t - last > gap.to - gap.from then
				gap = { from = last, to = t }
			end
			last = t
		end
		print(
			`Longest wait between purchases in the first {hours} hours: {fmtTime(gap.from)} to {fmtTime(
				gap.to
			)}`
		)
	end
end
if showOffline then
	print("")
	print(
		`Offline earnings (D-023, D-078, D-100): {P.offlineShare * 100}% of the staff's income with nobody at the counters, no star guests{if noStars
			then ""
			else ", the cinema's stars count (D-082)"}, up to {P.offlineMaxMinutes // 60} h away`
	)
	print("min | staff AFK/min | away 1 h | away 4 h | earned so far | 4 h away = minutes of active play")
	for _, row in offlineRows do
		local hour = math.floor(row.afk * P.offlineShare * 60)
		local most = math.floor(row.afk * P.offlineShare * P.offlineMaxMinutes)
		print(
			string.format(
				"%3d | %13s | %8s | %8s | %13s | %s",
				row.minute,
				fmtMoney(row.afk),
				fmtMoney(hour),
				fmtMoney(most),
				fmtMoney(row.earned),
				if row.active > 0 then string.format("%.0f", most / row.active) else "-"
			)
		)
	end
end
if showFilms then
	-- Config.FILM_TITLES and Config.OPENING_FILMS, from Config's text
	-- (Config uses Roblox types, so the sim can't require it).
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
	local rules: FilmLoop.Rules = {
		titles = titlesIn("FILM_TITLES"),
		stagger = { 0, 0.5, 0.25, 0.75 }, -- Config.SHOW_STAGGER
		comeback = 240, -- Config.FILM_COMEBACK_SECONDS
	}
	local LEAD = 5 -- Config.FILM_PICK_LEAD_SECONDS
	local cycle = P.showCycleSeconds
	type Show = { slot: number, at: number, title: string, premiere: boolean }

	-- Plays the shows as Systems/Shows picks them: each screen from when it
	-- opened, each show picked LEAD seconds before its doors open, a film won
	-- (with its goal, at the goal's time) premiering on the next pick.
	local function playFilms(opening: { string }, wins: { { at: number, title: string } }): { Show }
		local owned = FilmLoop.owned(rules.titles, opening, {}, {})
		local state = FilmLoop.new()
		type Due = { at: number, slot: number, show: number }
		local due: { Due } = {}
		for slot, opened in screenTimes do
			local epoch = rules.stagger[(slot - 1) % #rules.stagger + 1] * cycle
			local show = math.floor((opened - epoch) / cycle)
			while epoch + show * cycle < minutes * 60 do
				table.insert(
					due,
					{ at = math.max(opened, epoch + show * cycle - LEAD), slot = slot, show = show }
				)
				show += 1
			end
		end
		table.sort(due, function(a: Due, b: Due)
			return if a.at == b.at then a.slot < b.slot else a.at < b.at
		end)
		local queue = table.clone(wins)
		table.sort(queue, function(a, b)
			return a.at < b.at
		end)
		local shows: { Show } = {}
		for _, entry in due do
			-- A goal is paid on the Goals tick after a screen opens: the new
			-- screen's first show is picked first (strictly before).
			while #queue > 0 and queue[1].at < entry.at do
				local won = table.remove(queue, 1) :: { at: number, title: string }
				owned[won.title] = true
				FilmLoop.premiere(state, won.title)
			end
			local epoch = rules.stagger[(entry.slot - 1) % #rules.stagger + 1] * cycle
			local startsAt = epoch + entry.show * cycle
			local pick =
				FilmLoop.pick(state, rules, owned, entry.slot, entry.slot, entry.show, startsAt, entry.at)
			table.insert(
				shows,
				{ slot = entry.slot, at = startsAt, title = pick.title, premiere = pick.premiere }
			)
		end
		return shows
	end

	type Stats = {
		firstRepeat: number?,
		shortest: number?,
		distinct: { number },
		repeats: { number },
		premieres: number,
	}
	local MARKS = { 10, 20, 30, 60 }
	local function statsOf(shows: { Show }): Stats
		local stats: Stats = { distinct = {}, repeats = {}, premieres = 0 }
		local lastAt: { [string]: number } = {}
		for _, show in shows do
			if show.premiere then
				stats.premieres += 1
			end
		end
		for _, show in shows do
			if show.slot == 1 and show.at >= 0 then
				local before = lastAt[show.title]
				if before then
					stats.firstRepeat = stats.firstRepeat or show.at
					stats.shortest = math.min(stats.shortest or math.huge, show.at - before)
				end
				lastAt[show.title] = show.at
			end
		end
		for index, mark in MARKS do
			local seen: { [string]: boolean } = {}
			local distinct, repeats = 0, 0
			for _, show in shows do
				if show.slot == 1 and show.at >= 0 and show.at < mark * 60 then
					if seen[show.title] then
						repeats += 1
					else
						seen[show.title] = true
						distinct += 1
					end
				end
			end
			stats.distinct[index], stats.repeats[index] = distinct, repeats
		end
		return stats
	end

	local wins: { { at: number, title: string } } = {}
	for _, goal in GoalChain.CHAIN do
		local t = goalTimes[goal.id]
		if goal.film and t then
			table.insert(wins, { at = t, title = goal.film })
		end
	end
	local won = playFilms(titlesIn("OPENING_FILMS"), wins)
	local before = playFilms(rules.titles, {})
	print("")
	print(`Films (D-083) on the 1st screen, first {minutes} minutes (screens opened at:`)
	local opened = {}
	for _, t in screenTimes do
		table.insert(opened, (string.gsub(fmtTime(t), " ", "")))
	end
	print(`  {table.concat(opened, ", ")})`)
	local function row(name: string, stats: Stats)
		local function mmss(t: number?): string
			return if t then (string.gsub(fmtTime(t), " ", "")) else "none"
		end
		print(
			string.format(
				"  %-22s first repeat %6s | shortest comeback %6s | distinct by 10/20/30/60 min %s | repeats %s | premieres %d",
				name,
				mmss(stats.firstRepeat),
				mmss(stats.shortest),
				table.concat(stats.distinct, "/"),
				table.concat(stats.repeats, "/"),
				stats.premieres
			)
		)
	end
	row("every film owned", statsOf(before))
	row(`{#titlesIn("OPENING_FILMS")} to start, won`, statsOf(won))
	for _, show in won do
		if show.slot == 1 and show.at >= 0 and show.at < math.min(minutes, 40) * 60 then
			print(`   {fmtTime(show.at)}  {if show.premiere then "PREMIERE " else ""}{show.title}`)
		end
	end
	for _, show in won do
		if show.slot ~= 1 and show.premiere then
			print(`   {fmtTime(show.at)}  PREMIERE {show.title} (screen {show.slot})`)
		end
	end
end
if showLog then
	print("")
	for _, line in s.log do
		print(line)
	end
end
