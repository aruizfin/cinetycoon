--!strict
-- HudController: the HUD (docs/05-UI.md section 4).
--
--   * Cash, on a paper ticket, top centre, in Roblox's top bar row: counts up
--     when money comes in (with a pop and a green flash when it is much), down
--     when you spend. On a phone it sits further left, so the stars chip
--     (StarsController) fits between it and the gear (Logic/TopRow). Money
--     that comes as coins (payIn: a goal's reward, what your staff made while
--     you were away) is counted as they land on it (Logic/CashCount).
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
--   * A red "2x" tag on the ticket's corner while you have 2x Cash (D-059):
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
local CashCount = require(Logic:WaitForChild("CashCount"))
local Format = require(Logic:WaitForChild("Format"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))
local HudReveal = require(Logic:WaitForChild("HudReveal"))
local MenuLayout = require(Logic:WaitForChild("MenuLayout"))
local PassState = require(Logic:WaitForChild("PassState"))
local TopRow = require(Logic:WaitForChild("TopRow"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))

local Client = Controllers.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local Ui = Client:WaitForChild("Ui")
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
local GAIN_SECONDS = 0.05 -- a gain is counted this much later: coins that come with it (payIn) stop that
local COIN_GAP = 0.055 -- s between two coins
local COIN_UP = 0.2 -- s: they jump out of the prize
local COIN_OVER = 0.5 -- s: and fly to the cash
local COIN_THIN = 0.12 -- a coin seen from its edge: its width, of its height
local COINS_LOST = 3 -- s: they have landed by now, whatever happened to them
local COIN_POP = 1.3 -- how much the money on the ticket swells as one lands
local CASH_END = 0.72 -- what the amount keeps off at the ticket's right end, per pixel of its height: the "2x" tag is stuck there

local player = Players.LocalPlayer

local HudController = {}

local cashPill: Frame? = nil
local cashMoney: GuiObject? = nil -- the money lying on it: coins land there
local topRow: TopRow.Row? = nil -- where the cash, the stars chip and the gear go now
local onTopRow: { () -> () } = {}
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

-- THE NUMBER ON THE TICKET ----------------------------------------------------------

local count = CashCount.new(0) -- what it should show (Logic/CashCount)
local shownCash = Instance.new("NumberValue") -- what it shows: it counts
local countingTo = 0
local flight: {}? = nil -- the coins on their way, if any

-- Counts the ticket to what it should show now. `landing`: coins are
-- landing on it, which is its pop.
local function settle(landing: boolean?)
	local target = CashCount.target(count)
	if target == countingTo then
		return
	end
	local big = CashCount.isBig(shownCash.Value, target)
	countingTo = target
	Kit.tween(shownCash, "count", Theme.Tweens.count, { Value = target })
	local pill = cashPill
	if pill and big then
		Kit.flash(pill, Theme.Colors.go)
		if not landing then
			Kit.pop(pill)
		end
	end
end

-- The number is `target` at once.
local function jump()
	countingTo = CashCount.target(count)
	Kit.forget(shownCash)
	shownCash.Value = countingTo
end

local function landed()
	flight = nil
	CashCount.land(count)
	settle(true)
end

-- `amount` of your cash lies on a card that waits for you (Welcome back):
-- the ticket leaves it out until its coins land (payIn).
function HudController.setAside(amount: number)
	CashCount.setBack(count, amount)
	jump()
end

export type Coins = {
	gui: ScreenGui, -- they are drawn in it: over the cash
	from: Vector2, -- where they come from, in px of the screen
	count: number,
	size: number, -- px
	spread: Vector2, -- how far they jump out of there: px to either side, and up
}

