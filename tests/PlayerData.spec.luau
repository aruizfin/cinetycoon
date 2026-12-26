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
-- a real store serializes them, and counts writes still in flight. Set
-- `failNext` to make that many calls fail, as a DataStore having trouble does.
type Store = {
	records: { [string]: any },
	delay: number,
	inFlight: number,
	failNext: number,
	UpdateAsync: (self: Store, key: string, transform: (any) -> any) -> any,
}

local function newStore(): Store
	local store = {} :: Store
	store.records = {}
	store.delay = 0
	store.inFlight = 0
	store.failNext = 0
	function store.UpdateAsync(self: Store, key: string, transform: (any) -> any): any
		if self.failNext > 0 then
			self.failNext -= 1
			error("502: API Services rejected request (fake)")
		end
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

-- What kind of server a test runs, and the store line its build is set to
-- (as a Studio kit sets it). Left out: a live public server, PlayerData_v1.
type Place = {
	isStudio: boolean?,
	privateServerId: string?,
	privateServerOwnerId: number?,
	storeName: string?,
}

type Server = {
	PlayerData: any,
	storesOpened: { string }, -- the DataStore names the module asked for
	join: (userId: number) -> any,
	leave: (player: any) -> (),
	shutdown: () -> (),
	stop: () -> (),
	warnings: { string },
}

