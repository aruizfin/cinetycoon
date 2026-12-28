--!strict
-- Runs the REAL client/Ui/Kit.luau on fake labels: how Kit.write breaks the
-- words of a label into lines, and Kit.oneSize the words of several (D-104).
-- Where a line ends is Logic/TextFit's (tests/TextFit.spec); here: they are
-- written again when the label changes size, no tag of rich text is lost,
-- and it comes to an end (each hears the text that it changes itself).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local TextFit = require("../src/shared/Logic/TextFit")

local Vector2: any = roblox.Vector2

-- FAKES ---------------------------------------------------------------------------

-- A label as Kit.label makes them: letters of 10 to `most` px. A handler
-- runs as soon as what it listens to has changed.
local function newLabel(wide: number, tall: number, most: number): any
	local handlers: { [string]: { () -> () } } = {}
	local attributes: { [string]: any } = {}
	local limit = { MinTextSize = 10, MaxTextSize = most }
	local values: { [string]: any } = { AbsoluteSize = Vector2.new(wide, tall), Text = "", RichText = false }
	local label: any = { limit = limit, changes = 0 }
	function label.IsA(_, class: string): boolean
		return class == "TextLabel" or class == "GuiObject"
	end
	function label.FindFirstChildWhichIsA(_, class: string): any
		return if class == "UITextSizeConstraint" then limit else nil
	end
	function label.GetAttribute(_, name: string): any
		return attributes[name]
	end
	function label.SetAttribute(_, name: string, value: any)
		attributes[name] = value
	end
	function label.GetPropertyChangedSignal(_, name: string): any
		return {
			Connect = function(_, handler: () -> ())
				handlers[name] = handlers[name] or {}
				table.insert(handlers[name], handler)
			end,
		}
	end
	label.Destroying = { Connect = function() end }
	return setmetatable(
		label,
		{
			__index = function(_, name: string): any
				return values[name]
			end,
			__newindex = function(_, name: string, value: any)
				if values[name] == value then
					return
				end
				values[name] = value
				rawset(label, "changes", label.changes + 1)
				for _, handler in handlers[name] or {} do
					handler()
				end
			end,
		} :: any
	)
end

-- The kit, and `later` to run what it put off (task.defer).
local function newKit(): (any, () -> number)
	local waiting: { () -> () } = {}
	-- Whatever else the module reads as it loads: colours, sizes, sounds.
	local anything: any = setmetatable({}, {
		__index = function(self: any): any
			return self
		end,
		__call = function(self: any): any
			return self
		end,
	})
	local place: any = {}
	function place.WaitForChild(_, name: string): any
		return if name == "TextFit" then TextFit else place
	end
	place.Parent = place
	local Kit = luau.load(fs.readFile("src/client/Ui/Kit.luau"), {
		debugName = "Kit",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return if name == "ReplicatedStorage" then place else anything
				end,
			},
			script = place,
			require = function(module: any): any
				return if module == TextFit then TextFit else anything
			end,
			task = {
				defer = function(run: () -> ())
					table.insert(waiting, run)
				end,
			},
		},
	})()
	return Kit,
		function(): number
			local ran = 0
			while #waiting > 0 do
				ran += 1
				assert(ran < 20, "it never comes to an end")
				table.remove(waiting, 1)()
			end
			return ran
		end
end

local FULL = "Your ticket line is full: guests are walking away! Hire a Cashier in the Staff menu."
local HINT = "You can afford a new seat! Press Build and add one."
local PITCH = "Tickets and snacks pay double, offline too."

