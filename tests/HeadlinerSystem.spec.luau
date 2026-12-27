--!strict
-- Runs the REAL server/Systems/Headliner.luau against fake systems (D-103):
-- the star guest a cinema has to earn stays away until the server counts 3
-- cinema stars, visits once its owner is out of build mode, and a client can
-- only say where its player is: never that he should come.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local HeadlinerRules = require("../src/shared/Logic/Headliner")
local RateLimiter = require("../src/shared/Logic/RateLimiter")

local SOURCE_PATH = "src/server/Systems/Headliner.luau"
local PELLICANO, GOLDEN = "CiakCiakPellicano", "GoldenPellicano"

-- Config uses Roblox types (Color3): only its Headliner table, from its text.
local function configRules(): HeadlinerRules.Rules
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "\n\tHeadliner = (%b{})")
	assert(block, "Config's Headliner table not found")
	return luau.load(`return {block}`)() :: HeadlinerRules.Rules
end

type Server = {
	Headliner: any,
	rules: HeadlinerRules.Rules,
	join: (goals: { string }?) -> any, -- a player whose save has these goals done
	stars: (player: any, stars: number) -> (), -- their cinema is counted: this many stars
	doGoal: (player: any, id: string) -> (),
	say: (player: any, free: unknown) -> (), -- their client's HeadlinerReady
	leave: (player: any) -> (),
	run: (seconds: number) -> (),
}

local function newSignal(): any
	local handlers: { (...any) -> () } = {}
	return {
		Connect = function(_, handler: (...any) -> ())
			table.insert(handlers, handler)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...: any)
			for _, handler in handlers do
				handler(...)
			end
		end,
	}
end

local function folder(children: { [string]: any }): any
	return {
		WaitForChild = function(_, name: string): any
			return assert(children[name], `fake instance has no child {name}`)
		end,
	}
end

