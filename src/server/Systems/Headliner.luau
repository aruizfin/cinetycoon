--!strict
-- Headliner: the star guest a cinema has to earn (D-103, PROPOSED). [MVP]
-- Ciak Ciak Pellicano, whose statue stands on the plaza, stays away until
-- the cinema has 3 cinema stars (Systems/Appeal, D-082). The rules and their
-- reasons are in Logic/Headliner, his numbers in Config.Headliner.
--
-- BoxOffice asks who stays away from a cinema (`away`) as it picks each star,
-- and whether his first visit is due (`due`) as each guest comes. This
-- system only counts: the cinema's stars and the goal that asks for them,
-- both the server's own.
--
-- Player attribute (display only: the star banners, the CINEMA STARS card,
-- the goal's pill, the statue's plaque):
--   Headliner   "away", "coming" (his first visit is on its way) or
--               "visits"; unset until the cinema is first counted
--
-- The HeadlinerReady remote is a client's hint that its player can see the
-- street, or can't (build mode is open): when a visit it already earned
-- starts. A client that lies only moves its own visit.
--
-- Nothing is saved: the goal is (profile.goals), and the stars come from the
-- layout. A player who leaves before he came meets him as their next star.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Logic:WaitForChild("Headliner"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Appeal = require(Systems:WaitForChild("Appeal"))

local ATTRIBUTE = "Headliner"
local TICK_SECONDS = 0.5
local READY_COOLDOWN_SECONDS = 0.2

local Headliner = {}

local states: { [Player]: Rules.State } = {}
local limiter = RateLimiter.new(READY_COOLDOWN_SECONDS)

-- Whether the player did the goal that asks for his stars (in their save).
function Headliner.goalDone(player: Player): boolean
	local profile = PlayerData.get(player)
	return profile ~= nil and table.find(profile.goals, Config.Headliner.goal) ~= nil
end

local function publish(player: Player, state: Rules.State)
	local status = Rules.status(state)
	if player:GetAttribute(ATTRIBUTE) ~= status then
		player:SetAttribute(ATTRIBUTE, status)
	end
end

-- Counts the cinema's stars as they are now.
local function count(player: Player)
	local state = states[player]
	if state == nil or Appeal.score(player) == nil then
		return -- its cinema isn't counted yet
	end
	Rules.count(state, Config.Headliner, Appeal.stars(player), Headliner.goalDone(player), os.clock())
	publish(player, state)
end

-- PUBLIC API ---------------------------------------------------------------

-- How he stands with this player's cinema (nil before it is counted).
function Headliner.status(player: Player): Rules.Status?
	local state = states[player]
	return if state and state.counted then Rules.status(state) else nil
end

-- The species that don't come to this player's cinema now (SpeciesPick's
-- `away`).
function Headliner.away(player: Player): { [string]: boolean }
	return Rules.away(states[player] or Rules.new(), Config.Headliner, Headliner.goalDone(player))
end

-- Whether this player's next guest is him, on his first visit.
function Headliner.due(player: Player): boolean
	local state = states[player]
	return state ~= nil and Rules.due(state, Config.Headliner, os.clock())
end

-- He is walking in to this player's cinema.
function Headliner.arrived(player: Player)
	local state = states[player]
	if state then
		Rules.arrived(state)
		publish(player, state)
	end
end

-- Starts over, as if the player had just joined (/luck new, /resetdata).
function Headliner.refresh(player: Player)
	if states[player] then
		states[player] = Rules.new()
		count(player)
	end
end

function Headliner.init() end

function Headliner.start()
	PlayerData.onLoaded(function(player)
		states[player] = Rules.new()
		count(player)
	end)
	-- As it happens, so the star's banner knows he is on his way.
	Appeal.onChanged(count)
	-- client -> server: (free: boolean).
	Remotes.get("HeadlinerReady").OnServerEvent:Connect(function(player: Player, free: unknown)
		local state = states[player]
		if state == nil or type(free) ~= "boolean" or not limiter:allow(player, os.clock()) then
			return
		end
		Rules.setFree(state, free, os.clock())
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		limiter:forget(player)
	end)
	-- A cinema's first count with no star at all, and a goal done, fire
	-- nothing here: look often.
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			for player in states do
				count(player)
			end
		end
	end)
end

return Headliner
