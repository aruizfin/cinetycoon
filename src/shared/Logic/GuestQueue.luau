--!strict
-- Pure model of one cinema's guests: the ticket line and the snack orders.
-- The economy runs on this state. The NPCs you see (server/Systems/GuestNpcs)
-- only draw it, so visuals can change without touching money.
--
-- Flow: guest arrives (with a rarity) -> walks in from the street for
-- `walkInSeconds` (docs/20-GUEST-ARRIVALS.md) -> waits in the ticket line ->
-- ticket sold -> orders a snack, or not (D-032: the server rolls the order,
-- Logic/SnackOrders; no order = straight to the film) -> snack served, or
-- gives up after `snackPatience` seconds -> goes to watch the film (handled
-- by the NPCs).
-- A line only holds the guests that fit in front of its counter: when the
-- player builds into it, the ones past its new end leave it (trimWaiting,
-- trimSnackOrders). While the ticket line is full, guests still come at the
-- same pace and walk away (`turnedAway`): only counted, never served.

local GuestQueue = {}

export type Guest = {
	id: number, -- unique within this cinema
	rarity: string, -- a RarityTier id, e.g. "Common" or "Legendary"
	orderedAt: number?, -- state clock when the snack was ordered
	order: { string }?, -- the snack order (SnackMenu item ids); nil until the ticket, empty = no snack
	readyAt: number?, -- state clock when they have walked in from the street and can buy; nil = already in
}

export type State = {
	waiting: { Guest }, -- ticket line, front first
	snackOrders: { Guest }, -- ticket holders waiting for a snack, oldest first
	arrivalTimer: number, -- seconds accumulated toward the next arrival
	awayTimer: number, -- the same while the line is full: toward the next guest who finds it full (kept between full spells)
	clock: number, -- seconds this cinema has been open
	nextId: number,
}

export type TickParams = {
	arrivalSeconds: number,
	walkInSeconds: number?, -- a new guest walks in from the street this long before they can buy (nil or 0: at once)
	maxWaiting: number,
	snackPatience: number,
	rollRarity: () -> string,
}

export type TickResult = {
	arrived: { Guest },
	gaveUp: { Guest }, -- snack orders that waited too long
	turnedAway: number, -- guests who came while the line was full and walked away (no rarity, no money)
}

function GuestQueue.new(): State
	return {
		waiting = {},
		snackOrders = {},
		arrivalTimer = 0,
		awayTimer = 0,
		clock = 0,
		nextId = 1,
	}
end

local function newGuest(state: State, rarity: string): Guest
	local guest: Guest = { id = state.nextId, rarity = rarity, orderedAt = nil }
	state.nextId += 1
	return guest
end

-- Advances time by `dt` seconds: new guests arrive every `arrivalSeconds`
-- (never more than `maxWaiting` in line; while it is full, the ones who come
-- walk away), and snack orders older than `snackPatience` seconds are dropped.
function GuestQueue.tick(state: State, dt: number, params: TickParams): TickResult
	assert(params.arrivalSeconds > 0, "arrivalSeconds must be > 0")
	local result: TickResult = { arrived = {}, gaveUp = {}, turnedAway = 0 }
	state.clock += dt

	if #state.waiting >= params.maxWaiting then
		state.arrivalTimer = 0
		-- They still come at the same pace, find the line full and leave.
		-- Counted for the street and the owner's notice, nothing else: no
		-- rarity is rolled and nobody joins (docs/20, "Busy cinemas").
		state.awayTimer += dt
		while state.awayTimer >= params.arrivalSeconds do
			state.awayTimer -= params.arrivalSeconds
			result.turnedAway += 1
		end
	else
		-- awayTimer keeps its remainder: a slow seller frees one place now
		-- and then, the line fills again a few seconds later, and each of
		-- those full spells can be shorter than `arrivalSeconds`. Added up,
		-- they still turn away one guest per `arrivalSeconds` spent full.
		state.arrivalTimer += dt
		while state.arrivalTimer >= params.arrivalSeconds and #state.waiting < params.maxWaiting do
			state.arrivalTimer -= params.arrivalSeconds
			local guest = newGuest(state, params.rollRarity())
			local walkIn = params.walkInSeconds or 0
			if walkIn > 0 then
				-- arrivalTimer is now how long ago they arrived, within this step.
				guest.readyAt = state.clock - state.arrivalTimer + walkIn
			end
			table.insert(state.waiting, guest)
			table.insert(result.arrived, guest)
		end
		if #state.waiting >= params.maxWaiting then
			state.arrivalTimer = 0
		end
	end

	-- Orders are oldest first, so expired ones are always at the front.
	while #state.snackOrders > 0 do
		local oldest = state.snackOrders[1]
		local orderedAt = oldest.orderedAt or state.clock
		if state.clock - orderedAt < params.snackPatience then
			break
		end
		table.remove(state.snackOrders, 1)
		table.insert(result.gaveUp, oldest)
	end

	return result
