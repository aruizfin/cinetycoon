--!strict
-- HudController: the HUD (docs/05-UI.md section 4).
--
--   * Cash pill, top centre, in Roblox's top bar row: counts up when money
--     comes in (with a pop and a green flash), down when you spend. On a
--     phone it sits further left, so the stars chip (StarsController) fits
--     between it and the gear (Logic/TopRow).
--   * Left rail: Build (opens build mode, and the rail hides until you
--     leave it: build mode has its own DONE), Upgrades (the ticket price and
--     the snack menu), Staff (hire and train, D-041) and Shop (the
--     gamepasses, D-059: Ui/ShopPanel). Upgrades and Staff get a red "!" when
--     you can afford something inside, and Build while an award you won waits
--     to be placed (D-093, Logic/AwardReminder): it then opens on the Awards
--     shelf, the first time. While Roblox's chat window is open, the
--     rail starts below it, and its buttons shrink when the room left is
--     short (never under a 44 px tap).
--   * A new player's rail starts empty, and each button pops in when they
--     first need it (D-100, Logic/HudReveal): Upgrades and Build with the
--     guide's steps, Staff and the stars chip (StarsController) with the
--     first goals that want them, Shop a while later.
--   * The rail and the cash pill draw over an open menu's dark backdrop, so
--     you see your cash while you buy and switch menus with one tap.
--   * The settings gear, at the right end of Roblox's top bar row (section
--     2: rarely used, so the far corner): opens SETTINGS (Ui/SettingsPanel).
--     It hides in build mode, like the rail.
--
--   * A gold "2X" on the cash pill's corner while you have 2x Cash (D-059):
--     the server's Pass_<key> attribute says so.
--
-- Toasts and the Legendary banner: ToastController. "N waiting" over your
-- counters: CounterBubbleController. The new-player guide points at rail
-- buttons through HudController.point. The HUD only reads replicated values
-- (leaderstats.Cash, Upgrade_<id> attributes) and sends requests; the server
-- decides everything, and the UI never computes money.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local AwardReminder = require(Logic:WaitForChild("AwardReminder"))
local Format = require(Logic:WaitForChild("Format"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))
local HudReveal = require(Logic:WaitForChild("HudReveal"))
local MenuLayout = require(Logic:WaitForChild("MenuLayout"))
local PassState = require(Logic:WaitForChild("PassState"))
local TopRow = require(Logic:WaitForChild("TopRow"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local Panels = require(Ui:WaitForChild("Panels"))
local SettingsPanel = require(Ui:WaitForChild("SettingsPanel"))
local ShopPanel = require(Ui:WaitForChild("ShopPanel"))
local UpgradesPanel = require(Ui:WaitForChild("UpgradesPanel"))

local UPGRADES = "Upgrades"
local STAFF = "Staff"
local SETTINGS = "Settings"
local SHOP = "Shop"
-- Over the panels' dark backdrop (3), with the guide's card (4, bottom
-- centre, clear of both); under toasts (5).
local HUD_ORDER = 4
local RAIL_BOTTOM = 0.16 -- share of the screen kept free under the rail (the thumbstick)
local CHAT_GAP = 8 -- px between Roblox's chat window and the rail
local CHAT_CHECK_SECONDS = 0.5

local player = Players.LocalPlayer

local HudController = {}

local cashPill: Frame? = nil
local railButtons: { [string]: Kit.IconButton } = {} -- by caption: "Build", "Upgrades", "Staff", "Shop"
local affordable = false -- something in the Upgrades menu costs no more than your cash
local pointer: GuiObject? = nil
local pointedAt: string? = nil
-- The buttons that came in for this player (they stay), and where the
-- new-player guide is: nil until it says so, "over" without one (D-100).
local revealed: { [HudReveal.Name]: boolean } = {}
local guideStep: string? = nil
local guideReady = false
local openStaffMenu: ((focusId: string?) -> ())? = nil -- set once the menus exist
local openCardMenu: ((id: string) -> ())? = nil -- set once the menus exist
local openShopMenu: ((focusKey: string?) -> ())? = nil -- set once the Shop exists

-- "Can't afford": the pill shakes and flashes red (docs/05-UI.md 4.1).
function HudController.shakeCash()
	local pill = cashPill
	if pill then
		Kit.shake(pill)
		Kit.flash(pill, Theme.Colors.stop)
	end
end

-- Whether you can afford anything in the Upgrades menu (its red dot). The
-- guide's "buy an upgrade" step waits for it; Staff has its own dot.
function HudController.canAffordUpgrade(): boolean
	return affordable
end

-- Opens the Staff menu at `focusId`'s card ("Cashier"), lit up in gold, or
-- just opens it (nil). A counter's "7 waiting" bubble calls it: from the
-- problem straight to who fixes it. Nothing happens in build mode, or
-- before the STAFF button is in (D-100): hiring comes with its own goal.
function HudController.openStaff(focusId: string?)
	local open = openStaffMenu
	if open and HudController.shows("Staff") then
		open(focusId)
	end
end

-- Opens the menu that has upgrade `id`'s card (Staff for the staff,
-- Upgrades for the rest) at that card, lit up in gold: the NEXT GOAL
-- chip's "take me there" (GoalController, D-054). Leaves build mode first.
function HudController.openCard(id: string)
	local open = openCardMenu
	if open then
		open(id)
	end
end

-- Opens the Shop (D-059), with a gold ring round pass `focusKey`'s card
-- ("StarPaint") when given. Leaves build mode first.
function HudController.openShop(focusKey: string?)
	local open = openShopMenu
	if open then
		open(focusKey)
	end
end

-- The cash pill, once it is drawn: a goal's reward coins fly to it
-- (GoalController, D-054).
function HudController.cashPill(): Frame?
	return cashPill
end

-- REVEAL ----------------------------------------------------------------------------

local function numberAttribute(name: string): number?
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

-- Whether anything of `staff` (the staff, or all but them) is owned.
local function ownsAny(staff: boolean): boolean
	for id, def in Config.Upgrades do
		if (def.category == "Staff") == staff and (numberAttribute(`Upgrade_{id}`) or 0) >= 1 then
			return true
		end
	end
	return false
end

-- Brings in the buttons this player needs now (HudReveal) with a pop, and
-- keeps the ones that came. A returning player's come in together, still.
local function reveal()
	local facts: HudReveal.Facts = {
		tickets = numberAttribute("TicketsSold"),
		guide = guideStep,
		guideReady = guideReady,
		upgrades = ownsAny(false),
		hired = ownsAny(true),
		stars = numberAttribute("CinemaStars") or 0,
		goal = numberAttribute("GoalNumber") or 0,
		staffGoal = GoalChain.firstHire(),
		starsGoal = GoalChain.firstDecoration(),
	}
	local quiet = next(revealed) == nil and (guideStep == nil or guideStep == "over")
	for _, name: HudReveal.Name in HudReveal.NAMES do -- annotated: the old solver widens it to string otherwise
		if not revealed[name] and HudReveal.shows(name, facts, Config.HudReveal) then
			revealed[name] = true
		end
		local rail = railButtons[name]
		local visible = revealed[name] == true
		if rail and rail.button.Visible ~= visible then
			rail.button.Visible = visible
			if visible and not quiet then
				Kit.pop(rail.button, 1.35)
			end
		end
	end
end

-- Whether `name`'s button (or the "Stars" chip) is in for this player.
function HudController.shows(name: HudReveal.Name): boolean
	return revealed[name] == true
end

-- Where the new-player guide is (TutorialController says so): its step now
-- and whether that can be done, or nil when it is over, skipped or was
-- never needed. A guide that starts again (/tutorial) starts from an empty
-- rail again.
function HudController.guide(step: string?, ready: boolean)
	local now = step or "over"
	if now == guideStep and ready == guideReady then
		return
	end
	if step and guideStep == "over" then
		table.clear(revealed)
	end
	guideStep, guideReady = now, ready
	reveal()
end

-- A hand bobbing next to a rail button ("Build", "Upgrades"); nil takes it
-- away. The new-player guide (TutorialController) uses it.
function HudController.point(name: string?)
	local target = if name then railButtons[name] else nil
	local wanted = if target then name else nil -- before the rail exists, the next call tries again
	if wanted == pointedAt then
		return
	end
	pointedAt = wanted
	local old = pointer
	if old then
		Kit.forget(old)
		old:Destroy()
		pointer = nil
	end
	if target == nil then
		return
	end
	-- The gold arrow (it points down; turned a quarter it points left).
	local hand = Kit.icon(target.button, "arrow", {
		name = "Pointer",
		size = UDim2.fromScale(0.8, 0.8),
		position = UDim2.new(1, 8, 0.5, 0),
		anchor = Vector2.new(0, 0.5),
		rotation = 90,
	})
	hand.ZIndex = 5
	pointer = hand
	if not GuiService.ReducedMotionEnabled then
		Kit.tween(hand, "bob", Theme.Tweens.bob, { Position = UDim2.new(1, 20, 0.5, 0) })
	end
end

-- CASH PILL -------------------------------------------------------------------------

local function buildCashPill(): (Frame, TextLabel, ScreenGui)
	-- TopbarSafeInsets: the strip of Roblox's top bar between its own
	-- buttons, so the pill costs no height on a phone.
	local gui = Kit.screenGui("HudTop", HUD_ORDER, Enum.ScreenInsets.TopbarSafeInsets)
	-- A dark purple pill with a gold ring, a big coin over its left end and
	-- the amount in Luckiest Guy (no "$": the coin says it).
	local pill = Instance.new("Frame")
	pill.Name = "Cash"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	local ring = Kit.surface(pill, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 3)
	ring.Color = Theme.Colors.gold

	local coin = Kit.icon(pill, "coin", {
		name = "Coin",
		position = UDim2.fromScale(0, 0.5),
		size = UDim2.fromScale(1.25, 1.25),
		anchor = Vector2.new(0.3, 0.5),
	})
	coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coin.ZIndex = 2

	local amount = Kit.label(pill, {
		name = "Amount",
		text = "0",
		size = UDim2.fromScale(0.74, 0.72),
		position = UDim2.fromScale(0.57, 0.52),
		anchor = Vector2.new(0.5, 0.5),
		maxText = Theme.CASH_TEXT_MAX,
		stroke = true,
		font = "title",
	})

	-- In the middle of the strip, or further left where the stars chip and
	-- the gear need the room (TopRow: a phone).
	local function place()
		local strip = gui.AbsoluteSize
		if strip.X <= 0 or strip.Y <= 0 then
			return -- not on screen yet
		end
		local row = TopRow.place(strip.X, strip.Y)
		pill.Size = UDim2.fromOffset(row.pillWidth, row.pillHeight)
		pill.Position = UDim2.new(0, row.pillLeft + row.pillWidth / 2, 0.5, 0)
	end
	pill.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()
	return pill, amount, gui
end

-- A gold "2X" on the cash pill's top right corner while you have a cash
-- pass (2x Cash, D-059). The server's Pass_<key> attribute says so.
local function watchCashPass(pill: Frame)
	local def: Config.PassDef? = nil
	for _, each in Config.Passes do
		if each.cashMultiplier then
			def = each
			break
		end
	end
	if def == nil then
		return
	end
	local chip = Instance.new("Frame")
	chip.Name = "CashPass"
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.fromScale(0.96, 0.3) -- low enough that the screen's top edge never cuts it
	chip.SizeConstraint = Enum.SizeConstraint.RelativeYY
	chip.Size = UDim2.fromScale(0.95, 0.62)
	chip.Rotation = 8
	chip.ZIndex = 3
	chip.Visible = false
	local gold = Theme.Buttons.gold
	Kit.surface(chip, gold.top, gold.bottom, UDim.new(0.5, 0), 2)
	local text = Kit.label(chip, {
		name = "Text",
		text = `{def.cashMultiplier}X`,
		size = UDim2.fromScale(0.84, 0.8),
		position = UDim2.fromScale(0.5, 0.55),
		anchor = Vector2.new(0.5, 0.5),
		minText = 9,
		maxText = 22,
		stroke = true,
		font = "title",
	})
	text.ZIndex = 4
	chip.Parent = pill
	local attribute = PassState.attribute(def.key)
	local function show()
		local has = player:GetAttribute(attribute) == true
		if has and not chip.Visible then
			chip.Visible = true
			Kit.pop(chip, 1.3)
		elseif not has then
			chip.Visible = false
		end
	end
	player:GetAttributeChangedSignal(attribute):Connect(show)
	show()
end

-- The settings gear: a square candy button at the right end of the top bar
-- row, as tall as Roblox's own buttons there.
local function buildGear(gui: ScreenGui): TextButton
	local gear = Kit.button(gui, {
		name = "Settings",
		icon = "gear",
		style = "plain",
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -TopRow.GEAR_MARGIN, 0.5, 0),
		size = UDim2.fromScale(TopRow.GEAR, TopRow.GEAR),
	})
	gear.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(TopRow.GEAR_MIN, TopRow.GEAR_MIN)
	limits.MaxSize = Vector2.new(TopRow.GEAR_MAX, TopRow.GEAR_MAX)
	limits.Parent = gear
	return gear
