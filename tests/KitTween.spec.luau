--!strict
-- Runs the REAL client/Ui/Kit.luau on fake tweens: once an animation is over,
-- nothing may still listen to it. On Roblox a function connected to a tween's
-- own Completed event keeps that tween in memory for good, and every sale
-- pops a counter: a full cinema grew by about 75 MB an hour (found in the
-- last playthrough before the beta).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")

-- FAKES ---------------------------------------------------------------------------

-- An event that counts who still listens, as Roblox does: Connect listens
-- until Disconnect, Once until the event fires.
local function newSignal(): any
	local handlers: { [any]: (...any) -> () } = {}
	local signal: any = {}
	function signal.Connect(_, handler: (...any) -> ()): any
		local connection: any = {}
		handlers[connection] = handler
		function connection.Disconnect()
			handlers[connection] = nil
		end
		return connection
	end
	function signal.Once(_, handler: (...any) -> ()): any
		local connection: any
		connection = signal:Connect(function(...: any)
			connection.Disconnect()
			handler(...)
		end)
		return connection
	end
	function signal.Fire(_, ...: any)
		for _, handler in table.clone(handlers) do
			handler(...)
		end
	end
	function signal.listeners(): number
		local count = 0
		for _ in handlers do
			count += 1
		end
		return count
	end
	return signal
end

type Client = {
	Kit: any,
	-- Hands out the events that wait: in this place Roblox runs a handler
	-- after the code that made its event fire (checked in Studio).
	events: () -> (),
}

local function startClient(): Client
	local waiting: { () -> () } = {}

	-- A tween the test ends itself. Cancel fires Completed too, once.
	local function newTween(): any
		local tween: any = { Completed = newSignal(), state = "Begin" }
		local function stop(state: string)
			if tween.state == "Playing" then
				tween.state = state
				table.insert(waiting, function()
					tween.Completed:Fire(state)
				end)
			end
		end
		function tween.Play()
			tween.state = "Playing"
		end
		function tween.Cancel()
			stop("Cancelled")
		end
		function tween.finish()
			stop("Completed")
		end
		return tween
	end

	-- Whatever else the module reads as it loads: colours, sizes, sounds.
	local anything: any = setmetatable({}, {
		__index = function(self: any): any
			return self
		end,
		__call = function(self: any): any
			return self
		end,
	})
	local services: { [string]: any } = {
		TweenService = { Create = newTween },
	}
	local Kit = luau.load(fs.readFile("src/client/Ui/Kit.luau"), {
		debugName = "Kit",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return services[name] or anything
				end,
			},
			script = anything,
			require = function(): any
				return anything
			end,
		},
	})()
	return {
		Kit = Kit,
		events = function()
			while #waiting > 0 do
				table.remove(waiting, 1)()
			end
		end,
	}
end

-- TESTS ---------------------------------------------------------------------------

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Kit.tween lets go of its tweens", function()
		it("one that ended", function()
			local client = startClient()
			local pop = client.Kit.tween({}, "scale", {}, {})
			expect(pop.state).toBe("Playing")
			pop.finish()
			client.events()
			expect(pop.Completed.listeners()).toBe(0)
		end)

		it("each one that a newer one stopped, as when sales come fast", function()
			local client = startClient()
			local counter = {}
			local pops = {}
			for index = 1, 50 do
				pops[index] = client.Kit.tween(counter, "scale", {}, {})
				client.events()
			end
			pops[50].finish()
			client.events()
			for index, pop in pops do
				expect(pop.state).toBe(if index == 50 then "Completed" else "Cancelled")
				expect(pop.Completed.listeners()).toBe(0)
			end
		end)

		it("one that Kit.forget stopped", function()
			local client = startClient()
			local arrow = {}
			local bob = client.Kit.tween(arrow, "bob", {}, {})
			client.Kit.forget(arrow)
			client.events()
			expect(bob.state).toBe("Cancelled")
			expect(bob.Completed.listeners()).toBe(0)
		end)

		it("and stops only the one on the same instance and channel", function()
			local client = startClient()
			local card, other = {}, {}
			local grow = client.Kit.tween(card, "scale", {}, {})
			local slide = client.Kit.tween(card, "position", {}, {})
			local wave = client.Kit.tween(other, "scale", {}, {})
			local shrink = client.Kit.tween(card, "scale", {}, {})
			client.events()
			expect(grow.state).toBe("Cancelled")
			expect(shrink.state).toBe("Playing")
			expect(slide.state).toBe("Playing")
			expect(wave.state).toBe("Playing")
			-- The end of the first one didn't make Kit forget the newer one.
			local again = client.Kit.tween(card, "scale", {}, {})
			client.events()
			expect(shrink.state).toBe("Cancelled")
			expect(again.state).toBe("Playing")
		end)
	end)
end