-- Coins jump out of a prize and fly to the cash, turning over on the way.
-- The money is already yours, but the ticket counts it as they land. No
-- coins with Reduced Motion or the Settings' EFFECTS LOW: it counts at once.
function HudController.payIn(coins: Coins)
	local pill = cashPill
	if pill == nil then
		return
	end
	if GuiService.ReducedMotionEnabled or PlayerSettings.lowEffects() or coins.count < 1 then
		landed()
		Kit.pop(pill, 1.15)
		return
	end
	CashCount.wait(count, shownCash.Value, os.clock())
	settle()
	local mine = {}
	flight = mine
	task.delay(COINS_LOST, function()
		if flight == mine then
			landed()
		end
	end)

	local origin = coins.gui.AbsolutePosition
	local from = coins.from - origin
	local money: GuiObject = cashMoney or pill
	local to = money.AbsolutePosition + money.AbsoluteSize / 2 - origin
	local up = TweenInfo.new(COIN_UP, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local over = TweenInfo.new(COIN_OVER, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for index = 1, coins.count do
		-- The box flies and gets smaller; the coin in it turns over.
		local box = Instance.new("Frame")
		box.Name = "FlyingCoin"
		box.BackgroundTransparency = 1
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromOffset(from.X, from.Y)
		box.Size = UDim2.fromOffset(coins.size, coins.size)
		box.ZIndex = 5
		box.Visible = false
		local coin = Kit.icon(box, "coin", {
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
		})
		box.Parent = coins.gui
		local side = coins.spread.X * (2 * math.random() - 1)
		local out = from + Vector2.new(side, -coins.spread.Y * math.random())
		task.delay((index - 1) * COIN_GAP, function()
			box.Visible = true
			Kit.tween(coin, "size", Theme.Tweens.flip, { Size = UDim2.fromScale(COIN_THIN, 1) })
			local jumped = Kit.tween(box, "move", up, { Position = UDim2.fromOffset(out.X, out.Y) })
			jumped.Completed:Once(function()
				local flown = Kit.tween(box, "move", over, {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(coins.size * 0.6, coins.size * 0.6),
				})
				flown.Completed:Once(function()
					Kit.forget(coin)
					Kit.forget(box)
					box:Destroy()
					if flight == mine then
						landed() -- the first one: the number goes up while the others land
					end
					Kit.pop(money, COIN_POP)
					if index == coins.count then
						Kit.pop(pill, 1.12)
					end
				end)
			end)
		end)
	end
end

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

-- Where the things in the top row go now (Logic/TopRow), nil before it is on
-- screen. `changed` runs whenever that changes. For the stars chip
-- (StarsController), which stands in the row too.
function HudController.topRow(): TopRow.Row?
	return topRow
end

function HudController.onTopRow(changed: () -> ())
	table.insert(onTopRow, changed)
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
				Kit.pop(rail.icon, 1.5)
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

-- `screen`: a gui as wide as the screen, in whose middle the goal, the
-- notices and the menus are.
local function buildCashPill(screen: ScreenGui): (Frame, TextLabel, ScreenGui)
	-- TopbarSafeInsets: the strip of Roblox's top bar between its own
	-- buttons, so the pill costs no height on a phone.
	local gui = Kit.screenGui("HudTop", HUD_ORDER, Enum.ScreenInsets.TopbarSafeInsets)
	-- A paper ticket with the money lying on its left end and the amount
	-- printed on it (no "$": the notes say it).
	local ticket = Kit.tag(gui, {
		name = "Cash",
		piece = "ticket",
		text = "0",
		icon = "cash",
		anchor = Vector2.new(0.5, 0.5),
		maxText = Theme.CASH_TEXT_MAX,
		rightEnd = CASH_END,
	})
	local pill, amount = ticket.frame, ticket.label
	cashMoney = ticket.icon

	-- In the middle of the screen, or further left where the stars chip and
	-- the gear need the room (TopRow: a phone).
	local function place()
		local strip = gui.AbsoluteSize
		if strip.X <= 0 or strip.Y <= 0 or screen.AbsoluteSize.X <= 0 then
			return -- not on screen yet
		end
		local middle = screen.AbsolutePosition.X + screen.AbsoluteSize.X / 2 - gui.AbsolutePosition.X
		local row = TopRow.place(strip.X, strip.Y, middle)
		topRow = row
		pill.Size = UDim2.fromOffset(row.pillWidth, row.pillHeight)
		pill.Position = UDim2.new(0, row.pillLeft + row.pillWidth / 2, 0.5, 0)
		for _, changed in onTopRow do
			changed()
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	for _, each in { gui, screen } do
		each:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		each:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	end
	place()
	return pill, amount, gui
end

-- A red "2x" tag on the ticket's top right corner while you have a cash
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
	local chip = Kit.tag(pill, {
		name = "CashPass",
		piece = "chip_stop",
		text = `{def.cashMultiplier}x`,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.96, 0.3), -- low enough that the screen's top edge never cuts it
		size = UDim2.fromScale(0.95, 0.62),
		rotation = 8,
		maxText = 22,
	}).frame
	chip.SizeConstraint = Enum.SizeConstraint.RelativeYY
	chip.ZIndex = 4
	chip.Visible = false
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

-- The settings gear: a toy at the right end of the top bar row, as tall as
-- Roblox's own buttons there.
local function buildGear(gui: ScreenGui): Kit.Toy
	local gear = Kit.toy(gui, "Settings", "gear", 1)
	local button = gear.button
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -TopRow.GEAR_MARGIN, 0.5, 0)
	button.Size = UDim2.fromScale(TopRow.GEAR, TopRow.GEAR)
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(TopRow.GEAR_MIN, TopRow.GEAR_MIN)
	limits.MaxSize = Vector2.new(TopRow.GEAR_MAX, TopRow.GEAR_MAX)
	limits.Parent = button
	return gear
