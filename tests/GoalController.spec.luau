--!strict
-- Runs the REAL client/Controllers/GoalController.luau on fake instances and
-- a clock the test moves: the goal chip folding to its icon while the
-- player watches a film (D-098), and what opens it; and its red tag, for a
-- goal that brings a film or the Pellicano (D-103). The rules are in
-- tests/GoalFold.spec and tests/Headliner.spec, "watching" in
-- tests/CinemaLightController.spec.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local AwardCard = require("../src/shared/Logic/AwardCard")
local BuildCatalog = require("../src/shared/BuildCatalog")
local CardPictures = require("../src/shared/Logic/CardPictures")
local Format = require("../src/shared/Logic/Format")
local GoalChain = require("../src/shared/Logic/GoalChain")
local GoalFold = require("../src/shared/Logic/GoalFold")
local HeadlinerWords = require("../src/shared/Logic/HeadlinerWords")
local ScreenDodge = require("../src/shared/Logic/ScreenDodge")

local Enum: any = roblox.Enum
local UDim2: any = roblox.UDim2
local Vector2: any = roblox.Vector2

local FRAME = 0.05
local SLIDE = 0.2 -- seconds a tween takes here
local PHONE = { 667, 317 } -- an iPhone 7's screen under the top bar
local CHIP, ICON = 313, 56 -- px wide there, open and folded

-- FAKES ---------------------------------------------------------------------------

local function newSignal(): any
	local handlers: { (...any) -> () } = {}
	local signal: any = {}
	function signal.Connect(_, handler: (...any) -> ())
		table.insert(handlers, handler)
	end
	signal.Once = signal.Connect
	function signal.Fire(_, ...: any)
		for _, handler in table.clone(handlers) do
			handler(...)
		end
	end
	return signal
end

-- An instance: plain fields, and the few methods the controller calls.
local function newObject(name: string?): any
	local object: any = {
		Name = name,
		Activated = newSignal(),
		AbsolutePosition = Vector2.new(0, 0),
		AbsoluteSize = Vector2.new(100, 40),
	}
	local changed = newSignal()
	function object.GetPropertyChangedSignal(): any
		return changed
	end
	function object.IsA(): boolean
		return true
	end
	return object
end

local function folder(entries: { [string]: any }): any
	return {
		WaitForChild = function(_, name: string): any
			return assert(entries[name], `no fake {name}`)
		end,
	}
end

type Client = {
	run: (seconds: number) -> (),
	watch: (on: boolean) -> (),
	guide: (on: boolean) -> (), -- its last card points at the chip
	menu: (open: boolean) -> (),
	goal: (id: string, progress: number, film: string?) -> (), -- the server's next goal, and the film it wins
	appeal: (points: number) -> (), -- the cinema's appeal, after a decoration
	headliner: (status: string) -> (), -- how the Pellicano stands with the cinema
	done: (id: string, reward: number) -> (),
	tap: () -> (),
	-- What the player sees: "open", "folded", "sliding" or "hidden".
	face: () -> string,
	width: () -> number,
	middle: () -> number, -- px from the screen's middle
	header: () -> string,
	pill: () -> string?, -- the pill's words, if it shows
	reward: () -> string,
	bar: () -> string,
	opened: { string }, -- the menus a tap opened
	paidIn: { any }, -- the coins sent to the cash (HudController.payIn)
	slides: () -> number, -- how many times it slid
}

