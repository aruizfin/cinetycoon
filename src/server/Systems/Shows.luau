--!strict
-- Shows: showtimes and trash in each player's cinema (Decision D-028,
-- PROPOSED; docs/07-SHOWTIMES.md). The rules are Logic/Showtimes (pure,
-- unit tested). This module keeps one state per cinema on the server clock
-- (Workspace:GetServerTimeNow(), which every client shares) and tells the
-- world:
--   * each screen model is tagged "CinemaScreen" and gets the attributes
--     its sign reads (ShowController): ShowEpoch (the server time its first
--     show began), ShowSlot (1 = the screen placed first), SeatsToClean
--     (the seats that see it), and ShowFilm0 / ShowFilm1: the film of each
--     show, picked here a few seconds before its doors open from the films
--     the owner owns (D-083, Logic/FilmLoop, Systems/Films; a film just won
--     premieres);
--   * the owner gets SeatsToClean too: every seat with trash, for the
--     Cleaner's card;
--   * the ticket booth's Counter part gets SoldOut: "" while it can sell,
--     else "trash", "full" or "noSeats"; the owner gets it too, for what
--     their Cashier says (Logic/StaffTalk);
--   * onChanged listeners hear when guests sit or leave, trash appears or
--     goes, or the seats change: GuestNpcs moves guests, Cleaning draws
--     the trash.
-- BoxOffice sells a ticket only when the booth is not sold out (soldOut),
-- books its seat (book) and says when the guest heads for it (toSeat);
-- GuestNpcs says when a drawn guest gets there early (arrived). Cleaning
-- cleans (clean). Goals reads the most guests seated in one screen since
-- the cinema opened (bestCrowd, D-083). Nothing here is saved: after a
-- rejoin every seat is clean and the first show starts with its doors
-- open, on the first film of the loop.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Systems = script.Parent
local Plots = require(Systems:WaitForChild("Plots"))
local Build = require(Systems:WaitForChild("Build"))
local Films = require(Systems:WaitForChild("Films"))

local TICKET_TAG = "TicketCounter"
local SCREEN_TAG = "CinemaScreen"
local TICK_SECONDS = 0.25

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

local FILM_RULES: FilmLoop.Rules = {
	titles = Config.FILM_TITLES,
	stagger = Config.SHOW_STAGGER,
	comeback = Config.FILM_COMEBACK_SECONDS,
}

local Shows = {}

local cinemas: { [Player]: Showtimes.State } = {}
local films: { [Player]: FilmLoop.State } = {} -- each cinema's film picks (D-083)
local crowds: { [Player]: number } = {} -- the most guests seated in one screen since it opened
local changedCallbacks: { (Player) -> () } = {}
local NO_SEATS: { string } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function changed(owner: Player)
	for _, callback in changedCallbacks do
		task.spawn(callback, owner)
	end
end

local function filmsOf(owner: Player): FilmLoop.State
	local found = films[owner]
	if found then
		return found
	end
	local made = FilmLoop.new()
	films[owner] = made
	return made
end

-- Puts a show's film on the screen (D-083): picked now if it isn't yet.
local function showFilm(
	owner: Player,
	model: Model,
	screen: number,
	slot: number,
	show: number,
	epoch: number
)
	local loop = filmsOf(owner)
	local pick = FilmLoop.picked(loop, screen, show)
	if pick == nil then
		local startsAt = epoch + show * PARAMS.cycleSeconds
		pick = FilmLoop.pick(loop, FILM_RULES, Films.owned(owner), screen, slot, show, startsAt, now())
	end
	local name, value = FilmLoop.attributeFor(show), FilmLoop.encode(pick :: FilmLoop.Pick)
	if model:GetAttribute(name) ~= value then
		model:SetAttribute(name, value)
	end
end

-- Each screen's films (D-083): the show on now, and the next one from
-- FILM_PICK_LEAD_SECONDS before its doors open, so a sign never waits for
-- its title. A pick never changes once made.
local function publishFilms(owner: Player, state: Showtimes.State)
	local t = now()
	for _, screen in Build.screens(owner) do
		local model = Build.itemModel(owner, screen.id)
		if model then
			local slot = state.slots[screen.id] or 1
			local epoch = Showtimes.epochOf(state, PARAMS, screen.id)
			local show = Showtimes.showAt(PARAMS, epoch, t)
			showFilm(owner, model, screen.id, slot, show, epoch)
			local nextStart = epoch + (show + 1) * PARAMS.cycleSeconds
			if nextStart - t <= Config.FILM_PICK_LEAD_SECONDS then
				showFilm(owner, model, screen.id, slot, show + 1, epoch)
			end
			FilmLoop.prune(filmsOf(owner), screen.id, show)
		end
	end
end

-- Keeps the most guests seated in one screen at once (D-083).
local function noteCrowd(owner: Player, state: Showtimes.State)
	local crowd = Showtimes.crowd(state)
	if crowd > (crowds[owner] or 0) then
		crowds[owner] = crowd
	end
end

