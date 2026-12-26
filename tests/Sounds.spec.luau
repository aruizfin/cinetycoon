--!strict
-- Every sound the game plays is either empty (no sound) or a Roblox asset ID.
-- A typo would only show in a game as "Failed to load sound", so check here.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")
local Tricheco = require("../src/shared/Creatures/GluGluTricheco")
local Tarsio = require("../src/shared/Creatures/OcchioOcchioTarsio")
local Opossum = require("../src/shared/Creatures/BuBuOpossum")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")
local Scoiattolo = require("../src/shared/Creatures/HopHopScoiattolo")

local function isSoundId(value: string): boolean
	return value == "" or string.match(value, "^rbxassetid://%d+$") ~= nil
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("sound IDs", function()
		it("accepts empty and rbxassetid://<number> only", function()
			expect(isSoundId("")).toBe(true)
			expect(isSoundId("rbxassetid://9113728625")).toBe(true)
			expect(isSoundId("9113728625")).toBe(false)
			expect(isSoundId("rbxassetid://")).toBe(false)
			expect(isSoundId("rbxassetid://123 ")).toBe(false)
		end)

		it("Config.ServiceSounds has the 3 sale sounds and the clean sound, each well formed", function()
			-- Config uses Roblox types (Color3), so read its text instead of requiring it.
			local source = fs.readFile("src/shared/Config.luau")
			local block = string.match(source, "local ServiceSounds: ServiceSounds = (%b{})")
			assert(block, "ServiceSounds table not found in Config.luau")
			local found: { [string]: boolean } = {}
			for key, value in string.gmatch(block, '(%w+)%s*=%s*"([^"]*)"') do
				assert(isSoundId(value), `ServiceSounds.{key} = "{value}" is not a sound ID`)
				found[key] = true
			end
			expect(found.ticketSale).toBe(true)
			expect(found.snackServe).toBe(true)
			expect(found.legendary).toBe(true)
			expect(found.cleanSeat).toBe(true)
		end)

		it("every sound goes through SoundBank (a Sound made per play starts late)", function()
			-- PR #13 Studio test: a Sound made and destroyed per sale loaded its
			-- audio again each time and started 0.23 to 0.30 s late.
			for _, entry in fs.readDir("src/client/Controllers") do
				local source = fs.readFile(`src/client/Controllers/{entry}`)
				if string.find(source, 'Instance.new("Sound")', 1, true) then
					error(`{entry} makes its own Sound: play it with SoundBank.play instead`)
				end
			end
		end)

		it("starts a recording part-way in only where the sound list says so (PR #99, D-096)", function()
			local block = string.match(
				fs.readFile("src/client/SoundBank.luau"),
				"local START_AT: { %[string%]: number } = (%b{})"
			)
			assert(block, "START_AT not found in SoundBank.luau")
			local sheets = ""
			for _, entry in fs.readDir("src/shared/Creatures") do
				sheets ..= fs.readFile(`src/shared/Creatures/{entry}`)
			end
			local starts: { [string]: number } = {}
			for id, seconds in string.gmatch(block, '%["([^"]+)"%] = ([%d%.]+)') do
				assert(isSoundId(id), `{id} is not a sound ID`)
				assert(
					string.find(sheets, id, 1, true),
					`{id} is in no creature's sheet: swapped for another?`
				)
				starts[id] = tonumber(seconds) :: number
			end
			expect(next(starts) ~= nil).toBe(true)
			-- docs/29's rows end "asset/<number>) | 18 s, from 6.15 s on, plays 1.2 s |".
			local listed: { [string]: boolean } = {}
			for line in string.gmatch(fs.readFile("docs/29-SOUND-AND-MUSIC.md"), "[^\n]+") do
				local number, length = string.match(line, "asset/(%d+)%)[^|]*| ([%d%.]+) s[^|]*|$")
				if number and length then
					local id = `rbxassetid://{number}`
					local from = tonumber(string.match(line, "from ([%d%.]+) s on"))
					local plays = tonumber(string.match(line, "plays ([%d%.]+) s")) or 0
					assert(
						starts[id] == from,
						`{id} starts at {starts[id] or 0} s in SoundBank, at {from or 0} s in docs/29`
					)
					assert(
						(from or 0) + plays < (tonumber(length) :: number),
						`{id} would play past its end ({length} s)`
					)
					listed[id] = true
				end
			end
			for id in starts do
				assert(listed[id], `{id} is not in docs/29's list, with its length`)
			end
		end)

		it("the Pellicano's sounds are well formed", function()
			for key, value in Pellicano.sounds :: { [string]: string } do
				assert(isSoundId(value), `Pellicano sounds.{key} = "{value}" is not a sound ID`)
			end
			expect(isSoundId(Pellicano.sounds.arrival)).toBe(true)
			expect(isSoundId(Pellicano.sounds.snap)).toBe(true)
		end)

		it("Stellina's sounds are well formed, and her own (D-081)", function()
			for key, value in Stellina.sounds :: { [string]: string } do
				assert(isSoundId(value), `Stellina sounds.{key} = "{value}" is not a sound ID`)
			end
			expect(Stellina.sounds.arrival ~= "").toBe(true)
			expect(Stellina.sounds.snap ~= "").toBe(true)
			expect(Stellina.sounds.arrival ~= Pellicano.sounds.arrival).toBe(true)
			expect(Stellina.sounds.snap ~= Pellicano.sounds.snap).toBe(true)
		end)

		it("the walrus's sounds are its own, its gag's cues' too (D-090)", function()
			local walrus = CreatureSpec.soundIds(Tricheco :: CreatureSpec.Species)
			expect(#walrus).toBe(4)
			for _, id in walrus do
				assert(id ~= "" and isSoundId(id), `Tricheco: "{id}" is not a sound ID`)
				for _, sheet in { Pellicano, Stellina } do
					expect(table.find(CreatureSpec.soundIds(sheet :: CreatureSpec.Species), id)).toBeNil()
				end
			end
		end)

		it("the Rares and the Epics each have their own sounds (D-094, D-096)", function()
			local counts = { [Tarsio.id] = 2, [Opossum.id] = 3, [Volpe.id] = 5, [Scoiattolo.id] = 4 }
			local heard: { [string]: string } = {}
			for _, sheet in { Pellicano, Stellina, Tricheco } do
				for _, id in CreatureSpec.soundIds(sheet :: CreatureSpec.Species) do
					heard[id] = sheet.id
				end
			end
			for _, sheet in { Tarsio, Opossum, Volpe, Scoiattolo } do
				local own = CreatureSpec.soundIds(sheet :: CreatureSpec.Species)
				expect(#own).toBe(counts[sheet.id])
				expect(sheet.sounds.arrival ~= "" and sheet.sounds.snap ~= "").toBe(true)
				for _, id in own do
					assert(isSoundId(id), `{sheet.id}: "{id}" is not a sound ID`)
					assert(heard[id] == nil, `{sheet.id} and {heard[id]} share {id}`)
					heard[id] = sheet.id
				end
			end
		end)

		it("every creature sound is in the sound list (docs/29), with its licence", function()
			local doc = fs.readFile("docs/29-SOUND-AND-MUSIC.md")
			for _, sheet in { Pellicano, Stellina, Tricheco, Tarsio, Opossum, Volpe, Scoiattolo } do
				for _, sound in CreatureSpec.soundIds(sheet :: CreatureSpec.Species) do
					local id = string.match(sound, "%d+")
					if id and not string.find(doc, id, 1, true) then
						error(`{sheet.id}'s sound {id} is not in docs/29-SOUND-AND-MUSIC.md`)
					end
				end
			end
		end)
	end)
end