end

-- Keeps the pill on leaderstats.Cash: counts to each new value in 0.4 s.
local function watchCash(pill: Frame, amount: TextLabel)
	local shown = Instance.new("NumberValue")
	shown.Changed:Connect(function(value: number)
		amount.Text = Format.cash(value)
	end)
	local leaderstats = player:WaitForChild("leaderstats")
	local cash = leaderstats:WaitForChild("Cash")
	if not cash:IsA("NumberValue") then
		return
	end
	local target = cash.Value
	shown.Value = target
	amount.Text = Format.cash(target)
	cash.Changed:Connect(function(value: number)
		local gained = value > target
		target = value
		Kit.tween(shown, "count", Theme.Tweens.count, { Value = value })
		if gained then
			Kit.pop(pill)
			Kit.flash(pill, Theme.Colors.go)
		end
	end)
end

-- LEFT RAIL ---------------------------------------------------------------------------

-- Whether Roblox's chat window is open. Taken as open when it can't be read,
-- which keeps the rail clear of it.
local function chatOpen(): boolean
	local ok, active = pcall(function()
		return StarterGui:GetCore("ChatActive")
	end)
	return if ok and type(active) == "boolean" then active else true
end

type Rail = {
	frame: Frame,
	build: Kit.IconButton,
	upgrades: Kit.IconButton,
	staff: Kit.IconButton,
	shop: Kit.IconButton,
}

