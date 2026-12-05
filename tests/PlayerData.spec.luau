--!strict
-- Runs the REAL server/Systems/PlayerData.luau against fake Roblox services
-- and an in-memory DataStore, so the riskiest code we have (saves and
-- session locks) is tested in CI like the pure rules are.
--
-- Each "server" is a fresh copy of the module with its own JobId and
-- players; servers can share one store to test server hops. Waits inside the
-- module run 20x faster (retry backoffs), while the fake DataStore takes real
-- time so a save can be "in flight" when the test checks something.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local TestKit = require("./TestKit")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local SessionLock = require("../src/shared/Logic/SessionLock")

local SOURCE_PATH = "src/server/Systems/PlayerData.luau"
local TIME_SCALE = 0.05 -- module waits run 20x faster

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Fake DataStore: UpdateAsync takes `delay` real seconds, copies values like
-- a real store serializes them, and counts writes still in flight.
type Store = {
	records: { [string]: any },
	delay: number,
	inFlight: number,
	UpdateAsync: (self: Store, key: string, transform: (any) -> any) -> any,
}

local function newStore(): Store
	local store = {} :: Store
	store.records = {}
	store.delay = 0
	store.inFlight = 0
	function store.UpdateAsync(self: Store, key: string, transform: (any) -> any): any
		self.inFlight += 1
		if self.delay > 0 then
			realTask.wait(self.delay)
		end
		local result = transform(deepCopy(self.records[key]))
		if result ~= nil then
			self.records[key] = deepCopy(result)
		end
		self.inFlight -= 1
		return result
	end
	return store
end

type Signal = {
	handlers: { (...any) -> () },
	Connect: (self: Signal, handler: (...any) -> ()) -> any,
	Fire: (self: Signal, ...any) -> (),
}

local function newSignal(): Signal
	local signal = {} :: Signal
	signal.handlers = {}
	function signal.Connect(self: Signal, handler: (...any) -> ()): any
		table.insert(self.handlers, handler)
		return {
			Disconnect = function() end,
		}
	end
	function signal.Fire(self: Signal, ...: any)
		for _, handler in self.handlers do
			realTask.spawn(handler, ...)
		end
	end
	return signal
end

type Server = {
	PlayerData: any,
	join: (userId: number) -> any,
	leave: (player: any) -> (),
	shutdown: () -> (),
	stop: () -> (),
	warnings: { string },
}

-- Loads a fresh copy of PlayerData as one game server.
local function startServer(store: Store, jobId: string): Server
	local stopped = false
	local playersList: { any } = {}
	local Players = {
		PlayerAdded = newSignal(),
		PlayerRemoving = newSignal(),
		GetPlayers = function()
			return table.clone(playersList)
		end,
	}
	local closeHandlers: { () -> () } = {}
	local warnings: { string } = {}

	-- Module requires go through these tokens.
	local tokens = {
		Config = { name = "Config" },
		ProfileSchema = { name = "ProfileSchema" },
		SessionLock = { name = "SessionLock" },
	}
	local modules = {
		[tokens.Config] = { AUTOSAVE_INTERVAL_SECONDS = 60 },
		[tokens.ProfileSchema] = ProfileSchema,
		[tokens.SessionLock] = SessionLock,
	}
	local function folder(children: { [string]: any }): any
		return {
			WaitForChild = function(_, name: string): any
				return assert(children[name], `fake instance has no child {name}`)
			end,
		}
	end
	local logic = folder({ ProfileSchema = tokens.ProfileSchema, SessionLock = tokens.SessionLock })
	local shared = folder({ Config = tokens.Config, Logic = logic })
	local services = {
		DataStoreService = {
			GetDataStore = function()
				return store
			end,
		},
		Players = Players,
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		ReplicatedStorage = folder({ Shared = shared }),
	}
	local game = {
		JobId = jobId,
		GetService = function(_, name: string): any
			return assert((services :: any)[name], `no fake service {name}`)
		end,
		BindToClose = function(_, handler: () -> ())
			table.insert(closeHandlers, handler)
		end,
	}
	-- Waits run faster; once the test is over, background loops park forever
	-- so they do not keep Lune running.
	local fastTask = {
		spawn = realTask.spawn,
		defer = realTask.defer,
		delay = realTask.delay,
		wait = function(seconds: number?): number
			if stopped then
				coroutine.yield()
			end
			local waited = realTask.wait((seconds or 0) * TIME_SCALE)
			if stopped then
				coroutine.yield()
			end
			return waited / TIME_SCALE
		end,
	}

	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "PlayerData",
		environment = {
			game = game,
			task = fastTask,
			require = function(token: any): any
				return assert(modules[token], "unexpected require")
			end,
			warn = function(...: any)
				local parts = {}
				for _, value in { ... } do
					table.insert(parts, tostring(value))
				end
				table.insert(warnings, table.concat(parts, " "))
			end,
		},
	})
	local PlayerData = chunk()
	PlayerData.init()
	PlayerData.start()

	local server: Server = {
		PlayerData = PlayerData,
		warnings = warnings,
		join = function(userId: number): any
			local player = {
				UserId = userId,
				Name = `Player{userId}`,
				Parent = Players,
				kicked = nil :: string?,
			}
			function player.Kick(self: any, message: string)
				self.kicked = message
				self.Parent = nil
			end
			table.insert(playersList, player)
			Players.PlayerAdded:Fire(player)
			return player
		end,
		leave = function(player: any)
			local index = table.find(playersList, player)
			if index then
				table.remove(playersList, index)
			end
			player.Parent = nil
			Players.PlayerRemoving:Fire(player)
		end,
		shutdown = function()
			for _, handler in closeHandlers do
				handler()
			end
		end,
		stop = function()
			stopped = true
		end,
	}
	return server
