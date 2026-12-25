--!strict
-- Showtimes: the rules of shows and cleaning (Decision D-028, PROPOSED;
-- docs/07-SHOWTIMES.md). Pure: one State per cinema, driven by numbers. The
-- server (Systems/Shows) runs it on the server clock, the signs
-- (ShowController) use its clock maths on the same clock, and the unit
-- tests (tests/Showtimes.spec.luau) run it on plain numbers.
--
-- A show is `cycleSeconds` long: the doors are open first, then the film
-- (`filmSeconds`) runs to the end of the show (rule 1). Each screen runs
-- its shows from its own epoch, the cinema's opening plus its slot's share
-- of a show (`stagger`: the 2nd screen placed runs half a show later, the
-- 3rd and 4th a quarter), so the trash comes one screen at a time (rule 2).
-- Each seat belongs to one screen (rule 3, assignScreens).
--
-- A ticket is a seat (rule 4): the best seat nobody holds a ticket for (of
-- seats alike, one on the floor of its screen least full for its size, so
-- a balcony fills along with the seats under it). Its guest gets popcorn,
-- walks to the seat and sits once it is clean and empty (rule 5), except
-- in the last `lateSeconds` of its film: then they wait for the next show,
-- so a seat cleaned just before a film ends stays clean. When a film ends
-- its whole audience leaves, and each seat they used has trash (rule 6)
-- until someone cleans it (rule 7).

local Showtimes = {}

export type Params = {
	cycleSeconds: number, -- one show: the doors open, then the film
	filmSeconds: number, -- the film, at the end of each show
	stagger: { number }, -- when each screen's shows start, as a share of a show, by slot
	walkSeconds: number, -- from the snack bar to a seat: when a guest counts as there, drawn or not
	lateSeconds: number, -- in a film's last lateSeconds nobody sits down: they wait for the next show
}

-- Where a ticket holder is: in the snack line, on the way to the seat,
-- standing by it (its last viewer is still watching, it has trash, or its
-- film is nearly over), or sitting on it.
export type Status = "Snack" | "Walking" | "Waiting" | "Seated"

export type Ticket = {
	guest: number,
	seat: string,
	status: Status,
	arriveAt: number, -- when a walking guest reaches the seat
}

export type Seat = {
	id: string,
	screen: number, -- the id of the screen it belongs to
	level: number, -- the floor it stands on (D-037: -1 the basement, 0 the ground, 1 to 3 up)
	sees: boolean, -- it sees its screen: false for one in front of none (a row with its back to them all)
	trash: boolean, -- nobody sits on it until it is cleaned
	trashedAt: number?, -- when its film ended and left the trash: the cleaner cleans the oldest first
	viewer: number?, -- the guest sitting on it
	holder: number?, -- the guest with a ticket for it who has not sat down yet
}

-- A seat as the layout has it: its id, the screen it belongs to, its floor
-- (nil = the ground) and whether it sees that screen (nil = it does).
export type SeatInfo = { id: string, screen: number, level: number?, sees: boolean? }

export type State = {
	openedAt: number, -- when the cinema opened: its first screen's first show starts then
	seats: { [string]: Seat },
	order: { string }, -- seat ids in layout order: of seats alike on floors as full, the first is sold first
	screens: { number }, -- screen ids in placement order
	slots: { [number]: number }, -- screen id -> slot (1 = placed first): its stagger and its films
	lastShow: { [number]: number }, -- screen id -> the show that was on at the last advance
	tickets: { [number]: Ticket }, -- by guest id
}

export type Events = {
	left: { number }, -- guests whose film ended: they go home
	sat: { number }, -- guests who sat down
	trashed: number, -- seats that got trash
}

-- Why the booth cannot sell a ticket: no seat has a screen ("noSeats"), or
-- every seat already has a ticket holder, some of them waiting for a seat
-- with trash ("trash": clean it) or none of them ("full": build more seats,
-- or wait for a film to end).
export type SoldOut = "noSeats" | "trash" | "full"

