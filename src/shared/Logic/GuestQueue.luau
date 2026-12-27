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
--
-- What fills the ticket line (D-070): only the guests at the booth take its
-- places. Guests still walking in from the street count only against the
-- places the booth will have free by the time they get there: a new guest
-- sets off while the guests at the booth and on the way are fewer than the
-- line's places plus the tickets the booth sells during one walk in (its
-- pace over the last two; none while it can't sell: SOLD OUT), and fewer
-- than `streetMax` are on the way. One who walks in to a full line all the
-- same walks away again (`walkedAway`; a star never does). Before D-070 the
-- guests on the way took places too, so a big cinema's line was "full" with
-- most of it still on the street: 4 full screens let in about 51 guests a
-- minute of 76.8 (Studio test of PR 67). The booth sells to the first guest
-- who is in, even if one ahead of them is still walking.
--
-- A star stops on the red carpet first, for its photo (D-103,
-- Logic/PhotoStop): it stands `aside`, in no place of the line and on no way
-- to it, until it comes back to walk up to the line's end.

local GuestQueue = {}

export type Guest = {
	id: number, -- unique within this cinema
	rarity: string, -- a RarityTier id, e.g. "Common" or "Legendary"
	species: string?, -- a creature guest's species (D-081), picked with its rarity; nil = a person
	orderedAt: number?, -- state clock when the snack was ordered
	order: { string }?, -- the snack order (SnackMenu item ids); nil until the ticket, empty = no snack
	readyAt: number?, -- state clock when they have walked in from the street and can buy; nil = already in
	arrivedAt: number?, -- state clock when they arrived on the street (nil: added already in)
	aside: boolean?, -- a star on the red carpet (D-103): in `waiting`, but in no line until comeBack
}

export type State = {
	waiting: { Guest }, -- ticket line, front first
	snackOrders: { Guest }, -- ticket holders waiting for a snack, oldest first
	arrivalTimer: number, -- seconds accumulated toward the next arrival
	awayTimer: number, -- the same while the line is full: toward the next guest who finds it full (kept between full spells)
	clock: number, -- seconds this cinema has been open
	nextId: number,
	sales: { number }, -- state clock of each ticket sold during the last two walks in, oldest first (D-070)
	walkSeconds: number, -- how long guests took to walk in lately, from the tickets sold (0: none yet)
	firstIn: number?, -- the very first guest sets off at this clock, even if `arrivalSeconds` is longer (nil: no hurry)
}

export type TickParams = {
	arrivalSeconds: number,
	walkInSeconds: number?, -- a new guest walks in from the street this long before they can buy (nil or 0: at once)
	maxWaiting: number, -- places in the ticket line, for the guests at the booth
	streetMax: number?, -- the most guests on their way in at once (nil: no limit)
	stays: ((guest: Guest) -> boolean)?, -- a guest who never walks away from a full line (a star)
	canSell: boolean?, -- false while the booth can't sell (SOLD OUT): guests on their way get only the line's places
	snackPatience: number,
	-- The next guest's rarity, and its species if it is a creature (D-081).
	rollRarity: () -> (string, string?),
}

export type TickResult = {
	arrived: { Guest },
	gaveUp: { Guest }, -- snack orders that waited too long
	turnedAway: number, -- guests who came while the line was full and walked away (no rarity, no money)
	walkedAway: { Guest }, -- walked in, found every place at the booth taken and left (no money)
}

-- `firstIn`: seconds until the first guest sets off. A new cinema's guests
-- come many seconds apart (D-100), and nobody should start by waiting.
function GuestQueue.new(firstIn: number?): State
	return {
		waiting = {},
		snackOrders = {},
		arrivalTimer = 0,
		awayTimer = 0,
		clock = 0,
		nextId = 1,
		sales = {},
		walkSeconds = 0,
		firstIn = firstIn,
	}
end

local function newGuest(state: State, rarity: string, species: string?): Guest
	local guest: Guest = { id = state.nextId, rarity = rarity, species = species, orderedAt = nil }
	state.nextId += 1
	return guest
