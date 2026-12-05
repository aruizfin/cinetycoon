--!strict
-- HudController: the HUD (docs/05-UI.md section 4).
--
--   * Cash pill, top centre, in Roblox's top bar row: counts up when money
--     comes in (with a pop and a green flash), down when you spend.
--   * Left rail: Build (opens build mode, and the rail hides until you
--     leave it: build mode has its own DONE), Upgrades (the panel of counter
--     upgrades and staff; a red dot when you can afford something) and Shop
--     (greyed out until the gamepasses exist). While Roblox's chat window is
--     open, the rail starts below it.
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
local Format = require(Shared:WaitForChild("Logic"):WaitForChild("Format"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local Panels = require(Ui:WaitForChild("Panels"))
local UpgradesPanel = require(Ui:WaitForChild("UpgradesPanel"))

local UPGRADES = "Upgrades"
local RAIL_BOTTOM = 0.16 -- share of the screen kept free under the rail (the thumbstick)
local CHAT_GAP = 8 -- px between Roblox's chat window and the rail
local CHAT_CHECK_SECONDS = 0.5

local player = Players.LocalPlayer

local HudController = {}

local cashPill: Frame? = nil
local railButtons: { [string]: Kit.IconButton } = {} -- by caption: "Build", "Upgrades", "Shop"
local affordable = false -- something in the Upgrades panel costs no more than your cash
local pointer: TextLabel? = nil
local pointedAt: string? = nil

-- "Can't afford": the pill shakes and flashes red (docs/05-UI.md 4.1).
function HudController.shakeCash()
	local pill = cashPill
	if pill then
		Kit.shake(pill)
		Kit.flash(pill, Theme.Colors.stop)
	end
end

-- Whether you can afford anything in the Upgrades panel (its red dot).
function HudController.canAffordUpgrade(): boolean
	return affordable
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
	local hand = Kit.label(target.button, {
		name = "Pointer",
		text = Theme.Icons.pointLeft,
		size = UDim2.fromScale(0.7, 0.7),
		position = UDim2.new(1, 8, 0.5, 0),
		anchor = Vector2.new(0, 0.5),
		maxText = 48,
	})
	hand.ZIndex = 3
	pointer = hand
	if not GuiService.ReducedMotionEnabled then
		Kit.tween(hand, "bob", Theme.Tweens.bob, { Position = UDim2.new(1, 20, 0.5, 0) })
	end
end

-- CASH PILL -------------------------------------------------------------------------

local function buildCashPill(): (Frame, TextLabel)
	-- TopbarSafeInsets: the strip of Roblox's top bar between its own
	-- buttons, so the pill costs no height on a phone.
	local gui = Kit.screenGui("HudTop", 1, Enum.ScreenInsets.TopbarSafeInsets)
	local pill = Instance.new("Frame")
	pill.Name = "Cash"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.SizeConstraint = Enum.SizeConstraint.RelativeYY
	pill.Size = UDim2.fromScale(4.2, 0.8)
	pill.BackgroundColor3 = Theme.Colors.panel
	pill.BackgroundTransparency = Theme.Colors.panelTransparency
	Kit.corner(pill, UDim.new(0.5, 0))
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(130, 30)
	limits.MaxSize = Vector2.new(320, 64)
	limits.Parent = pill

	local coin = Instance.new("TextLabel")
	coin.Name = "Coin"
	coin.AnchorPoint = Vector2.new(0, 0.5)
	coin.Position = UDim2.new(0, 5, 0.5, 0)
	coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coin.Size = UDim2.fromScale(0.8, 0.8)
	coin.BackgroundColor3 = Theme.Colors.gold
	coin.Font = Theme.FONT
	coin.Text = Theme.Icons.cash
	coin.TextColor3 = Theme.Colors.textOnGold
	coin.TextScaled = true
	coin.Parent = pill
	Kit.corner(coin, UDim.new(0.5, 0))

	local amount = Kit.label(pill, {
		name = "Amount",
		text = "0",
		size = UDim2.fromScale(0.7, 0.74),
		position = UDim2.fromScale(0.58, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		maxText = Theme.CASH_TEXT_MAX,
	})

	pill.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return pill, amount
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

-- Roblox's chat window sits at the top left, over the rail's top button in
-- a short PC window (HUD Studio test, finding 1: clicks on the top of Build
-- went to the chat). While it is open, the rail starts below it, as far as
-- the room above the thumbstick allows; closed, the rail sits in the middle.
local function keepClearOfChat(gui: ScreenGui, layout: UIListLayout, padding: UIPadding)
	local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	while true do -- the HUD lives as long as the player (ResetOnSpawn off)
		local top = 0
		if config and config.Enabled and chatOpen() then
			local bottom = config.AbsolutePosition.Y + config.AbsoluteSize.Y
			top = bottom - gui.AbsolutePosition.Y + CHAT_GAP
		end
		local room = gui.AbsoluteSize.Y * (1 - RAIL_BOTTOM) - layout.AbsoluteContentSize.Y
		local wanted = math.floor(math.clamp(top, 0, math.max(room, 0)))
		if padding.PaddingTop.Offset ~= wanted then
			padding.PaddingTop = UDim.new(0, wanted)
		end
		task.wait(CHAT_CHECK_SECONDS)
	end
end

type Rail = {
	frame: Frame,
	build: Kit.IconButton,
	upgrades: Kit.IconButton,
	shop: Kit.IconButton,
}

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
	layout.Padding = UDim.new(Theme.BUTTON_HEIGHT * 0.45, 0) -- room for each caption
	layout.Parent = rail
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(RAIL_BOTTOM, 0) -- lifts the rail above the thumbstick
	padding.Parent = rail
	task.spawn(keepClearOfChat, gui, layout, padding)

	local buttons: Rail = {
		frame = rail,
		build = Kit.iconButton(rail, Theme.Icons.build, "Build", 1),
		upgrades = Kit.iconButton(rail, Theme.Icons.upgrades, "Upgrades", 2),
		shop = Kit.iconButton(rail, Theme.Icons.shop, "Shop", 3),
	}
	buttons.shop.setEnabled(false)
	railButtons.Build = buttons.build
	railButtons.Upgrades = buttons.upgrades
	railButtons.Shop = buttons.shop
	return buttons
end

function HudController.init() end

function HudController.start()
	local pill, amount = buildCashPill()
	cashPill = pill
	task.spawn(watchCash, pill, amount)

	local gui = Kit.screenGui("Hud", 1)
	local rail = buildRail(gui)
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Panels.add(UPGRADES, "UPGRADES")
	UpgradesPanel.mount({
		panel = panel,
		gui = gui,
		toast = ToastController.show,
		onTooExpensive = HudController.shakeCash,
		onAffordable = function(any: boolean)
			affordable = any
			rail.upgrades.setBadge(any)
		end,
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
	-- Build looks disabled away from your plot (section 4.2).
	task.spawn(function()
		while true do
			rail.build.setEnabled(BuildController.blockedReason() == nil)
			task.wait(0.5)
		end
	end)
	rail.upgrades.button.Activated:Connect(function()
		if BuildController.isOpen() then
			BuildController.toggle() -- one thing at a time: leave build mode first
		end
		Panels.toggle(UPGRADES)
	end)
	rail.shop.button.Activated:Connect(function()
		ToastController.show("The shop opens soon!", "info")
	end)

	-- A build card you can't afford shakes the cash, like the Upgrades panel.
	BuildController.onTooExpensive(HudController.shakeCash)
	BuildController.onChanged(function(open: boolean)
		-- One thing at a time (section 5.1): build mode has its own DONE.
		rail.frame.Visible = not open
		if open then
			Panels.close()
		end
	end)
	Panels.onChanged(function(name: string?)
		rail.upgrades.setActive(name == UPGRADES)
	end)
end

return HudController
