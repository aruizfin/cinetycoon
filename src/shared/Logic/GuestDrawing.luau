--!strict
-- Pure rules for which guests a cinema draws, and where the drawn ones stand
-- in a line (docs/20-GUEST-ARRIVALS.md, "Busy cinemas"). The server's
-- GuestNpcs asks; the economy (GuestQueue, BoxOffice) never does, so what you
-- see can't change who buys what. No Roblox APIs: runs in CI tests.
--
-- A plot draws at most `cap` guests (Config.MAX_GUEST_NPCS_PER_PLOT, for
-- phones). A busy cinema holds more than that, so some guests are never
-- drawn. The rules:
--   1. Every guest you see walked in from the street. A guest is drawn as
--      they arrive, where a way in starts. At the limit, someone fades out
--      to make room (whoFades): the guest who set off home first; with
--      nobody on the way home, while more guests are at their seats than
--      stand in the lines, the one who has waited longest by their seat,
--      then the one who sat down first, once they have sat
--      SEAT_MIN_SECONDS. Nobody fades on the way to their seat. The lines
--      come before the rooms: they are where a busy cinema shows it; but a
--      guest who sits down keeps their seat a while.
--   2. A guest still not drawn when their walk in is over (by now they are
--      in the line) stays unseen for that whole visit: nobody fades in at
--      the door or inside the cinema.
--   3. A star (a tier that announces, like the Legendary) is always drawn as
--      it arrives, up to STAR_EXTRA past the limit, so it never goes unseen.
--   4. A guest added already in (dev commands: no walk in) is drawn at the
--      door when there is room, as before.
--   5. The drawn guests in a line stand closed up from its front, so an
--      unseen guest leaves no gap.
--   6. When an unseen guest buys, the first person you see in that line who
--      looks the same walks off as the buyer, so the line you see moves with
--      every sale (standIn).
--   7. A guest who comes to a full line and walks away again (GuestQueue
--      turnedAway: not in the economy) is drawn walking up to the door and
--      back only while the plot has PASSERBY_ROOM places to spare, one at a
--      time, and never makes anyone fade out (drawPasserby).

local GuestDrawing = {}

-- How many stars may be drawn past the limit at once. Stars are rare (one
-- guest in hundreds), so this only matters when a dev command adds many.
GuestDrawing.STAR_EXTRA = 2

-- Places a guest who walks away from a full line leaves free for guests who
-- come in, and how many such walkers show at once.
GuestDrawing.PASSERBY_ROOM = 3
GuestDrawing.PASSERBY_MAX = 1

-- Seconds a guest keeps their seat after sitting down before they may fade
-- to make room. Counted from sitting down: PR #44 counted from setting off
-- for the seat, and at a top Cashier's pace the walk there and the wait by
-- it took about 18 s of the 20, so guests faded about 7 s after sitting
-- down, some as they sat (its Studio re-check). At a level-3 Cashier's pace
-- guests had sat about 24 s by the time they faded, so it holds few back.
GuestDrawing.SEAT_MIN_SECONDS = 20

-- Seconds a guest stands by their seat before they may fade: not the moment
-- they get there, when the seat may be theirs at once. Guests who bought a
-- ticket while the film before theirs is on wait there until it ends, and
-- they go before anyone sitting: a guest fading in the aisle is easier on
-- the eye than one fading from a seat in the middle of a film.
GuestDrawing.WAIT_MIN_SECONDS = 2

export type Arrival = "street" | "door"

export type Candidate = {
	arrival: Arrival, -- "street": walks in from the street; "door": added already in (no walk in)
	walkedIn: boolean, -- their walk-in time is over (GuestQueue.isReady)
	star: boolean, -- their tier announces (Config.RarityTiers)
}

export type Verdict = {
	draw: boolean, -- draw them now
	makeRoom: boolean, -- the plot is at its limit: fade out the guest who set off home first
}

-- What to do with a guest who has no person drawn yet, with `drawn` people
-- drawn (or loading) on the plot and room for `cap`.
function GuestDrawing.decide(candidate: Candidate, drawn: number, cap: number): Verdict
	local full = drawn >= cap
	if candidate.star then
		-- Drawn even after their walk in (a late one walks the whole way).
		return { draw = drawn < cap + GuestDrawing.STAR_EXTRA, makeRoom = full }
	end
	if candidate.arrival == "door" then
		return { draw = not full, makeRoom = false }
	end
	if candidate.walkedIn then
		return { draw = false, makeRoom = false } -- missed their walk in: unseen this visit
	end
	return { draw = not full, makeRoom = full }
end

export type Role = "line" | "seat" | "wait" | "sit" | "out" | "other"

