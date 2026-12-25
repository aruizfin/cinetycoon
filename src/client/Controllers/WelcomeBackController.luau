--!strict
-- WelcomeBackController: the WELCOME BACK! card (D-023, D-078;
-- docs/ECONOMY.md section 6, docs/05-UI.md section 1). [Release, built
-- early]
--
-- When the server has paid what a player's staff earned while they were
-- away (Systems/OfflineEarnings: the WelcomeBack remote), a centred panel
-- (Panels: its X or the dark area around it close it too) says:
--
--   * how long they were away: "You were away 3 h 12 min. Your staff kept
--     the cinema running!", or past the cap "You were away 9 h. Your staff
--     earned for 4 h, the most that counts."
--   * the money, big and gold, with a coin: "+$13,300", and a gold 2X tag
--     (the cash pill's) when 2x Cash doubled it
--   * the rule, small: "Staff earn 20% of their sales while you're away,
--     for up to 4 h. Train them to earn more!"
--   * COLLECT (green), which closes it.
--
-- However it closes, coins fly from the money to the cash pill, which pops,
-- and coins jingle (the coins not with Reduced Motion or EFFECTS LOW). The
-- money is already in the cash: closing the card any way keeps it.
--
-- It waits while the guide, build mode or another menu is open (a toast
-- says it instead after WAIT_SECONDS), and a newer payment (/away) takes
-- the place of the one waiting or shown.
--
-- Display only: the server decides and pays every dollar.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Logic = Shared:WaitForChild("Logic")
local OfflineRules = require(Logic:WaitForChild("OfflineEarnings"))
local PayoutText = require(Logic:WaitForChild("PayoutText"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Client = Controllers.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local PANEL = "WelcomeBack"
local TITLE = "Welcome back!"
local CHECK_SECONDS = 0.5 -- how often a waiting card looks whether it can open
local WAIT_SECONDS = 45 -- still busy after this long: a toast says it instead
local COIN_ORDER = 5 -- the flying coins: over the HUD's cash pill (4)
local COINS = 8
local COIN_SECONDS = 0.6
local ROW_MAX_WIDTH = 600
local STAMP_ROTATION = 8 -- the 2X tag leans like the one on the cash pill
local STAMP_GAP = 0.16 -- between the amount and the 2X tag, of the money row's height

-- What the server paid (the WelcomeBack remote), checked.
type Payment = {
	amount: number,
	away: number,
	counted: number,
	capped: boolean,
	boost: number,
	share: number,
	maxSeconds: number,
}

type Card = {
	panel: Kit.Panel,
	away: TextLabel,
	money: Frame,
	coin: GuiObject,
	amount: TextLabel,
	stamp: Frame,
	stampText: TextLabel,
	rule: TextLabel,
	collect: TextButton,
}

local WelcomeBackController = {}

local card: Card? = nil
local coinGui: ScreenGui? = nil
local shown: Payment? = nil -- on the card now
local waitToken: {}? = nil

-- The remote's table, checked: nil unless it pays something.
local function read(data: unknown): Payment?
	if type(data) ~= "table" then
		return nil
	end
	local fields = data :: { [string]: unknown }
	local function numberAt(key: string, default: number): number
		local value = fields[key]
		if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
			return default
		end
		return value
	end
	local amount = numberAt("amount", 0)
	if amount <= 0 then
		return nil
	end
	return {
		amount = amount,
		away = numberAt("away", 0),
		counted = numberAt("counted", 0),
		capped = fields.capped == true,
		boost = numberAt("boost", 1),
		share = numberAt("share", 0),
		maxSeconds = numberAt("maxSeconds", 0),
	}
end

local function awayText(payment: Payment): string
	local away = OfflineRules.describeTime(payment.away)
	if payment.capped then
		local counted = OfflineRules.describeTime(payment.counted)
		return `You were away {away}. Your staff earned for {counted}, the most that counts.`
	end
	return `You were away {away}. Your staff kept the cinema running!`
end

local function ruleText(payment: Payment): string
	local percent = math.floor(payment.share * 100 + 0.5)
	local most = OfflineRules.describeTime(payment.maxSeconds)
	return `Staff earn {percent}% of their sales while you're away, for up to {most}. Train them to earn more!`
end

-- The coin left of the money and the 2X tag right of it, wherever the
-- text ends up (its width changes with the amount and the screen). The tag
-- sits a clear gap away and a little above the middle, so it reads as a
-- tag and not as more digits ("+$1,512 2X", not "+$1,5122X").
local function place(view: Card)
	local rowHeight = view.money.AbsoluteSize.Y
	local textWidth = view.amount.TextBounds.X
	local coinSize = math.floor(rowHeight * 0.62)
	view.coin.Size = UDim2.fromOffset(coinSize, coinSize)
	view.coin.Position = UDim2.new(0.5, -(textWidth / 2 + 8), 0.5, 0)
	local tagHeight = math.floor(rowHeight * 0.42)
	view.stamp.Size = UDim2.fromOffset(math.floor(tagHeight * 1.5), tagHeight)
	view.stamp.Position =
		UDim2.new(0.5, textWidth / 2 + math.floor(rowHeight * STAMP_GAP), 0.5, -math.floor(rowHeight * 0.14))
end

-- Sizes from the body's height, like the naming card: the money as big as
-- it fits (56 to 140 px), a line above and under it and a tap-sized button.
local function fit(view: Card)
	local height = view.panel.body.AbsoluteSize.Y
	if height <= 0 then
		return
	end
	local room = height - 16 - 3 * Theme.PADDING -- the body's padding and the list's gaps
	local away = math.floor(math.clamp(room * 0.2, 24, 56))
	local rule = math.floor(math.clamp(room * 0.16, 20, 44))
	local collect = math.floor(math.clamp(room * 0.22, Theme.MIN_TAP, 64))
	-- The money takes what is left, up to its share, so a phone's short
	-- card needs no scroll bar.
	local money = math.floor(math.clamp(math.min(room * 0.36, room - away - rule - collect), 40, 140))
	view.away.Size = UDim2.new(1, 0, 0, away)
	view.money.Size = UDim2.new(1, 0, 0, money)
	view.rule.Size = UDim2.new(1, 0, 0, rule)
	view.collect.Size = UDim2.new(0.5, 0, 0, collect)
	place(view)
end

local function widthLimit(object: GuiObject, width: number)
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(width, math.huge)
	limits.Parent = object
end

local function build(): Card
	local panel = Panels.add(PANEL, TITLE)
	local body = panel.body

	local away = Kit.label(body, {
		name = "Away",
		order = 1,
		size = UDim2.new(1, 0, 0, 40),
		maxText = 26,
		stroke = true,
	})
	widthLimit(away, ROW_MAX_WIDTH)

	local money = Instance.new("Frame")
	money.Name = "Money"
	money.LayoutOrder = 2
	money.BackgroundTransparency = 1
	money.Size = UDim2.new(1, 0, 0, 96)
	widthLimit(money, ROW_MAX_WIDTH)
	money.Parent = body
	local amount = Kit.label(money, {
		name = "Amount",
		size = UDim2.fromScale(0.62, 0.86),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.gold,
		minText = 24,
		maxText = 110,
		stroke = true,
		font = "title",
	})
	local coin = Kit.icon(money, "coin", {
		name = "Coin",
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(0.2, 0.5),
		size = UDim2.fromOffset(56, 56),
	})
	-- The 2X tag: the gold chip the cash pill wears with 2x Cash
	-- (HudController), so the two read as the same thing.
	local stamp = Instance.new("Frame")
	stamp.Name = "Boost"
	stamp.AnchorPoint = Vector2.new(0, 0.5)
	stamp.Position = UDim2.fromScale(0.8, 0.5)
	stamp.Size = UDim2.fromOffset(60, 40)
	stamp.Rotation = STAMP_ROTATION
	stamp.Visible = false
	local gold = Theme.Buttons.gold
	Kit.surface(stamp, gold.top, gold.bottom, UDim.new(0.5, 0), 2)
	stamp.Parent = money
	local stampText = Kit.label(stamp, {
		name = "Text",
		text = "2X",
		size = UDim2.fromScale(0.84, 0.8),
		position = UDim2.fromScale(0.5, 0.55),
		anchor = Vector2.new(0.5, 0.5),
		minText = 9,
		maxText = 40,
		stroke = true,
		font = "title",
	})

	local rule = Kit.label(body, {
		name = "Rule",
		order = 3,
		size = UDim2.new(1, 0, 0, 30),
		color = Theme.Colors.textDim,
		maxText = 20,
		stroke = true,
	})
	widthLimit(rule, ROW_MAX_WIDTH)

	local collect = Kit.button(body, {
		name = "Collect",
		text = "COLLECT",
		style = "go",
		icon = "coin",
		size = UDim2.new(0.5, 0, 0, 56),
		order = 4,
		maxText = 30,
	})
	widthLimit(collect, 320)

	local view: Card = {
		panel = panel,
		away = away,
		money = money,
		coin = coin,
		amount = amount,
		stamp = stamp,
		stampText = stampText,
		rule = rule,
		collect = collect,
	}
	collect.Activated:Connect(function()
		if Panels.current() == PANEL then
			Panels.close()
		end
	end)
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(view)
	end)
	amount:GetPropertyChangedSignal("TextBounds"):Connect(function()
		place(view)
	end)
	money:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		place(view)
	end)
	fit(view)
	return view
end

local function fill(view: Card, payment: Payment)
	view.away.Text = awayText(payment)
	view.amount.Text = `+${PayoutText.withCommas(payment.amount)}`
	view.stampText.Text = `{PayoutText.withCommas(payment.boost)}X`
	view.stamp.Visible = payment.boost > 1
	view.rule.Text = ruleText(payment)
	place(view)
end

-- Coins fly from the money on the card to the cash pill, which pops.
local function coinBurst(view: Card)
	local pill = HudController.cashPill()
	local gui = coinGui
	if GuiService.ReducedMotionEnabled or PlayerSettings.lowEffects() or pill == nil or gui == nil then
		if pill then
			Kit.pop(pill, 1.15)
		end
		return
	end
	local origin = gui.AbsolutePosition
	local from = view.amount.AbsolutePosition + view.amount.AbsoluteSize / 2 - origin
	local pillHeight = pill.AbsoluteSize.Y
	local to = pill.AbsolutePosition + Vector2.new(pillHeight * 0.25, pillHeight / 2) - origin -- its coin
	local size = math.floor(math.clamp(view.money.AbsoluteSize.Y * 0.4, 24, 56))
	local burst = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fly = TweenInfo.new(COIN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for index = 1, COINS do
		local coin = Kit.icon(gui, "coin", {
			name = "WelcomeCoin",
			size = UDim2.fromOffset(size, size),
			position = UDim2.fromOffset(from.X, from.Y),
			anchor = Vector2.new(0.5, 0.5),
		})
		local spread = Vector2.new(math.random(-2 * size, 2 * size), math.random(-size, size // 2))
		task.delay((index - 1) * 0.05, function()
			if coin.Parent == nil then
				return
			end
			local out = from + spread
			local first = Kit.tween(coin, "move", burst, { Position = UDim2.fromOffset(out.X, out.Y) })
			first.Completed:Once(function()
				local second = Kit.tween(coin, "move", fly, {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(size * 0.6, size * 0.6),
				})
				second.Completed:Once(function()
					Kit.forget(coin)
					coin:Destroy()
					if index == COINS then
						Kit.pop(pill, 1.15)
					end
				end)
			end)
		end)
	end
end

-- The card closed (COLLECT, its X, the dark area or another menu): the
-- coins go to the cash.
local function collected()
	local view = card
	if view == nil or shown == nil then
		return
	end
	shown = nil
	SoundBank.playCue(Audio.ui.sell)
	coinBurst(view)
end

local function busy(): boolean
	local open = Panels.current()
	return TutorialController.isRunning() or BuildController.isOpen() or (open ~= nil and open ~= PANEL)
end

local function show(payment: Payment)
	local view: Card = card or build()
	card = view
	shown = payment
	fill(view, payment)
	if Panels.current() == PANEL then
		Kit.pop(view.amount, 1.2) -- a newer payment on the open card
	else
		Panels.open(PANEL)
	end
	SoundBank.playCue(Audio.ui.success)
end

-- Opens the card for `payment` once nothing else is in the way, or says it
-- in a toast if that takes longer than WAIT_SECONDS.
local function offer(payment: Payment)
	local token = {}
	waitToken = token
	task.spawn(function()
		local started = os.clock()
		while waitToken == token do
			if not busy() then
				waitToken = nil
				show(payment)
				return
			end
			if os.clock() - started >= WAIT_SECONDS then
				waitToken = nil
				ToastController.show(
					`While you were away your staff earned +${PayoutText.withCommas(payment.amount)}!`,
					"success"
				)
				return
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

function WelcomeBackController.init() end

function WelcomeBackController.start()
	local gui = Kit.screenGui("WelcomeCoins", COIN_ORDER)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	coinGui = gui
	Panels.onChanged(function(name: string?)
		if name ~= PANEL then
			collected()
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WelcomeBack")
	assert(remote:IsA("RemoteEvent"), "WelcomeBack must be a RemoteEvent")
	remote.OnClientEvent:Connect(function(data: unknown)
		local payment = read(data)
		if payment then
			offer(payment)
		end
	end)
end

return WelcomeBackController
