--!strict
-- Goals: the NEXT GOAL chain after the new-player guide (D-054,
-- docs/24-GOALS.md). One goal at a time from Logic/GoalChain's fixed list
-- ("Name your cinema", "Reach 16 seats" ... "Open a 4th screen" ... "Sell
-- 100,000 tickets"), each paying a cash reward the moment it is done, or
-- winning an award for the cinema instead (D-093).
--
-- The server decides everything: it reads the player's own cinema and
-- save (its name, seats, screens and decorations placed, land owned,
-- upgrade and staff levels, its stars, what stands upstairs, its best show
-- so far and tickets sold), pays the reward through Cash, gives a goal's
-- film through Films (D-083: it premieres on the next show) and keeps the
-- goals done in the save (v13: profile.goals). An award needs nothing more:
-- it is won while its goal is among those (GoalChain.hasAward), and
-- Systems/Build then lets the player place it, free. The client draws the
-- chip (GoalController) from the attributes below and plays the
-- celebration the GoalDone remote names. No request from a client can
-- finish a goal.
--
-- Player attributes (display only):
--   GoalId        the goal shown now ("" once every goal is done)
--   GoalNumber    its place in the chain, from 1
--   GoalProgress  how far along it is: seats, screens, land tiles owned,
--                 decorations, the upgrade's level, guests in the best
--                 show, tickets sold, stars, staff levels or things upstairs
--   GoalTarget    where it is done
--   GoalCost      what the next thing to buy for it costs (0: nothing to buy)
--   GoalFilm      the film it gives, if the player doesn't own it yet
--                 ("" for none, D-083): the chip's NEW FILM pill
--   AwardsWon     the awards won, their BuildCatalog ids in the chain's
--                 order with commas between ("" for none, D-093): build
--                 mode's Awards cards (the others show as locked). The Star
--                 Wall comes first, once the player has a photo (D-103)
--   AwardsToPlace those of them not standing in the cinema: the "!" on the
--                 BUILD button (AwardReminder)
--
-- A goal done before its turn (you hired the Cashier while the chip still
-- said "Hire a Cleaner") is paid when its turn comes, in session or after a
-- rejoin, a few seconds after the goal before it (Config.GOAL_GAP_SECONDS:
-- three rewards in two seconds were three nobody read, D-100). Only a save
-- from before the chain (save v12 or older, marked goalsCatchUp by its
-- migration) has the goals its cinema already meets marked done WITHOUT
-- their rewards on its first load: no windfall, and the chip starts at the
-- first goal that save has not reached.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Logic:WaitForChild("Economy"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))
local Photos = require(Logic:WaitForChild("Photos"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Build = require(Systems:WaitForChild("Build"))
local Appeal = require(Systems:WaitForChild("Appeal"))
local Films = require(Systems:WaitForChild("Films"))
local Shows = require(Systems:WaitForChild("Shows"))

local TICK_SECONDS = 0.5 -- at most one goal is done per tick, GOAL_GAP_SECONDS apart (D-100)

type Profile = ProfileSchema.Profile

type State = {
	ready: boolean, -- the cinema was drawn after the load (and an old save caught up)
	nextAt: number, -- os.clock() when the next goal may be done: the last one's cheer is over
}

local Goals = {}

local states: { [Player]: State } = {}

local SCREEN_PRICES: { number } = (BuildCatalog.byId.screen and BuildCatalog.byId.screen.prices) or {}

-- What the server knows about the player's cinema, or nil while it is not
-- drawn yet (every cinema keeps a screen, so none means "not yet") or its
-- stars are not counted yet.
local function factsOf(player: Player, profile: Profile): GoalChain.Facts?
	local screens = #Build.screens(player)
	if screens == 0 or Appeal.score(player) == nil then
		return nil
	end
	-- Decorations the player bought: the starter cinema's are gifts (D-056)
	-- and the awards are won (D-093). And what stands above the ground floor.
	local decor, upstairs = 0, 0
	for _, entry in profile.layout do
		local def = BuildCatalog.byId[entry.itemId]
		if def == nil or entry.gift then
			continue
		end
		if (def.category == "Decor" or def.category == "Lights") and not def.award then
			decor += 1
		end
		if (entry.level or 0) >= 1 then
			upstairs += 1
		end
	end
	return {
		seats = #Build.seatPlaces(player),
		screens = screens,
		land = #Config.Land.startTiles + #profile.land,
		decor = decor,
		upgrades = profile.upgrades,
		named = type(profile.cinemaName) == "string", -- D-058 (CinemaNames)
		crowd = Shows.bestCrowd(player), -- D-083: the best show since the cinema opened
		tickets = profile.stats.ticketsSold, -- D-083
		stars = Appeal.stars(player), -- D-082
		upstairs = upstairs, -- D-093
	}
end

-- What the next level of the upgrade `id` costs (0: it has them all).
local function levelCost(facts: GoalChain.Facts, id: string?): number
	local def = if id then Config.Upgrades[id] else nil
	if def == nil then
		return 0
	end
	return Economy.upgradeCost(facts.upgrades[def.id] or 0, def) or 0
end

-- The price of the next thing to buy for `goal`: the next level of its
-- upgrade (a staff goal: of the staff member furthest behind), the next
-- land tile, the next screen. 0 for seats, decorations and stars (the chip
-- counts them) and once nothing is left to buy.
local function costOf(goal: GoalChain.Goal, facts: GoalChain.Facts): number
	if GoalChain.isDone(goal, facts) then
		return 0
	end
	if goal.kind == "level" then
		return levelCost(facts, goal.upgrade)
	elseif goal.kind == "staff" then
		return levelCost(facts, GoalChain.behind(facts.upgrades))
	elseif goal.kind == "land" then
		local bought = facts.land - #Config.Land.startTiles
		return LandGrid.nextCost(Config.Land, math.max(bought, 0))
	elseif goal.kind == "screens" then
		return SCREEN_PRICES[facts.screens + 1] or 0
	end
	return 0
end

local function set(player: Player, name: string, value: string | number)
	if player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

-- Puts the goal shown now, and the awards won, on the player's attributes.
local function publish(player: Player, profile: Profile, facts: GoalChain.Facts?)
	-- To place first: read between the two, a new award must not look placed.
	local standing: { [string]: boolean } = {}
	for _, entry in profile.layout do
		standing[entry.itemId] = true
	end
	local toPlace, won = GoalChain.awardsToPlace(profile.goals, standing), GoalChain.awards(profile.goals)
	if Photos.count(profile.photos) > 0 then
		-- The Star Wall is won with a photo, not with a goal (D-103).
		table.insert(won, 1, BuildCatalog.STAR_WALL)
		if not standing[BuildCatalog.STAR_WALL] then
			table.insert(toPlace, 1, BuildCatalog.STAR_WALL)
		end
	end
	set(player, "AwardsToPlace", table.concat(toPlace, ","))
	set(player, "AwardsWon", table.concat(won, ","))
	local goal, number = GoalChain.current(profile.goals)
	if goal == nil then
		set(player, "GoalId", "")
		set(player, "GoalNumber", number)
		set(player, "GoalProgress", 0)
		set(player, "GoalTarget", 0)
		set(player, "GoalCost", 0)
		set(player, "GoalFilm", "")
		return
	end
	set(player, "GoalId", goal.id)
	set(player, "GoalNumber", number)
	set(player, "GoalTarget", goal.target)
	local film = goal.film
	set(player, "GoalFilm", if film and not Films.owns(player, film) then film else "")
	if facts then
		set(player, "GoalProgress", math.min(GoalChain.progress(goal, facts), goal.target))
		set(player, "GoalCost", costOf(goal, facts))
	end
end

-- Marks the goal shown now done (which wins its award: Build lets them
-- place it from now on), pays its reward, gives its film (if new to the
-- player: Films tells the client) and tells the client.
local function complete(player: Player, profile: Profile, goal: GoalChain.Goal)
	table.insert(profile.goals, goal.id)
	profile.goals = GoalChain.clean(profile.goals)
	if goal.reward > 0 then
		Cash.add(player, goal.reward, `goal:{goal.id}`)
	end
	Remotes.get("GoalDone"):FireClient(player, { id = goal.id, reward = goal.reward })
	local film = goal.film
	if film then
		Films.unlock(player, film)
	end
end

local function tick(player: Player, state: State)
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	local facts = factsOf(player, profile)
	if facts == nil then
		return -- the cinema is not drawn yet: no goal can be judged
	end
	if not state.ready then
		state.ready = true
		if profile.goalsCatchUp then
			-- A save from before the chain: what its cinema already did is
			-- done, with no reward (see the header).
			profile.goals = GoalChain.catchUp(GoalChain.clean(profile.goals), facts)
			profile.goalsCatchUp = nil
		end
		publish(player, profile, facts)
		return
	end
	local goal = GoalChain.current(profile.goals)
	if goal and os.clock() >= state.nextAt and GoalChain.isDone(goal, facts) then
		state.nextAt = os.clock() + Config.GOAL_GAP_SECONDS
		complete(player, profile, goal)
	end
	publish(player, profile, facts)
end

-- PUBLIC API ---------------------------------------------------------------

-- Looks at the save again as on a load (after /resetdata).
function Goals.refresh(player: Player)
	local state = states[player]
	if state then
		state.ready = false
	end
end

-- Starts the chain at goal `number` (1 = the first): the goals before it
-- done, the rest not, and no catch-up, so a goal already met is done (and
-- paid) at once. For the /goals dev command.
function Goals.setForTesting(player: Player, number: number)
	local profile = PlayerData.get(player)
	local state = states[player]
	if profile == nil or state == nil then
		return
	end
	profile.goals = GoalChain.firstIds(number - 1)
	state.ready = true
	state.nextAt = 0
	publish(player, profile, factsOf(player, profile))
end

function Goals.init() end

function Goals.start()
	PlayerData.onLoaded(function(player, profile)
		profile.goals = GoalChain.clean(profile.goals)
		states[player] = { ready = false, nextAt = 0 }
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			for player, state in states do
				local ok, problem = pcall(tick :: (Player, State) -> any, player, state)
				if not ok then
					warn(`[Goals] tick failed: {problem}`)
				end
			end
		end
	end)
end

return Goals
