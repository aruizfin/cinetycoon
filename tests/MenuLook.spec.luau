--!strict
-- Three rules of the look (D-104, docs/14-UI-STYLE.md), checked on the REAL
-- code with fake objects around it:
--   * Green is for money. Build mode's main key is green when it costs
--     something (Place, Buy land), and gold when it is free (Move, Apply).
--   * A long list isn't cut off where its window ends: while there is more of
--     it that way, it slides into a shadow (Ui/Kit.scroller).
--   * Its scroll bar is a brass rod, not Roblox's flat grey strip.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local BuildHud = require("../src/shared/Logic/BuildHud")

local Vector2: any = roblox.Vector2
local X, Y = (roblox.Enum :: any).ScrollingDirection.X, (roblox.Enum :: any).ScrollingDirection.Y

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
			UDim = roblox.UDim,
			UDim2 = roblox.UDim2,
			Color3 = roblox.Color3,
			ColorSequence = roblox.ColorSequence,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberSequence = roblox.NumberSequence,
			TweenInfo = { new = function() end },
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

-- A list of `long` px in a window of `room` px, dressed by Kit.scroller, and
-- what that lays over it: a shadow at each end, and the rod.
local function newList(long: number, room: number, direction: any, thick: number?): (any, any)
	local list = newObject("ScrollingFrame")
	list.AnchorPoint = Vector2.new(0, 0)
	list.Position = roblox.UDim2.fromOffset(5, 28)
	list.Size = roblox.UDim2.new(1, -10, 1, -33)
	list.Visible = true
	list.ZIndex = 2
	list.ScrollBarThickness = thick or 8
	list.ScrollingDirection = direction
	list.CanvasPosition = Vector2.new(0, 0)
	list.AbsoluteCanvasSize = if direction == X then Vector2.new(long, 90) else Vector2.new(400, long)
	list.AbsoluteWindowSize = if direction == X then Vector2.new(room, 90) else Vector2.new(400, room)
	list.Parent = newObject("Frame")
	load("Kit", { Theme = load("Theme", {}) }).scroller(list)
	return list, list.Parent:FindFirstChild("Ends")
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

	t.describe("Kit.scroller: a list slides into a shadow where it goes on", function()
		t.it("at its start only the far one shows", function()
			local _, ends = newList(500, 200, Y)
			expect(ends:FindFirstChild("Before").Visible).toBe(false)
			expect(ends:FindFirstChild("After").Visible).toBe(true)
		end)
		t.it("in its middle both show, at its end only the near one", function()
			local list, ends = newList(500, 200, Y)
			local before, after = ends:FindFirstChild("Before"), ends:FindFirstChild("After")
			list.CanvasPosition = Vector2.new(0, 120)
			expect(before.Visible).toBe(true)
			expect(after.Visible).toBe(true)
			list.CanvasPosition = Vector2.new(0, 300)
			expect(before.Visible).toBe(true)
			expect(after.Visible).toBe(false)
		end)
		t.it("a list that fits has none, half a pixel more or less", function()
			local _, ends = newList(200.5, 200, Y)
			expect(ends:FindFirstChild("Before").Visible).toBe(false)
			expect(ends:FindFirstChild("After").Visible).toBe(false)
		end)
		t.it("the far one comes when the list grows, and goes when its window does", function()
			local list, ends = newList(180, 200, Y)
			local after = ends:FindFirstChild("After")
			expect(after.Visible).toBe(false)
			list.AbsoluteCanvasSize = Vector2.new(400, 320)
			expect(after.Visible).toBe(true)
			list.AbsoluteWindowSize = Vector2.new(400, 340)
			expect(after.Visible).toBe(false)
		end)
		t.it("the more is hidden, the darker it is", function()
			local list, ends = newList(500, 200, Y)
			local before, after = ends:FindFirstChild("Before"), ends:FindFirstChild("After")
			expect(after.BackgroundTransparency).toBe(0)
			list.CanvasPosition = Vector2.new(0, 5)
			expect(before.BackgroundTransparency).toBe(0.75)
			list.CanvasPosition = Vector2.new(0, 60)
			expect(before.BackgroundTransparency).toBe(0)
			list.CanvasPosition = Vector2.new(0, 290)
			expect(after.BackgroundTransparency).toBe(0.5)
		end)
		t.it("a list that hardly scrolls has hardly any, however hard you pull it", function()
			local list, ends = newList(204, 200, Y)
			local before, after = ends:FindFirstChild("Before"), ends:FindFirstChild("After")
			list.CanvasPosition = Vector2.new(0, 60)
			expect(before.BackgroundTransparency).toBe(0.8)
			expect(after.Visible).toBe(false)
			list.CanvasPosition = Vector2.new(0, -60)
			expect(before.Visible).toBe(false)
			expect(after.BackgroundTransparency).toBe(0.8)
		end)
		t.it("a row that scrolls sideways has them at its left and right", function()
			local list, ends = newList(900, 600, X, 0)
			local before, after = ends:FindFirstChild("Before"), ends:FindFirstChild("After")
			expect(before.Visible).toBe(false)
			expect(after.Visible).toBe(true)
			expect(after.AnchorPoint.X).toBe(1)
			expect(after.Position.X.Scale).toBe(1)
			expect(after.Size.Y.Scale).toBe(1)
			list.CanvasPosition = Vector2.new(300, 0)
			expect(before.Visible).toBe(true)
			expect(after.Visible).toBe(false)
		end)
		t.it("they lie over the list, go where it goes, and let taps through", function()
			local list, ends = newList(500, 200, Y)
			expect(ends.ZIndex > list.ZIndex).toBe(true)
			expect(ends.Position == list.Position and ends.Size == list.Size).toBe(true)
			list.Position = roblox.UDim2.fromOffset(6, 112)
			list.Size = roblox.UDim2.new(1, -12, 0, 90)
			list.Visible = false
			expect(ends.Position == list.Position and ends.Size == list.Size).toBe(true)
			expect(ends.Visible).toBe(false)
			for _, name in { "Before", "After", "Rod" } do
				expect(ends:FindFirstChild(name).Active == true).toBe(false)
			end
			expect(ends.Active == true).toBe(false)
		end)
	end)

	t.describe("Kit.scroller: its scroll bar is a brass rod", function()
		t.it("it is as long as the part of the list you see, and lies where you are", function()
			local list, ends = newList(800, 200, Y)
			local rod = ends:FindFirstChild("Rod")
			expect(rod.Visible).toBe(true)
			expect(rod.Size.Y.Scale).toBe(0.25)
			expect(rod.Position.Y.Scale).toBe(0)
			list.CanvasPosition = Vector2.new(0, 400)
			expect(rod.Position.Y.Scale).toBe(0.5)
			list.CanvasPosition = Vector2.new(0, 700) -- a finger pulls it 100 px too far
			expect(rod.Position.Y.Scale).toBe(0.75)
		end)
		t.it("Roblox's own lies there unseen: a mouse can still drag it", function()
			local list = newList(800, 200, Y)
			expect(list.ScrollBarImageTransparency).toBe(1)
			expect(list.ScrollBarThickness).toBe(8)
		end)
		t.it("a list that fits has none, and gets one when it grows", function()
			local list, ends = newList(180, 200, Y)
			local rod = ends:FindFirstChild("Rod")
			expect(rod.Visible).toBe(false)
			list.AbsoluteCanvasSize = Vector2.new(400, 400)
			expect(rod.Visible).toBe(true)
			expect(rod.Size.Y.Scale).toBe(0.5)
		end)
		t.it("a row without a scroll bar has none", function()
			local _, ends = newList(900, 600, X, 0)
			expect(ends:FindFirstChild("Rod")).toBe(nil)
		end)
		t.it("every list in the game that scrolls has this look", function()
			local lists = 0
			for _, folder in { "Controllers", "Ui" } do
				for _, file in fs.readDir(`src/client/{folder}`) do
					local source = fs.readFile(`src/client/{folder}/{file}`)
					local _, made = string.gsub(source, 'Instance%.new%("ScrollingFrame"%)', "")
					local _, dressed = string.gsub(source, "\n\t+Kit%.scroller%(", "")
					expect(`{file} {dressed}`).toBe(`{file} {made}`)
					lists += made
				end
			end
			expect(lists >= 4).toBe(true)
		end)
	end)
end