-- A seat or a screen on the floor (any units, the same for both): where it
-- is and the way it faces, a seat toward where its guest looks and a screen
-- out of its picture. A screen also has room for `room` seats. `level` is
-- the floor it stands on (D-037: -1 the basement, 0 the ground, 1 to 3 the
-- floors up; nil = the ground).
export type SeatSpot = { id: string, x: number, z: number, dx: number, dz: number, level: number? }
export type ScreenSpot = {
	id: number,
	x: number,
	z: number,
	dx: number,
	dz: number,
	room: number,
	level: number?,
}

function Showtimes.new(openedAt: number): State
	return {
		openedAt = openedAt,
		seats = {},
		order = {},
		screens = {},
		slots = {},
		lastShow = {},
		tickets = {},
	}
end

-- THE CLOCK (the signs use it too) ------------------------------------------

-- Seconds the doors are open before each film.
function Showtimes.doorsSeconds(params: Params): number
	return params.cycleSeconds - params.filmSeconds
end

-- When the first show began for the screen in `slot`, in a cinema that
-- opened at `openedAt`.
function Showtimes.epochFor(params: Params, openedAt: number, slot: number): number
	local count = #params.stagger
	local share = if count > 0 then params.stagger[(slot - 1) % count + 1] else 0
	return openedAt + share * params.cycleSeconds
end

-- The same, for a screen of this cinema (by id).
function Showtimes.epochOf(state: State, params: Params, screen: number): number
	return Showtimes.epochFor(params, state.openedAt, state.slots[screen] or 1)
end

-- Which show a screen whose first show began at `epoch` has on at `t` (0 =
-- its first; before `epoch`, the one before it).
function Showtimes.showAt(params: Params, epoch: number, t: number): number
	return math.floor((t - epoch) / params.cycleSeconds)
end

-- Seconds into that show at `t`: 0 = its doors just opened.
function Showtimes.phaseAt(params: Params, epoch: number, t: number): number
	return (t - epoch) % params.cycleSeconds
end

-- What a screen's sign shows at `t`: whether the film is on, and the
-- seconds until it starts (doors open) or ends (film on).
function Showtimes.signAt(params: Params, epoch: number, t: number): (boolean, number)
	local phase = Showtimes.phaseAt(params, epoch, t)
	local doors = Showtimes.doorsSeconds(params)
	if phase < doors then
		return false, doors - phase
	end
	return true, params.cycleSeconds - phase
end

-- Whether a guest by a free seat of this screen waits for the next show at
-- `t` instead of sitting down: its film is in its last `lateSeconds`.
function Showtimes.tooLateToSit(state: State, params: Params, screen: number, t: number): boolean
	local filmOn, left = Showtimes.signAt(params, Showtimes.epochOf(state, params, screen), t)
	return filmOn and left < params.lateSeconds
end

-- How far down a list of `count` titles a screen's films start: its share
-- of a show (`stagger`) of the way round the list, so the screens spread
-- over the list as they spread over a show, and a film comes back on
-- another screen as late as it can. With 14 films the 2nd screen (half a
-- show after the 1st) starts 7 titles on: a film it plays came on the 1st
-- screen 8 minutes before (6.5 shows), not 37 s (playtest 2026-12-25,
-- finding 2). With 3 or 4 screens a film comes back on another one after
-- at least 3.25 shows, 4 minutes. Fixed by slot, so a screen's films never
-- change when another screen is placed or sold.
function Showtimes.filmOffset(params: Params, count: number, slot: number): number
	local shares = #params.stagger
	if count <= 0 or shares == 0 then
		return 0
	end
	local share = params.stagger[(slot - 1) % shares + 1]
	return (-math.floor(share * (count - 1) + 0.5)) % count
end

-- The film a show plays: the next title every show, each screen from its
-- own place in the list (filmOffset).
function Showtimes.filmTitle(params: Params, titles: { string }, show: number, slot: number): string
	local count = #titles
	if count == 0 then
		return ""
	end
	return titles[(show + Showtimes.filmOffset(params, count, slot)) % count + 1]
end

-- SEATS AND SCREENS ---------------------------------------------------------

-- How a seat sees a screen, best first (assignScreens): in front of it on
-- its own floor, in front of it on a floor below (a balcony looks down over
-- its edge), or not at all (behind it, or on a floor above: the floor in
-- between hides it). The basement has the ground over all of it, so only a
-- seat down there sees a screen down there. Of the screens it can't see, one
-- on its own floor comes first, as in a cinema of one floor.
local VIEW_SAME_FLOOR = 0
local VIEW_FLOOR_BELOW = 1
local VIEW_NONE_SAME_FLOOR = 2
local VIEW_NONE = 3

