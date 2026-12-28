--!strict
-- Runs the REAL client/Controllers/PlotPromptController.luau and
-- client/Ui/PromptKey.luau on fake instances and a clock the test moves: the
-- key a prompt is drawn as (D-104) while you press it, hold it, let go too
-- soon or walk away, and while guests come and go. What it says in each case
-- is in tests/PromptLook.spec.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local IconAtlas = require("../src/shared/Logic/IconAtlas")
local PromptLook = require("../src/shared/Logic/PromptLook")
local TextFit = require("../src/shared/Logic/TextFit")

local Enum: any = roblox.Enum
local UDim2: any = roblox.UDim2
local INPUT = Enum.ProximityPromptInputType
local FRAME = 0.05
local ME, FRIEND = 1, 2

-- FAKES ---------------------------------------------------------------------------

-- Runs `thread` on, and fails the test if it fails.
local function resume(thread: thread, ...: any)
	local ok, why = coroutine.resume(thread, ...)
	if not ok then
		error(why, 0)
	end
end

-- An event that knows who still listens.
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
	function signal.Wait(): any
		local thread = coroutine.running()
		local connection
		connection = signal:Connect(function(...: any)
			connection.Disconnect()
			resume(thread, ...)
		end)
		return coroutine.yield()
	end
	function signal.Fire(_, ...: any)
		for _, handler in table.clone(handlers) do
			resume(coroutine.create(handler), ...)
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

local EVENTS = {
	AncestryChanged = true,
	AttributeChanged = true,
	Changed = true,
	ChildAdded = true,
	InputBegan = true,
	InputEnded = true,
	PromptButtonHoldBegan = true,
	PromptButtonHoldEnded = true,
	PromptHidden = true,
	PromptShown = true,
	Triggered = true,
}

-- An instance: plain fields, attributes, and its events.
local function newObject(class: string, name: string?): any
	local object: any = { ClassName = class, Name = name }
	local attributes: { [string]: any } = {}
	local events: { [string]: any } = {}
	local function event(key: string): any
		events[key] = events[key] or newSignal()
		return events[key]
	end
	object.children = {}
	function object.IsA(_, wanted: string): boolean
		return wanted == class or (wanted == "GuiObject" and class ~= "Model")
	end
	function object.GetChildren(): { any }
		return object.children
	end
	function object.FindFirstChild(_, wanted: string): any
		for _, child in object.children do
			if child.Name == wanted then
				return child
			end
		end
		return nil
	end
	-- Waits, as the real one does, if there is no such child yet.
	function object.WaitForChild(_, wanted: string): any
		while object:FindFirstChild(wanted) == nil do
			object.ChildAdded:Wait()
		end
		return object:FindFirstChild(wanted)
	end
	function object.add(child: any): any
		child.Parent = object
		table.insert(object.children, child)
		event("ChildAdded"):Fire(child)
		return child
	end
	function object.GetAttribute(_, key: string): any
		return attributes[key]
	end
	function object.SetAttribute(_, key: string, value: any)
		attributes[key] = value
		event(`@{key}`):Fire()
		event("AttributeChanged"):Fire(key)
	end
	function object.GetAttributeChangedSignal(_, key: string): any
		return event(`@{key}`)
	end
	function object.GetPropertyChangedSignal(_, key: string): any
		return event(`${key}`)
	end
	function object.set(key: string, value: any)
		object[key] = value
		event(`${key}`):Fire()
	end
	function object.Destroy()
		object.destroyed = true
		object.Parent = nil
		event("AncestryChanged"):Fire(object, nil)
	end
	function object.listeners(): number
		local count = 0
		for _, signal in events do
			count += signal.listeners()
		end
		return count
	end
	return setmetatable(object, {
		__index = function(_, key: string): any
			return if EVENTS[key] then event(key) else nil
		end,
	})
end