-- Roblox's chat window sits at the top left, over the rail's top button in
-- a short PC window (HUD Studio test, finding 1: clicks on the top of Build
-- went to the chat). While it is open, the rail starts below it, as far as
-- the room above the thumbstick allows; closed, the rail sits in the middle.
-- The buttons are 13% of the screen's height (Theme.tapSize), smaller when
-- 4 of them and their captions don't fit the room left (MenuLayout.railButton:
-- a 607 px window with the chat open), never under a 44 px tap.
local function fitRail(gui: ScreenGui, rail: Rail, layout: UIListLayout, padding: UIPadding)
	local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	local buttons = { rail.build, rail.upgrades, rail.staff, rail.shop }
	local size = -1
	while true do -- the HUD lives as long as the player (ResetOnSpawn off)
		local height = gui.AbsoluteSize.Y
		if height > 0 then -- 0 until the HUD's ScreenGui is on screen
			local top = 0
			if config and config.Enabled and chatOpen() then
				local bottom = config.AbsolutePosition.Y + config.AbsoluteSize.Y
				top = math.max(0, bottom - gui.AbsolutePosition.Y + CHAT_GAP)
			end
			local free = height * (1 - RAIL_BOTTOM)
			local wanted = MenuLayout.railButton(
				free - top,
				#buttons,
				Theme.tapSize(height),
				Theme.MIN_TAP,
				Theme.MAX_TAP
			)
			if wanted ~= size then
				size = wanted
				for _, each in buttons do
					each.button.Size = UDim2.fromOffset(size, size)
				end
				layout.Padding = UDim.new(0, math.floor(size * MenuLayout.RAIL_GAP_SHARE)) -- room for each caption
			end
			local room = free - layout.AbsoluteContentSize.Y
			local wantedTop = math.floor(math.clamp(top, 0, math.max(room, 0)))
			if padding.PaddingTop.Offset ~= wantedTop then
				padding.PaddingTop = UDim.new(0, wantedTop)
			end
		end
		task.wait(CHAT_CHECK_SECONDS)
	end