local function startClient(reducedMotion: boolean?): Client
	local now = 100
	local due: { { at: number, call: () -> () } } = {}
	local function after(seconds: number, call: () -> ())
		table.insert(due, { at = now + seconds, call = call })
	end

	local made: { [string]: any } = {}
	local function object(name: string?): any
		local new = newObject(name)
		if name then
			made[name] = new
		end
		return new
	end
	local slides, sliding = 0, 0
	local function nothing() end
	local Kit = {
		plate = nothing,
		setIcon = nothing,
		highlight = nothing,
		pop = nothing,
		flash = nothing,
		press = nothing,
		stamp = function(_mark: any, hit: (() -> ())?)
			if hit then
				hit()
			end
		end,
		screenGui = function(name: string): any
			local gui = object(name)
			gui.AbsoluteSize = Vector2.new(PHONE[1], PHONE[2])
			gui.AbsolutePosition = Vector2.new(0, 58)
			return gui
		end,
		icon = function(_parent: any, icon: string): any
			return object(`icon-{icon}`)
		end,
		label = function(_parent: any, props: any): any
			local label = object(props.name)
			label.Text = props.text or ""
			return label
		end,
		-- A tag's words are named after it: "RewardWords".
		tag = function(_parent: any, props: any): any
			local label = object(`{props.name}Words`)
			label.Text = props.text or ""
			return { frame = object(props.name), label = label, icon = object(`{props.name}Icon`) }
		end,
		bar = function(_parent: any, name: string): any
			return { frame = object(name), room = object(), fill = object(), set = nothing }
		end,
		tween = function(target: any, _channel: string, _info: any, goal: { [string]: any }): any
			local tween: any = { Completed = newSignal(), live = true }
			local folds = target == made.NextGoal
			if folds then
				slides += 1
				sliding += 1
			end
			local function stop(state: any)
				if tween.live then
					tween.live = false
					if folds then
						sliding -= 1
					end
					tween.Completed:Fire(state)
				end
			end
			function tween.Cancel()
				stop(Enum.PlaybackState.Cancelled)
			end
			after(SLIDE, function()
				if tween.live then
					for key, value in goal do
						target[key] = value
					end
					stop(Enum.PlaybackState.Completed)
				end
			end)
			return tween
		end,
	}
	-- Any colour, tween or size the chip asks the theme for.
	local anything: any = setmetatable({}, {
		__index = function(self: any): any
			return self
		end,
	})
	local Theme = setmetatable({ PADDING = 8, Tweens = { slide = {}, close = { Time = 0.12 } } }, {
		__index = function(): any
			return anything
		end,
	})

	local attributes: { [string]: any } = {}
	local cash = newObject("Cash")
	cash.Value = 519
	cash.Changed = newSignal()
	local player: any = {
		AttributeChanged = newSignal(),
		GetAttribute = function(_, name: string): any
			return attributes[name]
		end,
		WaitForChild = function(_, name: string): any
			return if name == "leaderstats" then folder({ Cash = cash }) else newObject(name)
		end,
	}
	local goalDone = newObject("GoalDone")
	goalDone.OnClientEvent = newSignal()

	local watching, pointing = false, false
	local panel: string? = nil
	local panelsChanged = newSignal()
	local opened: { string } = {}
	local paidIn: { any } = {}
	local modules: { [string]: any } = {
		AwardCard = AwardCard,
		BuildCatalog = BuildCatalog,
		CardPictures = CardPictures,
		Format = Format,
		GoalChain = GoalChain,
		GoalFold = GoalFold,
		HeadlinerWords = HeadlinerWords,
		ScreenDodge = ScreenDodge,
		Config = {
			Upgrades = { Cleaner = {} },
			ServiceSounds = {},
			Appeal = { stars = { 250, 450, 750, 1100, 1500 } },
		},
		BuildController = {
			isOpen = function(): boolean
				return false
			end,
			onChanged = nothing,
		},
		CinemaLightController = {
			isWatching = function(): boolean
				return watching
			end,
		},
		HeadlinerController = {
			star = function(): HeadlinerWords.Star
				return {
					name = "Ciak Ciak Pellicano",
					stars = 3,
					status = HeadlinerWords.statusOf(attributes.Headliner),
				}
			end,
		},
		HudController = {
			payIn = function(coins: any)
				table.insert(paidIn, coins)
			end,
			openCard = function(id: string)
				table.insert(opened, id)
			end,
		},
		ToastController = { setTopOffset = nothing, show = nothing, showQuiet = nothing },
		TutorialController = {
			isRunning = function(): boolean
				return false
			end,
			pointsAtGoal = function(): boolean
				return pointing
			end,
		},
		SoundBank = {},
		Kit = Kit,
		NameCard = {},
		Panels = {
			current = function(): string?
				return panel
			end,
			onChanged = function(callback: (open: string?) -> ())
				panelsChanged:Connect(callback)
			end,
		},
		Theme = Theme,
	}
	-- Folders by name; any other name is the module of that name.
	local function modulesIn(): any
		local here: any = {}
		function here.WaitForChild(_, name: string): any
			if name == "Shared" or name == "Logic" or name == "Ui" then
				return here
			elseif name == "Remotes" then
				return folder({ GoalDone = goalDone })
			end
			return name
		end
		here.Parent = here
		return here
	end
	local services: { [string]: any } = {
		GuiService = { ReducedMotionEnabled = reducedMotion == true },
		Players = { LocalPlayer = player },
		ReplicatedStorage = modulesIn(),
		TextChatService = { FindFirstChildOfClass = nothing },
		Workspace = {},
	}
	local controller = luau.load(fs.readFile("src/client/Controllers/GoalController.luau"), {
		debugName = "GoalController",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = { Parent = modulesIn() },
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
				spawn = function(call: () -> ())
					coroutine.resume(coroutine.create(call))
				end,
				wait = function(seconds: number)
					local thread = coroutine.running()
					after(seconds, function()
						coroutine.resume(thread)
					end)
					coroutine.yield()
				end,
			},
			Instance = {
				new = function(_class: string): any
					-- Named after it is made: `made` learns the name then.
					local new = newObject()
					return setmetatable({}, {
						__index = new,
						__newindex = function(self: any, key: string, value: any)
							new[key] = value
							if key == "Name" then
								made[value] = self
							end
						end,
					})
				end,
			},
			Enum = Enum,
			TweenInfo = { new = nothing },
			UDim = roblox.UDim,
			UDim2 = UDim2,
			Vector2 = Vector2,
			warn = error,
		},
	})()
	controller.init()
	controller.start()

	local client = {} :: Client
	client.opened = opened
	client.paidIn = paidIn
	function client.run(seconds: number)
		for _ = 1, math.floor(seconds / FRAME + 0.5) do
			now += FRAME
			local ready = {}
			for index = #due, 1, -1 do
				if due[index].at <= now + 1e-6 then
					table.insert(ready, 1, table.remove(due, index))
				end
			end
			for _, entry in ready do
				(entry :: any).call()
			end
		end
	end
	function client.watch(on: boolean)
		watching = on
	end
	function client.guide(on: boolean)
		pointing = on
	end
	function client.menu(open: boolean)
		panel = if open then "Staff" else nil
		panelsChanged:Fire(panel)
	end
	function client.goal(id: string, progress: number, film: string?)
		for name, value in
			{
				GoalId = id,
				GoalNumber = GoalChain.number(id),
				GoalProgress = progress,
				GoalTarget = GoalChain.byId[id].target or 0,
				GoalCost = 0,
				GoalFilm = film or "",
			} :: { [string]: any }
		do
			attributes[name] = value
			player.AttributeChanged:Fire(name)
		end
	end
	function client.appeal(points: number)
		attributes.CinemaAppeal = points
		player.AttributeChanged:Fire("CinemaAppeal")
	end
	function client.headliner(status: string)
		attributes.Headliner = status
		player.AttributeChanged:Fire("Headliner")
	end
	function client.done(id: string, reward: number)
		goalDone.OnClientEvent:Fire({ id = id, reward = reward })
	end
	function client.tap()
		made.NextGoal.Activated:Fire()
	end
	function client.width(): number
		return made.NextGoal.Size.X.Offset
	end
	function client.middle(): number
		return made.NextGoal.Position.X.Offset
	end
	function client.face(): string
		if not made.NextGoal.Visible then
			return "hidden"
		elseif sliding > 0 then
			assert(not made.Body.Visible, "words on a chip that slides")
			return "sliding"
		end
		local open = client.width() == CHIP
		assert(open or client.width() == ICON, `the chip is {client.width()} px wide`)
		assert(made.Body.Visible == open, "the words don't fit the chip")
		return if open then "open" else "folded"
	end
	function client.header(): string
		return made.Header.Text
	end
	function client.pill(): string?
		return if made.Pill.Visible then made.PillWords.Text else nil
	end
	function client.reward(): string
		return made.RewardWords.Text
	end
	function client.slides(): number
		return slides
	end
	function client.bar(): string
		return made.Bar.Text
	end
	client.goal("cleaner3", 1)
	client.run(1)
	return client
