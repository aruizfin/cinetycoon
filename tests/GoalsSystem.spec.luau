--!strict
-- Runs the REAL server/Systems/Goals.luau against fake systems, one tick at
-- a time (D-093): a save that opened the 3rd screen goes on to the
-- late ones, an award is won with its goal and pays no cash, every goal is
-- paid once, and the awards themselves never count toward a goal. Goals
-- come one at a time, seconds apart (D-100).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local Economy = require("../src/shared/Logic/Economy")
local GoalChain = require("../src/shared/Logic/GoalChain")
local LandGrid = require("../src/shared/Logic/LandGrid")
local Photos = require("../src/shared/Logic/Photos")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")

local Config: any = GameConfig
local SOURCE_PATH = "src/server/Systems/Goals.luau"

-- What stands in a cinema: item ids on the ground floor and upstairs.
type Cinema = {
	seats: number,
	screens: number, -- 0: not drawn yet
	stars: number?, -- nil: not counted yet
	crowd: number?,
}

type Paid = { amount: number, reason: string }

type Server = {
	Goals: any,
	join: (profile: any, cinema: Cinema) -> any,
	leave: (player: any) -> (),
	-- Ticks `times` times (1), each as long after the last as two goals are
	-- apart, so that every tick may do a goal; or `seconds` apart.
	tick: (times: number?, seconds: number?) -> (),
	paid: { Paid },
	done: { any }, -- the GoalDone remotes sent
	films: { string }, -- the films given
}

local function folder(children: { [string]: any }): any
	return {
		WaitForChild = function(_, name: string): any
			return assert(children[name], `fake instance has no child {name}`)
		end,
	}
end

local function startServer(): Server
	local profiles: { [any]: any } = {}
	local cinemas: { [any]: Cinema } = {}
	local paid: { Paid } = {}
	local done: { any } = {}
	local films: { string } = {}
	local loaded: { (any, any) -> () } = {}
	local removing: { (any) -> () } = {}

	local modules: { [any]: any } = {}
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end
	local function list(count: number): { number }
		return table.create(count, 0)
	end

	local systems = folder({
		PlayerData = token("PlayerData", {
			get = function(player: any): any
				return profiles[player]
			end,
			onLoaded = function(callback: (any, any) -> ())
				table.insert(loaded, callback)
			end,
		}),
		Cash = token("Cash", {
			add = function(_, amount: number, reason: string)
				table.insert(paid, { amount = amount, reason = reason })
			end,
		}),
		Remotes = token("Remotes", {
			get = function(name: string): any
				assert(name == "GoalDone", `unexpected remote {name}`)
				return {
					FireClient = function(_, _player: any, payload: any)
						table.insert(done, payload)
					end,
				}
			end,
		}),
		Build = token("Build", {
			screens = function(player: any): { number }
				return list(cinemas[player].screens)
			end,
			seatPlaces = function(player: any): { number }
				return list(cinemas[player].seats)
			end,
		}),
		Appeal = token("Appeal", {
			score = function(player: any): any
				local stars = cinemas[player].stars
				return if stars == nil then nil else { stars = stars }
			end,
			stars = function(player: any): number
				return cinemas[player].stars or 0
			end,
		}),
		Films = token("Films", {
			owns = function(_, title: string): boolean
				return table.find(films, title) ~= nil
			end,
			unlock = function(_, title: string)
				table.insert(films, title)
			end,
		}),
		Shows = token("Shows", {
			bestCrowd = function(player: any): number
				return cinemas[player].crowd or 0
			end,
		}),
	})
	local services: { [string]: any } = {
		Players = {
			PlayerRemoving = {
				Connect = function(_, callback: (any) -> ())
					table.insert(removing, callback)
				end,
			},
		},
		ReplicatedStorage = folder({
			Shared = folder({
				BuildCatalog = token("BuildCatalog", BuildCatalog),
				Config = token("Config", Config),
				Logic = folder({
					Economy = token("Economy", Economy),
					GoalChain = token("GoalChain", GoalChain),
					LandGrid = token("LandGrid", LandGrid),
					Photos = token("Photos", Photos),
					ProfileSchema = token("ProfileSchema", ProfileSchema),
				}),
			}),
		}),
	}
	-- The system's loop stands still in task.wait until the test ticks it,
	-- and its clock moves only then.
	local loop: thread? = nil
	local clock = 1000
	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Goals",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = { Parent = systems },
			os = {
				clock = function(): number
					return clock
				end,
			},
			task = {
				spawn = function(work: () -> ())
					local thread = coroutine.create(work)
					loop = thread
					assert(coroutine.resume(thread))
				end,
				wait = function()
					coroutine.yield()
				end,
			},
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
			warn = function(message: string)
				error(message)
			end,
		},
	})
	local Goals = chunk()
	Goals.init()
	Goals.start()

	return {
		Goals = Goals,
		join = function(profile: any, cinema: Cinema): any
			local attributes: { [string]: any } = {}
			local player = {
				SetAttribute = function(_, name: string, value: any)
					attributes[name] = value
				end,
				GetAttribute = function(_, name: string): any
					return attributes[name]
				end,
			}
			profiles[player] = profile
			cinemas[player] = cinema
			for _, callback in loaded do
				callback(player, profile)
			end
			return player
		end,
		leave = function(player: any)
			for _, callback in removing do
				callback(player)
			end
			profiles[player] = nil
		end,
		tick = function(times: number?, seconds: number?)
			for _ = 1, times or 1 do
				clock += seconds or Config.GOAL_GAP_SECONDS
				local thread = loop
				assert(thread, "the system never started its loop")
				local ok, problem = coroutine.resume(thread)
				assert(ok, problem)
			end
		end,
		paid = paid,
		done = done,
		films = films,
	}
