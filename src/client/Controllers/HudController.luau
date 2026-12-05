--!strict
-- HudController: placeholder HUD (cash, guests waiting, snack orders, upgrade
-- buttons: the counters, then the staff to hire and train, D-022). Built in
-- code so it works on an empty Baseplate.
-- [MVP] The artist replaces this with the real UI; keep the same data flow:
-- read Player attributes / leaderstats, send RequestUpgrade, nothing else.
--
-- Mobile-first: sizes use Scale, buttons are big, everything sits at the
-- bottom where thumbs reach.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Logic"):WaitForChild("Economy"))
local StaffWork = require(Shared:WaitForChild("Logic"):WaitForChild("StaffWork"))

local player = Players.LocalPlayer

local HudController = {}

local function makeLabel(parent: Instance, name: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0.3)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function getCash(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	if value and value:IsA("NumberValue") then
		return value.Value
	end
	return 0
end

local function buildGui(): (ScreenGui, Frame, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false

	local stats = Instance.new("Frame")
	stats.Name = "Stats"
	stats.BackgroundTransparency = 1
	stats.Position = UDim2.fromScale(0.02, 0.02)
	stats.Size = UDim2.fromScale(0.3, 0.16)
	stats.Parent = gui
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsLayout.Parent = stats

	local buttons = Instance.new("Frame")
	buttons.Name = "Upgrades"
	buttons.BackgroundTransparency = 1
	buttons.AnchorPoint = Vector2.new(0.5, 1)
	buttons.Position = UDim2.fromScale(0.5, 0.97)
	buttons.Size = UDim2.fromScale(0.9, 0.12)
	buttons.Parent = gui
	local buttonLayout = Instance.new("UIListLayout")
	buttonLayout.FillDirection = Enum.FillDirection.Horizontal
	buttonLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	buttonLayout.Padding = UDim.new(0.02, 0)
	buttonLayout.SortOrder = Enum.SortOrder.LayoutOrder
	buttonLayout.Parent = buttons

	return gui, stats, buttons
end

function HudController.init() end

function HudController.start()
	local requestUpgrade =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestUpgrade") :: RemoteEvent

	local gui, stats, buttonsFrame = buildGui()
	local cashLabel = makeLabel(stats, "Cash", 1)
	local guestsLabel = makeLabel(stats, "Guests", 2)
	local snacksLabel = makeLabel(stats, "Snacks", 3)

	local upgradeButtons: { [string]: TextButton } = {}
	local count = 0
	for _ in Config.Upgrades do
		count += 1
	end
	for id, def in Config.Upgrades do
		local button = Instance.new("TextButton")
		button.Name = id
		button.LayoutOrder = def.order
		button.Size = UDim2.fromScale(0.98 / count - 0.02, 1)
		button.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextScaled = true
		button.Font = Enum.Font.FredokaOne
		button.Text = def.displayName
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.2, 0)
		corner.Parent = button
		button.Activated:Connect(function()
			requestUpgrade:FireServer(id) -- a request; the server decides
		end)
		button.Parent = buttonsFrame
		upgradeButtons[id] = button
	end

	local function refresh()
		local cash = getCash()
		cashLabel.Text = `$ {cash}`
		guestsLabel.Text = `Guests in line: {player:GetAttribute("GuestsWaiting") or 0}`
		snacksLabel.Text = `Snack orders: {player:GetAttribute("SnackOrders") or 0}`
		for id, button in upgradeButtons do
			local def = Config.Upgrades[id]
			local level = player:GetAttribute(`Upgrade_{id}`)
			local owned = if type(level) == "number" then level else 0
			local cost = Economy.upgradeCost(owned, def)
			local staff = def.category == "Staff"
			local rate = if staff and owned > 0 then ` · {StaffWork.rate(def, owned)}/min` else ""
			if cost == nil then
				button.Text = `{def.displayName} MAX{rate}`
				button.AutoButtonColor = false
			else
				if staff and owned == 0 then
					button.Text = `Hire {def.displayName}\n$ {cost}`
				elseif staff then
					button.Text = `{def.displayName} Lv{owned}{rate}\nTrain $ {cost}`
				else
					button.Text = `{def.displayName} Lv{owned}\n$ {cost}`
				end
				button.BackgroundColor3 = if cash >= cost
					then Color3.fromRGB(40, 140, 70)
					else Color3.fromRGB(40, 40, 60)
			end
		end
	end

	player.AttributeChanged:Connect(refresh)
	task.spawn(function()
		local leaderstats = player:WaitForChild("leaderstats")
		local cash = leaderstats:WaitForChild("Cash")
		if cash:IsA("NumberValue") then
			cash.Changed:Connect(refresh)
		end
		refresh()
	end)

	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return HudController
