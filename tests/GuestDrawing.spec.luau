--!strict
local TestKit = require("./TestKit")
local GuestDrawing = require("../src/shared/Logic/GuestDrawing")

local CAP = 20

local function street(walkedIn: boolean?): GuestDrawing.Candidate
	return { arrival = "street", walkedIn = walkedIn == true, star = false }
end

local function person(): GuestDrawing.InLine
	return { standing = true, front = 0, back = 0 }
end

local function unseen(): GuestDrawing.InLine
	return { standing = false, front = 0, back = 0 }
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("decide: a guest walking in from the street", function()
		it("is drawn as they arrive while the plot has room", function()
			expect(GuestDrawing.decide(street(), 0, CAP)).toEqual({ draw = true, makeRoom = false })
			expect(GuestDrawing.decide(street(), CAP - 1, CAP)).toEqual({ draw = true, makeRoom = false })
		end)
		it("at the limit, waits while the first guest on the way home fades out", function()
			expect(GuestDrawing.decide(street(), CAP, CAP)).toEqual({ draw = false, makeRoom = true })
			expect(GuestDrawing.decide(street(), CAP + 3, CAP)).toEqual({ draw = false, makeRoom = true })
		end)
		it("once their walk in is over, stays unseen: never pops in at the door", function()
			expect(GuestDrawing.decide(street(true), 0, CAP)).toEqual({ draw = false, makeRoom = false })
			expect(GuestDrawing.decide(street(true), CAP, CAP)).toEqual({ draw = false, makeRoom = false })
		end)
	end)

	describe("decide: a star", function()
		local star: GuestDrawing.Candidate = { arrival = "street", walkedIn = false, star = true }
		it("is drawn as it arrives, and past the limit too", function()
			expect(GuestDrawing.decide(star, 3, CAP)).toEqual({ draw = true, makeRoom = false })
			expect(GuestDrawing.decide(star, CAP, CAP)).toEqual({ draw = true, makeRoom = true })
			expect(GuestDrawing.decide(star, CAP + GuestDrawing.STAR_EXTRA - 1, CAP)).toEqual({
				draw = true,
				makeRoom = true,
			})
		end)
		it("waits only once STAR_EXTRA stars are past the limit", function()
			expect(GuestDrawing.decide(star, CAP + GuestDrawing.STAR_EXTRA, CAP)).toEqual({
				draw = false,
				makeRoom = true,
			})
		end)
		it("is drawn even after its walk in (it walks the whole way, late)", function()
			local late: GuestDrawing.Candidate = { arrival = "street", walkedIn = true, star = true }
			expect(GuestDrawing.decide(late, CAP - 5, CAP)).toEqual({ draw = true, makeRoom = false })
		end)
		it("from a dev command is drawn too", function()
			local dev: GuestDrawing.Candidate = { arrival = "door", walkedIn = true, star = true }
			expect(GuestDrawing.decide(dev, CAP, CAP)).toEqual({ draw = true, makeRoom = true })
		end)
	end)

	describe("decide: a guest added already in (dev commands)", function()
		local dev: GuestDrawing.Candidate = { arrival = "door", walkedIn = true, star = false }
		it("is drawn at the door while the plot has room", function()
			expect(GuestDrawing.decide(dev, CAP - 1, CAP)).toEqual({ draw = true, makeRoom = false })
		end)
		it("at the limit waits, and fades nobody out early", function()
			expect(GuestDrawing.decide(dev, CAP, CAP)).toEqual({ draw = false, makeRoom = false })
		end)
	end)

	describe("linePlaces", function()
		it("puts a line of people on spots 1, 2, 3", function()
			expect(GuestDrawing.linePlaces({ person(), person(), person() }, 3.5)).toEqual({ 1, 2, 3 })
		end)
		it("closes up round unseen guests: no gap at the front or in the middle", function()
			local spots = GuestDrawing.linePlaces({ unseen(), unseen(), person(), unseen(), person() }, 3.5)
			expect(spots).toEqual({ [3] = 1, [5] = 2 })
		end)
		it("gives guests still walking in no spot yet", function()
			local walking = unseen() -- drawn, but not standing in the line yet
			expect(GuestDrawing.linePlaces({ person(), walking, person() }, 3.5)).toEqual({ [1] = 1, [3] = 2 })
		end)
		it("moves the guests behind a creature back by the room it needs", function()
			local creature: GuestDrawing.InLine = { standing = true, front = 1.75, back = 0.7 }
			local spots = GuestDrawing.linePlaces({ person(), creature, person() }, 3.5)
			expect(spots[1]).toBe(1)
			expect(spots[2]).toBe(2.5) -- 1.75 studs of beak = half a spot further back
			expect(spots[3]).toBe(3 + (1.75 + 0.7) / 3.5)
		end)
		it("ignores the room an unseen creature would need", function()
			local hidden: GuestDrawing.InLine = { standing = false, front = 1.75, back = 0.7 }
			expect(GuestDrawing.linePlaces({ hidden, person() }, 3.5)).toEqual({ [2] = 1 })
		end)
		it("returns nothing for an empty or all-unseen line", function()
			expect(GuestDrawing.linePlaces({}, 3.5)).toEqual({})
			expect(GuestDrawing.linePlaces({ unseen(), unseen() }, 3.5)).toEqual({})
		end)
	end)
end
