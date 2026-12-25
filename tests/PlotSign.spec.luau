--!strict
-- Runs the REAL server/Systems/Plots.luau against fake services, on plots
-- made of real Instances (Lune's): what a cinema's street sign says to
-- everyone, its name (D-058) and the board with its stars over it (D-082).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local realTask = require("@lune/task")
local roblox = require("@lune/roblox")
local CinemaName = require("../src/shared/Logic/CinemaName")
local Slots = require("../src/shared/Logic/Slots")
local TestKit = require("./TestKit")

local SOURCE_PATH = "src/server/Systems/Plots.luau"
local FACES = { "Front", "Back" }

type Server = {
	Plots: any,
	plot: any,
	join: (displayName: string) -> any,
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

-- A part with a label on each face, as the greybox makes the sign and its
-- stars board (Greybox.buildPlot).
local function board(plot: any, name: string): any
	local part = roblox.Instance.new("Part")
	part.Name = name
	for _, face in FACES do
		local gui = roblox.Instance.new("SurfaceGui")
		gui.Name = face
		local label = roblox.Instance.new("TextLabel")
		label.Parent = gui
		gui.Parent = part
	end
	part.Parent = plot
	return part
end

-- One server with one plot. `starBoard` false: a hand-built plot whose sign
-- has no stars board.
local function startServer(starBoard: boolean): Server
	local plot = roblox.Instance.new("Model")
	plot:SetAttribute("PlotIndex", 1)
	board(plot, "Sign")
	if starBoard then
		board(plot, "SignStars")
	end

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
				return { plot }
			end,
			HasTag = function(): boolean
				return true
			end,
		},
		Players = {
			PlayerAdded = playerAdded,
			PlayerRemoving = playerRemoving,
			GetPlayers = function(): { any }
				return {}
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
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
		},
	})
	local Plots = chunk()
	Plots.init()
	Plots.start()
	return {
		Plots = Plots,
		plot = plot,
		join = function(displayName: string): any
			local player = {
				DisplayName = displayName,
				Name = displayName,
				UserId = 101,
				Parent = {},
				CharacterAdded = newSignal(),
			}
			playerAdded:Fire(player)
			return player
		end,
		leave = function(player: any)
			player.Parent = nil
			playerRemoving:Fire(player)
		end,
	}
end

-- What `name`'s two faces say, and whether each can be seen.
local function faces(server: Server, name: string): ({ string }, { boolean })
	local part = server.plot:FindFirstChild(name)
	local texts, shown = {}, {}
	for _, face in FACES do
		local gui = part:FindFirstChild(face)
		table.insert(texts, gui:FindFirstChildOfClass("TextLabel").Text)
		table.insert(shown, gui.Enabled and part.Transparency == 0)
	end
	return texts, shown
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("A cinema's street sign", function()
		it("says a free plot is free, with no stars board", function()
			local server = startServer(true)
			expect((faces(server, "Sign"))).toEqual({ "Free plot", "Free plot" })
			local texts, shown = faces(server, "SignStars")
			expect(texts).toEqual({ "", "" })
			expect(shown).toEqual({ false, false })
		end)

		it("shows its owner's stars on both faces, and hides the board at none", function()
			local server = startServer(true)
			local player = server.join("Popcorn Fan")
			local _, before = faces(server, "SignStars")
			expect(before).toEqual({ false, false }) -- not counted yet

			server.Plots.setStars(player, "⭐⭐⭐")
			local texts, shown = faces(server, "SignStars")
			expect(texts).toEqual({ "⭐⭐⭐", "⭐⭐⭐" })
			expect(shown).toEqual({ true, true })

			server.Plots.setStars(player, "")
			local _, after = faces(server, "SignStars")
			expect(after).toEqual({ false, false })
		end)

		it("keeps the name and the stars apart", function()
			local server = startServer(true)
			local player = server.join("Popcorn Fan")
			server.Plots.setStars(player, "⭐")
			server.Plots.setCinemaName(player, "Popcorn Palace")
			expect((faces(server, "Sign"))).toEqual({ "Popcorn Palace", "Popcorn Palace" })
			expect((faces(server, "SignStars"))).toEqual({ "⭐", "⭐" })
		end)

		it("loses its stars with its owner", function()
			local server = startServer(true)
			local player = server.join("Popcorn Fan")
			server.Plots.setStars(player, "⭐⭐⭐⭐⭐")
			server.leave(player)
			expect((faces(server, "Sign"))).toEqual({ "Free plot", "Free plot" })
			local texts, shown = faces(server, "SignStars")
			expect(texts).toEqual({ "", "" })
			expect(shown).toEqual({ false, false })
			server.Plots.setStars(player, "⭐⭐") -- a late count after they left
			local _, late = faces(server, "SignStars")
			expect(late).toEqual({ false, false })
		end)

		it("works on a hand-built plot without a stars board", function()
			local server = startServer(false)
			local player = server.join("Popcorn Fan")
			server.Plots.setStars(player, "⭐⭐")
			expect((faces(server, "Sign"))).toEqual({
				CinemaName.default("Popcorn Fan"),
				CinemaName.default("Popcorn Fan"),
			})
		end)
	end)
end
