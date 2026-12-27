--!strict
local BuildHud = require("../src/shared/Logic/BuildHud")
local TestKit = require("./TestKit")

type Box = BuildHud.Box
type Open = "cards" | "chips" | "paint"

-- The screen the game has on real devices held sideways, in px: the
-- viewport less Roblox's top bar (58 px) and the notch and home bar.
local PHONES = {
	{ name = "iPhone 7", width = 667, height = 317 },
	{ name = "iPhone 14", width = 750, height = 311 },
	{ name = "a short Android", width = 800, height = 302 },
	{ name = "the shortest one", width = 705, height = 280 },
	{ name = "iPhone 16 Pro Max", width = 832, height = 361 },
}
local TABLET = { name = "iPad 9", width = 1080, height = 732 }
local PCS = {
	{ name = "a 720p window", width = 1280, height = 662 },
	{ name = "a short window", width = 1530, height = 549 },
}

local SCREENS = table.clone(PHONES)
table.move({ TABLET, PCS[1], PCS[2] }, 1, 3, #SCREENS + 1, SCREENS)

-- As Theme.tapSize and Theme.PADDING.
local function screenOf(size: { width: number, height: number }): BuildHud.Screen
	return {
		width = size.width,
		height = size.height,
		tap = math.floor(math.clamp(size.height * 0.13, 44, 80)),
		pad = 8,
	}
end

-- What build mode shows: what the drawer is open on or down, how many
-- buttons the action bar has, and whether ▲ HEIGHT ▼ is there.
local STATES: { { name: string, open: Open, down: boolean, buttons: number, height: boolean } } = {
	{ name = "browsing", open = "chips", down = false, buttons = 0, height = false },
	{ name = "browsing upstairs (FLOOR)", open = "chips", down = false, buttons = 1, height = false },
	{ name = "painting", open = "paint", down = false, buttons = 2, height = false },
	{ name = "looking for land to buy", open = "chips", down = true, buttons = 0, height = false },
	{ name = "buying land", open = "chips", down = true, buttons = 2, height = false },
	{ name = "moving a lamp", open = "cards", down = true, buttons = 3, height = true },
	{ name = "placing a wall on a phone", open = "chips", down = true, buttons = 4, height = true },
	{ name = "something selected", open = "cards", down = true, buttons = 4, height = false },
}

-- ▲ the name ▼ between rows `from` and `to`, as Ui/FloorSwitch places it:
-- standing up with the biggest buttons that fit, else lying in `row` or in
-- the middle of the band. Its left edge at `x`, or its right one.
local function switchBox(
	screen: BuildHud.Screen,
	from: number,
	to: number,
	x: number,
	right: boolean,
	row: number?
): Box
	local pad = screen.pad
	local function standing(size: number): number
		return 2 * size + math.floor(size * 0.6) + 2 * pad
	end
	local size = screen.tap
	while size > 44 and standing(size) > to - from do
		size -= 1
	end
	local wide, tall, y = math.floor(size * 1.9), standing(size), 0
	if tall <= to - from then
		y = from + math.floor((to - from - tall) / 2)
	else
		size = if row then screen.tap else math.clamp(to - from, 44, screen.tap)
		wide, tall = 2 * size + math.floor(size * 1.9) + 2 * pad, size
		y = row or from + math.max(0, math.floor((to - from - tall) / 2))
	end
	local left = if right then x - wide else x
	return { x0 = left, y0 = y, x1 = left + wide, y1 = y + tall }
end

local function apart(a: Box, b: Box): boolean
	return a.x1 <= b.x0 or b.x1 <= a.x0 or a.y1 <= b.y0 or b.y1 <= a.y0
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	-- Every box on `screen` in `state`, by name, with the hint line last.
	local function layOut(
		screen: BuildHud.Screen,
		state: { open: Open, down: boolean, buttons: number, height: boolean }
	): { { name: string, box: Box } }
		local drawer = BuildHud.drawer(screen, state.open, state.down)
		local boxes = {
			{ name = "the top bar", box = BuildHud.topBar(screen) },
			{
				name = "the catalog",
				box = {
					x0 = screen.pad,
					y0 = drawer.now,
					x1 = screen.width - screen.pad,
					y1 = screen.height + 200,
				},
			},
		}
		local others: { Box } = {}
		local function add(name: string, box: Box?)
			if box then
				table.insert(boxes, { name = name, box = box })
				table.insert(others, box)
			end
		end
		add("the action bar", BuildHud.actionsBox(screen, drawer, state.buttons))
		local pad = screen.pad
		local under = BuildHud.topBar(screen).y1 + pad
		add("the floor switch", switchBox(screen, under, drawer.cards - pad, pad, false, pad))
		if state.height then
			if BuildHud.columns(screen, drawer) == 2 then
				local from, to = BuildHud.heightBand(screen, drawer)
				add("the height switch", switchBox(screen, from, to, screen.width - pad, true))
			else
				local at = BuildHud.actions(screen, drawer, state.buttons)
				local column = BuildHud.SLOTS * screen.tap + (BuildHud.SLOTS - 1) * pad
				local x = at.right - math.floor(screen.tap * BuildHud.BUTTON_WIDTH) - pad
				add("the height switch", switchBox(screen, at.bottom - column, at.bottom, x, true))
			end
		end
		local tall = math.floor((BuildHud.drawerHeight(screen.height, state.open)) * 0.3) -- as CatalogDrawer asks
		table.insert(boxes, { name = "the hint", box = BuildHud.hint(screen, drawer, tall, others) })
		return boxes
	end

	describe("on every screen", function()
		it("nothing covers anything, in every state", function()
			for _, size in SCREENS do
				local screen = screenOf(size)
				for _, state in STATES do
					local boxes = layOut(screen, state)
					for i, a in boxes do
						for j = i + 1, #boxes do
							local b = boxes[j]
							if not apart(a.box, b.box) then
								error(`{size.name}, {state.name}: {a.name} and {b.name} overlap`)
							end
						end
					end
				end
			end
		end)
		it("everything is on the screen", function()
			for _, size in SCREENS do
				local screen = screenOf(size)
				for _, state in STATES do
					for _, entry in layOut(screen, state) do
						local box = entry.box
						expect(box.x0 >= 0 and box.x1 <= screen.width and box.y0 >= 0).toBe(true)
						expect(box.x1 > box.x0 and box.y1 > box.y0).toBe(true)
					end
				end
			end
		end)
		it("holds at every height from the shortest phone's up, on a narrow one", function()
			for height = 280, 900 do
				local screen = screenOf({ width = 705, height = height })
				for _, state in STATES do
					local boxes = layOut(screen, state)
					for i, a in boxes do
						for j = i + 1, #boxes do
							if not apart(a.box, boxes[j].box) then
								error(`{height} px, {state.name}: {a.name} and {boxes[j].name} overlap`)
							end
						end
					end
				end
			end
		end)
		it("leaves the hint room for a line of readable letters", function()
			for _, phone in PHONES do
				local screen = screenOf(phone)
				for _, state in STATES do
					local boxes = layOut(screen, state)
					local hint = boxes[#boxes].box
					expect(hint.x1 - hint.x0 >= 340).toBe(true) -- "Pick a color or a material, then tap what to paint."
					expect(hint.y1 - hint.y0 >= 14).toBe(true)
				end
			end
		end)
	end)

	describe("columns", function()
		it("is two on phones and one on tablets and PCs", function()
			for index, phone in PHONES do
				local screen = screenOf(phone)
				local columns = BuildHud.columns(screen, BuildHud.drawer(screen, "cards", true))
				expect(columns).toBe(if index == #PHONES then 1 else 2) -- a Pro Max has the height
			end
			for _, size in { TABLET, PCS[1], PCS[2] } do
				local screen = screenOf(size)
				expect(BuildHud.columns(screen, BuildHud.drawer(screen, "cards", true))).toBe(1)
			end
		end)
		it("is the same in every state, so no button changes sides", function()
			for height = 280, 800 do
				local screen = screenOf({ width = 800, height = height })
				local first = BuildHud.columns(screen, BuildHud.drawer(screen, "cards", true))
				for _, state in STATES do
					expect(BuildHud.columns(screen, BuildHud.drawer(screen, state.open, state.down))).toBe(
						first
					)
				end
			end
		end)
	end)

	describe("spot", function()
		it("puts the main action at the bottom right, whatever the count", function()
			for columns = 1, 2 do
				for count = 1, 4 do
					local column, row = BuildHud.spot(count, count, columns)
					expect(column).toBe(0)
					expect(row).toBe(0)
				end
			end
		end)
		it("stacks one column from the bottom up", function()
			local column, row = BuildHud.spot(1, 4, 1)
			expect(column).toBe(0)
			expect(row).toBe(3)
		end)
		it("fills two columns row by row: COPY and SELL over ROTATE and MOVE", function()
			local where = {}
			for index = 1, 4 do
				local column, row = BuildHud.spot(index, 4, 2)
				where[index] = `{column},{row}`
			end
			expect(table.concat(where, " ")).toBe("1,1 0,1 1,0 0,0")
		end)
	end)

	describe("actions", function()
		it("sits a full gap above the catalog on a PC, against the right edge", function()
			local screen = screenOf(PCS[1])
			local drawer = BuildHud.drawer(screen, "cards", true)
			local at = BuildHud.actions(screen, drawer, 4)
			expect(at.right).toBe(screen.width - 8)
			expect(at.bottom).toBe(drawer.now - 8)
		end)
		it("puts FLOOR beside UNDO when it doesn't fit under DONE", function()
			local screen = screenOf(PHONES[4])
			local drawer = BuildHud.drawer(screen, "chips", false)
			local at = BuildHud.actions(screen, drawer, 1)
			local bar = BuildHud.topBar(screen)
			expect(at.right).toBe(bar.x0 - 8)
			expect(at.bottom).toBe(bar.y1)
			-- ...and under DONE where it does.
			local seven = screenOf(PHONES[1])
			local under = BuildHud.actions(seven, BuildHud.drawer(seven, "chips", false), 1)
			expect(under.right).toBe(seven.width - 8)
		end)
	end)

	describe("hint", function()
		local screen = screenOf(PCS[1])
		local drawer = BuildHud.drawer(screen, "cards", true)
		it("is in the middle, 60% of the catalog wide, just above it", function()
			local box = BuildHud.hint(screen, drawer, 40, {})
			expect(box.x1 - box.x0).toBe(math.floor((1280 - 16) * 0.6))
			expect(math.abs((box.x0 + box.x1) / 2 - 640) <= 1).toBe(true)
			expect(box.y1).toBe(drawer.now - 4)
			expect(box.y1 - box.y0).toBe(40)
		end)
		it("moves aside, as wide, before it gets narrower", function()
			local y = drawer.now - 30
			local box = BuildHud.hint(screen, drawer, 40, { { x0 = 8, y0 = y, x1 = 400, y1 = y + 20 } })
			expect(box.x0).toBe(408)
			expect(box.x1 - box.x0).toBe(math.floor((1280 - 16) * 0.6))
			local both = BuildHud.hint(screen, drawer, 40, {
				{ x0 = 8, y0 = y, x1 = 400, y1 = y + 20 },
				{ x0 = 900, y0 = y, x1 = 1272, y1 = y + 20 },
			})
			expect(both.x0).toBe(408)
			expect(both.x1).toBe(892)
		end)
		it("ignores what stands above its rows", function()
			local box = BuildHud.hint(screen, drawer, 40, { { x0 = 8, y0 = 60, x1 = 600, y1 = 100 } })
			expect(math.abs((box.x0 + box.x1) / 2 - 640) <= 1).toBe(true)
		end)
	end)

	describe("drawerState", function()
		it("is open to browse and paint, down to its tabs for the rest", function()
			expect(BuildHud.drawerState("Off", false)).toBe("hidden")
			expect(BuildHud.drawerState("Browse", false)).toBe("open")
			expect(BuildHud.drawerState("Paint", false)).toBe("open")
			for _, mode in { "Place", "Move", "Selected", "Land", "Floor" } do
				expect(BuildHud.drawerState(mode, false)).toBe("tabs")
			end
		end)
		it("stays down while a land goal leads to the price tags, before and after a buy", function()
			expect(BuildHud.drawerState("Browse", true)).toBe("tabs")
			expect(BuildHud.drawerState("Land", true)).toBe("tabs")
			expect(BuildHud.drawerState("Off", true)).toBe("hidden")
		end)
	end)

	describe("drawerHeight", function()
		it("is 30% of the screen inside its limits, more with chips", function()
			expect((BuildHud.drawerHeight(317, "cards"))).toBe(144)
			expect((BuildHud.drawerHeight(317, "chips"))).toBe(200)
			expect((BuildHud.drawerHeight(317, "paint"))).toBe(168)
			expect((BuildHud.drawerHeight(700, "cards"))).toBe(210)
			expect((BuildHud.drawerHeight(1300, "cards"))).toBe(240)
		end)
		it("keeps its tab strip tall enough for 44 px buttons", function()
			for height = 250, 1300, 50 do
				local _, strip = BuildHud.drawerHeight(height, "cards")
				expect(strip >= 56 and strip <= 60).toBe(true)
			end
		end)
	end)
end