-- TESTS ---------------------------------------------------------------------------

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function words(text: string): string
		return (string.gsub(text, "\n", " "))
	end

	describe("Kit.write", function()
		it("ends a line where a sentence does", function()
			local Kit = newKit()
			local label = newLabel(420, 48, 22)
			Kit.write(label, HINT)
			expect(label.Text).toBe("You can afford a new seat!\nPress Build and add one.")
			expect(label.limit.MaxTextSize).toBe(22)
		end)

		it("leaves no word alone when there is one sentence", function()
			local Kit = newKit()
			local label = newLabel(240, 40, 16)
			Kit.write(label, PITCH)
			local lines = string.split(label.Text, "\n")
			expect(#lines).toBe(2)
			expect(TextFit.width(lines[2]) > TextFit.width(lines[1]) * 0.6).toBe(true)
			expect(words(label.Text)).toBe(PITCH)
		end)

		it("writes them again when the label changes size, from the whole text", function()
			local Kit = newKit()
			local label = newLabel(300, 48, 22)
			Kit.write(label, HINT)
			local small = label.limit.MaxTextSize
			label.AbsoluteSize = Vector2.new(900, 48)
			expect(label.Text).toBe(HINT) -- all on one line now
			expect(label.limit.MaxTextSize >= small).toBe(true)
			expect(label.limit.MaxTextSize).toBe(22) -- as big as it was made
			label.AbsoluteSize = Vector2.new(300, 48)
			expect(label.limit.MaxTextSize).toBe(small)
			expect(words(label.Text)).toBe(HINT)
		end)

		it("shows the words as they are until the label is on the screen", function()
			local Kit = newKit()
			local label = newLabel(0, 0, 22)
			Kit.write(label, HINT)
			expect(label.Text).toBe(HINT)
			label.AbsoluteSize = Vector2.new(420, 48)
			expect(label.Text).toBe("You can afford a new seat!\nPress Build and add one.")
		end)

		it("does nothing for the words it already shows", function()
			local Kit = newKit()
			local label = newLabel(420, 48, 22)
			Kit.write(label, HINT)
			local before = label.changes
			Kit.write(label, HINT)
			expect(label.changes).toBe(before)
			Kit.write(label, "")
			expect(label.Text).toBe("")
		end)

		it("keeps the colours of rich text, whose tags have spaces too", function()
			local Kit = newKit()
			local label = newLabel(170, 40, 16)
			label.RichText = true
			Kit.write(label, 'Sells 45 » <font color="#3A7A2C">50</font> tickets a minute')
			expect(label.Text).toBe('Sells 45 » <font color="#3A7A2C">50</font>\ntickets a minute')
		end)
	end)

	describe("Kit.oneSize with written words", function()
		it("gives all of them one size, each in its own lines", function()
			local Kit, later = newKit()
			local group = Kit.oneSize()
			local long, short = newLabel(240, 40, 20), newLabel(240, 40, 20)
			Kit.write(long, PITCH)
			Kit.write(short, "Play your music.")
			group(long)
			group(short)
			later()
			expect(long.limit.MaxTextSize).toBe(short.limit.MaxTextSize)
			expect(short.Text).toBe("Play your music.")
			local lines = string.split(long.Text, "\n")
			expect(#lines).toBe(2)
			for _, line in lines do
				expect(TextFit.width(line) * long.limit.MaxTextSize <= 240).toBe(true)
			end
			expect(#lines * long.limit.MaxTextSize <= 40).toBe(true)
			expect(later()).toBe(0) -- and then it is quiet
		end)

		it("breaks what is written later, too", function()
			local Kit, later = newKit()
			local group = Kit.oneSize()
			local label = newLabel(240, 40, 16)
			group(label)
			later()
			Kit.write(label, PITCH)
			later()
			expect(#string.split(label.Text, "\n")).toBe(2)
			label.AbsoluteSize = Vector2.new(600, 40)
			later()
			expect(label.Text).toBe(PITCH)
			expect(label.limit.MaxTextSize).toBe(16)
		end)
	end)

	describe("every text that takes two lines on some screen", function()
		it("has no word alone, whatever the room", function()
			local Kit = newKit()
			for _, text in { FULL, HINT, PITCH, "It's on your Star Wall now!" } do
				for wide = 150, 700, 25 do
					local label = newLabel(wide, 44, 18)
					Kit.write(label, text)
					local lines = string.split(label.Text, "\n")
					local last = lines[#lines]
					if #lines > 1 and label.limit.MaxTextSize > 10 then
						local whole = string.find(last, " ") ~= nil
						if not whole then
							error(`"{last}" alone, {wide} px wide`)
						end
					end
					expect(words(label.Text)).toBe(text)
				end
			end
		end)
	end)
end
