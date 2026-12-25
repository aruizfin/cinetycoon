--!strict
-- FilmLoop: which films a cinema owns and which one each show plays
-- (Decision D-083, PROPOSED; docs/34-FILM-UNLOCKS.md). Pure: one State per
-- cinema, on plain numbers. The server (Systems/Shows) picks each show's
-- film a few seconds before its doors open (Config.FILM_PICK_LEAD_SECONDS)
-- and puts it on the screen model (attributeFor, encode); the screen's
-- sign, film, music and crowd read it there (titleOf). So every client
-- sees the same film, and a pick never changes once made: a film won in
-- the middle of a show doesn't swap the film on any screen.
--
-- The rules:
--   1. A cinema plays only the films its save owns (owned): the opening
--      reel (Config.OPENING_FILMS), the films it won, and the film of any
--      goal it has done. A film once owned stays.
--   2. A film just won goes first (premiere): the next show picked whose
--      doors haven't opened yet, or only just have (LATE_PICK_SECONDS),
--      plays it as its PREMIERE (not a show well on its way, as a screen
--      just put down has), then it joins every screen's loop.
--   3. Otherwise each screen plays the films its cinema owns in
--      Config.FILM_TITLES order, one after the other, from its own place:
--      a screen's first film is its share of a show of the way round the
--      list (offset). With every film owned, a screen plays exactly what
--      it did before D-083 (PR 82).
--   4. A film doesn't come back, on any screen, within `comeback` seconds
--      of its last show (Config.FILM_COMEBACK_SECONDS) while another can
--      play: a premiere isn't followed by the same film when its screen's
--      loop gets there, and 2 screens never play one film close together.

local FilmLoop = {}

-- A pick is made before the doors open, but a server that stalls there (or
-- the /skip dev command, which jumps to just after) makes it late: up to
-- this many seconds late, the show still takes a premiere (rule 2).
local LATE_PICK_SECONDS = 2

-- The numbers the rules use, from Config.
export type Rules = {
	titles: { string }, -- every film, in loop order (Config.FILM_TITLES)
	stagger: { number }, -- each slot's share of a show (Config.SHOW_STAGGER)
	comeback: number, -- seconds (Config.FILM_COMEBACK_SECONDS, rule 4)
}

-- What a show plays.
export type Pick = {
	show: number, -- the screen's show (Showtimes.showAt)
	title: string, -- "" only for a cinema that owns no film
	premiere: boolean, -- the film's first show since it was won (rule 2)
	startsAt: number, -- when the show's doors open
}

