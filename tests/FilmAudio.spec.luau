--!strict
-- Logic/FilmAudio (D-063): when a film's sting and bed play and how loud,
-- how a screen's sound fades with distance, the lobby sinking under a film,
-- the audience's loudness and the lobby's shuffled order.
local TestKit = require("./TestKit")
local Audio = require("../src/shared/Audio")
local FilmAudio = require("../src/shared/Logic/FilmAudio")
local FilmMoments = require("../src/shared/FilmMoments")
local FilmReel = require("../src/shared/Logic/FilmReel")

local SECONDS = 40

-- The timing MusicController builds for a 40 s film.
local TIMING: FilmAudio.Timing = {
	stingAt = SECONDS * FilmReel.LEADER_SHARE,
	bedFrom = SECONDS * (FilmReel.LEADER_SHARE + FilmReel.TITLE_SHARE),
	bedTo = SECONDS,
	stingFade = 0.8,
	bedFade = 1.2,
	outFade = 2.5,
	dip = 0.45,
	dipSeconds = 1.6,
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

-- A fixed "random": always picks the first choice.
local function first(_: number): number
	return 1
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("mixAt", function()
		it("is silent in the 3-2-1 leader, and before and after the film", function()
			for _, time in { -5, 0, 1, TIMING.stingAt - 0.01, SECONDS, SECONDS + 3 } do
				local mix = FilmAudio.mixAt(TIMING, time, {})
				expect(mix.sting).toBe(0)
				expect(mix.bed).toBe(0)
			end
		end)

		it("starts the sting with the title card, from its beginning", function()
			expect(near(TIMING.stingAt, 2.4)).toBe(true)
			local mix = FilmAudio.mixAt(TIMING, TIMING.stingAt, {})
			expect(mix.sting).toBe(1)
			expect(mix.stingAt).toBe(0)
			local later = FilmAudio.mixAt(TIMING, TIMING.stingAt + 1.5, {})
			expect(near(later.stingAt, 1.5)).toBe(true)
		end)

		it("fades the sting out as the bed fades in at scene 1", function()
			expect(near(TIMING.bedFrom, 6)).toBe(true)
			local start = FilmAudio.mixAt(TIMING, TIMING.bedFrom, {})
			expect(start.sting).toBe(1)
			expect(start.bed).toBe(0)
			local half = FilmAudio.mixAt(TIMING, TIMING.bedFrom + TIMING.stingFade / 2, {})
			expect(near(half.sting, 0.5)).toBe(true)
			expect(near(half.bed, (TIMING.stingFade / 2) / TIMING.bedFade)).toBe(true)
			local done = FilmAudio.mixAt(TIMING, TIMING.bedFrom + TIMING.bedFade, {})
			expect(done.sting).toBe(0)
			expect(near(done.bed, 1)).toBe(true)
		end)

		it("plays the bed from its start at scene 1", function()
			local mix = FilmAudio.mixAt(TIMING, TIMING.bedFrom + 10, {})
			expect(near(mix.bedAt, 10)).toBe(true)
			expect(mix.bed).toBe(1)
		end)

		it("dips the bed under each moment, for dipSeconds", function()
			local moments = { 20 }
			expect(FilmAudio.mixAt(TIMING, 19.9, moments).bed).toBe(1)
			expect(FilmAudio.mixAt(TIMING, 20, moments).bed).toBe(TIMING.dip)
			expect(FilmAudio.mixAt(TIMING, 21.5, moments).bed).toBe(TIMING.dip)
			expect(FilmAudio.mixAt(TIMING, 20 + TIMING.dipSeconds, moments).bed).toBe(1)
		end)

		it("fades the bed out over THE END, silent as the film ends", function()
			local half = FilmAudio.mixAt(TIMING, SECONDS - TIMING.outFade / 2, {})
			expect(near(half.bed, 0.5)).toBe(true)
			expect(FilmAudio.mixAt(TIMING, SECONDS - 0.001, {}).bed < 0.01).toBe(true)
			expect(FilmAudio.mixAt(TIMING, SECONDS - TIMING.outFade - 1, {}).bed).toBe(1)
		end)

		it("never goes outside 0 to 1, whatever the time", function()
			for step = -20, 500 do
				local mix = FilmAudio.mixAt(TIMING, step / 10, { 11, 21.6, 29.8 })
				expect(mix.sting >= 0 and mix.sting <= 1).toBe(true)
				expect(mix.bed >= 0 and mix.bed <= 1).toBe(true)
				expect(mix.stingAt >= 0 and mix.bedAt >= 0).toBe(true)
			end
		end)

		it("dips for every film's real moments: each falls while the bed plays", function()
			for title, film in FilmMoments.byTitle do
				for _, moment in film.moments do
					assert(
						moment.at >= TIMING.bedFrom and moment.at < TIMING.bedTo,
						`"{title}": a moment at {moment.at} s is outside the bed`
					)
				end
			end
		end)
	end)

	describe("presence", function()
		it("is full within near, gone from far, a straight line between", function()
			expect(FilmAudio.presence(0, 40, 110)).toBe(1)
			expect(FilmAudio.presence(40, 40, 110)).toBe(1)
			expect(near(FilmAudio.presence(75, 40, 110), 0.5)).toBe(true)
			expect(FilmAudio.presence(110, 40, 110)).toBe(0)
			expect(FilmAudio.presence(500, 40, 110)).toBe(0)
		end)
		it("copes with far not beyond near", function()
			expect(FilmAudio.presence(10, 40, 40)).toBe(1)
			expect(FilmAudio.presence(50, 40, 40)).toBe(0)
		end)
	end)

	describe("lobbyShare", function()
		it("is the whole lobby with no film near, `under` where a film is at full", function()
			expect(FilmAudio.lobbyShare(0, 0.15)).toBe(1)
			expect(near(FilmAudio.lobbyShare(1, 0.15), 0.15)).toBe(true)
			expect(near(FilmAudio.lobbyShare(0.5, 0), 0.5)).toBe(true)
			expect(FilmAudio.lobbyShare(1, Audio.mix.lobbyUnder)).toBe(Audio.mix.lobbyUnder)
		end)
		it("clamps what it is given", function()
			expect(FilmAudio.lobbyShare(-1, 0.2)).toBe(1)
			expect(near(FilmAudio.lobbyShare(3, 0.2), 0.2)).toBe(true)
			expect(FilmAudio.lobbyShare(1, 2)).toBe(1)
		end)
	end)

	describe("crowdShare", function()
		it("is silent for an empty room, or one it knows nothing about", function()
			expect(FilmAudio.crowdShare(nil, 12, 0.35)).toBe(0)
			expect(FilmAudio.crowdShare(0, 12, 0.35)).toBe(0)
			expect(FilmAudio.crowdShare(0.5, 12, 0.35)).toBe(0)
			expect(FilmAudio.crowdShare(0 / 0, 12, 0.35)).toBe(0)
		end)
		it("rises from `least` for one guest to full at `full` guests", function()
			expect(FilmAudio.crowdShare(1, 12, 0.35)).toBe(0.35)
			expect(near(FilmAudio.crowdShare(6.5, 12, 0.35), 0.675)).toBe(true)
			expect(FilmAudio.crowdShare(12, 12, 0.35)).toBe(1)
			expect(FilmAudio.crowdShare(80, 12, 0.35)).toBe(1)
		end)
	end)

	describe("playOrder", function()
		it("plays every track once", function()
			local order = FilmAudio.playOrder(5, nil, function(n: number): number
				return math.max(1, n - 1)
			end)
			table.sort(order)
			expect(order).toEqual({ 1, 2, 3, 4, 5 })
		end)
		it("never starts with the track that just played", function()
			for last = 1, 4 do
				for seed = 1, 20 do
					local state = seed
					local order = FilmAudio.playOrder(4, last, function(n: number): number
						state = (state * 1103515245 + 12345) % 2147483648 -- a tiny seeded generator
						return state % n + 1
					end)
					expect(order[1] ~= last).toBe(true)
					expect(#order).toBe(4)
				end
			end
		end)
		it("copes with one track and with none", function()
			expect(FilmAudio.playOrder(1, 1, first)).toEqual({ 1 })
			expect(FilmAudio.playOrder(0, nil, first)).toEqual({})
		end)
	end)
end
