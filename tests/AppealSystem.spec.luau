--!strict
-- Runs the REAL server/Systems/Appeal.luau against fake systems (D-082):
-- the stars are counted from the player's own save after every change to
-- their cinema, shown on two attributes and over the street sign, and what
-- every sale is multiplied by; nothing from a client counts, and nothing is
-- kept once they leave.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local TestKit = require("./TestKit")
local AppealRules = require("../src/shared/Logic/Appeal")
local BuildCatalog = require("../src/shared/BuildCatalog")

local SOURCE_PATH = "src/server/Systems/Appeal.luau"

-- Config uses Roblox types (Color3): only its Appeal table, from its text.
local function configRules(): AppealRules.Rules
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "\n\tAppeal = (%b{})")
	assert(block, "Config's Appeal table not found")
	return luau.load(`return {block}`)() :: AppealRules.Rules
end

type Change = { player: any, stars: number, previous: number }

type Server = {
	Appeal: any,
	join: () -> (any, any),
	change: (player: any) -> (),
	leave: (player: any) -> (),
	changes: { Change },
	signs: { [any]: string }, -- the stars over each player's street sign
	photograph: (player: any, points: number) -> (), -- their photos are worth this now (D-103)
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
	local profiles: { [any]: any } = {}
	local buildCallbacks: { (any) -> () } = {}
	local photoCallbacks: { (any) -> () } = {}
	local photoPoints: { [any]: number } = {}
	local playerRemoving = newSignal()
	local changes: { Change } = {}
	local signs: { [any]: string } = {}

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
		}),
		Plots = token("Plots", {
			setStars = function(player: any, stars: string)
				signs[player] = stars
			end,
		}),
		Build = token("Build", {
			onChanged = function(callback: (any) -> ())
				table.insert(buildCallbacks, callback)
			end,
		}),
		Photos = token("Photos", {
			appeal = function(player: any): number
				return photoPoints[player] or 0
			end,
			onChanged = function(callback: (any) -> ())
				table.insert(photoCallbacks, callback)
			end,
		}),
	})
	local replicatedStorage = folder({
		Shared = folder({
			Config = token("Config", { Appeal = configRules() }),
			BuildCatalog = token("BuildCatalog", BuildCatalog),
			Logic = folder({ Appeal = token("AppealRules", AppealRules) }),
		}),
	})
	local services: { [string]: any } = {
		Players = { PlayerRemoving = playerRemoving },
		ReplicatedStorage = replicatedStorage,
	}
	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Appeal",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = { Parent = systems },
			-- Spawned work runs at once, so a test reads its result next line.
			task = { spawn = realTask.spawn },
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
		},
	})
	local Appeal = chunk()
	Appeal.init()
	Appeal.start()
	Appeal.onChanged(function(player: any, stars: number, previous: number)
		table.insert(changes, { player = player, stars = stars, previous = previous })
	end)

	local nextUserId = 100
	return {
		Appeal = Appeal,
		-- A player whose save holds the starter cinema (its gifts).
		join = function(): (any, any)
			nextUserId += 1
			local attributes: { [string]: any } = {}
			local player = {
				UserId = nextUserId,
				SetAttribute = function(_, name: string, value: any)
					attributes[name] = value
				end,
				GetAttribute = function(_, name: string): any
					return attributes[name]
				end,
			}
			local layout = {}
			for index, entry in BuildCatalog.starter do
				table.insert(layout, { placedId = index, itemId = entry.itemId, gift = true })
			end
			profiles[player] = { layout = layout }
			return player, profiles[player]
		end,
		-- As Build does after a request, a redraw or new land.
		change = function(player: any)
			for _, callback in buildCallbacks do
				callback(player)
			end
		end,
		leave = function(player: any)
			playerRemoving:Fire(player)
			profiles[player] = nil
		end,
		changes = changes,
		signs = signs,
		photograph = function(player: any, points: number)
			photoPoints[player] = points
			for _, callback in photoCallbacks do
				callback(player)
			end
		end,
	}
end

