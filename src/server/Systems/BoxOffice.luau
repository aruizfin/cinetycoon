--!strict
-- BoxOffice: the core loop on each player's own plot.
--   Guests arrive with a rarity -> walk in from the street (they can't buy
--   before Config.GUEST_WALK_IN_SECONDS) -> player sells a ticket at the counter ->
--   the guest orders snacks from the menu, or not (D-032) -> player serves
--   the order (or the guest gives up) -> cash, multiplied by the guest's
--   rarity (Decision D-010). A creature guest's species is picked with its
--   rarity (Logic/SpeciesPick, D-081), so its banner names it. A star
--   waits outside while its owner is in build mode (Systems/StarWait,
--   D-103). The one everybody wants, the Pellicano, only visits a cinema
--   with 3 cinema stars (Systems/Headliner, D-103): earning them brings him.
--   Before its ticket a star stops on the red carpet for its photo
--   (Systems/Photos, D-103).
--
-- The snack menu (D-032, DECIDED; docs/11-SNACK-MENU.md): with each ticket
-- the server rolls the guest's order from what this player sells
-- (Logic/SnackOrders, Config.SnackMenu, the menu upgrades' levels). A guest
-- with no order walks from the booth to their seat; one who wanted a food
-- you don't sell says so (onSkipped: the "🌭?" over their head). An order
-- is served with one hold of E, or one snack-worker job, and pays each item
-- at its level's price. The snack bar's prompt names the next order
-- ("Serve hot dog + soda").
--
-- Counters are parts tagged "TicketCounter" / "SnackCounter" inside a plot
-- (the counters players place in build mode). ProximityPrompt.Triggered
-- fires on the SERVER, so no RemoteEvent is needed; we still check the plot
-- owner, distance and cooldown.
--
-- Gamepasses (D-059, docs/26-GAMEPASSES.md): every sale is paid in one
-- place (`pay`), by hand or by staff, and 2x Cash doubles it there while
-- the owner has it (Passes). The effect shows the doubled amount and a 2X.
-- The cinema's stars (D-082, Systems/Appeal) add their bonus there too:
-- +5% a star, on every ticket and snack, paid in whole dollars.
--
-- How many guests come is set by the cinema the player built (D-021): each
-- seat brings one guest per show cycle, and the ticket line holds only as
-- many guests as the lobby in front of the ticket booth has room for. When
-- the player builds into a line, the guests past its new end leave it: out
-- of the cinema from the ticket line, on to the film from the snack line.
--
-- A new cinema starts with fewer (D-100, Logic/Crowd, Config.Crowd): at
-- first only some of its seats bring a guest, the line is short, nobody
-- orders a snack before the first few tickets, and creatures come later.
-- All of it grows with the tickets the save has sold, so each job has its
-- own minute to be learned in.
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
local Crowd = require(Logic:WaitForChild("Crowd"))
local Economy = require(Logic:WaitForChild("Economy"))
local GuestQueue = require(Logic:WaitForChild("GuestQueue"))
local HeadlinerWords = require(Logic:WaitForChild("HeadlinerWords"))
local Rarity = require(Logic:WaitForChild("Rarity"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))
local SnackOrders = require(Logic:WaitForChild("SnackOrders"))
local SpeciesPick = require(Logic:WaitForChild("SpeciesPick"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))
local TurnedAway = require(Logic:WaitForChild("TurnedAway"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Plots = require(Systems:WaitForChild("Plots"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Build = require(Systems:WaitForChild("Build"))
local Shows = require(Systems:WaitForChild("Shows"))
local Passes = require(Systems:WaitForChild("Passes"))
local Appeal = require(Systems:WaitForChild("Appeal"))
local Headliner = require(Systems:WaitForChild("Headliner"))
local Photos = require(Systems:WaitForChild("Photos"))
local StarWait = require(Systems:WaitForChild("StarWait"))

local TICKET_TAG = "TicketCounter"
local SNACK_TAG = "SnackCounter"
local PROMPT_NAME = "CounterPrompt"
local TICK_SECONDS = 0.5
local SOLD_OUT_NOTICE_SECONDS = 3
local FIRST_GUEST_SECONDS = 3 -- the session's first guest sets off this soon, however small the crowd (D-100)
local SNACK_IDLE_TEXT = "Serve snacks" -- the snack bar's prompt while nobody has ordered
local ORDER_ATTRIBUTE = "SnackOrder" -- on the snack bar: the order it would serve now

-- What the owner hears when they try to sell while the booth is SOLD OUT
-- (Shows.soldOut). The booth's own sign says it too (ShowController).
-- Trash is a chore, not a full house, so it never starts like one: its
-- guests hold every seat but wait by dirty ones, and each seat cleaned sits
-- one down and sells another ticket (playtest 2026-12-09, finding 5). It
-- names the seat's prompt, not a key, like the guide (Logic/Tutorial).
local SOLD_OUT_TEXT: { [string]: string } = {
	trash = "Dirty seats! Guests won't sit on trash. Hold Clean on a seat to sell more.",
	full = "SOLD OUT: full house. Build more seats, or wait for a film to end.",
	noSeats = "No tickets to sell yet: build seats in front of a screen.",
}
-- Trash with a Cleaner below the top level: training it is the lasting fix
-- (playtest 2026-12-25, finding 1: from about 20 seats a level 1 Cleaner
-- falls behind). The line-full notice says it too (Logic/TurnedAway).
local TRASH_TRAIN_TEXT = "Dirty seats! Nobody sits on trash. Hold Clean on a seat, or train your Cleaner."

-- The booth's prompt while it can't sell (Shows sets SoldOut on it).
local SOLD_OUT_ACTION: { [string]: string } = {
	trash = "Clean seats first",
}
local SOLD_OUT_ACTION_DEFAULT = "Sold out"

export type Guest = GuestQueue.Guest

export type Sale = {
	kind: "ticket" | "snack",
	guest: Guest,
	amount: number, -- cash paid, after the rarity multiplier, any cash pass and the cinema's stars
	multiplier: number, -- the guest's rarity multiplier (1 for a Common): above 1 is a creature's sale
	boost: number, -- the owner's cash pass multiplier (2 with 2x Cash, else 1)
	counter: BasePart,
	byStaff: boolean, -- the cashier or the snack worker made it, not the owner's hands
	items: { string }, -- a snack sale's order (SnackMenu item ids); empty for a ticket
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
local skippedCallbacks: { (Player, Guest, string?) -> () } = {}
local turnedAwayCallbacks: { (Player, number) -> () } = {}
local awayTallies: { [Player]: TurnedAway.Tally } = {}

local streaks: { [Player]: Rarity.Streak } = {}
local speciesMemory: { [Player]: SpeciesPick.Memory } = {} -- which creatures came this session (D-081)
local firstVisits: { [Player]: boolean } = {} -- the headliner is walking in for the first time (D-103): his banner says why

local function nextNumber(): number
	return random:NextNumber()
end

-- Tickets this save has sold in all: what a new cinema's crowd grows with
-- (Logic/Crowd). No save to read counts as a full crowd.
local function ticketsSold(player: Player): number
	local profile = PlayerData.get(player)
	return if profile then profile.stats.ticketsSold else math.huge
end

-- The rarity of the next guest for this player: the weighted roll among the
-- tiers that come to a cinema this young (Config.Crowd, D-100; a new one's
-- third guest is a small creature for sure), plus the luck rules
-- (Config.LegendaryLuck) that need the player's session streak. os.clock()
-- times the second early star's minutes (D-067).
local function rollRarity(player: Player): string
	local sold = ticketsSold(player)
	local streak = streaks[player]
	local sure = if streak then Crowd.sureTier(Config.Crowd, sold, Rarity.nextGuest(streak, sold)) else nil
	local tiers = Rarity.among(Config.RarityTiers, function(id)
		return if sure then id == sure else Crowd.comes(Config.Crowd, sold, id)
	end)
	if streak == nil then
		return Rarity.roll(tiers, nextNumber)
	end
	return Rarity.rollWithLuck(tiers, nextNumber, Config.LegendaryLuck, streak, sold, os.clock())
end

local function memoryOf(player: Player): SpeciesPick.Memory
	local memory = speciesMemory[player]
	if memory == nil then
		memory = SpeciesPick.new()
		speciesMemory[player] = memory
	end
	return memory
end

-- How many of a rarity's creatures, from the first listed, this save met
-- before this session. The stars come in order until the save has met them
-- all, which it has once it did the headliner's goal (D-103). The Rares
-- and the Epics come in no order.
local function knownBefore(player: Player, rarity: string, list: { string }): number
	local tier = Rarity.find(Config.RarityTiers, rarity)
	local streak = streaks[player]
	local profile = PlayerData.get(player)
	if tier == nil or not tier.announce or streak == nil or profile == nil or Headliner.goalDone(player) then
		return #list
	end
	return Rarity.metBefore(Config.LegendaryLuck, streak, profile.stats.ticketsSold)
end

-- The species of a creature guest of this rarity, picked as it is rolled
-- so its banner can name it (Logic/SpeciesPick, D-081, D-103): a new save's
-- stars in their order, then the creatures it hasn't met this session,
-- never the same one twice in a row, and the headliner only where he
-- visits. Nil for a person.
local function pickSpecies(player: Player, rarity: string): string?
	local list = Creatures.speciesList(rarity)
	if #list == 0 then
		return nil
	end
	local turn: SpeciesPick.Turn =
		{ known = knownBefore(player, rarity, list), away = Headliner.away(player) }
	local species = SpeciesPick.pick(memoryOf(player), rarity, list, turn, nextNumber)
	if species == Config.Headliner.species then
		Headliner.arrived(player)
	end
	return species
end

-- A star (a tier that announces: Legendary, Mythic): it gets the banner and
-- the red carpet as it arrives.
local function announces(rarity: string): boolean
	local tier = Rarity.find(Config.RarityTiers, rarity)
	return tier ~= nil and tier.announce == true
end

-- Who comes along the street in a star's place: somebody with no banner, of
-- a kind that comes to a cinema this young (D-100: no Epic before the first
-- star has left).
local function rollOrdinary(player: Player): string
	local sold = ticketsSold(player)
	local tiers = Rarity.among(Config.RarityTiers, function(id)
		return not announces(id) and Crowd.comes(Config.Crowd, sold, id)
	end)
	return Rarity.roll(tiers, nextNumber)
end

-- The next guest who comes along the street: whoever luck picks. A star goes
-- to the door instead, where it waits until its owner can see it (StarWait,
-- D-103), and an ordinary guest comes in its place.
local function nextGuest(player: Player): (string, string?)
	local rarity = rollRarity(player)
	if announces(rarity) then
		StarWait.add(player, { rarity = rarity })
		rarity = rollOrdinary(player)
	end
	return rarity, pickSpecies(player, rarity)
end

-- The headliner's first visit (D-103). A star on top of the luck rules' own,
-- so the early ones still come when they would have (Logic/Rarity): it only
-- starts the count toward the next one (`cap`) over.
local function firstVisit(player: Player): (string, string)
	local rules = Config.Headliner
	local streak = streaks[player]
	if streak then
		streak.since = 0
	end
	SpeciesPick.remember(memoryOf(player), rules.tier, rules.species)
	Headliner.arrived(player)
	firstVisits[player] = true
	return rules.tier, rules.species
end

-- The star who walks in to this player's cinema now, if it is time for one:
-- the headliner, or a creature picked only now, so that a new save meets
-- them in their order. One at a time on the red carpet.
local function nextStar(player: Player): (string?, string?)
	if Photos.busy(player) then
		return nil, nil
	end
	local star = StarWait.next(player)
	if star == nil then
		return nil, nil
	elseif star.species == Config.Headliner.species then
		return firstVisit(player)
	end
	return star.rarity, pickSpecies(player, star.rarity)
end

-- A dev command's creature: the species named (any part of its name), or
-- the usual pick if none is named or nothing matches. Remembered either way.
local function testSpecies(player: Player, rarity: string, query: string?): string?
	local named = Creatures.findSpecies(rarity, query)
	if named == nil then
		if query ~= nil then
			warn(`[BoxOffice] no {rarity} creature called "{query}": picking one`)
		end
		return pickSpecies(player, rarity)
	end
	SpeciesPick.remember(memoryOf(player), rarity, named)
	return named
end

-- GuestsWaiting counts the guests at the booth who can buy now; the ones
-- still walking in from the street (docs/20-GUEST-ARRIVALS.md) join it as
-- they arrive.
-- TicketsSold: the save's lifetime count, for the buttons that come with it
-- (Logic/HudReveal, D-100).
local function publish(player: Player, state: GuestQueue.State)
	player:SetAttribute("GuestsWaiting", GuestQueue.readyCount(state))
	player:SetAttribute("SnackOrders", #state.snackOrders)
	local profile = PlayerData.get(player)
	player:SetAttribute("TicketsSold", if profile then profile.stats.ticketsSold else nil)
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

-- The order the snack bar would serve now (nil: nobody has ordered).
local function frontOrder(state: GuestQueue.State?): SnackOrders.Order?
	local front = if state then state.snackOrders[1] else nil
	local order = if front then front.order else nil
	return if order and #order > 0 then order else nil
end

-- The snack bar shows the order it would serve now: in its prompt ("Serve
-- hot dog + soda") and in its SnackOrder attribute ("HotDog,Soda"; the
-- client pops that food out of the counter while you hold E).
local function showSnackOrder(part: BasePart, prompt: ProximityPrompt, state: GuestQueue.State?)
	local order = frontOrder(state)
	local text = if order then `Serve {SnackOrders.describe(Config.SnackMenu, order)}` else SNACK_IDLE_TEXT
	if prompt.ActionText ~= text then
		prompt.ActionText = text
	end
	local list = if order then table.concat(order, ",") else nil
	if part:GetAttribute(ORDER_ATTRIBUTE) ~= list then
		part:SetAttribute(ORDER_ATTRIBUTE, list)
	end
end

local function updateSnackPrompt(player: Player, state: GuestQueue.State)
	local part = counterOf(player, SNACK_TAG)
	local prompt = if part then part:FindFirstChild(PROMPT_NAME) else nil
	if part and prompt and prompt:IsA("ProximityPrompt") then
		showSnackOrder(part, prompt, state)
	end
end

local function changed(player: Player)
	local state = queues[player]
	if state then
		publish(player, state)
		updateSnackPrompt(player, state)
	end
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- Every client rolls a red carpet out of this cinema's door, toward the
-- street, while the star walks in (StarArrivalController, D-045): where
-- guests step on, in front of the way in the player built (Build.doors,
-- D-049). A star with a stop (`stage`, Systems/Photos) has a carpet of its
-- own on the street first: searchlights over that one, and the door's as it
-- walks in. Cosmetic: the payload only says where and which tier.
local function rollOutCarpet(player: Player, rarity: string, stage: CFrame?)
	local plot = Plots.getPlot(player)
	local doors = Build.doors(player)
	local base = if plot then plot.PrimaryPart else nil
	if doors == nil or base == nil then
		return
	end
	-- The plot Base's front face points at the street (docs/04-BUILDING-A-PLOT.md).
	local out = base.CFrame.LookVector * Vector3.new(1, 0, 1)
	if out.Magnitude < 0.01 then
		return
	end
	local at = doors.entrance
	Remotes.get("StarArrival"):FireAllClients({
		cframe = stage or CFrame.lookAt(at, at + out.Unit),
		rarity = rarity,
		ownerUserId = player.UserId,
		stage = stage ~= nil,
	})
end

-- A star never walks away from a full line (D-070).
local function isStar(guest: Guest): boolean
	return announces(guest.rarity)
end

-- A star guest (a tier that announces: Legendary, Mythic) is on its way. The
-- owner gets the big banner; everyone else a gold toast, or the banner too
-- for a Mythic; all see it in the chat (docs/05-UI.md 4.4). Then the carpet.
-- The headliner's first visit says what brought him: the cinema's stars.
local function announceArrivals(player: Player, guests: { Guest })
	local announce = Remotes.get("Announce")
	for _, guest in guests do
		local tier = Rarity.find(Config.RarityTiers, guest.rarity)
		if tier and tier.announce then
			local mythic = Rarity.atLeast(Config.RarityTiers, guest.rarity, "Mythic")
			local upper = string.upper(guest.rarity)
			-- Its creature by name (D-081), or the tier's only one.
			local species = if guest.species then Creatures.getSpecies(guest.species) else nil
			local name = if species then species.displayName else Creatures.nameFor(guest.rarity)
			local doing = "is arriving!"
			if firstVisits[player] and guest.species == Config.Headliner.species then
				firstVisits[player] = nil
				doing = HeadlinerWords.came(math.max(Appeal.stars(player), Config.Headliner.stars))
			end
			local ownerText = `{name or `A {upper} guest`} {doing} It pays x{tier.payMultiplier}.`
			announce:FireClient(player, ownerText, if mythic then "mythic" else "legendary")
			-- The cinema by the name on its sign (D-058): its own, which
			-- Roblox's text filter passed for everyone, or "<DisplayName>'s Cinema".
			local cinema = Plots.cinemaName(player)
			local text = if name
				then `{upper}! {name} is arriving at {cinema}!`
				else `A {upper} guest is arriving at {cinema}!`
			for _, other in Players:GetPlayers() do
				if other ~= player then
					announce:FireClient(other, text, if mythic then "mythic" else "rarity")
				end
			end
			local places = Photos.places(player, guest.id)
			rollOutCarpet(player, guest.rarity, if places then places.mark else nil)
		end
	end
end

-- A star comes: it stops on its red carpet first (Systems/Photos), or walks
-- straight to the line where there is no street for one.
local function starComes(
	player: Player,
	state: GuestQueue.State,
	rarity: string,
	species: string?,
	walkInSeconds: number
): Guest
	local star = GuestQueue.walkAside(state, rarity, species)
	if not Photos.begin(player, star.id, species, rarity) then
		GuestQueue.comeBack(state, star.id, walkInSeconds)
	end
	return star
end

-- Its stop is over: up to the end of the line, along the door's carpet.
local function starGoesOn(player: Player, guestId: number, seconds: number)
	local state = queues[player]
	if state == nil then
		return
	end
	for _, guest in state.waiting do
		if guest.id == guestId and GuestQueue.comeBack(state, guestId, seconds) then
			rollOutCarpet(player, guest.rarity)
			changed(player)
			return
		end
	end
end

-- Seconds between guests: every seat brings one guest per show cycle, fewer
-- of them while the cinema is new (Crowd.share), and a cinema with almost no
-- seats still gets a few walk-ins (never stuck at zero).
local function arrivalSeconds(player: Player): number
	local seats = math.max(Build.guestSeats(player), Config.MIN_GUEST_SEATS)
	return Config.SHOW_CYCLE_SECONDS / (seats * Crowd.share(Config.Crowd, ticketsSold(player)))
end

-- The ticket line is as long as the lobby you leave free (D-027), up to a cap.
local function lobbyRoom(player: Player): number
	return math.min(Config.GUEST_QUEUE_MAX, Build.lineRoom(player, TICKET_TAG))
end

-- The guests who wait in it at once: a new cinema's line is shorter (D-100).
local function maxWaiting(player: Player): number
	return Crowd.lineMax(Config.Crowd, ticketsSold(player), lobbyRoom(player))
end

-- True while the line is short because the cinema is new, not because the
-- lobby is small or the booth slow: then nobody is turned away. The street
-- shows no one leaving, whoever is on the way in stays, and no notice asks
-- for a Cashier the player can't have yet.
local function isYoung(player: Player): boolean
	return maxWaiting(player) < lobbyRoom(player)
end

-- What the owner can change that the line-full advice is about, as it is
-- now (TurnedAway.situation).
local function awaySituation(player: Player): string
	return TurnedAway.situation({
		lineMax = lobbyRoom(player),
		cashierLevel = Upgrades.level(player, "Cashier"),
		cleanerLevel = Upgrades.level(player, "Cleaner"),
		cinemaName = Plots.cinemaName(player),
	})
end

-- What to tell an owner whose Cleaner can't keep up (TurnedAway.behind).
local function cleanerBehind(player: Player, tally: TurnedAway.Tally): string?
	local def = Config.Upgrades.Cleaner
	local level = Upgrades.level(player, "Cleaner")
	local toClean, seats = Shows.toClean(player)
	return TurnedAway.behind(
		toClean,
		seats,
		StaffWork.rate(def, level),
		level,
		def.maxLevel,
		Config.SHOW_CYCLE_SECONDS,
		TurnedAway.mostlyDirty(tally)
	)
end

-- `count` guests came to a full ticket line and walked away: from the
-- street (GuestQueue turnedAway; `passersby`: the street shows one now and
-- then, GuestNpcs), or at the booth after walking in (walkedAway; they are
-- drawn already). The owner hears what would keep them, when anything would
-- (Logic/TurnedAway). Not while the cinema is young (isYoung).
local function turnedAway(player: Player, count: number, passersby: boolean)
	if passersby then
		for _, callback in turnedAwayCallbacks do
			task.spawn(callback, player, count)
		end
	end
	local tally = awayTallies[player]
	local state = queues[player]
	if tally == nil or state == nil then
		return
	end
	local facts: TurnedAway.Facts = {
		soldOut = Shows.soldOut(player),
		waiting = GuestQueue.readyCount(state),
		lineMax = lobbyRoom(player),
		queueMax = Config.GUEST_QUEUE_MAX,
		cashierLevel = Upgrades.level(player, "Cashier"),
		cashierMaxLevel = Config.Upgrades.Cashier.maxLevel,
		cleanerLevel = Upgrades.level(player, "Cleaner"),
		cleanerMaxLevel = Config.Upgrades.Cleaner.maxLevel,
		mostlyDirty = TurnedAway.mostlyDirty(tally),
	}
	-- The same advice twice at most, then not until the owner changes what
	-- it is about, and never in the minute after they did (Logic/TurnedAway).
	local text = TurnedAway.count(tally, count, os.clock(), TurnedAway.advice(facts), awaySituation(player))
	if text then
		-- Under its topic: the client keeps it quiet during the guide and
		-- holds it while build mode is open (TutorialController).
		Remotes.get("Announce"):FireClient(player, text, "warning", TurnedAway.TOPIC)
	end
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

-- Pays `price` times the guest's rarity multiplier, times the owner's cash
-- pass (2x Cash, D-059), times the cinema's stars (D-082: 1.15 at three,
-- in whole dollars: Appeal.withStars keeps the cents for the next sale).
-- Every ticket and snack sale is paid here, by hand or by staff. Returns
-- (amount paid, rarity multiplier, pass multiplier).
local function pay(player: Player, guest: Guest, price: number, reason: string): (number, number, number)
	local multiplier = Rarity.multiplier(Config.RarityTiers, guest.rarity)
	local boost = Passes.cashMultiplier(player)
	local amount = Appeal.withStars(player, price * multiplier * boost)
	Cash.add(player, amount, reason)
	return amount, multiplier, boost
end

-- The level of every menu item's upgrade (D-032): what this player sells.
local function menuLevels(player: Player): SnackOrders.Levels
	local levels: SnackOrders.Levels = {}
	for _, item in Config.SnackMenu.items do
		levels[item.upgrade] = Upgrades.level(player, item.upgrade)
	end
	return levels
end

-- Creatures (Rare and up) always order, and so does every guest of a save
-- that has only served a snack or none, so the guide's snack step (D-029)
-- always has an order to serve.
local function alwaysOrders(player: Player, guest: Guest): boolean
	local tier = Rarity.find(Config.RarityTiers, guest.rarity)
	if tier and tier.payMultiplier > 1 then
		return true
	end
	local profile = PlayerData.get(player)
	return profile ~= nil and Crowd.surelyOrders(Config.Crowd, profile.stats.snacksSold)
end

-- Rolls what `guest` orders (D-032). Returns the order and, when they order
-- nothing because you don't sell what they wanted, that item's id. A save's
-- first guests only want their ticket (D-100: selling comes first, alone).
local function rollOrder(player: Player, guest: Guest): (SnackOrders.Order, string?)
	if not Crowd.orders(Config.Crowd, ticketsSold(player)) then
		return {}, nil
	end
	return SnackOrders.roll(Config.SnackMenu, menuLevels(player), function()
		return random:NextNumber()
	end, alwaysOrders(player, guest))
end

-- Runs after the money moved: server listeners, then effects for everyone.
-- Listeners go first: when the buyer is a guest you can't see, GuestNpcs
-- hands the sale to a stand-in you can (docs/20, "Busy cinemas"), and the
-- effect flies the ticket or snacks to the guest model named for `guestId`.
local function announceSale(player: Player, sale: Sale)
	for _, callback in saleCallbacks do
		task.spawn(callback, player, sale)
	end
	Remotes.get("ServiceFx"):FireAllClients({
		kind = sale.kind,
		counter = sale.counter,
		amount = sale.amount,
		multiplier = sale.multiplier,
		boost = sale.boost, -- 2: 2x Cash doubled it (the "+$" says 2X)
		rarity = sale.guest.rarity,
		guestId = sale.guest.id,
		actorUserId = if sale.byStaff then 0 else player.UserId, -- 0: nobody's hands, no hand-over
		items = sale.items,
	})
end

-- Sells the next guest in line a ticket and its seat (the owner at the
-- booth, or the cashier). Returns nil when it sold one, else why not:
-- "empty" (nobody in line) or why the booth is SOLD OUT (Shows.soldOut).
local function sellTicket(player: Player, state: GuestQueue.State, part: BasePart, byStaff: boolean): string?
	if GuestQueue.readyCount(state) == 0 then
		return "empty" -- nobody here yet (or still walking in from the street)
	end
	local soldOut = Shows.soldOut(player)
	if soldOut then
		return soldOut
	end
	local buyer = GuestQueue.nextToBuy(state)
	if buyer == nil then
		return "empty"
	end
	local order, missed = rollOrder(player, buyer)
	local guest = GuestQueue.sellTicket(state, order)
	if guest == nil then
		return "empty"
	end
	-- Always a seat: the booth was not sold out a moment ago, and nothing yields in between.
	Shows.book(player, guest.id)
	if #order == 0 then
		Shows.toSeat(player, guest.id) -- no snack: from the booth to the film
	end
	local price = Economy.salePrice(Upgrades.level(player, "TicketBooth"), {
		basePrice = Config.TICKET_BASE_PRICE,
		pricePerLevel = Config.TICKET_PRICE_PER_LEVEL,
	})
	local amount, multiplier, boost = pay(player, guest, price, "ticket")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.ticketsSold += 1
	end
	Photos.visited(player, guest.species) -- who bought a ticket came (D-103)
	announceSale(player, {
		kind = "ticket",
		guest = guest,
		amount = amount,
		multiplier = multiplier,
		boost = boost,
		counter = part,
		byStaff = byStaff,
		items = {},
	})
	if #order == 0 then
		for _, callback in skippedCallbacks do
			task.spawn(callback, player, guest, missed)
		end
	end
	changed(player)
	return nil
end

-- Serves the oldest snack order (the owner, or the snack worker): every
-- item in it at its level's price (D-032); the guest heads for their seat.
-- Returns whether it served one.
local function serveSnack(player: Player, state: GuestQueue.State, part: BasePart, byStaff: boolean): boolean
	local guest = GuestQueue.serveSnack(state)
	if guest == nil then
		return false
	end
	Shows.toSeat(player, guest.id)
	local order: SnackOrders.Order = guest.order or { "Popcorn" }
	local price = SnackOrders.total(Config.SnackMenu, order, menuLevels(player))
	local amount, multiplier, boost = pay(player, guest, price, "snack")
	local profile = PlayerData.get(player)
	if profile then
		profile.stats.snacksSold += #order
	end
	announceSale(player, {
		kind = "snack",
		guest = guest,
		amount = amount,
		multiplier = multiplier,
		boost = boost,
		counter = part,
		byStaff = byStaff,
		items = table.clone(order),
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
		local cleaner = Upgrades.level(player, "Cleaner")
		local text = if why == "trash"
				and cleaner > 0
				and cleaner < Config.Upgrades.Cleaner.maxLevel
			then TRASH_TRAIN_TEXT
			else SOLD_OUT_TEXT[why]
		Remotes.get("Announce"):FireClient(player, text, "warning")
	end
end

local function onServeSnack(player: Player, part: BasePart)
	local state = canInteract(player, part)
	if state then
		serveSnack(player, state, part, false)
	end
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
	if isTicket then
		prompt.ActionText = actionText
	else
		-- The order it would serve now (a moved snack bar is a new part).
		local owner = Plots.ownerOf(part)
		showSnackOrder(part, prompt, if owner then queues[owner] else nil)
	end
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
			prompt.ActionText = if type(soldOut) == "string" and soldOut ~= ""
				then SOLD_OUT_ACTION[soldOut] or SOLD_OUT_ACTION_DEFAULT
				else actionText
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

-- Runs `callback(player, sale)` after every paid ticket or snack, before its
-- effect goes to the clients (GuestNpcs may rename the guest it flies to).
function BoxOffice.onSale(callback: (Player, Sale) -> ())
	table.insert(saleCallbacks, callback)
end

-- Runs `callback(player, guests)` when guests give up waiting for a snack
-- (too long a wait, or the player built into the snack line).
function BoxOffice.onGaveUp(callback: (Player, { Guest }) -> ())
	table.insert(gaveUpCallbacks, callback)
end

-- Runs `callback(player, count)` when `count` guests come to a full ticket
-- line and walk away. They are in no line and pay nothing: looks only.
function BoxOffice.onTurnedAway(callback: (Player, number) -> ())
	table.insert(turnedAwayCallbacks, callback)
end

-- Runs `callback(player, guests)` when guests leave the ticket line without
-- buying: the player built into it (runs before the change that takes them
-- off the line), or they walked in to a line with every place taken (D-070).
function BoxOffice.onWalkedOut(callback: (Player, { Guest }) -> ())
	table.insert(walkedOutCallbacks, callback)
end

-- Runs `callback(player, guest, missed)` when a guest with a new ticket
-- orders no snack and walks to their seat (D-032). `missed` is the food
-- they wanted but the player doesn't sell (nil: they weren't hungry).
function BoxOffice.onSkipped(callback: (Player, Guest, string?) -> ())
	table.insert(skippedCallbacks, callback)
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

-- The snack worker serves the oldest order (Staff). True when it served one.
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

-- For the /luck dev command (D-067): this player's luck state for the
-- session (live: the command changes it to test the rules) and the clock
-- the rules read. `fresh` starts the state over, as if the player had just
-- joined, which creatures came this session too (D-081), and whether the
-- headliner's visit is owed (D-103).
function BoxOffice.luckForTesting(player: Player, fresh: boolean?): (Rarity.Streak?, number)
	if fresh and streaks[player] then
		streaks[player] = Rarity.newStreak()
		speciesMemory[player] = SpeciesPick.new()
		Headliner.refresh(player)
	end
	return streaks[player], os.clock()
end

-- For the /guests, /rare, /epic, /legendary and /mythic dev commands.
-- `species` names a creature for each of them ("stellina", "diamond"), else
-- they are picked as usual.
function BoxOffice.addGuestsForTesting(player: Player, count: number, rarity: string?, species: string?)
	local state = queues[player]
	if state == nil then
		return
	end
	local added: { Guest } = {}
	for _ = 1, math.clamp(count, 0, 50) do
		local tier = rarity or rollRarity(player)
		table.insert(added, GuestQueue.addGuest(state, tier, testSpecies(player, tier, species)))
	end
	announceArrivals(player, added)
	changed(player)
end

-- For the /photo dev command: a star comes now, the way every star does,
-- with its stop on the red carpet. False while another one is on it.
function BoxOffice.starForTesting(player: Player, rarity: string, species: string?): boolean
	local state = queues[player]
	if state == nil or Photos.busy(player) then
		return false
	end
	local picked = testSpecies(player, rarity, species)
	local star = starComes(player, state, rarity, picked, Config.GUEST_WALK_IN_SECONDS)
	announceArrivals(player, { star })
	changed(player)
	return true
end

function BoxOffice.init() end

function BoxOffice.start()
	watchTag(TICKET_TAG, "Sell ticket", onSellTicket)
	watchTag(SNACK_TAG, SNACK_IDLE_TEXT, onServeSnack)
	Build.onChanged(fitLines)
	Photos.onOver(starGoesOn)

	PlayerData.onLoaded(function(player)
		queues[player] = GuestQueue.new(FIRST_GUEST_SECONDS)
		streaks[player] = Rarity.newStreak()
		speciesMemory[player] = SpeciesPick.new()
		awayTallies[player] = TurnedAway.newTally()
		changed(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		queues[player] = nil
		streaks[player] = nil
		speciesMemory[player] = nil
		firstVisits[player] = nil
		awayTallies[player] = nil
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
			local readyBefore = GuestQueue.readyCount(state)
			local doors = Build.doors(player)
			local young = isYoung(player)
			-- The street's walk in, longer when it was aimed at a door far
			-- from where it was made to end (D-049).
			local walkInSeconds = Config.GUEST_WALK_IN_SECONDS + (if doors then doors.extraSeconds else 0)
			local result = GuestQueue.tick(state, step, {
				arrivalSeconds = arrivalSeconds(player),
				walkInSeconds = walkInSeconds,
				maxWaiting = maxWaiting(player),
				streetMax = Config.GUEST_STREET_MAX,
				-- A star who walks in to a full line stays in it (D-070), and
				-- in a new cinema everybody does (D-100).
				stays = function(guest)
					return young or isStar(guest)
				end,
				canSell = Shows.soldOut(player) == nil,
				snackPatience = Crowd.patience(
					Config.Crowd,
					ticketsSold(player),
					Config.SNACK_PATIENCE_SECONDS
				),
				rollRarity = function()
					return nextGuest(player)
				end,
			})
			local starRarity, starSpecies = nextStar(player)
			if starRarity then
				table.insert(result.arrived, starComes(player, state, starRarity, starSpecies, walkInSeconds))
			end
			if #result.gaveUp > 0 then
				for _, guest in result.gaveUp do
					Shows.toSeat(player, guest.id) -- no popcorn: straight to the film
				end
				for _, callback in gaveUpCallbacks do
					task.spawn(callback, player, result.gaveUp)
				end
			end
			if #result.walkedAway > 0 then
				-- Walked in, found every place taken: out again, grumpy
				-- (GuestNpcs, as when the player builds into the line).
				for _, callback in walkedOutCallbacks do
					task.spawn(callback, player, result.walkedAway)
				end
				turnedAway(player, #result.walkedAway, false)
			end
			if result.turnedAway > 0 and not young then
				turnedAway(player, result.turnedAway, true)
			end
			local tally = awayTallies[player]
			if tally then
				-- A hire, a training, more room or a name starts the notices'
				-- quiet minute now, not when the next guest walks away.
				local t = os.clock()
				TurnedAway.watch(tally, t, awaySituation(player))
				local toClean, seats = Shows.toClean(player)
				TurnedAway.countDirt(tally, step, toClean, seats, Config.SHOW_CYCLE_SECONDS)
				local late = TurnedAway.fallingBehind(tally, t, cleanerBehind(player, tally))
				if late then
					Remotes.get("Announce"):FireClient(player, late, "warning", TurnedAway.TOPIC)
				end
			end
			if #result.arrived > 0 or #result.gaveUp > 0 or #result.walkedAway > 0 then
				announceArrivals(player, result.arrived)
				changed(player)
			elseif GuestQueue.readyCount(state) ~= readyBefore then
				changed(player) -- a guest walked in from the street: the booth can sell to them
			end
		end
	end)
end

return BoxOffice
