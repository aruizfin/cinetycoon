--!strict
local TestKit = require("./TestKit")
local FilmLoop = require("../src/shared/Logic/FilmLoop")

-- The game's numbers (Config): 75 s shows, staggered by slot, 4 minutes
-- before a film comes back.
local CYCLE = 75
local STAGGER = { 0, 0.5, 0.25, 0.75 }
local COMEBACK = 240

local function films(count: number): { string }
	local list = {}
	for index = 1, count do
		table.insert(list, `Film {index}`)
	end
	return list
end

local function rules(titles: { string }): FilmLoop.Rules
	return { titles = titles, stagger = STAGGER, comeback = COMEBACK }
end

local function all(titles: { string }): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for _, title in titles do
		owned[title] = true
	end
	return owned
end

local function epochOf(slot: number): number
	return STAGGER[(slot - 1) % #STAGGER + 1] * CYCLE
end

type Show = { slot: number, show: number, at: number, title: string, premiere: boolean }

-- Runs a cinema opened at t = 0 the way Systems/Shows does: each screen
-- (by slot, from `from[slot]` seconds) picks its shows in the order they
-- open, from `firstShow` (or the show on when it was put down) to `last`
-- seconds. `won` gives films won at times (seconds); they premiere.
local function run(
	titles: { string },
	owned: { [string]: boolean },
	slots: { number },
	last: number,
	won: { { at: number, title: string } }?,
	from: { [number]: number }?
): { Show }
	local state = FilmLoop.new()
	local ruleSet = rules(titles)
	local queue: { { at: number, slot: number, show: number } } = {}
	for _, slot in slots do
		local start = if from then from[slot] or 0 else 0
		local first = math.floor((start - epochOf(slot)) / CYCLE)
		local show = first
		while epochOf(slot) + show * CYCLE < last do
			table.insert(
				queue,
				{ at = math.max(start, epochOf(slot) + show * CYCLE - 5), slot = slot, show = show }
			)
			show += 1
		end
	end
	table.sort(queue, function(a, b)
		return if a.at == b.at then a.slot < b.slot else a.at < b.at
	end)
	local wins = if won then table.clone(won) else {}
	local shows: { Show } = {}
	for _, entry in queue do
		while #wins > 0 and wins[1].at < entry.at do
			local film = table.remove(wins, 1) :: { at: number, title: string }
			owned[film.title] = true
			FilmLoop.premiere(state, film.title)
		end
		local startsAt = epochOf(entry.slot) + entry.show * CYCLE
		local pick =
			FilmLoop.pick(state, ruleSet, owned, entry.slot * 10, entry.slot, entry.show, startsAt, entry.at)
		table.insert(shows, {
			slot = entry.slot,
			show = entry.show,
			at = startsAt,
			title = pick.title,
			premiere = pick.premiere,
		})
	end
	return shows
end

-- The soonest a film starts on one screen after it started on another.
local function soonestAcross(shows: { Show }): number
	local soonest = math.huge
	for _, a in shows do
		for _, b in shows do
			if a.slot ~= b.slot and a.title == b.title then
				soonest = math.min(soonest, math.abs(a.at - b.at))
			end
		end
	end
	return soonest
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("owning films (rule 1)", function()
		it("owns the opening reel, the films won and the films of goals done", function()
			local titles = { "A", "B", "C", "D", "E" }
			local owned = FilmLoop.owned(titles, { "A", "B" }, { "D" }, { "E", "B" })
			expect(owned).toEqual({ A = true, B = true, D = true, E = true })
			expect(FilmLoop.count(titles, owned)).toBe(4)
		end)

		it("cleans a saved list: known titles only, each once, in the list's order", function()
			local titles = { "A", "B", "C" }
			expect(FilmLoop.clean({ "C", "A", "C", 7, "Gone" }, titles)).toEqual({ "A", "C" })
			expect(FilmLoop.clean("junk", titles)).toEqual({})
			expect(FilmLoop.clean(nil, titles)).toEqual({})
		end)

		it("ignores titles the game doesn't have", function()
			local owned = FilmLoop.owned({ "A", "B" }, { "A" }, { "Gone", "B" }, { "Nope" })
			expect(owned).toEqual({ A = true, B = true })
			expect(FilmLoop.count({ "A", "B" }, owned)).toBe(2)
		end)
	end)

	describe("where each screen starts (rule 3)", function()
		it("starts each screen its share of a show of the way round the list", function()
			expect(FilmLoop.offset(STAGGER, 14, 1)).toBe(0)
			expect(FilmLoop.offset(STAGGER, 14, 2)).toBe(7)
			expect(FilmLoop.offset(STAGGER, 14, 3)).toBe(11)
			expect(FilmLoop.offset(STAGGER, 14, 4)).toBe(4)
			expect(FilmLoop.offset(STAGGER, 0, 2)).toBe(0)
			expect(FilmLoop.offset({}, 14, 2)).toBe(0)
			-- Old and new films take turns (D-073): the 1st and 2nd screens'
			-- shows play one of each.
			for show = 0, 13 do
				local first = FilmLoop.offset(STAGGER, 14, 1) + show
				local second = FilmLoop.offset(STAGGER, 14, 2) + show
				expect((first - second) % 2).toBe(1)
			end
		end)

		it("plays every film of a save that owns them all just as before D-083 (PR 82)", function()
			local titles = films(14)
			local shows = run(titles, all(titles), { 1, 2, 3, 4 }, 60 * 60)
			for _, entry in shows do
				local expected = titles[(entry.show + FilmLoop.offset(STAGGER, 14, entry.slot)) % 14 + 1]
				expect(entry.title).toBe(expected)
				expect(entry.premiere).toBe(false)
			end
			-- The spreads PR 82 measured: 8 minutes with 2 screens, 4 with 3 or 4.
			expect(soonestAcross(run(titles, all(titles), { 1, 2 }, 60 * 60))).toBe(487.5)
			expect(soonestAcross(run(titles, all(titles), { 1, 2, 3 }, 60 * 60))).toBe(243.75)
			expect(soonestAcross(shows)).toBe(243.75)
		end)

		it("loops over only the films the cinema owns, in the list's order", function()
			local titles = films(6)
			local owned = { ["Film 2"] = true, ["Film 4"] = true, ["Film 5"] = true }
			local shows = run(titles, owned, { 1 }, 7 * CYCLE)
			local seen = {}
			for _, entry in shows do
				table.insert(seen, entry.title)
			end
			expect(seen).toEqual({ "Film 2", "Film 4", "Film 5", "Film 2", "Film 4", "Film 5", "Film 2" })
		end)

		it("starts a screen put down later at its place in the loop", function()
			local titles = films(14)
			-- The 2nd screen comes 20 minutes in: its first show plays what
			-- PR 82's list gave that show.
			local shows = run(titles, all(titles), { 1, 2 }, 30 * 60, nil, { [2] = 20 * 60 })
			local firstOfTwo: Show? = nil
			for _, entry in shows do
				if entry.slot == 2 then
					firstOfTwo = entry
					break
				end
			end
			assert(firstOfTwo, "the 2nd screen played nothing")
			expect(firstOfTwo.title).toBe(titles[(firstOfTwo.show + 7) % 14 + 1])
		end)
	end)

	describe("premieres (rule 2)", function()
		it("plays a film just won next, as a premiere, on the first screen to pick", function()
			local titles = films(8)
			local owned = { ["Film 1"] = true, ["Film 2"] = true, ["Film 3"] = true, ["Film 4"] = true }
			-- Won 100 s in: show 1 (75-150 s) was picked at 70 s, so show 2 premieres it.
			local shows = run(titles, owned, { 1 }, 10 * CYCLE, { { at = 100, title = "Film 7" } })
			expect(shows[2].title).toBe("Film 2")
			expect(shows[3].title).toBe("Film 7")
			expect(shows[3].premiere).toBe(true)
			-- Then the loop goes on where it was, and the film joins it.
			expect(shows[4].title).toBe("Film 3")
			expect(shows[4].premiere).toBe(false)
			local count = 0
			for _, entry in shows do
				if entry.premiere then
					count += 1
				end
			end
			expect(count).toBe(1)
		end)

		it("never premieres on a show already on (a screen just put down)", function()
			local state = FilmLoop.new()
			local titles = films(6)
			local owned = all(titles)
			FilmLoop.premiere(state, "Film 6")
			-- A new screen's first show began 20 s ago: it plays its loop's film.
			local late = FilmLoop.pick(state, rules(titles), owned, 2, 2, 3, 262.5, 282.5)
			expect(late.premiere).toBe(false)
			-- Its next show, picked before its doors open, premieres it.
			local next = FilmLoop.pick(state, rules(titles), owned, 2, 2, 4, 337.5, 332.5)
			expect({ next.title, next.premiere }).toEqual({ "Film 6", true })
		end)

		it("still premieres when the pick comes a moment late (a slow server, /skip)", function()
			local state = FilmLoop.new()
			local titles = films(6)
			local owned = all(titles)
			FilmLoop.premiere(state, "Film 6")
			FilmLoop.premiere(state, "Film 5")
			-- The doors opened 1.5 s ago: the show still takes the premiere.
			local late = FilmLoop.pick(state, rules(titles), owned, 1, 1, 2, 150, 151.5)
			expect({ late.title, late.premiere }).toEqual({ "Film 6", true })
			-- 3 s ago on the other screen: too late, that one waits.
			local tooLate = FilmLoop.pick(state, rules(titles), owned, 2, 2, 2, 187.5, 190.5)
			expect(tooLate.premiere).toBe(false)
			expect(state.premieres).toEqual({ "Film 5" })
		end)

		it("premieres on only one screen", function()
			local titles = films(14)
			local owned = all(titles)
			owned["Film 9"] = nil
			local shows = run(titles, owned, { 1, 2 }, 20 * 60, { { at = 300, title = "Film 9" } })
			local premieres = 0
			for _, entry in shows do
				if entry.premiere then
					premieres += 1
					expect(entry.title).toBe("Film 9")
				end
			end
			expect(premieres).toBe(1)
		end)

		it("queues films won together, one premiere each", function()
			local state = FilmLoop.new()
			local titles = films(6)
			local owned = all(titles)
			FilmLoop.premiere(state, "Film 5")
			FilmLoop.premiere(state, "Film 6")
			FilmLoop.premiere(state, "Film 5") -- won twice (a dev command): one premiere
			local first = FilmLoop.pick(state, rules(titles), owned, 1, 1, 0, 0, -5)
			local second = FilmLoop.pick(state, rules(titles), owned, 1, 1, 1, 75, 70)
			local third = FilmLoop.pick(state, rules(titles), owned, 1, 1, 2, 150, 145)
			expect({ first.title, first.premiere }).toEqual({ "Film 5", true })
			expect({ second.title, second.premiere }).toEqual({ "Film 6", true })
			expect(third.premiere).toBe(false)
		end)

		it("drops a queued film the cinema no longer owns", function()
			local state = FilmLoop.new()
			local titles = films(4)
			FilmLoop.premiere(state, "Film 4")
			local pick = FilmLoop.pick(state, rules(titles), { ["Film 1"] = true }, 1, 1, 0, 0, -5)
			expect({ pick.title, pick.premiere }).toEqual({ "Film 1", false })
		end)
	end)

	describe("comebacks (rule 4)", function()
		it("doesn't play a premiered film again when the loop gets to it soon after", function()
			local titles = films(8)
			local owned = { ["Film 1"] = true, ["Film 2"] = true, ["Film 3"] = true, ["Film 5"] = true }
			-- Film 4 is won at 10 s and premieres on show 1 (75 s); the loop
			-- would get to it at show 3 (225 s), 150 s later: it skips it.
			local shows = run(titles, owned, { 1 }, 12 * CYCLE, { { at = 10, title = "Film 4" } })
			local plays: { number } = {}
			for _, entry in shows do
				if entry.title == "Film 4" then
					table.insert(plays, entry.at)
				end
			end
			expect(plays[1]).toBe(75)
			for index = 2, #plays do
				expect(plays[index] - plays[index - 1] >= COMEBACK).toBe(true)
			end
		end)

		it("keeps two screens from playing one film close together", function()
			local titles = films(10)
			local shows = run(titles, all(titles), { 1, 2, 3 }, 40 * 60)
			expect(soonestAcross(shows) >= COMEBACK - CYCLE / 4).toBe(true)
			for _, entry in shows do
				for _, other in shows do
					if other ~= entry and other.title == entry.title and other.slot ~= entry.slot then
						expect(math.abs(other.at - entry.at) >= CYCLE).toBe(true)
					end
				end
			end
		end)

		it("plays a film anyway when every film it owns came on too recently", function()
			local titles = films(3)
			local shows = run(titles, all(titles), { 1, 2, 3, 4 }, 10 * 60)
			for _, entry in shows do
				expect(entry.title ~= "").toBe(true)
			end
		end)

		it("plays nothing in a cinema that owns no film", function()
			local pick = FilmLoop.pick(FilmLoop.new(), rules(films(3)), {}, 1, 1, 0, 0, -5)
			expect(pick.title).toBe("")
		end)
	end)

	describe("picks", function()
		it("never changes a pick once made", function()
			local state = FilmLoop.new()
			local titles = films(6)
			local owned = all(titles)
			local first = FilmLoop.pick(state, rules(titles), owned, 1, 1, 0, 0, -5)
			FilmLoop.premiere(state, "Film 6")
			local again = FilmLoop.pick(state, rules(titles), owned, 1, 1, 0, 0, -5)
			expect(again).toBe(first)
			expect(FilmLoop.pick(state, rules(titles), owned, 1, 1, 1, 75, 70).title).toBe("Film 6")
		end)

		it("forgets old picks and sold screens", function()
			local state = FilmLoop.new()
			local titles = films(6)
			local owned = all(titles)
			for show = 0, 5 do
				FilmLoop.pick(state, rules(titles), owned, 1, 1, show, show * CYCLE, show * CYCLE - 5)
			end
			FilmLoop.prune(state, 1, 5)
			local left = {}
			for show in state.screens[1].picks do
				table.insert(left, show)
			end
			table.sort(left)
			expect(left).toEqual({ 4, 5 })
			FilmLoop.forget(state, 1)
			expect(state.screens[1]).toBeNil()
			FilmLoop.prune(state, 7, 3) -- a screen it never saw: nothing happens
		end)
	end)

	describe("on the screen", function()
		it("puts a show's pick in the attribute of its parity", function()
			expect(FilmLoop.attributeFor(0)).toBe("ShowFilm0")
			expect(FilmLoop.attributeFor(7)).toBe("ShowFilm1")
			expect(FilmLoop.attributeFor(-1)).toBe("ShowFilm1")
			expect(FilmLoop.attributeFor(-2)).toBe("ShowFilm0")
		end)

		it("reads back what it wrote", function()
			local value =
				FilmLoop.encode({ show = -3, title = "One Adult, Please", premiere = true, startsAt = 0 })
			expect(value).toBe("-3|1|One Adult, Please")
			local show, title, premiere = FilmLoop.decode(value)
			expect({ show, title, premiere }).toEqual({ -3, "One Adult, Please", true })
			local plain =
				FilmLoop.encode({ show = 12, title = "Rex Can't Reach", premiere = false, startsAt = 0 })
			expect({ FilmLoop.decode(plain) }).toEqual({ 12, "Rex Can't Reach", false })
		end)

		it("gives a screen's film for the show on, and nothing it can't trust", function()
			local even = FilmLoop.encode({ show = 4, title = "Film A", premiere = false, startsAt = 0 })
			local odd = FilmLoop.encode({ show = 5, title = "Film B", premiere = true, startsAt = 0 })
			expect({ FilmLoop.titleOf(4, even, odd) }).toEqual({ "Film A", false })
			expect({ FilmLoop.titleOf(5, even, odd) }).toEqual({ "Film B", true })
			-- Show 6 isn't picked yet (its attribute still holds show 4).
			expect({ FilmLoop.titleOf(6, even, odd) }).toEqual({ nil, false })
			expect({ FilmLoop.titleOf(4, nil, nil) }).toEqual({ nil, false })
			expect({ FilmLoop.titleOf(4, 12, odd) }).toEqual({ nil, false })
			expect({ FilmLoop.titleOf(4, "4|2|Film A", odd) }).toEqual({ nil, false })
			expect({ FilmLoop.titleOf(4, "4|0|", odd) }).toEqual({ nil, false })
			expect({ FilmLoop.decode("nonsense") }).toEqual({ nil, nil, false })
		end)
	end)
end