local function startServer(): Server
	local rules = configRules()
	local now = 1000
	local waiting: { { at: number, thread: thread } } = {}
	local profiles: { [any]: any } = {}
	local counted: { [any]: number } = {} -- Appeal's stars, once counted
	local loaded: { (any) -> () } = {}
	local changed: { (any, number, number) -> () } = {}
	local playerRemoving, ready = newSignal(), newSignal()

	local modules: { [any]: any } = {}
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end

	local systems = folder({
		PlayerData = token("PlayerData", {
			get = function(player: any): any
				return profiles[player]
			end,
			onLoaded = function(callback: (any) -> ())
				table.insert(loaded, callback)
			end,
		}),
		Remotes = token("Remotes", {
			get = function(name: string): any
				assert(name == "HeadlinerReady", `unexpected remote {name}`)
				return { OnServerEvent = ready }
			end,
		}),
		Appeal = token("Appeal", {
			score = function(player: any): any
				return if counted[player] then { stars = counted[player] } else nil
			end,
			stars = function(player: any): number
				return counted[player] or 0
			end,
			onChanged = function(callback: (any, number, number) -> ())
				table.insert(changed, callback)
			end,
		}),
	})
	local services: { [string]: any } = {
		Players = { PlayerRemoving = playerRemoving },
		ReplicatedStorage = folder({
			Shared = folder({
				Config = token("Config", { Headliner = rules }),
				Logic = folder({
					Headliner = token("HeadlinerRules", HeadlinerRules),
					RateLimiter = token("RateLimiter", RateLimiter),
				}),
			}),
		}),
	}
	local Headliner = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Headliner",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = { Parent = systems },
			os = {
				clock = function(): number
					return now
				end,
			},
			task = {
				spawn = function(call: () -> ())
					assert(coroutine.resume(coroutine.create(call)))
				end,
				wait = function(seconds: number)
					table.insert(waiting, { at = now + seconds, thread = coroutine.running() })
					coroutine.yield()
				end,
			},
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
		},
	})()
	Headliner.init()
	Headliner.start()

	return {
		Headliner = Headliner,
		rules = rules,
		join = function(goals: { string }?): any
			local attributes: { [string]: any } = {}
			local player = {
				SetAttribute = function(_, name: string, value: any)
					attributes[name] = value
				end,
				GetAttribute = function(_, name: string): any
					return attributes[name]
				end,
			}
			profiles[player] = { goals = goals or {} }
			for _, callback in loaded do
				callback(player)
			end
			return player
		end,
		stars = function(player: any, stars: number)
			local previous = counted[player] or 0
			counted[player] = stars
			if stars ~= previous then -- as Appeal does
				for _, callback in changed do
					callback(player, stars, previous)
				end
			end
		end,
		doGoal = function(player: any, id: string)
			table.insert(profiles[player].goals, id)
		end,
		say = function(player: any, free: unknown)
			ready:Fire(player, free)
		end,
		leave = function(player: any)
			playerRemoving:Fire(player)
			profiles[player] = nil
			counted[player] = nil
		end,
		run = function(seconds: number)
			local stop = now + seconds
			while true do
				table.sort(waiting, function(a, b)
					return a.at < b.at
				end)
				local first = waiting[1]
				if first == nil or first.at > stop then
					break
				end
				table.remove(waiting, 1)
				now = math.max(now, first.at)
				assert(coroutine.resume(first.thread))
			end
			now = stop
		end,
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("The headliner on the server (D-103)", function()
		it("says nothing before the cinema is counted, and he stays away", function()
			local server = startServer()
			local player = server.join()
			server.run(5)
			expect(player:GetAttribute("Headliner")).toBeNil()
			expect(server.Headliner.status(player)).toBeNil()
			expect(server.Headliner.due(player)).toBe(false)
			local away = server.Headliner.away(player)
			expect(away[PELLICANO] and away[GOLDEN]).toBe(true)
		end)

		it("shows a new cinema with no star that he is away", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0) -- 0 stars is no change for Appeal: the tick sees it
			server.run(1)
			expect(player:GetAttribute("Headliner")).toBe("away")
		end)

		it("sends him once the cinema earns 3 stars and its owner is out of build mode", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0)
			server.run(1)
			server.stars(player, 1)
			server.stars(player, 2)
			expect(player:GetAttribute("Headliner")).toBe("away")
			server.stars(player, 3)
			expect(player:GetAttribute("Headliner")).toBe("coming") -- at once, for the star's banner
			server.say(player, false) -- in build mode
			server.run(600)
			expect(server.Headliner.due(player)).toBe(false)
			server.say(player, true)
			server.run(server.rules.settleSeconds - 0.5)
			expect(server.Headliner.due(player)).toBe(false)
			server.run(0.5)
			expect(server.Headliner.due(player)).toBe(true)
			expect(server.Headliner.away(player)[PELLICANO]).toBe(true) -- no star of the luck rules is him
			server.Headliner.arrived(player)
			expect(player:GetAttribute("Headliner")).toBe("visits")
			expect(server.Headliner.due(player)).toBe(false)
			local away = server.Headliner.away(player)
			expect(away[PELLICANO] or away[GOLDEN]).toBe(false)
		end)

		it("sends him to an owner whose client never says a word", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0)
			server.run(1)
			server.stars(player, 3)
			server.run(server.rules.silentSeconds - 1)
			expect(server.Headliner.due(player)).toBe(false)
			server.run(1)
			expect(server.Headliner.due(player)).toBe(true)
		end)

		it("takes nothing but true or false from a client, five times a second", function()
			local server = startServer()
			local player = server.join()
			-- Nothing a client says earns him.
			server.stars(player, 0)
			server.run(1)
			for _, junk in { true, 3, "coming", {}, math.huge } :: { any } do
				server.say(player, junk)
				server.run(1)
			end
			server.run(600)
			expect(player:GetAttribute("Headliner")).toBe("away")
			expect(server.Headliner.due(player)).toBe(false)
			-- Junk is not a word either: the silent rule still runs.
			server.stars(player, 3)
			for _, junk in { 3, "true", {} } :: { any } do
				server.say(player, junk)
				server.run(1)
			end
			server.say(player, nil)
			server.run(server.rules.silentSeconds)
			expect(server.Headliner.due(player)).toBe(true)
			-- Two answers in one moment: the second is dropped.
			local other = server.join()
			server.stars(other, 0)
			server.run(1)
			server.stars(other, 3)
			server.say(other, false)
			server.say(other, true)
			server.run(server.rules.silentSeconds + server.rules.settleSeconds)
			expect(server.Headliner.due(other)).toBe(false)
			server.say(other, true) -- the client says it again every 5 seconds
			server.run(server.rules.settleSeconds)
			expect(server.Headliner.due(other)).toBe(true)
		end)

		it("owes no visit to who joins with the stars, or with the goal done", function()
			local server = startServer()
			local pretty = server.join()
			server.stars(pretty, 4)
			local done = server.join({ "seats8", "stars3" })
			server.stars(done, 1) -- sold most of it since
			for _, player in { pretty, done } do
				server.run(1)
				expect(player:GetAttribute("Headliner")).toBe("visits")
				server.say(player, true)
				server.run(600)
				expect(server.Headliner.due(player)).toBe(false)
				expect(server.Headliner.away(player)[PELLICANO]).toBe(false)
			end
			-- He came to the one with the goal long ago; maybe never to the other.
			expect(server.Headliner.away(done)[GOLDEN]).toBe(false)
			expect(server.Headliner.away(pretty)[GOLDEN]).toBe(true)
			expect(server.Headliner.goalDone(done)).toBe(true)
			expect(server.Headliner.goalDone(pretty)).toBe(false)
		end)

		it("keeps his visit when the goal is done while he is on the way", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0)
			server.run(1)
			server.stars(player, 3)
			server.doGoal(player, "stars3")
			server.run(2)
			expect(player:GetAttribute("Headliner")).toBe("coming")
			local away = server.Headliner.away(player)
			expect(away[PELLICANO] and away[GOLDEN]).toBe(true)
			server.say(player, true)
			server.run(server.rules.settleSeconds)
			expect(server.Headliner.due(player)).toBe(true)
		end)

		it("keeps each player's own count, and forgets it when they leave", function()
			local server = startServer()
			local pretty, plain = server.join(), server.join()
			server.stars(pretty, 0)
			server.stars(plain, 0)
			server.run(1)
			server.stars(pretty, 3)
			expect(pretty:GetAttribute("Headliner")).toBe("coming")
			server.say(plain, true)
			server.run(120)
			expect(plain:GetAttribute("Headliner")).toBe("away")
			expect(server.Headliner.due(pretty)).toBe(true)
			expect(server.Headliner.due(plain)).toBe(false)
			server.leave(pretty)
			expect(server.Headliner.status(pretty)).toBeNil()
			expect(server.Headliner.due(pretty)).toBe(false)
			server.stars(pretty, 5) -- a late redraw after they left
			server.say(pretty, true)
			server.Headliner.arrived(pretty)
			server.run(120)
			expect(server.Headliner.status(pretty)).toBeNil()
		end)

		it("starts over for a test, as if the player had just joined", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0)
			server.run(1)
			server.stars(player, 3)
			server.Headliner.arrived(player)
			server.stars(player, 1)
			server.Headliner.refresh(player)
			expect(player:GetAttribute("Headliner")).toBe("away")
			server.stars(player, 3)
			expect(player:GetAttribute("Headliner")).toBe("coming")
			server.Headliner.refresh(player) -- with the stars: nothing owed
			expect(player:GetAttribute("Headliner")).toBe("visits")
			server.leave(player)
			server.Headliner.refresh(player)
			expect(server.Headliner.status(player)).toBeNil()
		end)
	end)

	describe("the headliner in the rest of the server", function()
		local boxOffice = fs.readFile("src/server/Systems/BoxOffice.luau")
		local main = fs.readFile("src/server/Main.server.luau")

		it("starts after the stars it counts and before the ticket line that asks it", function()
			local appeal = assert(string.find(main, "Appeal", 1, true))
			local headliner = assert(string.find(main, "Headliner", 1, true))
			local office = assert(string.find(main, "BoxOffice", 1, true))
			expect(appeal < headliner and headliner < office).toBe(true)
		end)

		it("is asked before the luck rules, and for each star picked", function()
			local due = assert(string.find(boxOffice, "if Headliner.due(player) then", 1, true))
			local roll = assert(string.find(boxOffice, "local rarity = rollRarity(player)", 1, true))
			expect(due < roll).toBe(true)
			expect(string.find(boxOffice, "away = Headliner.away(player)", 1, true) ~= nil).toBe(true)
		end)
	end)
end
