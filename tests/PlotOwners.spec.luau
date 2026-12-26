--!strict
-- Runs the REAL server/Systems/Plots.luau against fake services, on plots
-- made of real Instances (Lune's): who owns which cinema when players join
-- and leave a full server.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local roblox = require("@lune/roblox")
local CinemaName = require("../src/shared/Logic/CinemaName")
local Slots = require("../src/shared/Logic/Slots")
local TestKit = require("./TestKit")

local SOURCE_PATH = "src/server/Systems/Plots.luau"

type Server = {
	Plots: any,
	plots: { any },
	events: { string }, -- what the systems were told, in order
	join: (name: string, userId: number) -> any,
	leave: (player: any) -> (),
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

-- A plot with its sign, its stars board and the spot its owner starts on.
local function newPlot(index: number): any
	local plot = roblox.Instance.new("Model")
	plot.Name = `Plot{index}`
	plot:SetAttribute("PlotIndex", index)
	for _, name in { "Sign", "SignStars" } do
		local part = roblox.Instance.new("Part")
		part.Name = name
		local gui = roblox.Instance.new("SurfaceGui")
		roblox.Instance.new("TextLabel").Parent = gui
		gui.Parent = part
		part.Parent = plot
	end
	local markers = roblox.Instance.new("Folder")
	markers.Name = "Markers"
	local spawnMarker = roblox.Instance.new("Part")
	spawnMarker.Name = "OwnerSpawn"
	spawnMarker.CFrame = roblox.CFrame.new(index * 100, 0, 0)
	spawnMarker.Parent = markers
	markers.Parent = plot
	return plot
end

-- `plotCount` cinemas. Players are listed the way Roblox does: one who is
-- leaving is still there while PlayerRemoving runs.
local function startServer(plotCount: number): Server
	local plots: { any } = {}
	for index = 1, plotCount do
		plots[index] = newPlot(index)
	end
	local listed: { any } = {}
	local playerAdded, playerRemoving = newSignal(), newSignal()
	local modules: { [any]: any } = {}
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end
	local services: { [string]: any } = {
		CollectionService = {
			GetInstanceAddedSignal = newSignal,
			GetTagged = function(): { any }
				return table.clone(plots)
			end,
			HasTag = function(): boolean
				return true
			end,
		},
		Players = {
			PlayerAdded = playerAdded,
			PlayerRemoving = playerRemoving,
			GetPlayers = function(): { any }
				return table.clone(listed)
			end,
		},
		ReplicatedStorage = folder({
			Shared = folder({
				Config = token("Config", { PLAYER_WALK_SPEED = 24 }),
				Logic = folder({
					CinemaName = token("CinemaName", CinemaName),
					Slots = token("Slots", Slots),
				}),
			}),
		}),
		StarterPlayer = {},
	}
	local chunk = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "Plots",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			task = { spawn = realTask.spawn, defer = realTask.defer },
			Vector3 = roblox.Vector3,
			warn = function() end, -- "no free plot" is expected here
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
		},
	})
	local Plots = chunk()
	local events: { string } = {}
	Plots.init()
	Plots.start()
	Plots.onAssigned(function(player: any, plot: any)
		local owns = Plots.getPlot(player) == plot and Plots.ownerOf(plot) == player
		table.insert(events, `{player.Name} gets {plot.Name}{if owns then "" else " (not theirs yet)"}`)
	end)
	Plots.onReleased(function(player: any, plot: any)
		table.insert(events, `{player.Name} gives up {plot.Name}`)
	end)
	return {
		Plots = Plots,
		plots = plots,
		events = events,
		join = function(name: string, userId: number): any
			local character = {
				at = nil :: any,
				FindFirstChildOfClass = function() end,
			}
			function character.PivotTo(self: any, cframe: any)
				self.at = cframe.Position
			end
			local player = {
				DisplayName = name,
				Name = name,
				UserId = userId,
				Parent = {},
				Character = character,
				CharacterAdded = newSignal(),
			}
			table.insert(listed, player)
			playerAdded:Fire(player)
			return player
		end,
		leave = function(player: any)
			playerRemoving:Fire(player)
			player.Parent = nil
			table.remove(listed, assert(table.find(listed, player)))
		end,
	}
end

local function signOf(plot: any): string
	return plot:FindFirstChild("Sign")
		:FindFirstChildOfClass("SurfaceGui")
		:FindFirstChildOfClass("TextLabel").Text
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Cinemas on a full server", function()
		it("a player let in before somebody left gets the cinema that comes free", function()
			local server = startServer(2)
			local first = server.join("First", 1)
			server.join("Second", 2)
			server.Plots.setCinemaName(first, "Popcorn Palace")
			server.Plots.setStars(first, "⭐⭐⭐")
			local late = server.join("Late", 3)
			expect(server.Plots.getPlot(late)).toBeNil()

			server.leave(first)
			local plot = server.plots[1]
			expect(server.Plots.getPlot(late)).toBe(plot)
			expect(server.Plots.ownerOf(plot)).toBe(late)
			expect(plot:GetAttribute("OwnerUserId")).toBe(3)
			-- Nothing of the last owner stays on the sign.
			expect(signOf(plot)).toBe(CinemaName.default("Late"))
			expect(plot:FindFirstChild("SignStars").Transparency).toBe(1)
			-- They stand at their own cinema, not in the street.
			expect(late.Character.at.X).toBe(100)
			-- The plot was cleared before its next owner's things went on it.
			expect(server.events).toEqual({
				"First gets Plot1",
				"Second gets Plot2",
				"First gives up Plot1",
				"Late gets Plot1",
			})
		end)

		it("goes to one waiting player at a time, the first in line first", function()
			local server = startServer(1)
			local owner = server.join("Owner", 1)
			local next1 = server.join("Next", 2)
			local next2 = server.join("After", 3)
			server.leave(owner)
			expect(server.Plots.getPlot(next1)).toBe(server.plots[1])
			expect(server.Plots.getPlot(next2)).toBeNil()
			server.leave(next1)
			expect(server.Plots.getPlot(next2)).toBe(server.plots[1])
		end)

		it("is free again when nobody waits, the player leaving included", function()
			local server = startServer(1)
			local owner = server.join("Owner", 1)
			local late = server.join("Late", 2)
			server.leave(late) -- gave up waiting
			server.leave(owner)
			expect(server.Plots.getPlot(owner)).toBeNil()
			expect(server.Plots.getPlot(late)).toBeNil()
			expect(server.Plots.ownerOf(server.plots[1])).toBeNil()
			expect(server.plots[1]:GetAttribute("OwnerUserId")).toBe(0)
			expect(signOf(server.plots[1])).toBe("Free plot")
			local fresh = server.join("Fresh", 3)
			expect(server.Plots.getPlot(fresh)).toBe(server.plots[1])
		end)

		it("the same account on a second device gets its cinema back", function()
			-- The new device can be let in before the old one is taken out.
			local server = startServer(2)
			local old = server.join("Player", 1)
			server.join("Other", 2)
			local again = server.join("Player", 1)
			server.leave(old)
			expect(server.Plots.getPlot(again)).toBe(server.plots[1])
			expect(server.plots[1]:GetAttribute("OwnerUserId")).toBe(1)
			expect(server.Plots.getPlot(old)).toBeNil()
		end)
	end)
end