-- Sets what the signs show: each screen's clock, film and trash, and the
-- booth's SOLD OUT. Every change goes through here (guests sat, left, were
-- seated by a clean, a seat booked), so the best crowd is kept here too.
local function publish(owner: Player, state: Showtimes.State)
	noteCrowd(owner, state)
	for _, screen in Build.screens(owner) do
		local model = Build.itemModel(owner, screen.id)
		if model then
			model:SetAttribute("ShowEpoch", Showtimes.epochOf(state, PARAMS, screen.id))
			model:SetAttribute("ShowSlot", state.slots[screen.id] or 1)
			model:SetAttribute("SeatsToClean", Showtimes.trashCount(state, screen.id))
			if not CollectionService:HasTag(model, SCREEN_TAG) then
				CollectionService:AddTag(model, SCREEN_TAG)
			end
		end
	end
	owner:SetAttribute("SeatsToClean", Showtimes.trashTotal(state))
	publishFilms(owner, state)
	local soldOut: string = Showtimes.soldOut(state) or ""
	owner:SetAttribute("SoldOut", soldOut)
	for _, counter in CollectionService:GetTagged(TICKET_TAG) do
		if Plots.ownerOf(counter) == owner and counter:GetAttribute("SoldOut") ~= soldOut then
			counter:SetAttribute("SoldOut", soldOut)
		end
	end
end

-- The owner built, moved or sold something (or the cinema just loaded):
-- give each seat its screen again and update the state. The cinema opens
-- with its first screen, so a new player's first show starts as they join.
local function relayout(owner: Player)
	local screens = Build.screens(owner)
	local existing = cinemas[owner]
	if existing == nil and #screens == 0 then
		return -- still loading
	end
	local state = existing or Showtimes.new(now())
	cinemas[owner] = state

	local seatSpots: { Showtimes.SeatSpot } = {}
	for _, seat in Build.seatPlaces(owner) do
		local position, look = seat.cframe.Position, seat.cframe.LookVector
		table.insert(
			seatSpots,
			{ id = seat.id, x = position.X, z = position.Z, dx = look.X, dz = look.Z, level = seat.level }
		)
	end
	local screenSpots: { Showtimes.ScreenSpot } = {}
	local screenIds: { number } = {}
	for _, screen in screens do
		local position, look = screen.cframe.Position, screen.cframe.LookVector
		table.insert(screenSpots, {
			id = screen.id,
			x = position.X,
			z = position.Z,
			dx = look.X,
			dz = look.Z,
			room = screen.audience,
			level = screen.level,
		})
		table.insert(screenIds, screen.id)
	end
	local assigned, sees = Showtimes.assignScreens(seatSpots, screenSpots)
	local seats: { Showtimes.SeatInfo } = {}
	for _, spot in seatSpots do
		local screen = assigned[spot.id]
		if screen then
			table.insert(seats, { id = spot.id, screen = screen, level = spot.level, sees = sees[spot.id] })
		end
	end
	-- Guests whose seat went with nothing left to give them lose their
	-- ticket here; GuestNpcs walks them out on the change below.
	Showtimes.setLayout(state, PARAMS, seats, screenIds, now())
	-- A screen sold takes its films' loop with it.
	local loop = filmsOf(owner)
	for id in loop.screens do
		if not table.find(screenIds, id) then
			FilmLoop.forget(loop, id)
		end
	end
	publish(owner, state)
	changed(owner)
end

local function advanceAll()
	local t = now()
	for owner, state in cinemas do
		local events = Showtimes.advance(state, PARAMS, t)
		if #events.left > 0 or #events.sat > 0 or events.trashed > 0 then
			publish(owner, state)
			changed(owner)
		else
			publishFilms(owner, state)
		end
	end
end

-- PUBLIC API ---------------------------------------------------------------

-- The rules' numbers, from Config (READ ONLY).
Shows.PARAMS = PARAMS

-- Why the booth cannot sell a ticket ("trash", "full" or "noSeats"), or
-- nil when it can (rule 4: a seat nobody holds a ticket for).
function Shows.soldOut(owner: Player): Showtimes.SoldOut?
	local state = cinemas[owner]
	if state == nil then
		return "noSeats"
	end
	return Showtimes.soldOut(state)
end

-- Sells the guest their seat. Returns its id, or nil when sold out.
function Shows.book(owner: Player, guestId: number): string?
	local state = cinemas[owner]
	if state == nil then
		return nil
	end
	local seat = Showtimes.book(state, PARAMS, guestId, now())
	if seat then
		publish(owner, state) -- maybe SOLD OUT now
	end
	return seat
end

-- The guest got their snacks, gave up on them, or ordered none (D-032):
-- they head for their seat now. (BoxOffice's own change makes GuestNpcs
-- walk them there.)
function Shows.toSeat(owner: Player, guestId: number)
	local state = cinemas[owner]
	if state then
		Showtimes.toSeat(state, PARAMS, guestId, now())
	end
end

