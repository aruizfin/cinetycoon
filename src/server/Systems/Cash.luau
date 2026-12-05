--!strict
-- Cash: the only way money changes. Server-only.
-- Every change goes through Economy (pure, tested) and updates the leaderboard.
-- Never add a RemoteEvent that lets the client say "give me X cash".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("Economy"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local Cash = {}

local function updateLeaderstats(player: Player, amount: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	if value and value:IsA("NumberValue") then
		value.Value = amount
	end
end

function Cash.get(player: Player): number
	local profile = PlayerData.get(player)
	return if profile then profile.cash else 0
end

-- `reason` is for logs and future analytics (e.g. "ticket", "snack", "dev").
function Cash.add(player: Player, amount: number, reason: string): boolean
	local profile = PlayerData.get(player)
	if profile == nil then
		return false
	end
	local ok, result = pcall(Economy.addCash, profile.cash, amount)
	if not ok then
		warn(`[Cash] rejected add of {amount} for {player.UserId} ({reason}): {result}`)
		return false
	end
	profile.cash = result
	updateLeaderstats(player, profile.cash)
	return true
end

function Cash.trySpend(player: Player, cost: number, _reason: string): boolean
	local profile = PlayerData.get(player)
	if profile == nil then
		return false
	end
	local ok, newBalance = Economy.trySpend(profile.cash, cost)
	if ok then
		profile.cash = newBalance
		updateLeaderstats(player, profile.cash)
	end
	return ok
end

-- Rebuilds the leaderboard value from the profile (after a dev reset).
function Cash.refresh(player: Player)
	updateLeaderstats(player, Cash.get(player))
end

function Cash.init() end

function Cash.start()
	PlayerData.onLoaded(function(player, profile)
		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		local value = Instance.new("NumberValue")
		value.Name = "Cash"
		value.Value = profile.cash
		value.Parent = leaderstats
		leaderstats.Parent = player
	end)
end

return Cash
