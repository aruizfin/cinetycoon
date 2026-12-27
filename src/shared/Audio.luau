--!strict
-- Audio: the game's music and the sounds of its menus, build mode, the red
-- carpet and the films' audiences (Decision D-063,
-- docs/29-SOUND-AND-MUSIC.md). The sales' sounds stay in
-- Config.ServiceSounds and the creatures' in their species sheets.
--
-- Every entry is a Roblox audio asset from the Creator Store that Roblox
-- licenses for use in games: Roblox's own interface sounds, and the
-- partner libraries Pro Sound Effects (sound effects) and APM Music
-- (music). They may be played only inside Roblox, never downloaded or used
-- outside it (a trailer needs its own music). Picked by name, length and
-- description, not by ear: swap any that sounds wrong in a playtest, here
-- only. A licensed track can be taken down later; one that fails to load
-- plays nothing and the game goes on.
--
-- `volume` is the game's mix: how loud each plays at the Settings' 100%.
-- Plain data with no Roblox types and no requires, so the unit tests load
-- it (tests/Audio.spec.luau checks every ID, every film and the lengths,
-- and that every name the code asks for, like Audio.ui.tap, is here).

export type Cue = {
	id: string, -- "rbxassetid://<number>"; "" = none (plays nothing)
	name: string, -- its name in the Creator Store
	from: string, -- the library: "Roblox", "Pro Sound Effects" or "APM Music"
	seconds: number, -- how long it is
	volume: number, -- Sound.Volume, 0 to 1: the game's mix
	play: number?, -- seconds to play before it fades out (nil: all of it)
}

-- One film's music (by title): `sting` over its title card, then `bed`
-- under its three scenes, from the bed's start.
export type FilmMusic = { sting: Cue, bed: Cue }

local function cue(
	id: number,
	name: string,
	from: string,
	seconds: number,
	volume: number,
	play: number?
): Cue
	return {
		id = `rbxassetid://{id}`,
		name = name,
		from = from,
		seconds = seconds,
		volume = volume,
		play = play,
	}
end

local ROBLOX = "Roblox"
local PSE = "Pro Sound Effects"
local APM = "APM Music"

local Audio = {}

-- MENUS AND BUILD MODE: heard on your screen only, at the same loudness
-- wherever you are (SoundBank.playUi), in the Settings' SOUNDS.
Audio.ui = {
	-- Every candy button, as it squashes (Kit.button).
	tap = cue(17208396156, "Roblox GUI - Select", ROBLOX, 1, 0.25),
	-- An upgrade bought: a ticket price, a snack's price, a staff level.
	buy = cue(17208380755, "Roblox GUI - Purchase", ROBLOX, 1, 0.5),
	-- Staff hired: a counter's service bell.
	hire = cue(9114058328, "Desk Bell Counter Service 1 (SFX)", PSE, 5.8, 0.45, 1.6),
	-- Land bought, a floor unlocked, a basement dug.
	land = cue(87339438449663, "Celebrate (Sting)", APM, 3, 0.45),
	-- Good news (a green toast).
	success = cue(17208361335, "Roblox GUI - Notification High", ROBLOX, 2, 0.4),
	-- A problem (a red toast): not enough cash, can't build there.
	error = cue(17208353912, "Roblox GUI - Negative", ROBLOX, 0.5, 0.4),
	-- Something you built landed: placed, moved, turned, swapped in, a floor laid.
	place = cue(9125654847, "Marble Table Hit On Wood Portion Thuddy Hits (SFX)", PSE, 0.7, 0.45),
	-- Sold: coins back.
	sell = cue(9113849492, "Coins Or Keys Jingle 6 (SFX)", PSE, 2, 0.4, 1.2),
	-- Painted.
	paint = cue(17208402198, "Roblox GUI - Spraypaint", ROBLOX, 1, 0.4),
	-- UNDO took one back, or a starter gift was removed (it pays nothing).
	undo = cue(17208186900, "Roblox GUI - Back", ROBLOX, 1, 0.4),
} :: { [string]: Cue }