-- A drawn guest reached their seat before WALK_TO_SEAT_SECONDS were up
-- (GuestNpcs): they sit at once if it is clean and empty, so nobody stands
-- by a free seat (but in a film's last LATE_SEATING_SECONDS they wait for
-- the next show). Returns whether they sat.
function Shows.arrived(owner: Player, guestId: number): boolean
	local state = cinemas[owner]
	if state == nil or not Showtimes.arrive(state, PARAMS, guestId, now()) then
		return false
	end
	publish(owner, state) -- the seat has no ticket holder now: maybe not SOLD OUT any more
	changed(owner)
	return true
end

-- A guest's seat and where they are with it ("Snack", "Walking", "Waiting"
-- or "Seated"), or nil when they have no ticket (any more).
function Shows.ticket(owner: Player, guestId: number): (string?, Showtimes.Status?)
	local state = cinemas[owner]
	local ticket = if state then Showtimes.ticketOf(state, guestId) else nil
	if ticket == nil then
		return nil, nil
	end
	return ticket.seat, ticket.status
end

-- Who is sitting on each seat now: seat id -> guest id (a new table each
-- time). GuestNpcs shows every one of them, as their own person or, with
-- none drawn, as a seated figure (D-055).
function Shows.sitting(owner: Player): { [string]: number }
	local state = cinemas[owner]
	local sitting: { [string]: number } = {}
	if state then
		for id, seat in state.seats do
			local viewer = seat.viewer
			if viewer ~= nil then
				sitting[id] = viewer
			end
		end
	end
	return sitting
end

-- The most guests seated in one screen at once since the cinema opened
-- this session ("Get 20 guests into one show", D-083): the best show, so
-- the goal's bar only goes up.
function Shows.bestCrowd(owner: Player): number
	return crowds[owner] or 0
end

-- The ids of the seats with trash, in layout order (Cleaning draws them).
function Shows.trashSeats(owner: Player): { string }
	local state = cinemas[owner]
	if state == nil then
		return NO_SEATS
	end
	local ids: { string } = {}
	for _, id in state.order do
		if state.seats[id].trash then
			table.insert(ids, id)
		end
	end
	return ids
end

-- How many seats have trash, and of how many (BoxOffice: whether the
-- Cleaner keeps up).
function Shows.toClean(owner: Player): (number, number)
	local state = cinemas[owner]
	if state == nil then
		return 0, 0
	end
	return Showtimes.trashTotal(state), #state.order
end

-- Whether a seat has trash (the cleaner checks its next seat still does).
function Shows.hasTrash(owner: Player, seatId: string): boolean
	local state = cinemas[owner]
	local seat = if state then state.seats[seatId] else nil
	return seat ~= nil and seat.trash
end

-- Cleans a seat (rule 7). True when it had trash; a guest standing by it
-- sits down (in a film's last seconds: when the next show opens).
function Shows.clean(owner: Player, seatId: string): boolean
	local state = cinemas[owner]
	if state == nil then
		return false
	end
	local cleaned = Showtimes.clean(state, PARAMS, seatId, now())
	if cleaned then
		publish(owner, state)
		changed(owner)
	end
	return cleaned
end

-- The seat to clean first (the cleaner, with staff): a seat a guest holds,
-- the nearest by `distance` first, else the oldest trash; a held seat whose
-- trash is two shows old before all (Showtimes.nextToClean, D-071: one show
-- was too soon, a cleaner that fell behind then went back to crossing the
-- cinema for each guest). Nil when every seat is clean.
function Shows.nextToClean(
	owner: Player,
	distance: ((seatId: string) -> number)?,
	seen: ((guest: number) -> boolean)?
): string?
	local state = cinemas[owner]
	if state == nil then
		return nil
	end
	return Showtimes.nextToClean(state, distance, seen, now() - 2 * PARAMS.cycleSeconds)
end

-- For the /skip dev command: moves the owner's show clock `seconds` ahead
-- (every screen at once), or with no number to the next film's end.
function Shows.skipForTesting(owner: Player, seconds: number?)
	local state = cinemas[owner]
	if state == nil then
		return
	end
	local skip = seconds
	if skip == nil then
		local t = now()
		local soonest = PARAMS.cycleSeconds
		for _, screen in state.screens do
			local phase = Showtimes.phaseAt(PARAMS, Showtimes.epochOf(state, PARAMS, screen), t)
			soonest = math.min(soonest, PARAMS.cycleSeconds - phase)
		end
		skip = soonest + 0.05
	end
	state.openedAt -= math.clamp(skip :: number, 0, 10 * PARAMS.cycleSeconds)
	publish(owner, state)
	advanceAll()
end

-- Runs `callback(owner)` after guests sit or leave, trash appears or goes,
-- or the seats change.
function Shows.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function Shows.init() end

local function forget(owner: Player)
	cinemas[owner] = nil
	films[owner] = nil
	crowds[owner] = nil
end

function Shows.start()
	Build.onChanged(relayout)
	Plots.onReleased(forget)
	Players.PlayerRemoving:Connect(forget)
	-- A film just won premieres on the owner's next show (D-083).
	Films.onUnlocked(function(owner, title)
		if cinemas[owner] then
			FilmLoop.premiere(filmsOf(owner), title)
		end
	end)
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < TICK_SECONDS then
			return
		end
		accumulated = 0
		advanceAll()
	end)
end

return Shows