type Client = {
	run: (seconds: number) -> (),
	giveCash: () -> (),
	player: any,
	cash: any,
	service: any, -- ProximityPromptService
	booth: any,
	snacks: any,
	sign: any, -- on land you can buy
	-- A prompt on `holder`, as the server made it; `hold` in seconds.
	prompt: (holder: any, words: string, hold: number, object: string?) -> any,
	show: (prompt: any, input: any?) -> (),
	keys: () -> { any }, -- the BillboardGuis on the screen now
	key: () -> any, -- the one key on the screen: its button
	area: () -> any, -- and what a finger presses
	-- What the keyboard's E does to `prompt`.
	press: (prompt: any, down: boolean) -> (),
}

type Start = {
	reducedMotion: boolean?,
	noCash: boolean?, -- your cash is not there yet: `giveCash` brings it
}

local function startClient(start: Start?): Client
	local reducedMotion = start ~= nil and start.reducedMotion
	local now = 100
	local due: { { at: number, call: () -> () } } = {}
	local function after(seconds: number, call: () -> ())
		table.insert(due, { at = now + math.max(seconds, FRAME / 2), call = call })
	end
	local function run(seconds: number)
		local stop = now + seconds
		while true do
			table.sort(due, function(a, b)
				return a.at < b.at
			end)
			local first = due[1]
			if first == nil or first.at > stop then
				break
			end
			table.remove(due, 1)
			now = math.max(now, first.at)
			first.call()
		end
		now = stop
	end

	local playerGui = newObject("PlayerGui", "PlayerGui")
	local player = newObject("Player", "Me")
	player.UserId = ME
	player.add(playerGui)
	local stats = newObject("Folder", "leaderstats")
	local cash = stats.add(newObject("NumberValue", "Cash"))
	cash.Value = 0
	if not (start and start.noCash) then
		player.add(stats)
	end

	-- Kit, as far as a prompt's key can tell: it writes down what was done to it.
	local Kit: any = {}
	function Kit.button(parent: any, props: any): any
		local button = newObject("TextButton", props.name)
		button.Text = props.text
		button.Size = props.size
		button.filled, button.down, button.pops, button.shakes = 0, false, 0, 0
		if props.icon then
			button.add(newObject("ImageLabel", "Icon")).icon = props.icon
		end
		parent.key = button
		return button
	end
	function Kit.setIcon(icon: any, name: string)
		icon.icon = name
	end
	function Kit.styleButton(button: any, style: string)
		button.style = style
	end
	function Kit.fillButton(button: any, share: number, style: string?)
		button.filled, button.fillStyle = math.clamp(share, 0, 1), style
	end
	function Kit.holdKey(button: any, held: boolean)
		button.down = held
	end
	function Kit.pop(button: any)
		button.pops += 1
	end
	function Kit.shake(button: any)
		button.shakes += 1
	end
	function Kit.tween(object: any, _: string, _: any, goal: { [string]: any })
		for key, value in goal do
			object[key] = value
		end
	end
	function Kit.forget() end
	function Kit.land() end
	function Kit.leave(_: any, gone: () -> ())
		if reducedMotion then
			gone()
		else
			after(0.12, gone)
		end
	end
	function Kit.tag(parent: any, props: any): any
		local frame = parent.add(newObject("Frame", props.name))
		frame.Size = props.size
		return { frame = frame, label = newObject("TextLabel", "Label") }
	end

	local service = newObject("ProximityPromptService")
	local plots: { [string]: { any } } =
		{ Plot = {}, TicketCounter = {}, SnackCounter = {}, LandForSale = {}, Trash = {} }
	local added: { [string]: any } = {}
	local services: { [string]: any } = {
		CollectionService = {
			GetTagged = function(_, tag: string): { any }
				return plots[tag]
			end,
			HasTag = function(_, object: any, tag: string): boolean
				return table.find(plots[tag], object) ~= nil
			end,
			GetInstanceAddedSignal = function(_, tag: string): any
				added[tag] = added[tag] or newSignal()
				return added[tag]
			end,
		},
		Players = { LocalPlayer = player },
		ProximityPromptService = service,
		UserInputService = {
			GetStringForKeyCode = function(_, code: any): string
				return code.Name
			end,
			GetImageForKeyCode = function(_, code: any): string
				return `picture of {code.Name}`
			end,
		},
		Workspace = { CurrentCamera = { ViewportSize = roblox.Vector2.new(1280, 720) } },
	}
	local modules: { [string]: any } = {
		IconAtlas = IconAtlas,
		PromptLook = PromptLook,
		TextFit = TextFit,
		Kit = Kit,
		Theme = {
			TEXT_GROW = { title = 1.2 },
			Tweens = {},
			promptHeight = function(): number
				return 60
			end,
		},
	}
	-- Every folder is this one; a module is its own name.
	local here: any = {}
	function here.WaitForChild(_, name: string): any
		return if modules[name] or name == "PromptKey" then name else here
	end
	here.Parent = here
	services.ReplicatedStorage = here
	local function load(path: string): any
		return luau.load(fs.readFile(path), {
			debugName = path,
			environment = {
				game = {
					GetService = function(_, name: string): any
						return assert(services[name], `no fake service {name}`)
					end,
				},
				script = { Parent = here },
				require = function(name: any): any
					return assert(modules[name], `no fake module {name}`)
				end,
				os = {
					clock = function(): number
						return now
					end,
				},
				task = {
					delay = after,
					wait = function(seconds: number?)
						local thread = coroutine.running()
						after(seconds or FRAME, function()
							resume(thread)
						end)
						coroutine.yield()
					end,
				},
				Instance = {
					new = function(class: string): any
						local new = newObject(class)
						local index = getmetatable(new).__index
						return setmetatable({}, {
							__index = function(_, key: string): any
								local value = rawget(new, key)
								return if value ~= nil then value else index(new, key)
							end,
							-- A new one's Parent puts it there.
							__newindex = function(self: any, key: string, value: any)
								new[key] = value
								if key == "Parent" and value ~= nil then
									table.insert(value.children, self)
								end
							end,
						})
					end,
				},
				Enum = Enum,
				UDim2 = roblox.UDim2,
				Vector2 = roblox.Vector2,
				warn = error,
			},
		})()
	end
	modules.PromptKey = load("src/client/Ui/PromptKey.luau")
	local controller = load("src/client/Controllers/PlotPromptController.luau")

	local function plotOf(owner: number): any
		local plot = newObject("Model", "Plot")
		plot:SetAttribute("OwnerUserId", owner)
		table.insert(plots.Plot, plot)
		return plot
	end
	local mine = plotOf(ME)
	plotOf(FRIEND)
	local booth = mine.add(newObject("Part", "Counter"))
	local snacks = mine.add(newObject("Part", "Counter"))
	local sign = mine.add(newObject("Part", "ForSale"))
	table.insert(plots.TicketCounter, booth)
	table.insert(plots.SnackCounter, snacks)
	table.insert(plots.LandForSale, sign)

	controller.init()
	controller.start()

	local client = {} :: Client
	client.run, client.player, client.cash, client.service = run, player, cash, service
	client.booth, client.snacks, client.sign = booth, snacks, sign

	function client.giveCash()
		player.add(stats)
	end
	function client.prompt(holder: any, words: string, hold: number, object: string?): any
		local prompt = newObject("ProximityPrompt", "Prompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = words, object or "", hold
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
		prompt.ClickablePrompt = true
		prompt.UIOffset = roblox.Vector2.new(0, 0)
		prompt.held = 0
		-- As Roblox runs one: it goes off once it is held for HoldDuration.
		function prompt.InputHoldBegin()
			prompt.held += 1
			local this = prompt.held
			if hold <= 0 then
				prompt.Triggered:Fire()
				return
			end
			prompt.PromptButtonHoldBegan:Fire()
			after(hold, function()
				if prompt.held == this then
					prompt.Triggered:Fire()
				end
			end)
		end
		function prompt.InputHoldEnd()
			prompt.held += 1
			prompt.let = (prompt.let or 0) + 1
			if hold > 0 then
				prompt.PromptButtonHoldEnded:Fire()
			end
		end
		return holder.add(prompt)
	end
	function client.show(prompt: any, input: any?)
		service.PromptShown:Fire(prompt, input or INPUT.Keyboard)
	end
	function client.keys(): { any }
		local folder = playerGui:FindFirstChild("PromptKeys")
		local found = {}
		for _, gui in if folder then folder.children else {} do
			if not gui.destroyed then
				table.insert(found, gui)
			end
		end
		return found
	end
	function client.key(): any
		local all = client.keys()
		assert(#all == 1, `{#all} keys on the screen`)
		return all[1].key
	end
	function client.area(): any
		return client.keys()[1]:FindFirstChild("Area")
	end
	function client.press(prompt: any, down: boolean)
		if down then
			prompt:InputHoldBegin()
		else
			prompt:InputHoldEnd()
		end
	end
	return client
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("a prompt of yours", function()
		it("is drawn by us, not by Roblox, with what it says and the letter to press", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			expect(prompt.Style).toBe(Enum.ProximityPromptStyle.Custom)
			expect(prompt.Enabled).toBe(true)
			expect(#client.keys()).toBe(0)
			client.show(prompt)
			local key = client.key()
			expect(key.Text).toBe("Sell ticket")
			expect(key:FindFirstChild("Icon").icon).toBe("ticket")
			expect(key:FindFirstChild("Letter") ~= nil).toBe(true)
			expect(client.keys()[1].Adornee).toBe(client.booth)
		end)
		it("has no letter on a phone", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt, INPUT.Touch)
			expect(client.key():FindFirstChild("Letter")).toBeNil()
		end)
		it("is left alone when it is not on a counter, a sign or trash", function()
			local client = startClient()
			client.show(newObject("ProximityPrompt", "Train"))
			expect(#client.keys()).toBe(0)
		end)
		it("goes when you walk away, and nothing still listens to it", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			local quiet = prompt.listeners() + client.booth.listeners() + client.player.listeners()
			for _ = 1, 3 do
				client.show(prompt)
				client.service.PromptHidden:Fire(prompt)
				client.run(0.2)
			end
			expect(#client.keys()).toBe(0)
			local after = prompt.listeners() + client.booth.listeners() + client.player.listeners()
			expect(after).toBe(quiet)
			expect(client.cash.listeners()).toBe(0)
		end)
		it("goes when it is taken away without a word", function()
			local client = startClient({ reducedMotion = true })
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			prompt.Destroy()
			expect(#client.keys()).toBe(0)
		end)
		it("waits for your cash when you have only just come in", function()
			local client = startClient({ noCash = true })
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			expect(#client.keys()).toBe(0)
			client.giveCash()
			expect(client.key().Text).toBe("Sell ticket")
		end)
		it("stays away when you walk on before that", function()
			local client = startClient({ noCash = true })
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			client.service.PromptHidden:Fire(prompt)
			client.giveCash()
			expect(#client.keys()).toBe(0)
		end)
		it("stands as far from the counter as the prompt says, now and later", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			prompt.UIOffset = roblox.Vector2.new(0, -40)
			client.show(prompt)
			local gui = client.keys()[1]
			local function up(): number
				return math.round(gui.SizeOffset.Y * gui.Size.Y.Offset)
			end
			expect(up()).toBe(-40)
			prompt.set("UIOffset", roblox.Vector2.new(0, -64)) -- a name hangs lower
			expect(up()).toBe(-64)
			prompt.set("UIOffset", roblox.Vector2.new(0, 0))
			expect(up()).toBe(0)
		end)
		it("is there once when Roblox shows it twice", function()
			local client = startClient({ reducedMotion = true })
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			client.show(prompt, INPUT.Touch)
			expect(#client.keys()).toBe(1)
		end)
	end)

	describe("its colour", function()
		it("follows the line at the booth", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			expect(client.key().style).toBe("disabled")
			client.player:SetAttribute("GuestsWaiting", 2)
			expect(client.key().style).toBe("go")
			client.booth:SetAttribute("SoldOut", "full")
			prompt.set("ActionText", "Sold out")
			expect(client.key().style).toBe("disabled")
			expect(client.key().Text).toBe("Sold out")
			client.booth:SetAttribute("SoldOut", "")
			expect(client.key().style).toBe("go")
		end)
		it("and its picture follow the order at the snack bar", function()
			local client = startClient()
			local prompt = client.prompt(client.snacks, "Serve snacks", 0.5)
			client.show(prompt)
			expect(client.key().style).toBe("disabled")
			client.snacks:SetAttribute("SnackOrder", "HotDog,Soda")
			expect(client.key().style).toBe("go")
			expect(client.key():FindFirstChild("Icon").icon).toBe("hotdog")
		end)
	end)

	describe("a tap", function()
		it("sinks the key, pops it, and lets it up", function()
			local client = startClient()
			client.player:SetAttribute("GuestsWaiting", 2)
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			client.press(prompt, true)
			local key = client.key()
			expect(key.down).toBe(true)
			expect(key.pops).toBe(1)
			client.press(prompt, false)
			client.run(0.2)
			expect(key.down).toBe(false)
			expect(key.Text).toBe("Sell ticket")
		end)
		it("shakes a grey one", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			client.press(prompt, true)
			expect(client.key().shakes).toBe(1)
			expect(client.key().pops).toBe(0)
		end)
	end)

	describe("a hold", function()
		local function serving(): (Client, any, any)
			local client = startClient()
			client.snacks:SetAttribute("SnackOrder", "Popcorn")
			local prompt = client.prompt(client.snacks, "Serve popcorn", 0.5)
			client.show(prompt)
			return client, prompt, client.key()
		end
		it("runs gold along the key", function()
			local client, prompt, key = serving()
			client.press(prompt, true)
			client.run(0.25)
			expect(key.down).toBe(true)
			expect(key.fillStyle).toBe("gold")
			expect(key.filled > 0.3 and key.filled < 0.7).toBe(true)
			client.run(0.27)
			expect(key.pops).toBe(1)
			expect(key.filled).toBe(1)
			client.press(prompt, false)
			client.run(0.2)
			expect(key.down).toBe(false)
			expect(key.filled).toBe(0)
			expect(key.Text).toBe("Serve popcorn")
		end)
		it("let go too soon says so for a moment", function()
			local client, prompt, key = serving()
			client.press(prompt, true)
			client.run(0.2)
			client.press(prompt, false)
			expect(key.down).toBe(false)
			expect(key.filled).toBe(0)
			expect(key.Text).toBe("Hold it")
			client.run(0.7)
			expect(key.pops).toBe(0)
			client.run(0.7)
			expect(key.Text).toBe("Serve popcorn")
		end)
		it("says what it does again as soon as you hold it once more", function()
			local client, prompt, key = serving()
			client.press(prompt, true)
			client.press(prompt, false)
			expect(key.Text).toBe("Hold it")
			client.press(prompt, true)
			expect(key.Text).toBe("Serve popcorn")
			client.run(0.6)
			expect(key.pops).toBe(1)
		end)
		it("is over when Roblox says it ended just before it went off", function()
			local client, prompt, key = serving()
			prompt.PromptButtonHoldBegan:Fire()
			client.run(0.5)
			prompt.PromptButtonHoldEnded:Fire()
			prompt.Triggered:Fire()
			expect(key.pops).toBe(1)
			expect(key.Text).toBe("Serve popcorn")
			client.run(0.2)
			expect(key.down).toBe(false)
		end)
		it("runs no gold along a grey key", function()
			local client = startClient()
			local prompt = client.prompt(client.snacks, "Serve snacks", 0.5)
			client.show(prompt)
			client.press(prompt, true)
			client.run(0.3)
			expect(client.key().down).toBe(true)
			expect(client.key().filled).toBe(0)
		end)
		it("keeps the green of what you have saved for land", function()
			local client = startClient()
			client.cash.Value = 300
			local prompt = client.prompt(client.sign, "Buy land", 0.5, "$750")
			client.show(prompt)
			local key = client.key()
			expect(key.Text).toBe("Buy land $750")
			expect(key.style).toBe("disabled")
			expect(key.filled).toBe(0.4)
			expect(key.fillStyle).toBe("go")
			client.press(prompt, true)
			client.run(0.3)
			expect(key.filled).toBe(0.4)
			client.press(prompt, false)
			client.cash.Value = 750
			client.cash.Changed:Fire(750)
			expect(key.style).toBe("go")
			expect(key.filled).toBe(0)
		end)
	end)

	describe("a finger or the mouse", function()
		local function touch(kind: any, state: any): any
			return { UserInputType = kind, UserInputState = state }
		end
		it("holds the prompt for as long as it holds the key", function()
			local client = startClient()
			client.snacks:SetAttribute("SnackOrder", "Popcorn")
			local prompt = client.prompt(client.snacks, "Serve popcorn", 0.5)
			client.show(prompt, INPUT.Touch)
			local key, area = client.key(), client.area()
			area.InputBegan:Fire(touch(Enum.UserInputType.Touch, Enum.UserInputState.Begin))
			expect(prompt.held).toBe(1)
			client.run(0.6)
			expect(key.pops).toBe(1)
			area.InputEnded:Fire(touch(Enum.UserInputType.Touch, Enum.UserInputState.End))
			expect(prompt.let).toBe(1)
		end)
		it("can miss the key by 12 px, and may press its letter", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt, INPUT.Touch)
			local gui, key, area = client.keys()[1], client.key(), client.area()
			local size = key.Size
			expect(gui.Size).toBe(UDim2.fromOffset(size.X.Offset + 24, size.Y.Offset + 24))
			expect(area.Size).toBe(UDim2.fromScale(1, 1))
			-- On a PC the letter stands out on the left: the key stays in the middle.
			client.service.PromptHidden:Fire(prompt)
			client.run(0.2)
			client.show(prompt)
			gui, key, area = client.keys()[1], client.key(), client.area()
			local letter = key:FindFirstChild("Letter")
			local left = letter.Position.X.Offset - letter.Size.X.Scale / 2 * key.Size.Y.Offset
			local room = (gui.Size.X.Offset - key.Size.X.Offset) / 2 -- from the gui's left end to the key
			expect(room + left >= 12 - 1).toBe(true)
			expect(area.Size.X.Offset).toBe(-(room - 12))
		end)
		it("that only passes over it does nothing", function()
			local client = startClient()
			local prompt = client.prompt(client.booth, "Sell ticket", 0)
			client.show(prompt)
			local area = client.area()
			area.InputBegan:Fire(touch(Enum.UserInputType.MouseMovement, Enum.UserInputState.Change))
			area.InputBegan:Fire(touch(Enum.UserInputType.Touch, Enum.UserInputState.Change))
			area.InputEnded:Fire(touch(Enum.UserInputType.MouseMovement, Enum.UserInputState.Change))
			expect(prompt.held).toBe(0)
		end)
		it("is let go when the prompt goes under it", function()
			local client = startClient()
			local prompt = client.prompt(client.snacks, "Serve popcorn", 0.5)
			client.show(prompt, INPUT.Touch)
			local key = client.key()
			client.area().InputBegan:Fire(touch(Enum.UserInputType.Touch, Enum.UserInputState.Begin))
			client.run(0.1)
			client.service.PromptHidden:Fire(prompt)
			expect(prompt.let).toBe(1)
			client.run(1)
			expect(#client.keys()).toBe(0)
			expect(key.pops).toBe(0)
		end)
	end)
end
