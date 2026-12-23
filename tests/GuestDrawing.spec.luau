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
		local NOW = 1000 -- well after every `since` below: they have all sat (or waited) a while
		local SEAT_MIN = GuestDrawing.SEAT_MIN_SECONDS
		local WAIT_MIN = GuestDrawing.WAIT_MIN_SECONDS
		local function g(
			id: number,
			role: GuestDrawing.Role,
			since: number?,
			star: boolean?
		): GuestDrawing.Drawn
			return { id = id, role = role, since = since or 0, star = star == true }
		end
		it("picks the guest who set off home first, before anyone at a seat: they fade out", function()
			local drawn = { g(1, "sit", 1), g(2, "out", 30), g(3, "out", 20), g(4, "line"), g(5, "wait", 1) }
			local id, how = GuestDrawing.whoFades(drawn, NOW)
			expect(id).toBe(3)
			expect(how).toBe("fade")
		end)
		it("with nobody going home, the first to sit down stays on their seat as a figure", function()
			local drawn = { g(1, "sit", 50), g(2, "sit", 10), g(3, "sit", 30), g(4, "line"), g(5, "line") }
			local id, how = GuestDrawing.whoFades(drawn, NOW)
			expect(id).toBe(2)
			expect(how).toBe("figure")
		end)
		it("a guest who has sat a while goes before anyone waiting by a seat: the room keeps them", function()
			local drawn = { g(1, "sit", 10), g(2, "wait", 60), g(3, "wait", 40), g(4, "line") }
			local id, how = GuestDrawing.whoFades(drawn, NOW)
			expect(id).toBe(1)
			expect(how).toBe("figure")
		end)
		it("with nobody sat long enough, the guest who has waited longest by their seat fades out", function()
			local drawn = { g(1, "sit", NOW - 5), g(2, "wait", 60), g(3, "wait", 40), g(4, "line") }
			local id, how = GuestDrawing.whoFades(drawn, NOW)
			expect(id).toBe(3)
			expect(how).toBe("fade")
		end)
		it("gives a guest who just got to their seat a moment: it may be theirs at once", function()
			local drawn = { g(1, "wait", 100), g(2, "sit", 105), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, 100 + WAIT_MIN - 0.1)).toBeNil()
			expect(GuestDrawing.whoFades(drawn, 100 + WAIT_MIN)).toBe(1)
		end)
		it("never fades a guest on the way to their seat, though they count there", function()
			expect(GuestDrawing.whoFades({ g(1, "seat", 1), g(2, "seat", 2), g(3, "line") }, NOW)).toBeNil()
			local drawn = { g(1, "seat"), g(2, "seat"), g(3, "sit", 1), g(4, "line"), g(5, "line") }
			expect(GuestDrawing.whoFades(drawn, NOW)).toBe(3)
		end)
		it("a guest who has sat a while makes room as a figure even when the lines hold as many", function()
			local drawn = { g(1, "sit", 10), g(2, "wait", 20), g(3, "line"), g(4, "line") }
			local id, how = GuestDrawing.whoFades(drawn, NOW)
			expect(id).toBe(1)
			expect(how).toBe("figure")
		end)
		it("leaves the guests by their seats alone once the lines hold as many", function()
			local drawn = { g(1, "sit", NOW - 5), g(2, "wait", 20), g(3, "line"), g(4, "line") }
			expect(GuestDrawing.whoFades(drawn, NOW)).toBeNil()
			table.insert(drawn, g(5, "line"))
			expect(GuestDrawing.whoFades(drawn, NOW)).toBeNil()
			expect(GuestDrawing.whoFades({ g(1, "wait", 20), g(2, "line") }, NOW)).toBeNil()
		end)
		it("never fades a star, though it counts at the seats", function()
			expect(GuestDrawing.whoFades({ g(1, "sit", 5, true), g(2, "sit", 40), g(3, "line") }, NOW)).toBe(
				2
			)
			expect(GuestDrawing.whoFades({ g(1, "wait", 5, true), g(2, "sit", 40), g(3, "line") }, NOW)).toBe(
				2
			)
			expect(GuestDrawing.whoFades({ g(1, "sit", 5, true), g(3, "other") }, NOW)).toBeNil()
		end)
		it("never picks a guest still walking in, or on the way to the exit", function()
			expect(GuestDrawing.whoFades({ g(1, "other", 1), g(2, "other", 2) }, NOW)).toBeNil()
			expect(GuestDrawing.whoFades({}, NOW)).toBeNil()
		end)
		it("a busy cinema: every guest who has sat a while makes room, and stays seated", function()
			-- 20 drawn: 12 sitting, 2 in the lines, 6 walking in. Each guest
			-- who comes in takes the place of the first to sit down, who stays
			-- on their seat as a figure, and joins the line: all 12 can.
			local drawn: { GuestDrawing.Drawn } = {}
			for id = 1, 12 do
				table.insert(drawn, g(id, "sit", id))
			end
			for id = 13, 14 do
				table.insert(drawn, g(id, "line"))
			end
			for id = 15, 20 do
				table.insert(drawn, g(id, "other"))
			end
			local faded, figures = 0, 0
			while true do
				local id, how = GuestDrawing.whoFades(drawn, NOW)
				if id == nil then
					break
				end
				faded += 1
				if how == "figure" then
					figures += 1
				end
				for _, guest in drawn do
					if guest.id == id then
						guest.role = "line" -- gone, and the newcomer drawn in their place joins the line
						guest.id += 100
					end
				end
			end
			expect(faded).toBe(12)
			expect(figures).toBe(12) -- nobody left a room
		end)
		it("lets a guest sit a while first, counted from sitting down", function()
			-- However long they walked and waited before: only the sitting counts.
			local drawn = { g(1, "sit", 100), g(2, "sit", 105), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, 100 + SEAT_MIN - 0.5)).toBeNil()
			expect(GuestDrawing.whoFades(drawn, 100 + SEAT_MIN)).toBe(1)
		end)
		it("doesn't hold back a guest on the way home", function()
			local drawn = { g(1, "sit", 100), g(2, "out", 109), g(3, "line") }
			expect(GuestDrawing.whoFades(drawn, 110)).toBe(2)
		end)
		it("at a top Cashier's pace, guests who have sat a while make room first, as figures", function()
			-- A guest comes every 1.2 s and needs a place. Shows run every 75 s:
			-- the doors are open 35 s, then a 40 s film. A newcomer stands in
			-- the line 4 s and walks to their seat 6 s; with the doors open
			-- they sit, else they wait by it for the next show. When a film
			-- ends its audience walks out (10 s inside, then 10 s down the
			-- street) and the guests waiting sit down.
			local CYCLE, OPEN, STEP = 75, 35, 1.2
			local LINE, WALK, OUT_WALK, STREET = 4, 6, 10, 10
			local function doorsOpen(at: number): boolean
				return at % CYCLE < OPEN
			end
			local drawn: { GuestDrawing.Drawn } = {}
			local nextId = 1
			local walkers, waiters, figures, unseen = 0, 0, 0, 0
			local shortestSit, waiterBeforeSitter, wrongWay = math.huge, 0, 0
			for step = 1, 2000 do
				local now = step * STEP
				local kept: { GuestDrawing.Drawn } = {}
				for _, guest in drawn do
					local age = now - guest.since
					if guest.role == "line" and age >= LINE then
						guest.role, guest.since = "seat", now
					elseif guest.role == "seat" and age >= WALK then
						guest.role, guest.since = if doorsOpen(now) then "sit" else "wait", now
					elseif guest.role == "other" and age >= OUT_WALK then
						guest.role, guest.since = "out", now
					elseif guest.role == "out" and age >= STREET then
						continue -- gone down the street
					end
					table.insert(kept, guest)
				end
				drawn = kept
				if math.floor(now / CYCLE) > math.floor((now - STEP) / CYCLE) then
					for _, guest in drawn do
						if guest.role == "sit" then
							guest.role, guest.since = "other", now -- their film is over
						elseif guest.role == "wait" then
							guest.role, guest.since = "sit", now -- and the next one starts
						end
					end
				end
				if #drawn < CAP then
					table.insert(drawn, g(nextId, "line", now))
					nextId += 1
					continue
				end
				local id, how = GuestDrawing.whoFades(drawn, now)
				if id == nil then
					unseen += 1
					continue
				end
				local readySitter = false
				for _, guest in drawn do
					if guest.role == "sit" and now - guest.since >= SEAT_MIN then
						readySitter = true
					end
				end
				for index, guest in drawn do
					if guest.id == id then
						if guest.role == "seat" then
							walkers += 1
						elseif guest.role == "wait" then
							waiters += 1
							if readySitter then
								waiterBeforeSitter += 1
							end
							if how ~= "fade" then
								wrongWay += 1
							end
						elseif guest.role == "sit" then
							figures += 1
							shortestSit = math.min(shortestSit, now - guest.since)
							if how ~= "figure" then
								wrongWay += 1
							end
						end
						drawn[index] = g(nextId, "line", now) -- the newcomer drawn in their place
						nextId += 1
						break
					end
				end
			end
			expect(walkers).toBe(0)
			expect(waiterBeforeSitter).toBe(0) -- nobody fades by a seat while someone could stay seated
			expect(wrongWay).toBe(0) -- sitters stay as figures, waiters fade
			expect(shortestSit >= SEAT_MIN).toBe(true)
			expect(figures > 0).toBe(true)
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
