--!strict
-- OfflineEarnings: pays what a player's staff earned while they were away
-- (D-023, DECIDED: 20% of the staff's income for up to 4 hours; D-078,
-- PROPOSED: how it is paid; docs/ECONOMY.md section 6). [Release, built
-- early]
--
-- The save keeps `lastOnline` (ProfileSchema v17): the server's clock
-- (os.time) the last time the player was in the game. On a join:
--
--   1. As the save loads, it notes the save's lastOnline and the time.
--   2. It waits until the cinema is drawn (Build checked the layout and put
--      up the screens, and Appeal counted its stars) and Roblox has said
--      whether the player has 2x Cash (Passes.cashKnown; PASS_WAIT_SECONDS
--      at most, then it pays with what is known).
--   3. It pays the time from that lastOnline to the join (Logic/
--      OfflineEarnings: what the staff earn a minute with nobody at the
--      counters, with the cinema's stars (D-082, as every sale has them),
--      times the share, for the time counted, times the cash pass) with
--      Cash.add, and sends the "WelcomeBack" remote: the card
--      (WelcomeBackController). Staff who earned nothing get a toast
--      instead, naming who to hire, on a save that has sold a ticket (the
--      guide teaches a new one).
--   4. From then on, lastOnline follows the clock: every second, and as the
--      player leaves (PlayerData.onReleasing), so every save holds it.
--
-- Until step 3, lastOnline stays as the save had it: a player who leaves,
-- or whose server stops, before being paid is paid on their next join, from
-- the same moment. Never twice: the cash and the new lastOnline go into the
-- same save. The time counted ends at the JOIN, not at the payment, so the
-- wait in step 2 adds nothing.
--
-- The clock is the server's, never the client's: a player can't move it.
-- Servers' clocks differ by a few seconds at most, and one that ran ahead
-- pays 0, never less (OfflineEarnings.awaySeconds).
--
-- Not built (docs/ECONOMY.md section 6): a phone notification ("Your cinema
-- earned $X!"). Roblox's experience notifications need an Open Cloud key
-- and a scheduler outside Roblox to send them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Crowd = require(Logic:WaitForChild("Crowd"))
local Economy = require(Logic:WaitForChild("Economy"))
local OfflineRules = require(Logic:WaitForChild("OfflineEarnings"))
local SnackOrders = require(Logic:WaitForChild("SnackOrders"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Passes = require(Systems:WaitForChild("Passes"))
local Build = require(Systems:WaitForChild("Build"))
local Appeal = require(Systems:WaitForChild("Appeal"))
local Remotes = require(Systems:WaitForChild("Remotes"))

local CHECK_SECONDS = 0.5 -- how often a join looks whether it can be paid yet
-- Passes asks Roblox at the join and again after 5 and 15 s when Roblox
-- can't answer (Passes JOIN_RETRIES): this covers all three.
local PASS_WAIT_SECONDS = 25
local STAMP_SECONDS = 1 -- how often lastOnline follows the clock once paid

-- One player's join.
type Entry = {
	since: unknown, -- the save's lastOnline when it loaded (nil: none)
	joinedAt: number, -- os.time() when it loaded
	settled: boolean, -- paid (or nothing to pay): lastOnline follows the clock
}

local OfflineEarnings = {}

local entries: { [Player]: Entry } = {}

-- What the player's cinema earns a minute with nobody at the counters: its
-- staff's rates, its seats, its ticket price and its menu now. A new cinema
-- isn't full while you're away either (D-100, as in BoxOffice).
function OfflineEarnings.rate(player: Player): OfflineRules.Rate
	local profile = PlayerData.get(player)
	local sold = if profile then profile.stats.ticketsSold else math.huge
	local menu = Config.SnackMenu
	local levels: SnackOrders.Levels = {}
	for _, item in menu.items do
		levels[item.upgrade] = Upgrades.level(player, item.upgrade)
	end
	local function staff(role: string): number
		return StaffWork.rate(Config.Upgrades[role], Upgrades.level(player, role))
	end
	return OfflineRules.rate({
		guestSeats = Build.guestSeats(player) * Crowd.share(Config.Crowd, sold),
		showCycleSeconds = Config.SHOW_CYCLE_SECONDS,
		cashierRate = staff("Cashier"),
		snackWorkerRate = staff("SnackWorker"),
		cleanerRate = staff("Cleaner"),
		ticketPrice = Economy.salePrice(Upgrades.level(player, "TicketBooth"), {
			basePrice = Config.TICKET_BASE_PRICE,
			pricePerLevel = Config.TICKET_PRICE_PER_LEVEL,
		}),
		ordersPerGuest = SnackOrders.buyShare(menu, levels),
		cashPerGuest = SnackOrders.cashShare(menu, levels),
	})
end

-- Pays `entry`'s time away up to `now` (step 3) and settles it: from here
-- on lastOnline follows the clock. Returns the payout, or nil when the
-- player's save is gone (they left).
local function pay(player: Player, entry: Entry, now: number): OfflineRules.Payout?
	local profile = PlayerData.get(player)
	if profile == nil then
		return nil
	end
	local rules = Config.OfflineEarnings
	local rate = OfflineEarnings.rate(player)
	-- The cinema's stars make every sale pay more (D-082), the staff's too.
	local stars = Appeal.multiplier(player)
	local payout =
		OfflineRules.payout(rules, entry.since, now, rate.cash * stars, Passes.cashMultiplier(player))
	-- Paid and stamped in one step, with no yield between: whichever save
	-- comes next holds both or neither.
	entry.settled = true
	profile.lastOnline = os.time()
	if payout.amount > 0 and Cash.add(player, payout.amount, "offline") then
		Remotes.get("WelcomeBack"):FireClient(player, {
			amount = payout.amount,
			away = payout.away,
			counted = payout.counted,
			capped = payout.capped,
			boost = payout.boost,
			share = rules.share,
			maxSeconds = rules.maxSeconds,
		})
		print(
			`[OfflineEarnings] {player.UserId}: away {math.floor(payout.away)} s, counted {payout.counted} s, `
				.. `staff ${math.floor(rate.cash)}/min, stars x{string.format("%.2f", stars)}, x{payout.boost}: `
				.. `paid ${payout.amount}`
		)
	elseif payout.counted > 0 and rate.cash <= 0 and profile.stats.ticketsSold > 0 then
		local hint = OfflineRules.hireHint(
			Upgrades.level(player, "Cashier") > 0,
			Upgrades.level(player, "Cleaner") > 0
		)
		if hint then
			Remotes.get("Announce"):FireClient(player, hint, "info")
		end
	end
	return payout
end

-- Steps 2 and 3 for a join: waits for the cinema and the pass answer, then
-- pays. Stops if the player leaves first (lastOnline stays as the save had
-- it, for their next join).
local function settle(player: Player, entry: Entry)
	local started = os.clock()
	while true do
		if entries[player] ~= entry or entry.settled or PlayerData.get(player) == nil then
			return
		end
		local drawn = #Build.screens(player) > 0 and Appeal.score(player) ~= nil
		local passKnown = Passes.cashKnown(player) or os.clock() - started >= PASS_WAIT_SECONDS
		if drawn and passKnown then
			break
		end
		task.wait(CHECK_SECONDS)
	end
	pay(player, entry, entry.joinedAt)
end

-- lastOnline = now, for a player who has been paid (step 4).
local function stamp(player: Player)
	local entry = entries[player]
	local profile = PlayerData.get(player)
	if entry and entry.settled and profile then
		profile.lastOnline = os.time()
	end
end

-- TESTING (DevCommands "/away") ----------------------------------------------

-- Pays now as if the player had been away `minutes` minutes: the same
-- rules and card as a real join. Nil when their save isn't loaded.
function OfflineEarnings.payForTesting(player: Player, minutes: number): OfflineRules.Payout?
	local entry = entries[player]
	if entry == nil then
		return nil
	end
	local now = os.time()
	entry.since = now - math.max(0, minutes) * 60
	return pay(player, entry, now)
end

-- Makes the save say the player left `minutes` minutes ago and stops
-- following the clock, so that leaving now (Stop in Studio) saves it and
-- the next join pays through the real path. Returns whether it could.
function OfflineEarnings.leaveForTesting(player: Player, minutes: number): boolean
	local entry = entries[player]
	local profile = PlayerData.get(player)
	if entry == nil or profile == nil then
		return false
	end
	entry.settled = false
	entry.since = nil -- nothing left to pay in this session
	profile.lastOnline = os.time() - math.max(0, minutes) * 60
	return true
end

function OfflineEarnings.init() end

function OfflineEarnings.start()
	PlayerData.onLoaded(function(player, profile)
		-- Runs before any yield: nothing has touched lastOnline yet.
		local entry: Entry = {
			since = profile.lastOnline,
			joinedAt = os.time(),
			settled = false,
		}
		entries[player] = entry
		settle(player, entry)
	end)
	PlayerData.onReleasing(stamp)
	Players.PlayerRemoving:Connect(function(player)
		stamp(player)
		entries[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(STAMP_SECONDS)
			for player in entries do
				stamp(player)
			end
		end
	end)
end

return OfflineEarnings
