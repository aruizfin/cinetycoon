--!strict
-- Runs the REAL server/Systems/Films.luau against a fake save (D-083): what a
-- player owns comes from the save each time, and a save whose goals are
-- missing or broken still gets the opening reel. Shows asks for the films
-- as the cinema loads, before Goals has checked the list, and an error
-- there would leave the screens without a film.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local FilmLoop = require("../src/shared/Logic/FilmLoop")
local GoalChain = require("../src/shared/Logic/GoalChain")

local SOURCE_PATH = "src/server/Systems/Films.luau"
local CONFIG = {
	FILM_TITLES = { "Popcorn Planet 3", "Captain Shush", "Love in Row F" },
	OPENING_FILMS = { "Popcorn Planet 3", "Captain Shush" },
}

-- Films, with `profile` as every player's save (nil: not loaded).
local function load(profile: any): any
	local function folder(children: { [string]: any }): any
		return {
			WaitForChild = function(_, name: string): any
				return assert(children[name], `fake instance has no child {name}`)
			end,
		}
	end
	local modules: { [any]: any } = {}
	local function token(module: any): any
		local made = {}
		modules[made] = module
		return made
	end
	local shared = folder({
		Config = token(CONFIG),
		Logic = folder({ FilmLoop = token(FilmLoop), GoalChain = token(GoalChain) }),
	})
	local systems = folder({
		PlayerData = token({
			get = function(): any
				return profile
			end,
			onLoaded = function() end,
		}),
		Remotes = token({
			get = function(): any
				return { FireClient = function() end }
			end,
		}),
	})
	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Films",
		environment = {
			game = {
				GetService = function(): any
					return folder({ Shared = shared })
				end,
			},
			script = { Parent = systems },
			require = function(made: any): any
				return assert(modules[made], "unexpected require")
			end,
		},
	})
	return chunk()
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local player = {} :: any

	-- The goal that wins Love in Row F.
	local goalId = ""
	for id, goal in GoalChain.byId do
		if goal.film == "Love in Row F" then
			goalId = id
		end
	end

	describe("The films a cinema owns", function()
		it("are the opening reel, the films won and those of goals done", function()
			expect(goalId ~= "").toBe(true)
			expect(load({ films = {}, goals = {} }).count(player)).toBe(2)
			expect(load({ films = { "Love in Row F" }, goals = {} }).count(player)).toBe(3)
			expect(load({ films = {}, goals = { goalId } }).owns(player, "Love in Row F")).toBe(true)
		end)

		it("are the opening reel before the save loads", function()
			expect(load(nil).count(player)).toBe(2)
		end)

		it("are the opening reel when the save's goals are missing or broken", function()
			expect(load({ films = {} }).count(player)).toBe(2)
			expect(load({ films = {}, goals = "seats16" }).count(player)).toBe(2)
			expect(load({ films = {}, goals = { false, 7, {} } }).count(player)).toBe(2)
		end)
	end)
end
