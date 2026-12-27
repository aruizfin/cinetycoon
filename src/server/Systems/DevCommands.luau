--!strict
-- DevCommands: chat commands for testing, e.g. "/cash 500" (adds $500),
-- "/setcash 100" (exactly $100: tests what you can't afford), "/guests 10",
-- "/legendary" (a star guest; "/legendary stellina" or "/legendary 3
-- pellicano" names the creature, any part of its name, D-081; the walrus
-- is "/legendary tricheco", D-090), "/mythic"
-- (a Mythic and its red carpet, D-045; "/mythic diamond" = Diamond Stellina),
-- "/rare" and "/epic" (the creatures that are no stars, D-094: "/rare
-- opossum", "/rare 2 tarsio", "/epic volpe"),
-- "/skip" (to the next film's end; "/skip 30" = 30 seconds
-- ahead), "/staff 3" (every staff member hired and trained to level 3; 0
-- lets them go), "/menu 2" (every snack on the menu at level 2; 0 takes
-- them off and leaves popcorn, D-032), "/tutorial" (the new-player guide
-- again, on any save), "/showcase" (a finished 4-screen cinema on all 16
-- land tiles, with a balcony on Floor 2, to test building on; "/showcase
-- off" puts your own cinema and floors back, until you leave), "/goals 5"
-- (the NEXT GOAL chain from goal 5: the goals before it done, the rest
-- not, D-054; "/goals" = from goal 1), "/namefilter" (Roblox's text
-- filter hides every cinema name you ask for, as it would a bad one: Studio
-- does not filter; again to turn it off, D-058), "/pass DoubleCash on"
-- (a gamepass on for this session, "off" takes it away, "/pass
-- DoubleCash" goes back to what Roblox says; "/pass" lists them, D-059),
-- "/luck" (what the star luck rules will do next for you, D-039 and
-- D-067; "/luck tickets 330" sets your tickets sold, "/luck minutes 15"
-- makes your last star that long ago, "/luck new" starts them over as if
-- you had just joined; it says too whether the Pellicano is away, coming
-- or visits, D-103), "/away 60" (pays now what your staff would have
-- earned in 60 minutes away, card and all, D-023 and D-078; "/away 60
-- rejoin" makes your save say you left 60 minutes ago instead: Stop and
-- Play again to be paid by a real join), "/films" (how many films you own,
-- D-083; "/films next" wins the next one, premiere and banner and all,
-- "/films all" gives every film, "/films reset" takes back the films won:
-- "/goals 1" first for a new player's films), "/stars" (your cinema's
-- appeal, stars and sales bonus, and each decoration that counts, D-082),
-- "/photo" (a star comes and stops on your red carpet; "/photo stellina"
-- names it, "/photo all" gives a perfect photo of every creature, "/photo
-- visits 3" counts three more visits of each, "/photo none" empties the
-- album, D-103),
-- "/resetdata". They save
-- hours of grinding when testing late-game states and rare guests.
--
-- Gate: always on in Studio; in live servers only for the team's accounts
-- (DevAccounts, which the new-player funnel leaves out too: D-069).
-- The check runs on the SERVER inside every command. Hiding a button on the
-- client is not security. Team Test servers count as live here (IsStudio is
-- false there). Do not open the gate with the funnel's test-server rule
-- (a private server with no owner): a reserved server looks the same.
-- Commands go through the same systems as real gameplay (Cash.add, etc.), so
-- testing with them tests the real code paths.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local ShowcaseCinema = require(Shared:WaitForChild("ShowcaseCinema"))
local Rarity = require(Shared:WaitForChild("Logic"):WaitForChild("Rarity"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Settings = require(Systems:WaitForChild("Settings"))
local BoxOffice = require(Systems:WaitForChild("BoxOffice"))
local Land = require(Systems:WaitForChild("Land"))
local Build = require(Systems:WaitForChild("Build"))
local Shows = require(Systems:WaitForChild("Shows"))
local Onboarding = require(Systems:WaitForChild("Onboarding"))
local Goals = require(Systems:WaitForChild("Goals"))
local CinemaNames = require(Systems:WaitForChild("CinemaNames"))
local Passes = require(Systems:WaitForChild("Passes"))
local OfflineEarnings = require(Systems:WaitForChild("OfflineEarnings"))
local Films = require(Systems:WaitForChild("Films"))
local Photos = require(Systems:WaitForChild("Photos"))
local Appeal = require(Systems:WaitForChild("Appeal"))
local Headliner = require(Systems:WaitForChild("Headliner"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local DevAccounts = require(Systems:WaitForChild("DevAccounts"))

local DevCommands = {}

local function isAuthorized(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return DevAccounts.isDev(player)
end

type Handler = (player: Player, args: { string }) -> ()

-- What "/showcase" replaced, so "/showcase off" can put it back. Kept in
-- this server only: once the player leaves, the showcase is their saved
-- cinema (back up a save you care about first).
type Backup = {
	land: { string },
	floors: { string },
	floorAreas: { { [string]: any } }, -- the floor laid upstairs (D-044)
	layout: { { [string]: any } },
	nextPlacedId: number,
}
local showcaseBackups: { [Player]: Backup } = {}

local function copyLayout(layout: { any }): { { [string]: any } }
	local copy: { { [string]: any } } = {}
	for _, entry in layout do
		table.insert(copy, table.clone(entry))
	end
	return copy
end

local function announce(player: Player, text: string, kind: string)
	Remotes.get("Announce"):FireClient(player, text, kind)
end

-- "/showcase": the showcase cinema (ShowcaseCinema) on every land tile;
-- "/showcase off": the land and cinema you had before.
local function showcase(player: Player, args: { string })
	local profile = PlayerData.get(player)
	if profile == nil then
		return
	end
	if args[1] == "off" then
		local backup = showcaseBackups[player]
		if backup == nil then
			announce(player, "Nothing to put back: load the showcase first, in this session.", "warning")
			return
		end
		showcaseBackups[player] = nil
		profile.land = backup.land
		profile.floors = backup.floors
		profile.floorAreas = backup.floorAreas :: any
		profile.layout = backup.layout :: any
		profile.nextPlacedId = backup.nextPlacedId
		Land.refresh(player)
		Build.refresh(player)
		announce(player, "Your own cinema is back.", "success")
		return
	end
	if showcaseBackups[player] == nil then
		showcaseBackups[player] = {
			land = table.clone(profile.land),
			floors = table.clone(profile.floors),
			floorAreas = copyLayout(profile.floorAreas),
			layout = copyLayout(profile.layout),
			nextPlacedId = profile.nextPlacedId,
		}
	end
	profile.land = table.clone(ShowcaseCinema.land) -- Land.refresh leaves out the start tiles
	profile.floors = table.clone(ShowcaseCinema.floors) -- the Red Room's balcony
	local areas: { any } = {}
	for _, area in ShowcaseCinema.floorAreas do
		table.insert(areas, { level = area.level, cells = table.clone(area.cells) })
	end
	profile.floorAreas = areas -- its floor, laid (D-044)
	local layout: { any } = {}
	for index, entry in ShowcaseCinema.layout do
		table.insert(layout, {
			placedId = index,
			itemId = entry.itemId,
			x = entry.x,
			z = entry.z,
			rotation = entry.rotation,
			color = entry.color,
			finish = entry.finish,
			level = entry.level,
		})
	end
	profile.layout = layout
	profile.nextPlacedId = #layout + 1
	Land.refresh(player)
	Build.refresh(player)
	announce(
		player,
		"The showcase cinema is here. Type /showcase off to get yours back before you leave.",
		"success"
	)
end

-- "/legendary 3 stellina", "/legendary stellina" or "/legendary 3": how
-- many (the first number, else 1) and which creature (the first word that
-- is not a number, else the usual pick: D-081).
local function countAndName(args: { string }): (number, string?)
	local count: number? = nil
	local name: string? = nil
	for _, arg in args do
		local number = tonumber(arg)
		if number ~= nil then
			count = count or number
		elseif arg ~= "" then
			name = name or arg
		end
	end
	return count or 1, name
end

local COMMANDS: { [string]: Handler } = {
	cash = function(player, args)
		local amount = tonumber(args[1]) or 1000
		Cash.add(player, math.max(amount, 0), "dev")
	end,
	setcash = function(player, args)
		local target = math.max(0, math.floor(tonumber(args[1]) or 0))
		local balance = Cash.get(player)
		if target > balance then
			Cash.add(player, target - balance, "dev")
		elseif target < balance then
			Cash.trySpend(player, balance - target, "dev")
		end
	end,
	guests = function(player, args)
		BoxOffice.addGuestsForTesting(player, tonumber(args[1]) or 5)
	end,
	rare = function(player, args)
		local count, name = countAndName(args)
		BoxOffice.addGuestsForTesting(player, count, "Rare", name)
	end,
	epic = function(player, args)
		local count, name = countAndName(args)
		BoxOffice.addGuestsForTesting(player, count, "Epic", name)
	end,
	legendary = function(player, args)
		local count, name = countAndName(args)
		BoxOffice.addGuestsForTesting(player, count, "Legendary", name)
	end,
	mythic = function(player, args)
		local count, name = countAndName(args)
		BoxOffice.addGuestsForTesting(player, count, "Mythic", name)
	end,
	staff = function(player, args)
		local profile = PlayerData.get(player)
		if profile == nil then
			return
		end
		local level = math.clamp(math.floor(tonumber(args[1]) or 1), 0, 10)
		for id, def in Config.Upgrades do
			if def.category == "Staff" then
				profile.upgrades[id] = math.min(level, def.maxLevel)
			end
		end
		Upgrades.publish(player)
	end,
	menu = function(player, args)
		local profile = PlayerData.get(player)
		if profile == nil then
			return
		end
		local level = math.clamp(math.floor(tonumber(args[1]) or 1), 0, 10)
		for _, item in Config.SnackMenu.items do
			local def = Config.Upgrades[item.upgrade]
			if def and not item.starter then
				profile.upgrades[item.upgrade] = math.min(level, def.maxLevel)
			end
		end
		Upgrades.publish(player)
	end,
	skip = function(player, args)
		Shows.skipForTesting(player, tonumber(args[1]))
	end,
	tutorial = function(player)
		Onboarding.restart(player)
	end,
	goals = function(player, args)
		Goals.setForTesting(player, math.max(1, math.floor(tonumber(args[1]) or 1)))
	end,
	namefilter = function(player)
		local blocked = CinemaNames.toggleBlockForTesting(player)
		announce(
			player,
			if blocked
				then "Test: the text filter now hides every cinema name you ask for."
				else "Test: the text filter works as usual again.",
			"info"
		)
	end,
	showcase = showcase,
	-- "/pass DoubleCash on": a gamepass on for this session, without buying
	-- it (Studio can't own a pass that is not on Roblox yet). "off" takes
	-- it away; nothing after the name goes back to Roblox's answer.
	pass = function(player, args)
		local name = args[1]
		if name == nil or name == "" then
			local keys: { string } = {}
			for _, def in Config.Passes do
				table.insert(keys, `{def.key} ({if Passes.has(player, def.key) then "on" else "off"})`)
			end
			announce(player, `Passes: {table.concat(keys, ", ")}. Type /pass <name> on or off.`, "info")
			return
		end
		local switch = string.lower(args[2] or "")
		local on: boolean? = if switch == "on" then true elseif switch == "off" then false else nil
		local key = Passes.setForTesting(player, name, on)
		if key == nil then
			announce(player, `No pass called {name}. Type /pass to see them.`, "warning")
			return
		end
		local state = if on == nil then "back to what Roblox says" elseif on then "on" else "off"
		announce(player, `{key}: {state}.`, "success")
	end,
	-- "/luck": the star luck rules' state for you (D-039, D-067), in a
	-- notice and in the Output. "/luck tickets N" sets the save's tickets
	-- sold (the rules read it at each guest), "/luck minutes M" makes the
	-- last star (or the session's start) M minutes ago, "/luck new" starts
	-- the session's luck over, as if you had just joined. The last words say
	-- how the headliner stands with your cinema (D-103): away, coming, visits.
	luck = function(player, args)
		local profile = PlayerData.get(player)
		if profile == nil then
			return
		end
		local action = string.lower(args[1] or "")
		local amount = tonumber(args[2])
		local streak, now = BoxOffice.luckForTesting(player, action == "new")
		if streak == nil then
			return
		end
		if action == "tickets" and amount then
			profile.stats.ticketsSold = math.max(0, math.floor(amount))
		elseif action == "minutes" and amount then
			-- Taken now if no guest came yet, so the first one keeps it.
			streak.startTickets = streak.startTickets or profile.stats.ticketsSold
			streak.lastAt = now - math.max(0, amount) * 60
		end
		local luck = Rarity.describeLuck(Config.LegendaryLuck, streak, profile.stats.ticketsSold, now)
		local text = `Luck: {luck}; waiting outside: {player:GetAttribute("StarOutside") or "no star"}; `
			.. `the Pellicano: {Headliner.status(player) or "not counted yet"}.`
		print(`[DevCommands] {text}`)
		announce(player, text, "info")
	end,
	-- "/away 60": pays now as if you had been away 60 minutes (D-023,
	-- D-078), with the same rules and Welcome Back card as a real join.
	-- "/away 60 rejoin": your save says you left 60 minutes ago, and stops
	-- following the clock until you leave: Stop and Play again (or rejoin)
	-- to be paid by a real join.
	away = function(player, args)
		local minutes = math.max(0, tonumber(args[1]) or 60)
		if string.lower(args[2] or "") == "rejoin" then
			if OfflineEarnings.leaveForTesting(player, minutes) then
				announce(
					player,
					`Your save says you left {minutes} min ago. Stop and Play again to be paid.`,
					"info"
				)
			end
			return
		end
		local payout = OfflineEarnings.payForTesting(player, minutes)
		if payout == nil then
			return
		end
		print(
			`[DevCommands] /away {minutes}: staff ${math.floor(payout.perMinute)}/min, `
				.. `counted {payout.counted} s, x{payout.boost}, paid ${payout.amount}`
		)
		if payout.counted <= 0 then
			local least = Config.OfflineEarnings.minSeconds // 60
			announce(player, `Away under {least} min pays nothing: that's a rejoin.`, "info")
		end
	end,
	-- "/films": how many films you own (D-083). "/films next" wins the next
	-- film you don't own, as a goal would: it premieres on your next show
	-- and the NEW FILM banner shows. "/films all" gives every film (no
	-- premieres), "/films reset" takes back every film won.
	films = function(player, args)
		local text = Films.setForTesting(player, string.lower(args[1] or ""))
		if text then
			announce(player, text, "info")
		end
	end,
	-- "/stars": your cinema's appeal, stars and sales bonus (D-082), and
	-- how many of each decoration it has (past perKind, more add nothing).
	stars = function(player)
		local score = Appeal.score(player)
		if score == nil then
			announce(player, "Your cinema isn't counted yet.", "info")
			return
		end
		local rules = Config.Appeal
		local nextAt = rules.stars[score.stars + 1]
		local kinds: { string } = {}
		for kind, count in score.counted do
			table.insert(kinds, `{kind} {count}/{rules.perKind}`)
		end
		table.sort(kinds)
		local text = `Appeal {score.points}, {score.stars} star{if score.stars == 1 then "" else "s"} `
			.. `(sales x{string.format("%.2f", Appeal.multiplier(player))}); `
			.. (if nextAt then `next star at {nextAt}` else "top star")
		print(`[DevCommands] {text}. Counted: {table.concat(kinds, ", ")}`)
		announce(player, text, "info")
	end,
	-- "/photo": a star comes and stops on your red carpet (D-103), as every
	-- star does ("/legendary" ones walk straight to the line). "/photo
	-- diamond" names it. "/photo all", "/photo visits 3" and "/photo none"
	-- change the album.
	photo = function(player, args)
		local first = string.lower(args[1] or "")
		if first == "all" or first == "none" or first == "visits" then
			Photos.setForTesting(player, first, tonumber(args[2]))
			return
		end
		local query = if first ~= "" then first else nil
		local legendary = query == nil or Creatures.findSpecies("Legendary", query) ~= nil
		local rarity = if legendary then "Legendary" else "Mythic"
		if not BoxOffice.starForTesting(player, rarity, query) then
			announce(player, "A star is on your red carpet already.", "warning")
		end
	end,
	resetdata = function(player)
		if PlayerData.resetForTesting(player) then
			Cash.refresh(player)
			Upgrades.publish(player)
			Settings.publish(player) -- back to the defaults
			Land.refresh(player) -- back to the start tiles
			Build.refresh(player) -- back to the starter cinema
			Photos.refresh(player) -- no photos
			Goals.refresh(player) -- back to the first goal
			-- A new save's luck: Glu Glu first, and the Pellicano to be
			-- earned again.
			BoxOffice.luckForTesting(player, true)
			CinemaNames.refresh(player) -- back to "<DisplayName>'s Cinema"
		end
	end,
}

local function register(name: string, handler: Handler)
	local command = Instance.new("TextChatCommand")
	command.Name = `Dev_{name}`
	command.PrimaryAlias = `/{name}`
	-- Live servers keep these out of chat's command suggestions, so players
	-- are not offered "/cash" or "/resetdata" (typed by anyone but the team,
	-- they do nothing). Studio lists them, for testing.
	command.AutocompleteVisible = RunService:IsStudio()
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player == nil or not isAuthorized(player) then
			return
		end
		local args = string.split(text, " ")
		table.remove(args, 1) -- drop the "/name" part
		handler(player, args)
	end)
end

function DevCommands.init() end

function DevCommands.start()
	for name, handler in COMMANDS do
		register(name, handler)
	end
	Players.PlayerRemoving:Connect(function(player)
		showcaseBackups[player] = nil
	end)
end

return DevCommands