end

local function buildRail(gui: ScreenGui): Rail
	-- As tall as the screen, so the buttons can size from its height; it
	-- takes no taps itself (a Frame is not Active).
	local rail = Instance.new("Frame")
	rail.Name = "Rail"
	rail.BackgroundTransparency = 1
	rail.Size = UDim2.fromScale(1, 1)
	rail.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(Theme.BUTTON_HEIGHT * MenuLayout.RAIL_GAP_SHARE, 0) -- room for each caption
	layout.Parent = rail
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(RAIL_BOTTOM, 0) -- lifts the rail above the thumbstick
	padding.Parent = rail

	local buttons: Rail = {
		frame = rail,
		build = Kit.iconButton(rail, "hammer", "Build", 1),
		upgrades = Kit.iconButton(rail, "star", "Upgrades", 2),
		staff = Kit.iconButton(rail, "staff", "Staff", 3),
		shop = Kit.iconButton(rail, "shop", "Shop", 4),
	}
	railButtons.Build = buttons.build
	railButtons.Upgrades = buttons.upgrades
	railButtons.Staff = buttons.staff
	railButtons.Shop = buttons.shop
	for _, each in railButtons do
		each.button.Visible = false -- until reveal() says who this player is
	end
	task.spawn(fitRail, gui, buttons, layout, padding)
	return buttons
