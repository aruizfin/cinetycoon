--!strict
-- Two rules of the look (D-104, docs/14-UI-STYLE.md), checked on the REAL code
-- with fake objects around it:
--   * Green is for money. Build mode's main key is green when it costs
--     something (Place, Buy land), and gold when it is free (Move, Apply).
--   * A long list isn't cut off where its window ends: while there is more of
--     it that way, it slides into a shadow (Ui/Kit.shades).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local BuildHud = require("../src/shared/Logic/BuildHud")

local Vector2: any = roblox.Vector2

-- FAKES ---------------------------------------------------------------------------

-- An instance: plain fields, its children, and handlers that run as soon as
-- what they listen to has changed.
local function newObject(class: string): any
	local children: { any } = {}
	local handlers: { [string]: { () -> () } } = {}
	local values: { [string]: any } = {}
	local object: any = { ClassName = class, children = children }
	function object.IsA(_, wanted: string): boolean
		return wanted == class or wanted == "GuiObject"
	end
	function object.FindFirstChild(_, name: string): any
		for _, child in children do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	function object.GetPropertyChangedSignal(_, name: string): any
		return {
			Connect = function(_, handler: () -> ())
				handlers[name] = handlers[name] or {}
				table.insert(handlers[name], handler)
			end,
		}
	end
	function object.Destroy() end
	object.Activated = { Connect = function() end }
	return setmetatable(
		object,
		{
			__index = function(_, name: string): any
				return values[name]
			end,
			__newindex = function(_, name: string, value: any)
				if name == "Parent" and value ~= nil then
					table.insert(value.children, object)
				end
				values[name] = value
				for _, handler in handlers[name] or {} do
					handler()
				end
			end,
		} :: any
	)
end

-- Whatever a module reads as it loads and this spec doesn't look at.
local anything: any = setmetatable({}, {
	__index = function(self: any): any
		return self
	end,
	__call = function(self: any): any
		return self
	end,
})

-- Loads src/client/Ui/<name>.luau with `modules` for what it requires.
local function load(name: string, modules: { [string]: any }): any
	local place: any = {}
	function place.WaitForChild(_, child: string): any
		return if modules[child] then child else place
	end
	place.Parent = place
	return luau.load(fs.readFile(`src/client/Ui/{name}.luau`), {
		debugName = name,
		environment = {
			game = {
				GetService = function(_, service: string): any
					return if service == "ReplicatedStorage" then place else anything
				end,
			},
			script = place,
			require = function(module: any): any
				return modules[module] or anything
			end,
			Instance = { new = newObject },
			Vector2 = Vector2,
			UDim2 = roblox.UDim2,
			NumberSequence = roblox.NumberSequence,
			Enum = roblox.Enum,
		},
	})()
end

-- Build mode's column of keys on a phone, and the style each key has now.
local function newBar(): (any, { [string]: string })
	local styles: { [string]: string } = {}
	local Kit: any = setmetatable({}, { __index = anything })
	function Kit.button(parent: any, props: any): any
		local button = newObject("TextButton")
		button.Name = props.name
		button.Parent = parent
		return button
	end
	function Kit.styleButton(button: any, style: string)
		styles[button.Name] = style
	end
	function Kit.oneSize(): () -> ()
		return function() end
	end
	local bar = load("ActionBar", { Kit = Kit, BuildHud = BuildHud }).mount(
		newObject("ScreenGui"),
		newObject("Frame"),
		function(): (any, any)
			return { width = 667, height = 317, tap = 44, pad = 8 }, {
				tabs = 56,
				cards = 160,
				body = 168,
				now = 56,
			}
		end,
		function() end
	)
	return bar, styles
end

local function key(id: string, style: string, enabled: boolean?): any
	return { id = id, text = id, style = style, enabled = enabled ~= false, onPress = function() end }
end

-- A list of `long` px in a window of `tall` px, and its two shadows.
local function newList(long: number, tall: number): (any, any, any, (number, number, number) -> ())
	local Kit = load("Kit", {})
	local board, list = newObject("Frame"), newObject("ScrollingFrame")
	list.ScrollBarThickness = 6
	list.CanvasPosition = Vector2.new(0, 0)
	list.AbsoluteCanvasSize = Vector2.new(400, long)
	list.AbsoluteWindowSize = Vector2.new(400, tall)
	local put = Kit.shades(board, list)
	return list, board:FindFirstChild("Over"), board:FindFirstChild("Under"), put
end

-- TESTS -----------------------------------------------------------------------------

