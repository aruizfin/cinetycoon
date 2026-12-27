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

local function ids(guests: { GuestQueue.Guest }): { number }
	local result = {}
	for _, guest in guests do
		table.insert(result, guest.id)
	end
	return result
end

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
		it("keeps the creature picked with a star's rarity, and none for a person (D-081)", function()
			local state = GuestQueue.new()
			local rolls: { { string? } } = { { "Legendary", "MuahMuahStellina" }, { "Common" } }
			local index = 0
			local result = GuestQueue.tick(
				state,
				8,
				params({
					rollRarity = function(): (string, string?)
						index += 1
						return rolls[index][1] :: string, rolls[index][2]
					end,
				})
			)
			expect(result.arrived[1].species).toBe("MuahMuahStellina")
			expect(result.arrived[2].species).toBeNil()
			-- It stays with the guest through the ticket and the snack order.
			local guest = GuestQueue.sellTicket(state, POPCORN)
			expect(guest and guest.species).toBe("MuahMuahStellina")
			expect(state.snackOrders[1].species).toBe("MuahMuahStellina")
		end)
		it("lets a dev command's guest bring a named creature", function()
			local state = GuestQueue.new()
			expect(GuestQueue.addGuest(state, "Mythic", "DiamondStellina").species).toBe("DiamondStellina")
			expect(GuestQueue.addGuest(state, "Common").species).toBeNil()
		end)
		it("sends the very first guest off after `firstIn`, however far apart they come (D-100)", function()
			local slow = params({ arrivalSeconds = 14 })
			local state = GuestQueue.new(3)
			local at: { number } = {}
			for step = 1, 80 do
				if #GuestQueue.tick(state, 0.5, slow).arrived > 0 then
					table.insert(at, step * 0.5)
				end
			end
			-- The first at 3 s, the next ones at the crowd's own pace.
			expect(at).toEqual({ 3, 17, 31 })
		end)
		it("keeps the crowd's own pace when that is sooner, and with no `firstIn`", function()
			local state = GuestQueue.new(30)
			expect(#GuestQueue.tick(state, 3.5, params()).arrived).toBe(0)
			expect(#GuestQueue.tick(state, 0.5, params()).arrived).toBe(1)
			state = GuestQueue.new()
			expect(#GuestQueue.tick(state, 3.5, params()).arrived).toBe(0)
			expect(#GuestQueue.tick(state, 0.5, params()).arrived).toBe(1)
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
		it("counts every guest who has walked in, wherever they stand (D-070)", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6 }))
			GuestQueue.addGuest(state, "Common") -- a dev command's guest: here at once, but behind
			expect(GuestQueue.isReady(state, state.waiting[2])).toBe(true)
			expect(GuestQueue.readyCount(state)).toBe(1)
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
		it("sells to the first guest who is in, past one still walking (D-070)", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 8, params({ walkInSeconds = 6 })) -- arrived at 4 and 8: in at 10 and 14
			GuestQueue.holdFor(state, state.waiting[1], 10) -- the first one walks a long way: in at 18
			GuestQueue.tick(state, 6, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(1)
			local sold = GuestQueue.sellTicket(state, POPCORN)
			expect(sold and sold.id).toBe(2)
			expect(GuestQueue.sellTicket(state, POPCORN)).toBeNil() -- the first one is still walking
			GuestQueue.tick(state, 4, params({ walkInSeconds = 6, arrivalSeconds = 100 }))
			expect(GuestQueue.readyCount(state)).toBe(1)
		end)
		it(
			"keeps the ones still walking in when the line gets shorter: they find it when they get there",
			function()
				local state = GuestQueue.new()
				GuestQueue.tick(state, 8, params()) -- two at the booth
				GuestQueue.tick(state, 4, params({ walkInSeconds = 6 })) -- a third on the way: in at 18
				local gone = GuestQueue.trimWaiting(state, 1)
				expect(ids(gone)).toEqual({ 2 }) -- the back of the line at the booth
				expect(ids(state.waiting)).toEqual({ 1, 3 })
				expect(GuestQueue.readyCount(state)).toBe(1)
				local result = GuestQueue.tick(
					state,
					6,
					params({ walkInSeconds = 6, maxWaiting = 1, arrivalSeconds = 100 })
				)
				expect(ids(result.walkedAway)).toEqual({ 3 })
				expect(ids(state.waiting)).toEqual({ 1 })
			end
		)
	end)

	describe("guests on their way in (D-070)", function()
		-- 2 places, a 6 s walk in, a guest a second. The first two walk in
		-- and are sold at 8 s: 2 tickets over the last two walks in, so the
		-- booth sells 1 a walk. Guests 3 to 5 set off: two for the places
		-- those sales freed, one for the place the booth frees while they
		-- walk. The rarity is rolled in arrival order: `stars[n]` makes
		-- guest n a Legendary.
		local function busyLine(stars: { [number]: boolean }?): (GuestQueue.State, GuestQueue.TickParams)
			local rolled = 0
			local p = params({
				walkInSeconds = 6,
				maxWaiting = 2,
				arrivalSeconds = 1,
				rollRarity = function()
					rolled += 1
					return if stars ~= nil and stars[rolled] then "Legendary" else "Common"
				end,
				stays = function(guest: GuestQueue.Guest): boolean
					return guest.rarity == "Legendary"
				end,
			})
			local state = GuestQueue.new()
			GuestQueue.tick(state, 2, p) -- arrived at 1 and 2: in at 7 and 8
			GuestQueue.tick(state, 6, p)
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.tick(state, 4, p) -- 3 to 5 arrive at 9 to 11: in at 15 to 17
			return state, p
		end

		it("counts guests on their way as places taken while nothing sells (the old line)", function()
			local state = GuestQueue.new()
			local p = params({ walkInSeconds = 12, maxWaiting = 3 })
			expect(#GuestQueue.tick(state, 12, p).arrived).toBe(3)
			expect(GuestQueue.readyCount(state)).toBe(0)
			expect(GuestQueue.tick(state, 4, p).turnedAway).toBe(1)
		end)
		it("lets as many more set off as the booth sells during a walk in", function()
			local state = busyLine()
			expect(ids(state.waiting)).toEqual({ 3, 4, 5 })
			expect(GuestQueue.readyCount(state)).toBe(0)
			-- 14 s, nothing more sold: every place they can count on is spoken for
			local result =
				GuestQueue.tick(state, 2, params({ walkInSeconds = 6, maxWaiting = 2, arrivalSeconds = 1 }))
			expect(#result.arrived).toBe(0)
			expect(result.turnedAway).toBe(2)
		end)
		it("gives guests on their way only the line's places while the booth can't sell", function()
			local state = GuestQueue.new()
			local p = params({ walkInSeconds = 6, maxWaiting = 2, arrivalSeconds = 1 })
			GuestQueue.tick(state, 2, p)
			GuestQueue.tick(state, 6, p)
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.sellTicket(state, POPCORN)
			p.canSell = false -- SOLD OUT
			expect(#GuestQueue.tick(state, 4, p).arrived).toBe(2)
		end)
		it("keeps the street, not the line, full for a booth that sells as fast as guests come", function()
			-- A guest every 2 s, a 12 s walk in, a 2-place line, a sale as soon
			-- as a guest is in. Once it has run 2 minutes: every guest gets in,
			-- six on their way, never more than one at the booth. (Today's line
			-- let in 9 a minute of the 30 here: 2 places, both on the street.)
			local state = GuestQueue.new()
			local p = params({ walkInSeconds = 12, maxWaiting = 2, arrivalSeconds = 2 })
			local arrived, away, walkedAway, sold, mostOnWay, mostAtBooth = 0, 0, 0, 0, 0, 0
			for step = 1, 480 do
				local result = GuestQueue.tick(state, 0.5, p)
				local counting = step > 240
				if counting then
					arrived += #result.arrived
					away += result.turnedAway
					walkedAway += #result.walkedAway
					mostOnWay = math.max(mostOnWay, #state.waiting - GuestQueue.readyCount(state))
					mostAtBooth = math.max(mostAtBooth, GuestQueue.readyCount(state))
				end
				while GuestQueue.sellTicket(state, POPCORN) do
					sold += if counting then 1 else 0
				end
			end
			expect(arrived).toBe(60)
			expect(sold).toBe(60)
			expect(away).toBe(0)
			expect(walkedAway).toBe(0)
			expect(mostOnWay).toBe(6)
			expect(mostAtBooth).toBe(1)
		end)
		it("sends a guest who walks in to a full line away again", function()
			local state, p = busyLine()
			local result = GuestQueue.tick(state, 6, p) -- they walk in at 15, 16 and 17
			expect(ids(result.walkedAway)).toEqual({ 5 })
			expect(ids(state.waiting)).toEqual({ 3, 4 })
			expect(GuestQueue.readyCount(state)).toBe(2)
			expect(state.nextId).toBe(6) -- and nobody new set off meanwhile
		end)
		it("never sends a star away: it had its banner and red carpet", function()
			local state, p = busyLine({ [5] = true })
			local result = GuestQueue.tick(state, 6, p)
			expect(#result.walkedAway).toBe(0)
			expect(ids(state.waiting)).toEqual({ 3, 4, 5 })
			expect(GuestQueue.readyCount(state)).toBe(3)
		end)
		it("keeps no more than the street limit on their way", function()
			local state = GuestQueue.new()
			local p = params({ walkInSeconds = 30, maxWaiting = 12, streetMax = 5, arrivalSeconds = 1 })
			expect(#GuestQueue.tick(state, 10, p).arrived).toBe(5)
			expect(#state.waiting).toBe(5)
			expect(GuestQueue.tick(state, 3, p).turnedAway).toBe(3) -- full: they come and walk away
		end)
		it("learns how long the walk in takes from the tickets it sells", function()
			local state = GuestQueue.new()
			local slow = params({ walkInSeconds = 6, arrivalSeconds = 100 })
			GuestQueue.tick(state, 100, slow) -- arrived at 100: in at 106
			GuestQueue.holdFor(state, state.waiting[1], 16) -- drawn walking a long way: in at 116
			GuestQueue.tick(state, 16, slow)
			GuestQueue.sellTicket(state, POPCORN)
			expect(state.walkSeconds).toBe(16)
			-- the sale counts for two walks of 16 s, not of 6 s
			GuestQueue.tick(state, 31, slow)
			expect(#state.sales).toBe(1)
			GuestQueue.tick(state, 1, slow)
			expect(#state.sales).toBe(0)
		end)
		it("keeps the old line without a walk in: a sale frees only its own place", function()
			local state = GuestQueue.new()
			local p = params({ maxWaiting = 2, arrivalSeconds = 1 })
			GuestQueue.tick(state, 2, p)
			GuestQueue.sellTicket(state, POPCORN)
			GuestQueue.sellTicket(state, POPCORN)
			expect(#GuestQueue.tick(state, 5, p).arrived).toBe(2)
			expect(#state.waiting).toBe(2)
			expect(state.walkSeconds).toBe(0)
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

	describe("a star on the red carpet (D-103)", function()
		it("takes no place in the line, on the street or at the booth", function()
			local full = params({ arrivalSeconds = 1, walkInSeconds = 1, maxWaiting = 2, streetMax = 2 })
			local plain, starred = GuestQueue.new(), GuestQueue.new()
			local star = GuestQueue.walkAside(starred, "Legendary", "GluGluTricheco")
			expect(star.aside).toBe(true)
			expect(star.species).toBe("GluGluTricheco")
			for _ = 1, 20 do
				local a = GuestQueue.tick(plain, 0.5, full)
				local b = GuestQueue.tick(starred, 0.5, full)
				expect(#b.arrived).toBe(#a.arrived)
				expect(b.turnedAway).toBe(a.turnedAway)
				expect(#b.walkedAway).toBe(#a.walkedAway)
			end
			expect(GuestQueue.readyCount(starred)).toBe(GuestQueue.readyCount(plain))
			expect(#starred.waiting).toBe(#plain.waiting + 1)
		end)

		it("holds nobody up: the booth sells past it", function()
			local state = GuestQueue.new()
			local star = GuestQueue.walkAside(state, "Legendary", nil)
			expect(GuestQueue.nextToBuy(state)).toBeNil()
			expect(GuestQueue.sellTicket(state, POPCORN)).toBeNil()
			local person = GuestQueue.addGuest(state, "Common")
			expect(GuestQueue.nextToBuy(state)).toBe(person)
			expect(GuestQueue.sellTicket(state, POPCORN)).toBe(person)
			expect(ids(state.waiting)).toEqual({ star.id })
		end)

		it("isn't sent away when the player builds into the line", function()
			local state = GuestQueue.new()
			local star = GuestQueue.walkAside(state, "Legendary", nil)
			GuestQueue.addGuest(state, "Common")
			expect(#GuestQueue.trimWaiting(state, 0)).toBe(1)
			expect(ids(state.waiting)).toEqual({ star.id })
		end)

		it("walks up to the end of the line afterwards, and buys its ticket there", function()
			local state = GuestQueue.new()
			local star = GuestQueue.walkAside(state, "Legendary", nil)
			local first = GuestQueue.addGuest(state, "Common")
			local second = GuestQueue.addGuest(state, "Common")
			expect(GuestQueue.comeBack(state, star.id, 3)).toBe(true)
			expect(GuestQueue.comeBack(state, star.id, 3)).toBe(false)
			expect(ids(state.waiting)).toEqual({ first.id, second.id, star.id })
			expect(GuestQueue.isReady(state, star)).toBe(false)
			GuestQueue.tick(
				state,
				3,
				params({
					arrivalSeconds = 1000,
					maxWaiting = 2,
					stays = function()
						return true
					end,
				})
			)
			expect(GuestQueue.isReady(state, star)).toBe(true)
			for _, guest in { first, second, star } do
				expect(GuestQueue.sellTicket(state, POPCORN)).toBe(guest)
			end
			-- Its stop isn't part of how long guests walk in (D-070).
			expect(state.walkSeconds).toBe(0)
		end)

		it("comes to a full line too, and stays in it", function()
			local state = GuestQueue.new()
			local function isStar(guest: GuestQueue.Guest): boolean
				return guest.rarity == "Legendary"
			end
			local full = params({ maxWaiting = 2, walkInSeconds = 5, stays = isStar })
			for _ = 1, 10 do
				GuestQueue.tick(state, 4, full)
			end
			expect(GuestQueue.readyCount(state)).toBe(2)
			local star = GuestQueue.walkAside(state, "Legendary", nil)
			expect(GuestQueue.comeBack(state, star.id, 5)).toBe(true)
			expect(#GuestQueue.tick(state, 5, full).walkedAway).toBe(0)
			expect(GuestQueue.readyCount(state)).toBe(3)
			expect(table.find(state.waiting, star) ~= nil).toBe(true)
		end)

		it("comes back only if it is aside", function()
			local state = GuestQueue.new()
			local person = GuestQueue.addGuest(state, "Common")
			expect(GuestQueue.comeBack(state, person.id, 3)).toBe(false)
			expect(GuestQueue.comeBack(state, 99, 3)).toBe(false)
			expect(GuestQueue.isReady(state, person)).toBe(true)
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