-- Gives each seat its screen (rule 3): the nearest screen in front of it
-- (ahead of the seat, with the seat on its picture side) on its own floor
-- that still has room, else the nearest in front of it on a floor below
-- (not the basement: the ground covers it), else the nearest screen with
-- room on its own floor, else the nearest with room on any floor (so the
-- seat still has a show). The nearest pairs are matched first,
-- so a screen's room goes to the seats closest to it; ties go to the seat
-- listed first. A seat past every screen's room gets none.
-- Also returns which seats see the screen they got (by id): the screen's
-- sign counts the trash of those only (trashCount).
function Showtimes.assignScreens(
	seats: { SeatSpot },
	screens: { ScreenSpot }
): ({ [string]: number }, { [string]: boolean })
	type Pair = { seat: number, screen: number, distance: number, view: number }
	local candidates: { Pair } = {}
	for seatIndex, seat in seats do
		local seatLevel = seat.level or 0
		for screenIndex, screen in screens do
			local ox, oz = screen.x - seat.x, screen.z - seat.z
			local ahead = ox * seat.dx + oz * seat.dz > 0
			local facing = ox * screen.dx + oz * screen.dz < 0 -- the seat is on the picture side
			local screenLevel = screen.level or 0
			local view = VIEW_NONE
			if ahead and facing and screenLevel == seatLevel then
				view = VIEW_SAME_FLOOR
			elseif ahead and facing and screenLevel < seatLevel and screenLevel >= 0 then
				view = VIEW_FLOOR_BELOW
			elseif screenLevel == seatLevel then
				view = VIEW_NONE_SAME_FLOOR
			end
			table.insert(candidates, {
				seat = seatIndex,
				screen = screenIndex,
				distance = ox * ox + oz * oz,
				view = view,
			})
		end
	end
	table.sort(candidates, function(a: Pair, b: Pair): boolean
		if a.view ~= b.view then
			return a.view < b.view
		end
		if a.distance ~= b.distance then
			return a.distance < b.distance
		end
		if a.seat ~= b.seat then
			return a.seat < b.seat
		end
		return a.screen < b.screen
	end)
	local room: { number } = {}
	for _, screen in screens do
		table.insert(room, screen.room)
	end
	local assigned: { [string]: number } = {}
	local sees: { [string]: boolean } = {}
	for _, pair in candidates do
		local id = seats[pair.seat].id
		if assigned[id] == nil and room[pair.screen] > 0 then
			assigned[id] = screens[pair.screen].id
			sees[id] = pair.view <= VIEW_FLOOR_BELOW
			room[pair.screen] -= 1
		end
	end
	return assigned, sees
end

-- A screen's floor as one number (pickSeat): its screen id, then its level
-- (-1 to 6 fit).
local function floorKey(seat: Seat): number
	return seat.screen * 8 + seat.level + 1
end

