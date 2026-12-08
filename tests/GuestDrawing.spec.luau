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

	describe("whoFades: making room at the limit", function()
		local NOW = 1000 -- well after every `since` below: they have all sat a while
		local function g(
			id: number,
			role: GuestDrawing.Role,
			since: number?,
			star: boolean?
		): GuestDrawing.Drawn
			return { id = id, role = role, since = since or 0, star = star == true }
		end
		it("picks the guest who set off home first, before anyone at a seat", function()
			local drawn = { g(1, "seat", 1), g(2, "out", 30), g(3, "out", 20), g(4, "line") }
			expect(GuestDrawing.whoFades(drawn, NOW)).toBe(3)
		end)
		it(
			"with nobody going home, picks the first to their seat while more sit than stand in line",
			function()
				local drawn =
					{ g(1, "seat", 50), g(2, "seat", 10), g(3, "seat", 30), g(4, "line"), g(5, "line") }
				expect(GuestDrawing.whoFades(drawn, NOW)).toBe(2)
			end
		)
		it("leaves the seats alone once the lines hold as many", function()
			local drawn = { g(1, "seat", 10), g(2, "seat", 20), g(3, "line"), g(4, "line") }
			expect(GuestDrawing.whoFades(drawn, NOW)).toBeNil()
			table.insert(drawn, g(5, "line"))
			expect(GuestDrawing.whoFades(drawn, NOW)).toBeNil()
		end)
		it("never fades a star, though it counts at the seats", function()
			local drawn = { g(1, "seat", 5, true), g(2, "seat", 40), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, NOW)).toBe(2)
			expect(GuestDrawing.whoFades({ g(1, "seat", 5, true), g(3, "other") }, NOW)).toBeNil()
		end)
		it("never picks a guest still walking in, or on the way to the exit", function()
			expect(GuestDrawing.whoFades({ g(1, "other", 1), g(2, "other", 2) }, NOW)).toBeNil()
			expect(GuestDrawing.whoFades({}, NOW)).toBeNil()
		end)
		it("a busy cinema evens out: the rooms give way until the lines hold as many", function()
			-- 20 drawn: 12 at seats, 2 in the lines, 6 walking in. Each guest
			-- who comes in takes the place of the first at a seat, and joins
			-- the line, until both hold 7.
			local drawn: { GuestDrawing.Drawn } = {}
			for id = 1, 12 do
				table.insert(drawn, g(id, "seat", id))
			end
			for id = 13, 14 do
				table.insert(drawn, g(id, "line"))
			end
			for id = 15, 20 do
				table.insert(drawn, g(id, "other"))
			end
			local faded = 0
			while true do
				local id = GuestDrawing.whoFades(drawn, NOW)
				if id == nil then
					break
				end
				faded += 1
				for _, guest in drawn do
					if guest.id == id then
						guest.role = "line" -- gone, and the newcomer drawn in their place joins the line
						guest.id += 100
					end
				end
			end
			expect(faded).toBe(5)
		end)
		it("lets a guest sit a while first: nobody fades from a seat sooner", function()
			local wait = GuestDrawing.SEAT_MIN_SECONDS
			local drawn = { g(1, "seat", 100), g(2, "seat", 105), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, 100 + wait - 0.5)).toBeNil()
			expect(GuestDrawing.whoFades(drawn, 100 + wait)).toBe(1)
		end)
		it("doesn't hold back a guest on the way home", function()
			local drawn = { g(1, "seat", 100), g(2, "out", 109), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, 110)).toBe(2)
		end)
		it("at a top Cashier's pace, every guest who fades from a seat had sat a while", function()
			-- A guest comes every 1.2 s and needs a place. Each newcomer is in
			-- the line for 4 s, then at their seat; 20 drawn, all seated at first.
			local wait = GuestDrawing.SEAT_MIN_SECONDS
			local drawn: { GuestDrawing.Drawn } = {}
			local joined: { [number]: number } = {}
			for id = 1, 20 do
				table.insert(drawn, g(id, "seat", -id))
			end
			local nextId, now, shortest, faded, unseen = 21, 0, math.huge, 0, 0
			for _ = 1, 500 do
				now += 1.2
				for _, guest in drawn do
					if guest.role == "line" and now - joined[guest.id] >= 4 then
						guest.role, guest.since = "seat", now
					end
				end
				local id = GuestDrawing.whoFades(drawn, now)
				if id == nil then
					unseen += 1
					continue
				end
				for _, guest in drawn do
					if guest.id == id then
						shortest = math.min(shortest, now - guest.since)
						faded += 1
						guest.id, guest.role, guest.since = nextId, "line", 0
						joined[nextId] = now
						nextId += 1
					end
				end
			end
			expect(shortest >= wait).toBe(true)
			expect(faded > 0 and unseen > 0).toBe(true) -- some come in, some stay unseen
		end)
	end)

	describe("drawPasserby", function()
		local ROOM = GuestDrawing.PASSERBY_ROOM
		it("draws one while the plot has places to spare", function()
			expect(GuestDrawing.drawPasserby(0, 0, 20)).toBe(true)
			expect(GuestDrawing.drawPasserby(20 - ROOM - 1, 0, 20)).toBe(true)
		end)
		it("leaves the last places for guests who come in", function()
			expect(GuestDrawing.drawPasserby(20 - ROOM, 0, 20)).toBe(false)
			expect(GuestDrawing.drawPasserby(20, 0, 20)).toBe(false)
		end)
		it("shows only so many at once", function()
			expect(GuestDrawing.drawPasserby(5, GuestDrawing.PASSERBY_MAX, 20)).toBe(false)
		end)
	end)

	describe("standIn", function()
		local function stand(id: number, standing: boolean, look: string): GuestDrawing.Stand
			return { id = id, standing = standing, look = look }
		end
		it("picks the first person you see in the line who looks the same", function()
			local line = { stand(4, false, "Common"), stand(5, true, "Common"), stand(6, true, "Common") }
			expect(GuestDrawing.standIn(line, "Common")).toBe(5)
		end)
		it("skips the unseen, those still walking in, and other tiers", function()
			local line = { stand(4, false, "Common"), stand(5, true, "Legendary"), stand(6, true, "Common") }
			expect(GuestDrawing.standIn(line, "Common")).toBe(6)
		end)
		it("in the snack line, only someone waiting for the same order", function()
			local line = { stand(7, true, "Common|HotDog"), stand(8, true, "Common|Popcorn,Soda") }
			expect(GuestDrawing.standIn(line, "Common|Popcorn,Soda")).toBe(8)
			expect(GuestDrawing.standIn(line, "Common|Nachos")).toBeNil()
		end)
		it("finds nobody in an empty or unseen line", function()
			expect(GuestDrawing.standIn({}, "Common")).toBeNil()
			expect(GuestDrawing.standIn({ stand(1, false, "Common") }, "Common")).toBeNil()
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
