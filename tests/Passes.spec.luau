--!strict
-- Runs the REAL server/Systems/Passes.luau against fake Roblox services: on
-- a live server a purchase counts only once Roblox's own ownership check
-- says the player owns the pass (the purchase event alone can be faked);
-- in Studio, whose test purchases that check never sees, the event counts.
-- Waits inside the module run 20x faster.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local TestKit = require("./TestKit")
local PassState = require("../src/shared/Logic/PassState")

local SOURCE_PATH = "src/server/Systems/Passes.luau"
local TIME_SCALE = 0.05
local CASH_PASS = 111 -- a real-looking pass id
local PASSES = {
	{
		key = "DoubleCash",
		id = CASH_PASS,
		name = "2x Cash",
		pitch = "",
		icon = "",
		price = 249,
		cashMultiplier = 2,
	},
	{ key = "StarPaint", id = 0, name = "Star Paint", pitch = "", icon = "", price = 149 }, -- a placeholder
}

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
		return { Disconnect = function() end }
	end
	function signal.Fire(self: Signal, ...: any)
		for _, handler in self.handlers do
			realTask.spawn(handler, ...)
		end
	end
	return signal
end

type Server = {
	Passes: any,
	owns: { [number]: boolean }, -- what Roblox's ownership check answers, by pass id
	asked: () -> number, -- questions to Roblox's ownership check so far
	waiting: () -> number, -- threads of the module that wait now
	join: (userId: number) -> any,
	leave: (player: any) -> (),
	buy: (player: any, passId: number, bought: boolean) -> (),
	stop: () -> (),
}

-- `rememberNo`: seconds Roblox's check keeps a "doesn't own it" answer
-- before asking its servers again (about 10 on Roblox), nil for none.
local function startServer(isStudio: boolean, rememberNo: number?): Server
	local stopped = false
	local owns: { [number]: boolean } = {}
	local started = os.clock()
	local function now(): number -- seconds as the module sees them
		return (os.clock() - started) / TIME_SCALE
	end
	local rememberedNo: { [string]: number } = {}
	local asked, waiting = 0, 0
	local playersList: { any } = {}
	local Players = {
		PlayerAdded = newSignal(),
		PlayerRemoving = newSignal(),
		GetPlayers = function()
			return table.clone(playersList)
		end,
	}
	local purchaseFinished = newSignal()
	local MarketplaceService = {
		PromptGamePassPurchaseFinished = purchaseFinished,
		UserOwnsGamePassAsync = function(_, userId: number, passId: number): boolean
			asked += 1
			local key = `{userId}:{passId}`
			local at = rememberedNo[key]
			if rememberNo and at and now() - at < rememberNo then
				return false -- Roblox's remembered answer, not a fresh one
			end
			local answer = owns[passId] == true
			if rememberNo and not answer then
				rememberedNo[key] = now()
			end
			return answer
		end,
	}

	local configToken, passStateToken = { name = "Config" }, { name = "PassState" }
	local modules: { [any]: any } = {
		[configToken] = { Passes = PASSES, PASS_CHECK_SECONDS = 60 },
		[passStateToken] = PassState,
	}
	local function folder(children: { [string]: any }): any
		return {
			WaitForChild = function(_, name: string): any
				return assert(children[name], `fake instance has no child {name}`)
			end,
		}
	end
	local services = {
		MarketplaceService = MarketplaceService,
		Players = Players,
		ReplicatedStorage = folder({
			Shared = folder({ Config = configToken, Logic = folder({ PassState = passStateToken }) }),
		}),
		RunService = {
			IsStudio = function()
				return isStudio
			end,
		},
	}
	local game = {
		GetService = function(_, name: string): any
			return assert((services :: any)[name], `no fake service {name}`)
		end,
	}
	local fastTask = {
		spawn = realTask.spawn,
		wait = function(seconds: number?): number
			if stopped then
				coroutine.yield()
			end
			waiting += 1
			local waited = realTask.wait((seconds or 0) * TIME_SCALE)
			waiting -= 1
			if stopped then
				coroutine.yield()
			end
			return waited / TIME_SCALE
		end,
	}
	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Passes",
		environment = {
			game = game,
			task = fastTask,
			os = { clock = now },
			require = function(token: any): any
				return assert(modules[token], "unexpected require")
			end,
			warn = function() end,
		},
	})
	local Passes = chunk()
	Passes.init()
	Passes.start()

	return {
		Passes = Passes,
		owns = owns,
		asked = function(): number
			return asked
		end,
		waiting = function(): number
			return waiting
		end,
		join = function(userId: number): any
			local attributes: { [string]: any } = {}
			local player = { UserId = userId, Name = `Player{userId}`, attributes = attributes }
			function player.SetAttribute(_, name: string, value: any)
				attributes[name] = value
			end
			function player.IsA(_, className: string): boolean
				return className == "Player"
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
			Players.PlayerRemoving:Fire(player)
		end,
		-- Roblox's purchase window closes for `player` ("bought" or not).
		buy = function(player: any, passId: number, bought: boolean)
			purchaseFinished:Fire(player, passId, bought)
		end,
		stop = function()
			stopped = true
		end,
	}