-- THE RED CARPET (StarArrivalController): from the carpet, heard nearby.
Audio.star = {
	-- The crowd as the carpet rolls out.
	cheer = cue(9112766176, "Crowd Cheer And Applause 1 (SFX)", PSE, 41.5, 0.5, 6),
	-- One camera flash.
	shutter = cue(9113678227, "Camera Shutter 1 (SFX)", PSE, 1.3, 0.35),
	-- A star waits outside while you build (StarWaitController): the service bell.
	door = cue(9114058328, "Desk Bell Counter Service 1 (SFX)", PSE, 5.8, 0.45, 1.6),
} :: { [string]: Cue }

-- A FILM'S AUDIENCE (MusicController), from the screen, at the moments in
-- FilmMoments: one sound for each kind of moment, plus a popcorn spill, a
-- snore while someone dozes and a snort when they wake.
Audio.crowd = {
	laugh = cue(9114011832, "Crowd Laugh Reverberant Interior 1 (SFX)", PSE, 3.4, 0.5),
	gasp = cue(9114013354, "Crowd Reaction 4 (SFX)", PSE, 3, 0.5),
	boo = cue(9114010279, "Crowd Disappointment 3 (SFX)", PSE, 5.7, 0.45, 2.2),
	aww = cue(9125479599, "Crowd Reaction Small Group Say What Sighing (SFX)", PSE, 3.3, 0.45),
	cheer = cue(9112766176, "Crowd Cheer And Applause 1 (SFX)", PSE, 41.5, 0.45, 3),
	spill = cue(9120258592, "Trash Movement 1 (SFX)", PSE, 2.3, 0.4, 1.2),
	snore = cue(9113862735, "Comic Snoring Male Vocals Steady Pace 5 (SFX)", PSE, 8.3, 0.3),
	snort = cue(9113861687, "Comic Snoring Female Vocals Snorting 2 (SFX)", PSE, 0.9, 0.45),
} :: { [string]: Cue } -- by FilmMoments' kinds and the three above (tests/Audio.spec checks every kind has one)

-- THE LOBBY MUSIC (MusicController): one track after another, everywhere,
-- in the Settings' MUSIC. It sinks under a film's music near a screen.
Audio.lobby = {
	cue(9044716624, "Popcorn", APM, 153, 0.3),
	cue(1842207993, "Riviera Bossa Nova", APM, 170, 0.3),
	cue(1841998269, "Smooth Elevator Operator (a)", APM, 148, 0.3),
}

