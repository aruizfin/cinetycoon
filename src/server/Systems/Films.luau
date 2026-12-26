--!strict
-- Films: the films each player owns (Decision D-083, PROPOSED;
-- docs/34-FILM-UNLOCKS.md). [Release]
--
-- A new save owns the opening reel (Config.OPENING_FILMS, 6 films) and
-- wins the other 8 from goals (Logic/GoalChain, `film`): Goals calls
-- unlock when it pays one. A save from before v18 owns every film
-- (ProfileSchema). A film once owned stays: the owned set is the opening
-- reel, the films won (profile.films) and the film of every goal done
-- (Logic/FilmLoop.owned), worked out from the save each time.
--
-- Shows asks which films a cinema owns when it picks a show's film, and
-- hears of each film won (onUnlocked) so it premieres on the next show.
-- The player's client hears it on the FilmUnlocked remote: the NEW FILM
-- banner. No request from a client can unlock a film.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))

local Films = {}

local unlockedCallbacks: { (Player, string) -> () } = {}

local function isFilm(title: string): boolean
	return table.find(Config.FILM_TITLES, title) ~= nil
end

-- The films of the goals done. `goals` is the save's list: this can run
-- before Goals has checked it (the first show is picked as the cinema loads).
local function goalFilms(goals: unknown): { string }
	local list: { string } = {}
	if type(goals) ~= "table" then
		return list
	end
	for _, id in goals :: { any } do
		local goal = GoalChain.byId[id]
		local film = if goal then goal.film else nil
		if film then
			table.insert(list, film)
		end
	end
	return list
end

-- PUBLIC API ---------------------------------------------------------------

-- The films the player owns, as a set of titles (a new table each time).
-- Before their save loads: the opening reel.
function Films.owned(player: Player): { [string]: boolean }
	local profile = PlayerData.get(player)
	if profile == nil then
		return FilmLoop.owned(Config.FILM_TITLES, Config.OPENING_FILMS, {}, {})
	end
	return FilmLoop.owned(Config.FILM_TITLES, Config.OPENING_FILMS, profile.films, goalFilms(profile.goals))
end

function Films.owns(player: Player, title: string): boolean
	return Films.owned(player)[title] == true
end

-- How many films the player owns.
function Films.count(player: Player): number
	return FilmLoop.count(Config.FILM_TITLES, Films.owned(player))
end

-- The player wins a film: it goes in their save, premieres on their next
-- show and the NEW FILM banner shows it. True when it is new to them;
-- false for a film of the opening reel, one already won, or no film.
-- (A goal's film counts as owned once the goal is done, so Goals calls
-- this as it pays: profile.films is what says it was won.)
function Films.unlock(player: Player, title: string): boolean
	local profile = PlayerData.get(player)
	if profile == nil or not isFilm(title) then
		return false
	end
	if table.find(Config.OPENING_FILMS, title) or table.find(profile.films, title) then
		return false
	end
	table.insert(profile.films, title)
	profile.films = FilmLoop.clean(profile.films, Config.FILM_TITLES)
	for _, callback in unlockedCallbacks do
		task.spawn(callback, player, title)
	end
	Remotes.get("FilmUnlocked"):FireClient(player, {
		title = title,
		owned = Films.count(player),
		total = #Config.FILM_TITLES,
	})
	return true
end

-- Runs `callback(player, title)` when a player wins a film.
function Films.onUnlocked(callback: (Player, string) -> ())
	table.insert(unlockedCallbacks, callback)
end

-- For the /films dev command: "all" gives every film (no premieres),
-- "reset" takes back every film won (the opening reel and the films of
-- goals done stay: "/goals 1" first for a new player's films), "next" wins
-- the next film not owned, with its premiere and banner. Returns what it
-- did, in words, or nil.
function Films.setForTesting(player: Player, action: string): string?
	local profile = PlayerData.get(player)
	if profile == nil then
		return nil
	end
	if action == "all" then
		profile.films = table.clone(Config.FILM_TITLES)
	elseif action == "reset" then
		profile.films = {}
	elseif action == "next" then
		local owned = Films.owned(player)
		for _, title in Config.FILM_TITLES do
			if not owned[title] then
				Films.unlock(player, title)
				return `Won "{title}": it premieres on your next show.`
			end
		end
		return "You own every film."
	end
	return `You own {Films.count(player)} of {#Config.FILM_TITLES} films.`
end

function Films.init() end

function Films.start()
	PlayerData.onLoaded(function(_player, profile)
		profile.films = FilmLoop.clean(profile.films, Config.FILM_TITLES)
	end)
end

return Films
