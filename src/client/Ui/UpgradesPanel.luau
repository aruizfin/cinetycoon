--!strict
-- UpgradesPanel: the rows of the Upgrades panel (docs/05-UI.md section 6):
-- Counters (the ticket price), Menu (the snacks: add one, then raise its
-- price, D-032), then Staff (hire, then train), cheapest first. What each
-- row says comes from Logic/UpgradeRows (unit tested); this file only draws
-- it. The Menu header says how many guests buy a snack with your menu.
--
-- A tap sends RequestUpgrade(id), the same request the old bottom buttons
-- sent: the server checks the price and the cash and decides. The button
-- greys out for up to 3 s while it waits, and pops when the level goes up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Economy = require(Logic:WaitForChild("Economy"))
local Format = require(Logic:WaitForChild("Format"))
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local SnackOrders = require(Logic:WaitForChild("SnackOrders"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))
local UpgradeRows = require(Logic:WaitForChild("UpgradeRows"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local player = Players.LocalPlayer

local UpgradesPanel = {}

local WAIT_SECONDS = 3
local PRICE_RED = "#FF8A8A" -- a price you can't afford yet, on the grey button
local LEVEL_HEX = "#FFD23F" -- "LV 2" after the name (Theme.Colors.heading)
local DIM_HEX = "#D4C6FF" -- the Menu header's "56% of guests..." (Theme.Colors.textDim)

export type Options = {
	panel: Kit.Panel,
	gui: ScreenGui, -- the panel's ScreenGui, for the screen's height
	toast: (text: string, kind: string) -> (),
	onTooExpensive: () -> (), -- shakes the cash pill
	onAffordable: (any: boolean) -> (), -- the red dot on the rail
}

type RowUi = {
	frame: Frame,
	tile: Frame, -- the light square the icon sits on
	name: TextLabel,
	detail: TextLabel,
	button: TextButton,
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
		starter = snack ~= nil and snack.starter == true,
	})
end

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
	pitch = function(id: string): string?
		local snack = SNACKS[id]
		if snack == nil then
			return nil
		end
		local price = Format.price(SnackOrders.price(snack, SnackOrders.firstLevel(snack)) or snack.basePrice)
		local menu = Config.SnackMenu
		if snack.craving <= 0 then
			return `{price} each, {percent(menu.drinkAddOn)} of orders add one`
		end
		local share = SnackOrders.cravingShare(menu, snack) * menu.hungryShare
		return `{price} each, {percent(share)} of guests want one`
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

-- Builds the rows and keeps them current. Returns `refresh`.
function UpgradesPanel.mount(options: Options): () -> ()
	local requestUpgrade =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestUpgrade") :: RemoteEvent
	local body = options.panel.body
	local rowUis: { [string]: RowUi } = {}
	local current: { [string]: UpgradeRows.Row } = {}
	local waiting: { [string]: number } = {} -- id -> when the request went out
	local headers: { [string]: TextLabel } = {}
	local rowHeight = 56
	local headerHeight = 26
	local lastAffordable: boolean? = nil

	for index, section in { "Counters", "Menu", "Staff" } do
		headers[section] = Kit.label(body, {
			name = `{section}Header`,
			text = string.upper(section),
			size = UDim2.new(1, 0, 0, headerHeight),
			color = Theme.Colors.heading,
			align = Enum.TextXAlignment.Left,
			order = index * 100,
			maxText = 24,
			stroke = true,
			font = "title",
			rich = true,
		})
	end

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
				waiting[id] = nil -- no answer (or a no): show the row as it is
				refresh()
			end
		end)
	end

	local function makeRow(id: string): RowUi
		local frame = Instance.new("Frame")
		frame.Name = id
		Kit.surface(frame, Theme.Colors.rowTop, Theme.Colors.rowBottom, UDim.new(0, 12))
		frame.Parent = body
		-- The row's icon on a light rounded tile.
		local tile = Instance.new("Frame")
		tile.Name = "Tile"
		tile.AnchorPoint = Vector2.new(0, 0.5)
		Kit.surface(tile, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0.24, 0))
		tile.Parent = frame
		Kit.icon(tile, IconAtlas.UPGRADES[id] or IconAtlas.FALLBACK, {
			size = UDim2.fromScale(0.84, 0.84),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
		})
		local name = Kit.label(frame, {
			name = "Name",
			align = Enum.TextXAlignment.Left,
			rich = true,
			maxText = 24,
			stroke = true,
		})
		local detail = Kit.label(frame, {
			name = "Detail",
			align = Enum.TextXAlignment.Left,
			color = Theme.Colors.textDim,
			maxText = 18,
		})
		local button = Kit.button(frame, {
			name = "Buy",
			style = "go",
			anchor = Vector2.new(1, 0.5),
			rich = true,
			maxText = 22,
		})
		button.Activated:Connect(function()
			onPressed(id)
		end)
		return { frame = frame, tile = tile, name = name, detail = detail, button = button }
	end

	-- Sizes in px from the row height (which follows the screen's height).
	local function place(ui: RowUi)
		local h = rowHeight
		local tileSize = math.floor(h * 0.74)
		local buttonWidth = math.max(Theme.MIN_TAP * 2, math.floor(h * 1.7))
		local textLeft = 8 + tileSize + 10
		local textWidth = UDim.new(1, -(textLeft + buttonWidth + 16))
		ui.frame.Size = UDim2.new(1, 0, 0, h)
		ui.tile.Position = UDim2.new(0, 8, 0.5, 0)
		ui.tile.Size = UDim2.fromOffset(tileSize, tileSize)
		ui.name.Position = UDim2.new(0, textLeft, 0.1, 0)
		ui.name.Size = UDim2.new(textWidth, UDim.new(0.42, 0))
		ui.detail.Position = UDim2.new(0, textLeft, 0.56, 0)
		ui.detail.Size = UDim2.new(textWidth, UDim.new(0.32, 0))
		ui.button.Position = UDim2.new(1, -8, 0.5, 0)
		ui.button.Size = UDim2.fromOffset(buttonWidth, math.max(Theme.MIN_TAP, math.floor(h * 0.82)))
	end

	-- The price goes in Theme.FONT inside the button's Luckiest Guy (its $
	-- reads badly).
	local function priceText(price: number, color: string?): string
		local colour = if color then ` color="{color}"` else ""
		return `<font face="{Theme.FONT_NAME}"{colour}>{Format.price(price)}</font>`
	end

	local function draw(ui: RowUi, row: UpgradeRows.Row)
		local levelText = string.upper(if row.verb == "MAX" then `{row.levelText} (MAX)` else row.levelText)
		ui.name.Text =
			`{row.name}  <font face="{Theme.TITLE_FONT_NAME}" color="{LEVEL_HEX}">{levelText}</font>`
		ui.detail.Text = row.detail
		local button = ui.button
		local price = row.price
		if row.verb == "MAX" or price == nil then
			Kit.styleButton(button, "dark")
			button.Text = "MAX"
		elseif waiting[row.id] then
			Kit.styleButton(button, "disabled")
			button.Text = "..."
		elseif row.affordable then
			Kit.styleButton(button, "go")
			button.Text = `{row.verb}\n{priceText(price)}`
		else
			Kit.styleButton(button, "disabled")
			button.Text = `{row.verb}\n{priceText(price, PRICE_RED)}`
		end
	end

	refresh = function()
		local owned = levels()
		local rows = UpgradeRows.build(DEFS, owned, getCash(), DEPS)
		local share = percent(SnackOrders.buyShare(Config.SnackMenu, owned))
		-- The sentence in Fredoka (Luckiest Guy's small letters look odd).
		headers.Menu.Text =
			`MENU  <font face="{Theme.FONT_NAME}" color="{DIM_HEX}">{share} of guests buy a snack</font>`
		local position: { [string]: number } = { Counters = 100, Menu = 200, Staff = 300 }
		for _, row in rows do
			local ui = rowUis[row.id]
			if ui == nil then
				ui = makeRow(row.id)
				rowUis[row.id] = ui
				place(ui)
			end
			current[row.id] = row
			position[row.section] += 1
			ui.frame.LayoutOrder = position[row.section]
			draw(ui, row)
		end
		local any = UpgradeRows.anyAffordable(rows)
		if any ~= lastAffordable then
			lastAffordable = any
			options.onAffordable(any)
		end
	end

	Kit.onHeight(options.gui, function(height: number)
		rowHeight = math.floor(math.clamp(height * 0.17, 52, 84))
		headerHeight = math.floor(math.clamp(height * 0.07, 22, 36))
		for _, label in headers do
			label.Size = UDim2.new(1, 0, 0, headerHeight)
		end
		for _, ui in rowUis do
			place(ui)
		end
	end)

	player.AttributeChanged:Connect(function(attribute: string)
		local id = string.match(attribute, "^Upgrade_(.+)$")
		if id == nil or Config.Upgrades[id] == nil then
			return
		end
		local ui = rowUis[id]
		if waiting[id] and ui then
			waiting[id] = nil
			Kit.pop(ui.button, 1.15)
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
