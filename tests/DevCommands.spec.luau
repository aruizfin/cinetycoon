--!strict
-- Runs the REAL server/Systems/DevCommands.luau against fake Roblox services:
-- the chat commands must do nothing for players outside the team on live
-- servers, and live servers must not offer them in chat's suggestions.
-- The systems the commands call are spies that note each call.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local TestKit = require("./TestKit")

local SOURCE_PATH = "src/server/Systems/DevCommands.luau"
local TEAM_USER_ID = 7

type Command = {
	ClassName: string,
	Name: string,
	PrimaryAlias: string,
	AutocompleteVisible: boolean,
	Parent: any,
	handlers: { (source: any, text: string) -> () },
	Triggered: any,
}

type Server = {
	commands: { [string]: Command }, -- by PrimaryAlias, e.g. "/cash"
	calls: { string }, -- "Cash.add", ... in call order
	callArgs: { { any } }, -- each call's arguments, in the same order
	textChatService: any,
	join: (userId: number) -> any,
	say: (userId: number, text: string) -> (),
}

-- Loads a fresh copy of DevCommands as one game server.
local function startServer(isStudio: boolean): Server
	local calls: { string } = {}
	local callArgs: { { any } } = {}
	local playersByUserId: { [number]: any } = {}
	local commands: { [string]: Command } = {}

	-- Any function on a spy module notes "<Module>.<function>" and returns
	-- nil, but for the ones that say whether they did it: they did.
	local function spy(moduleName: string): any
		return setmetatable({}, {
			__index = function(_, key: string): any
				return function(...: any): any
					table.insert(calls, `{moduleName}.{key}`)
					table.insert(callArgs, { ... })
					return if key == "resetForTesting" or key == "starForTesting" then true else nil
				end
			end,
		})
	end

	local modules: { [any]: any } = {}
	local function folder(children: { [string]: any }): any
		return {
			WaitForChild = function(_, name: string): any
				return assert(children[name], `fake instance has no child {name}`)
			end,
		}
	end
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end

	local systemNames = {
		"PlayerData",
		"Cash",
		"Upgrades",
		"Settings",
		"BoxOffice",
		"Land",
		"Build",
		"Shows",
		"Onboarding",
		"Goals",
		"CinemaNames",
		"Passes",
		"OfflineEarnings",
		"Films",
		"Appeal",
		"Photos",
		"Headliner",
		"Remotes",
	}
	local systems: { [string]: any } = {}
	for _, name in systemNames do
		systems[name] = token(name, spy(name))
	end
	systems.DevAccounts = token("DevAccounts", {
		isDev = function(player: any): boolean
			return player.UserId == TEAM_USER_ID
		end,
	})
	local logic = folder({ Rarity = token("Rarity", spy("Rarity")) })
	local shared = folder({
		Config = token("Config", {}),
		ShowcaseCinema = token("ShowcaseCinema", {}),
		Creatures = token("Creatures", {
			findSpecies = function(rarity: string, query: string?): string?
				local known = { Legendary = "stellina", Mythic = "diamond" }
				return if query ~= nil and known[rarity] == query then query else nil
			end,
		}),
		Logic = logic,
	})

	local textChatService = { Name = "TextChatService" }
	local services = {
		Players = {
			GetPlayerByUserId = function(_, userId: number): any
				return playersByUserId[userId]
			end,
			PlayerRemoving = {
				Connect = function() end,
			},
		},
		ReplicatedStorage = folder({ Shared = shared }),
		RunService = {
			IsStudio = function()
				return isStudio
			end,
		},
		TextChatService = textChatService,
	}
	local game = {
		GetService = function(_, name: string): any
			return assert((services :: any)[name], `no fake service {name}`)
		end,
	}
	local Instance = {
		new = function(className: string): any
			assert(className == "TextChatCommand", `unexpected Instance.new("{className}")`)
			local command = {
				ClassName = className,
				Name = className,
				PrimaryAlias = "",
				AutocompleteVisible = true, -- Roblox's default
				Parent = nil,
				handlers = {},
			} :: Command
			command.Triggered = {
				Connect = function(_, handler: (source: any, text: string) -> ())
					table.insert(command.handlers, handler)
				end,
			}
			-- Noted by alias once registering is done (Parent is set last).
			return setmetatable({}, {
				__index = command,
				__newindex = function(_, key: string, value: any)
					(command :: any)[key] = value
					if key == "Parent" and value ~= nil then
						commands[command.PrimaryAlias] = command
					end
				end,
			})
		end,
	}

	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "DevCommands",
		environment = {
			game = game,
			script = { Parent = folder(systems) },
			Instance = Instance,
			task = realTask,
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
		},
	})
	local DevCommands = chunk()
	DevCommands.init()
	DevCommands.start()

	return {
		commands = commands,
		calls = calls,
		callArgs = callArgs,
		textChatService = textChatService,
		join = function(userId: number): any
			local player = { UserId = userId, Name = `Player{userId}` }
			playersByUserId[userId] = player
			return player
		end,
		-- Chat runs a command the way Roblox does: its Triggered handlers get
		-- the speaker's TextSource and the whole message.
		say = function(userId: number, text: string)
			local alias = string.split(text, " ")[1]
			local command = assert(commands[alias], `no command {alias}`)
			for _, handler in command.handlers do
				handler({ UserId = userId }, text)
			end
		end,
	}