end

-- TESTS -----------------------------------------------------------------------------

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	-- In the room of a film long enough for the chip to be folded.
	local function atTheFilm(reducedMotion: boolean?): Client
		local client = startClient(reducedMotion)
		expect(client.face()).toBe("open")
		client.watch(true)
		client.run(2)
		expect(client.face()).toBe("folded")
		return client
	end

	describe("the goal chip's bar (the real controller)", function()
		it("moves with every decoration while the goal is a star (D-100)", function()
			local client = startClient()
			client.appeal(150)
			client.goal("star1", 0)
			client.run(0.5)
			expect(client.bar()).toBe("150/250 appeal")
			client.appeal(165) -- a $45 plant placed: no goal attribute changes
			client.run(0.5)
			expect(client.bar()).toBe("165/250 appeal")
			client.goal("stars2", 1)
			client.run(0.5)
			expect(client.bar()).toBe("165/450 appeal")
			client.goal("tickets100", 88)
			client.run(0.5)
			expect(client.bar()).toBe("88/100 tickets")
		end)
	end)

	describe("the goal chip at the film (the real controller)", function()
		it("folds to its icon at its right end, and opens after the film", function()
			local client = atTheFilm()
			expect(client.width()).toBe(ICON)
			expect(client.middle()).toBe((CHIP - ICON) // 2)
			expect(client.slides()).toBe(1)
			client.run(30)
			expect(client.face()).toBe("folded")
			client.watch(false)
			client.run(1.5)
			expect(client.face()).toBe("open")
			expect(client.middle()).toBe(0)
			expect(client.slides()).toBe(2)
		end)

		it("stays open for someone who walks through the room", function()
			local client = startClient()
			client.watch(true)
			client.run(0.6)
			client.watch(false)
			client.run(3)
			expect(client.face()).toBe("open")
			expect(client.slides()).toBe(0)
		end)

		it("a tap on the icon shows the goal for a moment; a tap on the goal goes there", function()
			local client = atTheFilm()
			client.tap()
			client.run(0.5)
			expect(client.face()).toBe("open")
			expect(#client.opened).toBe(0)
			client.run(GoalFold.PEEK_SECONDS + GoalFold.FOLD_AFTER + 0.5)
			expect(client.face()).toBe("folded")
			client.tap()
			client.run(0.5)
			client.tap()
			expect(client.opened).toEqual({ "Cleaner" })
		end)

		it("a goal done during the film cheers in full, then the next one shows, then it folds", function()
			local client = atTheFilm()
			client.done("cleaner3", 500)
			-- At once, before a frame passes: the coins fly from the reward's place.
			expect(client.face()).toBe("open")
			expect(client.header()).toBe("Goal done!")
			expect(client.reward()).toBe("+$500")
			expect(#client.paidIn).toBe(1)
			expect(client.paidIn[1].count).toBe(6)
			client.goal("packedshow", 12)
			client.run(2)
			expect(client.face()).toBe("open")
			expect(client.header()).toBe("Goal done!")
			client.run(1)
			expect(client.face()).toBe("open")
			expect(client.header()).toBe("New goal! 21/57")
			client.run(4)
			expect(client.face()).toBe("folded")
			expect(client.header()).toBe("Next goal 21/57")
		end)

		it("cheers in full too when the next goal arrives first and it is just sliding open", function()
			local client = atTheFilm()
			client.goal("packedshow", 12)
			expect(client.face()).toBe("sliding")
			client.done("cleaner3", 500)
			expect(client.face()).toBe("open")
			expect(client.header()).toBe("Goal done!")
			client.run(1)
			expect(client.face()).toBe("open")
		end)

		it("stays open while the guide's last card points at it", function()
			local client = startClient()
			client.guide(true)
			client.watch(true)
			client.run(6)
			expect(client.face()).toBe("open")
			client.guide(false)
			client.run(2)
			expect(client.face()).toBe("folded")
		end)

		it("comes back open after a menu, and folds again", function()
			local client = atTheFilm()
			client.menu(true)
			expect(client.face()).toBe("hidden")
			client.run(5)
			client.menu(false)
			expect(client.face()).toBe("hidden") -- the menu is still on its way out
			client.run(0.25)
			expect(client.face()).toBe("open")
			client.run(2)
			expect(client.face()).toBe("folded")
		end)

		it("never slides with Reduced Motion", function()
			local client = atTheFilm(true)
			client.tap()
			client.run(0.3)
			expect(client.face()).toBe("open")
			expect(client.slides()).toBe(0)
		end)
	end)

	describe("the red tag on the goal chip (the real controller)", function()
		local OF_ALL = `/{#GoalChain.CHAIN}`

		it("says New film on a goal that wins one, and nothing on the others", function()
			local client = startClient()
			expect(client.pill()).toBeNil()
			client.goal("cleaner3", 1, "Zombie Baker")
			client.run(1)
			expect(client.pill()).toBe("New film")
			-- The header gives it room: no NEXT in front of the number.
			expect(client.header()).toBe(`Goal {GoalChain.number("cleaner3")}{OF_ALL}`)
			client.goal("cleaner3", 1)
			client.run(1)
			expect(client.pill()).toBeNil()
			expect(client.header()).toBe(`Next goal {GoalChain.number("cleaner3")}{OF_ALL}`)
		end)

		it("says Pellicano on Earn 3 cinema stars until he comes (D-103)", function()
			local client = startClient()
			client.headliner("away")
			client.run(1)
			expect(client.pill()).toBeNil() -- another goal: nothing of his
			client.goal("stars3", 1)
			client.run(4)
			expect(client.pill()).toBe("Pellicano")
			expect(client.header()).toBe(`Goal {GoalChain.number("stars3")}{OF_ALL}`)
			client.headliner("coming") -- the third star, a moment before the goal is done
			client.run(0.2)
			expect(client.pill()).toBeNil()
			client.headliner("visits")
			client.run(0.2)
			expect(client.pill()).toBeNil()
			expect(client.header()).toBe(`Next goal {GoalChain.number("stars3")}{OF_ALL}`)
		end)

		it("goes while the chip cheers for the goal", function()
			local client = startClient()
			client.goal("stars3", 2)
			client.headliner("away")
			client.run(4)
			expect(client.pill()).toBe("Pellicano")
			client.done("stars3", 1000)
			expect(client.header()).toBe("Goal done!")
			expect(client.pill()).toBeNil()
		end)
	end)
end
