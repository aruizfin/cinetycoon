--!strict
-- Showtimes and cleaning simulation (docs/07-SHOWTIMES.md, D-028 PROPOSED).
-- Plays one cinema second by second under the proposed showtime rules and
-- compares guests, snacks and income per minute with the rate model of
-- tools/economy-sim.luau (docs/ECONOMY.md), which spreads all work evenly
-- over each minute. The question it answers: do showtimes (everyone leaves
-- together, a seat must be cleaned before it is sold again) cost income
-- that the economy plan counted on?
--
-- Usage (from the repo root):
--   lune run tools/showtimes-sim             -- every scenario, 60 minutes each
--   lune run tools/showtimes-sim -- 120      -- 120 minutes each
--   lune run tools/showtimes-sim -- 60 staff afk  -- today's staff alone, with 2, 3 and 4
--                                                 full screens (D-068; see STAFF below)
--   lune run tools/showtimes-sim -- 60 oldstaff afk  -- the same with the rates before D-068
--   (afk: nobody at the counters, staff only; it works without "staff" too)
--   lune run tools/showtimes-sim -- 60 walkin  -- guests walk in from the street first
--                                                 (8 or 12 s), under today's ticket line
--                                                 and D-070's (see WALK IN below)
--   lune run tools/showtimes-sim -- 60 staff afk walkin  -- the same for full screens, staff alone
--
-- Pure Luau, no Roblox APIs. The scenarios are the economy sim's cinema at
-- minutes 5, 15, 30, 60, 120 and 240 (seats, screens, price levels, staff).

local process = require("@lune/process")

-- Jobs a minute: base + perLevel x (level - 1), or one number per level.
type StaffDef = { base: number?, perLevel: number?, rates: { number }? }

