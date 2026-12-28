--!strict
-- UpgradeCards: one card of the Upgrades or Staff menu (D-041,
-- docs/19-MENUS.md). A light card with the upgrade's icon, its name, its
-- level as gold pips ("LV 5" and 10 pips), what it gives now and at the
-- next level (the next number in green: "$8 » $9 each") and one big button.
-- A snack not on the menu yet, or staff not hired yet, wear a dark ribbon
-- over the card's top instead of the level ("NOT ON MENU", "NOT HIRED").
-- Staff cards also show a live line: what waits where they work.
--
-- On a short screen (a phone held sideways) a card is a row instead, with
-- the same parts: the icon on the left, the name, the level (or the
-- ribbon's words on a dark pill) and the numbers in the middle, the button
-- on the right; a staff row's live line sits at the end of its name line.
--
-- The button: green when you can afford it; grey when you can't, with a
-- green fill that shows how much of the price you have; "..." while the
-- server answers; dark MAX at the top level.
--
-- A card can be spotlit: a gold ring pulses round it (a counter's "7
-- waiting" bubble opens the Staff menu at the staff member who would fix it).
--
-- Only draws: UpgradesPanel says what a card shows (Logic/UpgradeRows) and
-- where it goes (Logic/MenuLayout), and sends the request on a press.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local Format = require(Logic:WaitForChild("Format"))
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local MenuLayout = require(Logic:WaitForChild("MenuLayout"))
local UpgradeRows = require(Logic:WaitForChild("UpgradeRows"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local UpgradeCards = {}

-- "small": a snack card (and the ticket card on a narrow screen); "hero":
-- the tall ticket card on a wide screen; "staff": a staff card with its live
-- line; "row" and "staffRow": the same on a short screen (MenuLayout's rows).
export type Kind = "small" | "hero" | "staff" | "row" | "staffRow"

export type Look = {
	waiting: boolean, -- a request is out: the button shows "..."
	note: string?, -- the line under the numbers when the row has none ("Every guest pays")
	status: UpgradeRows.Status?, -- a staff card's live line
}

export type Card = {
	frame: Frame,
	button: TextButton,
	place: (rect: MenuLayout.Rect, kind: Kind) -> (),
	draw: (row: UpgradeRows.Row, look: Look) -> (),
	spotlight: () -> (), -- a gold ring pulses round the card: "this one"
}

local CORNER = 12 -- px: the card's round corners
local GAP = 3 -- px between lines
local PIP_GAP = 2 -- px between level pips
local NEXT_HEX = Theme.Cards.nextValue:ToHex()
local SPOTLIGHT_PULSES = 3 -- the ring fades out and back this many times
local SPOTLIGHT_PULSE = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local SPOTLIGHT_RING = 3 -- px the ring stands out past the card's edge
local DIM_HEX = Theme.Cards.dim:ToHex()

-- A height in px: `share` of the card's height, within min and max.
type Size = { share: number, min: number, max: number }

type Sizes = {
	pad: number, -- share of the card's width
	button: Size,
	ribbon: Size,
	name: Size,
	level: Size,
	effect: Size,
	note: Size?,
	status: Size?,
}

-- The card kinds' sizes (rows lay out on their own, in layoutRow).
local SIZES: { [Kind]: Sizes } = {
	small = {
		pad = 0.06,
		button = { share = 0.24, min = Theme.MIN_TAP, max = 56 },
		ribbon = { share = 0.11, min = 18, max = 26 },
		name = { share = 0.11, min = 14, max = 24 },
		level = { share = 0.075, min = 10, max = 16 },
		effect = { share = 0.09, min = 12, max = 20 },
		note = { share = 0.08, min = 11, max = 18 },
	},
	hero = {
		pad = 0.07,
		button = { share = 0.15, min = Theme.MIN_TAP, max = 72 },
		ribbon = { share = 0.06, min = 18, max = 28 },
		name = { share = 0.075, min = 16, max = 32 },
		level = { share = 0.045, min = 11, max = 20 },
		effect = { share = 0.065, min = 14, max = 28 },
		note = { share = 0.055, min = 12, max = 24 },
	},
	staff = {
		pad = 0.06,
		button = { share = 0.2, min = Theme.MIN_TAP, max = 56 },
		ribbon = { share = 0.1, min = 18, max = 26 },
		name = { share = 0.09, min = 14, max = 24 },
		level = { share = 0.065, min = 10, max = 16 },
		effect = { share = 0.16, min = 24, max = 40 }, -- two lines: "Sells 16 » 21 / tickets a minute"
		status = { share = 0.1, min = 18, max = 28 },
	},
}

local function px(spec: Size, height: number): number
	return math.floor(math.clamp(height * spec.share, spec.min, spec.max))
end

local function isRow(kind: Kind): boolean
	return kind == "row" or kind == "staffRow"
end

-- Sets a label's text only when it changes (cash changes redraw every card).
local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setColor(label: TextLabel, color: Color3)
	if label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end

-- "$8 » $9 each" with the next level's number in green.
local function effectText(effect: UpgradeRows.Effect): string
	local text = effect.lead .. effect.now
	local nextValue = effect.nextValue
	if nextValue then
		text ..= `{UpgradeRows.NEXT_SIGN}<font color="#{NEXT_HEX}">{nextValue}</font>`
	end
	return text .. effect.tail
end

-- The price in Fredoka One inside the button's Luckiest Guy (its $ reads badly).
local function priceText(price: number): string
	return `<font face="{Theme.FONT_NAME}">{Format.price(price)}</font>`
end

-- A card for upgrade `id` (with `maxLevel` levels) in `parent`. Placed and
-- drawn later; `onPressed` runs when its button is pressed.
function UpgradeCards.new(parent: Instance, id: string, maxLevel: number, onPressed: () -> ()): Card
	local cards = Theme.Cards
	local frame = Instance.new("Frame")
	frame.Name = id
	Kit.surface(frame, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0, CORNER))

	-- The ribbon: a dark tab across the card's top, square at the bottom.
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.BackgroundColor3 = cards.ribbon
	ribbon.BorderSizePixel = 0
	ribbon.Visible = false
	ribbon.ZIndex = 2
	Kit.corner(ribbon, UDim.new(0, CORNER))
	local square = Instance.new("Frame")
	square.Name = "Square"
	square.BackgroundColor3 = cards.ribbon
	square.BorderSizePixel = 0
	square.Position = UDim2.fromScale(0, 0.5)
	square.Size = UDim2.fromScale(1, 0.5)
	square.Parent = ribbon
	local ribbonText = Kit.label(ribbon, {
		name = "Text",
		size = UDim2.fromScale(0.9, 0.68),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		color = cards.ribbonText,
		minText = 9,
		maxText = 20,
		font = "title",
	})
	ribbonText.ZIndex = 2
	ribbon.Parent = frame

	local icon = Kit.icon(frame, IconAtlas.UPGRADES[id] or IconAtlas.FALLBACK, { name = "Icon" })

	local name = Kit.label(frame, { name = "Name", color = cards.text, minText = 10, maxText = 32 })

	-- "LV 5" and a pip per level, centred.
	local level = Instance.new("Frame")
	level.Name = "Level"
	level.BackgroundTransparency = 1
	level.Parent = frame
	local levelText = Kit.label(level, {
		name = "Text",
		color = cards.dim,
		align = Enum.TextXAlignment.Right,
		minText = 8,
		maxText = 20,
		font = "title",
	})
	local pips: { Frame } = {}
	for index = 1, maxLevel do
		local pip = Instance.new("Frame")
		pip.Name = `Pip{index}`
		pip.BackgroundColor3 = cards.pipOff
		pip.BorderSizePixel = 0
		Kit.corner(pip, UDim.new(0.3, 0))
		Kit.stroke(pip, Theme.Colors.ink, 1)
		pip.Parent = level
		table.insert(pips, pip)
	end

	local effect =
		Kit.label(frame, { name = "Effect", color = cards.text, rich = true, minText = 10, maxText = 28 })
	local note = Kit.label(frame, { name = "Note", color = cards.dim, minText = 9, maxText = 24 })

	-- A staff card's live line, on a light pill.
	local status = Instance.new("Frame")
	status.Name = "Status"
	status.BackgroundColor3 = cards.status
	status.BorderSizePixel = 0
	status.Visible = false
	Kit.corner(status, UDim.new(0.5, 0))
	status.Parent = frame
	local statusText = Kit.label(status, {
		name = "Text",
		size = UDim2.fromScale(0.9, 0.74),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = cards.dim,
		minText = 9,
		maxText = 20,
	})

	local button = Kit.button(frame, { name = "Buy", style = "go", rich = true, maxText = 34 })
	-- The green fill on a grey button: how much of the price you have. Under
	-- the button's gloss, icon and text (they are ZIndex 1 to 3).
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Visible = false
	fill.ZIndex = 0
	local go = Theme.Buttons.go
	Kit.gradient(fill, go.top, go.bottom, go.lip)
	local fillCorner = Kit.corner(fill, UDim.new(0, 8))
	fill.Parent = button
	button.Activated:Connect(function()
		onPressed()
	end)

	-- The spotlight's gold ring, just outside the card, over everything on it.
	local ring = Instance.new("Frame")
	ring.Name = "Spotlight"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.new(1, SPOTLIGHT_RING * 2, 1, SPOTLIGHT_RING * 2)
	ring.ZIndex = 5
	ring.Visible = false
	Kit.corner(ring, UDim.new(0, CORNER + SPOTLIGHT_RING))
	local ringStroke = Kit.stroke(ring, Theme.Colors.gold, 4)
	ring.Parent = frame
	local spotlightToken = 0

	frame.Parent = parent

	local placedRect: MenuLayout.Rect? = nil
	local placedKind: Kind = "small"
	local hasRibbon = false

	-- "LV 5" and the pips in `width` x `height` px: centred on a card, from
	-- the left on a row.
	local function layoutLevel(width: number, height: number, centred: boolean)
		local textWidth = math.floor(height * 2.4)
		local count = #pips
		local room = width - textWidth - 4 - (count - 1) * PIP_GAP
		local pip = math.clamp(math.floor(room / math.max(count, 1)), 3, height)
		local total = textWidth + 4 + count * pip + (count - 1) * PIP_GAP
		local x = if centred then math.max(0, math.floor((width - total) / 2)) else 0
		levelText.Position = UDim2.fromOffset(x, 0)
		levelText.Size = UDim2.fromOffset(textWidth, height)
		x += textWidth + 4
		local y = math.floor((height - pip) / 2)
		for _, each in pips do
			each.Position = UDim2.fromOffset(x, y)
			each.Size = UDim2.fromOffset(pip, pip)
			x += pip + PIP_GAP
		end
	end

	-- A row: the icon on the left, three lines in the middle (the name, the
	-- level or the ribbon's words, the numbers with the note after them) and
	-- the button on the right, all centred on the row's height.
	local function layoutRow(rect: MenuLayout.Rect)
		local w, h = rect.w, rect.h
		local pad = math.clamp(math.floor(h * 0.12), 6, 10)
		local buttonHeight = math.clamp(h - 2 * pad, Theme.MIN_TAP, 56)
		local buttonWidth = math.clamp(math.floor(w * 0.28), 104, 168)
		button.Position = UDim2.fromOffset(w - pad - buttonWidth, math.floor((h - buttonHeight) / 2))
		button.Size = UDim2.fromOffset(buttonWidth, buttonHeight)
		fillCorner.CornerRadius = UDim.new(0, math.floor(Theme.CORNER.Scale * buttonHeight))

		local side = math.min(h - 2 * pad, 64)
		icon.Position = UDim2.fromOffset(pad + 2, math.floor((h - side) / 2))
		icon.Size = UDim2.fromOffset(side, side)

		local x = pad + 2 + side + 10
		local textWidth = math.max(0, w - x - buttonWidth - pad - 10)
		local nameHeight = math.clamp(math.floor(h * 0.28), 14, 22)
		local levelHeight = math.clamp(math.floor(h * 0.2), 10, 15)
		local effectHeight = math.clamp(math.floor(h * 0.24), 12, 18)
		local y = math.floor((h - nameHeight - levelHeight - effectHeight - 2 * GAP) / 2)

		local nameWidth = textWidth
		if placedKind == "staffRow" then
			-- The live line on its pill at the end of the name line.
			nameWidth = math.floor(textWidth * 0.44)
			status.Position = UDim2.fromOffset(x + nameWidth + 6, y)
			status.Size = UDim2.fromOffset(math.max(0, textWidth - nameWidth - 6), nameHeight)
		end
		name.Position = UDim2.fromOffset(x, y)
		name.Size = UDim2.fromOffset(nameWidth, nameHeight)
		y += nameHeight + GAP

		level.Position = UDim2.fromOffset(x, y)
		level.Size = UDim2.fromOffset(textWidth, levelHeight)
		layoutLevel(textWidth, levelHeight, false)
		-- The ribbon's words go on a dark pill where the level would be.
		local ribbonHeight = levelHeight + 4
		ribbon.Position = UDim2.fromOffset(x, y - 2)
		ribbon.Size = UDim2.fromOffset(math.min(textWidth, ribbonHeight * 7), ribbonHeight)
		ribbonText.Size = UDim2.fromScale(0.92, 0.84) -- the pill is short: its words fill it
		ribbonText.Position = UDim2.fromScale(0.5, 0.5)
		y += levelHeight + GAP

		effect.Position = UDim2.fromOffset(x, y)
		effect.Size = UDim2.fromOffset(textWidth, effectHeight)
	end

	-- Lays the card out in its rect: the button at the bottom, the lines
	-- above it from the bottom up, and the icon as big as the rest allows.
	-- A row has its own layout (layoutRow).
	local function layout()
		local rect = placedRect
		if rect == nil then
			return
		end
		local row = isRow(placedKind)
		local align = if row then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		name.TextXAlignment = align
		effect.TextXAlignment = align
		square.Visible = not row -- a card's ribbon is a band, square at the bottom; a row's is a pill
		frame.Position = UDim2.fromOffset(rect.x, rect.y)
		frame.Size = UDim2.fromOffset(rect.w, rect.h)
		if row then
			note.Visible = false -- a row puts the note after the numbers
			layoutRow(rect)
			return
		end
		local sizes = SIZES[placedKind]
		local w, h = rect.w, rect.h
		local pad = math.max(6, math.floor(w * sizes.pad))
		local inner = w - 2 * pad

		local buttonHeight = px(sizes.button, h)
		local y = h - pad - buttonHeight
		button.Position = UDim2.fromOffset(pad, y)
		button.Size = UDim2.fromOffset(inner, buttonHeight)
		fillCorner.CornerRadius = UDim.new(0, math.floor(Theme.CORNER.Scale * buttonHeight))
		y -= 5

		-- Takes `height` px off the bottom of the room left; returns its top.
		local function slot(height: number): number
			local top = y - height
			y = top - GAP
			return top
		end
		local function put(object: GuiObject, height: number)
			object.Position = UDim2.fromOffset(pad, slot(height))
			object.Size = UDim2.fromOffset(inner, height)
		end

		local statusSize = sizes.status
		if statusSize then
			put(status, px(statusSize, h))
		end
		local noteSize = sizes.note
		if noteSize then
			put(note, px(noteSize, h))
		end
		note.Visible = noteSize ~= nil
		put(effect, px(sizes.effect, h))
		-- A ribbon card hides its level, so its icon takes the level's room
		-- too and stays as big as the bought cards' icons next to it.
		local levelHeight = px(sizes.level, h)
		if not hasRibbon then
			put(level, levelHeight)
		end
		layoutLevel(inner, levelHeight, true)
		put(name, px(sizes.name, h))

		local ribbonHeight = px(sizes.ribbon, h)
		ribbon.Position = UDim2.fromOffset(0, 0)
		ribbon.Size = UDim2.fromOffset(w, ribbonHeight)
		ribbonText.Size = UDim2.fromScale(0.9, 0.68)
		ribbonText.Position = UDim2.fromScale(0.5, 0.54)
		local top = if hasRibbon then ribbonHeight + 4 else pad
		local room = y + GAP - 2 - top
		local side = math.max(0, math.min(inner, room))
		icon.Position = UDim2.fromOffset(math.floor((w - side) / 2), top + math.floor((room - side) / 2))
		icon.Size = UDim2.fromOffset(side, side)
	end

	local function place(rect: MenuLayout.Rect, kind: Kind)
		placedRect = rect
		placedKind = kind
		layout()
	end

	local function draw(row: UpgradeRows.Row, look: Look)
		local ribbonWords = row.ribbon
		local showRibbon = ribbonWords ~= nil
		if showRibbon ~= hasRibbon then
			hasRibbon = showRibbon
			layout() -- the icon moves down under the ribbon
		end
		ribbon.Visible = showRibbon
		setText(ribbonText, ribbonWords or "")

		setText(name, row.name)
		level.Visible = not showRibbon
		setText(levelText, `LV {row.level}`)
		for index, pip in pips do
			local color = if index <= row.level then Theme.Cards.pipOn else Theme.Cards.pipOff
			if pip.BackgroundColor3 ~= color then
				pip.BackgroundColor3 = color
			end
		end
		local noteText = row.effect.note or look.note or ""
		local effectLine = effectText(row.effect)
		if isRow(placedKind) and noteText ~= "" then
			effectLine ..= `  <font color="#{DIM_HEX}">· {noteText}</font>`
		end
		Kit.write(effect, effectLine)
		setText(note, noteText)

		local live = look.status
		status.Visible = live ~= nil and (placedKind == "staff" or placedKind == "staffRow")
		if live then
			setText(statusText, live.text)
			setColor(statusText, if live.busy then Theme.Cards.busy else Theme.Cards.dim)
		end

		local price = row.price
		local style: Theme.ButtonStyle
		local text: string
		local filled = 0
		if row.verb == "MAX" or price == nil then
			style, text = "dark", "MAX"
		elseif look.waiting then
			style, text = "disabled", "..."
		elseif row.affordable then
			style, text = "go", `{row.verb} {priceText(price)}`
		else
			style, text = "disabled", `{row.verb} {priceText(price)}`
			filled = row.progress
		end
		Kit.styleButton(button, style)
		if button.Text ~= text then
			button.Text = text
		end
		fill.Visible = filled > 0
		if filled > 0 then
			fill.Size = UDim2.fromScale(filled, 1)
		end
	end

	-- The ring pulses SPOTLIGHT_PULSES times (about 2 s), then goes; with
	-- reduced motion it stays lit for as long instead. Again restarts it.
	local function spotlight()
		spotlightToken += 1
		local token = spotlightToken
		local still = function(): boolean
			return spotlightToken == token and ring.Parent ~= nil
		end
		ringStroke.Transparency = 0
		ring.Visible = true
		Kit.pop(frame, 1.04)
		task.spawn(function()
			for _ = 1, SPOTLIGHT_PULSES do
				if not GuiService.ReducedMotionEnabled then
					Kit.tween(ringStroke, "spotlight", SPOTLIGHT_PULSE, { Transparency = 0.8 })
				end
				task.wait(SPOTLIGHT_PULSE.Time)
				if not still() then
					return
				end
				if not GuiService.ReducedMotionEnabled then
					Kit.tween(ringStroke, "spotlight", SPOTLIGHT_PULSE, { Transparency = 0 })
				end
				task.wait(SPOTLIGHT_PULSE.Time)
				if not still() then
					return
				end
			end
			ring.Visible = false
		end)
	end

	return { frame = frame, button = button, place = place, draw = draw, spotlight = spotlight }
end

return UpgradeCards
