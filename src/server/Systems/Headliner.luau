--!strict
-- Headliner: the star guest a cinema has to earn (D-103). [MVP]
-- Ciak Ciak Pellicano, whose statue stands on the plaza, stays away until
-- the cinema has 3 cinema stars (Systems/Appeal, D-082). The rules and their
-- reasons are in Logic/Headliner, his numbers in Config.Headliner.
--
-- BoxOffice asks who stays away from a cinema (`away`) as it picks each star.
-- This system only counts: the cinema's stars and the goal that asks for
-- them, both the server's own. The moment they earn him he waits at the door
-- with the other stars (Systems/StarWait) until his owner can see him.
--
-- Player attribute (display only: the star banners, the CINEMA STARS card,
-- the goal's pill, the statue's plaque):
--   Headliner   "away", "coming" (his first visit is on its way) or
--               "visits"; unset until the cinema is first counted
--
-- Nothing is saved: the goal is (profile.goals), and the stars come from the
-- layout. A player who leaves before he came meets him as their next star.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Logic:WaitForChild("Headliner"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Appeal = require(Systems:WaitForChild("Appeal"))
local StarWait = require(Systems:WaitForChild("StarWait"))

local ATTRIBUTE = "Headliner"
local TICK_SECONDS = 0.5

local Headliner = {}

local states: { [Player]: Rules.State } = {}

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
	local rules = Config.Headliner
	if Rules.count(state, rules, Appeal.stars(player), Headliner.goalDone(player)) then
		StarWait.add(player, { rarity = rules.tier, species = rules.species, patient = true })
	end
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
		StarWait.clear(player)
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
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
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
