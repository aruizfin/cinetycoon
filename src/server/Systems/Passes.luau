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
--     A cheater can send that event hundreds of times a second, so each
--     player has one run of checks at a time (checkAfterPurchase).
--   * In Studio every pass starts switched off, whatever Roblox says
--     (D-100): it says the team's own accounts own them all, and a whole
--     playtest ran at double cash that way. "/pass DoubleCash on" or a test
--     purchase switches one on. Live servers never do this.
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
-- "Bought" asks Roblox at once, but no sooner than this after the last time
-- it did for the same player: nobody buys two passes faster, and the check 2 s
-- after the purchase asks anyway.
local ASK_NOW_SECONDS = 2

-- A player's checks after their last purchase window closed: when it did
-- (os.clock()), and which of AFTER_PURCHASE comes next.
type Follow = { since: number, step: number }

local Passes = {}

local states: { [Player]: PassState.State } = {}
local follows: { [Player]: Follow } = {} -- while a player's checks after a purchase run
local askedNow: { [Player]: number } = {} -- os.clock() of the last "bought" that asked at once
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

-- A join whose check got no answer: asks again after each of JOIN_RETRIES
-- (seconds from now) until one does, while the player is here.
local function checkJoinAgain(player: Player)
	task.spawn(function()
		local waited = 0
		for _, at in JOIN_RETRIES do
			task.wait(at - waited)
			waited = at
			if states[player] == nil or checkAll(player) then
				return
			end
		end
	end)
end

-- Asks again at each of AFTER_PURCHASE, counted from now. Another window
-- that closes meanwhile starts the same run over instead of adding a second
-- one: a real buyer gets every check after their last purchase, and faked
-- events (the client sends them) never pile up threads or questions.
local function checkAfterPurchase(player: Player)
	local running = follows[player]
	if running then
		running.since, running.step = os.clock(), 1
		return
	end
	local follow: Follow = { since = os.clock(), step = 1 }
	follows[player] = follow
	task.spawn(function()
		while states[player] and follow.step <= #AFTER_PURCHASE do
			local left = follow.since + AFTER_PURCHASE[follow.step] - os.clock()
			if left > 0 then
				task.wait(left)
			else
				follow.step += 1
				checkAll(player)
			end
		end
		follows[player] = nil
	end)
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	local state = PassState.new()
	states[player] = state
	for _, def in Config.Passes do
		if RunService:IsStudio() then
			PassState.force(state, def.key, false) -- a playtest starts as a new player would (see the top)
		end
		publish(player, def.key) -- false until Roblox says otherwise
	end
	task.spawn(function()
		if not checkAll(player) then
			checkJoinAgain(player)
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
			local before = PassState.has(state, def.key)
			PassState.bought(state, def.key)
			PassState.force(state, def.key, nil) -- not switched off any more
			if PassState.has(state, def.key) ~= before then
				changed(player, def.key)
			end
		else
			-- Live: only Roblox's own answer grants a pass (see the top).
			local now = os.clock()
			local last = askedNow[player]
			if last == nil or now - last >= ASK_NOW_SECONDS then
				askedNow[player] = now
				checkOne(player, def)
			end
		end
	end
	-- Either way, ask again soon: Roblox's answer can lag the purchase, and
	-- a free trial started from the purchase window may close it as "not
	-- bought" (a Roblox bug reported 2026-12-22).
	checkAfterPurchase(player)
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
		follows[player] = nil
		askedNow[player] = nil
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
