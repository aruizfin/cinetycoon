--!strict
-- A star's stop on the red carpet (D-103, Logic/PhotoStop): it waits for its
-- owner's camera, but not for ever, makes its moves, and a photo is worth
-- what it caught.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")
local PhotoStop = require("../src/shared/Logic/PhotoStop")

-- The game's own Config, as the game loads it: it makes Color3 values, and may
-- ask for a module next to it.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = {
		Color3 = (roblox :: any).Color3,
		script = { Parent = setmetatable({}, {
			__index = function(_, name)
				return name
			end,
		}) },
		require = function(name: string): any
			return luau.load(fs.readFile(`src/shared/{name}.luau`))() -- a copy of its own
		end,
	},
})()
local RULES: PhotoStop.Rules = Config.Photos

local function momentOf(species: string): PhotoMoments.Moment
	local moment = PhotoMoments.of(species)
	assert(moment, "no moment")
	return moment
end
local FREEZE = momentOf("GluGluTricheco")
local WINK = momentOf("MuahMuahStellina")
local CLAP = momentOf("CiakCiakPellicano")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function fixed(value: number): () -> number
		return function()
			return value
		end
	end

	-- A star on its mark since `now`, with the camera out.
	local function shooting(now: number): PhotoStop.State
		local state = PhotoStop.new(now, RULES)
		PhotoStop.onMark(state, now, RULES, false)
		expect(PhotoStop.open(state, now, RULES)).toBe(true)
		return state
	end

	describe("the star's stop (D-103)", function()
		it("waits a minute on its mark, then goes to buy its ticket", function()
			local state = PhotoStop.new(100, RULES)
			expect(state.phase).toBe("coming")
			expect(PhotoStop.isOver(state, 100)).toBe(false)
			PhotoStop.onMark(state, 104, RULES, false)
			expect(state.phase).toBe("posing")
			expect(PhotoStop.isOver(state, 104 + RULES.waitSeconds - 0.1)).toBe(false)
			expect(PhotoStop.isOver(state, 104 + RULES.waitSeconds)).toBe(true)
		end)

		it("waits a shorter while when its owner has nothing left to win from it", function()
			local state = PhotoStop.new(0, RULES)
			PhotoStop.onMark(state, 5, RULES, true)
			expect(PhotoStop.isOver(state, 5 + RULES.shortWaitSeconds)).toBe(true)
			expect(RULES.shortWaitSeconds < RULES.waitSeconds).toBe(true)
		end)

		it("goes on to the line if it never gets to its mark", function()
			local state = PhotoStop.new(0, RULES)
			expect(PhotoStop.isOver(state, RULES.comeSeconds)).toBe(true)
			expect(PhotoStop.open(state, 1, RULES)).toBe(false)
			expect(PhotoStop.snap(state, 1, RULES, FREEZE, nil, 0)).toBeNil()
		end)

		it("gives the camera half a minute, however long it waited before", function()
			local state = PhotoStop.new(0, RULES)
			PhotoStop.onMark(state, 0, RULES, false)
			local late = RULES.waitSeconds - 1
			expect(PhotoStop.open(state, late, RULES)).toBe(true)
			expect(PhotoStop.open(state, late, RULES)).toBe(false)
			expect(PhotoStop.isOver(state, late + RULES.shootSeconds - 0.1)).toBe(false)
			expect(PhotoStop.isOver(state, late + RULES.shootSeconds)).toBe(true)
		end)

		it("is over when the owner puts the camera away", function()
			local state = shooting(0)
			PhotoStop.close(state)
			expect(PhotoStop.isOver(state, 1)).toBe(true)
		end)
	end)

	describe("its moves", function()
		-- Plays a stop for `seconds` from the first look through the camera.
		local function play(moment: PhotoMoments.Moment, seconds: number, seed: number): { PhotoStop.Move }
			local random = seed
			local function roll(): number
				random = (random * 16807) % 2147483647
				return random / 2147483647
			end
			local state = shooting(0)
			local moves: { PhotoStop.Move } = {}
			local serial = 0
			for tick = 0, seconds * 60 do
				local now = tick / 60
				local action = PhotoStop.nextMove(state, now, moment, roll)
				if action then
					serial += 1
					PhotoStop.moved(state, now, RULES, moment, action, serial, roll)
					table.insert(moves, state.moves[#state.moves])
				end
			end
			return moves
		end

		it("start with the one to catch, after a moment to read what to wait for", function()
			for _, moment in { FREEZE, WINK, CLAP } do
				for seed = 1, 20 do
					local moves = play(moment, 5, seed)
					expect(moves[1].action).toBe(moment.action)
					expect(math.abs(moves[1].startedAt - RULES.firstRest) < 0.05).toBe(true)
				end
			end
		end)

		it("never overlap, and the one to catch is never two moves away", function()
			for _, moment in { FREEZE, WINK, CLAP } do
				local others = 0
				for seed = 1, 40 do
					local moves = play(moment, RULES.shootSeconds, seed)
					for index = 2, #moves do
						local before, move = moves[index - 1], moves[index]
						expect(move.startedAt >= before.startedAt + before.seconds - 1e-6).toBe(true)
						expect(before.action == moment.action or move.action == moment.action).toBe(true)
						if move.action ~= moment.action then
							others += 1
						end
					end
				end
				expect(others > 20).toBe(true)
			end
		end)

		it("gives at least three chances at each star's moment while the camera is out", function()
			for _, moment in { FREEZE, WINK, CLAP } do
				for seed = 1, 40 do
					local chances = 0
					for _, move in play(moment, RULES.shootSeconds, seed) do
						if
							move.action == moment.action
							and move.startedAt + moment.to <= RULES.shootSeconds
						then
							chances += 1
						end
					end
					expect(chances >= 3).toBe(true)
				end
			end
		end)

		it("come in rows of up to three for the Pellicano, on a beat", function()
			local longest, beats = 0, 0
			for seed = 1, 60 do
				local run = 0
				local moves = play(CLAP, RULES.shootSeconds, seed)
				for index, move in moves do
					local before = moves[index - 1]
					local beat = if before then move.startedAt - before.startedAt else math.huge
					if move.action == "Snap" and before and before.action == "Snap" and beat < 1 then
						run += 1
						beats += 1
						expect(math.abs(beat - (CLAP.seconds + CLAP.gap)) < 0.05).toBe(true)
					else
						run = 1
					end
					longest = math.max(longest, run)
				end
			end
			expect(longest).toBe(3)
			expect(beats > 60).toBe(true)
		end)

		it("go on slowly while it waits for the camera, and stop when it leaves", function()
			local state = PhotoStop.new(0, RULES)
			expect(PhotoStop.nextMove(state, 50, FREEZE, fixed(0))).toBeNil() -- still walking
			PhotoStop.onMark(state, 0, RULES, false)
			expect(PhotoStop.nextMove(state, RULES.firstRest, FREEZE, fixed(0.9))).toBe("BrainFreeze")
			PhotoStop.moved(state, RULES.firstRest, RULES, FREEZE, "BrainFreeze", 1, fixed(0.5))
			local rest = state.nextAt - RULES.firstRest - FREEZE.seconds
			expect(math.abs(rest - (RULES.idleRest[1] + RULES.idleRest[2]) / 2) < 1e-6).toBe(true)
			PhotoStop.close(state)
			expect(PhotoStop.nextMove(state, 1000, FREEZE, fixed(0))).toBeNil()
		end)

		it("don't start over a move under way when the camera comes out", function()
			local state = PhotoStop.new(0, RULES)
			PhotoStop.onMark(state, 0, RULES, false)
			PhotoStop.moved(state, 10, RULES, FREEZE, "Brrr", 1, fixed(0))
			PhotoStop.open(state, 10.5, RULES)
			local ends = 10 + (FREEZE.otherSeconds or 0)
			expect(PhotoStop.nextMove(state, ends, FREEZE, fixed(0))).toBeNil()
			expect(PhotoStop.nextMove(state, ends + RULES.firstRest, FREEZE, fixed(0))).toBe("BrainFreeze")
		end)
	end)

	describe("what a photo is worth", function()
		local GRACE = RULES.graceSeconds
		local function verdict(
			moment: PhotoMoments.Moment,
			action: string?,
			seconds: number
		): (number, string)
			local shot = PhotoStop.score(moment, action, seconds, GRACE)
			return shot.stars, shot.verdict
		end

		it("is 3 stars in the moment, and says too early or too late around it", function()
			for _, moment in { FREEZE, WINK, CLAP } do
				local function at(seconds: number): string
					local stars, said = verdict(moment, moment.action, seconds)
					expect(stars).toBe(if said == "perfect" then 3 else 2)
					return said
				end
				expect(at(moment.from - GRACE - 0.02)).toBe("early")
				expect(at(moment.from - GRACE + 0.01)).toBe("perfect")
				expect(at(moment.best)).toBe("perfect")
				expect(at(moment.to + GRACE - 0.01)).toBe("perfect")
				expect(at(moment.to + GRACE + 0.02)).toBe("late")
				expect(at(moment.seconds + 0.2)).toBe("late") -- it had only just ended
			end
		end)

		it("is 2 stars for its other move and 1 for a star standing still", function()
			local stars, said = verdict(WINK, "Kiss", 0.5)
			expect(stars).toBe(2)
			expect(said).toBe("other")
			for _, case in { { nil, 0 }, { "Kiss", 3 }, { "StarPose", 9 } } :: { { any } } do
				stars, said = verdict(WINK, case[1], case[2])
				expect(stars).toBe(1)
				expect(said).toBe("still")
			end
		end)

		it("keeps the pose of the picture inside the move, and shows a perfect one at its best", function()
			for _, seconds in { CLAP.from - GRACE / 2, CLAP.best, CLAP.to } do
				expect(PhotoStop.score(CLAP, "Snap", seconds, GRACE).at).toBe(CLAP.best)
			end
			expect(PhotoStop.score(CLAP, "Snap", CLAP.seconds + 0.1, GRACE).at).toBe(CLAP.seconds)
			expect(PhotoStop.score(CLAP, "Snap", -4, GRACE).at).toBe(0)
			expect(PhotoStop.score(CLAP, nil, 0, GRACE).action).toBeNil()
		end)
	end)

	describe("taking photos", function()
		-- A star who began `action` at `at`, as move number 7.
		local function acting(moment: PhotoMoments.Moment, action: string, at: number): PhotoStop.State
			local state = shooting(at - 5)
			PhotoStop.moved(state, at, RULES, moment, action, 7, fixed(0.5))
			return state
		end

		it("takes three, keeps the best, and lets the star go", function()
			local state = acting(FREEZE, "BrainFreeze", 10)
			expect(PhotoStop.left(state, RULES)).toBe(3)
			local first = PhotoStop.snap(state, 10.3, RULES, FREEZE, 7, 0.3) :: PhotoStop.Shot
			expect(first.verdict).toBe("early")
			expect(PhotoStop.left(state, RULES)).toBe(2)
			local second = PhotoStop.snap(state, 20, RULES, FREEZE, 7, 10) :: PhotoStop.Shot
			expect(second.verdict).toBe("still")
			expect(state.best).toBe(first)
			expect(state.phase).toBe("shooting")
			PhotoStop.snap(state, 21, RULES, FREEZE, 7, 11)
			expect(state.phase).toBe("bye")
			expect(PhotoStop.left(state, RULES)).toBe(0)
			expect(PhotoStop.snap(state, 21.1, RULES, FREEZE, 7, 1.6)).toBeNil()
			expect(PhotoStop.isOver(state, 21 + RULES.byeSeconds - 0.1)).toBe(false)
			expect(PhotoStop.isOver(state, 21 + RULES.byeSeconds)).toBe(true)
		end)

		it("stops at a perfect one", function()
			local state = acting(CLAP, "Snap", 10)
			local shot = PhotoStop.snap(state, 10.4, RULES, CLAP, 7, 0.4) :: PhotoStop.Shot
			expect(shot.stars).toBe(3)
			expect(state.phase).toBe("bye")
			expect(state.best).toBe(shot)
		end)

		it("of two with as many stars it keeps the one nearer to the moment", function()
			local state = acting(FREEZE, "BrainFreeze", 10)
			PhotoStop.snap(state, 10.3, RULES, FREEZE, 7, 0.3)
			local second = PhotoStop.snap(state, 10.6, RULES, FREEZE, 7, 0.6)
			expect(state.best).toBe(second)

			local other = acting(FREEZE, "BrainFreeze", 10)
			local near = PhotoStop.snap(other, 10.6, RULES, FREEZE, 7, 0.6)
			PhotoStop.moved(other, 14, RULES, FREEZE, "BrainFreeze", 8, fixed(0.5))
			PhotoStop.snap(other, 14.2, RULES, FREEZE, 8, 0.2)
			expect(other.best).toBe(near)
		end)

		it("its big move beats another one, whichever came first", function()
			local state = acting(FREEZE, "BrainFreeze", 10)
			local big = PhotoStop.snap(state, 10.2, RULES, FREEZE, 7, 0.2)
			PhotoStop.moved(state, 14, RULES, FREEZE, FREEZE.other :: string, 8, fixed(0.5))
			local small = PhotoStop.snap(state, 14.4, RULES, FREEZE, 8, 0.4) :: PhotoStop.Shot
			expect(small.verdict).toBe("other")
			expect(state.best).toBe(big)

			local turned = shooting(5)
			PhotoStop.moved(turned, 10, RULES, FREEZE, FREEZE.other :: string, 7, fixed(0.5))
			PhotoStop.snap(turned, 10.4, RULES, FREEZE, 7, 0.4)
			PhotoStop.moved(turned, 14, RULES, FREEZE, "BrainFreeze", 8, fixed(0.5))
			local late = PhotoStop.snap(turned, 14.2, RULES, FREEZE, 8, 0.2)
			expect(turned.best).toBe(late)
		end)

		it("of two that show nothing it keeps the newer", function()
			local state = acting(FREEZE, "BrainFreeze", 10)
			PhotoStop.snap(state, 20, RULES, FREEZE, 7, 10)
			local second = PhotoStop.snap(state, 21, RULES, FREEZE, 7, 11)
			expect(state.best).toBe(second)
		end)

		it("believes the owner's screen, but not more than the network can hold up", function()
			-- 0.4 s on its way: on the owner's screen it was the moment.
			local late = PhotoStop.snap(acting(CLAP, "Snap", 10), 10.8, RULES, CLAP, 7, 0.4) :: PhotoStop.Shot
			expect(late.verdict).toBe("perfect")
			-- Nobody presses a button before the move began, or long ago.
			local future =
				PhotoStop.snap(acting(CLAP, "Snap", 10), 10.1, RULES, CLAP, 7, 0.4) :: PhotoStop.Shot
			expect(future.verdict).toBe("early")
			local old = PhotoStop.snap(
				acting(CLAP, "Snap", 10),
				10.4 + RULES.lagSeconds + 1,
				RULES,
				CLAP,
				7,
				0.4
			) :: PhotoStop.Shot
			expect(old.verdict).toBe("still")
			expect(PhotoStop.snap(acting(CLAP, "Snap", 10), 10.4, RULES, CLAP, 7, 0 / 0)).toBeNil()
		end)

		it("knows the move before, for a photo that crossed a new one on its way", function()
			local state = acting(CLAP, "Snap", 10)
			PhotoStop.moved(state, 10.8, RULES, CLAP, "Snap", 8, fixed(0.5))
			local shot = PhotoStop.snap(state, 10.85, RULES, CLAP, 7, 0.5) :: PhotoStop.Shot
			expect(shot.verdict).toBe("perfect")
			-- A move the server doesn't know counts as the newest one.
			state = acting(CLAP, "Snap", 10)
			shot = PhotoStop.snap(state, 10.4, RULES, CLAP, 99, 0.4) :: PhotoStop.Shot
			expect(shot.verdict).toBe("perfect")
		end)

		it("takes a star who has made no move yet as standing still", function()
			local shot = PhotoStop.snap(shooting(0), 0.5, RULES, CLAP, nil, 0) :: PhotoStop.Shot
			expect(shot.stars).toBe(1)
			expect(shot.action).toBeNil()
		end)
	end)
end
