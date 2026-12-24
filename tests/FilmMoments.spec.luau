--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local FilmMoments = require("../src/shared/FilmMoments")
local FilmReel = require("../src/shared/Logic/FilmReel")
local FilmReels = require("../src/shared/FilmReels")
local CrowdReactions = require("../src/shared/Logic/CrowdReactions")

-- Config uses Roblox types (Color3), so read what we need from its text.
local CONFIG = fs.readFile("src/shared/Config.luau")

local function filmTitles(): { string }
	local block = string.match(CONFIG, "local FILM_TITLES: { string } = (%b{})")
	assert(block, "FILM_TITLES not found in Config.luau")
	local titles: { string } = {}
	for title in string.gmatch(block, '"([^"]+)"') do
		table.insert(titles, title)
	end
	return titles
end

local function configNumber(name: string): number
	local text = string.match(CONFIG, `\n%s*{name} = ([%d%.]+)`)
	assert(text, `{name} not found in Config.luau`)
	return assert(tonumber(text))
end

-- A moment matches the picture if something happens within this many
-- seconds of it: an actor comes or goes, a key, a flash, a beat, a shake.
local MATCH_SECONDS = 0.6

-- Seconds into the film of everything that happens in scene `index` of `film`.
local function happenings(film: FilmReels.Film, index: number, parts: { FilmReel.Part }): { number }
	local part: FilmReel.Part? = nil
	for _, candidate in parts do
		if candidate.kind == "scene" and candidate.scene == index then
			part = candidate
		end
	end
	assert(part, `no scene {index}`)
	local from, length = part.from, part.to - part.from
	local times: { number } = {}
	local function add(t: number?)
		if t then
			table.insert(times, from + t * length)
		end
	end
	local scene = film.scenes[index]
	for _, actor in scene.actors do
		add(actor.from)
		add(actor.to)
		for _, key in actor.keys do
			add(key.t)
		end
		for _, beat in actor.beats or {} do
			add(beat)
		end
	end
	for _, flash in scene.flashes or {} do
		add(flash)
	end
	local shake = scene.shake
	if shake then
		add(shake[1])
	end
	return times
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("FilmMoments", function()
		it("has the film length Config has", function()
			expect(FilmMoments.FILM_SECONDS).toBe(configNumber("FILM_SECONDS"))
		end)

		it("has moments for every film Config shows, and no others", function()
			local titles = filmTitles()
			expect(#titles > 0).toBe(true)
			local known: { [string]: boolean } = {}
			for _, title in titles do
				known[title] = true
				expect(FilmMoments.forTitle(title) ~= nil).toBe(true)
			end
			for title in FilmMoments.byTitle do
				if not known[title] then
					error(`"{title}" is not in Config.FILM_TITLES`)
				end
			end
		end)

		it("has a reel for every film with moments (FilmReels)", function()
			for title in FilmMoments.byTitle do
				if FilmReels.byTitle[title] == nil then
					error(`"{title}" has no reel`)
				end
			end
		end)

		it("puts each film's moments in its scenes, in order and spaced out", function()
			local parts = FilmReel.parts(FilmMoments.FILM_SECONDS, 3)
			local first, last = math.huge, -math.huge
			for _, part in parts do
				if part.kind == "scene" then
					first = math.min(first, part.from)
					last = math.max(last, part.to)
				end
			end
			for title, film in FilmMoments.byTitle do
				expect(#film.moments >= 2).toBe(true)
				local previous: number? = nil
				for _, moment in film.moments do
					if moment.at < first or moment.at > last then
						error(`{title}: a moment at {moment.at} is outside the scenes ({first} to {last})`)
					end
					if previous and moment.at - previous < FilmMoments.MIN_GAP then
						error(`{title}: moments at {previous} and {moment.at} are too close`)
					end
					previous = moment.at
				end
			end
		end)

		it("uses only known kinds", function()
			local kinds: { [string]: boolean } = {}
			for _, kind in FilmMoments.KINDS do
				kinds[kind] = true
				-- Every kind has a share, words and a length in CrowdReactions.
				expect(CrowdReactions.SHARE[kind] ~= nil).toBe(true)
				expect(#CrowdReactions.WORDS[kind] > 0).toBe(true)
				expect(CrowdReactions.SECONDS[kind] ~= nil).toBe(true)
			end
			for title, film in FilmMoments.byTitle do
				for _, moment in film.moments do
					if not kinds[moment.kind] then
						error(`{title}: unknown kind "{moment.kind}"`)
					end
				end
			end
		end)

		it("lets every reaction end before the film does", function()
			for title, film in FilmMoments.byTitle do
				for _, moment in film.moments do
					local longest = CrowdReactions.SECONDS[moment.kind] + CrowdReactions.MAX_DELAY
					if moment.spill then
						longest = math.max(longest, CrowdReactions.SECONDS.spill)
					end
					if moment.wake then
						longest = math.max(longest, CrowdReactions.SECONDS.wake)
					end
					if moment.at + longest > FilmMoments.FILM_SECONDS then
						error(`{title}: the reaction at {moment.at} runs past the end`)
					end
				end
			end
		end)

		it("spills popcorn at most once a film, and wakes dozers only after they doze", function()
			for title, film in FilmMoments.byTitle do
				local spills, wakes = 0, 0
				for _, moment in film.moments do
					if moment.spill then
						spills += 1
					end
					if moment.wake then
						wakes += 1
						local dozeAt = film.dozeAt
						if dozeAt == nil then
							error(`{title}: wakes nobody (no dozeAt)`)
						elseif moment.at - dozeAt < CrowdReactions.DOZE_IN_SECONDS + 1 then
							error(`{title}: the wake at {moment.at} comes before anyone is asleep`)
						end
					end
				end
				expect(spills <= 1).toBe(true)
				expect(wakes <= 1).toBe(true)
				local dozers = film.dozers
				if dozers ~= nil then
					expect(film.dozeAt ~= nil).toBe(true)
					expect(dozers >= 1 and dozers <= 3).toBe(true)
				end
			end
		end)

		it("matches each moment to something on screen", function()
			local parts = FilmReel.parts(FilmMoments.FILM_SECONDS, 3)
			for title, film in FilmMoments.byTitle do
				local reel = FilmReels.byTitle[title]
				for _, moment in film.moments do
					local scene = 0
					for _, part in parts do
						if part.kind == "scene" and moment.at >= part.from and moment.at < part.to then
							scene = part.scene
						end
					end
					expect(scene > 0).toBe(true)
					local nearest = math.huge
					for _, at in happenings(reel, scene, parts) do
						nearest = math.min(nearest, math.abs(at - moment.at))
					end
					if nearest > MATCH_SECONDS then
						error(
							`{title}: nothing happens on screen near {moment.at} s (nearest {nearest} s away)`
						)
					end
				end
			end
		end)

		it("lists the moments a clock passed", function()
			local film = FilmMoments.forTitle("Night of the Sticky Floor")
			assert(film, "Night of the Sticky Floor has moments")
			expect(#FilmMoments.between(film, 0, FilmMoments.FILM_SECONDS)).toBe(#film.moments)
			local first = film.moments[1]
			expect(#FilmMoments.between(film, first.at, first.at)).toBe(0)
			expect(FilmMoments.between(film, first.at - 0.1, first.at)[1]).toBe(first)
			expect(#FilmMoments.between(film, first.at, first.at + 0.1)).toBe(0)
			expect(#FilmMoments.between(film, 20, 10)).toBe(0)
		end)

		it("is frozen", function()
			expect(table.isfrozen(FilmMoments.byTitle)).toBe(true)
			local film = FilmMoments.forTitle("Popcorn Planet 3")
			assert(film, "Popcorn Planet 3 has moments")
			expect(table.isfrozen(film)).toBe(true)
			expect(table.isfrozen(film.moments)).toBe(true)
			expect(table.isfrozen(film.moments[1])).toBe(true)
		end)
	end)
end