export type Drawn = {
	id: number,
	-- "line": in the ticket or snack line (past the door); "seat": walking to
	-- their seat; "wait": standing by their seat, waiting to sit; "sit":
	-- sitting on it; "out": walking home down the street; "other": anyone
	-- else (still walking in, on the way to the exit, a passer-by)
	role: Role,
	-- when they took that role (os.clock): set off home, got to their seat
	-- ("wait") or sat down ("sit"); unused for the others
	since: number,
	star: boolean, -- their tier announces: never faded to make room
}

-- At the limit, who fades out so a guest coming in can be drawn (rule 1):
-- the guest who set off home first. With nobody on the way home, while more
-- guests are at their seats (walking there, waiting by them or sitting) than
-- stand in the lines: the one who has waited longest by their seat, once
-- they have waited WAIT_MIN_SECONDS; else the one who sat down first, once
-- they have sat SEAT_MIN_SECONDS by `now` (the clock `since` is on). Never a
-- star, and never a guest still walking to their seat. Nil: nobody, and the
-- guest coming in stays unseen. Without the seat steps a busy cinema kept
-- its rooms full and its lines nearly empty (PR #44 Studio test: 1.3 people
-- shown of 10 in a full ticket line).
function GuestDrawing.whoFades(drawn: { Drawn }, now: number): number?
	local homeward: Drawn? = nil
	local waiting: Drawn? = nil
	local sitting: Drawn? = nil
	local atSeats, inLines = 0, 0
	for _, guest in drawn do
		local role = guest.role
		if role == "out" then
			if homeward == nil or guest.since < homeward.since then
				homeward = guest
			end
		elseif role == "seat" or role == "wait" or role == "sit" then
			atSeats += 1
			if guest.star then
				continue -- counts at the seats, never fades from them
			end
			if role == "wait" then
				local ready = now - guest.since >= GuestDrawing.WAIT_MIN_SECONDS
				if ready and (waiting == nil or guest.since < waiting.since) then
					waiting = guest
				end
			elseif role == "sit" and (sitting == nil or guest.since < sitting.since) then
				sitting = guest
			end
		elseif role == "line" then
			inLines += 1
		end
	end
	if homeward then
		return homeward.id
	end
	if atSeats <= inLines then
		return nil -- the lines hold as many: the rooms keep theirs
	end
	if waiting then
		return waiting.id
	end
	if sitting and now - sitting.since >= GuestDrawing.SEAT_MIN_SECONDS then
		return sitting.id -- the first to sit down is the one who has sat longest
	end
	return nil
end

-- Whether a guest who found the line full is drawn walking up to the door
-- and away again (rule 7). `drawn`: the plot's drawn guests, those loading
-- included; `passersby`: how many of them are such walkers.
function GuestDrawing.drawPasserby(drawn: number, passersby: number, cap: number): boolean
	return passersby < GuestDrawing.PASSERBY_MAX and drawn + GuestDrawing.PASSERBY_ROOM < cap
end

export type Stand = {
	id: number,
	standing: boolean, -- drawn and standing in the line (not unseen, not still walking in)
	look: string, -- what shows of them: their tier, and in the snack line their order too
}

-- When a guest you can't see buys at a counter, the person you see who takes
-- their place: the first one standing in that line who looks the same
-- (`look`). They walk off as the buyer and the unseen guest stays in the line
-- as them, so the line you see moves with every sale, like a real one. Nil:
-- nobody there looks the same, and the line you see waits for that sale.
function GuestDrawing.standIn(line: { Stand }, look: string): number?
	for _, guest in line do
		if guest.standing and guest.look == look then
			return guest.id
		end
	end
	return nil
end

export type InLine = {
	standing: boolean, -- drawn and in the line (not unseen, not still walking in)
	front: number, -- extra room they need in front of them, in studs (a creature's beak; 0 for a person)
	back: number, -- extra room they need behind them, in studs
}

-- Where each guest in a line stands, front first, as a spot number: 1 is at
-- the counter, 2.5 halfway between the 2nd and 3rd spots. Only standing
-- guests get one, closed up from the front, so the unseen and those still
-- walking in leave no gap; a guest needing extra room moves the ones behind
-- back by it (`spacing` is the studs between two spots).
function GuestDrawing.linePlaces(line: { InLine }, spacing: number): { [number]: number }
	assert(spacing > 0, "spacing must be > 0")
	local spots: { [number]: number } = {}
	local count = 0
	local shift = 0
	for index, guest in line do
		if not guest.standing then
			continue
		end
		count += 1
		shift += guest.front
		spots[index] = count + shift / spacing
		shift += guest.back
	end
	return spots
end

return GuestDrawing
