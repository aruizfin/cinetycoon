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
			GuestQueue.sellTicket(state)
			expect(#GuestQueue.tick(state, 1, params({ maxWaiting = 5 })).arrived).toBe(0)
		end)
	end)

	describe("sellTicket", function()
		it("returns nil with nobody waiting", function()
			expect(GuestQueue.sellTicket(GuestQueue.new())).toBeNil()
		end)
		it("serves the front of the line first", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Legendary")
			local guest = GuestQueue.sellTicket(state)
			expect(guest and guest.id).toBe(1)
			expect(#state.waiting).toBe(1)
		end)
		it("turns the guest into a snack order stamped with the time", function()
			local state = GuestQueue.new()
			GuestQueue.tick(state, 10, params({ maxWaiting = 1 }))
			local guest = GuestQueue.sellTicket(state)
			expect(#state.snackOrders).toBe(1)
			expect(guest and guest.orderedAt).toBe(10)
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
			GuestQueue.sellTicket(state)
			GuestQueue.sellTicket(state)
			local served = GuestQueue.serveSnack(state)
			expect(served and served.id).toBe(1)
			expect(#state.snackOrders).toBe(1)
		end)
	end)

	describe("tick: snack patience", function()
		it("keeps orders younger than the patience", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.sellTicket(state)
			local result = GuestQueue.tick(state, 29, params())
			expect(#result.gaveUp).toBe(0)
			expect(#state.snackOrders).toBe(1)
		end)
		it("drops orders that waited too long and reports them", function()
			local state = GuestQueue.new()
			GuestQueue.addGuest(state, "Common")
			GuestQueue.addGuest(state, "Rare")
			GuestQueue.sellTicket(state)
			GuestQueue.tick(state, 10, params({ maxWaiting = 0 }))
			GuestQueue.sellTicket(state)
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
end