-- Loads a fresh copy of PlayerData as one game server.
local function startServer(store: Store, jobId: string, place: Place?): Server
	local where: Place = place or {}
	local stopped = false
	local storesOpened: { string } = {}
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
			GetDataStore = function(_, name: string)
				table.insert(storesOpened, name)
				return store
			end,
		},
		Players = Players,
		RunService = {
			IsStudio = function()
				return where.isStudio == true
			end,
		},
		ReplicatedStorage = folder({ Shared = shared }),
	}
	local game = {
		JobId = jobId,
		PrivateServerId = where.privateServerId or "",
		PrivateServerOwnerId = where.privateServerOwnerId or 0,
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

	local source = fs.readFile(SOURCE_PATH)
	if where.storeName then
		-- What a Studio kit does: rewrite the one store line.
		local line = 'local STORE_NAME = "PlayerData_v1"'
		local first, last = string.find(source, line, 1, true)
		assert(first and last, "store line not found")
		assert(string.find(source, "local STORE_NAME = ", last + 1, true) == nil, "store line found twice")
		source = string.sub(source, 1, first - 1)
			.. `local STORE_NAME = "{where.storeName}"`
			.. string.sub(source, last + 1)
	end
	local chunk = luau.load(source, {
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
		storesOpened = storesOpened,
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

-- Joins one player and waits for their save to load; returns the stores the
-- server opened and its warnings.
local function storesUsed(place: Place): ({ string }, { string })
	local server = startServer(newStore(), "server-A", place)
	local player = server.join(101)
	assert(
		waitUntil(function()
			return server.PlayerData.get(player) ~= nil
		end),
		"the save did not load"
	)
	server.stop()
	return server.storesOpened, server.warnings
end

local function mentions(warnings: { string }, text: string): boolean
	for _, line in warnings do
		if string.find(line, text, 1, true) then
			return true
		end
	end
	return false
end

-- Every file under `dir`, recursively.
local function sourceFiles(dir: string, into: { string }?): { string }
	local files = into or {}
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sourceFiles(path, files)
		else
			table.insert(files, path)
		end
	end
	return files
end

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

	describe("coming back to the same server", function()
		-- A quick rejoin often lands on the server the player just left. Our
		-- own lock does not stop that load, so it must wait for the earlier
		-- visit to finish with the save, or it reads older progress and the
		-- next autosave writes that older progress back over the newer.
		it("waits for the last visit's final save, retried after a failure, then loads it", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local first = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(first) ~= nil
			end)
			server.PlayerData.get(first).cash = 50

			store.failNext = 1 -- the final save's first try fails; it is tried again a moment later
			server.leave(first)
			local again = server.join(101) -- straight back, same server
			expect(waitUntil(function()
				return server.PlayerData.get(again) ~= nil
			end, 5)).toBe(true)
			expect(server.PlayerData.get(again).cash).toBe(50)
			-- The final save handed the lock back first, then this visit claimed it.
			expect(waitUntil(function()
				return store.inFlight == 0
			end)).toBe(true)
			expect(store.records[KEY].lock.jobId).toBe("server-A")
			expect(store.records[KEY].data.cash).toBe(50)
			server.stop()
		end)

		it("waits for a last visit that left while still loading, then claims the save", function()
			local store = newStore()
			store.delay = 0.2
			local server = startServer(store, "server-A")
			local first = server.join(101)
			realTask.wait(0.02) -- its load (and lock claim) is in flight
			server.leave(first)
			local again = server.join(101)
			expect(waitUntil(function()
				return server.PlayerData.get(again) ~= nil and store.inFlight == 0
			end, 5)).toBe(true)
			expect(server.PlayerData.get(first)).toBeNil()
			-- Not handed back by the first visit's late release after this one claimed it.
			expect(store.records[KEY].lock.jobId).toBe("server-A")
			server.stop()
		end)

		it("a player who leaves again while waiting is not loaded", function()
			local store = newStore()
			local server = startServer(store, "server-A")
			local first = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(first) ~= nil
			end)
			store.delay = 0.2 -- the final save is in flight below
			server.leave(first)
			local again = server.join(101)
			realTask.wait(0.05)
			server.leave(again) -- gone again before the first visit let go
			expect(waitUntil(function()
				return store.inFlight == 0
			end, 5)).toBe(true)
			realTask.wait(0.05)
			expect(server.PlayerData.get(again)).toBeNil()
			expect(store.records[KEY].lock).toBeNil()
			expect(#server.warnings).toBe(0)
			server.stop()
		end)

		it("a visit that left again does not hold up the next one", function()
			-- Back twice, very fast: the second visit was waiting for the
			-- first one's save when it left, and the third one waits for both.
			-- The two used to wait for each other until the limit.
			local store = newStore()
			local server = startServer(store, "server-A")
			local first = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(first) ~= nil
			end)
			server.PlayerData.get(first).cash = 50
			store.delay = 0.05 -- the final save is in flight below
			server.leave(first)
			local second = server.join(101)
			realTask.wait(0.01)
			server.leave(second)
			local third = server.join(101)
			-- Well under the 30 s limit, which is 1.5 s at this clock.
			expect(waitUntil(function()
				return server.PlayerData.get(third) ~= nil
			end, 1)).toBe(true)
			expect(third.kicked).toBeNil()
			expect(server.PlayerData.get(third).cash).toBe(50)
			expect(server.PlayerData.get(second)).toBeNil()
			expect(#server.warnings).toBe(0)
			server.PlayerData.get(third).cash = 70
			server.leave(third)
			expect(waitUntil(function()
				return store.inFlight == 0 and store.records[KEY].lock == nil
			end)).toBe(true)
			expect(store.records[KEY].data.cash).toBe(70)
			server.stop()
		end)

		it("waits when the same account joins before its last visit has left", function()
			-- Joining from a second device removes the first one, and the new
			-- Player can come in before the old one's PlayerRemoving.
			local store = newStore()
			local server = startServer(store, "server-A")
			local first = server.join(101)
			waitUntil(function()
				return server.PlayerData.get(first) ~= nil
			end)
			server.PlayerData.get(first).cash = 50
			local again = server.join(101) -- the old device is still in the game
			realTask.wait(0.05)
			expect(server.PlayerData.get(again)).toBeNil()
			server.leave(first)
			expect(waitUntil(function()
				return server.PlayerData.get(again) ~= nil and store.inFlight == 0
			end, 5)).toBe(true)
			expect(server.PlayerData.get(again).cash).toBe(50)
			expect(store.records[KEY].lock.jobId).toBe("server-A")
			server.stop()
		end)
	end)

	describe("which store a server saves to", function()
		local TEST_STORE = "PlayerData_playtest3"

		it("a live server saves to PlayerData_v1 even when the build is set to a test store", function()
			local opened, warnings = storesUsed({ storeName = TEST_STORE })
			expect(opened).toEqual({ "PlayerData_v1" })
			expect(mentions(warnings, TEST_STORE)).toBe(true) -- the team can see the mistake
		end)

		it("so does a private server a player owns: it is live", function()
			local opened =
				storesUsed({ storeName = TEST_STORE, privateServerId = "vip-1", privateServerOwnerId = 555 })
			expect(opened).toEqual({ "PlayerData_v1" })
		end)

		it("Studio saves to the test store it is set to", function()
			local opened, warnings = storesUsed({ storeName = TEST_STORE, isStudio = true })
			expect(opened).toEqual({ TEST_STORE })
			expect(#warnings).toBe(0)
		end)

		it("a Team Test server (a private server nobody owns) saves to the test store", function()
			local opened = storesUsed({
				storeName = TEST_STORE,
				privateServerId = "team-test",
				privateServerOwnerId = 0,
			})
			expect(opened).toEqual({ TEST_STORE })
		end)

		it("a build set to PlayerData_v1 saves there on every kind of server, quietly", function()
			local places: { Place } = {
				{},
				{ isStudio = true },
				{ privateServerId = "team-test", privateServerOwnerId = 0 },
				{ privateServerId = "vip-1", privateServerOwnerId = 555 },
			}
			for _, place in places do
				local opened, warnings = storesUsed(place)
				expect(opened).toEqual({ "PlayerData_v1" })
				expect(#warnings).toBe(0)
			end
		end)

		it("the game reserves no servers, which would pass for Team Test", function()
			-- A reserved server (TeleportService:ReserveServer) is a private
			-- server nobody owns, like Team Test, so it would save to a test
			-- store set by mistake. Before reserving any, tell them apart.
			local found = {}
			for _, path in sourceFiles("src") do
				if string.find(fs.readFile(path), "ReserveServer", 1, true) then
					table.insert(found, path)
				end
			end
			expect(found).toEqual({})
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
