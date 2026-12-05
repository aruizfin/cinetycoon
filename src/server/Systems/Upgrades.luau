--!strict
-- Upgrades: buying levels for the ticket booth and the popcorn machine.
-- (The "Bigger Lobby" upgrade is gone: build mode sets the line's length.)
-- Shows the full secure-remote pattern; copy it for every new remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Logic"):WaitForChild("Economy"))
local RateLimiter = require(Shared:WaitForChild("Logic"):WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Remotes = require(Systems:WaitForChild("Remotes"))

local Upgrades = {}

local limiter = RateLimiter.new(0.25)

local function attributeName(upgradeId: string): string
	return `Upgrade_{upgradeId}`
end

function Upgrades.level(player: Player, upgradeId: string): number
	local profile = PlayerData.get(player)
	if profile == nil then
		return 0
	end
	return profile.upgrades[upgradeId] or 0
end

-- Mirrors upgrade levels onto the Player as attributes so the client HUD can
-- show them. Attributes are display-only; the server reads the profile.
function Upgrades.publish(player: Player)
	for id in Config.Upgrades do
		player:SetAttribute(attributeName(id), Upgrades.level(player, id))
	end
end

local function onRequestUpgrade(player: Player, upgradeId: unknown)
	-- 1. Types: never assume the client sent what you expect.
	if typeof(upgradeId) ~= "string" then
		return
	end
	-- 2. Rate limit.
	if not limiter:allow(player, os.clock()) then
		return
	end
	-- 3. Data loaded?
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	-- 4. Is it a real upgrade? (Config lookup, never trust the client's name)
	local def = Config.Upgrades[upgradeId]
	if def == nil then
		return
	end
	-- 5. Price computed by the SERVER, never sent by the client.
	local owned = profile.upgrades[def.id] or 0
	local cost = Economy.upgradeCost(owned, def)
	if cost == nil then
		return -- already maxed
	end
	if not Cash.trySpend(player, cost, `upgrade:{def.id}`) then
		return
	end
	profile.upgrades[def.id] = owned + 1
	player:SetAttribute(attributeName(def.id), owned + 1)
end

function Upgrades.init() end

function Upgrades.start()
	Remotes.get("RequestUpgrade").OnServerEvent:Connect(onRequestUpgrade)
	PlayerData.onLoaded(function(player)
		Upgrades.publish(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
end

return Upgrades
