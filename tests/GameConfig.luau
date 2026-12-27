--!strict
-- GameConfig: the game's own Config for the tests, loaded the way the game
-- loads it: it makes Color3 values, and requires Balance next to it (D-100).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Balance = require("../src/shared/Balance")

local BALANCE = {} -- stands for the Balance ModuleScript

local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = {
		Color3 = (roblox :: any).Color3,
		script = { Parent = { Balance = BALANCE } },
		require = function(module: any): any
			assert(module == BALANCE, "Config requires a module GameConfig doesn't know")
			return Balance
		end,
	},
})()

return Config