end

-- Keeps the ticket on leaderstats.Cash: counts to each new value in 0.4 s,
-- or as the coins that bring it land (payIn).
local function watchCash(amount: TextLabel)
	shownCash.Changed:Connect(function(value: number)
		amount.Text = Format.cash(value)
	end)
	local leaderstats = player:WaitForChild("leaderstats")
	local cash = leaderstats:WaitForChild("Cash")
	if not cash:IsA("NumberValue") then
		return
	end
	CashCount.changed(count, cash.Value, cash.Value, -math.huge)
	jump()
	amount.Text = Format.cash(shownCash.Value)
	cash.Changed:Connect(function(value: number)
		local gained = value > count.cash
		CashCount.changed(count, value, shownCash.Value, os.clock())
		if gained then
			task.delay(GAIN_SECONDS, settle)
		else
			settle()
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
		build = Kit.iconButton(rail, "build", "Build", 1),
		upgrades = Kit.iconButton(rail, "upgrades", "Upgrades", 2),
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
	local gui = Kit.screenGui("Hud", HUD_ORDER)
	local pill, amount, top = buildCashPill(gui)
	cashPill = pill
	BuildController.keepTagsClear(pill) -- build mode's land price tags stay out from under it
	task.spawn(watchCash, amount)
	watchCashPass(pill)
	local gear = buildGear(top)

	local rail = buildRail(gui)
	gui.Parent = player:WaitForChild("PlayerGui")

	local menus = UpgradesPanel.mount({
		upgrades = Panels.add(UPGRADES, "Upgrades"),
		staff = Panels.add(STAFF, "Staff"),
		toast = ToastController.show,
		onTooExpensive = HudController.shakeCash,
		onAffordable = function(upgrades: boolean, staff: boolean)
			affordable = upgrades
			rail.upgrades.setBadge(upgrades)
			rail.staff.setBadge(staff)
		end,
	})
	SettingsPanel.mount(Panels.add(SETTINGS, "Settings"))
	local shop = ShopPanel.mount({
		panel = Panels.add(SHOP, "Shop"),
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
	gear.button.Activated:Connect(function()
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
		gear.button.Visible = not open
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
		gear.setActive(name == SETTINGS)
	end)
end

return HudController