-- The seat a new ticket gets at `t` (rule 4), or nil when every seat
-- already has a ticket holder. A seat the guest can sit in now comes before
-- one with trash, before one whose viewer is still watching; among clean
-- (or among trash) seats, the screen whose film starts soonest, and screens
-- already showing their film last, the one with the most film left first;
-- among taken seats, the one whose viewer leaves soonest. Of seats alike,
-- the one on the floor of its screen with the smallest share of its seats
-- taken (a ticket holder or a viewer), so the guests of a screen with seats
-- on two floors spread over both, as many on each as its seats there allow,
-- instead of filling the floor placed first (D-037: a balcony looking down
-- at a screen fills along with the rows under it); then layout order.
function Showtimes.pickSeat(state: State, params: Params, t: number): string?
	local doors = Showtimes.doorsSeconds(params)
	local cycle = params.cycleSeconds
	local seatsOn: { [number]: number } = {}
	local takenOn: { [number]: number } = {}
	for _, id in state.order do
		local seat = state.seats[id]
		local key = floorKey(seat)
		seatsOn[key] = (seatsOn[key] or 0) + 1
		if seat.holder ~= nil or seat.viewer ~= nil then
			takenOn[key] = (takenOn[key] or 0) + 1
		end
	end
	local best: string? = nil
	local bestRank = math.huge
	local bestTaken, bestSeats = 0, 1
	for _, id in state.order do
		local seat = state.seats[id]
		if seat.holder ~= nil then
			continue
		end
		local phase = Showtimes.phaseAt(params, Showtimes.epochOf(state, params, seat.screen), t)
		local rank: number
		if seat.viewer ~= nil then
			local leavesIn = if phase < doors then doors - phase + params.filmSeconds else cycle - phase
			rank = 4 * cycle + leavesIn
		else
			rank = if phase < doors then doors - phase else cycle + phase
			if seat.trash then
				rank += 2 * cycle
			end
		end
		local key = floorKey(seat)
		local taken, seats = takenOn[key] or 0, seatsOn[key] or 1
		-- taken / seats < bestTaken / bestSeats, without dividing
		if rank < bestRank or (rank == bestRank and taken * bestSeats < bestTaken * seats) then
			best, bestRank, bestTaken, bestSeats = id, rank, taken, seats
		end
	end
	return best
end

-- Why the booth cannot sell a ticket now, or nil when it can.
function Showtimes.soldOut(state: State): SoldOut?
	if #state.order == 0 then
		return "noSeats"
	end
	local trash = false
	for _, id in state.order do
		local seat = state.seats[id]
		if seat.holder == nil then
			return nil
		end
		if seat.trash then
			trash = true
		end
	end
	return if trash then "trash" else "full"
end

-- How many of the seats that see a screen have trash: what its sign asks you
-- to clean. A row with its back to every screen still belongs to one, for
-- its show times, but no sign counts it: a screen you had just placed said
-- "8 SEATS TO CLEAN" for such a row in the next room, before it had a seat of
-- its own (playtest 2026-12-25, round 4 run 2).
function Showtimes.trashCount(state: State, screen: number): number
	local count = 0
	for _, id in state.order do
		local seat = state.seats[id]
		if seat.trash and seat.sees and seat.screen == screen then
			count += 1
		end
	end
	return count
end

