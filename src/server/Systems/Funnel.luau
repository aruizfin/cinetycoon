--!strict
-- Funnel: tells Roblox's Analytics how far each new player gets (D-069,
-- docs/17 section 8.1), so the closed beta shows where strangers quit. One
-- onboarding funnel of ten steps (Logic/Funnel): joined, the guide's five
-- (sell, serve, upgrade, clean, open build mode), the first item built, the
-- first hire, the first land tile and the 2nd screen. Creator Hub >
-- Analytics > Funnels draws it about a day later.
--
-- Everything is judged on the server from the save and the cinema, like
-- the NEXT GOAL chain (Systems/Goals): sales and snacks served, upgrade and
-- staff levels, bought build items, land, screens. Two things leave no
-- mark in the save, so they count for this session only: a seat the player
-- cleaned (Cleaning.onCleaned) and build mode opening, which only the
-- client sees (the BuildOpened remote: a hint that changes nothing in the
-- game; the worst a cheat can do with it is move their own funnel one
-- step).
--
-- What is sent: the step's number and name, and the place version as a
-- custom field. Nothing about the player: Roblox ties the event to the
-- Player itself. Events are never sent from Studio or a Team Test server
-- (Logic/Funnel.sends; there each step prints a line and sets the
-- player's FunnelStep attribute instead, for tests), and never for the
-- team's own accounts (DevAccounts), so test runs can't count as players.
-- A save from before the funnel existed is not sent the steps it already
-- had (Logic/Funnel.alreadyLogged).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local FunnelSteps = require(Logic:WaitForChild("Funnel"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Build = require(Systems:WaitForChild("Build"))
local Cleaning = require(Systems:WaitForChild("Cleaning"))
local DevAccounts = require(Systems:WaitForChild("DevAccounts"))

local TICK_SECONDS = 1
local STEP_ATTRIBUTE = "FunnelStep" -- set only where nothing is sent (Studio, Team Test): the step logged last

type Profile = ProfileSchema.Profile

type State = {
	profile: Profile?, -- the save the steps were judged on (/resetdata swaps it: start again)
	ready: boolean, -- the cinema was drawn and what the save already had was taken as logged
	logged: number, -- the last step logged, or taken as logged
	cleaned: boolean, -- cleaned a seat with their own hands this session
	buildOpened: boolean, -- opened build mode this session
}

local Funnel = {}

local states: { [Player]: State } = {}
local limiter = RateLimiter.new(1)

-- Decided once: a server is in Studio, a Team Test or live for its whole life.
local sending = FunnelSteps.sends({
	isStudio = RunService:IsStudio(),
	privateServerId = game.PrivateServerId,
	privateServerOwnerId = game.PrivateServerOwnerId,
})

local STAFF_IDS: { string } = {}
for id, def in Config.Upgrades do
	if def.category == "Staff" then
		table.insert(STAFF_IDS, id)
	end
end

-- What the server knows about the player, or nil while their cinema is not
-- drawn yet (every cinema keeps a screen, so none means "not yet").
local function factsOf(player: Player, profile: Profile, state: State, saved: boolean): FunnelSteps.Facts?
	local screens = #Build.screens(player)
	if screens == 0 then
		return nil
	end
	local staffHired = 0
	for _, id in STAFF_IDS do
		if (profile.upgrades[id] or 0) >= 1 then
			staffHired += 1
		end
	end
	local itemsBought = 0
	for _, entry in profile.layout do
		if not entry.gift and BuildCatalog.byId[entry.itemId] ~= nil then
			itemsBought += 1
		end
	end
	return {
		ticketsSold = profile.stats.ticketsSold,
		snacksSold = profile.stats.snacksSold,
		levels = profile.upgrades,
		staffHired = staffHired,
		-- `saved`: only what the save shows, for judging what it already had.
		cleaned = state.cleaned and not saved,
		buildOpened = state.buildOpened and not saved,
		itemsBought = itemsBought,
		landBought = #profile.land,
		screens = screens,
	}
end

local function log(player: Player, step: number)
	local entry = FunnelSteps.STEPS[step]
	if entry == nil then
		return
	end
	if sending then
		local ok, problem = pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, entry.name, {
				[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = FunnelSteps.versionField(
					game.PlaceVersion
				),
			})
		end)
		if not ok then
			warn(`[Funnel] step {step} was not logged: {problem}`)
		end
	else
		print(`[Funnel] step {step}/{#FunnelSteps.STEPS} "{entry.name}" (not sent: Studio or Team Test)`)
		player:SetAttribute(STEP_ATTRIBUTE, step)
	end
end

local function tick(player: Player, state: State)
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	if profile ~= state.profile then
		if state.profile ~= nil then
			-- A new save under the same player (/resetdata): a new player.
			state.cleaned = false
			state.buildOpened = false
		end
		state.profile = profile
		state.ready = false
		state.logged = 0
	end
	if not state.ready then
		local saved = factsOf(player, profile, state, true)
		if saved == nil then
			return -- the cinema is not drawn yet
		end
		state.ready = true
		state.logged = FunnelSteps.alreadyLogged(FunnelSteps.reached(saved))
	end
	local facts = factsOf(player, profile, state, false)
	if facts == nil then
		return
	end
	local reached = FunnelSteps.reached(facts)
	for _, step in FunnelSteps.toLog(state.logged, reached) do
		log(player, step)
	end
	state.logged = math.max(state.logged, reached)
end

local function track(player: Player)
	if states[player] ~= nil then
		return
	end
	if sending and DevAccounts.isDev(player) then
		return -- the team's own play is never a new player's
	end
	states[player] = {
		profile = nil,
		ready = false,
		logged = 0,
		cleaned = false,
		buildOpened = false,
	}
end

-- PUBLIC API ---------------------------------------------------------------

-- Whether this server sends funnel events to Roblox (false in Studio and
-- Team Test, where steps only print).
function Funnel.isSending(): boolean
	return sending
end

function Funnel.init() end

function Funnel.start()
	PlayerData.onLoaded(function(player)
		track(player)
	end)
	Cleaning.onCleaned(function(owner: Player, byStaff: boolean)
		local state = states[owner]
		if state and not byStaff then
			state.cleaned = true
		end
	end)
	-- client -> server: (), build mode opened. Only a hint for the funnel:
	-- the first one each session is all it needs.
	Remotes.get("BuildOpened").OnServerEvent:Connect(function(player: Player)
		if not limiter:allow(player, os.clock()) then
			return
		end
		local state = states[player]
		if state then
			state.buildOpened = true
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		limiter:forget(player)
	end)
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			-- A copy: a player can join or leave while an event is being sent.
			for player, state in table.clone(states) do
				local ok, problem = pcall(tick :: (Player, State) -> any, player, state)
				if not ok then
					warn(`[Funnel] tick failed: {problem}`)
				end
			end
		end
	end)
end

return Funnel
