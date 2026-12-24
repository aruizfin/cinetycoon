--!strict
-- shared/Audio (D-063): every sound and track the game plays is a
-- well-formed Roblox asset from a library Roblox licenses for games, every
-- film has its music, the beds last as long as the films need them, and
-- every name the client code asks for (Audio.ui.tap, ...) is there. A typo
-- or a missing entry would only show in a game, as silence or an error.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local Audio = require("../src/shared/Audio")
local FilmMoments = require("../src/shared/FilmMoments")
local FilmReel = require("../src/shared/Logic/FilmReel")

local LIBRARIES: { [string]: boolean } = {
	["Roblox"] = true,
	["Pro Sound Effects"] = true,
	["APM Music"] = true,
}

-- Config uses Roblox types (Color3), so read what we need from its text.
local function configSource(): string
	return fs.readFile("src/shared/Config.luau")
end

local function filmTitles(): { string }
	local block = string.match(configSource(), "local FILM_TITLES: { string } = (%b{})")
	assert(block, "FILM_TITLES not found in Config.luau")
	local titles: { string } = {}
	for title in string.gmatch(block, '"([^"]+)"') do
		table.insert(titles, title)
	end
	return titles
end

local function filmSeconds(): number
	local value = string.match(configSource(), "FILM_SECONDS = (%d+)")
	assert(value, "FILM_SECONDS not found in Config.luau")
	return tonumber(value) :: number
end

-- Every cue in Audio, with where it is ("ui.tap", "films.The Last Usher.bed").
local function everyCue(): { { where: string, cue: Audio.Cue } }
	local list: { { where: string, cue: Audio.Cue } } = {}
	for _, section in { "ui", "star", "crowd" } do
		for name, cue in (Audio :: any)[section] :: { [string]: Audio.Cue } do
			table.insert(list, { where = `{section}.{name}`, cue = cue })
		end
	end
	for index, cue in Audio.lobby do
		table.insert(list, { where = `lobby[{index}]`, cue = cue })
	end
	for title, music in Audio.films do
		table.insert(list, { where = `films.{title}.sting`, cue = music.sting })
		table.insert(list, { where = `films.{title}.bed`, cue = music.bed })
	end
	return list
end

