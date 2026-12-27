--!strict
-- StarWait: star guests wait outside until their owner can see them
-- (D-103). [MVP] The rules and their reasons are in Logic/StarWait, the
-- seconds in Config.StarWait.
--
-- BoxOffice hands over every star that luck brings (`add`), Headliner the
-- one a cinema has earned, and BoxOffice lets each in when it is time
-- (`next`).
--
-- Player attribute (display only: the notice in build mode):
--   StarOutside   the rarity of the star that waits; unset when none does
--
-- The StreetInView remote is a client's hint that its player can see the
-- street, or can't (build mode is open). A client that lies only makes its
-- own stars wait, two minutes at most.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))
local Rules = require(Logic:WaitForChild("StarWait"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Appeal = require(Systems:WaitForChild("Appeal"))

local ATTRIBUTE = "StarOutside"
local TELL_COOLDOWN_SECONDS = 0.2

local StarWait = {}

local states: { [Player]: Rules.State } = {}
local limiter = RateLimiter.new(TELL_COOLDOWN_SECONDS)

local function publish(player: Player, state: Rules.State)
	local outside = Rules.outside(state)
	if player:GetAttribute(ATTRIBUTE) ~= outside then
		player:SetAttribute(ATTRIBUTE, outside)
	end
end

-- PUBLIC API ---------------------------------------------------------------

-- A star for this player's cinema: it comes in when `next` says so.
function StarWait.add(player: Player, star: Rules.Star)
	local state = states[player]
	if state then
		Rules.add(state, star, os.clock())
		publish(player, state)
	end
end

-- The star that walks in to this player's cinema now, or nil.
function StarWait.next(player: Player): Rules.Star?
	local state = states[player]
	local star = if state then Rules.next(state, Config.StarWait, os.clock()) else nil
	if state and star then
		publish(player, state)
	end
	return star
end

-- Nobody waits any more (/luck new, /resetdata).
function StarWait.clear(player: Player)
	local state = states[player]
	if state then
		Rules.clear(state)
		publish(player, state)
	end
end

function StarWait.init() end

function StarWait.start()
	PlayerData.onLoaded(function(player)
		states[player] = Rules.new()
	end)
	-- A cinema star earned has a banner of its own (StarsController).
	Appeal.onChanged(function(player, stars, before)
		local state = states[player]
		if state and stars > before then
			Rules.banner(state, os.clock())
		end
	end)
	-- client -> server: (free: boolean).
	Remotes.get("StreetInView").OnServerEvent:Connect(function(player: Player, free: unknown)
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
end

return StarWait