end

local function hasCash(server: Server, player: any): boolean
	return server.Passes.has(player, "DoubleCash")
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Pass purchases on a live server", function()
		it("count at once when Roblox confirms them", function()
			local server = startServer(false)
			local player = server.join(101)
			expect(hasCash(server, player)).toBe(false)
			server.owns[CASH_PASS] = true -- the purchase went through
			server.buy(player, CASH_PASS, true)
			expect(hasCash(server, player)).toBe(true)
			expect(player.attributes[PassState.attribute("DoubleCash")]).toBe(true)
			expect(server.Passes.cashMultiplier(player)).toBe(2)
			server.stop()
		end)

		it("give nothing when Roblox doesn't confirm them (a faked purchase event)", function()
			local server = startServer(false)
			local player = server.join(101)
			server.buy(player, CASH_PASS, true)
			realTask.wait(50 * TIME_SCALE) -- past every check after the purchase
			expect(hasCash(server, player)).toBe(false)
			expect(player.attributes[PassState.attribute("DoubleCash")]).toBe(false)
			expect(server.Passes.cashMultiplier(player)).toBe(1)
			server.stop()
		end)

		it("count at a check right after, when Roblox's answer lags the purchase", function()
			local server = startServer(false)
			local player = server.join(101)
			server.buy(player, CASH_PASS, true)
			expect(hasCash(server, player)).toBe(false)
			server.owns[CASH_PASS] = true -- Roblox catches up
			realTask.wait(3 * TIME_SCALE) -- the check 2 s after the purchase
			expect(hasCash(server, player)).toBe(true)
			server.stop()
		end)

		it("count within about 12 s when Roblox still remembers a no from just before", function()
			local server = startServer(false, 10.5)
			local player = server.join(101) -- the join's check: "no", remembered
			server.owns[CASH_PASS] = true -- bought right after joining
			server.buy(player, CASH_PASS, true)
			realTask.wait(3 * TIME_SCALE)
			expect(hasCash(server, player)).toBe(false) -- still the remembered "no"
			realTask.wait(11 * TIME_SCALE) -- 14 s: the check at 12 s asked afresh
			expect(hasCash(server, player)).toBe(true)
			server.stop()
		end)

		-- The client sends the event, so a cheater can send it all day.
		it("ask Roblox a handful of times however many faked events come", function()
			local server = startServer(false)
			local player = server.join(101)
			local asked, waiting = server.asked(), server.waiting()
			for _ = 1, 500 do
				server.buy(player, CASH_PASS, true)
				server.buy(player, CASH_PASS, false)
			end
			expect(server.asked() - asked).toBe(1) -- at once, for the first
			expect(server.waiting() - waiting).toBe(1) -- one run of checks
			realTask.wait(50 * TIME_SCALE)
			expect(server.asked() - asked).toBe(7) -- and the six after it
			expect(server.waiting() - waiting).toBe(0)
			expect(hasCash(server, player)).toBe(false)
			server.stop()
		end)

		it("get all their checks when another window closes just before", function()
			local server = startServer(false)
			local player = server.join(101)
			server.buy(player, CASH_PASS, false) -- closed without buying...
			realTask.wait(40 * TIME_SCALE)
			server.buy(player, CASH_PASS, true) -- ...and bought 40 s later
			realTask.wait(9 * TIME_SCALE) -- past the 45 s check of the first
			server.owns[CASH_PASS] = true -- Roblox takes 9 s this time
			realTask.wait(5 * TIME_SCALE) -- the check 12 s after the second
			expect(hasCash(server, player)).toBe(true)
			server.stop()
		end)

		it("leave nothing running for a player who left", function()
			local server = startServer(false)
			local player = server.join(101)
			local waiting = server.waiting()
			server.buy(player, CASH_PASS, true)
			expect(server.waiting() - waiting).toBe(1)
			server.leave(player)
			local asked = server.asked()
			realTask.wait(4 * TIME_SCALE)
			expect(server.waiting() - waiting).toBe(0)
			expect(server.asked() - asked).toBe(0)
			server.stop()
		end)
	end)

	describe("Pass purchases in Studio", function()
		it("count at once: Roblox's check never sees Studio's test purchases", function()
			local server = startServer(true)
			local player = server.join(101)
			server.buy(player, CASH_PASS, true)
			expect(hasCash(server, player)).toBe(true)
			server.stop()
		end)
	end)

	-- Roblox says the team's accounts own every pass, so a whole playtest ran
	-- at double cash (D-100).
	describe("Passes at the start in Studio", function()
		it("are off even for an account that owns them", function()
			local server = startServer(true)
			server.owns[CASH_PASS] = true
			local player = server.join(101)
			realTask.wait(3 * TIME_SCALE)
			expect(hasCash(server, player)).toBe(false)
			expect(player.attributes[PassState.attribute("DoubleCash")]).toBe(false)
			expect(server.Passes.cashMultiplier(player)).toBe(1)
			expect(server.Passes.cashKnown(player)).toBe(true) -- offline earnings don't wait for more
			server.stop()
		end)

		it("follow Roblox again after /pass X, and go on with /pass X on", function()
			local server = startServer(true)
			server.owns[CASH_PASS] = true
			local player = server.join(101)
			expect(server.Passes.setForTesting(player, "doublecash", nil)).toBe("DoubleCash")
			expect(hasCash(server, player)).toBe(true) -- Roblox's answer
			server.Passes.setForTesting(player, "DoubleCash", false)
			expect(hasCash(server, player)).toBe(false)
			server.Passes.setForTesting(player, "DoubleCash", true)
			expect(hasCash(server, player)).toBe(true)
			server.stop()
		end)

		it("start as Roblox says on a live server", function()
			local server = startServer(false)
			server.owns[CASH_PASS] = true
			local player = server.join(101)
			expect(hasCash(server, player)).toBe(true)
			expect(server.Passes.cashMultiplier(player)).toBe(2)
			server.stop()
		end)
	end)

	describe("Any server", function()
		it("gives nothing for a purchase window closed without buying", function()
			for _, isStudio in { false, true } do
				local server = startServer(isStudio)
				local player = server.join(101)
				server.buy(player, CASH_PASS, false)
				expect(hasCash(server, player)).toBe(false)
				server.stop()
			end
		end)

		it("never grants a placeholder pass (id 0) from a purchase event", function()
			for _, isStudio in { false, true } do
				local server = startServer(isStudio)
				local player = server.join(101)
				server.buy(player, 0, true)
				expect(server.Passes.has(player, "StarPaint")).toBe(false)
				server.stop()
			end
		end)
	end)
end
