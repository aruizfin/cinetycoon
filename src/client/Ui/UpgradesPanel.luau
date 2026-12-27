--!strict
-- UpgradesPanel: the Upgrades and Staff menus (D-041, docs/19-MENUS.md;
-- docs/05-UI.md section 6), the way Restaurant Tycoon 3 and Retail Tycoon 2
-- split them: Upgrades is what you sell, Staff is who works for you.
--
--   * UPGRADES: TICKETS (the ticket booth's price, a tall card: every guest
--     pays it) beside the SNACK MENU (a card per snack: add it, then raise
--     its price, D-032). On a narrow screen one grid, the ticket card first.
--   * STAFF: YOUR TEAM, a card per person (hire, then train, D-022): their
--     face, name and job, and what they say about their work ("7 in line!
--     Train me!", Logic/StaffTalk; D-101). A tap on them in the cinema opens
--     their card (StaffController).
--   * On a short screen (a phone held sideways) both menus show rows
--     instead of cards, so every row's button is in view (PR 41's Studio
--     test: a 168 px card under the header left the buttons below the fold).
--   * On a short PC window, where two rows of cards are taller than the
--     usual board, the Upgrades board grows to fit them (Kit's panel fit).
--
-- Cards keep their place (no re-sorting when you buy). What a card says
-- comes from Logic/UpgradeRows and where it goes from Logic/MenuLayout
-- (both unit tested); Ui/UpgradeCards draws it.
--
-- A press sends RequestUpgrade(id), the same request as before: the server
-- checks the price and the cash and decides. The button shows "..." for up
-- to 3 s while it waits, and pops when the level goes up. Holding the
-- button buys level after level (Logic/HoldToBuy: each next request waits
-- for the server's answer to the last), until you let go, can't afford the
-- next one, reach MAX or have spent half your cash (a toast says so; a new
-- press goes on). A mouse that slides off the button stops buying
-- until it is back on it; a finger that slides is scrolling, and ends the
-- hold. The release of a hold that bought is not a tap.
--
-- `focus(id)` scrolls a card into view and lights it up in gold: a
-- counter's "7 waiting" bubble opens Staff that way (HudController).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Economy = require(Logic:WaitForChild("Economy"))
local Format = require(Logic:WaitForChild("Format"))
local HoldToBuy = require(Logic:WaitForChild("HoldToBuy"))
local MenuLayout = require(Logic:WaitForChild("MenuLayout"))
local SnackOrders = require(Logic:WaitForChild("SnackOrders"))
local StaffOutfit = require(Shared:WaitForChild("StaffOutfit"))
local StaffTalk = require(Logic:WaitForChild("StaffTalk"))
local StaffTeam = require(Logic:WaitForChild("StaffTeam"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))
local UpgradeRows = require(Logic:WaitForChild("UpgradeRows"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local UpgradeCards = require(Ui:WaitForChild("UpgradeCards"))
local SoundBank = require(Ui.Parent:WaitForChild("SoundBank"))

local player = Players.LocalPlayer

local UpgradesPanel = {}

local WAIT_SECONDS = 3
local BUY_PITCH = 0.04 -- a buy's pitch moves up to this much either way: holding BUY doesn't drone
local RELEASE_SECONDS = 0.5 -- a hold's release and its button's tap come this close together
local STATUS_SECONDS = 0.5 -- how often an open Staff menu reads what waits
local HALF_SPENT_TEXT = "Holding stops at half your cash. Press again to go on."
local TICKET_NOTE = "Every guest pays"

export type Options = {
	upgrades: Kit.Panel,
	staff: Kit.Panel,
	toast: (text: string, kind: string) -> (),
	onTooExpensive: () -> (), -- shakes the cash pill
	onAffordable: (upgrades: boolean, staff: boolean) -> (), -- the red dots on the rail
}

-- What mount gives back.
export type Menus = {
	refresh: () -> (), -- redraws the open menu's cards
	focus: (id: string) -> (), -- scrolls a card into view and lights it up
}

-- A card's button being held: the press that holds it, how many requests the
-- hold has sent and what they cost, and your cash when you pressed.
type Hold = { input: InputObject, from: Vector3, sent: number, spent: number, cash: number }

-- Whether the press is still down: the mouse button, or the finger still on
-- the screen (a touch's state moves to End or Cancel when it lifts) and
-- close to where it pressed (one that slides is scrolling the menu).
local function stillHeld(hold: Hold): boolean
	local input = hold.input
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	end
	local state = input.UserInputState
	local down = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
	return down and (input.Position - hold.from).Magnitude <= HoldToBuy.SLOP
end

-- Whether a mouse hold's pointer is on its button (a finger's slide is
-- stillHeld's business). Off it, the hold buys nothing until it is back.
local function pointerOn(hold: Hold, button: GuiObject): boolean
	if hold.input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return true
	end
	local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	local corner, size = button.AbsolutePosition, button.AbsoluteSize
	return HoldToBuy.inside(at.X, at.Y, corner.X, corner.Y, size.X, size.Y)
end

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

local function touching(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Your team by place (StaffTeam): always the same people for you.
local TEAM = StaffTeam.team(player.UserId)

-- How much work waits for the worker at place `id`.
local function waitingFor(id: string): number
	local member = StaffTeam.member(id)
	local attribute = if member then StaffTalk.COUNTS[member.role] else nil
	return if attribute then numberAttribute(attribute) else 0
end

-- What stops them now, as the server says it (StaffTalk.STOP).
local function stopFor(id: string): unknown
	local member = StaffTeam.member(id)
	local attribute = if member then StaffTalk.STOP[member.role] else nil
	return if attribute then player:GetAttribute(attribute) else nil
end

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

-- A panel's body padding in px: across, and top plus bottom.
local function bodyPadding(panel: Kit.Panel): (number, number)
	local padding = panel.body:FindFirstChildOfClass("UIPadding")
	local padX = if padding then padding.PaddingLeft.Offset + padding.PaddingRight.Offset else 0
	local padY = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
	return padX, padY
end

-- The room a panel's body gives its content, in px: its size less its
-- padding. The opening bounce (a UIScale on the panel) shrinks AbsoluteSize
-- while it plays, so this divides it back out.
-- Whole pixels, rounded down: cards half a pixel taller than the body gave a
-- menu a scroll bar with nothing to scroll to (PR 114's Studio test).
local function bodySize(panel: Kit.Panel): (number, number)
	local scale = panel.root:FindFirstChildOfClass("UIScale")
	local factor = if scale and scale.Scale > 0 then scale.Scale else 1
	local size = panel.body.AbsoluteSize / factor
	local padX, padY = bodyPadding(panel)
	return math.floor(size.X + 0.05) - padX, math.floor(size.Y + 0.05) - padY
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

-- Builds both menus and keeps them current.
function UpgradesPanel.mount(options: Options): Menus
	local requestUpgrade =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestUpgrade") :: RemoteEvent
	local cards: { [string]: UpgradeCards.Card } = {}
	local current: { [string]: UpgradeRows.Row } = {}
	local waiting: { [string]: number } = {} -- id -> when the request went out
	local holds: { [string]: Hold } = {} -- buttons held down now
	local released: { [string]: number } = {} -- id -> when a hold that sent something let go
	local placed: { [string]: MenuLayout.Rect } = {} -- where each card is, in its menu's content
	local counts: { [string]: number } = {} -- how much waits for each worker
	local stops: { [string]: StaffTalk.Stop? } = {} -- what stops each one now
	local thanks: { [string]: string } = {} -- what someone just hired or trained says for a moment
	local staffRows = false -- the Staff menu shows rows: fewer words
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

	local function menuOf(id: string): Kit.Panel
		local def = Config.Upgrades[id]
		return if def and def.category == "Staff" then options.staff else options.upgrades
	end

	-- A tap on a card's button, unless it is the release of a hold that bought.
	local function onTapped(id: string)
		local hold = holds[id]
		if hold and hold.sent > 0 then
			holds[id] = nil
			return
		end
		local letGo = released[id]
		released[id] = nil
		if letGo and os.clock() - letGo < RELEASE_SECONDS then
			return
		end
		onPressed(id)
	end

	-- A hold ends: the button's next tap is its release, not a new buy.
	local function endHold(id: string, hold: Hold)
		if holds[id] == hold then
			holds[id] = nil
			if hold.sent > 0 then
				released[id] = os.clock()
			end
		end
	end

	-- Held for HoldToBuy.FIRST_DELAY: buy, wait for the answer and the gap,
	-- buy again, while the button is held and the next level can be bought.
	local function startHold(id: string, input: InputObject)
		local hold: Hold = { input = input, from = input.Position, sent = 0, spent = 0, cash = getCash() }
		holds[id] = hold
		task.delay(HoldToBuy.FIRST_DELAY, function()
			while holds[id] == hold do
				if not stillHeld(hold) then
					endHold(id, hold) -- let go, and no InputEnded reached us
					return
				end
				local card = cards[id]
				if card and not pointerOn(hold, card.button) then
					task.wait(0.1) -- the mouse slid off the button: no buys until it is back on
					continue
				end
				local row = current[id]
				local price = if row then row.price or 0 else 0
				local can = row ~= nil
					and HoldToBuy.canRepeat(row.affordable, row.verb == "MAX", menuOf(id).root.Visible)
				local within = HoldToBuy.withinShare(hold.cash, hold.spent, hold.sent, price)
				if can and not within then
					options.toast(HALF_SPENT_TEXT, "info")
				end
				if not can or not within then
					-- Nothing more to buy: wait for the release, so it isn't a tap.
					while holds[id] == hold and stillHeld(hold) do
						task.wait(0.1)
					end
					endHold(id, hold)
					return
				end
				if waiting[id] == nil then
					hold.sent += 1
					hold.spent += price
					onPressed(id)
				end
				local asked = os.clock()
				while waiting[id] ~= nil and holds[id] == hold and os.clock() - asked < WAIT_SECONDS do
					task.wait()
				end
				task.wait(HoldToBuy.gap(math.max(hold.sent, 1)))
			end
		end)
	end

	-- A press ends (wherever the pointer is by then): its hold ends.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local mouse = input.UserInputType == Enum.UserInputType.MouseButton1
		for id, hold in holds do
			if
				hold.input == input or (mouse and hold.input.UserInputType == Enum.UserInputType.MouseButton1)
			then
				endHold(id, hold)
			end
		end
	end)

	for _, def in DEFS do
		local content = if def.section == "Staff" then staffContent else upgradesContent
		local card = UpgradeCards.new(content, def.id, def.maxLevel, def.section == "Staff", function()
			onTapped(def.id)
		end)
		card.button.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				startHold(def.id, input)
			end
		end)
		cards[def.id] = card
	end

	-- Scrolls `id`'s card into view in its menu (a row on a phone can sit
	-- below the fold) and lights it up.
	local function focus(id: string)
		local card = cards[id]
		if card == nil then
			return
		end
		local rect = placed[id]
		if rect then
			local panel = menuOf(id)
			local body = panel.body
			local scale = panel.root:FindFirstChildOfClass("UIScale")
			local factor = if scale and scale.Scale > 0 then scale.Scale else 1
			local padding = body:FindFirstChildOfClass("UIPadding")
			local top = rect.y + (if padding then padding.PaddingTop.Offset else 0)
			local window = body.AbsoluteWindowSize.Y / factor
			local most = math.max(0, body.AbsoluteCanvasSize.Y / factor - window)
			local view = body.CanvasPosition.Y
			if top < view or top + rect.h > view + window then
				body.CanvasPosition = Vector2.new(0, math.clamp(top - MenuLayout.ROW_GAP, 0, most))
			end
		end
		card.spotlight()
	end

	-- What the worker on `row`'s card says now.
	local function saysOf(row: UpgradeRows.Row): StaffTalk.Line?
		local word = thanks[row.id]
		if word then
			return { text = word, mood = "good" }
		end
		local member = StaffTeam.member(row.id)
		if member == nil then
			return nil
		end
		local rate = DEPS.rate(row.id, row.level)
		local stop = stops[row.id]
		local why = if stop then stop.why else nil
		return StaffTalk.line(member.role, counts[row.id] or 0, rate, row.verb == "MAX", staffRows, why)
	end

	-- Their face on the card: glad as they thank you, worried when they work
	-- for you and it is too much.
	local function faceOf(row: UpgradeRows.Row, says: StaffTalk.Line?): StaffOutfit.Mood
		if thanks[row.id] then
			return "glad"
		end
		return if says and says.mood == "busy" and row.level > 0 then "sad" else "happy"
	end

	-- They say `word` for a moment, and wave (`new`: just hired) or cheer.
	local function thank(id: string, word: string, new: boolean)
		thanks[id] = word
		local card = cards[id]
		local portrait = if card then card.portrait else nil
		if portrait and new then
			portrait.greet()
		elseif portrait then
			portrait.cheer()
		end
		task.delay(StaffTalk.THANKS_SECONDS, function()
			if thanks[id] == word then
				thanks[id] = nil
				refresh()
			end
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
				local hold = holds[row.id]
				local says = if staff then saysOf(row) else nil
				card.draw(row, {
					-- A hold's own requests don't flash "...": each level pops instead.
					waiting = waiting[row.id] ~= nil and not (hold ~= nil and hold.sent > 0),
					note = if row.section == "Counters" then TICKET_NOTE else nil,
					who = if staff and TEAM[row.id] then TEAM[row.id].name else nil,
					says = says,
				})
				local portrait = card.portrait
				if portrait then
					portrait.face(faceOf(row, says))
				end
			end
		end
		if upgradesOpen then
			local share = percent(SnackOrders.buyShare(Config.SnackMenu, owned))
			setText(snacksHeader.title, if mode == "hero" then "SNACK MENU" else "TICKETS AND SNACKS")
			setText(snacksHeader.line, `{share} of your guests buy a snack`)
		end
		if staffOpen then
			local hired, total = UpgradeRows.hired(rows)
			setText(teamHeader.line, StaffTalk.team(hired, total, touching()))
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
			placed[HERO_ID] = layout.ticket
		end
		for index, id in GRID_IDS do
			cards[id].place(layout.snacks[index], kind)
			placed[id] = layout.snacks[index]
		end
		upgradesContent.Size = UDim2.new(1, 0, 0, layout.height)
		refresh()
		-- Cards taller than the board (a short PC window) grow the board to
		-- show them whole, where the screen has room, instead of cutting off
		-- their buttons (playtest 2026-12-09, finding 9); this lays out
		-- again at the new size. Rows scroll by design. Last, so a new size
		-- never lands in the middle of this one's layout.
		local fit = MenuLayout.upgradesFit(width, height, #GRID_IDS)
		local _, padY = bodyPadding(options.upgrades)
		options.upgrades.fit(if fit then fit + padY + 1 else nil)
	end)
	onBodySize(options.staff, function(width: number, height: number)
		local layout = MenuLayout.staff(width, height, #STAFF_IDS)
		local header = layout.header
		teamHeader.frame.Visible = header ~= nil
		if header then
			placeHeader(teamHeader, header)
		end
		staffRows = layout.mode == "rows"
		local kind: UpgradeCards.Kind = if staffRows then "staffRow" else "staff"
		for index, id in STAFF_IDS do
			cards[id].place(layout.cards[index], kind)
			placed[id] = layout.cards[index]
		end
		staffContent.Size = UDim2.new(1, 0, 0, layout.height)
		refresh() -- a row says it in fewer words than a card
	end)

	-- How much waits for each worker, and what stops them. True if any of it
	-- changed.
	local function readWork(): boolean
		local changed = false
		local now = os.clock()
		for _, id in STAFF_IDS do
			local value = waitingFor(id)
			local was = stops[id]
			local stop = StaffTalk.stop(was, stopFor(id), now)
			local before = if was then was.why else nil
			local after = if stop then stop.why else nil
			changed = changed or counts[id] ~= value or before ~= after
			counts[id] = value
			stops[id] = stop
		end
		return changed
	end

	-- A menu draws its cards when it opens (closed menus skip the redraw).
	for _, panel in { options.upgrades, options.staff } do
		panel.root:GetPropertyChangedSignal("Visible"):Connect(function()
			if panel.root.Visible then
				if panel == options.staff then
					readWork()
				end
				refresh()
			end
			if panel == options.staff then
				for _, id in STAFF_IDS do
					local portrait = cards[id].portrait
					if portrait then
						portrait.setOpen(panel.root.Visible) -- they move only while you can see them
					end
				end
			end
		end)
	end

	-- While the Staff menu is open, what they say follows the cinema. Read
	-- while it is closed too: a stop lasts a few seconds (StaffTalk.stop).
	task.spawn(function()
		while true do -- the menus live as long as the player (ResetOnSpawn off)
			local ok, err = pcall(function()
				if readWork() and options.staff.root.Visible then
					refresh()
				end
			end)
			if not ok then
				warn(`Staff menu: {err}`)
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
			-- Its sound (D-063): a counter bell for someone hired, a
			-- register for any other level. Before the toast, which then
			-- keeps quiet (one action, one sound).
			if def.category == "Staff" and level == 1 then
				SoundBank.playCue(Audio.ui.hire)
			else
				SoundBank.playCue(Audio.ui.buy, nil, { speed = 1 + (2 * math.random() - 1) * BUY_PITCH })
			end
			local person = TEAM[id]
			if person then
				local new = level == 1
				thank(id, if new then StaffTalk.HIRED else StaffTalk.TRAINED, new)
			end
			if person and level == 1 then
				options.toast(StaffTalk.hired(person.name, def.displayName, touching()), "success")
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
	return { refresh = refresh, focus = focus }
end

return UpgradesPanel