return function(t: TestKit.T)
	local expect = t.expect

	t.describe("green is for money", function()
		t.it("build mode's main key is green when it costs something", function()
			local bar, styles = newBar()
			bar.set({ key("cancel", "plain"), key("place", "go") })
			expect(styles.place).toBe("go")
			expect(styles.cancel).toBe("plain")
			bar.set({ key("cancel", "plain"), key("buy", "go") })
			expect(styles.buy).toBe("go")
		end)
		t.it("it is gold, like Done, when it is free", function()
			local bar, styles = newBar()
			bar.set({ key("copy", "plain"), key("move", "go") })
			expect(styles.move).toBe("gold")
			bar.set({ key("back", "plain"), key("apply", "go") })
			expect(styles.apply).toBe("gold")
		end)
		t.it("a key you can't use now is grey, free or not", function()
			local bar, styles = newBar()
			bar.set({ key("back", "plain"), key("apply", "go", false) })
			expect(styles.apply).toBe("disabled")
			bar.set({ key("cancel", "plain"), key("place", "go", false) })
			expect(styles.place).toBe("disabled")
		end)
		t.it("no card has a green key that costs nothing", function()
			for file, words in { AwardController = "Place it", PhotoCard = "Hang it", NameCard = "Save name" } do
				local folder = if file == "AwardController" then "Controllers" else "Ui"
				local source = fs.readFile(`src/client/{folder}/{file}.luau`)
				local from = assert(string.find(source, `text = "{words}"`, 1, true))
				expect(string.match(source, 'style = "(%a+)"', from)).toBe("gold")
			end
		end)
	end)

	t.describe("Kit.shades: a list slides into a shadow where it goes on", function()
		t.it("at its top only the lower one shows", function()
			local _, over, under = newList(500, 200)
			expect(over.Visible).toBe(false)
			expect(under.Visible).toBe(true)
		end)
		t.it("in its middle both show, at its end only the upper one", function()
			local list, over, under = newList(500, 200)
			list.CanvasPosition = Vector2.new(0, 120)
			expect(over.Visible).toBe(true)
			expect(under.Visible).toBe(true)
			list.CanvasPosition = Vector2.new(0, 300)
			expect(over.Visible).toBe(true)
			expect(under.Visible).toBe(false)
		end)
		t.it("a list that fits has none, half a pixel more or less", function()
			local _, over, under = newList(200.5, 200)
			expect(over.Visible).toBe(false)
			expect(under.Visible).toBe(false)
		end)
		t.it("the lower one comes when the list grows, and goes when its window does", function()
			local list, _, under = newList(180, 200)
			expect(under.Visible).toBe(false)
			list.AbsoluteCanvasSize = Vector2.new(400, 320)
			expect(under.Visible).toBe(true)
			list.AbsoluteWindowSize = Vector2.new(400, 340)
			expect(under.Visible).toBe(false)
		end)
		t.it("the more is hidden, the darker it is", function()
			local list, over, under, put = newList(500, 200)
			put(5, 28, 20)
			expect(under.BackgroundTransparency).toBe(0)
			list.CanvasPosition = Vector2.new(0, 5)
			expect(over.BackgroundTransparency).toBe(0.75)
			list.CanvasPosition = Vector2.new(0, 60)
			expect(over.BackgroundTransparency).toBe(0)
			list.CanvasPosition = Vector2.new(0, 290)
			expect(under.BackgroundTransparency).toBe(0.5)
		end)
		t.it("a list that hardly scrolls has hardly any, however hard you pull it", function()
			local list, over, under, put = newList(204, 200)
			put(5, 28, 20)
			list.CanvasPosition = Vector2.new(0, 60)
			expect(over.BackgroundTransparency).toBe(0.8)
			expect(under.Visible).toBe(false)
			list.CanvasPosition = Vector2.new(0, -60)
			expect(over.Visible).toBe(false)
			expect(under.BackgroundTransparency).toBe(0.8)
		end)
		t.it("they lie at the window's ends, off the scroll bar, and let taps through", function()
			local _, over, under, put = newList(500, 200)
			put(5, 28, 20)
			expect(over.Position.Y.Offset).toBe(28)
			expect(over.Size.Y.Offset).toBe(20)
			expect(over.Size.X.Offset).toBe(-(5 + 5 + 6 + 1))
			expect(under.AnchorPoint.Y).toBe(1)
			expect(under.Position.Y.Scale).toBe(1)
			expect(under.Position.Y.Offset).toBe(-5)
			for _, shade in { over, under } do
				expect(shade.Active == true).toBe(false)
			end
		end)
	end)
end
