--!strict
-- Runs the REAL server/Systems/StarWait.luau and Headliner.luau against fake
-- systems (D-103): star guests wait outside while their owner is in build
-- mode, the one a cinema has to earn stays away until the server counts 3
-- cinema stars, and a client can only say where its player is: never that
-- anybody should come.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local HeadlinerRules = require("../src/shared/Logic/Headliner")
local RateLimiter = require("../src/shared/Logic/RateLimiter")
local StarWaitRules = require("../src/shared/Logic/StarWait")

local PELLICANO, GOLDEN = "CiakCiakPellicano", "GoldenPellicano"

-- Config uses Roblox types (Color3): only the table asked for, from its text.
local function configTable(name: string): any
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, `\n\t{name} = (%b\{\})`)
	assert(block, `Config's {name} table not found`)
	return luau.load(`return {block}`)()
end

type Server = {
	Headliner: any,
	StarWait: any,
	wait: StarWaitRules.Rules,
	join: (goals: { string }?) -> any, -- a player whose save has these goals done
	stars: (player: any, stars: number) -> (), -- their cinema is counted: this many stars
	doGoal: (player: any, id: string) -> (),
	say: (player: any, free: unknown) -> (), -- their client's StreetInView
	comes: (player: any) -> string?, -- the species (or the rarity) of the star that walks in now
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
	local rules: HeadlinerRules.Rules = configTable("Headliner")
	local wait: StarWaitRules.Rules = configTable("StarWait")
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

	local built: { [string]: any } = {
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
				assert(name == "StreetInView", `unexpected remote {name}`)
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
	}
	local systems = folder(built)
	local services: { [string]: any } = {
		Players = { PlayerRemoving = playerRemoving },
		ReplicatedStorage = folder({
			Shared = folder({
				Config = token("Config", { Headliner = rules, StarWait = wait }),
				Logic = folder({
					Headliner = token("HeadlinerRules", HeadlinerRules),
					RateLimiter = token("RateLimiter", RateLimiter),
					StarWait = token("StarWaitRules", StarWaitRules),
				}),
			}),
		}),
	}
	local environment = {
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
	}
	local function load(name: string): any
		local system = luau.load(fs.readFile(`src/server/Systems/{name}.luau`), {
			debugName = name,
			environment = environment,
		})()
		built[name] = token(name, system)
		return system
	end
	-- As Main.server does: each required, then started, in this order.
	local StarWait = load("StarWait")
	local Headliner = load("Headliner")
	for _, system in { StarWait, Headliner } do
		system.init()
	end
	for _, system in { StarWait, Headliner } do
		system.start()
	end

	return {
		Headliner = Headliner,
		StarWait = StarWait,
		wait = wait,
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
		comes = function(player: any): string?
			local star = StarWait.next(player)
			if star and star.species == PELLICANO then
				Headliner.arrived(player) -- as BoxOffice does
			end
			return if star then star.species or star.rarity else nil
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

	describe("Star guests at the door, on the server (D-103)", function()
		it("lets a star in at once, or when its owner is out of build mode", function()
			local server = startServer()
			local player = server.join()
			server.say(player, true)
			server.run(60)
			server.StarWait.add(player, { rarity = "Legendary" })
			expect(player:GetAttribute("StarOutside")).toBe("Legendary")
			expect(server.comes(player)).toBe("Legendary")
			expect(player:GetAttribute("StarOutside")).toBeNil()
			server.say(player, false)
			server.run(60)
			server.StarWait.add(player, { rarity = "Mythic" })
			server.run(server.wait.maxSeconds - 10)
			expect(server.comes(player)).toBeNil()
			expect(player:GetAttribute("StarOutside")).toBe("Mythic")
			server.say(player, true)
			expect(server.comes(player)).toBeNil()
			server.run(server.wait.settleSeconds)
			expect(server.comes(player)).toBe("Mythic")
			expect(server.comes(player)).toBeNil()
		end)

		it("never keeps one longer than two minutes, whatever a client says", function()
			local server = startServer()
			local player = server.join()
			server.StarWait.add(player, { rarity = "Legendary" })
			for _ = 1, server.wait.maxSeconds - 1 do
				server.say(player, false)
				server.run(1)
			end
			expect(server.comes(player)).toBeNil()
			server.run(1)
			expect(server.comes(player)).toBe("Legendary")
		end)

		it("takes nothing but true or false from a client, five times a second", function()
			local server = startServer()
			local player = server.join()
			for _, junk in { 3, "true", {}, math.huge } :: { any } do
				server.say(player, junk)
				server.run(1)
			end
			server.say(player, nil)
			server.StarWait.add(player, { rarity = "Legendary" })
			server.run(60)
			expect(server.comes(player)).toBeNil() -- not a word yet: still loading
			-- Two answers in one moment: the second is dropped.
			server.say(player, false)
			server.say(player, true)
			server.run(10)
			expect(server.comes(player)).toBeNil()
			server.say(player, true) -- the client says it again every 5 seconds
			server.run(server.wait.settleSeconds)
			expect(server.comes(player)).toBe("Legendary")
			-- Nothing a client says brings anybody.
			for _ = 1, 20 do
				server.say(player, true)
				server.run(30)
				expect(server.comes(player)).toBeNil()
			end
		end)

		it("leaves the banner of a cinema star its time", function()
			local server = startServer()
			local player = server.join()
			server.say(player, true)
			server.stars(player, 0)
			server.run(60)
			server.stars(player, 1)
			server.StarWait.add(player, { rarity = "Legendary" })
			server.run(server.wait.bannerSeconds - 1)
			expect(server.comes(player)).toBeNil()
			server.run(1)
			expect(server.comes(player)).toBe("Legendary")
			-- A star lost (a decoration sold) has no banner.
			server.run(60)
			server.stars(player, 0)
			server.StarWait.add(player, { rarity = "Legendary" })
			expect(server.comes(player)).toBe("Legendary")
		end)

		it("keeps each player's own door, and forgets it when they leave", function()
			local server = startServer()
			local one, other = server.join(), server.join()
			server.say(one, false)
			server.say(other, true)
			server.run(60)
			server.StarWait.add(one, { rarity = "Legendary" })
			expect(other:GetAttribute("StarOutside")).toBeNil()
			expect(server.comes(other)).toBeNil()
			server.leave(one)
			server.StarWait.add(one, { rarity = "Mythic" }) -- too late
			server.say(one, true)
			server.run(300)
			expect(server.comes(one)).toBeNil()
			server.StarWait.clear(one)
		end)
	end)

	describe("The headliner on the server (D-103)", function()
		it("says nothing before the cinema is counted, and he stays away", function()
			local server = startServer()
			local player = server.join()
			server.run(5)
			expect(player:GetAttribute("Headliner")).toBeNil()
			expect(server.Headliner.status(player)).toBeNil()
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
			server.say(player, false) -- in build mode
			server.stars(player, 3)
			expect(player:GetAttribute("Headliner")).toBe("coming") -- at once, for the star's banner
			expect(player:GetAttribute("StarOutside")).toBeNil() -- his notice has words of its own
			server.run(600)
			expect(server.comes(player)).toBeNil() -- he waits as long as it takes
			server.say(player, true) -- the star's banner goes up now
			server.run(server.wait.bannerSeconds - 0.5)
			expect(server.comes(player)).toBeNil()
			expect(server.Headliner.away(player)[PELLICANO]).toBe(true) -- no star of the luck rules is him
			server.run(0.5)
			expect(server.comes(player)).toBe(PELLICANO)
			expect(player:GetAttribute("Headliner")).toBe("visits")
			server.run(600)
			expect(server.comes(player)).toBeNil() -- one visit
			local away = server.Headliner.away(player)
			expect(away[PELLICANO] or away[GOLDEN]).toBe(false)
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
				expect(server.comes(player)).toBeNil()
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
			server.run(server.wait.bannerSeconds)
			expect(server.comes(player)).toBe(PELLICANO)
			expect(server.comes(player)).toBeNil()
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
			expect(server.comes(plain)).toBeNil()
			server.leave(pretty)
			expect(server.Headliner.status(pretty)).toBeNil()
			server.stars(pretty, 5) -- a late redraw after they left
			server.say(pretty, true)
			server.Headliner.arrived(pretty)
			server.run(120)
			expect(server.Headliner.status(pretty)).toBeNil()
			expect(server.comes(pretty)).toBeNil()
		end)

		it("starts over for a test, as if the player had just joined", function()
			local server = startServer()
			local player = server.join()
			server.stars(player, 0)
			server.say(player, true)
			server.run(1)
			server.stars(player, 3)
			server.stars(player, 1)
			server.Headliner.refresh(player) -- while he waits: he goes home
			expect(player:GetAttribute("Headliner")).toBe("away")
			server.run(600)
			expect(server.comes(player)).toBeNil()
			server.stars(player, 3)
			expect(player:GetAttribute("Headliner")).toBe("coming")
			server.Headliner.refresh(player) -- with the stars: nothing owed
			expect(player:GetAttribute("Headliner")).toBe("visits")
			server.leave(player)
			server.Headliner.refresh(player)
			expect(server.Headliner.status(player)).toBeNil()
		end)
	end)

	describe("the stars in the rest of the server", function()
		local boxOffice = fs.readFile("src/server/Systems/BoxOffice.luau")
		local main = fs.readFile("src/server/Main.server.luau")

		it("starts after the stars it counts and before the ticket line that asks it", function()
			local at = 0
			for _, name in { "Appeal", "StarWait", "Headliner", "BoxOffice" } do
				local found = assert(string.find(main, `name = "{name}"`, 1, true), `no {name}`)
				expect(found > at).toBe(true)
				at = found
			end
		end)

		it("sends every star that luck brings to the door, and lets it in from there", function()
			-- One place rolls the street's guests, and a star it rolls waits.
			local street = assert(string.match(boxOffice, "local function nextGuest%(.-\nend\n"))
			expect(string.find(street, "if announces(rarity) then", 1, true) ~= nil).toBe(true)
			expect(string.find(street, "StarWait.add(player, { rarity = rarity })", 1, true) ~= nil).toBe(
				true
			)
			expect(string.find(street, "rarity = rollOrdinary(player)", 1, true) ~= nil).toBe(true)
			-- Who comes in its place: no other star, and nobody this cinema is
			-- too young for (D-100; the odds are in Crowd.spec).
			local ordinary = assert(string.match(boxOffice, "local function rollOrdinary%(.-\nend\n"))
			expect(
				string.find(ordinary, "not announces(id) and Crowd.comes(Config.Crowd, sold, id)", 1, true)
					~= nil
			).toBe(true)
			local tick = assert(string.match(boxOffice, "GuestQueue%.tick%(.*"))
			expect(string.find(tick, "return nextGuest(player)", 1, true) ~= nil).toBe(true)
			expect(string.find(tick, "= nextStar(player)", 1, true) ~= nil).toBe(true)
			expect(string.find(boxOffice, "away = Headliner.away(player)", 1, true) ~= nil).toBe(true)
		end)
	end)
end
