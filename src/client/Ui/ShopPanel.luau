--!strict
-- ShopPanel: the SHOP menu (D-059, docs/26-GAMEPASSES.md; docs/05-UI.md
-- section 7), opened from the rail's Shop button (HudController). One card
-- per gamepass in Config.Passes: its picture, its name, one line on what
-- you get, and one button (Logic/ShopCards says which):
--
--   R$ 249 / BUY   opens Roblox's purchase window (PromptGamePassPurchase)
--   ...            while that window is open, and after a purchase until the
--                  server says the pass is yours (live servers wait for
--                  Roblox's own check, which can take a few seconds)
--   OWNED          gold: the server says you have it
--   SOON           the pass is not on Roblox yet (id 0)
--
-- Prices come from Roblox for this player (GetProductInfoAsync, asked the
-- first time the Shop opens), never typed into the game: Roblox's regional
-- prices can differ from player to player. Whether you own a pass comes
-- only from the server (the Pass_<key> attribute, Systems/Passes): this
-- menu never decides it. Nothing here pops up by itself; the Shop opens
-- only when the player taps it.
--
-- Tall cards side by side on a tall screen, rows on a short one (a phone
-- held sideways), every button at least 44 px (Theme.MIN_TAP).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local PassState = require(Logic:WaitForChild("PassState"))
local ShopCards = require(Logic:WaitForChild("ShopCards"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local player = Players.LocalPlayer

local BUY_TIMEOUT = 60 -- s: a purchase window still "open" after this is taken as closed
-- After a purchase: s before "turns on in a moment" (a pass that turns on
-- sooner gets only its "is yours!"), and s before the card gives up waiting
-- and says Roblox is still confirming it (Systems/Passes asks Roblox until
-- 45 s after the purchase, then every minute).
local THANKS_AFTER = 1.5
local CONFIRM_TIMEOUT = 50
local CORNER = 14 -- px: a card's round corners
local RING = 3 -- px the focus ring stands out past a card's edge
local RING_PULSES = 3
local RING_PULSE = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local PAD_X = 28 -- the body's padding left and right (Kit.panel): 12 + 16
local PAD_Y = 16 -- and top and bottom: 4 + 12
local SMALL_PRINT = "One-time buys, yours to keep. The whole game stays free to play."

local ShopPanel = {}

export type Options = {
	panel: Kit.Panel,
	toast: (text: string, kind: string?) -> (),
}

export type Mounted = {
	opened: () -> (), -- the Shop just opened: ask Roblox for the prices it hasn't said yet
	focus: (key: string) -> (), -- a gold ring pulses round that pass's card
}

type Card = {
	def: Config.PassDef,
	frame: Frame,
	picture: Frame,
	disc: Frame,
	icon: GuiObject,
	mark: TextLabel?,
	badge: GuiObject?,
	name: TextLabel,
	pitch: TextLabel,
	button: TextButton,
	ring: Frame,
}

-- A price in Fredoka One inside the button's Luckiest Guy (its $ reads badly).
local function buttonText(look: ShopCards.Look): string
	if look.state == "buy" and look.text ~= "BUY" then
		return `<font face="{Theme.FONT_NAME}">{look.text}</font>`
	end
	return look.text
end

local function makeCard(parent: Instance, def: Config.PassDef): Card
	local frame = Instance.new("Frame")
	frame.Name = def.key
	Kit.surface(frame, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0, CORNER))

	-- The picture: the icon on a warm disc, with big letters stamped on it
	-- ("2X") or a small icon on its corner.
	local picture = Instance.new("Frame")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Parent = frame
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.92, 0.92)
	Kit.surface(disc, Theme.Colors.creamTop, Theme.Colors.creamBottom, UDim.new(0.5, 0), 2)
	disc.Parent = picture
	local icon = Kit.icon(picture, def.icon, {
		name = "Icon",
		size = UDim2.fromScale(0.74, 0.74),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	icon.ZIndex = 2
	local mark: TextLabel? = nil
	if def.mark then
		local stamp = Kit.label(picture, {
			name = "Mark",
			text = string.upper(def.mark),
			size = UDim2.fromScale(0.62, 0.42),
			position = UDim2.fromScale(1.02, 1.0),
			anchor = Vector2.new(1, 1),
			color = Theme.Colors.gold,
			minText = 14,
			maxText = 64,
			stroke = true,
			font = "title",
		})
		stamp.Rotation = -8
		stamp.ZIndex = 3
		mark = stamp
	end
	local badge: GuiObject? = nil
	if def.badge then
		local corner = Kit.icon(picture, def.badge, {
			name = "Badge",
			size = UDim2.fromScale(0.38, 0.38),
			position = UDim2.fromScale(0.96, 0.04),
			anchor = Vector2.new(1, 0),
		})
		corner.ZIndex = 3
		badge = corner
	end

	local name = Kit.label(frame, {
		name = "Name",
		text = string.upper(def.name),
		color = Theme.Cards.text,
		minText = 12,
		maxText = 30,
		font = "title",
	})
	local pitch = Kit.label(frame, {
		name = "Pitch",
		text = def.pitch,
		color = Theme.Cards.dim,
		minText = 10,
		maxText = 20,
	})

	local button = Kit.button(frame, { name = "Buy", style = "go", rich = true, maxText = 30 })

	-- The focus ring: gold, just outside the card.
	local ring = Instance.new("Frame")
	ring.Name = "Focus"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.new(1, RING * 2, 1, RING * 2)
	ring.Visible = false
	ring.ZIndex = 5
	Kit.corner(ring, UDim.new(0, CORNER + RING))
	Kit.stroke(ring, Theme.Colors.gold, 4)
	ring.Parent = frame

	frame.Parent = parent
	return {
		def = def,
		frame = frame,
		picture = picture,
		disc = disc,
		icon = icon,
		mark = mark,
		badge = badge,
		name = name,
		pitch = pitch,
		button = button,
		ring = ring,
	}
end

-- A tall card: the picture on top, then the name, the line, the button.
local function layoutTile(card: Card, w: number, h: number)
	local pad = math.floor(math.clamp(w * 0.07, 8, 16))
	local buttonHeight = math.floor(math.clamp(h * 0.17, Theme.MIN_TAP, 56))
	local pitchHeight = math.floor(math.clamp(h * 0.16, 28, 44))
	local nameHeight = math.floor(math.clamp(h * 0.1, 18, 30))
	local buttonY = h - pad - buttonHeight
	local pitchY = buttonY - 6 - pitchHeight
	local nameY = pitchY - 2 - nameHeight
	local side = math.max(0, math.min(nameY - 6 - pad, w - 2 * pad))
	card.picture.Position = UDim2.fromOffset(math.floor((w - side) / 2), pad)
	card.picture.Size = UDim2.fromOffset(side, side)
	card.name.Position = UDim2.fromOffset(pad, nameY)
	card.name.Size = UDim2.fromOffset(w - 2 * pad, nameHeight)
	card.name.TextXAlignment = Enum.TextXAlignment.Center
	card.pitch.Position = UDim2.fromOffset(pad, pitchY)
	card.pitch.Size = UDim2.fromOffset(w - 2 * pad, pitchHeight)
	card.pitch.TextXAlignment = Enum.TextXAlignment.Center
	card.button.Position = UDim2.fromOffset(pad, buttonY)
	card.button.Size = UDim2.fromOffset(w - 2 * pad, buttonHeight)
end

-- A row: the picture on the left, the name and the line in the middle,
-- the button on the right.
local function layoutRow(card: Card, w: number, h: number)
	local pad = math.floor(math.clamp(h * 0.12, 6, 10))
	local buttonHeight = math.floor(math.clamp(h - 2 * pad, Theme.MIN_TAP, 56))
	local buttonWidth = math.floor(math.clamp(w * 0.28, 110, 170))
	card.button.Position = UDim2.fromOffset(w - pad - buttonWidth, math.floor((h - buttonHeight) / 2))
	card.button.Size = UDim2.fromOffset(buttonWidth, buttonHeight)
	local side = math.min(h - 2 * pad, 72)
	card.picture.Position = UDim2.fromOffset(pad + 2, math.floor((h - side) / 2))
	card.picture.Size = UDim2.fromOffset(side, side)
	local x = pad + 2 + side + 10
	local textWidth = math.max(0, w - x - buttonWidth - pad - 10)
	local nameHeight = math.floor(math.clamp(h * 0.3, 16, 26))
	local pitchHeight = math.floor(math.clamp(h * 0.4, 14, 34))
	local y = math.floor((h - nameHeight - pitchHeight - 2) / 2)
	card.name.Position = UDim2.fromOffset(x, y)
	card.name.Size = UDim2.fromOffset(textWidth, nameHeight)
	card.name.TextXAlignment = Enum.TextXAlignment.Left
	card.pitch.Position = UDim2.fromOffset(x, y + nameHeight + 2)
	card.pitch.Size = UDim2.fromOffset(textWidth, pitchHeight)
	card.pitch.TextXAlignment = Enum.TextXAlignment.Left
end

-- Fills `options.panel` with a card per pass.
function ShopPanel.mount(options: Options): Mounted
	local body = options.panel.body
	local content = Instance.new("Frame")
	content.Name = "Cards"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 0)
	content.Parent = body
	local smallPrint = Kit.label(content, {
		name = "SmallPrint",
		text = SMALL_PRINT,
		color = Theme.Colors.textDim,
		minText = 10,
		maxText = 18,
	})

	local cards: { Card } = {}
	local byKey: { [string]: Card } = {}
	local infos: { [string]: ShopCards.Info } = {} -- what Roblox said, per pass
	local asking: { [string]: boolean } = {}
	local buyingSince: { [string]: number } = {} -- os.clock() when its purchase window opened
	local justBought: { [string]: boolean } = {} -- Roblox said "bought": thank them when the server agrees

	local function lookOf(def: Config.PassDef): ShopCards.Look
		local has = player:GetAttribute(PassState.attribute(def.key)) == true
		return ShopCards.look(PassState.isPlaceholder(def), has, buyingSince[def.key] ~= nil, infos[def.key])
	end

	local function draw(card: Card)
		local look = lookOf(card.def)
		Kit.styleButton(card.button, look.style)
		local text = buttonText(look)
		if card.button.Text ~= text then
			card.button.Text = text
		end
		Kit.highlight(card.frame, look.state == "owned")
	end

	local function drawAll()
		for _, card in cards do
			draw(card)
		end
	end

	local function press(card: Card)
		local def = card.def
		local look = lookOf(def)
		if look.state == "soon" then
			options.toast(`{def.name} is coming soon to the Shop!`, "info")
		elseif look.state == "owned" then
			options.toast(`You have {def.name}.`, "info")
		elseif look.state == "offsale" then
			options.toast(`{def.name} is off sale right now.`, "info")
		elseif look.state == "buy" then
			local started = os.clock()
			buyingSince[def.key] = started
			draw(card)
			local ok = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, def.id)
			end)
			if not ok then
				buyingSince[def.key] = nil
				draw(card)
				options.toast("The Shop can't reach Roblox right now. Try again soon.", "error")
				return
			end
			task.delay(BUY_TIMEOUT, function()
				if buyingSince[def.key] == started then
					buyingSince[def.key] = nil
					draw(card)
				end
			end)
		end
	end

	for _, def in Config.Passes do
		local card = makeCard(content, def)
		card.button.Activated:Connect(function()
			press(card)
		end)
		table.insert(cards, card)
		byKey[def.key] = card
		player:GetAttributeChangedSignal(PassState.attribute(def.key)):Connect(function()
			buyingSince[def.key] = nil
			draw(card)
			if player:GetAttribute(PassState.attribute(def.key)) == true and justBought[def.key] then
				justBought[def.key] = nil
				Kit.pop(card.frame, 1.06)
				options.toast(`{def.name} is yours! {def.pitch}`, "success")
			end
		end)
	end

	-- Roblox's purchase window closed (on this client: for the look only;
	-- the server's attribute says whether the pass is yours).
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(who: Player, passId: number, wasPurchased: boolean)
			if who ~= player then
				return
			end
			local def = PassState.byId(Config.Passes, passId)
			local card = if def then byKey[def.key] else nil
			if def == nil or card == nil then
				return
			end
			buyingSince[def.key] = nil
			if wasPurchased then
				if player:GetAttribute(PassState.attribute(def.key)) == true then
					options.toast(`{def.name} is yours! {def.pitch}`, "success")
				else
					-- Paid, and the server is asking Roblox (live servers wait
					-- for its ownership check): the card stays busy until the
					-- pass turns on (the attribute's handler above).
					justBought[def.key] = true
					local started = os.clock()
					buyingSince[def.key] = started
					task.delay(THANKS_AFTER, function()
						if buyingSince[def.key] == started then
							options.toast(`Thanks! {def.name} turns on in a moment.`, "info")
						end
					end)
					task.delay(CONFIRM_TIMEOUT, function()
						if buyingSince[def.key] == started then
							buyingSince[def.key] = nil
							draw(card)
							options.toast(
								`Roblox is still confirming {def.name}. It turns on by itself, or when you rejoin.`,
								"info"
							)
						end
					end)
				end
			end
			draw(card)
		end
	)

	-- Places the cards in the body's room (ShopCards.layout).
	local function fit()
		local size = body.AbsoluteSize
		local width, height = size.X - PAD_X, size.Y - PAD_Y
		if width <= 0 or height <= 0 then
			return
		end
		local layout = ShopCards.layout(width, height, #cards)
		for index, card in cards do
			local rect = layout.cards[index]
			card.frame.Position = UDim2.fromOffset(rect.x, rect.y)
			card.frame.Size = UDim2.fromOffset(rect.w, rect.h)
			if layout.mode == "tiles" then
				layoutTile(card, rect.w, rect.h)
			else
				layoutRow(card, rect.w, rect.h)
			end
		end
		local footer = layout.footer
		smallPrint.Position = UDim2.fromOffset(footer.x, footer.y)
		smallPrint.Size = UDim2.fromOffset(footer.w, footer.h)
		content.Size = UDim2.new(1, 0, 0, layout.height)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	drawAll()

	-- Asks Roblox for each pass's price for this player (once each; again
	-- next time if it couldn't answer).
	local function askPrices()
		for _, card in cards do
			local def = card.def
			if PassState.isPlaceholder(def) or infos[def.key] or asking[def.key] then
				continue
			end
			asking[def.key] = true
			task.spawn(function()
				local ok, raw = pcall(function()
					return MarketplaceService:GetProductInfoAsync(def.id, Enum.InfoType.GamePass)
				end)
				asking[def.key] = nil
				local info = if ok then ShopCards.readInfo(raw) else nil
				if info then
					infos[def.key] = info
					draw(card)
				end
			end)
		end
	end

	return {
		opened = function()
			askPrices()
			drawAll()
		end,
		focus = function(key: string)
			local card = byKey[key]
			if card == nil then
				return
			end
			local ring = card.ring
			ring.Visible = true
			local stroke = ring:FindFirstChildOfClass("UIStroke")
			if stroke == nil then
				return
			end
			task.spawn(function()
				for _ = 1, RING_PULSES do
					stroke.Transparency = 0
					local out = Kit.tween(stroke, "fade", RING_PULSE, { Transparency = 0.8 })
					out.Completed:Wait()
					local back = Kit.tween(stroke, "fade", RING_PULSE, { Transparency = 0 })
					back.Completed:Wait()
				end
				ring.Visible = false
			end)
		end,
	}
end

return ShopPanel
