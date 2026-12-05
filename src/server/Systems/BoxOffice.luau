--!strict
-- BoxOffice: the first playable loop.
--   Guests line up -> player sells a ticket at the counter -> that guest wants
--   a snack -> player serves popcorn at the snack bar -> cash -> upgrades.
--
-- MVP placeholder: guests are a number per player (GuestQueue). The creature
-- NPC milestone will draw that many guests in line, using the same state.
--
-- Counters are any BasePart tagged "TicketCounter" or "SnackCounter" (tag them
-- in Studio with the Tag Editor). ProximityPrompt.Triggered fires on the
-- SERVER, so no RemoteEvent is needed; we still check distance and cooldown.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Logic:WaitForChild("Economy"))
local GuestQueue = require(Logic:WaitForChild("GuestQueue"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))

local TICKET_TAG = "TicketCounter"
local SNACK_TAG = "SnackCounter"
local TICK_SECONDS = 0.5

local BoxOffice = {}

local queues: { [Player]: GuestQueue.State } = {}
local limiter = RateLimiter.new(Config.INTERACT_COOLDOWN_SECONDS)

local function publish(player: Player, state: GuestQueue.State)
	player:SetAttribute("GuestsWaiting", state.waiting)
	player:SetAttribute("SnackOrders", state.snackOrders)
end

local function maxWaiting(player: Player): number
	return Config.GUEST_QUEUE_BASE_MAX + Config.GUEST_QUEUE_MAX_PER_LEVEL * Upgrades.level(player, "Lobby")
end

local function isNear(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= Config.INTERACT_MAX_DISTANCE
end

-- Shared checks for both counters. Returns the player's queue if allowed.
local function canInteract(player: Player, part: BasePart): GuestQueue.State?
	if not limiter:allow(player, os.clock()) then
		return nil
	end
	if not isNear(player, part) then
		return nil
	end
	return queues[player]
end

local function onSellTicket(player: Player, part: BasePart)
	local state = canInteract(player, part)
	if state == nil or not GuestQueue.sellTicket(state) then
		return
	end
	local price = Economy.salePrice(Upgrades.level(player, "TicketBooth"), {
		basePrice = Config.TICKET_BASE_PRICE,
		pricePerLevel = Config.TICKET_PRICE_PER_LEVEL,
	})
	Cash.add(player, price, "ticket")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.ticketsSold += 1
	end
	publish(player, state)
end

local function onServeSnack(player: Player, part: BasePart)
	local state = canInteract(player, part)
	if state == nil or not GuestQueue.serveSnack(state) then
		return
	end
	local price = Economy.salePrice(Upgrades.level(player, "PopcornMachine"), {
		basePrice = Config.SNACK_BASE_PRICE,
		pricePerLevel = Config.SNACK_PRICE_PER_LEVEL,
	})
	Cash.add(player, price, "snack")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.snacksSold += 1
	end
	publish(player, state)
end

local function setupCounter(instance: Instance, actionText: string, handler: (Player, BasePart) -> ())
	if not instance:IsA("BasePart") then
		warn(`[BoxOffice] {instance:GetFullName()} is tagged but is not a part`)
		return
	end
	local part = instance
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = part.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.INTERACT_MAX_DISTANCE - 2
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		handler(player, part)
	end)
	prompt.Parent = part
end

local function watchTag(tag: string, actionText: string, handler: (Player, BasePart) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
		setupCounter(instance, actionText, handler)
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		setupCounter(instance, actionText, handler)
	end
end

-- For the /guests dev command.
function BoxOffice.addGuestsForTesting(player: Player, count: number)
	local state = queues[player]
	if state then
		state.waiting = math.clamp(state.waiting + count, 0, 999)
		publish(player, state)
	end
end

function BoxOffice.init() end

function BoxOffice.start()
	watchTag(TICKET_TAG, "Sell ticket", onSellTicket)
	watchTag(SNACK_TAG, "Serve popcorn", onServeSnack)

	PlayerData.onLoaded(function(player)
		local state = GuestQueue.new()
		queues[player] = state
		publish(player, state)
	end)
	Players.PlayerRemoving:Connect(function(player)
		queues[player] = nil
		limiter:forget(player)
	end)

	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < TICK_SECONDS then
			return
		end
		local step = accumulated
		accumulated = 0
		for player, state in queues do
			if GuestQueue.tick(state, step, Config.GUEST_ARRIVAL_SECONDS, maxWaiting(player)) > 0 then
				publish(player, state)
			end
		end
	end)
end

return BoxOffice