end

-- Has this guest walked in from the street yet (can they buy a ticket)?
function GuestQueue.isReady(state: State, guest: Guest): boolean
	local readyAt = guest.readyAt
	return readyAt == nil or readyAt <= state.clock
end

-- Keeps `guest` from buying for `seconds` more from now, while they are seen
-- walking in (D-049: nobody buys a ticket on the sidewalk). GuestNpcs holds a
-- guest it draws on the street until they could have walked to the booth.
-- Only a guest walking in from the street (readyAt set) is held, and never
-- for less time than they already were.
function GuestQueue.holdFor(state: State, guest: Guest, seconds: number)
	local readyAt = guest.readyAt
	if readyAt == nil or seconds ~= seconds or seconds <= 0 then
		return
	end
	guest.readyAt = math.max(readyAt, state.clock + seconds)
end

-- How many guests at the front of the ticket line have walked in: the ones
-- the booth can sell to, in order (behind them, the rest are still on the
-- street).
function GuestQueue.readyCount(state: State): number
	local count = 0
	for _, guest in state.waiting do
		if not GuestQueue.isReady(state, guest) then
			break
		end
		count += 1
	end
	return count
end

-- Sells a ticket to the guest at the front of the line. With items in
-- `order` they join the snack orders with it; with none they skip the
-- snack bar. Returns that guest, or nil if nobody is waiting, or the guest
-- at the front is still walking in.
function GuestQueue.sellTicket(state: State, order: { string }): Guest?
	local guest = state.waiting[1]
	if guest == nil or not GuestQueue.isReady(state, guest) then
		return nil
	end
	table.remove(state.waiting, 1)
	guest.order = order
	if #order > 0 then
		guest.orderedAt = state.clock
		table.insert(state.snackOrders, guest)
	end
	return guest
end

-- Serves the oldest snack order. Returns that guest, or nil if none.
function GuestQueue.serveSnack(state: State): Guest?
	return table.remove(state.snackOrders, 1)
end

-- Removes the guests past the first `max` of `list` and returns them, in
-- the order they stood.
local function trimBack(list: { Guest }, max: number): { Guest }
	local keep = math.max(0, math.floor(max))
	local removed: { Guest } = {}
	while #list > keep do
		table.insert(removed, 1, table.remove(list) :: Guest)
	end
	return removed
end

-- The player built into the ticket line: only `max` guests still fit.
-- Returns the ones past them (the back of the line); they leave without a
-- ticket.
function GuestQueue.trimWaiting(state: State, max: number): { Guest }
	return trimBack(state.waiting, max)
end

-- The player built into the snack line: only `max` orders still fit.
-- Returns the newest ones past them; like an order that waited too long,
-- they skip the snack.
function GuestQueue.trimSnackOrders(state: State, max: number): { Guest }
	return trimBack(state.snackOrders, max)
end

-- Adds a guest straight to the line, ignoring the line limit.
-- For dev commands only (/guests, /legendary).
function GuestQueue.addGuest(state: State, rarity: string): Guest
	local guest = newGuest(state, rarity)
	table.insert(state.waiting, guest)
	return guest
end

return GuestQueue