end

-- Advances time by `dt` seconds: new guests arrive every `arrivalSeconds`
-- while the line has room for them (see the header: D-070); while it has
-- none, the ones who come walk away. Guests who walked in during the step
-- take a place at the booth, or walk away when every place is taken. Snack
-- orders older than `snackPatience` seconds are dropped.
function GuestQueue.tick(state: State, dt: number, params: TickParams): TickResult
	assert(params.arrivalSeconds > 0, "arrivalSeconds must be > 0")
	local result: TickResult = { arrived = {}, gaveUp = {}, turnedAway = 0, walkedAway = {} }
	local before = state.clock
	state.clock += dt
	local walkIn = params.walkInSeconds or 0

	-- The booth's pace: the tickets it sold over the last two walks in, per
	-- walk in, is how many places it frees while a guest who sets off now
	-- walks. Over two walks, not one: guests come in bunches, a count over
	-- one jumps up and down with them, and a small line then lets in fewer
	-- than come (a 2-place line with a 12 s walk took 13 of 19 a minute).
	-- Nothing while it can't sell: the guests who come then get only the
	-- line's own places, and fewer walk in to find them taken.
	local sales = state.sales
	local window = 2 * math.max(walkIn, state.walkSeconds)
	while sales[1] ~= nil and sales[1] <= state.clock - window do
		table.remove(sales, 1)
	end
	local perWalk = if params.canSell == false then 0 else #sales / 2

	-- At the booth: the guests who had walked in before this step. The rest
	-- are on their way, but for a star on the red carpet.
	local atBooth, onStreet = 0, 0
	for _, guest in state.waiting do
		local readyAt = guest.readyAt
		if guest.aside then
			continue
		elseif readyAt == nil or readyAt <= before then
			atBooth += 1
		else
			onStreet += 1
		end
	end
	local streetMax = params.streetMax or math.huge
	local function full(): boolean
		return atBooth + onStreet >= params.maxWaiting + perWalk or onStreet >= streetMax
	end

	local firstIn = state.firstIn
	if firstIn ~= nil and state.nextId == 1 and state.clock >= firstIn then
		-- Nobody has come yet: the first one sets off in this step.
		state.arrivalTimer = math.max(state.arrivalTimer, params.arrivalSeconds - dt)
	end

	if full() then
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
		while state.arrivalTimer >= params.arrivalSeconds and not full() do
			state.arrivalTimer -= params.arrivalSeconds
			local rarity, species = params.rollRarity()
			local guest = newGuest(state, rarity, species)
			if walkIn > 0 then
				-- arrivalTimer is now how long ago they arrived, within this step.
				local arrivedAt = state.clock - state.arrivalTimer
				guest.arrivedAt = arrivedAt
				guest.readyAt = arrivedAt + walkIn
				onStreet += 1
			else
				atBooth += 1
			end
			table.insert(state.waiting, guest)
			table.insert(result.arrived, guest)
		end
		if full() then
			state.arrivalTimer = 0
		end
	end

	-- The guests whose walk in ended during this step, in line order: a
	-- place at the booth each while there is one. One who finds every place
	-- taken walks away again, unless they never do (a star).
	local index = 1
	while index <= #state.waiting do
		local guest = state.waiting[index]
		local readyAt = guest.readyAt
		if readyAt ~= nil and readyAt > before and readyAt <= state.clock then
			if atBooth >= params.maxWaiting and not (params.stays ~= nil and params.stays(guest)) then
				table.remove(state.waiting, index)
				table.insert(result.walkedAway, guest)
				continue
			end
			atBooth += 1
		end
		index += 1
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
	return not guest.aside and (readyAt == nil or readyAt <= state.clock)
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

-- How many guests in the ticket line have walked in: the ones at the booth,
-- who take its places and can buy (D-070). The rest are still on the street.
function GuestQueue.readyCount(state: State): number
	local count = 0
	for _, guest in state.waiting do
		if GuestQueue.isReady(state, guest) then
			count += 1
		end
	end
	return count
end