end

-- A save that has done the chain's first `goals` goals.
local function saveAt(goals: number): any
	local profile = ProfileSchema.new() :: any
	profile.goals = GoalChain.firstIds(goals)
	profile.cinemaName = "Popcorn Palace"
	return profile
end

local function place(profile: any, itemId: string, count: number, level: number?, gift: boolean?)
	for _ = 1, count do
		table.insert(profile.layout, {
			placedId = #profile.layout + 1,
			itemId = itemId,
			x = 0,
			z = 0,
			rotation = 0,
			level = level,
			gift = gift,
		})
	end
end

-- A goal's place in the list, for saves that stand just before it.
local function numberOf(id: string): number
	return GoalChain.number(id) :: number
end

local SCREEN3 = numberOf("screen3") -- where the list ended before D-093

local function owned(tiles: number): { string }
	return table.create(tiles - #Config.Land.startTiles, "tile")
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("One goal at a time (D-100)", function()
		-- A save whose next three goals are met already: Popcorn Lv 3, Booth
		-- Lv 3, a Cashier.
		local function threeMet(): any
			local profile = saveAt(numberOf("popcorn3") - 1)
			profile.upgrades = { TicketBooth = 3, PopcornMachine = 3, Cleaner = 1, Cashier = 1 }
			return profile
		end
		local function ids(server: Server): { string }
			local list: { string } = {}
			for _, payload in server.done do
				table.insert(list, payload.id)
			end
			return list
		end

		it("waits for one goal's cheer to end before it does the next", function()
			local server = startServer()
			local gap = Config.GOAL_GAP_SECONDS
			expect(gap >= 5).toBe(true) -- long enough to read one
			local player = server.join(threeMet(), { seats = 16, screens = 1, stars = 0 })
			server.tick(2, 0.5) -- drawn, then the first one
			expect(ids(server)).toEqual({ "popcorn3" })
			-- The next goal shows meanwhile, met or not.
			expect(player:GetAttribute("GoalId")).toBe("booth3")
			expect(player:GetAttribute("GoalProgress")).toBe(3)
			server.tick(gap * 2 - 1, 0.5)
			expect(ids(server)).toEqual({ "popcorn3" })
			server.tick(1, 0.5)
			expect(ids(server)).toEqual({ "popcorn3", "booth3" })
			server.tick(gap * 2, 0.5)
			expect(ids(server)).toEqual({ "popcorn3", "booth3", "cashier" })
			expect(#server.paid).toBe(3)
		end)

		it("does a goal at once when the last one was a while ago", function()
			local server = startServer()
			local profile = saveAt(numberOf("seats16") - 1)
			local cinema: Cinema = { seats = 12, screens = 1, stars = 0 }
			server.join(profile, cinema)
			server.tick(60, 0.5)
			expect(#server.done).toBe(0)
			cinema.seats = 16
			server.tick(1, 0.5)
			expect(ids(server)).toEqual({ "seats16" })
		end)

		it("/goals N shows and does its goal without waiting", function()
			local server = startServer()
			local player = server.join(threeMet(), { seats = 16, screens = 1, stars = 0 })
			server.tick(2, 0.5)
			server.Goals.setForTesting(player, numberOf("cashier"))
			server.tick(1, 0.5)
			expect(ids(server)).toEqual({ "popcorn3", "cashier" })
		end)
	end)

	describe("The late goals on the server (D-093)", function()
		it("go on where the old list ended, with the count so far", function()
			local server = startServer()
			local profile = saveAt(SCREEN3)
			local player = server.join(profile, { seats = 54, screens = 3, stars = 2 })
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("seats72")
			expect(player:GetAttribute("GoalNumber")).toBe(SCREEN3 + 1)
			expect(player:GetAttribute("GoalProgress")).toBe(54)
			expect(player:GetAttribute("GoalTarget")).toBe(72)
			expect(player:GetAttribute("GoalCost")).toBe(0)
			expect(player:GetAttribute("AwardsWon")).toBe("")
			server.tick(5)
			expect(#server.paid).toBe(0) -- nothing met, nothing paid
			expect(#server.done).toBe(0)
		end)

		it("wait for the cinema to be drawn and its stars counted", function()
			local server = startServer()
			local cinema: Cinema = { seats = 0, screens = 0, stars = nil }
			local profile = saveAt(SCREEN3)
			local player = server.join(profile, cinema)
			server.tick(3)
			expect(player:GetAttribute("GoalId")).toBeNil()
			cinema.screens, cinema.seats = 3, 72
			server.tick(3)
			expect(player:GetAttribute("GoalId")).toBeNil() -- stars: not yet
			cinema.stars = 1
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("seats72")
			server.tick()
			expect(server.paid).toEqual({ { amount = 500, reason = "goal:seats72" } })
			expect(player:GetAttribute("GoalId")).toBe("cleaner6")
		end)

		it("win an award with its goal: the statue, no cash", function()
			local server = startServer()
			local cinema: Cinema = { seats = 72, screens = 3, stars = 3 }
			local profile = saveAt(numberOf("screen4") - 1)
			profile.upgrades = { TicketBooth = 10 }
			profile.land = owned(14)
			local player = server.join(profile, cinema)
			server.tick(3)
			expect(player:GetAttribute("GoalId")).toBe("screen4")
			expect(player:GetAttribute("GoalCost")).toBe(BuildCatalog.byId.screen.prices[4])
			expect(player:GetAttribute("AwardsWon")).toBe("award_broom,award_nacho")
			expect(GoalChain.hasAward(profile.goals, "award_pellicano")).toBe(false)
			cinema.screens = 4
			server.tick()
			expect(player:GetAttribute("AwardsWon")).toBe("award_broom,award_nacho,award_pellicano")
			expect(player:GetAttribute("AwardsToPlace")).toBe("award_broom,award_nacho,award_pellicano")
			expect(GoalChain.hasAward(profile.goals, "award_pellicano")).toBe(true)
			expect(server.done).toEqual({ { id = "screen4", reward = 0 } })
			expect(#server.paid).toBe(0)
			expect(player:GetAttribute("GoalId")).toBe("seats96")
			-- Placed, it leaves the list of those to place (the ! on BUILD).
			table.insert(profile.layout, {
				placedId = #profile.layout + 1,
				itemId = "award_pellicano",
				x = 30,
				z = 10,
				rotation = 0,
			})
			server.tick()
			expect(player:GetAttribute("AwardsToPlace")).toBe("award_broom,award_nacho")
			expect(player:GetAttribute("AwardsWon")).toBe("award_broom,award_nacho,award_pellicano")
		end)

		it("list the Star Wall among the awards once there is a photo (D-103)", function()
			local server = startServer()
			local profile = saveAt(39)
			profile.photos = { GluGluTricheco = { stars = 0, visits = 2 } } -- it came, nobody took one
			local player = server.join(profile, { seats = 72, screens = 3, stars = 3 })
			server.tick(2)
			expect(player:GetAttribute("AwardsWon")).toBe("award_broom,award_nacho")
			profile.photos.GluGluTricheco.stars = 1
			server.tick()
			expect(player:GetAttribute("AwardsWon")).toBe("star_wall,award_broom,award_nacho")
			expect(player:GetAttribute("AwardsToPlace")).toBe("star_wall,award_broom,award_nacho")
			place(profile, "star_wall", 1)
			server.tick()
			expect(player:GetAttribute("AwardsToPlace")).toBe("award_broom,award_nacho")
			expect(player:GetAttribute("AwardsWon")).toBe("star_wall,award_broom,award_nacho")
			expect(#server.paid).toBe(0)
		end)

		it("count only what the player bought: no gift, no award", function()
			local server = startServer()
			local profile = saveAt(numberOf("upstairs") - 1) -- next: 10 things on Floor 2
			place(profile, "plant", 4, 1)
			place(profile, "seat", 2, 2)
			place(profile, "lamp", 3, 1, true) -- gifts, wherever they stand
			place(profile, "plant", 6) -- the ground floor
			place(profile, "plant", 2, -1) -- the basement is not upstairs
			local player = server.join(profile, { seats = 96, screens = 4, stars = 5 })
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("upstairs")
			expect(player:GetAttribute("GoalProgress")).toBe(6)
			-- An award upstairs is a thing upstairs...
			place(profile, "award_broom", 1, 1)
			server.tick()
			expect(player:GetAttribute("GoalProgress")).toBe(7)
			-- ...but not one of the decorations "Buy 3 decorations" asks for.
			server.Goals.setForTesting(player, numberOf("decor5"))
			expect(player:GetAttribute("GoalId")).toBe("decor5")
			local second = startServer()
			local bare = saveAt(numberOf("decor5") - 1)
			place(bare, "award_broom", 1)
			place(bare, "plant", 1)
			local other = second.join(bare, { seats = 16, screens = 1, stars = 0 })
			second.tick()
			expect(other:GetAttribute("GoalId")).toBe("decor5")
			expect(other:GetAttribute("GoalProgress")).toBe(1)
		end)

		it("price a staff goal by the one furthest behind", function()
			local server = startServer()
			local profile = saveAt(numberOf("staff5") - 1) -- next: all 3 staff to Lv 5
			profile.upgrades = { Cashier = 5, SnackWorker = 2, Cleaner = 6 }
			local player = server.join(profile, { seats = 72, screens = 3, stars = 3 })
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("staff5")
			expect(player:GetAttribute("GoalProgress")).toBe(12) -- 5 + 2 + 5
			expect(player:GetAttribute("GoalTarget")).toBe(15)
			expect(player:GetAttribute("GoalCost")).toBe(Economy.upgradeCost(2, Config.Upgrades.SnackWorker))
			profile.upgrades.SnackWorker = 5
			server.tick()
			expect(server.paid).toEqual({ { amount = 1000, reason = "goal:staff5" } })
		end)

		it("pay an old save that has it all once, one goal at a time", function()
			local server = startServer()
			local profile = saveAt(SCREEN3)
			for id, def in Config.Upgrades do
				profile.upgrades[id] = def.maxLevel
			end
			profile.land = owned(16)
			profile.stats.ticketsSold = 12_000
			place(profile, "plant", 10, 1)
			local player = server.join(profile, { seats = 96, screens = 4, stars = 5 })
			server.tick() -- drawn: the first goal shows
			expect(#server.done).toBe(0)
			server.tick()
			expect(#server.done).toBe(1)
			server.tick(30)
			-- Everything after the 3rd screen but the last two ticket goals.
			local late = numberOf("tickets25000") - SCREEN3 - 1
			expect(#server.done).toBe(late)
			expect(player:GetAttribute("GoalId")).toBe("tickets25000")
			expect(player:GetAttribute("GoalProgress")).toBe(12_000)
			local total = 0
			for _, entry in server.paid do
				expect(entry.amount > 0).toBe(true) -- an award is never a $0 payment
				total += entry.amount
			end
			expect(total).toBe(GoalChain.totalReward() - 14725) -- the goals up to the 3rd screen pay that
			expect(#GoalChain.awards(profile.goals)).toBe(7)
			-- Back another day: nothing is paid again.
			server.leave(player)
			local again = server.join(profile, { seats = 96, screens = 4, stars = 5 })
			server.tick(10)
			expect(#server.done).toBe(late)
			expect(again:GetAttribute("GoalId")).toBe("tickets25000")
			expect(#string.split(again:GetAttribute("AwardsWon"), ",")).toBe(7)
		end)

		it("ask a save past the 4th screen for the staff goals, and pay each once (D-097)", function()
			local server = startServer()
			-- Stood at "Put 10 things on Floor 2" on save v20, where the Cleaner's
			-- Lv 8 came after the 4th screen and the other three didn't exist.
			local profile = saveAt(numberOf("upstairs") - 1)
			for _, id in { "cashier8", "cashier9", "cleaner9" } do
				table.remove(profile.goals, table.find(profile.goals, id) :: number)
			end
			profile.upgrades = { Cashier = 8, SnackWorker = 5, Cleaner = 8, TicketBooth = 10 }
			local won = GoalChain.awards(profile.goals)
			local cinema: Cinema = { seats = 96, screens = 4, stars = 5 }
			local player = server.join(profile, cinema)
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("cashier8")
			expect(player:GetAttribute("GoalNumber")).toBe(40)
			-- Trained already: paid when its turn comes, like any goal.
			server.tick(4)
			expect(server.paid).toEqual({ { amount = 1500, reason = "goal:cashier8" } })
			expect(player:GetAttribute("GoalId")).toBe("cashier9")
			expect(player:GetAttribute("GoalProgress")).toBe(8)
			expect(player:GetAttribute("GoalCost")).toBe(Economy.upgradeCost(8, Config.Upgrades.Cashier))
			profile.upgrades.Cashier = 9
			server.tick(3)
			expect(player:GetAttribute("GoalId")).toBe("cleaner9")
			profile.upgrades.Cleaner = 9
			server.tick(3)
			-- Back where it stood, everything else as it was.
			expect(player:GetAttribute("GoalId")).toBe("upstairs")
			expect(server.paid).toEqual({
				{ amount = 1500, reason = "goal:cashier8" },
				{ amount = 2000, reason = "goal:cashier9" },
				{ amount = 2000, reason = "goal:cleaner9" },
			})
			expect(GoalChain.awards(profile.goals)).toEqual(won)
			server.leave(player)
			local again = server.join(profile, cinema)
			server.tick(5)
			expect(#server.paid).toBe(3)
			expect(again:GetAttribute("GoalId")).toBe("upstairs")
		end)

		it("ask for the staff before the 4th screen, and only then for the screen (D-097)", function()
			local server = startServer()
			local profile = saveAt(numberOf("cashier8") - 1)
			profile.upgrades = { Cashier = 5, SnackWorker = 5, Cleaner = 6, TicketBooth = 10 }
			profile.land = owned(12)
			local player = server.join(profile, { seats = 72, screens = 3, stars = 3 })
			local shown: { string } = {}
			local function note()
				local id = player:GetAttribute("GoalId")
				if shown[#shown] ~= id then
					table.insert(shown, id)
				end
			end
			server.tick()
			note()
			while player:GetAttribute("GoalId") ~= "screen4" and #shown < 12 do
				local goal = GoalChain.byId[player:GetAttribute("GoalId")]
				if goal.upgrade then
					profile.upgrades[goal.upgrade] = goal.target
				elseif goal.kind == "land" then
					profile.land = owned(goal.target)
				end
				server.tick()
				note()
			end
			expect(shown).toEqual({
				"cashier8",
				"cleaner8",
				"land12",
				"cashier9",
				"cleaner9",
				"land14",
				"screen4",
			})
		end)

		it("give a save from before the chain its awards, but no cash", function()
			local server = startServer()
			local profile = saveAt(0)
			profile.goalsCatchUp = true
			profile.upgrades = { Cleaner = 7, Nachos = 1 }
			local player = server.join(profile, { seats = 72, screens = 3, stars = 0 })
			server.tick()
			expect(profile.goalsCatchUp).toBeNil()
			expect(#server.paid).toBe(0)
			expect(#server.done).toBe(0)
			expect(player:GetAttribute("AwardsWon")).toBe("award_broom,award_nacho")
		end)

		it("end after the last one, with nothing left to show or pay", function()
			local server = startServer()
			local profile = saveAt(#GoalChain.CHAIN - 1)
			profile.stats.ticketsSold = 99_999
			local player = server.join(profile, { seats = 96, screens = 4, stars = 5 })
			server.tick(2)
			expect(player:GetAttribute("GoalId")).toBe("tickets100000")
			expect(player:GetAttribute("GoalNumber")).toBe(57)
			profile.stats.ticketsSold = 100_000
			server.tick()
			expect(player:GetAttribute("GoalId")).toBe("")
			expect(player:GetAttribute("GoalNumber")).toBe(58)
			expect(#GoalChain.awards(profile.goals)).toBe(9)
			server.tick(5)
			expect(server.done).toEqual({ { id = "tickets100000", reward = 0 } })
			expect(#server.paid).toBe(0)
		end)
	end)
end
