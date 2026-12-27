--!strict
-- Runs the REAL server/Systems/OfflineEarnings.luau against fake systems
-- and a clock the test moves (D-023, D-078): a join is paid once, from the
-- save's lastOnline, only once the cinema is drawn and Roblox's 2x Cash
-- answer is in; a player who leaves before that keeps their lastOnline for
-- next time; once paid, lastOnline follows the clock. Waits inside the
-- module run 50 times faster.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local TestKit = require("./TestKit")
local Crowd = require("../src/shared/Logic/Crowd")
local Economy = require("../src/shared/Logic/Economy")
local OfflineRules = require("../src/shared/Logic/OfflineEarnings")
local SnackOrders = require("../src/shared/Logic/SnackOrders")
local StaffWork = require("../src/shared/Logic/StaffWork")

local SOURCE_PATH = "src/server/Systems/OfflineEarnings.luau"
local TIME_SCALE = 0.02 -- a second in the module is 20 ms here
local START_TIME = 1_800_000_000
local HOUR = 60 * 60

-- Only what the module reads. The menu sells popcorn alone, which every
-- hungry guest (75%) wants: $3 an order.
local CONFIG = {
	SnackMenu = {
		hungryShare = 0.75,
		settleShare = 0.5,
		drinkAddOn = 0.5,
		items = {
			{
				id = "Popcorn",
				name = "Popcorn",
				plural = "popcorn",
				upgrade = "PopcornMachine",
				craving = 100,
				basePrice = 3,
				pricePerLevel = 1,
				starter = true,
			},
		},
	},
	Upgrades = {
		Cashier = { rates = { 10, 15, 20 } },
		SnackWorker = { rates = { 5, 9, 13 } },
		Cleaner = { rates = { 10, 16, 22 } },
	},
	SHOW_CYCLE_SECONDS = 75,
	TICKET_BASE_PRICE = 5,
	TICKET_PRICE_PER_LEVEL = 2,
	Crowd = { from = 0.5, fullAt = 100 }, -- a new cinema: half its guests, all of them after 100 tickets
	OfflineEarnings = { share = 0.2, maxSeconds = 4 * HOUR, minSeconds = 5 * 60 },
}

type Join = {
	lastOnline: number?,
	ticketsSold: number?,
	levels: { [string]: number }?,
	drawn: boolean?, -- the cinema is up at once (default true)
	known: boolean?, -- Roblox's pass answer is in at once (default true)
	multiplier: number?, -- 2x Cash (default 1)
	stars: number?, -- the cinema stars' sales multiplier (D-082; default 1)
}

type Fired = { remote: string, player: any, args: { any } }