local function place(profile: any, ...: string)
	for _, itemId in { ... } do
		table.insert(profile.layout, { placedId = #profile.layout + 1, itemId = itemId })
	end
end

local function sell(profile: any, itemId: string)
	for index = #profile.layout, 1, -1 do
		if profile.layout[index].itemId == itemId then
			table.remove(profile.layout, index)
			return
		end
	end
	error(`no {itemId} to sell`)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Cinema stars on the server", function()
		it("count nothing and pay x1 before the cinema is counted", function()
			local server = startServer()
			local player = server.join()
			expect(server.Appeal.score(player)).toBeNil()
			expect(server.Appeal.multiplier(player)).toBe(1)
			expect(player:GetAttribute("CinemaStars")).toBeNil()
			expect(player:GetAttribute("CinemaAppeal")).toBeNil()
		end)

		it("count the starter cinema's gifts when it is drawn: 130 appeal, no star yet", function()
			local server = startServer()
			local player = server.join()
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(130)
			expect(player:GetAttribute("CinemaStars")).toBe(0)
			expect(server.Appeal.points(player)).toBe(130)
			expect(server.Appeal.multiplier(player)).toBe(1)
			expect(#server.changes).toBe(0) -- no star, nothing to tell
		end)

		it("give a star at 250 appeal, and every sale pays 5% more", function()
			local server = startServer()
			local player, profile = server.join()
			server.change(player)
			place(profile, "star_trophy", "plant", "plant") -- 130 + 100 + 10 + 10
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(250)
			expect(player:GetAttribute("CinemaStars")).toBe(1)
			expect(near(server.Appeal.multiplier(player), 1.05)).toBe(true)
			expect(#server.changes).toBe(1)
			expect(server.changes[1].player).toBe(player)
			expect(server.changes[1].stars).toBe(1)
			expect(server.changes[1].previous).toBe(0)
		end)

		it("stand over the street sign for everyone, as many as the cinema has now", function()
			local server = startServer()
			local player, profile = server.join()
			server.change(player)
			expect(server.signs[player]).toBeNil() -- no star: the board stays hidden
			place(profile, "star_trophy", "star_trophy", "arcade", "popcorn_cart", "spotlight")
			server.change(player)
			expect(server.signs[player]).toBe("⭐⭐") -- 130 + 200 + 50 + 40 + 30 = 450
			sell(profile, "star_trophy")
			server.change(player)
			expect(server.signs[player]).toBe("⭐") -- 350
			sell(profile, "star_trophy")
			sell(profile, "arcade")
			sell(profile, "popcorn_cart")
			server.change(player)
			expect(server.signs[player]).toBe("")
		end)

		it("take the star back when a decoration is sold", function()
			local server = startServer()
			local player, profile = server.join()
			place(profile, "star_trophy", "plant", "plant")
			server.change(player)
			sell(profile, "plant")
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(240)
			expect(player:GetAttribute("CinemaStars")).toBe(0)
			expect(server.Appeal.multiplier(player)).toBe(1)
			expect(server.changes[#server.changes].stars).toBe(0)
			expect(server.changes[#server.changes].previous).toBe(1)
		end)

		it("ignore the 5th and later copies of an item", function()
			local server = startServer()
			local player, profile = server.join()
			for _ = 1, 30 do
				place(profile, "bin")
			end
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(150) -- 4 bins count: 130 + 4 x 5
			expect(player:GetAttribute("CinemaStars")).toBe(0) -- 30 of them would be 280: a star
			local score = server.Appeal.score(player)
			assert(score, "counted")
			expect(score.counted.bin).toBe(30)
		end)

		it("pay each sale's bonus in whole dollars, the cents carried to the next", function()
			local server = startServer()
			local player, profile = server.join()
			server.change(player)
			expect(server.Appeal.withStars(player, 5)).toBe(5) -- no star: $5 is $5
			place(
				profile,
				"star_trophy",
				"star_trophy",
				"star_trophy",
				"star_trophy",
				"arcade",
				"popcorn_cart"
			)
			place(profile, "spotlight", "arcade", "arcade") -- 130 + 400 + 3 x 50 + 40 + 30 = 750: three stars
			server.change(player)
			expect(server.Appeal.stars(player)).toBe(3)
			local paid = {}
			for _ = 1, 4 do
				table.insert(paid, server.Appeal.withStars(player, 5)) -- $5.75 each
			end
			expect(paid).toEqual({ 5, 6, 6, 6 })
			expect(server.Appeal.withStars(player, 75)).toBe(86) -- a Legendary's $5 ticket: 86.25
			server.leave(player)
			expect(server.Appeal.withStars(player, 5)).toBe(5) -- gone: no stars, nothing carried
		end)

		it("keep each player's own count, and forget it when they leave", function()
			local server = startServer()
			local rich, richProfile = server.join()
			local other = server.join()
			place(richProfile, "star_trophy", "star_trophy", "arcade", "popcorn_cart", "spotlight")
			server.change(rich)
			server.change(other)
			expect(server.Appeal.stars(rich)).toBe(2) -- 130 + 200 + 50 + 40 + 30 = 450
			expect(server.Appeal.stars(other)).toBe(0)
			server.leave(rich)
			expect(server.Appeal.score(rich)).toBeNil()
			expect(server.Appeal.multiplier(rich)).toBe(1)
			server.change(rich) -- a late redraw after they left counts nothing
			expect(server.Appeal.score(rich)).toBeNil()
		end)
	end)

	describe("Photos on a Star Wall (D-103)", function()
		it("count once the wall stands, and a new photo counts at once", function()
			local firstStar = configRules().stars[1]
			local server = startServer()
			local player, profile = server.join()
			server.photograph(player, 30) -- before the cinema is drawn: nothing to count
			expect(server.Appeal.score(player)).toBeNil()
			server.change(player)
			local without: number = player:GetAttribute("CinemaAppeal")
			expect(player:GetAttribute("CinemaStars")).toBe(0) -- no wall yet: no photo shows
			place(profile, "star_wall")
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(without + 30)
			server.photograph(player, firstStar - without)
			expect(player:GetAttribute("CinemaAppeal")).toBe(firstStar)
			expect(player:GetAttribute("CinemaStars")).toBe(1)
			sell(profile, "star_wall")
			server.change(player)
			expect(player:GetAttribute("CinemaAppeal")).toBe(without)
			expect(player:GetAttribute("CinemaStars")).toBe(0)
		end)
	end)
end
