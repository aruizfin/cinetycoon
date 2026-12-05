--!strict
-- BoxOffice: the core loop on each player's own plot.
--   Guests arrive with a rarity -> player sells a ticket at the counter ->
--   the guest orders a snack -> player serves popcorn (or the guest gives up)
--   -> cash, multiplied by the guest's rarity (Decision D-010).
--
-- Counters are parts tagged "TicketCounter" / "SnackCounter" inside a plot
-- (the counters players place in build mode). ProximityPrompt.Triggered
-- fires on the SERVER, so no RemoteEvent is needed; we still check the plot
-- owner, distance and cooldown.
--
-- How many guests come is set by the cinema the player built (D-021): each
-- seat brings one guest per show cycle, and the ticket line holds only as
-- many guests as the lobby in front of the ticket booth has room for. When
-- the player builds into a line, the guests past its new end leave it: out
-- of the cinema from the ticket line, on to the film from the snack line.
--
-- Showtimes (D-028, PROPOSED): a ticket is a seat. The booth sells only
-- while Shows has a seat nobody holds a ticket for, and books it with the
-- sale; otherwise it is SOLD OUT (the booth's sign says why) and the line
-- waits. A guest heads for their seat once they get popcorn or give up on
-- it (Shows.toSeat).
--
-- The NPCs you see are drawn by GuestNpcs from the state kept here.
-- After every confirmed sale we tell all clients ("ServiceFx" remote) so they
-- can play the effects (Decision D-018), and tell server listeners (onSale).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local Economy = require(Logic:WaitForChild("Economy"))
local GuestQueue = require(Logic:WaitForChild("GuestQueue"))
local Rarity = require(Logic:WaitForChild("Rarity"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Plots = require(Systems:WaitForChild("Plots"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Build = require(Systems:WaitForChild("Build"))
local Shows = require(Systems:WaitForChild("Shows"))

local TICKET_TAG = "TicketCounter"
local SNACK_TAG = "SnackCounter"
local PROMPT_NAME = "CounterPrompt"
local TICK_SECONDS = 0.5
local SOLD_OUT_NOTICE_SECONDS = 3

-- What the owner hears when they try to sell while the booth is SOLD OUT
-- (Shows.soldOut). The booth's own sign says it too (ShowController).
local SOLD_OUT_TEXT: { [string]: string } = {
	trash = "SOLD OUT: every seat has a ticket holder. Clean seats to sell more.",
	full = "SOLD OUT: full house. Build more seats, or wait for a film to end.",
	noSeats = "No tickets to sell yet: build seats in front of a screen.",
}

export type Guest = GuestQueue.Guest

export type Sale = {
	kind: "ticket" | "snack",
	guest: Guest,
	amount: number, -- cash paid, after the rarity multiplier
	multiplier: number,
	counter: BasePart,
	byStaff: boolean, -- the cashier or the snack worker made it, not the owner's hands
}

local BoxOffice = {}

local queues: { [Player]: GuestQueue.State } = {}
local limiter = RateLimiter.new(Config.INTERACT_COOLDOWN_SECONDS)
local soldOutNotice = RateLimiter.new(SOLD_OUT_NOTICE_SECONDS)
local random = Random.new()
local changedCallbacks: { (Player) -> () } = {}
local saleCallbacks: { (Player, Sale) -> () } = {}
local gaveUpCallbacks: { (Player, { Guest }) -> () } = {}
local walkedOutCallbacks: { (Player, { Guest }) -> () } = {}

local function rollRarity(): string
	return Rarity.roll(Config.RarityTiers, function()
		return random:NextNumber()
	end)
end

local function publish(player: Player, state: GuestQueue.State)
	player:SetAttribute("GuestsWaiting", #state.waiting)
	player:SetAttribute("SnackOrders", #state.snackOrders)
end

local function changed(player: Player)
	local state = queues[player]
	if state then
		publish(player, state)
	end
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- A guest whose tier announces (Legendary): the owner gets the big banner,
-- everyone else a gold toast; both see it in the chat (docs/05-UI.md 4.4).
local function announceArrivals(player: Player, guests: { Guest })
	local announce = Remotes.get("Announce")
	for _, guest in guests do
		local tier = Rarity.find(Config.RarityTiers, guest.rarity)
		if tier and tier.announce then
			local name = Creatures.nameFor(guest.rarity) or `A {string.upper(guest.rarity)} guest`
			announce:FireClient(player, `{name} is in your line! It pays x{tier.payMultiplier}.`, "legendary")
			local text =
				`A {string.upper(guest.rarity)} guest just joined the line at {player.DisplayName}'s cinema!`
			for _, other in Players:GetPlayers() do
				if other ~= player then
					announce:FireClient(other, text, "rarity")
				end
			end
		end
	end
end

-- Seconds between guests: every seat brings one guest per show cycle, and a
-- cinema with almost no seats still gets a few walk-ins (never stuck at zero).
local function arrivalSeconds(player: Player): number
	return Config.SHOW_CYCLE_SECONDS / math.max(Build.guestSeats(player), Config.MIN_GUEST_SEATS)
end

-- The ticket line is as long as the lobby you leave free (D-027), up to a cap.
local function maxWaiting(player: Player): number
	return math.min(Config.GUEST_QUEUE_MAX, Build.lineRoom(player, TICKET_TAG))
end

-- The player built, moved or sold something: a line now holds only the
-- guests that fit in front of its counter. Past the new end, ticket guests
-- walk out without buying; snack guests skip the snack and go to the film,
-- like an order that waited too long. A line with no room yet (the cinema
-- is still loading) is left alone.
local function fitLines(player: Player)
	local state = queues[player]
	if state == nil then
		return
	end
	local ticketRoom = Build.lineRoom(player, TICKET_TAG)
	local snackRoom = Build.lineRoom(player, SNACK_TAG)
	local walkedOut: { Guest } = if ticketRoom > 0 then GuestQueue.trimWaiting(state, ticketRoom) else {}
	local skipped: { Guest } = if snackRoom > 0 then GuestQueue.trimSnackOrders(state, snackRoom) else {}
	if #walkedOut > 0 then
		for _, callback in walkedOutCallbacks do
			task.spawn(callback, player, walkedOut)
		end
	end
	if #skipped > 0 then
		for _, guest in skipped do
			Shows.toSeat(player, guest.id) -- no popcorn: straight to the film
		end
		for _, callback in gaveUpCallbacks do
			task.spawn(callback, player, skipped)
		end
	end
	if #walkedOut > 0 or #skipped > 0 then
		changed(player)
	end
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
	if Plots.ownerOf(part) ~= player then
		return nil -- someone else's cinema
	end
	if not limiter:allow(player, os.clock()) then
		return nil
	end
	if not isNear(player, part) then
		return nil
	end
	return queues[player]
end

-- Pays for a sale and returns (amount paid, rarity multiplier).
local function pay(
	player: Player,
	guest: Guest,
	basePrice: number,
	pricePerLevel: number,
	upgradeId: string,
	reason: string
): (number, number)
	local price = Economy.salePrice(Upgrades.level(player, upgradeId), {
		basePrice = basePrice,
		pricePerLevel = pricePerLevel,
	})
	local multiplier = Rarity.multiplier(Config.RarityTiers, guest.rarity)
	local amount = price * multiplier
	Cash.add(player, amount, reason)
	return amount, multiplier
end

-- Runs after the money moved: effects for everyone, then server listeners.
local function announceSale(player: Player, sale: Sale)
	Remotes.get("ServiceFx"):FireAllClients({
		kind = sale.kind,
		counter = sale.counter,
		amount = sale.amount,
		multiplier = sale.multiplier,
		rarity = sale.guest.rarity,
		guestId = sale.guest.id,
		actorUserId = if sale.byStaff then 0 else player.UserId, -- 0: nobody's hands, no hand-over
	})
	for _, callback in saleCallbacks do
		task.spawn(callback, player, sale)
	end
end

-- Sells the next guest in line a ticket and its seat (the owner at the
-- booth, or the cashier). Returns nil when it sold one, else why not:
-- "empty" (nobody in line) or why the booth is SOLD OUT (Shows.soldOut).
local function sellTicket(player: Player, state: GuestQueue.State, part: BasePart, byStaff: boolean): string?
	if #state.waiting == 0 then
		return "empty"
	end
	local soldOut = Shows.soldOut(player)
	if soldOut then
		return soldOut
	end
	local guest = GuestQueue.sellTicket(state)
	if guest == nil then
		return "empty"
	end
	-- Always a seat: the booth was not sold out a moment ago, and nothing yields in between.
	Shows.book(player, guest.id)
	local amount, multiplier =
		pay(player, guest, Config.TICKET_BASE_PRICE, Config.TICKET_PRICE_PER_LEVEL, "TicketBooth", "ticket")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.ticketsSold += 1
	end
	announceSale(player, {
		kind = "ticket",
		guest = guest,
		amount = amount,
		multiplier = multiplier,
		counter = part,
		byStaff = byStaff,
	})
	changed(player)
	return nil
end

-- Serves popcorn to the oldest snack order (the owner, or the snack
-- worker); the guest heads for their seat. Returns whether it served one.
local function serveSnack(player: Player, state: GuestQueue.State, part: BasePart, byStaff: boolean): boolean
	local guest = GuestQueue.serveSnack(state)
	if guest == nil then
		return false
	end
	Shows.toSeat(player, guest.id)
	local amount, multiplier =
		pay(player, guest, Config.SNACK_BASE_PRICE, Config.SNACK_PRICE_PER_LEVEL, "PopcornMachine", "snack")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.snacksSold += 1
	end
	announceSale(player, {
		kind = "snack",
		guest = guest,
		amount = amount,
		multiplier = multiplier,
		counter = part,
		byStaff = byStaff,
	})
	changed(player)
	return true
end

local function onSellTicket(player: Player, part: BasePart)
	local state = canInteract(player, part)
	if state == nil then
		return
	end
	local why = sellTicket(player, state, part, false)
	if why and why ~= "empty" and soldOutNotice:allow(player, os.clock()) then
		Remotes.get("Announce"):FireClient(player, SOLD_OUT_TEXT[why], "warning")
	end
end

local function onServeSnack(player: Player, part: BasePart)
	local state = canInteract(player, part)
	if state then
		serveSnack(player, state, part, false)
	end
end

-- The player's own counter part with this tag (their booth or snack bar).
local function counterOf(player: Player, tag: string): BasePart?
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and Plots.ownerOf(instance) == player then
			return instance
		end
	end
	return nil
end

local function setupCounter(instance: Instance, actionText: string, handler: (Player, BasePart) -> ())
	if not instance:IsA("BasePart") then
		warn(`[BoxOffice] {instance:GetFullName()} is tagged but is not a part`)
		return
	end
	local part = instance
	-- A plot copied out of a Play session still has the old prompt: replace it.
	local old = part:FindFirstChild(PROMPT_NAME)
	if old then
		old:Destroy()
	end
	local isTicket = CollectionService:HasTag(part, TICKET_TAG)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = actionText
	prompt.ObjectText = if isTicket then "Ticket Booth" else "Snack Bar"
	-- Popcorn is a short hold so scooping feels like work (D-018); tickets are a tap.
	prompt.HoldDuration = if isTicket then 0 else Config.SNACK_HOLD_SECONDS
	prompt.MaxActivationDistance = Config.INTERACT_MAX_DISTANCE - 2
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		handler(player, part)
	end)
	if isTicket then
		-- Shows sets SoldOut on the booth: "" while it can sell.
		local function showSoldOut()
			local soldOut = part:GetAttribute("SoldOut")
			prompt.ActionText = if type(soldOut) == "string" and soldOut ~= "" then "Sold out" else actionText
		end
		part:GetAttributeChangedSignal("SoldOut"):Connect(showSoldOut)
		showSoldOut()
	end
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

-- PUBLIC API ---------------------------------------------------------------

-- The live queue for a player. READ ONLY outside this module.
function BoxOffice.getQueue(player: Player): GuestQueue.State?
	return queues[player]
end

-- Runs `callback(player)` after any change to that player's guests.
function BoxOffice.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

-- Runs `callback(player, sale)` after every paid ticket or snack.
function BoxOffice.onSale(callback: (Player, Sale) -> ())
	table.insert(saleCallbacks, callback)
end

-- Runs `callback(player, guests)` when guests give up waiting for a snack
-- (too long a wait, or the player built into the snack line).
function BoxOffice.onGaveUp(callback: (Player, { Guest }) -> ())
	table.insert(gaveUpCallbacks, callback)
end

-- Runs `callback(player, guests)` when guests leave the ticket line without
-- buying, because the player built into it. Runs before the change that
-- takes them off the line.
function BoxOffice.onWalkedOut(callback: (Player, { Guest }) -> ())
	table.insert(walkedOutCallbacks, callback)
end

-- The cashier sells a ticket (Staff). True when it sold one: nobody in
-- line, or SOLD OUT, and it waits.
function BoxOffice.staffSellTicket(player: Player): boolean
	local state = queues[player]
	local part = counterOf(player, TICKET_TAG)
	if state == nil or part == nil then
		return false
	end
	return sellTicket(player, state, part, true) == nil
end

-- The snack worker serves popcorn (Staff). True when it served one.
function BoxOffice.staffServeSnack(player: Player): boolean
	local state = queues[player]
	local part = counterOf(player, SNACK_TAG)
	if state == nil or part == nil then
		return false
	end
	return serveSnack(player, state, part, true)
end

-- The player's ticket booth or snack bar counter part (Staff stands its
-- workers behind them), or nil.
function BoxOffice.counter(player: Player, kind: "ticket" | "snack"): BasePart?
	return counterOf(player, if kind == "ticket" then TICKET_TAG else SNACK_TAG)
end

-- For the /guests and /legendary dev commands.
function BoxOffice.addGuestsForTesting(player: Player, count: number, rarity: string?)
	local state = queues[player]
	if state == nil then
		return
	end
	local added: { Guest } = {}
	for _ = 1, math.clamp(count, 0, 50) do
		table.insert(added, GuestQueue.addGuest(state, rarity or rollRarity()))
	end
	announceArrivals(player, added)
	changed(player)
end

function BoxOffice.init() end

function BoxOffice.start()
	watchTag(TICKET_TAG, "Sell ticket", onSellTicket)
	watchTag(SNACK_TAG, "Serve popcorn", onServeSnack)
	Build.onChanged(fitLines)

	PlayerData.onLoaded(function(player)
		queues[player] = GuestQueue.new()
		changed(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		queues[player] = nil
		limiter:forget(player)
		soldOutNotice:forget(player)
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
			if Plots.getPlot(player) == nil then
				continue -- no plot, no guests
			end
			local result = GuestQueue.tick(state, step, {
				arrivalSeconds = arrivalSeconds(player),
				maxWaiting = maxWaiting(player),
				snackPatience = Config.SNACK_PATIENCE_SECONDS,
				rollRarity = rollRarity,
			})
			if #result.gaveUp > 0 then
				for _, guest in result.gaveUp do
					Shows.toSeat(player, guest.id) -- no popcorn: straight to the film
				end
				for _, callback in gaveUpCallbacks do
					task.spawn(callback, player, result.gaveUp)
				end
			end
			if #result.arrived > 0 or #result.gaveUp > 0 then
				announceArrivals(player, result.arrived)
				changed(player)
			end
		end
	end)
end

return BoxOffice
