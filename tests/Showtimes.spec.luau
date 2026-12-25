--!strict
local TestKit = require("./TestKit")
local Showtimes = require("../src/shared/Logic/Showtimes")

type State = Showtimes.State

-- The game's numbers (Config): 75 s shows with a 40 s film, staggered by slot.
local PARAMS: Showtimes.Params = {
	cycleSeconds = 75,
	filmSeconds = 40,
	stagger = { 0, 0.5, 0.25, 0.75 },
	walkSeconds = 5,
	lateSeconds = 10,
}

-- A cinema opened at t = 0 with `count` seats ("1:1", "1:2"...) on screen 10.
local function cinema(count: number): State
	local state = Showtimes.new(0)
	local seats: { Showtimes.SeatInfo } = {}
	for index = 1, count do
		table.insert(seats, { id = `1:{index}`, screen = 10 })
	end
	Showtimes.setLayout(state, PARAMS, seats, { 10 }, 0)
	return state
end

-- Sells `guest` a ticket at `t` and walks them to the seat at once.
local function seatGuest(state: State, guest: number, t: number): string
	local id = Showtimes.book(state, PARAMS, guest, t)
	assert(id, "sold out")
	Showtimes.toSeat(state, PARAMS, guest, t)
	return id
end

local function statusOf(state: State, guest: number): string?
	local ticket = Showtimes.ticketOf(state, guest)
	return if ticket then ticket.status else nil
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the clock", function()
		it("opens the doors for 35 s, then shows a 40 s film", function()
			expect(Showtimes.doorsSeconds(PARAMS)).toBe(35)
			local filmOn, left = Showtimes.signAt(PARAMS, 0, 0)
			expect(filmOn).toBe(false)
			expect(left).toBe(35)
			filmOn, left = Showtimes.signAt(PARAMS, 0, 34)
			expect(filmOn).toBe(false)
			expect(left).toBe(1)
			filmOn, left = Showtimes.signAt(PARAMS, 0, 35)
			expect(filmOn).toBe(true)
			expect(left).toBe(40)
			filmOn, left = Showtimes.signAt(PARAMS, 0, 74)
			expect(filmOn).toBe(true)
			expect(left).toBe(1)
		end)

		it("counts shows from the screen's epoch, the one before it before then", function()
			expect(Showtimes.showAt(PARAMS, 100, 100)).toBe(0)
			expect(Showtimes.showAt(PARAMS, 100, 174.9)).toBe(0)
			expect(Showtimes.showAt(PARAMS, 100, 175)).toBe(1)
			expect(Showtimes.showAt(PARAMS, 100, 99)).toBe(-1)
			expect(Showtimes.phaseAt(PARAMS, 100, 99)).toBe(74)
		end)

		it("spreads the screens over a show by slot: 0, half, a quarter, three quarters", function()
			expect(Showtimes.epochFor(PARAMS, 1000, 1)).toBe(1000)
			expect(Showtimes.epochFor(PARAMS, 1000, 2)).toBe(1037.5)
			expect(Showtimes.epochFor(PARAMS, 1000, 3)).toBe(1018.75)
			expect(Showtimes.epochFor(PARAMS, 1000, 4)).toBe(1056.25)
			expect(Showtimes.epochFor(PARAMS, 1000, 5)).toBe(1000) -- past the list it starts again
			-- When the cinema opens, the 1st screen's doors open and the 2nd is mid-film.
			local filmOn = Showtimes.signAt(PARAMS, Showtimes.epochFor(PARAMS, 1000, 2), 1000)
			expect(filmOn).toBe(true)
		end)

		it("plays the next film title every show", function()
			local titles = { "A", "B", "C" }
			expect(Showtimes.filmTitle(PARAMS, titles, 0, 1)).toBe("A")
			expect(Showtimes.filmTitle(PARAMS, titles, 1, 1)).toBe("B")
			expect(Showtimes.filmTitle(PARAMS, titles, 3, 1)).toBe("A")
			expect(Showtimes.filmTitle(PARAMS, titles, -1, 1)).toBe("C")
			expect(Showtimes.filmTitle(PARAMS, {}, 4, 1)).toBe("")
			expect(Showtimes.filmTitle(PARAMS, { "A" }, 5, 2)).toBe("A")
		end)

		-- The soonest a film starts on one of these screens after it started
		-- on another, in seconds: every screen's shows from the cinema's
		-- opening, a whole loop of the list each way.
		local function soonestRepeat(titles: { string }, slots: { number }): number
			local starts: { [string]: { { slot: number, at: number } } } = {}
			for _, slot in slots do
				local epoch = Showtimes.epochFor(PARAMS, 0, slot)
				for show = -#titles, 2 * #titles do
					local title = Showtimes.filmTitle(PARAMS, titles, show, slot)
					local list = starts[title] or {}
					starts[title] = list
					table.insert(list, { slot = slot, at = epoch + show * PARAMS.cycleSeconds })
				end
			end
			local soonest = math.huge
			for _, list in starts do
				for _, a in list do
					for _, b in list do
						if a.slot ~= b.slot then
							soonest = math.min(soonest, math.abs(a.at - b.at))
						end
					end
				end
			end
			return soonest
		end

		it(
			"spreads the screens over the film list, so a film comes back on another screen minutes later",
			function()
				local titles = {}
				for index = 1, 14 do
					table.insert(titles, `Film {index}`)
				end
				-- The 1st screen plays the list from the top, as it always did.
				expect(Showtimes.filmTitle(PARAMS, titles, 0, 1)).toBe("Film 1")
				-- The 2nd starts 7 titles on (half a show later): 8 minutes
				-- between the two screens playing a film (was 37.5 s).
				expect(Showtimes.filmOffset(PARAMS, 14, 2)).toBe(7)
				expect(Showtimes.filmTitle(PARAMS, titles, 0, 2)).toBe("Film 8")
				expect(soonestRepeat(titles, { 1, 2 })).toBe(487.5)
				-- 3 and 4 screens: at least 3.25 shows (4 minutes), the most
				-- their quarter-show stagger allows.
				expect(soonestRepeat(titles, { 1, 2, 3 })).toBe(243.75)
				expect(soonestRepeat(titles, { 1, 2, 3, 4 })).toBe(243.75)
				-- Old and new films take turns (D-073): the 1st and 2nd screens'
				-- shows play one of each.
				for show = 0, 13 do
					local first = Showtimes.filmOffset(PARAMS, 14, 1) + show
					local second = Showtimes.filmOffset(PARAMS, 14, 2) + show
					expect((first - second) % 2).toBe(1)
				end
				-- Any list length: two screens never show a film within a show of
				-- each other once there are 3 films or more.
				for count = 3, 30 do
					local list = {}
					for index = 1, count do
						table.insert(list, `F{index}`)
					end
					expect(soonestRepeat(list, { 1, 2 }) >= PARAMS.cycleSeconds).toBe(true)
				end
			end
		)
	end)

	describe("assignScreens (rule 3)", function()
		local function row(prefix: string, z: number, dz: number, count: number): { Showtimes.SeatSpot }
			local seats: { Showtimes.SeatSpot } = {}
			for index = 1, count do
				table.insert(seats, { id = `{prefix}{index}`, x = index * 2, z = z, dx = 0, dz = dz })
			end
			return seats
		end

		it("gives each seat the screen it faces", function()
			-- Screen 1 at z = 30 shows its picture toward -z; screen 2 at z = 0 toward +z.
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 4, z = 30, dx = 0, dz = -1, room = 24 },
				{ id = 2, x = 4, z = 0, dx = 0, dz = 1, room = 24 },
			}
			local seats = row("a", 20, 1, 3) -- face +z: screen 1
			for _, seat in row("b", 10, -1, 3) do -- face -z: screen 2
				table.insert(seats, seat)
			end
			local assigned = Showtimes.assignScreens(seats, screens)
			expect(assigned).toEqual({ a1 = 1, a2 = 1, a3 = 1, b1 = 2, b2 = 2, b3 = 2 })
		end)

		it("needs the seat on the picture side, not behind the screen", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 10, dx = 0, dz = 1, room = 24 }, -- picture toward +z, seat behind it
				{ id = 2, x = 0, z = 40, dx = 0, dz = -1, room = 24 }, -- far, but facing the seat
			}
			local assigned = Showtimes.assignScreens(row("s", 0, 1, 1), screens)
			expect(assigned.s1).toBe(2)
		end)

		it("fills a screen with the seats nearest it, and the rest go to the nearest with room", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 100, dx = 0, dz = -1, room = 2 },
				{ id = 2, x = 0, z = -100, dx = 0, dz = 1, room = 24 }, -- behind the seats
			}
			local seats: { Showtimes.SeatSpot } = {
				{ id = "far", x = 0, z = 10, dx = 0, dz = 1 },
				{ id = "near", x = 0, z = 90, dx = 0, dz = 1 },
				{ id = "middle", x = 0, z = 50, dx = 0, dz = 1 },
			}
			local assigned = Showtimes.assignScreens(seats, screens)
			expect(assigned).toEqual({ near = 1, middle = 1, far = 2 })
		end)

		it("says which seats see the screen they got (round 4 run 2)", function()
			-- An old row with its back to screen 1 stands by the new screen 2,
			-- behind it: the nearest with room, but it sees neither.
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 40, dx = 0, dz = -1, room = 1 },
				{ id = 2, x = 30, z = 20, dx = 1, dz = 0, room = 24 },
			}
			local seats: { Showtimes.SeatSpot } = {
				{ id = "front", x = 0, z = 20, dx = 0, dz = 1 },
				{ id = "backwards", x = 10, z = 20, dx = 0, dz = -1 },
				{ id = "balcony", x = 50, z = 20, dx = -1, dz = 0, level = 1 },
			}
			local assigned, sees = Showtimes.assignScreens(seats, screens)
			expect(assigned).toEqual({ front = 1, backwards = 2, balcony = 2 })
			expect(sees).toEqual({ front = true, backwards = false, balcony = true })
		end)

		it("leaves out seats past every screen's room", function()
			local screens: { Showtimes.ScreenSpot } = { { id = 1, x = 0, z = 30, dx = 0, dz = -1, room = 2 } }
			local assigned = Showtimes.assignScreens(row("s", 20, 1, 3), screens)
			local count = 0
			for _ in assigned do
				count += 1
			end
			expect(count).toBe(2)
		end)

		it("hides a screen on a floor above: the seat watches the one on its own floor (D-037)", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 60, dx = 0, dz = -1, room = 24 }, -- the ground's screen, far
				{ id = 2, x = 0, z = 30, dx = 0, dz = -1, room = 24, level = 1 }, -- Floor 2's, right over the seats
				{ id = 3, x = 0, z = 50, dx = 0, dz = -1, room = 24, level = -1 }, -- the basement's
			}
			local seats: { Showtimes.SeatSpot } = {
				{ id = "ground", x = 0, z = 20, dx = 0, dz = 1 },
				{ id = "up", x = 0, z = 20, dx = 0, dz = 1, level = 1 },
				{ id = "down", x = 0, z = 20, dx = 0, dz = 1, level = -1 },
			}
			local assigned = Showtimes.assignScreens(seats, screens)
			expect(assigned).toEqual({ ground = 1, up = 2, down = 3 })
		end)

		it("gives a balcony seat the screen below it, unless its own floor has one in front", function()
			local below: Showtimes.ScreenSpot = { id = 1, x = 0, z = 20, dx = 0, dz = -1, room = 24 }
			local behind: Showtimes.ScreenSpot =
				{ id = 2, x = 0, z = 5, dx = 0, dz = 1, room = 24, level = 1 }
			local balcony: { Showtimes.SeatSpot } = { { id = "b", x = 0, z = 10, dx = 0, dz = 1, level = 1 } }
			-- Down over the edge beats a nearer screen on its floor that it has its back to.
			expect(Showtimes.assignScreens(balcony, { below, behind }).b).toBe(1)
			local ahead: Showtimes.ScreenSpot =
				{ id = 3, x = 0, z = 50, dx = 0, dz = -1, room = 24, level = 1 }
			expect(Showtimes.assignScreens(balcony, { below, ahead }).b).toBe(3)
		end)

		it("never shows a ground seat the basement's screen: the ground covers it", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 40, dx = 0, dz = -1, room = 24, level = -1 }, -- in front of both rows, down there
				{ id = 2, x = 0, z = -10, dx = 0, dz = 1, room = 24 }, -- the ground's, behind the ground row but nearer
			}
			local seats: { Showtimes.SeatSpot } = {
				{ id = "ground", x = 0, z = 0, dx = 0, dz = 1 },
				{ id = "down", x = 0, z = 20, dx = 0, dz = 1, level = -1 },
			}
			-- The ground seat sees neither screen, so it gets the nearest with
			-- room, as on one floor; not the basement's, as a balcony would.
			expect(Showtimes.assignScreens(seats, screens)).toEqual({ ground = 2, down = 1 })
		end)

		it("gives a seat that sees no screen one on its own floor before a nearer one off it", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = -40, dx = 0, dz = 1, room = 24 }, -- the ground's, far behind the seat
				{ id = 2, x = 0, z = -5, dx = 0, dz = 1, room = 24, level = -1 }, -- the basement's, right under it
				{ id = 3, x = 0, z = -5, dx = 0, dz = 1, room = 24, level = 1 }, -- Floor 2's, right over it
			}
			local seats: { Showtimes.SeatSpot } = { { id = "s", x = 0, z = 0, dx = 0, dz = 1 } }
			expect(Showtimes.assignScreens(seats, screens).s).toBe(1)
			-- With the ground's full, the nearest off its floor.
			screens[1].room = 0
			expect(Showtimes.assignScreens(seats, screens).s).toBe(2)
		end)

		it("still gives a seat that sees no screen the nearest one with room", function()
			local screens: { Showtimes.ScreenSpot } = {
				{ id = 1, x = 0, z = 30, dx = 0, dz = -1, room = 24, level = 1 },
			}
			expect(Showtimes.assignScreens(row("s", 20, 1, 1), screens).s1).toBe(1)
		end)
	end)

	describe("tickets (rule 4)", function()
		it("sells clean empty seats in layout order, then SOLD OUT when every seat has a holder", function()
			local state = cinema(2)
			expect(Showtimes.soldOut(state)).toBeNil()
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("1:2")
			expect(Showtimes.book(state, PARAMS, 3, 0)).toBeNil()
			expect(Showtimes.soldOut(state)).toBe("full")
			expect(statusOf(state, 1)).toBe("Snack")
			expect(statusOf(state, 3)).toBeNil()
		end)

		it("a guest who already has a ticket keeps it", function()
			local state = cinema(2)
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("1:2")
		end)

		it("says there is nothing to sell without seats", function()
			local state = cinema(0)
			expect(Showtimes.soldOut(state)).toBe("noSeats")
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBeNil()
		end)

		it("sells a clean seat before a seat with trash, before a taken seat", function()
			local state = cinema(3)
			-- Seat 1: a guest watching. Seat 2: trash. Seat 3: clean.
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(statusOf(state, 1)).toBe("Seated")
			state.seats["1:2"].trash = true
			expect(Showtimes.book(state, PARAMS, 2, 6)).toBe("1:3")
			expect(Showtimes.book(state, PARAMS, 3, 6)).toBe("1:2")
			expect(Showtimes.book(state, PARAMS, 4, 6)).toBe("1:1") -- for the next show
			expect(Showtimes.soldOut(state)).toBe("trash")
		end)

		it("picks the screen whose film starts soonest, films already on last", function()
			local state = Showtimes.new(0)
			-- Screen 10 in slot 1 (doors open at 0), screen 20 in slot 2 (its doors open at 37.5).
			Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "a", screen = 10 }, { id = "b", screen = 20 } },
				{ 10, 20 },
				0
			)
			-- At t = 40 screen 10's film is on (since 35); screen 20's doors are open.
			expect(Showtimes.book(state, PARAMS, 1, 40)).toBe("b")
			-- At t = 20 screen 10's film starts in 15 s; screen 20's film is on.
			local other = Showtimes.new(0)
			Showtimes.setLayout(
				other,
				PARAMS,
				{ { id = "a", screen = 10 }, { id = "b", screen = 20 } },
				{ 10, 20 },
				0
			)
			expect(Showtimes.book(other, PARAMS, 1, 20)).toBe("a")
		end)

		it("among films already on, sells the seat with the most film left", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "a", screen = 10 }, { id = "b", screen = 20 }, { id = "c", screen = 30 } },
				{ 10, 20, 30 },
				0
			)
			-- At t = 60: screen 10 (slot 1) 25 s into its film, screen 30 (slot 3)
			-- 6.25 s into its film, screen 20 (slot 2) doors open (from 37.5).
			expect(Showtimes.book(state, PARAMS, 1, 60)).toBe("b")
			expect(Showtimes.book(state, PARAMS, 2, 60)).toBe("c")
			expect(Showtimes.book(state, PARAMS, 3, 60)).toBe("a")
		end)

		it(
			"spreads a screen's guests over its floors, as many on each as its seats there allow (D-037)",
			function()
				local state = Showtimes.new(0)
				-- Screen 10 on the ground: 4 seats under the balcony, 2 up on it (Floor 2).
				Showtimes.setLayout(state, PARAMS, {
					{ id = "g1", screen = 10 },
					{ id = "g2", screen = 10 },
					{ id = "g3", screen = 10 },
					{ id = "g4", screen = 10 },
					{ id = "b1", screen = 10, level = 1 },
					{ id = "b2", screen = 10, level = 1 },
				}, { 10 }, 0)
				local sold: { string } = {}
				for guest = 1, 6 do
					table.insert(sold, Showtimes.book(state, PARAMS, guest, 0) or "none")
				end
				-- Each ticket goes to the floor least full for its size (0/4 and 0/2:
				-- a tie, so layout order; then 1/4 against 0/2...).
				expect(table.concat(sold, " ")).toBe("g1 b1 g2 g3 b2 g4")
				expect(Showtimes.book(state, PARAMS, 7, 0)).toBeNil()
			end
		)

		it("counts a seat someone watches from as taken, on its own screen's floors only", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {
				{ id = "g1", screen = 10 },
				{ id = "g2", screen = 10 },
				{ id = "b1", screen = 10, level = 1 },
				{ id = "b2", screen = 10, level = 1 },
				{ id = "x1", screen = 20, level = 1 }, -- another screen's seat on Floor 2
			}, { 10, 20 }, 0)
			seatGuest(state, 1, 0) -- g1
			Showtimes.advance(state, PARAMS, 5)
			expect(statusOf(state, 1)).toBe("Seated")
			-- g1's viewer counts: the ground is 1/2 full, the balcony 0/2 (x1 is
			-- screen 20's, so it doesn't count there). Screen 20's film is already
			-- on, so x1 sells after screen 10's clean seats.
			expect(Showtimes.book(state, PARAMS, 2, 6)).toBe("b1")
			expect(Showtimes.book(state, PARAMS, 3, 6)).toBe("g2")
			expect(Showtimes.book(state, PARAMS, 4, 6)).toBe("b2")
			expect(Showtimes.book(state, PARAMS, 5, 6)).toBe("x1")
		end)

		it("still sells a clean seat on a fuller floor before one with trash", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {
				{ id = "g1", screen = 10 },
				{ id = "g2", screen = 10 },
				{ id = "b1", screen = 10, level = 1 },
			}, { 10 }, 0)
			state.seats["b1"].trash = true
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("g1")
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("g2") -- the balcony is emptier, but its seat has trash
			expect(Showtimes.book(state, PARAMS, 3, 0)).toBe("b1")
		end)

		it("spreads over the basement and the ground the same way", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {
				{ id = "d1", screen = 10, level = -1 },
				{ id = "d2", screen = 10, level = -1 },
				{ id = "d3", screen = 10, level = -1 },
				{ id = "u1", screen = 10, level = 0 },
			}, { 10 }, 0)
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("d1")
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("u1")
			expect(Showtimes.book(state, PARAMS, 3, 0)).toBe("d2")
		end)
	end)

	describe("shows (rules 5 and 6)", function()
		it("a guest walks to their seat, sits before the film and leaves when it ends", function()
			local state = cinema(1)
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			Showtimes.advance(state, PARAMS, 10)
			expect(statusOf(state, 1)).toBe("Snack") -- still waiting for popcorn
			Showtimes.toSeat(state, PARAMS, 1, 10)
			Showtimes.advance(state, PARAMS, 14)
			expect(statusOf(state, 1)).toBe("Walking")
			local events = Showtimes.advance(state, PARAMS, 15)
			expect(events.sat).toEqual({ 1 })
			expect(state.seats["1:1"].viewer).toBe(1)
			expect(Showtimes.advance(state, PARAMS, 74.9).left).toEqual({})
			events = Showtimes.advance(state, PARAMS, 75)
			expect(events.left).toEqual({ 1 })
			expect(events.trashed).toBe(1)
			expect(state.seats["1:1"].trash).toBe(true)
			expect(state.seats["1:1"].viewer).toBeNil()
			expect(Showtimes.ticketOf(state, 1)).toBeNil()
			expect(Showtimes.trashCount(state, 10)).toBe(1)
		end)

		it("a screen's sign counts only the seats that see it; the total counts all", function()
			local state = Showtimes.new(0)
			local function layout(blindSees: boolean?)
				Showtimes.setLayout(state, PARAMS, {
					{ id = "own", screen = 10 },
					{ id = "backwards", screen = 10, sees = blindSees },
				}, { 10 }, 0)
			end
			layout(false)
			state.seats["own"].trash = true
			state.seats["backwards"].trash = true
			expect(Showtimes.trashCount(state, 10)).toBe(1)
			expect(Showtimes.trashTotal(state)).toBe(2)
			layout(true) -- turned around: it counts again, its trash still there
			expect(Showtimes.trashCount(state, 10)).toBe(2)
			layout(nil)
			expect(Showtimes.trashCount(state, 10)).toBe(2)
		end)

		it("a guest who comes during the film slips in and leaves with everyone", function()
			local state = cinema(2)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			seatGuest(state, 2, 50) -- the film started at 35
			expect(Showtimes.advance(state, PARAMS, 55).sat).toEqual({ 2 })
			expect(Showtimes.advance(state, PARAMS, 75).left).toEqual({ 1, 2 })
		end)

		it("a guest whose seat is taken waits for the film to end, then for it to be cleaned", function()
			local state = cinema(1)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(Showtimes.book(state, PARAMS, 2, 40)).toBe("1:1")
			Showtimes.toSeat(state, PARAMS, 2, 40)
			Showtimes.advance(state, PARAMS, 50)
			expect(statusOf(state, 2)).toBe("Waiting")
			local events = Showtimes.advance(state, PARAMS, 76)
			expect(events.left).toEqual({ 1 })
			expect(events.sat).toEqual({}) -- trash on it now
			expect(statusOf(state, 2)).toBe("Waiting")
			expect(Showtimes.soldOut(state)).toBe("trash")
			local cleaned, sat = Showtimes.clean(state, PARAMS, "1:1", 76)
			expect(cleaned).toBe(true)
			expect(sat).toBe(2)
			expect(statusOf(state, 2)).toBe("Seated")
			expect(Showtimes.soldOut(state)).toBeNil() -- seat 1 can be sold for the next show
		end)

		it("a drawn guest who gets to the seat early sits at once, but never on trash or a viewer", function()
			local state = cinema(3)
			seatGuest(state, 1, 0) -- seat 1:1, clean and empty
			expect(Showtimes.arrive(state, PARAMS, 1, 0)).toBe(true)
			expect(statusOf(state, 1)).toBe("Seated")
			expect(Showtimes.arrive(state, PARAMS, 1, 0)).toBe(false) -- already sitting

			expect(Showtimes.book(state, PARAMS, 2, 1)).toBe("1:2")
			expect(Showtimes.arrive(state, PARAMS, 2, 1)).toBe(false) -- still in the snack line
			expect(statusOf(state, 2)).toBe("Snack")

			state.seats["1:3"].trash = true
			expect(seatGuest(state, 3, 1)).toBe("1:3")
			expect(Showtimes.arrive(state, PARAMS, 3, 1)).toBe(false)
			expect(statusOf(state, 3)).toBe("Waiting") -- stands by it until it is clean
			local _, sat = Showtimes.clean(state, PARAMS, "1:3", 1)
			expect(sat).toBe(3)

			expect(Showtimes.arrive(state, PARAMS, 99, 1)).toBe(false) -- no ticket
		end)

		it("nobody leaves when no film has ended, and a show with nobody in it leaves no trash", function()
			local state = cinema(2)
			local events = Showtimes.advance(state, PARAMS, 76)
			expect(events.left).toEqual({})
			expect(events.trashed).toBe(0)
			expect(Showtimes.trashCount(state, 10)).toBe(0)
		end)

		-- Studio test of option A, finding 1: guests who sat down for a film's
		-- last few seconds left trash at once, undoing the cleaning.
		it("in a film's last 10 s a guest waits for the next show instead of sitting down", function()
			expect(Showtimes.tooLateToSit(cinema(1), PARAMS, 10, 64.9)).toBe(false) -- 10.1 s of film left
			expect(Showtimes.tooLateToSit(cinema(1), PARAMS, 10, 65)).toBe(false) -- exactly 10 s left
			expect(Showtimes.tooLateToSit(cinema(1), PARAMS, 10, 65.1)).toBe(true)
			expect(Showtimes.tooLateToSit(cinema(1), PARAMS, 10, 75)).toBe(false) -- the next show's doors

			local state = cinema(2)
			seatGuest(state, 1, 60) -- there at 65, with 10 s left: in time
			seatGuest(state, 2, 61) -- there at 66, with 9 s left: too late
			local events = Showtimes.advance(state, PARAMS, 65)
			expect(events.sat).toEqual({ 1 })
			events = Showtimes.advance(state, PARAMS, 66)
			expect(events.sat).toEqual({})
			expect(statusOf(state, 2)).toBe("Waiting")
			expect(Showtimes.arrive(state, PARAMS, 2, 70)).toBe(false) -- already there, still waiting

			events = Showtimes.advance(state, PARAMS, 75.2) -- the film ended
			expect(events.left).toEqual({ 1 })
			expect(events.trashed).toBe(1) -- guest 1 watched: their seat has trash
			expect(events.sat).toEqual({ 2 }) -- guest 2 sits for the next show
			expect(state.seats["1:2"].trash).toBe(false)
			expect(statusOf(state, 2)).toBe("Seated")
		end)

		it("a seat cleaned in a film's last seconds stays clean: its guest sits for the next show", function()
			local state = cinema(2)
			for _, id in { "1:1", "1:2" } do
				state.seats[id].trash = true
			end
			seatGuest(state, 1, 40)
			seatGuest(state, 2, 40)
			Showtimes.advance(state, PARAMS, 50)
			expect(statusOf(state, 1)).toBe("Waiting")
			expect(statusOf(state, 2)).toBe("Waiting")

			local cleaned, sat = Showtimes.clean(state, PARAMS, "1:1", 55) -- 20 s left: sits now
			expect(cleaned).toBe(true)
			expect(sat).toBe(1)
			cleaned, sat = Showtimes.clean(state, PARAMS, "1:2", 70) -- 5 s left: waits
			expect(cleaned).toBe(true)
			expect(sat).toBeNil()
			expect(statusOf(state, 2)).toBe("Waiting")
			expect(Showtimes.nextToClean(state)).toBeNil()

			local events = Showtimes.advance(state, PARAMS, 76)
			expect(events.left).toEqual({ 1 }) -- only guest 1 watched this film
			expect(events.trashed).toBe(1)
			expect(events.sat).toEqual({ 2 })
			expect(state.seats["1:2"].trash).toBe(false) -- the late cleaning was not undone
			expect(state.seats["1:1"].trash).toBe(true) -- guest 1 watched the end: clean it again
		end)
	end)

	describe("cleaning (rule 7)", function()
		it("cleaning a clean seat, or a seat that is not there, does nothing", function()
			local state = cinema(1)
			local cleaned, sat = Showtimes.clean(state, PARAMS, "1:1", 0)
			expect(cleaned).toBe(false)
			expect(sat).toBeNil()
			cleaned = Showtimes.clean(state, PARAMS, "9:9", 0)
			expect(cleaned).toBe(false)
		end)

		it("cleans first the seat a guest stands by, then one a guest holds, then any", function()
			local state = cinema(3)
			expect(Showtimes.nextToClean(state)).toBeNil()
			for _, id in { "1:1", "1:2", "1:3" } do
				state.seats[id].trash = true
			end
			expect(Showtimes.nextToClean(state)).toBe("1:1")
			-- Guest 1 holds seat 1 for the next show but is still in the snack line...
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			-- ...guest 2 holds seat 2 and is standing by it.
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("1:2")
			Showtimes.toSeat(state, PARAMS, 2, 0)
			expect(Showtimes.nextToClean(state)).toBe("1:1")
			Showtimes.advance(state, PARAMS, 5)
			expect(statusOf(state, 2)).toBe("Waiting")
			expect(Showtimes.nextToClean(state)).toBe("1:2")
		end)

		it("cleans the nearest of seats alike, and still waiting guests first", function()
			local state = cinema(4)
			for _, id in { "1:1", "1:2", "1:3", "1:4" } do
				state.seats[id].trash = true
			end
			-- The cleaner stands by seat 4: seat 1 is the furthest.
			local away: { [string]: number } = { ["1:1"] = 12, ["1:2"] = 8, ["1:3"] = 4, ["1:4"] = 0 }
			local function distance(id: string): number
				return away[id]
			end
			expect(Showtimes.nextToClean(state, distance)).toBe("1:4")
			expect(Showtimes.nextToClean(state)).toBe("1:1") -- no distance: layout order
			expect(Showtimes.nextToClean(state, function()
				return 1
			end)).toBe("1:1") -- equally far: layout order
			state.seats["1:4"].trash = false
			expect(Showtimes.nextToClean(state, distance)).toBe("1:3")
			state.seats["1:4"].trash = true
			-- A guest holding seat 1 (still in the snack line) beats the nearer seats...
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			expect(Showtimes.nextToClean(state, distance)).toBe("1:1")
			-- ...and a guest standing by seat 2 beats them all.
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("1:2")
			Showtimes.toSeat(state, PARAMS, 2, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(statusOf(state, 2)).toBe("Waiting")
			expect(Showtimes.nextToClean(state, distance)).toBe("1:2")
		end)

		it("goes to the nearest held seat, a guest who can be seen only breaking ties (D-071)", function()
			local state = cinema(4)
			for _, id in { "1:1", "1:2", "1:3", "1:4" } do
				state.seats[id].trash = true
			end
			-- The cleaner stands by seat 4: seat 1 is the furthest.
			local away: { [string]: number } = { ["1:1"] = 12, ["1:2"] = 8, ["1:3"] = 4, ["1:4"] = 0 }
			local function distance(id: string): number
				return away[id]
			end
			-- Guests 1 and 2 wait by seats 1 and 2.
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			expect(Showtimes.book(state, PARAMS, 2, 0)).toBe("1:2")
			Showtimes.toSeat(state, PARAMS, 1, 0)
			Showtimes.toSeat(state, PARAMS, 2, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(statusOf(state, 1)).toBe("Waiting")
			expect(statusOf(state, 2)).toBe("Waiting")
			-- Both drawn: the nearer of the two.
			expect(Showtimes.nextToClean(state, distance, function(_guest: number): boolean
				return true
			end)).toBe("1:2")
			-- Guest 2 not drawn (the cap): seat 2 is still the nearer held seat.
			-- Before D-071 the cleaner walked past it to guest 1, who can be seen.
			expect(Showtimes.nextToClean(state, distance, function(guest: number): boolean
				return guest ~= 2
			end)).toBe("1:2")
			-- Nobody drawn: held seats still come before the nearer empty ones.
			expect(Showtimes.nextToClean(state, distance, function(_guest: number): boolean
				return false
			end)).toBe("1:2")
		end)

		it(
			"cleans the held seats where it is before older ones across the cinema, unless they are two shows old (D-071)",
			function()
				local state = Showtimes.new(0)
				Showtimes.setLayout(state, PARAMS, {
					{ id = "a1", screen = 10 },
					{ id = "a2", screen = 10 },
					{ id = "c1", screen = 10 },
					{ id = "b1", screen = 20 },
					{ id = "b2", screen = 20 },
				}, { 10, 20 }, 0)
				-- Screen 10's film ended at 75 (its trash the oldest), screen 20's at 112.5.
				for _, id in { "a1", "a2", "c1" } do
					state.seats[id].trash = true
					state.seats[id].trashedAt = 75
				end
				for _, id in { "b1", "b2" } do
					state.seats[id].trash = true
					state.seats[id].trashedAt = 112.5
				end
				-- Four guests buy seats with trash: screen 20's first (its doors
				-- are open), then screen 10's. Nobody holds c1.
				local sold: { string } = {}
				for guest = 1, 4 do
					table.insert(sold, Showtimes.book(state, PARAMS, guest, 120) or "none")
				end
				expect(sold).toEqual({ "b1", "b2", "a1", "a2" })
				-- The cleaner stands in screen 20's room: screen 10's is 40 studs away.
				local away: { [string]: number } = { a1 = 44, a2 = 42, c1 = 46, b1 = 4, b2 = 2 }
				local function distance(id: string): number
					return away[id]
				end
				local order: { string } = {}
				local t = 125
				while true do
					local id = Showtimes.nextToClean(state, distance, nil, t - 2 * PARAMS.cycleSeconds)
					if id == nil then
						break
					end
					table.insert(order, id)
					Showtimes.clean(state, PARAMS, id, t)
					t += 1
				end
				-- Its own room's guests first, the nearest first, then across for
				-- the older film's guests, and the seat nobody holds last. Before
				-- D-071: a2 and a1 first (the oldest trash), then back for b2, b1.
				expect(order).toEqual({ "b2", "b1", "a2", "a1", "c1" })

				-- A held seat's trash from two shows ago comes first.
				for _, id in { "a1", "a2", "b1", "b2" } do
					state.seats[id].trash = true
				end
				state.seats.a1.trashedAt = 75
				state.seats.a2.trashedAt = 75
				state.seats.b1.trashedAt = 200
				state.seats.b2.trashedAt = 200
				expect(Showtimes.nextToClean(state, distance, nil, 230 - 2 * PARAMS.cycleSeconds)).toBe("a2")
				expect(Showtimes.nextToClean(state, distance, nil, 220 - 2 * PARAMS.cycleSeconds)).toBe("b2")
			end
		)

		it("notes when a film left trash on a seat, and forgets it once cleaned", function()
			local state = cinema(2)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(state.seats["1:1"].trashedAt).toBeNil()
			Showtimes.advance(state, PARAMS, 75.5) -- the film ended at 75; the server noticed at 75.5
			expect(state.seats["1:1"].trash).toBe(true)
			expect(state.seats["1:1"].trashedAt).toBe(75.5)
			expect(state.seats["1:2"].trashedAt).toBeNil() -- nobody watched from it
			-- Moving the seat keeps its trash and when it came.
			Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "1:2", screen = 10 }, { id = "1:1", screen = 10 } },
				{ 10 },
				80
			)
			expect(state.seats["1:1"].trashedAt).toBe(75.5)
			expect((Showtimes.clean(state, PARAMS, "1:1", 90))).toBe(true)
			expect(state.seats["1:1"].trashedAt).toBeNil()
		end)

		it(
			"cleans up after the films in the order they ended, the nearest of each film's seats first",
			function()
				local state = Showtimes.new(0)
				Showtimes.setLayout(state, PARAMS, {
					{ id = "a1", screen = 10 },
					{ id = "a2", screen = 10 },
					{ id = "b1", screen = 20 },
					{ id = "b2", screen = 20 },
				}, { 10, 20 }, 0)
				-- Screen 10's film ended at 75, screen 20's at 112.5.
				for _, id in { "a1", "a2" } do
					state.seats[id].trash = true
					state.seats[id].trashedAt = 75
				end
				for _, id in { "b1", "b2" } do
					state.seats[id].trash = true
					state.seats[id].trashedAt = 112.5
				end
				-- The cleaner stands by screen 20's seats.
				local away: { [string]: number } = { a1 = 40, a2 = 30, b1 = 2, b2 = 0 }
				local function distance(id: string): number
					return away[id]
				end
				expect(Showtimes.nextToClean(state, distance)).toBe("a2") -- the older film's, its nearest
				Showtimes.clean(state, PARAMS, "a2", 120)
				expect(Showtimes.nextToClean(state, distance)).toBe("a1")
				Showtimes.clean(state, PARAMS, "a1", 122)
				expect(Showtimes.nextToClean(state, distance)).toBe("b2")
				-- A guest standing by a seat still comes before older trash.
				state.seats.a1.trash = true
				state.seats.a1.trashedAt = 50
				expect(Showtimes.book(state, PARAMS, 1, 122)).toBe("a2") -- a clean seat sells first
				expect(Showtimes.book(state, PARAMS, 2, 122)).toBe("b1") -- then trash, where the doors are open
				Showtimes.toSeat(state, PARAMS, 2, 122)
				Showtimes.advance(state, PARAMS, 127)
				expect(statusOf(state, 2)).toBe("Waiting")
				expect(Showtimes.nextToClean(state, distance)).toBe("b1")
			end
		)

		it("climbs to a balcony's trash before newer trash on its own floor (D-037)", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {
				{ id = "g1", screen = 10 },
				{ id = "g2", screen = 10 },
				{ id = "u1", screen = 10, level = 1 },
				{ id = "u2", screen = 10, level = 1 },
				{ id = "h1", screen = 20 },
				{ id = "h2", screen = 20 },
			}, { 10, 20 }, 0)
			-- Screen 10's film (both floors) ended at 75, screen 20's at 112.5.
			for _, id in { "g1", "g2", "u1", "u2" } do
				state.seats[id].trash = true
				state.seats[id].trashedAt = 75
			end
			for _, id in { "h1", "h2" } do
				state.seats[id].trash = true
				state.seats[id].trashedAt = 112.5
			end
			-- As the cleaner weighs them (Systems/Staff): straight across, a
			-- floor away counting 200 more. It stands on the ground by h2.
			local across: { [string]: number } = { g1 = 32, g2 = 30, u1 = 31, u2 = 33, h1 = 2, h2 = 0 }
			local floor = 0
			local function distance(id: string): number
				return across[id] + math.abs(state.seats[id].level - floor) * 200
			end
			local order: { string } = {}
			local t = 120
			while true do
				local id = Showtimes.nextToClean(state, distance)
				if id == nil then
					break
				end
				table.insert(order, id)
				Showtimes.clean(state, PARAMS, id, t)
				floor = state.seats[id].level
				t += 3
			end
			-- Its own floor's share of the older film, then up for the rest of
			-- it, then back down for the newer film's.
			expect(order).toEqual({ "g2", "g1", "u1", "u2", "h2", "h1" })
		end)

		it(
			"in a busy cinema no seat's trash waits for ever, balcony or not (the PR #37 Studio test)",
			function()
				-- Four screens of 8 seats on the ground and 8 on a balcony over
				-- screen 10's. A guest comes every 2 s and the cleaner cleans a
				-- seat every 3 s: never quite done, so some seat on the ground
				-- always has trash. Weighing a floor away as 200 more, nearest
				-- first, it never climbed: the balcony's trash only piled up.
				local state = Showtimes.new(0)
				local seats: { Showtimes.SeatInfo } = {}
				for screen = 1, 4 do
					for index = 1, 8 do
						table.insert(seats, { id = `{screen}:{index}`, screen = screen * 10 })
					end
				end
				for index = 1, 8 do
					table.insert(seats, { id = `up:{index}`, screen = 10, level = 1 })
				end
				Showtimes.setLayout(state, PARAMS, seats, { 10, 20, 30, 40 }, 0)
				local floor = 0
				local function distance(id: string): number
					return math.abs(state.seats[id].level - floor) * 200
				end
				local dirtySince: { [string]: number } = {} -- kept here, not read from the state
				local worst, upstairs, guest = 0, 0, 0
				for t = 1, 3000 do
					if t % 2 == 0 then
						guest += 1
						if Showtimes.book(state, PARAMS, guest, t) then
							Showtimes.toSeat(state, PARAMS, guest, t)
						end
					end
					Showtimes.advance(state, PARAMS, t)
					if t % 3 == 0 then
						-- As the server asks (Systems/Shows): a held seat's trash from
						-- two shows ago comes first (D-071).
						local id = Showtimes.nextToClean(state, distance, nil, t - 2 * PARAMS.cycleSeconds)
						if id then
							Showtimes.clean(state, PARAMS, id, t)
							floor = state.seats[id].level
							if floor == 1 then
								upstairs += 1
							end
						end
					end
					for id, seat in state.seats do
						if seat.trash then
							dirtySince[id] = dirtySince[id] or t
							worst = math.max(worst, t - dirtySince[id])
						else
							dirtySince[id] = nil
						end
					end
				end
				expect(upstairs >= 100).toBe(true) -- about 1 seat in 8 cleaned
				expect(worst <= 3 * PARAMS.cycleSeconds).toBe(true)
			end
		)

		it("counts trash per screen", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "a", screen = 10 }, { id = "b", screen = 20 }, { id = "c", screen = 20 } },
				{ 10, 20 },
				0
			)
			state.seats.b.trash = true
			state.seats.c.trash = true
			expect(Showtimes.trashCount(state, 10)).toBe(0)
			expect(Showtimes.trashCount(state, 20)).toBe(2)
		end)
	end)

	describe("building during a show", function()
		it("a moved seat keeps its trash and its viewer", function()
			local state = cinema(2)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			state.seats["1:2"].trash = true
			-- Same ids (moving keeps them), now in the other order.
			local home = Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "1:2", screen = 10 }, { id = "1:1", screen = 10 } },
				{ 10 },
				10
			)
			expect(home).toEqual({})
			expect(state.seats["1:1"].viewer).toBe(1)
			expect(state.seats["1:2"].trash).toBe(true)
			expect(state.order).toEqual({ "1:2", "1:1" })
		end)

		it("a guest whose seat is sold gets the best seat left and walks to it", function()
			local state = cinema(2)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			expect(state.seats["1:1"].viewer).toBe(1)
			local home = Showtimes.setLayout(state, PARAMS, { { id = "1:2", screen = 10 } }, { 10 }, 20)
			expect(home).toEqual({})
			local ticket = Showtimes.ticketOf(state, 1)
			assert(ticket, "no ticket")
			expect(ticket.seat).toBe("1:2")
			expect(ticket.status).toBe("Walking")
			expect(ticket.arriveAt).toBe(25)
			expect(Showtimes.advance(state, PARAMS, 25).sat).toEqual({ 1 })
		end)

		it("a guest still in the snack line keeps waiting for popcorn with the new seat", function()
			local state = cinema(2)
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("1:1")
			Showtimes.setLayout(state, PARAMS, { { id = "1:2", screen = 10 } }, { 10 }, 1)
			expect(statusOf(state, 1)).toBe("Snack")
			expect(state.seats["1:2"].holder).toBe(1)
		end)

		it("with no seat left, the guests of sold seats go home, oldest first served", function()
			local state = cinema(3)
			seatGuest(state, 1, 0)
			seatGuest(state, 2, 0)
			seatGuest(state, 3, 0)
			Showtimes.advance(state, PARAMS, 5)
			local home = Showtimes.setLayout(state, PARAMS, { { id = "1:3", screen = 10 } }, { 10 }, 10)
			-- Guest 3 keeps seat 3 (a viewer); guest 1 holds it for the next show; guest 2 goes home.
			expect(home).toEqual({ 2 })
			expect(state.seats["1:3"].viewer).toBe(3)
			expect(state.seats["1:3"].holder).toBe(1)
			expect(Showtimes.ticketOf(state, 2)).toBeNil()
		end)

		it("a new screen takes the next slot, and its first film does not send anyone home", function()
			local state = cinema(1)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			Showtimes.setLayout(
				state,
				PARAMS,
				{ { id = "1:1", screen = 10 }, { id = "2:1", screen = 20 } },
				{ 10, 20 },
				30
			)
			expect(state.slots[10]).toBe(1)
			expect(state.slots[20]).toBe(2)
			expect(Showtimes.epochOf(state, PARAMS, 20)).toBe(37.5)
			-- Screen 20's show changes at 37.5 (from show -1 to 0): nobody watched it.
			local events = Showtimes.advance(state, PARAMS, 40)
			expect(events.left).toEqual({})
			expect(Showtimes.advance(state, PARAMS, 75).left).toEqual({ 1 })
		end)

		it("screens keep their slots whatever order they are listed in", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {}, { 10, 20 }, 0)
			Showtimes.setLayout(state, PARAMS, {}, { 20, 10, 30 }, 5)
			expect(state.slots[10]).toBe(1)
			expect(state.slots[20]).toBe(2)
			expect(state.slots[30]).toBe(3)
		end)

		it("a seat moved to another floor counts on its new floor", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, {
				{ id = "a", screen = 10 },
				{ id = "b", screen = 10 },
				{ id = "c", screen = 10, level = 1 },
			}, { 10 }, 0)
			expect(Showtimes.book(state, PARAMS, 1, 0)).toBe("a")
			-- Up on the balcony, c would sell next (0/1 against 1/2). Moved down
			-- to the ground, all three share one floor: layout order.
			Showtimes.setLayout(state, PARAMS, {
				{ id = "a", screen = 10 },
				{ id = "b", screen = 10 },
				{ id = "c", screen = 10 },
			}, { 10 }, 1)
			expect(state.seats["c"].level).toBe(0)
			expect(Showtimes.book(state, PARAMS, 2, 1)).toBe("b")
		end)

		it("a seat that changes screen follows its new screen's clock", function()
			local state = Showtimes.new(0)
			Showtimes.setLayout(state, PARAMS, { { id = "a", screen = 10 } }, { 10, 20 }, 0)
			seatGuest(state, 1, 0)
			Showtimes.advance(state, PARAMS, 5)
			Showtimes.setLayout(state, PARAMS, { { id = "a", screen = 20 } }, { 10, 20 }, 10)
			-- Screen 20 (slot 2) is in show -1 until 37.5: its film ends then.
			expect(Showtimes.advance(state, PARAMS, 37.5).left).toEqual({ 1 })
		end)
	end)

	describe("random play", function()
		-- Every ticket points at a seat that knows its guest, every seat's
		-- guests hold tickets for it, nobody sits on trash, a seat knows when
		-- its trash came exactly when it has trash, and SOLD OUT means every
		-- seat has a ticket holder.
		local function check(state: State): string?
			local listed = 0
			for _, id in state.order do
				listed += 1
				local seat = state.seats[id]
				if seat == nil then
					return `seat {id} is listed but missing`
				end
				if (seat.trashedAt ~= nil) ~= seat.trash then
					return `seat {id}: trash {seat.trash} but trashedAt {seat.trashedAt}`
				end
				local viewer, holder = seat.viewer, seat.holder
				if viewer ~= nil then
					local ticket = state.tickets[viewer]
					if ticket == nil or ticket.seat ~= id or ticket.status ~= "Seated" then
						return `seat {id}: viewer {viewer} has no Seated ticket for it`
					end
					if seat.trash then
						return `seat {id}: someone sits on trash`
					end
				end
				if holder ~= nil then
					local ticket = state.tickets[holder]
					if ticket == nil or ticket.seat ~= id or ticket.status == "Seated" then
						return `seat {id}: holder {holder} has no waiting ticket for it`
					end
					if holder == viewer then
						return `seat {id}: the same guest holds it and sits on it`
					end
				end
			end
			local count = 0
			for _ in state.seats do
				count += 1
			end
			if count ~= listed then
				return "seats and order disagree"
			end
			for guest, ticket in state.tickets do
				local seat = state.seats[ticket.seat]
				if seat == nil then
					return `guest {guest} has a ticket for a missing seat`
				end
				local here = if ticket.status == "Seated" then seat.viewer else seat.holder
				if here ~= guest then
					return `guest {guest}'s seat {ticket.seat} does not know them ({ticket.status})`
				end
			end
			local free = false
			for _, id in state.order do
				if state.seats[id].holder == nil then
					free = true
				end
			end
			local soldOut = Showtimes.soldOut(state)
			if (soldOut == nil) ~= free then
				return `soldOut is {soldOut} with a free seat: {free}`
			end
			return nil
		end

		it("keeps tickets and seats in step through 3000 random steps", function()
			local seed = 12345
			local function roll(count: number): number -- 1..count, a fixed sequence (Lune has no Random)
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed % count + 1
			end
			local state = Showtimes.new(0)
			local t = 0
			local nextGuest = 1
			local nextSeat = 1
			local layout: { Showtimes.SeatInfo } = {}
			for _ = 1, 6 do
				table.insert(layout, { id = `s{nextSeat}`, screen = 10 })
				nextSeat += 1
			end
			Showtimes.setLayout(state, PARAMS, layout, { 10, 20 }, t)
			local served = 0
			for step = 1, 3000 do
				t += roll(40) / 10
				local action = roll(7)
				if action == 1 then
					if Showtimes.book(state, PARAMS, nextGuest, t) then
						nextGuest += 1
					end
				elseif action == 2 then
					-- The snack line: its oldest guest gets popcorn.
					for guest = 1, nextGuest - 1 do
						local ticket = Showtimes.ticketOf(state, guest)
						if ticket and ticket.status == "Snack" then
							Showtimes.toSeat(state, PARAMS, guest, t)
							served += 1
							break
						end
					end
				elseif action == 3 then
					Showtimes.arrive(state, PARAMS, roll(nextGuest), t)
				elseif action == 4 then
					local trash: { string } = {}
					for _, id in state.order do
						if state.seats[id].trash then
							table.insert(trash, id)
						end
					end
					if #trash > 0 then
						Showtimes.clean(state, PARAMS, trash[roll(#trash)], t)
					end
				elseif action == 5 and roll(5) == 1 then
					-- The player builds: a seat goes, a seat comes, or a seat changes
					-- screen or floor (the basement, the ground or Floor 2). Rolls
					-- of 4 would repeat: the low bits of this sequence cycle.
					local change = roll(3)
					if change == 1 and #layout > 1 then
						table.remove(layout, roll(#layout))
					elseif change == 2 and #layout < 10 then
						table.insert(layout, roll(#layout + 1), { id = `s{nextSeat}`, screen = 10 })
						nextSeat += 1
					elseif #layout > 0 then
						local info = layout[roll(#layout)]
						if roll(3) == 1 then
							info.level = roll(3) - 2
						else
							info.screen = if info.screen == 10 then 20 else 10
						end
					end
					Showtimes.setLayout(state, PARAMS, layout, { 10, 20 }, t)
				else
					Showtimes.advance(state, PARAMS, t)
					-- Right after an advance, a guest stands by their seat only while
					-- it has trash or a viewer, or while its film is nearly over.
					for guest, ticket in state.tickets do
						local seat = state.seats[ticket.seat]
						if
							ticket.status == "Waiting"
							and not seat.trash
							and seat.viewer == nil
							and not Showtimes.tooLateToSit(state, PARAMS, seat.screen, t)
						then
							error(`step {step} (t {t}): guest {guest} stands by a free seat {seat.id}`)
						end
					end
				end
				local problem = check(state)
				if problem then
					error(`step {step} (action {action}, t {t}): {problem}`)
				end
			end
			expect(served > 100).toBe(true) -- the play really went through shows
		end)
	end)
end