-- EACH FILM'S MUSIC (MusicController), from its screen, in the Settings'
-- MUSIC. By title, exactly as in Config.FILM_TITLES. A sting and its bed
-- come from the same album where the library has one.
Audio.films = {
	["Popcorn Planet 3"] = { -- a cute sci-fi: a rocket, the ground pops, "HI, EARTHLING!"
		sting = cue(9040172806, "Small Discoveries (sting b)", APM, 4, 0.5),
		bed = cue(9040172059, "Small Discoveries (a 60)", APM, 60, 0.4),
	},
	["The Popcorn Heist"] = { -- a sneaky caper
		sting = cue(1840076509, "Through the Roof (sting)", APM, 2, 0.5),
		bed = cue(1840076212, "Through the Roof (b)", APM, 136, 0.4),
	},
	["Night of the Sticky Floor"] = { -- a silly horror: SQUELCH!, a ghost's BOO!
		sting = cue(9042321434, "Pocket Ghost - Sting 1", APM, 4, 0.5),
		bed = cue(9042321275, "Pocket Ghost - 60", APM, 61, 0.4),
	},
	["The Last Usher"] = { -- a slow western with a showdown
		sting = cue(1842188243, "Western Sting OL 1a", APM, 6, 0.5),
		bed = cue(1842188354, "High Noon", APM, 51, 0.4),
	},
	["Ciak Ciak in Space"] = { -- the Pellicano's space adventure
		sting = cue(1836473422, "Victory Fanfare Sting", APM, 10, 0.45),
		bed = cue(1842008726, "Into the Blue Sky (b 60)", APM, 61, 0.4),
	},
	["Love in Row F"] = { -- a romance: hearts, a lean, fireworks
		sting = cue(125706237686412, "Glistening Harp - Sting", APM, 4, 0.5),
		bed = cue(9045322527, "Hollywood Romance", APM, 135, 0.4),
	},
	["Revenge of the Nachos"] = { -- a monster film: a giant nacho, salsa from the sky
		sting = cue(1837950656, "Brute Force Sting 3", APM, 6, 0.45),
		bed = cue(1835323368, "Villain's Lair 60A", APM, 62, 0.4),
	},
	-- The second reel (D-073). Picked by name and length like the first:
	-- Andres keeps or swaps each one by ear (docs/32 section 4).
	["Captain Shush"] = { -- a superhero who silences phones
		sting = cue(1842059855, "A Superhero Awakens (sting)", APM, 7, 0.5),
		bed = cue(1842058024, "A Superhero Awakens (a 60)", APM, 60, 0.4),
	},
	["One Adult, Please"] = { -- three kids sneaking in under one coat
		sting = cue(9045118431, "Sneaky Schemes - Tag1", APM, 5, 0.5),
		bed = cue(9045117895, "Sneaky Schemes - 60", APM, 61, 0.4),
	},
	["Rex Can't Reach"] = { -- a dinosaur comedy: ROAR!, tiny arms, BURP!
		sting = cue(9048064837, "Funny Bones (Sting)", APM, 6, 0.5),
		bed = cue(1835780881, "Jungle Adventure", APM, 154, 0.4),
	},
	["The Butter Did It"] = { -- a detective film in the rain
		sting = cue(1842853798, "Case Cracker - Sting", APM, 8, 0.5),
		bed = cue(1842183430, "Detective Noir", APM, 61, 0.4),
	},
	["Rescue Me Later"] = { -- a knight, a dragon, a princess watching a film
		sting = cue(9045868459, "Medieval (sting b)", APM, 8, 0.5),
		bed = cue(1836102180, "Medieval Fantasy Cartoon Action", APM, 68, 0.4),
	},
	["Don't Feed the Shark"] = { -- a lazy beach day, a fin, a shark in a bib
		sting = cue(9038648999, "Sea Breeze - Sting 1", APM, 4, 0.5),
		bed = cue(9038648360, "Sea Breeze - 60", APM, 60, 0.4),
	},
	["Granny's Grand Prix"] = { -- a race that Granny wins
		sting = cue(9043512323, "Move to the Finish Line (sting a)", APM, 4, 0.5),
		bed = cue(9043511349, "Move to the Finish Line (a 60)", APM, 60, 0.4),
	},
} :: { [string]: FilmMusic }

-- THE MIX: when and how loud things play (MusicController, Logic/FilmAudio).
Audio.mix = {
	lobbyFade = 3, -- seconds: a lobby track fades into the next
	filmNear = 40, -- studs from a screen: its music and audience at full volume
	filmFar = 110, -- studs: silent from here (a screen's sounds fade between the two)
	lobbyUnder = 0, -- the lobby music's share while you stand where a film is at full volume (0: only the film is heard)
	stingFade = 0.8, -- seconds: the sting fades out as the bed comes in
	bedFade = 1.2, -- seconds: the bed fades in at the first scene
	outFade = 2.5, -- seconds: the bed fades out over the end of THE END
	dip = 0.45, -- the film's music under an audience moment (share of its volume)
	dipSeconds = 1.6, -- how long a moment holds the dip (FilmMoments: a reaction lasts about 1.6 s)
	crowdFull = 12, -- guests watching for the audience's sounds at full volume
	crowdLeast = 0.35, -- their share with one guest watching
	uiGap = 0.3, -- seconds: a toast's chime waits this long after another menu sound (one at a time)
}

-- Freezes a table and everything in it.
local function deepFreeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			deepFreeze(child)
		end
		table.freeze(value)
	end
end
deepFreeze(Audio)

return Audio
