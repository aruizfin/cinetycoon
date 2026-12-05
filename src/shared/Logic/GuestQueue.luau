--!strict
-- Pure model of one cinema's guests: the ticket line and the snack orders.
-- The economy runs on this state. The NPCs you see (server/Systems/GuestNpcs)
-- only draw it, so visuals can change without touching money.
--
-- Flow: guest arrives (with a rarity) -> waits in the ticket line ->
-- ticket sold -> orders a snack -> snack served, or gives up after
-- `snackPatience` seconds -> goes to watch the film (handled by the NPCs).

local GuestQueue = {}

export type Guest = {
	id: number, -- unique within this cinema
	rarity: string, -- a RarityTier id, e.g. "Common" or "Legendary"
	orderedAt: number?, -- state clock when the snack was ordered
}

export type State = {
	waiting: { Guest }, -- ticket line, front first
	snackOrders: { Guest }, -- ticket holders waiting for a snack, oldest first
	arrivalTimer: number, -- seconds accumulated toward the next arrival
	clock: number, -- seconds this cinema has been open
	nextId: number,
}

export type TickParams = {
	arrivalSeconds: number,
	maxWaiting: number,
	snackPatience: number,
	rollRarity: () -> string,
}

export type TickResult = {
	arrived: { Guest },
	gaveUp: { Guest }, -- snack orders that waited too long
}

function GuestQueue.new(): State
	return {
		waiting = {},
		snackOrders = {},
		arrivalTimer = 0,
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
-- (never more than `maxWaiting` in line), and snack orders older than
-- `snackPatience` seconds are dropped.
function GuestQueue.tick(state: State, dt: number, params: TickParams): TickResult
	assert(params.arrivalSeconds > 0, "arrivalSeconds must be > 0")
	local result: TickResult = { arrived = {}, gaveUp = {} }
	state.clock += dt

	if #state.waiting >= params.maxWaiting then
		state.arrivalTimer = 0
	else
		state.arrivalTimer += dt
		while state.arrivalTimer >= params.arrivalSeconds and #state.waiting < params.maxWaiting do
			state.arrivalTimer -= params.arrivalSeconds
			local guest = newGuest(state, params.rollRarity())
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

-- Sells a ticket to the guest at the front of the line, who then orders a
-- snack. Returns that guest, or nil if nobody is waiting.
function GuestQueue.sellTicket(state: State): Guest?
	local guest = table.remove(state.waiting, 1)
	if guest == nil then
		return nil
	end
	guest.orderedAt = state.clock
	table.insert(state.snackOrders, guest)
	return guest
end

-- Serves the oldest snack order. Returns that guest, or nil if none.
function GuestQueue.serveSnack(state: State): Guest?
	return table.remove(state.snackOrders, 1)
end

-- Adds a guest straight to the line, ignoring the line limit.
-- For dev commands only (/guests, /legendary).
function GuestQueue.addGuest(state: State, rarity: string): Guest
	local guest = newGuest(state, rarity)
	table.insert(state.waiting, guest)
	return guest
end

return GuestQueue
