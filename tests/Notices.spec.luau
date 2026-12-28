--!strict
-- Runs the REAL client/Controllers/ToastController.luau on a fake screen: the
-- notices that stay until they are taken back, such as "Guests can't reach 4
-- seats. Tap to show them." (D-104). What a finger hits is at least 44 px
-- high, however thin the card is that you see. A notice may bring a picture of
-- its own: the camera, for a star that poses (D-103). And it leaves the
-- letters on a menu's sign alone.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local TextFit = require("../src/shared/Logic/TextFit")

local Vector2: any = roblox.Vector2

local WARNING = "Guests can't reach 4 seats. Tap to show them."
local PHOTO = "Take Glu Glu's photo!"
local LINE = 1.364 -- a line of Nunito, per px of its letters

-- FAKES ---------------------------------------------------------------------------

-- An instance: plain fields, its children, and what a label measures.
local function newObject(class: string, wide: number, tall: number): any
	local children: { any } = {}
	local taps: { () -> () } = {}
	local values: { [string]: any } = {
		Text = "",
		TextSize = 14,
		AbsoluteSize = Vector2.new(wide, tall),
		AbsolutePosition = Vector2.new(0, 0),
	}
	local object: any = { ClassName = class, children = children }
	function object.IsA(_, wanted: string): boolean
		return wanted == class
	end
	function object.FindFirstChild(_, name: string): any
		for _, child in children do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	object.WaitForChild = object.FindFirstChild
	function object.FindFirstChildWhichIsA(_, wanted: string): any
		for _, child in children do
			if child:IsA(wanted) then
				return child
			end
		end
		return nil
	end
	function object.GetPropertyChangedSignal(): any
		return { Connect = function() end }
	end
	object.Activated = {
		Connect = function(_, run: () -> ())
			table.insert(taps, run)
		end,
	}
	function object.tap()
		for _, run in taps do
			run()
		end
	end
	function object.Destroy()
		local list = values.Parent.children
		table.remove(list, assert(table.find(list, object)))
	end
	return setmetatable(
		object,
		{
			__index = function(_, name: string): any
				if name == "TextBounds" then
					local lines = string.split(values.Text, "\n")
					local widest = 0
					for _, line in lines do
						widest = math.max(widest, TextFit.width(line) * values.TextSize)
					end
					return Vector2.new(widest, #lines * values.TextSize * LINE)
				end
				return values[name]
			end,
			__newindex = function(_, name: string, value: any)
				values[name] = value
				if name == "Parent" and value ~= nil then
					table.insert(value.children, object)
				end
			end,
		} :: any
	)
end

type Screen = {
	toasts: any, -- the controller
	stack: () -> any, -- what the notices are in
	find: (id: string) -> any, -- a notice's button, nil once it is gone
	menu: (top: number?, bottom: number?) -> (), -- opens one with letters there, or closes it
}

-- A screen of `wide` x `tall` px with nothing on it yet.
local function newScreen(wide: number, tall: number): Screen
	local function new(class: string): any
		return newObject(class, wide * 0.56, tall * 0.5) -- the stack's share of the screen
	end
	local nothing = function() end
	local here: any = { OnClientEvent = { Connect = nothing } }
	function here.IsA(): boolean
		return true
	end
	local modules: { [string]: any } = { TextFit = TextFit }
	function here.WaitForChild(_, name: string): any
		return if modules[name] or name == "Fonts" then name else here
	end
	here.Parent = here
	local gui = new("PlayerGui")
	local services: { [string]: any } = {
		GuiService = { ReducedMotionEnabled = false },
		Players = { LocalPlayer = {
			WaitForChild = function(): any
				return gui
			end,
		} },
		ReplicatedStorage = here,
		TextChatService = {},
	}
	local function load(path: string): any
		return luau.load(fs.readFile(path), {
			debugName = path,
			environment = {
				game = {
					GetService = function(_, name: string): any
						return assert(services[name], `no fake service {name}`)
					end,
				},
				script = here,
				require = function(name: any): any
					return assert(modules[name], `no fake module {name}`)
				end,
				Instance = { new = new },
				task = {
					delay = function(_, run: () -> ())
						run()
					end,
					spawn = nothing,
				},
				TweenInfo = {
					new = function(seconds: number): any
						return { Time = seconds }
					end,
				},
				Enum = roblox.Enum,
				Color3 = roblox.Color3,
				UDim = roblox.UDim,
				UDim2 = roblox.UDim2,
				Vector2 = Vector2,
				Font = roblox.Font,
				ColorSequence = roblox.ColorSequence,
			},
		})()
	end
	modules.Fonts = load("src/shared/Fonts.luau")
	modules.Theme = load("src/client/Ui/Theme.luau")
	modules.Audio, modules.SoundBank = { ui = {} }, {}
	local letters: { any } = {}
	local hear: (name: string?) -> () = nothing
	modules.Panels = {
		onChanged = function(run: (name: string?) -> ())
			hear = run
		end,
		current = function(): string?
			return if #letters > 0 then "Staff" else nil
		end,
		letters = function(): ...any
			return table.unpack(letters)
		end,
	}
	modules.Kit = {
		screenGui = function(): any
			return new("ScreenGui")
		end,
		onHeight = function(_, run: (number) -> ())
			run(tall)
		end,
		icon = function(parent: any, icon: string): any
			local object = new("ImageLabel")
			object.Name, object.icon, object.Parent = "Icon", icon, parent
			return object
		end,
		setIcon = function(object: any, icon: string)
			object.icon = icon
		end,
		plate = nothing,
		paper = nothing,
		pop = nothing,
		press = nothing,
		tween = function(object: any, _, _, goal: { [string]: any })
			for name, value in goal do
				object[name] = value
			end
		end,
		forget = nothing,
	}
	local toasts = load("src/client/Controllers/ToastController.luau")
	local function stack(): any
		return gui.children[1]:FindFirstChild("Stack")
	end
	return {
		toasts = toasts,
		stack = stack,
		find = function(id: string): any
			return stack():FindFirstChild(`Sticky_{id}`)
		end,
		menu = function(top: number?, bottom: number?)
			letters = if top and bottom then { Vector2.new(100, top), Vector2.new(200, bottom) } else {}
			hear(modules.Panels.current())
		end,
	}
end

-- TESTS ---------------------------------------------------------------------------

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("a notice that stays", function()
		for name, size in
			{ ["an iPhone SE"] = { 568, 262 }, ["an iPhone 7"] = { 667, 317 }, ["a PC"] = { 1280, 662 } }
		do
			it(`is as high as a finger needs on {name}, with its card at the top of it`, function()
				local screen = newScreen(size[1], size[2])
				for id, text in { seats = WARNING, photo = PHOTO } do
					screen.toasts.stick(id, text)
					local button = screen.find(id)
					local card = button:FindFirstChild("Card")
					local wide, tall = card.Size.X.Offset, card.Size.Y.Offset
					expect(button.Size.Y.Offset).toBe(math.max(tall, 44))
					expect(button.Size.X.Offset).toBe(wide)
					expect(card.Position.Y.Offset).toBe(tall // 2)
				end
			end)
		end

		it("is only as wide as its words", function()
			local screen = newScreen(1280, 662)
			screen.toasts.stick("seats", WARNING)
			screen.toasts.stick("photo", PHOTO)
			local long, short = screen.find("seats").Size.X.Offset, screen.find("photo").Size.X.Offset
			expect(short < long and long < 0.56 * 1280).toBe(true)
		end)

		it("has its picture for a warning sign, not one more before its words", function()
			local screen = newScreen(1280, 662)
			local function words(): string
				return screen.find("seats"):FindFirstChild("Card"):FindFirstChild("Text").Text
			end
			screen.toasts.stick("seats", `⚠ {WARNING}`)
			expect((string.gsub(words(), "\n", " "))).toBe(WARNING)
			screen.toasts.stick("seats", "⚠ Guests can't reach a seat. Tap to show them.")
			expect((string.gsub(words(), "\n", " "))).toBe("Guests can't reach a seat. Tap to show them.")
		end)

		it("shows its kind's picture, or its own", function()
			local screen = newScreen(667, 317)
			local function picture(id: string): string
				return screen.find(id):FindFirstChild("Card"):FindFirstChild("Icon").icon
			end
			screen.toasts.stick("seats", WARNING, "warning")
			screen.toasts.stick("photo", PHOTO, "rarity", nil, "camera")
			expect(picture("seats")).toBe("bell")
			expect(picture("photo")).toBe("camera")
			screen.toasts.stick("photo", PHOTO, "rarity")
			expect(picture("photo")).toBe("star")
		end)

		it("goes up to the cash when it would cut the letters on a menu's sign", function()
			local screen = newScreen(667, 317)
			screen.toasts.start()
			screen.toasts.stick("photo", PHOTO)
			local usual = screen.stack().Position.Y.Offset
			local low = usual + screen.find("photo"):FindFirstChild("Card").Size.Y.Offset
			local function at(top: number?, bottom: number?): number
				screen.menu(top, bottom)
				return screen.stack().Position.Y.Offset
			end
			expect(at(low - 5, low + 15)).toBe(usual - 6) -- clear of them by a pixel
			expect(at(low + 1, low + 21)).toBe(usual)
			expect(at(low - 5, low + 15)).toBe(usual - 6)
			expect(at()).toBe(usual)
			expect(at(low - 20, low)).toBe(0) -- no higher than the cash's edge
		end)

		it("calls back what it was given last, and goes when it is taken back", function()
			local screen = newScreen(667, 317)
			local called = {}
			for _, name in { "first", "second" } do
				screen.toasts.stick("seats", WARNING, "warning", function()
					table.insert(called, name)
				end)
			end
			screen.find("seats").tap()
			expect(table.concat(called, " ")).toBe("second")
			screen.toasts.unstick("seats")
			expect(screen.find("seats")).toBeNil()
			screen.toasts.unstick("seats") -- gone already: nothing happens
		end)
	end)
end