local P = {
	cycleSeconds = 75, -- one show: doors open (break), then the film
	filmSeconds = 40,
	minGuestSeats = 4,
	seatsPerScreen = 24,
	snackPatience = 30,
	walkToSeat = 6, -- seconds from the snack bar to a seat
	lineRoom = 12, -- the starter lobby's ticket line (GUEST_QUEUE_MAX)
	ticketBase = 5,
	ticketPerLevel = 2,
	snackBase = 3,
	snackPerLevel = 1,
	rarityAverage = 0.995 * 1 + 0.005 * 15,
	-- The player's hands. Tickets and popcorn as in the economy sim; cleaning
	-- is 0.8 s a seat plus a 3 s walk each way between counters and seats
	-- (about 1.3 s a seat for a row of 12, a bit slower than the sim's 1 s).
	handTicket = 2,
	handSnack = 3,
	handClean = 0.8,
	tripSeconds = 3,
	activeShare = 0.8, -- the player works 80% of the time (jobs take 1 / 0.8 longer)
	cashier = { base = 6, perLevel = 5 } :: StaffDef, -- per minute
	snackWorker = { base = 5, perLevel = 4 } :: StaffDef,
	cleaner = { base = 10, perLevel = 6 } :: StaffDef,
	step = 0.1,
	warmupSeconds = 300, -- not counted
}

-- STAFF (D-068): "staff" plays today's staff instead of the D-028 plan's:
-- Config's jobs a minute per level, 3 guests in 4 ordering a snack (the whole
-- menu, D-032), and work timed as Logic/StaffWork times it (the time past a
-- job counts toward the next; with nothing to do, a worker waits ready). Its
-- scenarios are full screens with the staff level each needs. "oldstaff" is
-- the same with the rates before D-068 (+5, +4 and +6 a level).
local STAFF_NOW: { [string]: StaffDef } = {
	cashier = { rates = { 10, 15, 20, 25, 30, 40, 50, 60, 70, 80 } },
	snackWorker = { rates = { 5, 9, 13, 17, 21, 29, 37, 45, 53, 61 } },
	cleaner = { rates = { 10, 16, 22, 28, 34, 46, 58, 70, 82, 94 } },
}
local STAFF_BEFORE_D068: { [string]: StaffDef } = {
	cashier = { rates = { 10, 15, 20, 25, 30, 35, 40, 45, 50, 55 } },
	snackWorker = { rates = { 5, 9, 13, 17, 21, 25, 29, 33, 37, 41 } },
	cleaner = { rates = { 10, 16, 22, 28, 34, 40, 46, 52, 58, 64 } },
}
-- WALK IN (D-070): in the game a new guest first walks in from the street
-- (Config.GUEST_WALK_IN_SECONDS, longer while a drawn guest really walks to
-- the booth: about 12 s on the showcase) and only then can buy. Today's line
-- ("all") counts those guests too, so 12 places fill with guests still on the
-- street. D-070's ("booth") counts the guests on their way only against the
-- places the booth will have free when they get there: a guest sets off while
-- the guests at the booth and on the way are fewer than the line's places
-- plus the tickets the booth sells during one walk in (its pace over the last
-- two; none while every seat is taken), and fewer than streetMax are on the
-- way; one who still finds the line full walks away again (GuestQueue.tick).
-- "walkin" compares both; without it nobody walks in, as before.
local mode = {
	afk = false, -- nobody at the counters: staff only
	staffWork = false, -- time staff jobs as Logic/StaffWork does
	orderShare = 1, -- guests who order a snack (every guest bought popcorn in D-028's plan)
	walkIn = 0, -- seconds from the street to the booth (0: guests appear at the booth)
	lineRule = "all" :: "all" | "booth", -- what fills the line's 12 places (see WALK IN)
	streetMax = 32, -- "booth": the most guests on their way in at once (Config.GUEST_STREET_MAX)
}

export type Rules = {
	name: string,
	showtimes: boolean, -- false: each guest watches 40 s from when they sit (today's code)
	stagger: boolean, -- screens start their shows spread over the cycle
	latecomersStay: boolean, -- a guest who sits down during a film stays for the next one too
	waves: boolean?, -- guests arrive only while a screen's doors are open (its seats' guests, all in the break)
	sell: "clean" | "dirty" | "ahead", -- which seats a ticket can be sold for (see sellable)
	cleanSeconds: number?, -- per seat (default P.handClean)
	tripSeconds: number?, -- each way between counters and seats (default P.tripSeconds)
}

export type Scenario = {
	name: string,
	seats: number,
	screens: number,
	ticketLevel: number,
	snackLevel: number,
	cashier: number, -- staff levels, 0 = not hired
	snackWorker: number,
	cleaner: number,
}

local SCENARIOS: { Scenario } = {
	{
		name = "min 5",
		seats = 12,
		screens = 1,
		ticketLevel = 4,
		snackLevel = 0,
		cashier = 0,
		snackWorker = 0,
		cleaner = 0,
	},
	{
		name = "min 15",
		seats = 20,
		screens = 1,
		ticketLevel = 7,
		snackLevel = 1,
		cashier = 0,
		snackWorker = 0,
		cleaner = 1,
	},
	{
		name = "min 30",
		seats = 24,
		screens = 1,
		ticketLevel = 8,
		snackLevel = 7,
		cashier = 2,
		snackWorker = 1,
		cleaner = 2,
	},
	{
		name = "min 60",
		seats = 48,
		screens = 2,
		ticketLevel = 10,
		snackLevel = 8,
		cashier = 4,
		snackWorker = 4,
		cleaner = 4,
	},
	{
		name = "min 120",
		seats = 72,
		screens = 3,
		ticketLevel = 10,
		snackLevel = 10,
		cashier = 8,
		snackWorker = 7,
		cleaner = 8,
	},
	{
		name = "min 240",
		seats = 92,
		screens = 4,
		ticketLevel = 10,
		snackLevel = 10,
		cashier = 10,
		snackWorker = 10,
		cleaner = 10,
	},
}

-- Every variant but one cleans at the economy sim's 1 s a seat, so the rows
-- differ only by their rules; "+ walking" adds the walk to the seats and
-- back (0.8 s a seat plus 3 s each way). Each variant changes one rule of
-- "Proposed" (docs/07-SHOWTIMES.md section 3).
local RULES: { Rules } = {
	{
		name = "Proposed",
		showtimes = true,
		stagger = true,
		latecomersStay = false,
		sell = "ahead",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "Proposed + walking",
		showtimes = true,
		stagger = true,
		latecomersStay = false,
		sell = "ahead",
	},
	{
		name = "Clean seats only",
		showtimes = true,
		stagger = true,
		latecomersStay = false,
		sell = "clean",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "Sell dirty seats",
		showtimes = true,
		stagger = true,
		latecomersStay = false,
		sell = "dirty",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "Latecomers stay",
		showtimes = true,
		stagger = true,
		latecomersStay = true,
		sell = "ahead",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "Arrivals in waves",
		showtimes = true,
		stagger = true,
		latecomersStay = false,
		waves = true,
		sell = "ahead",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "Screens in sync",
		showtimes = true,
		stagger = false,
		latecomersStay = false,
		sell = "ahead",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
	{
		name = "No showtimes",
		showtimes = false,
		stagger = true,
		latecomersStay = false,
		sell = "clean",
		cleanSeconds = 1,
		tripSeconds = 0,
	},
}

-- Screens start their shows at these fractions of the cycle, in the order
-- they were placed: 2 screens are half a cycle apart, 4 are a quarter apart,
-- and adding a screen never moves the others.
local STAGGER = { 0, 0.5, 0.25, 0.75 }

local function staffRate(def: StaffDef, level: number): number
	if level <= 0 then
		return 0
	end
	local rates = def.rates
	if rates then
		return rates[math.min(level, #rates)]
	end
	return (def.base or 0) + (def.perLevel or 0) * (level - 1)
end

local function guestSeats(sc: Scenario): number
	return math.min(sc.seats, P.seatsPerScreen * sc.screens)
end

-- THE RATE MODEL (copied from tools/economy-sim.luau) ------------------------

type Rates = { guests: number, snacks: number, income: number }

local function rateModel(sc: Scenario): Rates
	local demand = guestSeats(sc) * 60 / P.cycleSeconds
	local hand = if mode.afk then 0 else 60 * P.activeShare
	local cashierRate = staffRate(P.cashier, sc.cashier)
	local workerRate = staffRate(P.snackWorker, sc.snackWorker)
	local cleanerRate = staffRate(P.cleaner, sc.cleaner)
	local lo, hi = 0, demand
	for _ = 1, 40 do
		local g = (lo + hi) / 2
		local need = math.max(0, g - cashierRate) * 2 + math.max(0, g - cleanerRate) * 1
		if need <= hand then
			lo = g
		else
			hi = g
		end
	end
	local guests = lo
	local handLeft = hand - math.max(0, guests - cashierRate) * 2 - math.max(0, guests - cleanerRate) * 1
	local snacks = math.min(guests * mode.orderShare, workerRate + math.max(0, handLeft) / 3)
	local ticketPrice = P.ticketBase + P.ticketPerLevel * sc.ticketLevel
	local snackPrice = P.snackBase + P.snackPerLevel * sc.snackLevel
	return {
		guests = guests,
		snacks = snacks,
		income = (guests * ticketPrice + snacks * snackPrice) * P.rarityAverage,
	}
end

-- THE SHOWTIMES MODEL -------------------------------------------------------

type Seat = {
	screen: number,
	dirty: boolean, -- trash on it: nobody sits until it is cleaned
	viewer: boolean, -- a guest sits on it
	booked: boolean, -- a guest with a ticket for it has not sat down yet
	arrived: boolean, -- ...and is standing by it (or in the lobby), waiting
	seatedAt: number, -- when the viewer's film started for them
}
type Order = { seat: number, at: number }
type Walker = { seat: number, arriveAt: number }

export type Result = {
	guests: number, -- per minute (tickets sold)
	snacks: number, -- per minute
	income: number, -- per minute
	lost: number, -- arrivals per minute that found no room and went away
	soldOut: number, -- share of the time guests waited in line and no seat could be sold
	line: number, -- average ticket line length
	watched: number, -- average seconds of film a guest saw
	late: number, -- share of guests who saw less than 20 s of film
	wait: number, -- average seconds a guest stood waiting for their seat
	idle: number, -- share of the player's time with nothing to do
	walkedAway: number, -- per minute: walked in, found the line full and left ("booth" only)
	street: number, -- average guests on their way in from the street
}

local function simulate(sc: Scenario, rules: Rules, minutes: number): Result
	local screens = sc.screens
	local seatCount = guestSeats(sc)
	local seats: { Seat } = {}
	for i = 1, seatCount do
		-- Seats fill the screens in turn, up to 24 each (D-027).
		table.insert(seats, {
			screen = (i - 1) % screens + 1,
			dirty = false,
			viewer = false,
			booked = false,
			arrived = false,
			seatedAt = 0,
		})
	end
	local screenSeats: { number } = table.create(screens, 0)
	for _, seat in seats do
		screenSeats[seat.screen] += 1
	end
	local arrivedAt: { [number]: number } = {}
	local offsets: { number } = {}
	for k = 1, screens do
		offsets[k] = if rules.stagger then STAGGER[k] * P.cycleSeconds else 0
	end
	local breakSeconds = P.cycleSeconds - P.filmSeconds

	-- Phase 0 = the doors open (the last film just ended); the film runs
	-- from breakSeconds to the end of the cycle.
	local function phase(k: number, t: number): number
		return (t - offsets[k]) % P.cycleSeconds
	end
	local function showIndex(k: number, t: number): number
		return math.floor((t - offsets[k]) / P.cycleSeconds)
	end

	local interval = P.cycleSeconds / math.max(seatCount, P.minGuestSeats)
	local arrivalTimer = 0
	local line = 0
	local onWay: { number } = {} -- when each guest on their way in reaches the booth, first first
	local soldAt: { number } = {} -- when each ticket of the last two walks in was sold ("booth")
	local walkedAway, streetTotal = 0, 0
	local orders: { Order } = {}
	local walkers: { Walker } = {}
	local lastShow: { number } = {}
	for k = 1, screens do
		lastShow[k] = showIndex(k, 0)
	end

	local cashierSeconds = 60 / math.max(staffRate(P.cashier, sc.cashier), 1e-9)
	local workerSeconds = 60 / math.max(staffRate(P.snackWorker, sc.snackWorker), 1e-9)
	local cleanerSeconds = 60 / math.max(staffRate(P.cleaner, sc.cleaner), 1e-9)
	local cashierFree, workerFree, cleanerFree = 0, 0, 0
	local orderRoll = 0 -- mode.orderShare: every 4th guest of 4 skips the snack bar, evenly
	local playerFree = 0
	local playerAt: "counters" | "seats" = "counters"
	local cleanSeconds = rules.cleanSeconds or P.handClean
	local tripSeconds = rules.tripSeconds or P.tripSeconds

	local counted = false
	local tickets, snacks, lost = 0, 0, 0
	local soldOutTime, lineTime, idleTime = 0, 0, 0
	local watchedTotal, watchedCount, lateCount = 0, 0, 0
	local waitTotal, waitCount = 0, 0

	-- Can a ticket be sold for this seat? Always a seat nobody else holds a
	-- ticket for; "clean" also needs it clean and empty, "dirty" empty.
	local function sellable(seat: Seat): boolean
		if seat.booked then
			return false
		end
		if rules.sell == "clean" then
			return not seat.dirty and not seat.viewer
		elseif rules.sell == "dirty" then
			return not seat.viewer
		end
		return true -- "ahead": also a seat whose film is still on
	end

	-- The seat a new ticket gets: one the guest can sit in now before one that
	-- needs cleaning, before one whose film is still on. Among clean or dirty
	-- seats, the screen whose film starts soonest, screens already showing a
	-- film last (the one with the most film left first); among taken seats,
	-- the one whose viewer leaves soonest.
	local function pickSeat(t: number): number?
		local best: number? = nil
		local bestRank = math.huge
		for index, seat in seats do
			if not sellable(seat) then
				continue
			end
			local p = phase(seat.screen, t)
			local rank = if not rules.showtimes
				then 0
				elseif p < breakSeconds then breakSeconds - p
				else 100 + p
			if seat.viewer then
				-- Its viewer leaves when their film ends: the sooner the better.
				local untilEnd = if p < breakSeconds
					then breakSeconds - p + P.filmSeconds
					else P.cycleSeconds - p
				rank = 20000 + (if rules.showtimes then untilEnd else 0)
			elseif seat.dirty then
				rank += 10000
			end
			if rank < bestRank then
				best, bestRank = index, rank
			end
		end
		return best
	end

	local function countSellable(): number
		local count = 0
		for _, seat in seats do
			if sellable(seat) and not seat.dirty and not seat.viewer then
				count += 1
			end
		end
		return count
	end

	-- A dirty seat to clean, one a guest is waiting for first.
	local function dirtySeat(): number?
		local any: number? = nil
		for index, seat in seats do
			if seat.dirty then
				if seat.booked then
					return index
				end
				any = any or index
			end
		end
		return any
	end

	local function guestsWaitingForCleaning(): boolean
		for _, seat in seats do
			if seat.dirty and seat.booked then
				return true
			end
		end
		return false
	end

	local function sell(t: number): boolean
		if line <= 0 then
			return false
		end
		local index = pickSeat(t)
		if index == nil then
			return false
		end
		line -= 1
		if mode.walkIn > 0 then
			table.insert(soldAt, t)
		end
		seats[index].booked = true
		orderRoll += mode.orderShare
		if orderRoll >= 1 then
			orderRoll -= 1
			table.insert(orders, { seat = index, at = t })
		else
			table.insert(walkers, { seat = index, arriveAt = t + P.walkToSeat }) -- no snack: to the seat
		end
		if counted then
			tickets += 1
		end
		return true
	end

	local function serve(t: number): boolean
		local order = table.remove(orders, 1)
		if order == nil then
			return false
		end
		table.insert(walkers, { seat = order.seat, arriveAt = t + P.walkToSeat })
		if counted then
			snacks += 1
		end
		return true
	end

	local function clean(): boolean
		local index = dirtySeat()
		if index == nil then
			return false
		end
		seats[index].dirty = false
		return true
	end

	local function leaveSeat(seat: Seat, watched: number)
		seat.viewer = false
		seat.dirty = true
		if counted then
			watchedTotal += watched
			watchedCount += 1
			if watched < 20 then
				lateCount += 1
			end
		end
	end

	local t = 0
	local endTime = P.warmupSeconds + minutes * 60
	while t < endTime do
		counted = t >= P.warmupSeconds

		-- 1. Films end: everyone on that screen leaves, and their seat needs cleaning.
		if rules.showtimes then
			for k = 1, screens do
				local show = showIndex(k, t)
				if show ~= lastShow[k] then
					lastShow[k] = show
					local filmStart = t - P.filmSeconds
					for _, seat in seats do
						if seat.screen == k and seat.viewer then
							if rules.latecomersStay and seat.seatedAt > filmStart + 1 then
								seat.seatedAt = filmStart + P.cycleSeconds -- watches the next film whole
							else
								leaveSeat(seat, t - math.max(seat.seatedAt, filmStart))
							end
						end
					end
				end
			end
		else
			for _, seat in seats do
				if seat.viewer and t - seat.seatedAt >= P.filmSeconds then
					leaveSeat(seat, P.filmSeconds)
				end
			end
		end

		-- 2. Guests reach their seats, and sit down once it is clean and empty.
		for i = #walkers, 1, -1 do
			local walker = walkers[i]
			if t >= walker.arriveAt then
				table.remove(walkers, i)
				seats[walker.seat].arrived = true
				arrivedAt[walker.seat] = t
			end
		end
		for index, seat in seats do
			if seat.arrived and not seat.dirty and not seat.viewer then
				seat.booked = false
				seat.arrived = false
				seat.viewer = true
				local p = phase(seat.screen, t)
				-- Sitting down during the break = watching the next film from its start.
				seat.seatedAt = if rules.showtimes and p < breakSeconds then t + (breakSeconds - p) else t
				if counted then
					waitTotal += t - (arrivedAt[index] or t)
					waitCount += 1
				end
			end
		end

		-- 3. Snack orders that waited too long: the guest goes to the film without one.
		while orders[1] and t - orders[1].at > P.snackPatience do
			local order = table.remove(orders, 1) :: Order
			table.insert(walkers, { seat = order.seat, arriveAt = t + P.walkToSeat })
		end

		-- 4. Arrivals: one every 75 s / seats while the line has room (as
		-- GuestQueue does today); a full line turns them away. "Arrivals in
		-- waves" brings the same number per cycle, but each screen's guests
		-- only while its doors are open.
		if rules.waves then
			local walkIns = math.max(seatCount, P.minGuestSeats) / seatCount
			for k = 1, screens do
				if phase(k, t) < breakSeconds then
					arrivalTimer += P.step * screenSeats[k] * walkIns / breakSeconds
				end
			end
		else
			arrivalTimer += P.step / interval
		end
		while soldAt[1] and soldAt[1] <= t - 2 * mode.walkIn do
			table.remove(soldAt, 1)
		end
		local perWalk = if mode.walkIn > 0 and pickSeat(t) ~= nil then #soldAt / 2 else 0
		while arrivalTimer >= 1 do
			arrivalTimer -= 1
			if mode.walkIn <= 0 then
				if line < P.lineRoom then
					line += 1
				elseif counted then
					lost += 1
				end
			elseif
				if mode.lineRule == "all"
					then line + #onWay < P.lineRoom
					else line + #onWay < P.lineRoom + perWalk and #onWay < mode.streetMax
			then
				table.insert(onWay, t + mode.walkIn)
			elseif counted then
				lost += 1
			end
		end
		-- Guests who walked in reach the booth: in line, or ("booth") away
		-- again when all its places are taken.
		while onWay[1] and onWay[1] <= t do
			table.remove(onWay, 1)
			if mode.lineRule == "booth" and line >= P.lineRoom then
				if counted then
					walkedAway += 1
				end
			else
				line += 1
			end
		end

		-- 5. Staff, each at their own job.
		if mode.staffWork then
			-- Logic/StaffWork: progress toward the next job (here the *Free
			-- numbers) grows by step / seconds a job; a ready worker with a job
			-- does it and keeps the time past it, one with none waits ready.
			local function work(progress: number, seconds: number, job: () -> boolean): number
				progress = math.min(2, progress + P.step / seconds)
				while progress >= 1 do
					if not job() then
						return 1
					end
					progress -= 1
				end
				return progress
			end
			if sc.cashier > 0 then
				cashierFree = work(cashierFree, cashierSeconds, function(): boolean
					return sell(t)
				end)
			end
			if sc.snackWorker > 0 then
				workerFree = work(workerFree, workerSeconds, function(): boolean
					return serve(t)
				end)
			end
			if sc.cleaner > 0 then
				cleanerFree = work(cleanerFree, cleanerSeconds, clean)
			end
		else
			if sc.cashier > 0 and t >= cashierFree and sell(t) then
				cashierFree = t + cashierSeconds
			end
			if sc.snackWorker > 0 and t >= workerFree and serve(t) then
				workerFree = t + workerSeconds
			end
			if sc.cleaner > 0 and t >= cleanerFree and clean() then
				cleanerFree = t + cleanerSeconds
			end
		end

		-- 6. The player does what pays most first, like the rate model: sell a
		-- ticket; else clean seats that guests wait for; else serve popcorn;
		-- else clean what is left. Back to the counters once nobody waits for
		-- a seat to be cleaned (or nothing is dirty).
		if t >= playerFree and not mode.afk then
			local speed = 1 / P.activeShare
			if playerAt == "counters" then
				local blocked = guestsWaitingForCleaning() or (line > 0 and pickSeat(t) == nil)
				if sell(t) then
					playerFree = t + P.handTicket * speed
				elseif blocked and dirtySeat() ~= nil then
					playerAt = "seats"
					playerFree = t + tripSeconds * speed
				elseif serve(t) then
					playerFree = t + P.handSnack * speed
				elseif dirtySeat() ~= nil then
					playerAt = "seats"
					playerFree = t + tripSeconds * speed
				elseif counted then
					idleTime += P.step
				end
			else
				local needed = guestsWaitingForCleaning() or countSellable() < line or orders[1] == nil
				if needed and clean() then
					playerFree = t + cleanSeconds * speed
				else
					playerAt = "counters"
					playerFree = t + tripSeconds * speed
				end
			end
		end

		if counted then
			lineTime += line * P.step
			streetTotal += #onWay * P.step
			if line > 0 and pickSeat(t) == nil then
				soldOutTime += P.step
			end
		end
		t += P.step
	end

	local ticketPrice = P.ticketBase + P.ticketPerLevel * sc.ticketLevel
	local snackPrice = P.snackBase + P.snackPerLevel * sc.snackLevel
	local countedSeconds = minutes * 60
	return {
		guests = tickets / minutes,
		snacks = snacks / minutes,
		income = (tickets * ticketPrice + snacks * snackPrice) * P.rarityAverage / minutes,
		lost = lost / minutes,
		soldOut = soldOutTime / countedSeconds,
		line = lineTime / countedSeconds,
		watched = if watchedCount > 0 then watchedTotal / watchedCount else 0,
		late = if watchedCount > 0 then lateCount / watchedCount else 0,
		wait = if waitCount > 0 then waitTotal / waitCount else 0,
		idle = idleTime / countedSeconds,
		walkedAway = walkedAway / minutes,
		street = streetTotal / countedSeconds,
	}
end

-- RUN ----------------------------------------------------------------------

local args = table.clone(process.args)
if args[1] == "--" then
	table.remove(args, 1)
end
local minutes = tonumber(args[1]) or 60
mode.afk = table.find(args, "afk") ~= nil
local staffSet = if table.find(args, "oldstaff")
	then STAFF_BEFORE_D068
	elseif table.find(args, "staff") then STAFF_NOW
	else nil
local scenarios, rulesList = SCENARIOS, RULES
if staffSet then
	P.cashier, P.snackWorker, P.cleaner = staffSet.cashier, staffSet.snackWorker, staffSet.cleaner
	mode.staffWork = true
	mode.orderShare = 0.75
	-- Full screens (24 seats each), top prices, and the staff level each
	-- number of screens needs (D-068), under the rules the game plays.
	scenarios = {}
	for _, full in { { screens = 2, level = 6 }, { screens = 3, level = 8 }, { screens = 4, level = 10 } } do
		table.insert(scenarios, {
			name = `{full.screens} full screens, staff level {full.level}`,
			seats = full.screens * P.seatsPerScreen,
			screens = full.screens,
			ticketLevel = 10,
			snackLevel = 10,
			cashier = full.level,
			snackWorker = full.level,
			cleaner = full.level,
		})
	end
	rulesList = { RULES[1] }
end

-- WALK IN (D-070): each scenario under "Proposed", with nobody walking in
-- (as above), then 8 s and 12 s walks under today's line and D-070's. With
-- staff, one more cinema whose staff are too slow for it: there D-070's line
-- has guests walk in and away again where today's turns them away outside.
local walkin = table.find(args, "walkin") ~= nil
local WALK_VARIANTS: { { name: string, walkIn: number, rule: "all" | "booth" } } = {
	{ name = "none (as before)", walkIn = 0, rule = "all" },
	{ name = "8 s, today's line", walkIn = 8, rule = "all" },
	{ name = "8 s, D-070's line", walkIn = 8, rule = "booth" },
	{ name = "12 s, today's line", walkIn = 12, rule = "all" },
	{ name = "12 s, D-070's line", walkIn = 12, rule = "booth" },
}
if walkin then
	rulesList = { RULES[1] }
	if staffSet then
		table.insert(scenarios, {
			name = "4 full screens, staff level 5 (too slow for them)",
			seats = 4 * P.seatsPerScreen,
			screens = 4,
			ticketLevel = 10,
			snackLevel = 10,
			cashier = 5,
			snackWorker = 5,
			cleaner = 5,
		})
	end
end

local function money(n: number): string
	return string.format("$%d", math.floor(n + 0.5))
end

print(`Showtimes simulation: {minutes} minutes per run after a 5 minute warm-up.`)
print("Rate model = tools/economy-sim.luau (all work spread evenly over the minute).")
if mode.afk then
	print("AFK: nobody at the counters, staff only.")
end
if walkin then
	print(
		`Walk in: guests reach the booth 8 or 12 s after they arrive; today's line counts them on the way, D-070's only at the booth (up to {mode.streetMax} on the way).`
	)
end
if staffSet then
	print(
		`Staff: {if staffSet == STAFF_NOW then "today's (D-068)" else "before D-068"}; 3 guests in 4 order a snack; prices as in D-028's plan.`
	)
end
print("")
for _, sc in scenarios do
	local r = rateModel(sc)
	print(
		string.format(
			"%s: %d seats, %d screen(s), staff C/S/Cl %d/%d/%d | rate model: %.1f guests/min, %.1f snacks/min, %s/min",
			sc.name,
			sc.seats,
			sc.screens,
			sc.cashier,
			sc.snackWorker,
			sc.cleaner,
			r.guests,
			r.snacks,
			money(r.income)
		)
	)
	if walkin then
		print(
			"  walk in, line       | guests | snacks | income  | vs no walk | lost/min | walked away | line | on the way | film seen"
		)
		local base: Result? = nil
		for _, v in WALK_VARIANTS do
			mode.walkIn, mode.lineRule = v.walkIn, v.rule
			local s = simulate(sc, RULES[1], minutes)
			local first = base or s
			base = first
			print(
				string.format(
					"  %-19s | %6.1f | %6.1f | %7s | %10s | %8.1f | %11.1f | %4.1f | %10.1f | %7.0f s",
					v.name,
					s.guests,
					s.snacks,
					money(s.income),
					if first.income > 0
						then string.format("%+.0f%%", (s.income / first.income - 1) * 100)
						else "n/a",
					s.lost,
					s.walkedAway,
					s.line,
					s.street,
					s.watched
				)
			)
		end
		mode.walkIn, mode.lineRule = 0, "all"
		print("")
		continue
	end
	print(
		"  rules               | guests | snacks | income  | vs model | lost/min | sold out | line | film seen | late | wait | idle"
	)
	for _, rules in rulesList do
		local s = simulate(sc, rules, minutes)
		print(
			string.format(
				"  %-19s | %6.1f | %6.1f | %7s | %8s | %8.1f | %7.0f%% | %4.1f | %7.0f s | %3.0f%% | %2.0f s | %3.0f%%",
				rules.name,
				s.guests,
				s.snacks,
				money(s.income),
				if r.income > 0 then string.format("%+.0f%%", (s.income / r.income - 1) * 100) else "n/a",
				s.lost,
				s.soldOut * 100,
				s.line,
				s.watched,
				s.late * 100,
				s.wait,
				s.idle * 100
			)
		)
	end
	print("")
end