type Server = {
	OfflineEarnings: any,
	join: (options: Join) -> (any, any),
	leave: (player: any) -> (),
	now: () -> number,
	advance: (seconds: number) -> (),
	paid: { { player: any, amount: number, reason: string } },
	fired: (remote: string) -> { Fired },
	screens: { [any]: { any } },
	known: { [any]: boolean },
	stop: () -> (),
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

-- Lets `seconds` of the module's time go by.
local function elapse(seconds: number)
	realTask.wait(seconds * TIME_SCALE)
end

local function startServer(): Server
	local stopped = false
	local timeNow = START_TIME
	local started = os.clock()
	local nextUserId = 100

	local profiles: { [any]: any } = {}
	local levels: { [any]: { [string]: number } } = {}
	local screens: { [any]: { any } } = {}
	local known: { [any]: boolean } = {}
	local multipliers: { [any]: number } = {}
	local starMultipliers: { [any]: number } = {}
	local paid: { { player: any, amount: number, reason: string } } = {}
	local firedList: { Fired } = {}
	local loadedCallbacks: { (any, any) -> () } = {}
	local releasingCallbacks: { (any) -> () } = {}
	local playerRemoving = newSignal()

	local modules: { [any]: any } = {}
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end

	local systems = folder({
		PlayerData = token("PlayerData", {
			onLoaded = function(callback: (any, any) -> ())
				table.insert(loadedCallbacks, callback)
			end,
			onReleasing = function(callback: (any) -> ())
				table.insert(releasingCallbacks, callback)
			end,
			get = function(player: any): any
				return profiles[player]
			end,
		}),
		Cash = token("Cash", {
			add = function(player: any, amount: number, reason: string): boolean
				table.insert(paid, { player = player, amount = amount, reason = reason })
				return true
			end,
		}),
		Upgrades = token("Upgrades", {
			level = function(player: any, id: string): number
				return (levels[player] or {})[id] or 0
			end,
		}),
		Passes = token("Passes", {
			cashMultiplier = function(player: any): number
				return multipliers[player] or 1
			end,
			cashKnown = function(player: any): boolean
				return known[player] == true
			end,
		}),
		Appeal = token("Appeal", {
			score = function(player: any): any
				return if screens[player] and #screens[player] > 0 then { stars = 0 } else nil -- counted as it is drawn
			end,
			multiplier = function(player: any): number
				return starMultipliers[player] or 1
			end,
		}),
		Build = token("Build", {
			screens = function(player: any): { any }
				return screens[player] or {}
			end,
			guestSeats = function(player: any): number
				return if screens[player] and #screens[player] > 0 then 12 else 0
			end,
		}),
		Remotes = token("Remotes", {
			get = function(name: string): any
				return {
					FireClient = function(_, player: any, ...: any)
						table.insert(firedList, { remote = name, player = player, args = { ... } })
					end,
				}
			end,
		}),
	})
	local replicatedStorage = folder({
		Shared = folder({
			Config = token("Config", CONFIG),
			Logic = folder({
				Crowd = token("Crowd", Crowd),
				Economy = token("Economy", Economy),
				OfflineEarnings = token("OfflineRules", OfflineRules),
				SnackOrders = token("SnackOrders", SnackOrders),
				StaffWork = token("StaffWork", StaffWork),
			}),
		}),
	})
	local services: { [string]: any } = {
		Players = { PlayerRemoving = playerRemoving },
		ReplicatedStorage = replicatedStorage,
	}
	local fastTask = {
		spawn = realTask.spawn,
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
		debugName = "OfflineEarnings",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = { Parent = systems },
			task = fastTask,
			os = {
				time = function(): number
					return timeNow
				end,
				clock = function(): number
					return (os.clock() - started) / TIME_SCALE
				end,
			},
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
			print = function() end,
		},
	})
	local OfflineEarnings = chunk()
	OfflineEarnings.init()
	OfflineEarnings.start()

	return {
		OfflineEarnings = OfflineEarnings,
		join = function(options: Join): (any, any)
			nextUserId += 1
			local player = { UserId = nextUserId, Name = `Player{nextUserId}` }
			local profile = {
				lastOnline = options.lastOnline,
				stats = { ticketsSold = options.ticketsSold or 100, snacksSold = 0 },
			}
			levels[player] = options.levels or { Cashier = 1, Cleaner = 1 }
			screens[player] = if options.drawn == false then {} else { 1 }
			known[player] = options.known ~= false
			multipliers[player] = options.multiplier or 1
			starMultipliers[player] = options.stars or 1
			profiles[player] = profile
			for _, callback in loadedCallbacks do
				realTask.spawn(callback, player, profile) -- as PlayerData does
			end
			return player, profile
		end,
		-- As PlayerData's release: the releasing callbacks, PlayerRemoving,
		-- then the save is gone.
		leave = function(player: any)
			for _, callback in releasingCallbacks do
				realTask.spawn(callback, player)
			end
			playerRemoving:Fire(player)
			profiles[player] = nil
		end,
		now = function(): number
			return timeNow
		end,
		advance = function(seconds: number)
			timeNow += seconds
		end,
		paid = paid,
		fired = function(remote: string): { Fired }
			local list: { Fired } = {}
			for _, entry in firedList do
				if entry.remote == remote then
					table.insert(list, entry)
				end
			end
			return list
		end,
		screens = screens,
		known = known,
		stop = function()
			stopped = true
		end,
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("A player coming back", function()
		it("is paid once the cinema is drawn, from the save's lastOnline, and the card says so", function()
			local server = startServer()
			local since = server.now() - HOUR
			local player, profile = server.join({ lastOnline = since, drawn = false })
			server.advance(10)
			elapse(5)
			expect(#server.paid).toBe(0) -- the cinema isn't up yet
			expect(profile.lastOnline).toBe(since) -- and lastOnline stays as saved
			server.screens[player] = { 1 }
			elapse(2)
			expect(#server.paid).toBe(1)
			-- 9.6 tickets a minute at $5 = $48 a minute; 20% of it for the
			-- hour away. The 10 s spent loading count as played, not away.
			expect(server.paid[1].amount).toBe(576)
			expect(server.paid[1].reason).toBe("offline")
			local cards = server.fired("WelcomeBack")
			expect(#cards).toBe(1)
			expect(cards[1].player).toBe(player)
			expect(cards[1].args[1]).toEqual({
				amount = 576,
				away = HOUR,
				counted = HOUR,
				capped = false,
				boost = 1,
				share = 0.2,
				maxSeconds = 4 * HOUR,
			})
			expect(profile.lastOnline).toBe(server.now())
			elapse(3)
			expect(#server.paid).toBe(1) -- once
			server.stop()
		end)

		it("pays the staff's work at this cinema's prices: a Snack Worker and a dearer ticket", function()
			local server = startServer()
			server.join({
				lastOnline = server.now() - HOUR,
				levels = { Cashier = 1, Cleaner = 1, SnackWorker = 1, TicketBooth = 2 },
			})
			elapse(2)
			-- 9.6 tickets at $9, and the 5 popcorn orders a minute the
			-- worker serves at $3: $101.40 a minute, 20% of it for 60 minutes.
			expect(server.paid[1].amount).toBe(1216)
			server.stop()
		end)

		it("waits for Roblox's 2x Cash answer, and the pass doubles the money", function()
			local server = startServer()
			local player = server.join({ lastOnline = server.now() - HOUR, known = false, multiplier = 2 })
			elapse(5)
			expect(#server.paid).toBe(0)
			server.known[player] = true
			elapse(2)
			expect(server.paid[1].amount).toBe(1152)
			expect(server.fired("WelcomeBack")[1].args[1].boost).toBe(2)
			server.stop()
		end)

		it("earns the cinema's stars bonus, as every sale does (D-082), and 2x Cash on top", function()
			local server = startServer()
			server.join({ lastOnline = server.now() - HOUR, stars = 1.15 })
			elapse(2)
			-- $48 a minute x 1.15 (three stars) x 20% x 60 minutes = $662.40.
			expect(server.paid[1].amount).toBe(662)
			expect(server.fired("WelcomeBack")[1].args[1].amount).toBe(662)
			local doubled = startServer()
			doubled.join({ lastOnline = doubled.now() - HOUR, stars = 1.15, multiplier = 2 })
			elapse(2)
			expect(doubled.paid[1].amount).toBe(1324)
			server.stop()
			doubled.stop()
		end)

		it("pays with what is known when Roblox can't answer in time", function()
			local server = startServer()
			server.join({ lastOnline = server.now() - HOUR, known = false })
			elapse(10)
			expect(#server.paid).toBe(0)
			elapse(25) -- past PASS_WAIT_SECONDS (25)
			expect(#server.paid).toBe(1)
			expect(server.paid[1].amount).toBe(576)
			server.stop()
		end)

		it("is paid for 4 hours at most, and the card says it was capped", function()
			local server = startServer()
			server.join({ lastOnline = server.now() - 10 * HOUR })
			elapse(2)
			expect(server.paid[1].amount).toBe(2304)
			local card = server.fired("WelcomeBack")[1].args[1]
			expect(card.capped).toBe(true)
			expect(card.counted).toBe(4 * HOUR)
			expect(card.away).toBe(10 * HOUR)
			server.stop()
		end)
	end)

	describe("Nothing is paid", function()
		it(
			"to a player who leaves before the cinema is drawn: their next join pays from the same moment",
			function()
				local server = startServer()
				local since = server.now() - 2 * HOUR
				local player, profile = server.join({ lastOnline = since, drawn = false })
				elapse(3)
				server.advance(20)
				server.leave(player)
				elapse(3)
				expect(#server.paid).toBe(0)
				expect(profile.lastOnline).toBe(since) -- what the final save keeps
				server.stop()
			end
		)

		it("on a new save (no lastOnline), which then follows the clock", function()
			local server = startServer()
			local _, profile = server.join({ lastOnline = nil })
			elapse(2)
			expect(#server.paid).toBe(0)
			expect(#server.fired("WelcomeBack")).toBe(0)
			expect(profile.lastOnline).toBe(server.now())
			server.advance(90)
			elapse(3)
			expect(profile.lastOnline).toBe(server.now())
			server.stop()
		end)

		it("for a rejoin within 5 minutes", function()
			local server = startServer()
			local _, profile = server.join({ lastOnline = server.now() - 200 })
			elapse(2)
			expect(#server.paid).toBe(0)
			expect(profile.lastOnline).toBe(server.now())
			server.stop()
		end)

		it("pays a young cinema for the guests it has, not for a full house (D-100)", function()
			local server = startServer()
			-- The test's crowd: half of it at the first ticket, all of it at 100.
			server.join({ lastOnline = server.now() - HOUR, ticketsSold = 50 })
			elapse(2)
			expect(#server.paid).toBe(1)
			-- 9.6 guests a minute x 3/4 at $5 = $36 a minute; 20% of it, an hour.
			expect(server.paid[1].amount).toBe(432)
			server.stop()
		end)

		it("to staff who sell nothing: a toast names who to hire, once a ticket was sold", function()
			local server = startServer()
			server.join({ lastOnline = server.now() - HOUR, levels = { Cleaner = 1 }, ticketsSold = 10 })
			server.join({ lastOnline = server.now() - HOUR, levels = {}, ticketsSold = 0 }) -- the guide comes first
			elapse(2)
			expect(#server.paid).toBe(0)
			local toasts = server.fired("Announce")
			expect(#toasts).toBe(1)
			expect(toasts[1].args[1]).toBe(OfflineRules.hireHint(false, true))
			expect(toasts[1].args[2]).toBe("info")
			server.stop()
		end)
	end)

	describe("lastOnline", function()
		it("is set as a paid player leaves, for the final save", function()
			local server = startServer()
			local player, profile = server.join({ lastOnline = server.now() - HOUR })
			elapse(2)
			server.advance(500)
			server.leave(player)
			expect(profile.lastOnline).toBe(server.now())
			server.stop()
		end)
	end)

	describe("The /away test command", function()
		it("pays now as if the player had been away that long, card and all", function()
			local server = startServer()
			local player = server.join({ lastOnline = nil })
			elapse(2)
			local payout = server.OfflineEarnings.payForTesting(player, 90)
			expect(payout.amount).toBe(864) -- $48 x 20% x 90 minutes
			expect(server.paid[1].amount).toBe(864)
			expect(#server.fired("WelcomeBack")).toBe(1)
			server.stop()
		end)

		it("with rejoin, leaves the save saying they left then, for a real join to pay", function()
			local server = startServer()
			local player, profile = server.join({ lastOnline = nil })
			elapse(2)
			expect(server.OfflineEarnings.leaveForTesting(player, 120)).toBe(true)
			local left = server.now() - 2 * HOUR
			expect(profile.lastOnline).toBe(left)
			server.advance(30)
			elapse(3)
			server.leave(player)
			expect(profile.lastOnline).toBe(left) -- no longer follows the clock
			expect(#server.paid).toBe(0)
			server.stop()

			local later = startServer()
			later.advance(30)
			later.join({ lastOnline = left })
			elapse(2)
			expect(later.fired("WelcomeBack")[1].args[1].away).toBe(2 * HOUR + 30)
			later.stop()
		end)
	end)
end
