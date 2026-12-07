--!strict
-- UpgradesPanel: the Upgrades and Staff menus (D-041, docs/19-MENUS.md;
-- docs/05-UI.md section 6), the way Restaurant Tycoon 3 and Retail Tycoon 2
-- split them: Upgrades is what you sell, Staff is who works for you.
--
--   * UPGRADES: TICKETS (the ticket booth's price, a tall card: every guest
--     pays it) beside the SNACK MENU (a card per snack: add it, then raise
--     its price, D-032). On a narrow screen one grid, the ticket card first.
--   * STAFF: YOUR TEAM, a card per staff member (hire, then train, D-022),
--     each with a live line about where they work ("Booth: 7 waiting").
--   * On a short screen (a phone held sideways) both menus show rows
--     instead of cards, so every row's button is in view (PR 41's Studio
--     test: a 168 px card under the header left the buttons below the fold).
--
-- Cards keep their place (no re-sorting when you buy). What a card says
-- comes from Logic/UpgradeRows and where it goes from Logic/MenuLayout
-- (both unit tested); Ui/UpgradeCards draws it.
--
-- A press sends RequestUpgrade(id), the same request as before: the server
-- checks the price and the cash and decides. The button shows "..." for up
-- to 3 s while it waits, and pops when the level goes up.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Economy = require(Logic:WaitForChild("Economy"))
local Format = require(Logic:WaitForChild("Format"))
local MenuLayout = require(Logic:WaitForChild("MenuLayout"))
local SnackOrders = require(Logic:WaitForChild("SnackOrders"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))
local UpgradeRows = require(Logic:WaitForChild("UpgradeRows"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local UpgradeCards = require(Ui:WaitForChild("UpgradeCards"))

local player = Players.LocalPlayer

local UpgradesPanel = {}

local WAIT_SECONDS = 3
local STATUS_SECONDS = 0.5 -- how often an open Staff menu reads its live lines
local TICKET_NOTE = "Every guest pays"
local SCREEN_TAG = "CinemaScreen"
local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"

export type Options = {
	upgrades: Kit.Panel,
	staff: Kit.Panel,
	toast: (text: string, kind: string) -> (),
	onTooExpensive: () -> (), -- shakes the cash pill
	onAffordable: (upgrades: boolean, staff: boolean) -> (), -- the red dots on the rail
}

-- The menu item an upgrade puts on the menu (D-032), by upgrade id.
local SNACKS: { [string]: SnackOrders.Item } = {}
for _, item in Config.SnackMenu.items do
	SNACKS[item.upgrade] = item
end

local DEFS: { UpgradeRows.Def } = {}
for id, def in Config.Upgrades do
	local section: UpgradeRows.Section = if def.category == "Staff"
		then "Staff"
		elseif def.category == "Menu" then "Menu"
		else "Counters"
	local snack = SNACKS[id]
	table.insert(DEFS, {
		id = id,
		displayName = def.displayName,
		order = def.order,
		section = section,
		maxLevel = def.maxLevel,
		starter = snack ~= nil and snack.starter == true,
	})
end
table.sort(DEFS, function(a: UpgradeRows.Def, b: UpgradeRows.Def): boolean
	if a.order ~= b.order then
		return a.order < b.order
	end
	return a.id < b.id
end)

-- The ids of one section, in the menu's order.
local function idsIn(sections: { UpgradeRows.Section }): { string }
	local ids: { string } = {}
	for _, def in DEFS do
		if table.find(sections, def.section) then
			table.insert(ids, def.id)
		end
	end
	return ids
end

-- The tall ticket card is the first counter; the grid holds any other
-- counters, then the snacks.
-- Which sections each menu shows (and counts for its rail button's red dot).
local UPGRADE_SECTIONS: { UpgradeRows.Section } = { "Counters", "Menu" }
local STAFF_SECTIONS: { UpgradeRows.Section } = { "Staff" }
local COUNTER_SECTION: { UpgradeRows.Section } = { "Counters" }
local MENU_SECTION: { UpgradeRows.Section } = { "Menu" }

local COUNTER_IDS = idsIn(COUNTER_SECTION)
local HERO_ID = COUNTER_IDS[1]
local GRID_IDS: { string } = table.clone(COUNTER_IDS)
table.remove(GRID_IDS, 1)
for _, id in idsIn(MENU_SECTION) do
	table.insert(GRID_IDS, id)
end
local STAFF_IDS = idsIn(STAFF_SECTIONS)

-- "18%": a share of guests, rounded.
local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

local DEPS: UpgradeRows.Deps = {
	cost = function(id: string, level: number): number?
		local def = Config.Upgrades[id]
		return if def then Economy.upgradeCost(level, def) else nil
	end,
	rate = function(id: string, level: number): number
		local def = Config.Upgrades[id]
		return if def then StaffWork.rate(def, level) else 0
	end,
	salePrice = function(id: string, level: number): number?
		if id == "TicketBooth" then
			return Economy.salePrice(level, {
				basePrice = Config.TICKET_BASE_PRICE,
				pricePerLevel = Config.TICKET_PRICE_PER_LEVEL,
			})
		end
		local snack = SNACKS[id]
		return if snack then SnackOrders.price(snack, level) else nil
	end,
	money = Format.price,
	-- What adding a snack brings: its price, and how many guests want it.
	pitch = function(id: string): UpgradeRows.Pitch?
		local snack = SNACKS[id]
		if snack == nil then
			return nil
		end
		local price = Format.price(SnackOrders.price(snack, SnackOrders.firstLevel(snack)) or snack.basePrice)
		local menu = Config.SnackMenu
		if snack.craving <= 0 then
			return { price = price, note = `{percent(menu.drinkAddOn)} of orders add one` }
		end
		local share = SnackOrders.cravingShare(menu, snack) * menu.hungryShare
		return { price = price, note = `{percent(share)} of guests want one` }
	end,
}

local function getCash(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	return if value and value:IsA("NumberValue") then value.Value else 0
end

local function levels(): { [string]: number }
	local result: { [string]: number } = {}
	for id in Config.Upgrades do
		local level = player:GetAttribute(`Upgrade_{id}`)
		result[id] = if type(level) == "number" then level else 0
	end
	return result
end

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function ownerUserIdOf(instance: Instance): number?
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			local owner = current:GetAttribute(OWNER_ATTRIBUTE)
			return if type(owner) == "number" then owner else nil
		end
		current = current.Parent
	end
	return nil
end

-- Seats with trash in your cinema: the screens' SeatsToClean (Shows).
local function seatsToClean(): number
	local total = 0
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		if ownerUserIdOf(screen) == player.UserId then
			local count = screen:GetAttribute("SeatsToClean")
			if type(count) == "number" then
				total += count
			end
		end
	end
	return total
end

-- What each staff card's live line counts.
local STATUS_COUNTS: { [string]: () -> number } = {
	Cashier = function(): number
		return numberAttribute("GuestsWaiting")
	end,
	SnackWorker = function(): number
		return numberAttribute("SnackOrders")
	end,
	Cleaner = seatsToClean,
}

-- A section header: a gold title and a line under it.
type Header = { frame: Frame, title: TextLabel, line: TextLabel }

local function makeHeader(parent: Instance, name: string, title: string): Header
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local titleLabel = Kit.label(frame, {
		name = "Title",
		text = title,
		size = UDim2.fromScale(1, 0.56),
		color = Theme.Colors.heading,
		align = Enum.TextXAlignment.Left,
		maxText = 30,
		stroke = true,
		font = "title",
	})
	local line = Kit.label(frame, {
		name = "Line",
		size = UDim2.fromScale(1, 0.36),
		position = UDim2.fromScale(0, 0.6),
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Left,
		minText = 10,
		maxText = 20,
	})
	return { frame = frame, title = titleLabel, line = line }
end

local function placeHeader(header: Header, rect: MenuLayout.Rect)
	header.frame.Position = UDim2.fromOffset(rect.x, rect.y)
	header.frame.Size = UDim2.fromOffset(rect.w, rect.h - 6)
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- The frame in a panel's scrolling body that holds its headers and cards
-- (placed in px by MenuLayout; its height sets how far the body scrolls).
local function makeContent(panel: Kit.Panel): Frame
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 0)
	content.LayoutOrder = 1
	content.Parent = panel.body
	return content
end

-- The room a panel's body gives its content, in px: its size less its
-- padding. The opening bounce (a UIScale on the panel) shrinks AbsoluteSize
-- while it plays, so this divides it back out.
local function bodySize(panel: Kit.Panel): (number, number)
	local scale = panel.root:FindFirstChildOfClass("UIScale")
	local factor = if scale and scale.Scale > 0 then scale.Scale else 1
	local size = panel.body.AbsoluteSize / factor
	local padding = panel.body:FindFirstChildOfClass("UIPadding")
	local padX = if padding then padding.PaddingLeft.Offset + padding.PaddingRight.Offset else 0
	local padY = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
	return math.floor(size.X + 0.5) - padX, math.floor(size.Y + 0.5) - padY
end

-- Calls `layout(width, height)` with the body's room now and whenever it
-- changes by more than a pixel.
local function onBodySize(panel: Kit.Panel, layout: (width: number, height: number) -> ())
	local lastWidth, lastHeight = -10, -10
	local function check()
		local width, height = bodySize(panel)
		if width <= 0 or height <= 0 then
			return
		end
		if math.abs(width - lastWidth) <= 1 and math.abs(height - lastHeight) <= 1 then
			return
		end
		lastWidth, lastHeight = width, height
		layout(width, height)
	end
	panel.body:GetPropertyChangedSignal("AbsoluteSize"):Connect(check)
	check()
end

-- Builds both menus and keeps them current. Returns `refresh`.
function UpgradesPanel.mount(options: Options): () -> ()
	local requestUpgrade =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestUpgrade") :: RemoteEvent
	local cards: { [string]: UpgradeCards.Card } = {}
	local current: { [string]: UpgradeRows.Row } = {}
	local waiting: { [string]: number } = {} -- id -> when the request went out
	local counts: { [string]: number } = {} -- the staff cards' live numbers
	local lastUpgrades: boolean? = nil
	local lastStaff: boolean? = nil
	local mode: MenuLayout.UpgradesMode = "hero"

	local upgradesContent = makeContent(options.upgrades)
	local staffContent = makeContent(options.staff)
	local ticketsHeader = makeHeader(upgradesContent, "TicketsHeader", "TICKETS")
	ticketsHeader.line.Text = "What every guest pays"
	local snacksHeader = makeHeader(upgradesContent, "SnacksHeader", "SNACK MENU")
	local teamHeader = makeHeader(staffContent, "TeamHeader", "YOUR TEAM")

	local refresh: () -> ()

	local function onPressed(id: string)
		local row = current[id]
		if row == nil or row.verb == "MAX" or waiting[id] then
			return
		end
		local price = row.price
		if not row.affordable and price then
			options.onTooExpensive()
			options.toast(`You need {Format.price(price - getCash())} more for that.`, "error")
			return
		end
		local stamp = os.clock()
		waiting[id] = stamp
		requestUpgrade:FireServer(id) -- a request: the server decides
		refresh()
		task.delay(WAIT_SECONDS, function()
			if waiting[id] == stamp then
				waiting[id] = nil -- no answer (or a no): show the card as it is
				refresh()
			end
		end)
	end

	for _, def in DEFS do
		local content = if def.section == "Staff" then staffContent else upgradesContent
		cards[def.id] = UpgradeCards.new(content, def.id, def.maxLevel, function()
			onPressed(def.id)
		end)
	end

	-- Draws every card of a menu that is open, the headers and the red dots.
	refresh = function()
		local owned = levels()
		local rows = UpgradeRows.build(DEFS, owned, getCash(), DEPS)
		local upgradesOpen = options.upgrades.root.Visible
		local staffOpen = options.staff.root.Visible
		for _, row in rows do
			current[row.id] = row
			local card = cards[row.id]
			local staff = row.section == "Staff"
			if card and (if staff then staffOpen else upgradesOpen) then
				card.draw(row, {
					waiting = waiting[row.id] ~= nil,
					note = if row.section == "Counters" then TICKET_NOTE else nil,
					status = if staff then UpgradeRows.staffStatus(row.id, counts[row.id] or 0) else nil,
				})
			end
		end
		if upgradesOpen then
			local share = percent(SnackOrders.buyShare(Config.SnackMenu, owned))
			setText(snacksHeader.title, if mode == "hero" then "SNACK MENU" else "TICKETS AND SNACKS")
			setText(snacksHeader.line, `{share} of your guests buy a snack`)
		end
		if staffOpen then
			local hired, total = UpgradeRows.hired(rows)
			setText(teamHeader.line, `Staff work your counters for you · {hired} of {total} hired`)
		end
		local upgrades = UpgradeRows.anyAffordable(rows, UPGRADE_SECTIONS)
		local staff = UpgradeRows.anyAffordable(rows, STAFF_SECTIONS)
		if upgrades ~= lastUpgrades or staff ~= lastStaff then
			lastUpgrades, lastStaff = upgrades, staff
			options.onAffordable(upgrades, staff)
		end
	end

	onBodySize(options.upgrades, function(width: number, height: number)
		local layout = MenuLayout.upgrades(width, height, #GRID_IDS)
		mode = layout.mode
		local tickets = layout.ticketsHeader
		ticketsHeader.frame.Visible = tickets ~= nil
		if tickets then
			placeHeader(ticketsHeader, tickets)
		end
		placeHeader(snacksHeader, layout.snacksHeader)
		local kind: UpgradeCards.Kind = if layout.mode == "rows" then "row" else "small"
		if HERO_ID then
			cards[HERO_ID].place(layout.ticket, if layout.mode == "hero" then "hero" else kind)
		end
		for index, id in GRID_IDS do
			cards[id].place(layout.snacks[index], kind)
		end
		upgradesContent.Size = UDim2.new(1, 0, 0, layout.height)
		refresh()
	end)
	onBodySize(options.staff, function(width: number, height: number)
		local layout = MenuLayout.staff(width, height, #STAFF_IDS)
		placeHeader(teamHeader, layout.header)
		local kind: UpgradeCards.Kind = if layout.mode == "rows" then "staffRow" else "staff"
		for index, id in STAFF_IDS do
			cards[id].place(layout.cards[index], kind)
		end
		staffContent.Size = UDim2.new(1, 0, 0, layout.height)
		refresh() -- a row and a card word the numbers differently
	end)

	-- The staff cards' live lines. True if a number changed.
	local function readCounts(): boolean
		local changed = false
		for id, count in STATUS_COUNTS do
			local value = count()
			if counts[id] ~= value then
				counts[id] = value
				changed = true
			end
		end
		return changed
	end

	-- A menu draws its cards when it opens (closed menus skip the redraw).
	for _, panel in { options.upgrades, options.staff } do
		panel.root:GetPropertyChangedSignal("Visible"):Connect(function()
			if panel.root.Visible then
				if panel == options.staff then
					readCounts()
				end
				refresh()
			end
		end)
	end

	-- While the Staff menu is open, its live lines follow the cinema.
	task.spawn(function()
		while true do -- the menus live as long as the player (ResetOnSpawn off)
			if options.staff.root.Visible then
				local ok, err = pcall(function()
					if readCounts() then
						refresh()
					end
				end)
				if not ok then
					warn(`Staff menu: {err}`)
				end
			end
			task.wait(STATUS_SECONDS)
		end
	end)

	player.AttributeChanged:Connect(function(attribute: string)
		local id = string.match(attribute, "^Upgrade_(.+)$")
		if id == nil or Config.Upgrades[id] == nil then
			return
		end
		local card = cards[id]
		if waiting[id] and card then
			waiting[id] = nil
			Kit.pop(card.button, 1.15)
			local level = player:GetAttribute(attribute)
			local def = Config.Upgrades[id]
			local snack = SNACKS[id]
			if def.category == "Staff" and level == 1 then
				options.toast(`{def.displayName} hired!`, "success")
			elseif snack and not snack.starter and level == 1 then
				options.toast(`{snack.name} added to the menu!`, "success")
			end
		end
		refresh()
	end)
	task.spawn(function()
		local leaderstats = player:WaitForChild("leaderstats")
		local cash = leaderstats:WaitForChild("Cash")
		if cash:IsA("NumberValue") then
			cash.Changed:Connect(function()
				refresh()
			end)
		end
		refresh()
	end)

	refresh()
	return refresh
end

return UpgradesPanel