-- Where in the line the guest stands who buys the next ticket: the first
-- one who has walked in (D-070: a guest ahead of them still on the street
-- doesn't hold them up). Nil if nobody is at the booth.
local function nextIndex(state: State): number?
	for index, guest in state.waiting do
		if GuestQueue.isReady(state, guest) then
			return index
		end
	end
	return nil
end

-- The guest who buys the next ticket, or nil if nobody is at the booth.
function GuestQueue.nextToBuy(state: State): Guest?
	local index = nextIndex(state)
	return if index then state.waiting[index] else nil
end

-- How much each sold ticket's walk in moves `walkSeconds` toward it.
local WALK_WEIGHT = 0.2

-- Sells a ticket to the next guest to buy one (nextToBuy). With items in
-- `order` they join the snack orders with it; with none they skip the snack
-- bar. Returns that guest, or nil if nobody at the booth.
function GuestQueue.sellTicket(state: State, order: { string }): Guest?
	local index = nextIndex(state)
	if index == nil then
		return nil
	end
	local guest = table.remove(state.waiting, index) :: Guest
	guest.order = order
	if #order > 0 then
		guest.orderedAt = state.clock
		table.insert(state.snackOrders, guest)
	end
	-- A place at the booth came free, and how long this guest walked in
	-- (readyAt includes the walk GuestNpcs drew) tells how long the next
	-- ones take: what "a walk in" is when tick reckons the booth's pace.
	table.insert(state.sales, state.clock)
	local arrivedAt, readyAt = guest.arrivedAt, guest.readyAt
	if arrivedAt ~= nil and readyAt ~= nil then
		local walk = math.max(0, readyAt - arrivedAt)
		state.walkSeconds = if state.walkSeconds <= 0
			then walk
			else state.walkSeconds + (walk - state.walkSeconds) * WALK_WEIGHT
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

-- The player built into the ticket line: only `max` guests still fit at the
-- booth. Returns the ones past them (the back of the line), in line order;
-- they leave without a ticket. Guests still walking in stay on their way
-- (D-070): they find the shorter line when they get there.
function GuestQueue.trimWaiting(state: State, max: number): { Guest }
	local keep = math.max(0, math.floor(max))
	local removed: { Guest } = {}
	local seen = 0
	local index = 1
	while index <= #state.waiting do
		local guest = state.waiting[index]
		if GuestQueue.isReady(state, guest) then
			seen += 1
			if seen > keep then
				table.insert(removed, table.remove(state.waiting, index) :: Guest)
				continue
			end
		end
		index += 1
	end
	return removed
end

-- The player built into the snack line: only `max` orders still fit.
-- Returns the newest ones past them; like an order that waited too long,
-- they skip the snack.
function GuestQueue.trimSnackOrders(state: State, max: number): { Guest }
	return trimBack(state.snackOrders, max)
end

-- A star comes (Logic/StarWait, D-103), whether the line has room or not: it
-- stays in a full one (`stays`, D-070). It stands aside first, on the red
-- carpet for its photo (Logic/PhotoStop), until comeBack.
function GuestQueue.walkAside(state: State, rarity: string, species: string?): Guest
	local guest = newGuest(state, rarity, species)
	guest.aside = true
	table.insert(state.waiting, guest)
	return guest
end

-- It sets off for the end of the line now, a walk of `seconds`. False if it
-- isn't aside (any more).
function GuestQueue.comeBack(state: State, guestId: number, seconds: number): boolean
	for index, guest in state.waiting do
		if guest.id == guestId and guest.aside then
			table.remove(state.waiting, index)
			guest.aside = nil
			guest.readyAt = if seconds > 0 then state.clock + seconds else nil
			table.insert(state.waiting, guest)
			return true
		end
	end
	return false
end

-- Adds a guest straight to the line, ignoring the line limit.
-- For dev commands only (/guests, /legendary).
function GuestQueue.addGuest(state: State, rarity: string, species: string?): Guest
	local guest = newGuest(state, rarity, species)
	table.insert(state.waiting, guest)
	return guest
end

return GuestQueue