-- Every .luau file under `folder`.
local function luauFiles(folder: string, into: { string }?): { string }
	local files = into or {}
	for _, name in fs.readDir(folder) do
		local path = `{folder}/{name}`
		if fs.isDir(path) then
			luauFiles(path, files)
		elseif string.match(name, "%.luau$") then
			table.insert(files, path)
		end
	end
	return files
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("every cue", function()
		it("is a Roblox asset ID from a licensed library, named, with a length and a volume", function()
			local list = everyCue()
			expect(#list > 30).toBe(true)
			for _, entry in list do
				local cue, where = entry.cue, entry.where
				assert(string.match(cue.id, "^rbxassetid://%d+$"), `{where}: "{cue.id}" is not an asset ID`)
				assert(LIBRARIES[cue.from], `{where}: "{cue.from}" is not a library Roblox licenses`)
				assert(#cue.name > 0, `{where} has no name`)
				assert(cue.seconds > 0, `{where} has no length`)
				assert(cue.volume > 0 and cue.volume <= 1, `{where}: volume {cue.volume} is not in (0, 1]`)
				local play = cue.play
				if play then
					assert(
						play > 0 and play <= cue.seconds,
						`{where}: plays {play} s of a {cue.seconds} s sound`
					)
				end
			end
		end)

		it("keeps one name per ID (a sound used twice is the same sound)", function()
			local names: { [string]: string } = {}
			for _, entry in everyCue() do
				local known = names[entry.cue.id]
				assert(
					known == nil or known == entry.cue.name,
					`{entry.where}: {entry.cue.id} is also "{known}"`
				)
				names[entry.cue.id] = entry.cue.name
			end
		end)

		it("takes music from APM only, well under its 250 tracks a game", function()
			local music: { [string]: boolean } = {}
			local count = 0
			for _, entry in everyCue() do
				local where = entry.where
				if string.match(where, "^lobby") or string.match(where, "^films") then
					expect(entry.cue.from).toBe("APM Music")
					if not music[entry.cue.id] then
						music[entry.cue.id] = true
						count += 1
					end
				end
			end
			expect(count <= 250).toBe(true)
		end)

		it("is frozen, so nothing can change the mix while the game runs", function()
			expect(table.isfrozen(Audio)).toBe(true)
			expect(table.isfrozen(Audio.ui)).toBe(true)
			expect(table.isfrozen(Audio.ui.tap)).toBe(true)
			expect(table.isfrozen(Audio.films)).toBe(true)
			expect(table.isfrozen(Audio.mix)).toBe(true)
		end)
	end)

	describe("the films' music", function()
		it("has a sting and a bed for every film, and none for a film that isn't", function()
			local titles = filmTitles()
			expect(#titles >= 7).toBe(true)
			local known: { [string]: boolean } = {}
			for _, title in titles do
				known[title] = true
				local music = Audio.films[title]
				assert(music, `no music for "{title}"`)
				expect(music.sting.id ~= music.bed.id).toBe(true)
			end
			for title in Audio.films do
				assert(known[title], `music for "{title}", which is not in Config.FILM_TITLES`)
			end
		end)

		it("has beds long enough to play from scene 1 to the end of the film", function()
			local seconds = filmSeconds()
			local bedFrom = seconds * (FilmReel.LEADER_SHARE + FilmReel.TITLE_SHARE)
			for title, music in Audio.films do
				assert(
					music.bed.seconds >= seconds - bedFrom,
					`"{title}": its bed is {music.bed.seconds} s, the film needs {seconds - bedFrom} s`
				)
			end
		end)

		it("gives each film a different bed", function()
			local used: { [string]: string } = {}
			for title, music in Audio.films do
				assert(used[music.bed.id] == nil, `"{title}" and "{used[music.bed.id]}" share a bed`)
				used[music.bed.id] = title
			end
		end)
	end)

	describe("the lobby", function()
		it("has at least 3 different tracks of a minute or more", function()
			expect(#Audio.lobby >= 3).toBe(true)
			local used: { [string]: boolean } = {}
			for index, cue in Audio.lobby do
				assert(cue.seconds >= 60, `lobby[{index}] is only {cue.seconds} s`)
				assert(not used[cue.id], `lobby[{index}] is in the list twice`)
				used[cue.id] = true
			end
		end)
	end)

	describe("the audience", function()
		it("has a sound for every kind of moment, a spill, a snore and a snort", function()
			for _, kind in FilmMoments.KINDS do
				assert(Audio.crowd[kind], `no crowd sound for "{kind}"`)
			end
			for _, name in { "spill", "snore", "snort" } do
				assert(Audio.crowd[name], `no crowd sound "{name}"`)
			end
		end)
	end)

	describe("the mix", function()
		it("has numbers that make sense", function()
			local mix = Audio.mix
			expect(mix.filmNear > 0 and mix.filmNear < mix.filmFar).toBe(true)
			expect(mix.lobbyFade > 0 and mix.stingFade > 0 and mix.bedFade > 0 and mix.outFade > 0).toBe(true)
			expect(mix.lobbyUnder >= 0 and mix.lobbyUnder <= 1).toBe(true)
			expect(mix.dip > 0 and mix.dip < 1 and mix.dipSeconds > 0).toBe(true)
			expect(mix.dipSeconds < FilmMoments.MIN_GAP).toBe(true) -- one dip ends before the next moment
			expect(mix.crowdFull > 1 and mix.crowdLeast > 0 and mix.crowdLeast <= 1).toBe(true)
			expect(mix.uiGap > 0 and mix.uiGap < 1).toBe(true)
		end)
	end)

	describe("the code", function()
		it("asks only for sounds that are here (Audio.ui.tap, Audio.mix.dip...)", function()
			local sections: { [string]: boolean } = { ui = true, star = true, crowd = true, mix = true }
			local asked = 0
			local function check(path: string, section: string, name: string)
				asked += 1
				local entries = (Audio :: any)[section]
				assert(entries[name] ~= nil, `{path} asks for Audio.{section}.{name}, which is not there`)
			end
			for _, path in luauFiles("src") do
				local source = fs.readFile(path)
				for section, name in string.gmatch(source, "Audio%.(%a+)%.([%a_]+)") do
					if sections[section] then
						check(path, section, name)
					end
				end
				-- A section kept in a local ("local mix = Audio.mix"): its names too.
				for alias, section in string.gmatch(source, "local ([%a_]+) = Audio%.(%a+)[ \t]*\n") do
					if sections[section] then
						for name in string.gmatch(source, "%f[%w_]" .. alias .. "%.([%a_]+)") do
							check(path, section, name)
						end
					end
				end
			end
			expect(asked > 30).toBe(true)
		end)
	end)
end
