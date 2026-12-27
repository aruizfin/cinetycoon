--!strict
-- Funnel: where new players stop, step by step (D-069, docs/17 section
-- 8.1). One onboarding funnel of ten steps for Roblox's Analytics dashboard
-- (Creator Hub > Analytics > Funnels): joining, the new-player guide's five
-- steps (D-029, in the order of D-100: Logic/Tutorial), then the first item
-- built, the first hire, the first land tile and the 2nd screen, in the
-- order the NEXT GOAL chain (D-054) asks for them.
--
-- A step counts once every step before it is done too: the funnel is the
-- longest run of done steps from the first, so "reached step 8" always
-- means "did steps 1 to 8". Roblox would count a skipped step as done (a
-- player who buys land before hiring would show as having hired), so a
-- step done early waits for the ones before it and is logged with them.
--
-- Pure: Systems/Funnel feeds it what the server knows and sends the events;
-- tests/Funnel.spec.luau checks it.

local Funnel = {}

export type StepId =
	"joined"
	| "ticket"
	| "snack"
	| "clean"
	| "upgrade"
	| "build"
	| "item"
	| "hire"
	| "land"
	| "screen2"

export type Step = {
	id: StepId,
	-- What the dashboard shows. Never rename or reorder steps once players
	-- have logged them: the dashboard warns and splits the chart. Add new
	-- ones at the end. (D-100 swapped steps 4 and 5 with the guide's, before
	-- the game was public: only Studio had logged them.)
	name: string,
}

-- What the server knows about a player, for judging the steps.
export type Facts = {
	ticketsSold: number, -- tickets sold, by the player or their Cashier (profile.stats)
	snacksSold: number, -- snacks served (profile.stats)
	levels: { [string]: number }, -- Config.Upgrades id -> level owned (profile.upgrades), staff included
	staffHired: number, -- staff jobs filled: Config.Upgrades of category "Staff" at level 1 or more
	cleaned: boolean, -- cleaned a seat with their own hands this session
	buildOpened: boolean, -- opened build mode this session (the client says so: Systems/Funnel)
	itemsBought: number, -- build items placed that were bought, not the starter cinema's gifts (D-056)
	landBought: number, -- land tiles bought (the start tiles left out)
	screens: number, -- screens placed
}

-- Where events may go to Roblox.
export type Place = {
	isStudio: boolean, -- RunService:IsStudio()
	privateServerId: string, -- game.PrivateServerId: "" on a public server
	privateServerOwnerId: number, -- game.PrivateServerOwnerId: 0 unless a player owns the private server
}

local STEPS: { Step } = {
	{ id = "joined", name = "Joined" },
	{ id = "ticket", name = "Guide 1: sold a ticket" },
	{ id = "snack", name = "Guide 2: served a snack" },
	{ id = "clean", name = "Guide 3: cleaned a seat" },
	{ id = "upgrade", name = "Guide 4: bought an upgrade" },
	{ id = "build", name = "Guide 5: opened build mode" },
	{ id = "item", name = "Built an item" },
	{ id = "hire", name = "Hired staff" },
	{ id = "land", name = "Bought land" },
	{ id = "screen2", name = "Opened a 2nd screen" },
}
for _, step in STEPS do
	table.freeze(step)
end
Funnel.STEPS = table.freeze(STEPS)

local function level(facts: Facts, upgradeId: string): number
	return facts.levels[upgradeId] or 0
end

local function anyLevel(facts: Facts): boolean
	for _, owned in facts.levels do
		if owned >= 1 then
			return true
		end
	end
	return false
end

-- Whether each step is done. Hiring the Cashier, the Snack Worker or the
-- Cleaner counts for the guide step of that job, as it does in the guide
-- (TutorialController); and an item bought in build mode shows build mode
-- was opened, in a past session too.
local DONE: { [StepId]: (Facts) -> boolean } = {
	joined = function()
		return true
	end,
	ticket = function(facts)
		return facts.ticketsSold >= 1 or level(facts, "Cashier") >= 1
	end,
	snack = function(facts)
		return facts.snacksSold >= 1 or level(facts, "SnackWorker") >= 1
	end,
	upgrade = anyLevel,
	clean = function(facts)
		return facts.cleaned or level(facts, "Cleaner") >= 1
	end,
	build = function(facts)
		return facts.buildOpened or facts.itemsBought >= 1
	end,
	item = function(facts)
		return facts.itemsBought >= 1
	end,
	hire = function(facts)
		return facts.staffHired >= 1
	end,
	land = function(facts)
		return facts.landBought >= 1
	end,
	screen2 = function(facts)
		return facts.screens >= 2
	end,
}

-- Whether `step` (an id) is done, whatever the steps before it.
function Funnel.isDone(step: StepId, facts: Facts): boolean
	return DONE[step](facts)
end

-- How far along the funnel a player is: the number of steps done in a
-- row from the first (1 = only joined, 10 = every step).
function Funnel.reached(facts: Facts): number
	for index, step in STEPS do
		if not DONE[step.id](facts) then
			return index - 1
		end
	end
	return #STEPS
end

-- The step logged last before this session, judged from the save the first
-- time the server looks at it (`reached`, from saved facts only). A save
-- that did nothing past joining is a new player: nothing logged yet, so
-- "Joined" is logged now (Roblox counts a repeat once). Any other save
-- logged its steps in the sessions that reached them, so they are not sent
-- again; a save from before the funnel existed is never sent the steps it
-- already had (it would join today's chart as a new player who did them).
function Funnel.alreadyLogged(reached: number): number
	return if reached <= 1 then 0 else math.min(reached, #STEPS)
end

-- The step numbers to log now, in order: every step after `logged` up to
-- `reached`.
function Funnel.toLog(logged: number, reached: number): { number }
	local steps: { number } = {}
	for step = math.max(logged, 0) + 1, math.min(reached, #STEPS) do
		table.insert(steps, step)
	end
	return steps
end

-- Whether events go to Roblox from this server. Never from Studio (Roblox
-- drops them there too) or from a Team Test server, which runs on Roblox
-- but is Studio's test: RunService:IsStudio() is false there, so it is
-- told apart by its private server with no owner. A reserved server looks
-- the same; the game makes none (if it ever does, change this).
function Funnel.sends(place: Place): boolean
	if place.isStudio then
		return false
	end
	if place.privateServerId ~= "" and place.privateServerOwnerId == 0 then
		return false
	end
	return true
end

-- The custom field each event carries: the place version the player is on,
-- so the dashboard can split the funnel by build ("v42"). Roblox breaks a
-- funnel down by the first step's fields, so it is the build a player
-- joined on. Nothing about the player goes in it.
function Funnel.versionField(placeVersion: number): string
	return `v{math.max(math.floor(placeVersion), 0)}`
end

return Funnel
