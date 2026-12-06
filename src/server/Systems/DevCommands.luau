--!strict
-- DevCommands: chat commands for testing, e.g. "/cash 500" (adds $500),
-- "/setcash 100" (exactly $100: tests what you can't afford), "/guests 10",
-- "/legendary", "/skip" (to the next film's end; "/skip 30" = 30 seconds
-- ahead), "/staff 3" (every staff member hired and trained to level 3; 0
-- lets them go), "/menu 2" (every snack on the menu at level 2; 0 takes
-- them off and leaves popcorn, D-032), "/tutorial" (the new-player guide
-- again, on any save), "/resetdata". They save hours of grinding when
-- testing late-game states and rare guests.
--
-- Gate: always on in Studio; in live servers only for DEV_USER_IDS.
-- The check runs on the SERVER inside every command. Hiding a button on the
-- client is not security.
-- Commands go through the same systems as real gameplay (Cash.add, etc.), so
-- testing with them tests the real code paths.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local BoxOffice = require(Systems:WaitForChild("BoxOffice"))
local Land = require(Systems:WaitForChild("Land"))
local Build = require(Systems:WaitForChild("Build"))
local Shows = require(Systems:WaitForChild("Shows"))
local Onboarding = require(Systems:WaitForChild("Onboarding"))

-- TODO(team): add each teammate's Roblox UserId (profile URL number).
local DEV_USER_IDS: { [number]: true } = {
	-- [123456789] = true,
}

local DevCommands = {}

local function isAuthorized(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return DEV_USER_IDS[player.UserId] == true
end

type Handler = (player: Player, args: { string }) -> ()

local COMMANDS: { [string]: Handler } = {
	cash = function(player, args)
		local amount = tonumber(args[1]) or 1000
		Cash.add(player, math.max(amount, 0), "dev")
	end,
	setcash = function(player, args)
		local target = math.max(0, math.floor(tonumber(args[1]) or 0))
		local balance = Cash.get(player)
		if target > balance then
			Cash.add(player, target - balance, "dev")
		elseif target < balance then
			Cash.trySpend(player, balance - target, "dev")
		end
	end,
	guests = function(player, args)
		BoxOffice.addGuestsForTesting(player, tonumber(args[1]) or 5)
	end,
	legendary = function(player, args)
		BoxOffice.addGuestsForTesting(player, tonumber(args[1]) or 1, "Legendary")
	end,
	staff = function(player, args)
		local profile = PlayerData.get(player)
		if profile == nil then
			return
		end
		local level = math.clamp(math.floor(tonumber(args[1]) or 1), 0, 10)
		for id, def in Config.Upgrades do
			if def.category == "Staff" then
				profile.upgrades[id] = math.min(level, def.maxLevel)
			end
		end
		Upgrades.publish(player)
	end,
	menu = function(player, args)
		local profile = PlayerData.get(player)
		if profile == nil then
			return
		end
		local level = math.clamp(math.floor(tonumber(args[1]) or 1), 0, 10)
		for _, item in Config.SnackMenu.items do
			local def = Config.Upgrades[item.upgrade]
			if def and not item.starter then
				profile.upgrades[item.upgrade] = math.min(level, def.maxLevel)
			end
		end
		Upgrades.publish(player)
	end,
	skip = function(player, args)
		Shows.skipForTesting(player, tonumber(args[1]))
	end,
	tutorial = function(player)
		Onboarding.restart(player)
	end,
	resetdata = function(player)
		if PlayerData.resetForTesting(player) then
			Cash.refresh(player)
			Upgrades.publish(player)
			Land.refresh(player) -- back to the start tiles
			Build.refresh(player) -- back to the starter cinema
		end
	end,
}

local function register(name: string, handler: Handler)
	local command = Instance.new("TextChatCommand")
	command.Name = `Dev_{name}`
	command.PrimaryAlias = `/{name}`
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player == nil or not isAuthorized(player) then
			return
		end
		local args = string.split(text, " ")
		table.remove(args, 1) -- drop the "/name" part
		handler(player, args)
	end)
end

function DevCommands.init() end

function DevCommands.start()
	for name, handler in COMMANDS do
		register(name, handler)
	end
end

return DevCommands