-- How many seats have trash in the whole cinema, whatever they see (the
-- Cleaner's card, and whether the Cleaner keeps up: Logic/TurnedAway).
function Showtimes.trashTotal(state: State): number
	local count = 0
	for _, id in state.order do
		if state.seats[id].trash then
			count += 1
		end
	end
	return count
end

-- The seat to clean first (rule 7, for the cleaner): one a guest holds a
-- ticket for, else any.
-- * Seats a guest holds: the nearest first (`distance`: how far the cleaner
--   is from it, a seat on another floor counting as further), so the
--   cleaner works along the rows where guests wait and finishes its floor
--   before it climbs, instead of crossing the cinema for each guest (D-071).
--   Of seats as near, one a guest can be seen standing by (`seen(guest)`:
--   drawn; one hidden by the cap on drawn guests is no reason to hurry),
--   then the oldest trash. Before D-071 the oldest trash came first here
--   too, and a guest standing by a seat before anyone else: in a 4-screen
--   cinema the cleaner walked about 34 studs a seat between rooms and
--   floors and cleaned 24 to 45 seats a minute of the 76.8 its guests left
--   (Studio test of PR 72). A held seat whose trash came before
--   `staleBefore` (two shows ago, Systems/Shows) comes before all of them,
--   the oldest first, so no guest waits for ever, upstairs or not.
-- * Other seats: the oldest trash first (the film that ended first), so the
--   cleaner cleans up after the shows in turn and no seat's trash waits
--   forever, however much newer trash comes up nearer by (the PR #37 Studio
--   test: with four rooms the ground always had some, and the balcony's
--   piled up); of one film's trash the nearest first.
-- Without `distance`, or on a tie, the first in layout order. Nil when no
-- seat has trash.
function Showtimes.nextToClean(
	state: State,
	distance: ((seatId: string) -> number)?,
	seen: ((guest: number) -> boolean)?,
	staleBefore: number?
): string?
	local best: string? = nil
	local bestRank, bestFirst, bestThen, bestLast = math.huge, math.huge, math.huge, math.huge
	for _, id in state.order do
		local seat = state.seats[id]
		if seat.trash then
			-- Trash nobody timed (set by hand, as tests do) counts as the oldest.
			local since = seat.trashedAt or -math.huge
			local far = if distance then distance(id) else 0
			local holder = seat.holder
			-- Its place in line, compared number by number. Nobody holds it
			-- (rank 3): the oldest trash, then the nearest.
			local rank, first, after, last = 3, since, far, 0
			if holder ~= nil and staleBefore ~= nil and since < staleBefore then
				rank = 1 -- held, its trash from before the last two shows
			elseif holder ~= nil then
				local ticket = state.tickets[holder]
				local waiting = ticket ~= nil
					and ticket.status == "Waiting"
					and (seen == nil or seen(ticket.guest))
				rank, first, after, last = 2, far, if waiting then 0 else 1, since
			end
			local better = rank < bestRank
			if rank == bestRank then
				if first ~= bestFirst then
					better = first < bestFirst
				elseif after ~= bestThen then
					better = after < bestThen
				else
					better = last < bestLast
				end
			end
			if better then
				best, bestRank, bestFirst, bestThen, bestLast = id, rank, first, after, last
			end
		end
	end
	return best
end

-- A guest standing by a clean, empty seat they hold a ticket for sits down,
-- unless its film is nearly over (they wait for the next show). Returns
-- that guest, or nil.
local function sitIfReady(state: State, params: Params, seat: Seat, t: number): number?
	local holder = seat.holder
	if holder == nil or seat.trash or seat.viewer ~= nil then
		return nil
	end
	if Showtimes.tooLateToSit(state, params, seat.screen, t) then
		return nil
	end
	local ticket = state.tickets[holder]
	if ticket == nil or ticket.status ~= "Waiting" then
		return nil
	end
	seat.holder = nil
	seat.viewer = holder
	ticket.status = "Seated"
	return holder
end

-- The layout changed: these are its seats now, each with its screen and
-- floor, in layout order, and its screens in placement order. Seats keep
-- their trash, viewer and ticket holder by id (moving a seat keeps its id);
-- a seat that changed screen follows its new screen's clock. A screen keeps
-- its slot; a new one takes the first free slot, maybe in the middle of a
-- film. Guests whose seat is gone get the best seat left (rule 4), and walk
-- to it if they were already on their way or sitting; with none left they
-- go home: returns their ids.
function Showtimes.setLayout(
	state: State,
	params: Params,
	seats: { SeatInfo },
	screens: { number },
	t: number
): { number }
	local slots: { [number]: number } = {}
	local taken: { [number]: boolean } = {}
	for _, screen in screens do
		local slot = state.slots[screen]
		if slot ~= nil then
			slots[screen] = slot
			taken[slot] = true
		end
	end
	local lastShow: { [number]: number } = {}
	for _, screen in screens do
		if slots[screen] == nil then
			local slot = 1
			while taken[slot] do
				slot += 1
			end
			slots[screen] = slot
			taken[slot] = true
		end
		local epoch = Showtimes.epochFor(params, state.openedAt, slots[screen])
		-- A new screen's show starts as it is: no film "ends" when it appears.
		lastShow[screen] = state.lastShow[screen] or Showtimes.showAt(params, epoch, t)
	end

	local kept: { [string]: Seat } = {}
	local order: { string } = {}
	for _, info in seats do
		local seat = state.seats[info.id]
		if seat == nil then
			seat = {
				id = info.id,
				screen = info.screen,
				level = 0,
				sees = true,
				trash = false,
				trashedAt = nil,
				viewer = nil,
				holder = nil,
			}
		end
		local present = seat :: Seat
		present.screen = info.screen
		present.level = info.level or 0
		present.sees = info.sees ~= false
		kept[info.id] = present
		table.insert(order, info.id)
	end

	-- Tickets for seats that are gone, oldest guest first.
	local lost: { Ticket } = {}
	for _, ticket in state.tickets do
		if kept[ticket.seat] == nil then
			table.insert(lost, ticket)
		end
	end
	table.sort(lost, function(a: Ticket, b: Ticket): boolean
		return a.guest < b.guest
	end)

	state.seats = kept
	state.order = order
	state.screens = table.clone(screens)
	state.slots = slots
	state.lastShow = lastShow

	local home: { number } = {}
	for _, ticket in lost do
		local id = Showtimes.pickSeat(state, params, t)
		if id == nil then
			state.tickets[ticket.guest] = nil
			table.insert(home, ticket.guest)
		else
			state.seats[id].holder = ticket.guest
			ticket.seat = id
			if ticket.status ~= "Snack" then
				ticket.status = "Walking"
				ticket.arriveAt = t + params.walkSeconds
			end
		end
	end
	return home
end

-- Sells `guest` a ticket at `t`: the best seat (pickSeat). Returns its id,
-- or nil when sold out. A guest who already has a ticket keeps it.
function Showtimes.book(state: State, params: Params, guest: number, t: number): string?
	local existing = state.tickets[guest]
	if existing then
		return existing.seat
	end
	local id = Showtimes.pickSeat(state, params, t)
	if id == nil then
		return nil
	end
	state.seats[id].holder = guest
	state.tickets[guest] = { guest = guest, seat = id, status = "Snack", arriveAt = math.huge }
	return id
end

-- The guest got their popcorn (or gave up on it) at `t`: they walk to
-- their seat now.
function Showtimes.toSeat(state: State, params: Params, guest: number, t: number)
	local ticket = state.tickets[guest]
	if ticket and ticket.status == "Snack" then
		ticket.status = "Walking"
		ticket.arriveAt = t + params.walkSeconds
	end
end

-- A drawn guest reached their seat at `t`, before `walkSeconds` were up:
-- they are there now, and sit at once if it is clean and empty and its film
-- is not nearly over (else they wait by it). Returns whether they sat. A
-- guest not walking to a seat is left as they are.
function Showtimes.arrive(state: State, params: Params, guest: number, t: number): boolean
	local ticket = state.tickets[guest]
	if ticket == nil or ticket.status ~= "Walking" then
		return false
	end
	ticket.status = "Waiting"
	return sitIfReady(state, params, state.seats[ticket.seat], t) == guest
end

-- Runs the cinema up to `t`: films that ended send their audience home and
-- leave trash on their seats (rule 6), walking guests reach their seats,
-- and every guest by a clean, empty seat sits down (rule 5), unless its
-- film is nearly over.
function Showtimes.advance(state: State, params: Params, t: number): Events
	local events: Events = { left = {}, sat = {}, trashed = 0 }
	local ended: { [number]: boolean } = {}
	local anyEnded = false
	for _, screen in state.screens do
		local show = Showtimes.showAt(params, Showtimes.epochOf(state, params, screen), t)
		if show ~= state.lastShow[screen] then
			state.lastShow[screen] = show
			ended[screen] = true
			anyEnded = true
		end
	end
	if anyEnded then
		for _, id in state.order do
			local seat = state.seats[id]
			local viewer = seat.viewer
			if viewer ~= nil and ended[seat.screen] then
				seat.viewer = nil
				seat.trash = true
				seat.trashedAt = t
				state.tickets[viewer] = nil
				table.insert(events.left, viewer)
				events.trashed += 1
			end
		end
	end
	for _, ticket in state.tickets do
		if ticket.status == "Walking" and t >= ticket.arriveAt then
			ticket.status = "Waiting"
		end
	end
	for _, id in state.order do
		local sat = sitIfReady(state, params, state.seats[id], t)
		if sat then
			table.insert(events.sat, sat)
		end
	end
	return events
end

-- Cleans a seat at `t` (rule 7). Returns whether it had trash and, when
-- its ticket holder was standing by it, that guest, who sits down now (or,
-- in the last seconds of its film, when the next show opens).
function Showtimes.clean(state: State, params: Params, seatId: string, t: number): (boolean, number?)
	local seat = state.seats[seatId]
	if seat == nil or not seat.trash then
		return false, nil
	end
	seat.trash = false
	seat.trashedAt = nil
	return true, sitIfReady(state, params, seat, t)
end

-- A guest's ticket, or nil.
function Showtimes.ticketOf(state: State, guest: number): Ticket?
	return state.tickets[guest]
end

return Showtimes