end

function HudController.init() end

function HudController.start()
	local pill, amount, top = buildCashPill()
	cashPill = pill
	BuildController.keepTagsClear(pill) -- build mode's land price tags stay out from under it
	task.spawn(watchCash, pill, amount)
	watchCashPass(pill)
	local gear = buildGear(top)

	local gui = Kit.screenGui("Hud", HUD_ORDER)
	local rail = buildRail(gui)
	gui.Parent = player:WaitForChild("PlayerGui")

	local menus = UpgradesPanel.mount({
		upgrades = Panels.add(UPGRADES, "UPGRADES"),
		staff = Panels.add(STAFF, "STAFF"),
		toast = ToastController.show,
		onTooExpensive = HudController.shakeCash,
		onAffordable = function(upgrades: boolean, staff: boolean)
			affordable = upgrades
			rail.upgrades.setBadge(upgrades)
			rail.staff.setBadge(staff)
		end,
	})
	SettingsPanel.mount(Panels.add(SETTINGS, "SETTINGS"))
	local shop = ShopPanel.mount({
		panel = Panels.add(SHOP, "SHOP"),
		toast = ToastController.show,
	})

	rail.build.button.Activated:Connect(function()
		local reason = BuildController.blockedReason()
		if reason then
			ToastController.show(reason, "info")
			return
		end
		Panels.close()
		BuildController.toggle()
	end)
	-- Build looks disabled away from your plot (section 4.2), and wears a "!"
	-- while an award waits to be placed.
	local reminder = AwardReminder.new()
	BuildController.shelfFirst = function(): string?
		return AwardReminder.lead(reminder)
	end
	task.spawn(function()
		while true do
			reveal()
			rail.build.setEnabled(BuildController.blockedReason() == nil)
			AwardReminder.update(
				reminder,
				player:GetAttribute("AwardsWon"),
				player:GetAttribute("AwardsToPlace")
			)
			rail.build.setBadge(AwardReminder.shows(reminder))
			task.wait(0.5)
		end
	end)
	-- Upgrades and Staff open their menu, close it when it is open, or
	-- switch from the other one (the rail draws over the open menu).
	local function openMenu(name: string)
		if BuildController.isOpen() then
			BuildController.toggle() -- one thing at a time: leave build mode first
		end
		Panels.toggle(name)
	end
	rail.upgrades.button.Activated:Connect(function()
		openMenu(UPGRADES)
	end)
	rail.staff.button.Activated:Connect(function()
		openMenu(STAFF)
	end)
	rail.shop.button.Activated:Connect(function()
		openMenu(SHOP)
	end)
	gear.Activated:Connect(function()
		openMenu(SETTINGS)
	end)
	openCardMenu = function(id: string)
		local def = Config.Upgrades[id]
		if def == nil then
			return
		end
		if BuildController.isOpen() then
			BuildController.toggle() -- one thing at a time: leave build mode first
		end
		Panels.open(if def.category == "Staff" then STAFF else UPGRADES)
		menus.focus(id)
	end
	openShopMenu = function(focusKey: string?)
		if BuildController.isOpen() then
			BuildController.toggle() -- one thing at a time: leave build mode first
		end
		Panels.open(SHOP) -- stays open if it already is
		if focusKey then
			shop.focus(focusKey)
		end
	end
	openStaffMenu = function(focusId: string?)
		if BuildController.isOpen() then
			return -- one thing at a time: build mode has the screen
		end
		Panels.open(STAFF) -- stays open if it already is
		if focusId then
			menus.focus(focusId)
		end
	end

	-- A build card you can't afford shakes the cash, like the menus' cards.
	BuildController.onTooExpensive(HudController.shakeCash)
	BuildController.onChanged(function(open: boolean)
		-- One thing at a time (section 5.1): build mode has its own DONE.
		rail.frame.Visible = not open
		gear.Visible = not open
		if open then
			Panels.close()
		end
	end)
	Panels.onChanged(function(name: string?)
		rail.upgrades.setActive(name == UPGRADES)
		rail.staff.setActive(name == STAFF)
		rail.shop.setActive(name == SHOP)
		if name == SHOP then
			shop.opened() -- asks Roblox for prices it hasn't said yet
		end
		Kit.styleButton(gear, if name == SETTINGS then "gold" else "plain")
	end)
end

return HudController
