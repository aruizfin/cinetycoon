--!strict
-- Settings: the player's settings (docs/05-UI.md section 8, SettingsRules):
-- how loud the sounds are, full or low effects, and whether other cinemas'
-- guests are drawn. Saved in the profile (save v11), so they follow the
-- player to another device, and mirrored onto the Player as attributes
-- ("Setting_sounds", ...) for their own client to read.
--
-- The client asks with RequestSetting(key, value). Like every remote, the
-- server checks the types, a rate limit (per setting, so turning two at once
-- works), that the data is loaded, and that the key and the value are
-- allowed. Settings change only what that player's screen draws and plays:
-- they never touch money, and nobody else sees them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))
local SettingsRules = require(Logic:WaitForChild("SettingsRules"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))

local COOLDOWN = 0.2 -- seconds between two changes of one setting (the client sends at most one per 0.3 s)

local Settings = {}

local limiters: { [string]: RateLimiter.RateLimiter } = {}
for key in SettingsRules.RULES do
	limiters[key] = RateLimiter.new(COOLDOWN)
end

-- Mirrors every setting onto the Player's attributes: the saved value, or
-- the default for one the player never changed.
function Settings.publish(player: Player)
	local profile = PlayerData.get(player)
	local saved = if profile then profile.settings else nil
	for key in SettingsRules.RULES do
		player:SetAttribute(SettingsRules.attribute(key), SettingsRules.value(saved, key))
	end
end

local function onRequestSetting(player: Player, key: unknown, value: unknown)
	-- 1. Types.
	if typeof(key) ~= "string" then
		return
	end
	-- 2. A setting we know, and its rate limit.
	local limiter = limiters[key]
	if not limiter or not limiter:allow(player, os.clock()) then
		return
	end
	-- 3. Data loaded?
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	-- 4. An allowed value (SettingsRules): a whole volume step, or one of a
	-- choice's options.
	local allowed = SettingsRules.check(key, value)
	if allowed == nil then
		return
	end
	if type(profile.settings) ~= "table" then
		profile.settings = {} -- a broken save, before onLoaded cleaned it
	end
	profile.settings[key] = allowed
	player:SetAttribute(SettingsRules.attribute(key), allowed)
end

function Settings.init() end

function Settings.start()
	Remotes.get("RequestSetting").OnServerEvent:Connect(onRequestSetting)
	PlayerData.onLoaded(function(player, profile)
		-- Junk in a save (by hand, or from a bug) never reaches a client.
		profile.settings = SettingsRules.clean(profile.settings)
		Settings.publish(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:forget(player)
		end
	end)
end

return Settings