end

-- Polls (in real time) until `check` is true or `timeout` seconds pass.
local function waitUntil(check: () -> boolean, timeout: number?): boolean
	local deadline = os.clock() + (timeout or 3)
	while os.clock() < deadline do
		if check() then
			return true
		end
		realTask.wait(0.01)
	end
	return check()
end

local KEY = "player_101"

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("loading", function()
		it("gives a new player a fresh profile and claims the save for this server", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local player = server.join(101)
			expect(waitUntil(function()
				return server.PlayerData.get(player) ~= nil
			end)).toBe(true)
			expect(server.PlayerData.get(player).cash).toBe(0)
			expect(store.records[KEY].lock.jobId).toBe("server-A")
			server.stop()
		end)

		it("kicks instead of loading when another live server holds the save", function()
			local store = newStore()
			store.records[KEY] = {
				data = { version = ProfileSchema.CURRENT_VERSION, cash = 999 },
				lock = SessionLock.make("server-B", os.time()),
			}
			local server = startServer(store, "server-A")
			local player = server.join(101)
			expect(waitUntil(function()
				return player.kicked ~= nil
			end, 5)).toBe(true)
			expect(server.PlayerData.get(player)).toBeNil()
			-- Their data and the other server's lock are untouched.
			expect(store.records[KEY].data.cash).toBe(999)
			expect(store.records[KEY].lock.jobId).toBe("server-B")
			server.stop()
		end)
	end)

	describe("leaving", function()
		it("saves the profile and hands the save back", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local player = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(player) ~= nil
			end)
			server.PlayerData.get(player).cash = 50
			server.leave(player)
			expect(waitUntil(function()
				return server.PlayerData.get(player) == nil and store.inFlight == 0
			end)).toBe(true)
			expect(store.records[KEY].data.cash).toBe(50)
			expect(store.records[KEY].lock).toBeNil()
			server.stop()
		end)

		it("a server hop waits for the old server's save, then loads it (no lost progress)", function()
			local store = newStore()
			local serverA = startServer(store, "server-A")
			local onA = serverA.join(101)
			waitUntil(function()
				return serverA.PlayerData.get(onA) ~= nil
			end)
			serverA.PlayerData.get(onA).cash = 120

			-- The player shows up on server B before A has let go.
			local serverB = startServer(store, "server-B")
			local onB = serverB.join(101)
			realTask.wait(0.02)
			expect(serverB.PlayerData.get(onB)).toBeNil()

			serverA.leave(onA)
			expect(waitUntil(function()
				return serverB.PlayerData.get(onB) ~= nil
			end, 5)).toBe(true)
			expect(serverB.PlayerData.get(onB).cash).toBe(120)
			expect(store.records[KEY].lock.jobId).toBe("server-B")
			serverA.stop()
			serverB.stop()
		end)
	end)

	describe("shutdown", function()
		it("waits for a save that PlayerRemoving already started", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local player = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(player) ~= nil
			end)
			server.PlayerData.get(player).cash = 77

			store.delay = 0.3 -- the release save is still in flight below
			server.leave(player)
			realTask.wait(0.02)
			expect(store.inFlight).toBe(1)

			server.shutdown()
			-- BindToClose may only return once nothing is left to write.
			expect(store.inFlight).toBe(0)
			expect(store.records[KEY].data.cash).toBe(77)
			expect(store.records[KEY].lock).toBeNil()
			server.stop()
		end)

		it("saves and releases players who are still in the game", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local player = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(player) ~= nil
			end)
			server.PlayerData.get(player).cash = 31
			store.delay = 0.2

			server.shutdown()
			expect(store.inFlight).toBe(0)
			expect(store.records[KEY].data.cash).toBe(31)
			expect(store.records[KEY].lock).toBeNil()
			server.stop()
		end)

		it("waits for a player whose save is still loading, then hands it back", function()
			local store = newStore()
			store.delay = 0.2
			local server = startServer(store, "server-A")
			local player = server.join(101)
			realTask.wait(0.02) -- the load (and lock claim) is in flight
			player.Parent = nil -- the server is closing; everyone is leaving

			server.shutdown()
			expect(store.inFlight).toBe(0)
			expect(store.records[KEY]).toBeTruthy()
			expect(store.records[KEY].lock).toBeNil()
			server.stop()
		end)
	end)
end
