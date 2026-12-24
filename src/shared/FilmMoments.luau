--!strict
-- FilmMoments: the big moments of each film, when its audience reacts
-- (Decision D-064, docs/30-AUDIENCE-REACTIONS.md). At each moment the
-- guests watching that screen laugh, gasp, boo, go "aww" or cheer; one of
-- them nods off during the film and wakes with a start, and one spills
-- their popcorn. Each client acts it out on the show clock
-- (AudienceController), so every player sees it at the same moment of the
-- same film, and nothing is sent or saved.
--
-- One list for everything that keys off a film's moments: the audience
-- (AudienceController) and the film's sound (its crowd sounds and the dip
-- in the music under them). Plain data with no Roblox types and no
-- requires, so the unit tests load it (tests/FilmMoments.spec.luau checks
-- every film against its reel: each moment matches something on screen).
--
-- UNITS: `at` is seconds into the film, from 0 (the 3-2-1 leader starts) to
-- FILM_SECONDS (the film ends and its audience leaves). A 40 s film is the
-- leader (0 to 2.4), the title card (2.4 to 6), scenes 1, 2 and 3 (6 to 16,
-- 16 to 26, 26 to 36) and THE END (36 to 40): Logic/FilmReel.parts. A
-- moment in scene N at moment t (0 to 1) of it, as FilmReels keys it, is at
-- 6 + 10 * (N - 1 + t).

-- What the audience does at a moment.
export type Kind = "laugh" | "gasp" | "boo" | "aww" | "cheer"

export type Moment = {
	at: number, -- seconds into the film
	kind: Kind,
	spill: boolean?, -- someone in the audience spills their popcorn here (one moment a film at most)
	wake: boolean?, -- the film's dozers wake up here, with a start
}

export type Film = {
	moments: { Moment }, -- in time order, at least MIN_GAP apart
	dozeAt: number?, -- seconds into the film when `dozers` guests nod off (nil: nobody does)
	dozers: number?, -- how many nod off (nil: 1); they sleep until a `wake` moment, or the end
}

local FilmMoments = {}

-- The film's length these times are for (Config.FILM_SECONDS; a unit test
-- checks they are the same).
FilmMoments.FILM_SECONDS = 40

-- Every kind of moment, in a fixed order.
FilmMoments.KINDS = { "laugh", "gasp", "boo", "aww", "cheer" } :: { Kind }

-- The least time between two moments of a film, so reactions never pile up.
FilmMoments.MIN_GAP = 2.5

local function m(at: number, kind: Kind, spill: boolean?, wake: boolean?): Moment
	return { at = at, kind = kind, spill = spill, wake = wake }
end

local SPILL = true
local WAKE = true

-- By title, exactly as in Config.FILM_TITLES.
FilmMoments.byTitle = {
	["Popcorn Planet 3"] = {
		dozeAt = 13,
		moments = {
			m(11.0, "gasp"), -- scene 1 at 0.5: the rocket roars past, right overhead
			m(21.6, "cheer", SPILL, WAKE), -- scene 2 at 0.56: the ground pops, POP!
			m(29.8, "laugh"), -- scene 3 at 0.38: "HI, EARTHLING!"
		},
	},
	["The Popcorn Heist"] = {
		dozeAt = 13,
		moments = {
			m(11.0, "gasp"), -- scene 1 at 0.5: the getaway car stops, "THIS IS IT."
			m(22.0, "cheer", nil, WAKE), -- scene 2 at 0.6: the vault opens, JACKPOT!
			m(32.0, "laugh", SPILL), -- scene 3 at 0.6: popcorn flies out, "STOP THAT POPCORN!"
		},
	},
	["Night of the Sticky Floor"] = {
		dozeAt = 12,
		moments = {
			m(9.0, "gasp"), -- scene 1 at 0.3: lightning
			m(21.0, "laugh"), -- scene 2 at 0.5: SQUELCH!
			m(30.8, "gasp", SPILL, WAKE), -- scene 3 at 0.48: the ghost, BOO!
			m(34.6, "laugh"), -- scene 3 at 0.86: the ghost giggles, "hehe"
		},
	},
	["The Last Usher"] = {
		-- A slow western: two guests sleep right through it.
		dozeAt = 9,
		dozers = 2,
		moments = {
			m(23.2, "cheer"), -- scene 2 at 0.72: "SHOWTIME."
			m(30.5, "gasp", SPILL), -- scene 3 at 0.45: the showdown, "TICKET, PLEASE."
			m(35.0, "laugh"), -- scene 3 at 0.9: the cowboy hands over his ticket
		},
	},
	["Ciak Ciak in Space"] = {
		dozeAt = 9,
		moments = {
			m(20.0, "laugh", nil, WAKE), -- scene 2 at 0.4: CIAK! at a comet
			m(30.0, "gasp", SPILL), -- scene 3 at 0.4: it lands on the moon
			m(34.6, "cheer"), -- scene 3 at 0.86: CIAK! CIAK! by its flag
		},
	},
	["Love in Row F"] = {
		-- Someone sleeps through the romance.
		dozeAt = 14,
		moments = {
			m(12.0, "aww"), -- scene 1 at 0.6: hearts over the pier
			m(21.5, "boo", SPILL), -- scene 2 at 0.55: two heads lean together (EWW!)
			m(34.6, "cheer"), -- scene 3 at 0.86: fireworks and a big heart
		},
	},
	["Revenge of the Nachos"] = {
		-- Nobody sleeps through a giant nacho.
		moments = {
			m(12.0, "gasp", SPILL), -- scene 1 at 0.6: the nacho rises, CRUNCH!
			m(31.0, "cheer"), -- scene 3 at 0.5: salsa from the sky, SPLASH!
			m(34.0, "boo"), -- scene 3 at 0.8: "TO BE CONTINUED?"
		},
	},
} :: { [string]: Film }

-- The film titled `title`'s moments, or nil (a title with none).
function FilmMoments.forTitle(title: string): Film?
	return FilmMoments.byTitle[title]
end

-- The moments of `film` from just after `after` up to and including `upTo`
-- (seconds into the film), in order: what a clock that moved from `after`
-- to `upTo` has passed. Empty when `upTo` <= `after`.
function FilmMoments.between(film: Film, after: number, upTo: number): { Moment }
	local passed: { Moment } = {}
	for _, moment in film.moments do
		if moment.at > after and moment.at <= upTo then
			table.insert(passed, moment)
		end
	end
	return passed
end

-- Freezes a table and everything in it (shared by every screen).
local function deepFreeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			deepFreeze(child)
		end
		table.freeze(value)
	end
end
deepFreeze(FilmMoments.byTitle)
table.freeze(FilmMoments.KINDS)

return table.freeze(FilmMoments)
