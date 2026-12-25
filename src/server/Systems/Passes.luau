--!strict
-- Passes: the gamepasses (D-059, docs/26-GAMEPASSES.md). The server alone
-- decides who has which pass and tells their client with an attribute on
-- the Player ("Pass_DoubleCash" = true), which the Shop and the HUD only
-- read. Other systems ask Passes.has / Passes.cashMultiplier at the moment
-- they pay out, so a pass works the instant the server knows.
--
-- Where the answers come from (rules in Logic/PassState):
--   * MarketplaceService:UserOwnsGamePassAsync, when the player joins (tried
--     again after 5 and 15 s if Roblox can't answer), every
--     Config.PASS_CHECK_SECONDS after that, and six times in the 45
--     seconds after any of their purchase windows closes. Roblox keeps its
--     own answers, so asking often is cheap. The regular check is also what
--     ends a free trial (no event says so) and what picks up a purchase made
--     in Roblox's own Shop menu.
--   * PromptGamePassPurchaseFinished with "bought". In Studio the pass
--     counts at once and until the player leaves: Roblox's check never sees
--     Studio's test purchases. On live servers the event alone is not proof
--     (exploiters have faked it), so the server asks Roblox right away and
--     the pass counts once Roblox says the player owns it; if Roblox's
--     answer lags the purchase, one of the checks after it picks it up.
-- A failed call changes nothing, and a placeholder pass (id 0) is never
-- owned. Nothing about passes is saved: Roblox is the record.
--
-- The client opens the purchase window itself (MarketplaceService:
-- PromptGamePassPurchase); no remote asks the server for a pass.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PassState = require(Shared:WaitForChild("Logic"):WaitForChild("PassState"))

local JOIN_RETRIES = { 5, 15 } -- seconds after joining to ask again while Roblox can't answer
-- Seconds after a purchase window closes to ask Roblox again. Roblox keeps
-- a "doesn't own it" answer for about 10 seconds before it asks its servers
-- again (its 2018 notes on the ownership check), so a "no" from just before
-- the purchase can hide it until then: the checks at 12 and 20 s catch it
-- (the old 2/10/30 could leave a buyer waiting 30 s).
local AFTER_PURCHASE = { 2, 6, 12, 20, 30, 45 }

local Passes = {}

local states: { [Player]: PassState.State } = {}
local listeners: { (player: Player, key: string, has: boolean) -> () } = {}
local warned = false -- one warning per server about Roblox not answering

local function publish(player: Player, key: string)
	local state = states[player]
	if state then
		player:SetAttribute(PassState.attribute(key), PassState.has(state, key))
	end
end

local function changed(player: Player, key: string)
	publish(player, key)
	local state = states[player]
	local has = state ~= nil and PassState.has(state, key)
	for _, listener in listeners do
		task.spawn(listener, player, key, has)
	end
end

-- Asks Roblox whether `player` owns the pass `def`. Returns whether the
-- call got an answer (true too when the player left meanwhile).
local function checkOne(player: Player, def: PassState.Def): boolean
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.id)
	end)
	local state = states[player]
	if state == nil then
		return true -- they left while Roblox answered
	end
	if PassState.check(state, def.key, ok, owns) then
		changed(player, def.key)
	end
	if not ok and not warned then
		warned = true
		warn(`[Passes] Roblox could not say who owns pass {def.key}: {owns}`)
	end
	return ok
end

-- Asks Roblox about every pass for `player`. Returns whether every call
-- got an answer.
local function checkAll(player: Player): boolean
	local allAnswered = true
	for _, def in Config.Passes do
		if PassState.isPlaceholder(def) then
			continue
		end
		if not checkOne(player, def) then
			allAnswered = false
		end
		if states[player] == nil then
			return true -- they left while Roblox answered
		end
	end
	return allAnswered
end

-- Asks again after each delay in `delays` (seconds from now), while the
-- player is here; `untilAnswered` stops at the first full answer.
local function checkLater(player: Player, delays: { number }, untilAnswered: boolean)
	task.spawn(function()
		local waited = 0
		for _, at in delays do
			task.wait(at - waited)
			waited = at
			if states[player] == nil then
				return
			end
			if checkAll(player) and untilAnswered then
				return
			end
		end
	end)
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	states[player] = PassState.new()
	for _, def in Config.Passes do
		publish(player, def.key) -- false until Roblox says otherwise
	end
	task.spawn(function()
		if not checkAll(player) then
			checkLater(player, JOIN_RETRIES, true)
		end
	end)
end

local function onPurchaseFinished(player: Instance, passId: number, wasPurchased: boolean)
	if not player:IsA("Player") then
		return
	end
	local state = states[player]
	local def = PassState.byId(Config.Passes, passId)
	if state == nil or def == nil then
		return
	end
	if wasPurchased == true then
		if RunService:IsStudio() then
			-- Studio's test purchases never show in Roblox's ownership check.
			if PassState.bought(state, def.key) then
				changed(player, def.key)
			end
		else
			-- Live: only Roblox's own answer grants a pass (see the top).
			checkOne(player, def)
		end
	end
	-- Either way, ask again soon: Roblox's answer can lag the purchase, and
	-- a free trial started from the purchase window may close it as "not
	-- bought" (a Roblox bug reported 2026-12-22).
	checkLater(player, AFTER_PURCHASE, false)
end

-- Whether `player` has the pass called `key` ("DoubleCash") right now.
function Passes.has(player: Player, key: string): boolean
	local state = states[player]
	return state ~= nil and PassState.has(state, key)
end

-- What every ticket and snack sale of `player`'s is multiplied by (1 with
-- no cash pass).
function Passes.cashMultiplier(player: Player): number
	local state = states[player]
	return if state then PassState.cashMultiplier(Config.Passes, state) else 1
end

-- Whether cashMultiplier(player) is Roblox's answer and not just "nothing
-- known yet": true once every cash pass on Roblox was answered for since
-- they joined (PassState.cashKnown). Offline earnings wait for it (D-078).
function Passes.cashKnown(player: Player): boolean
	local state = states[player]
	return state ~= nil and PassState.cashKnown(Config.Passes, state)
end

-- `listener(player, key, has)` runs whenever a player gets or loses a pass.
function Passes.onChanged(listener: (player: Player, key: string, has: boolean) -> ())
	table.insert(listeners, listener)
end

-- Tests (/pass in Studio): switches pass `key` on (true), off (false) or
-- back to Roblox's answer (nil). Returns the pass's key as written in
-- Config, or nil when there is no such pass.
function Passes.setForTesting(player: Player, key: string, on: boolean?): string?
	local state = states[player]
	local def = PassState.byKey(Config.Passes, key)
	if state == nil or def == nil then
		return nil
	end
	if PassState.force(state, def.key, on) then
		changed(player, def.key)
	end
	return def.key
end

function Passes.init()
	local problem = PassState.problem(Config.Passes)
	assert(problem == nil, `[Passes] Config.Passes: {problem}`)
end

function Passes.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPurchaseFinished)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.PASS_CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				if states[player] then
					task.spawn(checkAll, player)
				end
			end
		end
	end)
end

return Passes
