--!strict
local TestKit = require("./TestKit")
local TurnedAway = require("../src/shared/Logic/TurnedAway")

local TEXT = TurnedAway.TEXT

local function facts(overrides: { [string]: any }?): TurnedAway.Facts
	local base: TurnedAway.Facts = {
		soldOut = nil,
		lineMax = 12,
		queueMax = 12,
		cashierLevel = 0,
		cashierMaxLevel = 10,
		cleanerLevel = 0,
		cleanerMaxLevel = 10,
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

	describe("advice", function()
		it("asks for seats when there are none to sell", function()
			expect(TurnedAway.advice(facts({ soldOut = "noSeats" }))).toBe(TEXT.noSeats)
			expect(TurnedAway.advice(facts({ soldOut = "noSeats", lineMax = 0 }))).toBe(TEXT.noSeats)
		end)
		it("asks for room when the lobby leaves none for a line", function()
			expect(TurnedAway.advice(facts({ lineMax = 0 }))).toBe(TEXT.noRoom)
			expect(TurnedAway.advice(facts({ lineMax = 0, soldOut = "full" }))).toBe(TEXT.noRoom)
		end)
		it("asks for a longer line when every seat is taken and the lobby is cramped", function()
			expect(TurnedAway.advice(facts({ soldOut = "full", lineMax = 5 }))).toBe(TEXT.moreRoom)
		end)
		it("says nothing at a full house with a full-length line", function()
			expect(TurnedAway.advice(facts({ soldOut = "full" }))).toBeNil()
			expect(TurnedAway.advice(facts({ soldOut = "full", cashierLevel = 0 }))).toBeNil()
		end)
		it("asks to clean, or hire a Cleaner, when dirty seats stop sales (playtest finding 5)", function()
			expect(TurnedAway.advice(facts({ soldOut = "trash" }))).toBe(TEXT.clean)
			-- Whatever room the line has: cleaning, not a longer line, gets it moving.
			expect(TurnedAway.advice(facts({ soldOut = "trash", lineMax = 5 }))).toBe(TEXT.clean)
			-- A Cashier can't sell seats that are all held: it's still the trash.
			expect(TurnedAway.advice(facts({ soldOut = "trash", cashierLevel = 3 }))).toBe(TEXT.clean)
		end)
		it("asks to train a Cleaner who isn't at the top level yet", function()
			expect(TurnedAway.advice(facts({ soldOut = "trash", cleanerLevel = 1 }))).toBe(TEXT.trainCleaner)
			expect(TurnedAway.advice(facts({ soldOut = "trash", cleanerLevel = 9 }))).toBe(TEXT.trainCleaner)
		end)
		it("says nothing when a top Cleaner can't keep up, like a top Cashier", function()
			expect(TurnedAway.advice(facts({ soldOut = "trash", cleanerLevel = 10 }))).toBeNil()
			expect(TurnedAway.advice(facts({ soldOut = "trash", cleanerLevel = 10, lineMax = 5 }))).toBeNil()
		end)
		it("asks for room before anything else when there's none for a line", function()
			expect(TurnedAway.advice(facts({ lineMax = 0, soldOut = "trash" }))).toBe(TEXT.noRoom)
		end)
		it("leaves the Cleaner out when seats are free", function()
			expect(TurnedAway.advice(facts({ cleanerLevel = 0 }))).toBe(TEXT.hire)
			expect(TurnedAway.advice(facts({ cleanerLevel = 0, cashierLevel = 10 }))).toBeNil()
		end)
		it("asks to sell or hire a Cashier when seats are free and nobody keeps up", function()
			expect(TurnedAway.advice(facts())).toBe(TEXT.hire)
			expect(TurnedAway.advice(facts({ lineMax = 5 }))).toBe(TEXT.hire)
		end)
		it("asks to train a Cashier who isn't at the top level yet", function()
			expect(TurnedAway.advice(facts({ cashierLevel = 1 }))).toBe(TEXT.train)
			expect(TurnedAway.advice(facts({ cashierLevel = 9 }))).toBe(TEXT.train)
		end)
		it("says nothing when a top Cashier sells as fast as a booth can", function()
			expect(TurnedAway.advice(facts({ cashierLevel = 10 }))).toBeNil()
			expect(TurnedAway.advice(facts({ cashierLevel = 10, lineMax = 5 }))).toBeNil()
		end)
		it("keeps every text short enough for a phone toast", function()
			for _, text in TEXT do
				expect(#text <= 80).toBe(true)
			end
		end)
		it("sends them under one topic the guide can keep quiet", function()
			expect(TurnedAway.TOPIC).toBe("turnedAway")
		end)
	end)

	describe("count", function()
		it("waits for a few guests before telling", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 1, 0, TEXT.hire)).toBeNil()
			expect(TurnedAway.count(tally, 1, 5, TEXT.hire)).toBeNil()
			expect(TurnedAway.count(tally, 1, 10, TEXT.hire)).toBe(TEXT.hire)
		end)
		it("tells at most once every NOTICE_SECONDS", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 5, 100, TEXT.hire)).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 5, 100 + TurnedAway.NOTICE_SECONDS - 1, TEXT.hire)).toBeNil()
			expect(TurnedAway.count(tally, 1, 100 + TurnedAway.NOTICE_SECONDS, TEXT.train)).toBe(TEXT.train)
		end)
		it("starts counting again after a notice", function()
			local tally = TurnedAway.newTally()
			TurnedAway.count(tally, 3, 0, TEXT.hire)
			expect(tally.away).toBe(0)
			expect(TurnedAway.count(tally, 2, 500, TEXT.hire)).toBeNil()
			expect(TurnedAway.count(tally, 1, 501, TEXT.hire)).toBe(TEXT.hire)
		end)
		it("keeps counting, silently, while there's nothing to do", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 10, 0, nil)).toBeNil()
			expect(tally.away).toBe(10)
			expect(TurnedAway.count(tally, 1, 1, TEXT.moreRoom)).toBe(TEXT.moreRoom)
		end)
	end)
end