type Screen = {
	at: number, -- index in the titles of the last film its loop played (premieres don't count); 0 = none yet
	picks: { [number]: Pick }, -- by show
}

export type State = {
	screens: { [number]: Screen }, -- by screen id
	lastStart: { [string]: number }, -- title -> when its last show picked starts, on any screen
	premieres: { string }, -- films won, waiting for their first show
}

-- The screen attributes a show's pick goes in, by the show's parity: the
-- next show's pick goes up while the show on now still reads its own.
FilmLoop.ATTRIBUTES = { "ShowFilm0", "ShowFilm1" }

function FilmLoop.new(): State
	return { screens = {}, lastStart = {}, premieres = {} }
end

-- OWNING ---------------------------------------------------------------------------

-- The films a save owns (rule 1), as a set of titles, only titles in
-- `titles`: the opening reel, the films it won and the films of its goals
-- done (so a goal given a film after a save did it gives that save the
-- film too).
function FilmLoop.owned(
	titles: { string },
	opening: { string },
	won: { string },
	goalFilms: { string }
): { [string]: boolean }
	local known: { [string]: boolean } = {}
	for _, title in titles do
		known[title] = true
	end
	local owned: { [string]: boolean } = {}
	for _, list in { opening, won, goalFilms } do
		if type(list) ~= "table" then
			continue -- a broken save's list: Films cleans it on load
		end
		for _, title in list do
			if known[title] then
				owned[title] = true
			end
		end
	end
	return owned
end

-- A saved list of films won made safe: titles in `titles` only, each
-- once, in their order. Saves come from outside the code.
function FilmLoop.clean(saved: any, titles: { string }): { string }
	local set: { [string]: boolean } = {}
	if type(saved) == "table" then
		for _, title in saved do
			if type(title) == "string" then
				set[title] = true
			end
		end
	end
	local clean: { string } = {}
	for _, title in titles do
		if set[title] then
			table.insert(clean, title)
		end
	end
	return clean
end

-- How many films of `titles` the set owns.
function FilmLoop.count(titles: { string }, owned: { [string]: boolean }): number
	local count = 0
	for _, title in titles do
		if owned[title] then
			count += 1
		end
	end
	return count
end

-- PICKING --------------------------------------------------------------------------

-- How far round a list of `count` films the screen in `slot` starts: its
-- share of a show (`stagger`) of the way round, so the screens spread over
-- the list as they spread over a show, and a film comes back on another
-- screen as late as it can. With 14 films the 2nd screen (half a show
-- after the 1st) starts 7 films on: a film it plays came on the 1st screen
-- 8 minutes before (6.5 shows), not 37 s (playtest 2026-12-25, finding 2).
-- With 3 or 4 screens a film comes back on another one after at least
-- 3.25 shows, 4 minutes.
function FilmLoop.offset(stagger: { number }, count: number, slot: number): number
	local shares = #stagger
	if count <= 0 or shares == 0 then
		return 0
	end
	local share = stagger[(slot - 1) % shares + 1]
	return (-math.floor(share * (count - 1) + 0.5)) % count
end

-- A film just won (rule 2): it premieres on the next screen to pick.
function FilmLoop.premiere(state: State, title: string)
	if table.find(state.premieres, title) == nil then
		table.insert(state.premieres, title)
	end
end

local function screenOf(state: State, screen: number): Screen
	local found = state.screens[screen]
	if found then
		return found
	end
	local made: Screen = { at = 0, picks = {} }
	state.screens[screen] = made
	return made
end

local function tooSoon(state: State, title: string, startsAt: number, comeback: number): boolean
	local last = state.lastStart[title]
	return last ~= nil and math.abs(startsAt - last) < comeback
end

-- Where in `titles` a screen's loop starts (rule 3): the film its share of
-- a show of the way round the owned films, from where the 1st screen's
-- list starts at this show. Returns the index before it (its loop takes
-- the next owned film after `at`).
local function startAt(rules: Rules, owned: { [string]: boolean }, slot: number, show: number): number
	local list: { number } = {}
	for index, title in rules.titles do
		if owned[title] then
			table.insert(list, index)
		end
	end
	local count = #list
	if count == 0 then
		return 0
	end
	return list[(show + FilmLoop.offset(rules.stagger, count, slot)) % count + 1] - 1
end

-- The pick made for a screen's show, or nil while it has none.
function FilmLoop.picked(state: State, screen: number, show: number): Pick?
	local loop = state.screens[screen]
	return if loop then loop.picks[show] else nil
end

-- The film a screen's show plays: the pick made before, or a new one (rules
-- 2 to 4). `slot` is the screen's place in the order screens were put down
-- (1 = the first), `startsAt` when the show's doors open, `now` the time.
function FilmLoop.pick(
	state: State,
	rules: Rules,
	owned: { [string]: boolean },
	screen: number,
	slot: number,
	show: number,
	startsAt: number,
	now: number
): Pick
	local loop = screenOf(state, screen)
	local made = loop.picks[show]
	if made then
		return made
	end

	local title: string? = nil
	local premiere = false
	while title == nil and #state.premieres > 0 and now - startsAt <= LATE_PICK_SECONDS do
		local won = table.remove(state.premieres, 1) :: string
		if owned[won] then
			title, premiere = won, true
		end
	end

	if title == nil then
		local titles = rules.titles
		local count = #titles
		if loop.at == 0 then
			loop.at = startAt(rules, owned, slot, show)
		end
		-- The next film it owns that isn't too soon back; failing that, the
		-- next film it owns.
		for pass = 1, 2 do
			for step = 1, count do
				local index = (loop.at + step - 1) % count + 1
				local candidate = titles[index]
				if
					owned[candidate]
					and (pass == 2 or not tooSoon(state, candidate, startsAt, rules.comeback))
				then
					title = candidate
					loop.at = index
					break
				end
			end
			if title then
				break
			end
		end
	end

	local chosen = title or ""
	local pick: Pick = { show = show, title = chosen, premiere = premiere, startsAt = startsAt }
	loop.picks[show] = pick
	if chosen ~= "" then
		local last = state.lastStart[chosen]
		if last == nil or startsAt > last then
			state.lastStart[chosen] = startsAt
		end
	end
	return pick
end

-- Forgets a screen's picks from before `show` - 1 (the show before the one
-- on now can still be read for a moment, by a client whose clock is a
-- little behind).
function FilmLoop.prune(state: State, screen: number, show: number)
	local loop = state.screens[screen]
	if loop == nil then
		return
	end
	for old in loop.picks do
		if old < show - 1 then
			loop.picks[old] = nil
		end
	end
end

-- A screen was sold: its loop goes. (If it comes back it starts afresh.)
function FilmLoop.forget(state: State, screen: number)
	state.screens[screen] = nil
end

-- ON THE SCREEN -------------------------------------------------------------------

-- The attribute a show's pick goes in.
function FilmLoop.attributeFor(show: number): string
	return FilmLoop.ATTRIBUTES[show % 2 + 1]
end

-- A pick as the attribute's text: "show|premiere|title".
function FilmLoop.encode(pick: Pick): string
	return `{pick.show}|{if pick.premiere then 1 else 0}|{pick.title}`
end

-- The show, title and premiere flag in an attribute's value; nil for
-- anything else.
function FilmLoop.decode(value: unknown): (number?, string?, boolean)
	if type(value) ~= "string" then
		return nil, nil, false
	end
	local show, flag, title = string.match(value, "^(%-?%d+)|([01])|(.*)$")
	if show == nil or flag == nil or title == nil then
		return nil, nil, false
	end
	return tonumber(show), title, flag == "1"
end

-- The film a screen plays at `show`, from its two attributes (ShowFilm0,
-- ShowFilm1), and whether it is a premiere; nil while the server hasn't
-- picked it (a client should show no title then, not a wrong one).
function FilmLoop.titleOf(show: number, first: unknown, second: unknown): (string?, boolean)
	local value = if show % 2 == 0 then first else second
	local picked, title, premiere = FilmLoop.decode(value)
	if picked ~= show or title == nil or title == "" then
		return nil, false
	end
	return title, premiere
end

return FilmLoop
