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
--
-- Pure Luau, no Roblox APIs. The numbers in PROPOSED are copied from
-- docs/ECONOMY.md; when the team accepts them they move into Config.luau and
-- this table should read from there instead.

local process = require("@lune/process")

-- PROPOSED NUMBERS ---------------------------------------------------------

type Ladder = { number } -- price of the 1st, 2nd, 3rd ... purchase

local PROPOSED = {
	-- Sales (today's Config values, unchanged)
	ticketBase = 5,
	ticketPerLevel = 2,
	snackBase = 3,
	snackPerLevel = 1,
	priceLevels = 10,
	ticketUpgrade = { baseCost = 50, growth = 1.6 },
	snackUpgrade = { baseCost = 40, growth = 1.5 },
	rarityAverage = 0.995 * 1 + 0.005 * 15, -- MVP: Common + Legendary = x1.07

	-- Guests: each seat brings one guest per show cycle (film + turnover)
	showCycleSeconds = 75,
	starterSeats = 12,
	seatsPerScreen = 24,
	seatPrice = 50,
	screenPrices = { 2500, 12000, 40000 } :: Ladder, -- 2nd, 3rd, 4th screen (1st is in the starter cinema)
	screenLandNeeded = { 6, 10, 14 } :: Ladder, -- tiles owned before that screen fits

	-- Room: seats that fit on your land with aisles, walls and the lobby
	starterRoom = 20, -- the 2 x 2 start area (counters and lobby take the rest)
	roomPerTile = 8,

	-- Land (today's Config values, unchanged)
	landTiles = 12,
	landBaseCost = 500,
	landGrowth = 1.5,

	-- Your own hands: seconds of work per guest, and how much of each minute
	-- an active player actually spends working (walking, camera, chatting)
	handTicketSeconds = 2,
	handSnackSeconds = 3,
	handCleanSeconds = 1,
	activeShare = 0.8,

	-- Staff: one of each role, hired once, then trained level by level.
	-- Level 1 is the hire. Training to level n costs hire * growth^(n-1).
	staffMaxLevel = 10,
	staffGrowth = 1.45,
	cashier = { hire = 750, base = 6, perLevel = 5 }, -- tickets per minute
	snackWorker = { hire = 1000, base = 5, perLevel = 4 }, -- snacks per minute
	cleaner = { hire = 400, base = 10, perLevel = 6 }, -- guests' trash per minute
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
	log: { string },
}

local P = PROPOSED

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
		log = {},
	}
end

local function copy(s: State): State
	local c = table.clone(s)
	c.log = s.log
	return c
end

local function upgradeCost(owned: number, def: { baseCost: number, growth: number }): number
	return math.floor(def.baseCost * def.growth ^ owned + 0.5)
end

local function landCost(owned: number): number
	return math.floor(P.landBaseCost * P.landGrowth ^ owned + 0.5)
end

local function room(s: State): number
	return P.starterRoom + P.roomPerTile * s.tiles
end

local function seatCap(s: State): number
	return math.min(room(s), P.seatsPerScreen * s.screens)
end

type StaffDef = { hire: number, base: number, perLevel: number }

local function staffRate(def: StaffDef, level: number): number
	if level <= 0 then
		return 0
	end
	return def.base + def.perLevel * (level - 1)
end

local function staffCost(def: StaffDef, owned: number): number
	return math.floor(def.hire * P.staffGrowth ^ owned + 0.5)
end

export type Rates = {
	guests: number, -- guests per minute who buy a ticket
	snacks: number, -- of those, how many get a snack
	income: number, -- cash per minute
}

-- Guests and income per minute. `active` = the player is at the counters.
local function rates(s: State, active: boolean): Rates
	local demand = s.seats * 60 / P.showCycleSeconds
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
	local snacks = math.min(guests, workerRate + math.max(0, handLeft) / P.handSnackSeconds)

	local ticketPrice = P.ticketBase + P.ticketPerLevel * s.ticketLevel
	local snackPrice = P.snackBase + P.snackPerLevel * s.snackLevel
	local income = (guests * ticketPrice + snacks * snackPrice) * P.rarityAverage
	return { guests = guests, snacks = snacks, income = income }
end

-- One thing the player could buy: a name, a price, and what owning it does.
type Option = { name: string, cost: number, apply: (State) -> () }

local function addSeats(s: State, budget: number): number
	local n = math.max(0, math.min(seatCap(s) - s.seats, math.floor(budget / P.seatPrice)))
	return n
end

local function options(s: State): { Option }
	local list: { Option } = {}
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
	return list
end

-- Payback in seconds: how long the purchase takes to pay for itself. Things
-- that add no income right now (land before the seats need it, a screen
-- before the room exists) look two steps ahead by also counting the seats
-- that would fill them.
local function payback(s: State, o: Option): number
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

local s = newState()
local checkpoints = { 1, 2, 5, 10, 15, 20, 30, 45, 60, 75, 90, 105, 120, 180, 240, 300, 360 }
local nextCheckpoint = 1
local lastBuy = 0
local longestGap = { from = 0, to = 0 }
local milestones: { [string]: number } = {}

print(
	"min | income/min | AFK/min | guests/min | seats | screens | land | ticket/snack lv | staff lv C/S/Cl | cash      | earned"
)
print(string.rep("-", 118))

while s.t < minutes * 60 do
	-- Buy: best payback first; save up for it instead of buying worse things.
	while true do
		local best: Option? = nil
		local bestPayback = math.huge
		for _, o in options(s) do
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
		lastBuy = s.t
		local key = string.match(best.name, "^(%a+)") or best.name
		if milestones[key] == nil then
			milestones[key] = s.t
		end
		if string.match(best.name, "^Land tile 1[^%d]") or best.name == "Land tile 1" then
			milestones["FirstLand"] = s.t
		end
		if string.match(best.name, "^Land tile 12") then
			milestones["FullPlot"] = s.t
		end
	end

	local r = rates(s, true)
	s.cash += r.income / 60
	s.earned += r.income / 60
	s.t += 1

	if checkpoints[nextCheckpoint] and s.t == checkpoints[nextCheckpoint] * 60 then
		local afk = rates(s, false)
		print(
			string.format(
				"%3d | %10s | %7s | %10.1f | %5d | %7d | %4d | %7d/%-7d | %4d/%d/%d       | %-9s | %s",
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
if showLog then
	print("")
	for _, line in s.log do
		print(line)
	end
end
