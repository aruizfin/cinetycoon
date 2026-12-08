--!strict
local TestKit = require("./TestKit")
local GuestQueue = require("../src/shared/Logic/GuestQueue")

local function params(overrides: { [string]: any }?): GuestQueue.TickParams
	local base: GuestQueue.TickParams = {
		arrivalSeconds = 4,
		maxWaiting = 10,
		snackPatience = 30,
		rollRarity = function()
			return "Common"
		end,
	}
	if overrides then
		for key, value in overrides do
			(base :: any)[key] = value
		end
	end
	return base
end

local POPCORN = { "Popcorn" }

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("tick: arrivals", function()
		it("adds one guest per arrival interval", function()
			local state = GuestQueue.new()
			expect(#GuestQueue.tick(state, 3.9, params()).arrived).toBe(0)
			expect(#GuestQueue.tick(state, 0.1, params()).arrived).toBe(1)
			expect(#state.waiting).toBe(1)
		end)
		it("handles a big time step", function()
			local state = GuestQueue.new()
			expect(#GuestQueue.tick(state, 12, params()).arrived).toBe(3)
		end)
		it("gives each guest a unique id and the rolled rarity", function()
			local state = GuestQueue.new()
			local rolls = { "Common", "Legendary" }
			local index = 0
			local result = GuestQueue.tick(
				state,
				8,
				params({
					rollRarity = function()
						index += 1
						return rolls[index]
					end,
				})
			)
			expect(result.arrived[1].id).toBe(1)
			expect(result.arrived[2].id).toBe(2)
			expect(result.arrived[1].rarity).toBe("Common")
			expect(result.arrived[2].rarity).toBe("Legendary")
		end)
		it("never exceeds the max line length", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 1000, params({ maxWaiting = 5 }))
			expect(#state.waiting).toBe(5)
		end)
		it("does not bank time while the line is full", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 1000, params({ maxWaiting = 5 }))
			GuestQueue.sellTicket(state, POPCORN)
			expect(#GuestQueue.tick(state, 1, params({ maxWaiting = 5 })).arrived).toBe(0)
		end)
	end)

	describe("tick: a full line", function()
		it("counts the guests who come to it at the same pace, and adds none", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 8, params({ maxWaiting = 2 }))
			expect(#state.waiting).toBe(2)
			expect(GuestQueue.tick(state, 3.9, params({ maxWaiting = 2 })).turnedAway).toBe(0)
			expect(GuestQueue.tick(state, 0.1, params({ maxWaiting = 2 })).turnedAway).toBe(1)
			expect(GuestQueue.tick(state, 12, params({ maxWaiting = 2 })).turnedAway).toBe(3)
			expect(#state.waiting).toBe(2)
			expect(state.nextId).toBe(3) -- nobody new: they never join
		end)
		it("rolls no rarity for them", function()
			local state = GuestQueue.new()
			local rolls = 0
			local counting = params({
				maxWaiting = 1,
				rollRarity = function()
					rolls += 1
					return "Common"
				end,
			})
			GuestQueue.tick(state, 4, counting)
			expect(GuestQueue.tick(state, 40, counting).turnedAway).toBe(10)
			expect(rolls).toBe(1)
		end)
		it("adds up short full spells: a sale doesn't restart the count", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ maxWaiting = 1 }))
			expect(GuestQueue.tick(state, 3, params({ maxWaiting = 1 })).turnedAway).toBe(0)
			GuestQueue.sellTicket(state, POPCORN)
			-- room again: the next guest joins 4 s on and fills it; with the
			-- 3 s before, 1 s more of full line makes 4 s: one walked away
			expect(#GuestQueue.tick(state, 4, params({ maxWaiting = 1 })).arrived).toBe(1)
			expect(GuestQueue.tick(state, 0.5, params({ maxWaiting = 1 })).turnedAway).toBe(0)
			expect(GuestQueue.tick(state, 0.5, params({ maxWaiting = 1 })).turnedAway).toBe(1)
			expect(GuestQueue.tick(state, 3.5, params({ maxWaiting = 1 })).turnedAway).toBe(0)
			expect(GuestQueue.tick(state, 0.5, params({ maxWaiting = 1 })).turnedAway).toBe(1)
		end)
		it("counts the guests a slow seller loses, though the line is never full for long", function()
			-- A guest every 4 s, a sale every 6 s: the line fills again 4 s
			-- after each sale and stays full only 2 s, but over 60 s 15 guests
			-- come, 9 get in and the other 6 walk away (Studio test, PR #44:
			-- a level-1 Cashier with 12 seats lost 3.6 guests a minute unseen).
			local state = GuestQueue.new()
			local p = params({ maxWaiting = 2 })
			GuestQueue.tick(state, 8, p)
			expect(#state.waiting).toBe(2)
			local arrived, away = 0, 0
			for step = 1, 240 do
				local result = GuestQueue.tick(state, 0.25, p)
				arrived += #result.arrived
				away += result.turnedAway
				if step % 24 == 0 then
					GuestQueue.sellTicket(state, POPCORN)
				end
			end
			expect(arrived).toBe(9)
			expect(away).toBe(6)
		end)
		it("counts every guest who comes when the line has no room at all", function()
			local state = GuestQueue.new()
			local result = GuestQueue.tick(state, 8, params({ maxWaiting = 0 }))
			expect(#result.arrived).toBe(0)
			expect(result.turnedAway).toBe(2)
		end)
		it("counts nobody while the line has room", function()
			local state = GuestQueue.new()
			expect(GuestQueue.tick(state, 12, params()).turnedAway).toBe(0)
		end)
	end)

	describe("walking in from the street", function()
		it("can't sell a ticket to a guest still walking in", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 }))
			expect(#state.waiting).toBe(1)
			expect(GuestQueue.readyCount(state)).toBe(0)
			expect(GuestQueue.sellTicket(state, POPCORN)).toBeNil()
			expect(#state.waiting).toBe(1)
			GuestQueue.tick(state, 5.9, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(0)
			GuestQueue.tick(state, 0.1, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(1)
			local guest = GuestQueue.sellTicket(state, POPCORN)
			expect(guest and guest.id).toBe(1)
		end)
		it("counts from when in the step each guest arrived", function()
			local state = GuestQueue.new()
			-- arrivals at 4, 8 and 12 s of one 12 s step: in at 10, 14 and 18
			GuestQueue.tick(state, 12, params({ walkInSeconds = 6 }))
			expect(#state.waiting).toBe(3)
			expect(state.waiting[1].readyAt).toBe(10)
			expect(state.waiting[3].readyAt).toBe(18)
			GuestQueue.tick(state, 2, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(2)
		end)
		it("counts only the walked-in front of the line", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 }))
			GuestQueue.addGuest(state, "Common") -- a dev command's guest: here at once, but behind
			expect(GuestQueue.isReady(state, state.waiting[2])).toBe(true)
			expect(GuestQueue.readyCount(state)).toBe(0)
		end)
		it("has every guest in at once without a walk", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params())
			expect(state.waiting[1].readyAt).toBeNil()
			expect(GuestQueue.readyCount(state)).toBe(1)
		end)
		it("holds a guest seen walking in until they could be at the booth", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 })) -- arrived at 4: in at 10
			local guest = state.waiting[1]
			GuestQueue.holdFor(state, guest, 9) -- drawn now, at 4: a 9 s walk
			expect(guest.readyAt).toBe(13)
			GuestQueue.tick(state, 6, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(0) -- 10 s: their own walk-in is over, they are not in yet
			expect(GuestQueue.sellTicket(state, POPCORN)).toBeNil()
			GuestQueue.tick(state, 3, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(1)
		end)
		it("never holds a guest for less, nor one already in", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 }))
			local walking = state.waiting[1]
			GuestQueue.holdFor(state, walking, 2) -- 6 s: sooner than their walk-in
			expect(walking.readyAt).toBe(10)
			GuestQueue.holdFor(state, walking, 0)
			GuestQueue.holdFor(state, walking, 0 / 0)
			expect(walking.readyAt).toBe(10)
			local added = GuestQueue.addGuest(state, "Common") -- a dev command's guest: already in
			GuestQueue.holdFor(state, added, 9)
			expect(added.readyAt).toBeNil()
		end)
		it("holds the guests behind a held guest too (the line keeps its order)", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 8, params({ walkInSeconds = 1 })) -- in at 5 and 9
			GuestQueue.holdFor(state, state.waiting[1], 6) -- the first one walks a long way: in at 14
			GuestQueue.tick(state, 2, params({ walkInSeconds = 1, arrivalSeconds = 100 }))
			expect(GuestQueue.isReady(state, state.waiting[2])).toBe(true)
			expect(GuestQueue.readyCount(state)).toBe(0)
			GuestQueue.tick(state, 4, params({ walkInSeconds = 1, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(2)
		end)
		it("sends the ones still walking in away first when the line gets shorter", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params())
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 }))
			local gone = GuestQueue.trimWaiting(state, 1)
			expect(#gone).toBe(1)
			expect(gone[1].readyAt ~= nil).toBe(true)
			expect(GuestQueue.readyCount(state)).toBe(1)
		end)
	end)

	describe("sellTicket", function()
		it("returns nil with nobody waiting", function()
			expect(GuestQueue.sellTicket(GuestQueue.new(), POPCORN)).toBeNil()
		end)
		it("serves the front of the line first", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Legendary")
			local guest = GuestQueue.sellTicket(state, POPCORN)
			expect(guest and guest.id).toBe(1)
			expect(#state.waiting).toBe(1)
		end)
		it("turns the guest into a snack order stamped with the time", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 10, params({ maxWaiting = 1 }))
			local guest = GuestQueue.sellTicket(state, { "HotDog", "Soda" })
			expect(#state.snackOrders).toBe(1)
			expect(guest and guest.orderedAt).toBe(10)
			expect(guest and guest.order).toEqual({ "HotDog", "Soda" })
		end)
		it("sends a guest with no order past the snack bar (D-032)", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Common")
			local guest = GuestQueue.sellTicket(state, {})
			expect(guest and guest.id).toBe(1)
			expect(#state.snackOrders).toBe(0)
			expect(#state.waiting).toBe(1)
			expect(guest and guest.orderedAt).toBeNil()
		end)
	end)

	describe("serveSnack", function()
		it("returns nil with no orders", function()
			expect(GuestQueue.serveSnack(GuestQueue.new())).toBeNil()
		end)
		it("serves the oldest order first", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Legendary")
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.sellTicket(state, POPCORN)
			local served = GuestQueue.serveSnack(state)
			expect(served and served.id).toBe(1)
			expect(#state.snackOrders).toBe(1)
		end)
	end)

	describe("tick: snack patience", function()
		it("keeps orders younger than the patience", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.sellTicket(state, POPCORN)
			local result = GuestQueue.tick(state, 29, params())
			expect(#result.gaveUp).toBe(0)
			expect(#state.snackOrders).toBe(1)
		end)
		it("drops orders that waited too long and reports them", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Rare")
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.tick(state, 10, params({ maxWaiting = 0 }))
			GuestQueue.sellTicket(state, POPCORN)
			local result = GuestQueue.tick(state, 21, params({ maxWaiting = 0 }))
			expect(#result.gaveUp).toBe(1)
			expect(result.gaveUp[1].id).toBe(1)
			expect(#state.snackOrders).toBe(1)
		end)
	end)

	describe("addGuest", function()
		it("ignores the line limit (dev commands)", function()
			local state = GuestQueue.new()
			for _ = 1, 50 do
				GuestQueue.addGuest(state, "Common")
			end
			expect(#state.waiting).toBe(50)
		end)
	end)

	describe("building into a line", function()
		local function ids(guests: { GuestQueue.Guest }): { number }
			local result = {}
			for _, guest in guests do
				table.insert(result, guest.id)
			end
			return result
		end

		it("sends the back of the ticket line away, in line order", function()
			local state = GuestQueue.new()
			for _ = 1, 8 do
				GuestQueue.addGuest(state, "Common")
			end
			local left = GuestQueue.trimWaiting(state, 5)
			expect(ids(left)).toEqual({ 6, 7, 8 })
			expect(ids(state.waiting)).toEqual({ 1, 2, 3, 4, 5 })
		end)
		it("leaves a line that still fits alone", function()
			local state = GuestQueue.new()
			for _ = 1, 3 do
				GuestQueue.addGuest(state, "Common")
			end
			expect(#GuestQueue.trimWaiting(state, 3)).toBe(0)
			expect(#GuestQueue.trimWaiting(state, 12)).toBe(0)
			expect(#state.waiting).toBe(3)
		end)
		it("never keeps less than nothing", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			expect(#GuestQueue.trimWaiting(state, -2)).toBe(1)
			expect(#state.waiting).toBe(0)
		end)
		it("sends the newest snack orders away and keeps the oldest", function()
			local state = GuestQueue.new()
			for _ = 1, 4 do
				GuestQueue.addGuest(state, "Common")
			end
			for _ = 1, 4 do
				GuestQueue.sellTicket(state, POPCORN)
			end
			local skipped = GuestQueue.trimSnackOrders(state, 2)
			expect(ids(skipped)).toEqual({ 3, 4 })
			expect(ids(state.snackOrders)).toEqual({ 1, 2 })
			-- They already paid for a ticket: nothing else changes.
			expect(#state.waiting).toBe(0)
		end)
	end)
end
