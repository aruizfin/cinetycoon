--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local TurnedAway = require("../src/shared/Logic/TurnedAway")

local TEXT = TurnedAway.TEXT

-- Config uses Roblox types (Color3), so the Cleaner's seats a minute at each
-- level and a show's length are read from its text.
local CONFIG = fs.readFile("src/shared/Config.luau")
local SHOW_SECONDS = assert(tonumber(string.match(CONFIG, "SHOW_CYCLE_SECONDS = (%d+)")))
local CLEANS: { number } = {}
for rate in
	string.gmatch(
		assert(string.match(assert(string.match(CONFIG, "\n\tCleaner = (%b{})")), "rates = (%b{})")),
		"%d+"
	)
do
	table.insert(CLEANS, assert(tonumber(rate)))
end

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
		it("leaves the Cashier out while the line at the booth has room (D-070)", function()
			-- Guests still walking in from the street are no sign of a slow
			-- booth (Studio test of PR 67: "Train your Cashier" with 2 there).
			expect(TurnedAway.advice(facts({ cashierLevel = 8, waiting = 2 }))).toBeNil()
			expect(TurnedAway.advice(facts({ cashierLevel = 0, waiting = 11 }))).toBeNil()
			expect(TurnedAway.advice(facts({ cashierLevel = 8, waiting = 12 }))).toBe(TEXT.train)
			expect(TurnedAway.advice(facts({ cashierLevel = 0, waiting = 13 }))).toBe(TEXT.hire)
			expect(TurnedAway.advice(facts({ cashierLevel = 8, waiting = 5, lineMax = 5 }))).toBe(TEXT.train)
			-- Every seat taken: the line at the booth doesn't matter.
			expect(TurnedAway.advice(facts({ soldOut = "trash", waiting = 0 }))).toBe(TEXT.clean)
			expect(TurnedAway.advice(facts({ soldOut = "full", lineMax = 5, waiting = 0 }))).toBe(
				TEXT.moreRoom
			)
		end)
		-- Round 4, run 3 (2026-12-25): "Train your Cashier" beside the booth's
		-- own DIRTY SEATS sign, 54 to 59 of 96 seats dirty for 6 minutes.
		it("never names the Cashier while most of the seats are dirty", function()
			local dirty = { cashierLevel = 8, waiting = 12, mostlyDirty = true }
			local function with(cleanerLevel: number): TurnedAway.Facts
				local all = table.clone(dirty) :: { [string]: any }
				all.cleanerLevel = cleanerLevel
				return facts(all)
			end
			expect(TurnedAway.advice(with(7))).toBe(TEXT.trainCleaner)
			expect(TurnedAway.advice(with(0))).toBe(TEXT.clean)
			expect(TurnedAway.advice(with(10))).toBeNil() -- as good as it gets
			-- Nobody at the booth: selling still pays at once.
			expect(TurnedAway.advice(facts({ mostlyDirty = true, cleanerLevel = 2 }))).toBe(TEXT.hire)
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

	-- Round 4, run 2 (2026-12-25): 56 of 72 seats dirty with a level 3
	-- Cleaner, and no word until the line was full too.
	describe("behind", function()
		local function behind(toClean: number, level: number, seats: number?, mostly: boolean?): string?
			return TurnedAway.behind(
				toClean,
				seats or 96,
				CLEANS[level] or 0,
				level,
				#CLEANS,
				SHOW_SECONDS,
				mostly == true
			)
		end

		it("says so in numbers when the dirty seats take longer than a show to clean", function()
			expect(behind(56, 3, 72)).toBe("56 of your 72 seats are dirty! Train your Cleaner to keep up.")
			expect(behind(28, 3, 48)).toBe("28 of your 48 seats are dirty! Train your Cleaner to keep up.")
			expect(behind(27, 3)).toBeNil() -- 74 s: done before the next film ends
			expect(behind(12, 1)).toBeNil() -- the starter cinema, all of it
			expect(behind(0, 3)).toBeNil()
		end)

		it("never blames a Cleaner who keeps up, right after a full screen's film", function()
			-- From level 6, which keeps up with 2 full screens (D-068).
			for _, level in { 6, 7, 8, 9 } do
				expect(behind(24, level)).toBeNil()
			end
			expect(behind(24, 3)).toBeNil() -- one full screen: goal 12's level
			expect(behind(24, 1) ~= nil).toBe(true) -- why goal 12 asks for it (D-079)
		end)

		-- Round 4, run 3: 54 to 59 of 96 seats dirty with a level 7 Cleaner,
		-- whose pace on paper (58 a minute) needs less than a show for them.
		it("says so when most of the seats were dirty over a whole show, and still are", function()
			expect(behind(56, 7)).toBeNil()
			expect(behind(56, 7, 96, true)).toBe(
				"56 of your 96 seats are dirty! Train your Cleaner to keep up."
			)
			expect(behind(48, 7, 96, true)).toBeNil() -- half of them now: catching up
		end)

		it("says nothing with no Cleaner, or with one at the top level", function()
			expect(behind(96, 0)).toBeNil()
			expect(behind(96, 10)).toBeNil()
			expect(behind(96, 0, 96, true)).toBeNil()
			expect(behind(96, 10, 96, true)).toBeNil()
			expect(TurnedAway.behind(96, 96, 10, 10, 10, 75, false)).toBeNil()
		end)

		it("fits a phone toast at every level", function()
			for level = 1, #CLEANS - 1 do
				local text = behind(96, level, 96, true)
				expect(text ~= nil and #text <= 80).toBe(true)
			end
		end)
	end)

	describe("mostlyDirty", function()
		-- Seconds of `share` of 96 seats dirty, in BoxOffice's half second ticks.
		local function run(tally: TurnedAway.Tally, seconds: number, share: (at: number) -> number)
			for tick = 0, seconds * 2 - 1 do
				TurnedAway.countDirt(tally, 0.5, share(tick / 2) * 96, 96, SHOW_SECONDS)
			end
		end

		it("is the mean over a show, not this moment", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.mostlyDirty(tally)).toBe(false)
			run(tally, SHOW_SECONDS - 1, function()
				return 0.6
			end)
			expect(TurnedAway.mostlyDirty(tally)).toBe(false) -- not a whole show yet
			run(tally, 1, function()
				return 0.6
			end)
			expect(TurnedAway.mostlyDirty(tally)).toBe(true)
			run(tally, SHOW_SECONDS, function()
				return 0.4
			end)
			expect(TurnedAway.mostlyDirty(tally)).toBe(false)
		end)

		it("isn't fooled by one screen, dirty all over right after its film", function()
			-- 24 of 24 dirty as the film ends, cleaned at 22 a minute.
			local tally = TurnedAway.newTally()
			for _ = 1, 3 do
				run(tally, SHOW_SECONDS, function(at)
					return math.max(0, 1 - at * 22 / 60 / 24)
				end)
				expect(TurnedAway.mostlyDirty(tally)).toBe(false)
			end
		end)

		it("starts afresh when the owner trains or builds, and with no seats", function()
			local tally = TurnedAway.newTally()
			TurnedAway.watch(tally, 0, "Cleaner 7")
			run(tally, SHOW_SECONDS, function()
				return 0.9
			end)
			expect(TurnedAway.mostlyDirty(tally)).toBe(true)
			TurnedAway.watch(tally, 80, "Cleaner 8")
			expect(TurnedAway.mostlyDirty(tally)).toBe(false)
			TurnedAway.countDirt(tally, SHOW_SECONDS, 0, 0, SHOW_SECONDS)
			expect(TurnedAway.mostlyDirty(tally)).toBe(false)
		end)
	end)

	describe("fallingBehind", function()
		local LATE = "56 dirty seats! Train your Cleaner."

		it("shows it at once, without waiting for guests to walk away", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.fallingBehind(tally, 10, nil)).toBeNil()
			expect(TurnedAway.fallingBehind(tally, 10, LATE)).toBe(LATE)
			expect(TurnedAway.fallingBehind(tally, 10.5, LATE)).toBeNil() -- every tick asks
		end)

		it("keeps the quiet minute after a training", function()
			local tally = TurnedAway.newTally()
			TurnedAway.watch(tally, 0, "Cashier 2")
			TurnedAway.watch(tally, 100, "Cashier 8")
			expect(TurnedAway.fallingBehind(tally, 159, LATE)).toBeNil()
			expect(TurnedAway.fallingBehind(tally, 160, LATE)).toBe(LATE)
		end)

		it("counts as the train-your-Cleaner advice: twice in all until a change", function()
			local tally = TurnedAway.newTally()
			TurnedAway.watch(tally, 0, "s")
			expect(TurnedAway.fallingBehind(tally, 0, LATE)).toBe(LATE)
			expect(TurnedAway.count(tally, 5, 130, TEXT.trainCleaner, "s")).toBeNil() -- said 130 s ago
			expect(TurnedAway.count(tally, 0, 240, TEXT.trainCleaner, "s")).toBe(TEXT.trainCleaner)
			for minute = 5, 60 do
				expect(TurnedAway.fallingBehind(tally, minute * 60, `{minute} dirty seats!`)).toBeNil()
			end
			TurnedAway.watch(tally, 3700, "trained")
			expect(TurnedAway.fallingBehind(tally, 3760, LATE)).toBe(LATE)
		end)

		it("leaves 2 minutes after any other notice", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 3, 0, TEXT.train, "s")).toBe(TEXT.train)
			expect(TurnedAway.fallingBehind(tally, 119, LATE)).toBeNil()
			expect(TurnedAway.fallingBehind(tally, 120, LATE)).toBe(LATE)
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

	-- Playtest 2026-12-24, finding 2: the same notice about every 2 minutes
	-- all game, about 20 times.
	describe("repeats", function()
		local GAP = TurnedAway.NOTICE_SECONDS

		it("shows the same advice twice at most while nothing changes", function()
			expect(TurnedAway.REPEATS).toBe(2)
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 3, 0, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, 2 * GAP, TEXT.hire, "s")).toBe(TEXT.hire)
			for minute = 5, 60 do
				expect(TurnedAway.count(tally, 3, minute * 60, TEXT.hire, "s")).toBeNil()
			end
		end)
		it("waits twice as long before saying the same thing again", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 3, 0, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, GAP, TEXT.hire, "s")).toBeNil()
			expect(TurnedAway.count(tally, 3, 2 * GAP - 1, TEXT.hire, "s")).toBeNil()
			expect(TurnedAway.count(tally, 3, 2 * GAP, TEXT.hire, "s")).toBe(TEXT.hire)
		end)
		it("lets another advice through after the usual gap", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 3, 0, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, GAP, TEXT.clean, "s")).toBe(TEXT.clean)
			-- Each keeps its own count: going back and forth doesn't reset them.
			expect(TurnedAway.count(tally, 3, 2 * GAP, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, 3 * GAP, TEXT.clean, "s")).toBe(TEXT.clean)
			expect(TurnedAway.count(tally, 3, 10 * GAP, TEXT.hire, "s")).toBeNil()
			expect(TurnedAway.count(tally, 3, 11 * GAP, TEXT.clean, "s")).toBeNil()
		end)
		it("starts afresh when the owner hires, trains, names the cinema or makes room", function()
			local tally = TurnedAway.newTally()
			TurnedAway.count(tally, 3, 0, TEXT.hire, "before")
			TurnedAway.count(tally, 3, 2 * GAP, TEXT.hire, "before")
			expect(TurnedAway.count(tally, 3, 5 * GAP, TEXT.hire, "before")).toBeNil()
			-- The change: quiet for a minute, then it may show twice again.
			local changed = 5 * GAP + 1
			expect(TurnedAway.count(tally, 3, changed, TEXT.train, "after")).toBeNil()
			expect(TurnedAway.count(tally, 3, changed + TurnedAway.QUIET_SECONDS - 1, TEXT.train, "after")).toBeNil()
			expect(TurnedAway.count(tally, 3, changed + TurnedAway.QUIET_SECONDS, TEXT.train, "after")).toBe(
				TEXT.train
			)
		end)
		it("keeps quiet for a minute after a change, even with nothing to say before it", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 1, 0, nil, "unnamed")).toBeNil()
			-- Named at 30 s: the line-full notice was the first thing seen after naming.
			expect(TurnedAway.count(tally, 3, 30, TEXT.hire, "named")).toBeNil()
			expect(TurnedAway.count(tally, 3, 89, TEXT.hire, "named")).toBeNil()
			expect(TurnedAway.count(tally, 3, 90, TEXT.hire, "named")).toBe(TEXT.hire)
		end)
		it("starts the quiet minute at the change, even before any guest walked away (round 3)", function()
			-- Round 3 (2026-12-25, finding 4): named at 4:00 with nobody turned
			-- away yet; the first notice came 36 s later. BoxOffice now shows
			-- every tick's situation to watch.
			local tally = TurnedAway.newTally()
			for second = 0, 240, 0.5 do
				TurnedAway.watch(tally, second, if second < 240 then "unnamed" else "named")
			end
			expect(TurnedAway.count(tally, 3, 276, TEXT.hire, "named")).toBeNil()
			expect(TurnedAway.count(tally, 3, 299, TEXT.hire, "named")).toBeNil()
			expect(TurnedAway.count(tally, 3, 300, TEXT.hire, "named")).toBe(TEXT.hire)
			-- Watching the same situation again changes nothing.
			TurnedAway.watch(tally, 400, "named")
			expect(tally.quietUntil).toBe(300)
		end)
		it("lets a change clear what was said, so every advice may show again", function()
			local tally = TurnedAway.newTally()
			TurnedAway.watch(tally, 0, "s")
			expect(TurnedAway.count(tally, 3, 0, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, 240, TEXT.hire, "s")).toBe(TEXT.hire)
			expect(TurnedAway.count(tally, 3, 600, TEXT.hire, "s")).toBeNil()
			TurnedAway.watch(tally, 700, "hired")
			expect(TurnedAway.count(tally, 3, 759, TEXT.train, "hired")).toBeNil()
			expect(TurnedAway.count(tally, 3, 760, TEXT.train, "hired")).toBe(TEXT.train)
		end)
		it("takes the first situation it sees as the start, not as a change", function()
			local tally = TurnedAway.newTally()
			expect(TurnedAway.count(tally, 3, 0, TEXT.hire, "first")).toBe(TEXT.hire)
		end)
		it("sees a hire, a training, room and a name as changes, but not more seats", function()
			local base = facts({ cinemaName = "Starlight Cinema" })
			local start = TurnedAway.situation(base)
			expect(TurnedAway.situation(facts({ cinemaName = "Starlight Cinema" }))).toBe(start)
			expect(
				TurnedAway.situation(facts({ cinemaName = "Starlight Cinema", cashierLevel = 1 })) ~= start
			).toBe(true)
			expect(
				TurnedAway.situation(facts({ cinemaName = "Starlight Cinema", cleanerLevel = 2 })) ~= start
			).toBe(true)
			expect(TurnedAway.situation(facts({ cinemaName = "Starlight Cinema", lineMax = 8 })) ~= start).toBe(
				true
			)
			expect(TurnedAway.situation(facts({ cinemaName = "Moon Cinema" })) ~= start).toBe(true)
			expect(TurnedAway.situation(facts({ cinemaName = "Starlight Cinema", soldOut = "trash" }))).toBe(
				start
			)
		end)
		it("replays round 2's 49 minutes with a handful of notices instead of about 20", function()
			-- A guest walks away every 10 s; hire at minute 30:39, as in the
			-- playtest, named at 5:04. Before: one notice every 2 minutes.
			local tally = TurnedAway.newTally()
			local times: { number } = {}
			for second = 0, 49 * 60, 10 do
				local named = second >= 304
				local hired = second >= 30 * 60 + 39
				local now = facts({
					cashierLevel = if hired then 1 else 0,
					cinemaName = if named then "Starlight Cinema" else "Player's Cinema",
				})
				if TurnedAway.count(tally, 1, second, TurnedAway.advice(now), TurnedAway.situation(now)) then
					table.insert(times, second)
				end
			end
			-- Two while the guide still runs (to 4:30; the client keeps those
			-- quiet), "hire a Cashier" twice after naming, "train" twice after
			-- the hire: 4 seen in 49 minutes.
			expect(times).toEqual({ 20, 260, 380, 620, 1900, 2140 })
		end)
	end)
end