end

local function aliases(server: Server): { string }
	local list = {}
	for alias in server.commands do
		table.insert(list, alias)
	end
	table.sort(list)
	return list
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Dev commands on a live server", function()
		it("do nothing for a player who is not on the team, whatever they type", function()
			local server = startServer(false)
			server.join(101)
			expect(#aliases(server) >= 10).toBe(true)
			for _, alias in aliases(server) do
				server.say(101, `{alias} 999999`)
			end
			expect(#server.calls).toBe(0)
		end)

		it("work for the team's accounts (DevAccounts)", function()
			local server = startServer(false)
			server.join(TEAM_USER_ID)
			server.say(TEAM_USER_ID, "/cash 500")
			expect(server.calls).toEqual({ "Cash.add" })
		end)

		it("are not offered in chat's command suggestions", function()
			local server = startServer(false)
			for _, alias in aliases(server) do
				expect(server.commands[alias].AutocompleteVisible).toBe(false)
			end
		end)
	end)

	describe("Dev commands in Studio", function()
		it("work for anyone, and chat suggests them", function()
			local server = startServer(true)
			server.join(101)
			server.say(101, "/cash 500")
			expect(server.calls).toEqual({ "Cash.add" })
			for _, alias in aliases(server) do
				expect(server.commands[alias].AutocompleteVisible).toBe(true)
			end
		end)

		it("are one command per name, each a chat command under TextChatService", function()
			local server = startServer(true)
			for alias, command in server.commands do
				expect(command.Name).toBe(`Dev_{string.sub(alias, 2)}`)
				expect(command.Parent).toBe(server.textChatService)
			end
		end)

		it("/legendary and /mythic bring the creature named, as many as asked (D-081)", function()
			local server = startServer(true)
			local player = server.join(101)
			server.say(101, "/legendary stellina")
			server.say(101, "/mythic 2 diamond")
			server.say(101, "/legendary  pell 3") -- a double space, the number last
			server.say(101, "/legendary")
			expect(#server.calls).toBe(4)
			for _, call in server.calls do
				expect(call).toBe("BoxOffice.addGuestsForTesting")
			end
			expect(server.callArgs[1]).toEqual({ player, 1, "Legendary", "stellina" })
			expect(server.callArgs[2]).toEqual({ player, 2, "Mythic", "diamond" })
			expect(server.callArgs[3]).toEqual({ player, 3, "Legendary", "pell" })
			expect(server.callArgs[4]).toEqual({ player, 1, "Legendary" })
		end)

		it("/resetdata starts the star luck over too: Glu Glu comes first again (D-103)", function()
			local server = startServer(true)
			local player = server.join(101)
			server.say(101, "/resetdata")
			expect(server.calls[1]).toBe("PlayerData.resetForTesting")
			local luck = table.find(server.calls, "BoxOffice.luckForTesting")
			expect(luck).toBeTruthy()
			expect(server.callArgs[luck :: number]).toEqual({ player, true })
		end)

		it("/photo brings a star to the red carpet, or changes the album (D-103)", function()
			local server = startServer(true)
			local player = server.join(101)
			server.say(101, "/photo")
			server.say(101, "/photo Stellina")
			server.say(101, "/photo diamond")
			server.say(101, "/photo visits 3")
			server.say(101, "/photo none")
			local stars, album = {}, {}
			for index, call in server.calls do
				if call == "BoxOffice.starForTesting" then
					table.insert(stars, server.callArgs[index])
				elseif call == "Photos.setForTesting" then
					table.insert(album, server.callArgs[index])
				end
			end
			expect(stars).toEqual({
				{ player, "Legendary" },
				{ player, "Legendary", "stellina" },
				{ player, "Mythic", "diamond" },
			})
			expect(album).toEqual({ { player, "visits", 3 }, { player, "none" } })
		end)

		it("/rare and /epic bring the creatures that are no stars, the same way (D-094)", function()
			local server = startServer(true)
			local player = server.join(101)
			server.say(101, "/rare opossum")
			server.say(101, "/rare 2 tarsio")
			server.say(101, "/epic volpe")
			server.say(101, "/rare")
			for _, call in server.calls do
				expect(call).toBe("BoxOffice.addGuestsForTesting")
			end
			expect(server.callArgs).toEqual({
				{ player, 1, "Rare", "opossum" },
				{ player, 2, "Rare", "tarsio" },
				{ player, 1, "Epic", "volpe" },
				{ player, 1, "Rare" },
			})
		end)
	end)
end
