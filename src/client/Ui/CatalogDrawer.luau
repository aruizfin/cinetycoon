--!strict
-- CatalogDrawer: build mode's catalog (docs/05-UI.md 5.3, 5.4). A drawer
-- along the bottom of the screen: tabs on top, one row of cards under them
-- that scrolls sideways. It slides up when build mode opens. While you
-- place, move or look at something you built, it slides down to its tab
-- strip so you can see the floor, and comes back when you are browsing
-- again.
--
-- It only draws. BuildController says which cards to show and what each
-- one says (Shared/Logic/CatalogCards), and gets the taps back. Under the
-- tabs it shows either the cards or other content (the Paint tab's palette,
-- Ui/PaintPalette) in `body`; with content it is a little taller on a phone,
-- so two rows of 44 px chips fit.
--
-- A tab with many cards gets a row of chips between the tabs and the
-- cards (D-043, docs/21 section 6): ALL, then the tab's groups (ROWS,
-- COMFY, FUN...). The picked chip is gold. The drawer grows by the row, so
-- the cards keep their size.
--
-- A card shows its item's picture (Logic/CardPictures, D-043) once that
-- page is uploaded, and the item's icon (Logic/IconAtlas) until then.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildHud = require(Logic:WaitForChild("BuildHud"))
local CardPictures = require(Logic:WaitForChild("CardPictures"))
local CatalogCards = require(Logic:WaitForChild("CatalogCards"))
local Format = require(Logic:WaitForChild("Format"))
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local CARD_WIDTH = 1.06 -- a card's width, per pixel of its height
local CARD_LEAST = 90 -- and at least this many px: "Arcade Machine" in letters of 15 px, on a phone
local INSET = BuildHud.INSET -- px inside the drawer
local RIM = 6 -- px: the frame's red edge and gold line (Logic/Skin.FRAME_EDGE); what scrolls goes under them
local SIDE = 5 -- px between them and what is in it
local LOWER = 4 -- px the cards leave more under them than over them, where the frame's edge is
local DIM = 0.5 -- transparency of a card you can't place now (land, limit)
local DOT = 0.17 -- the paint dot's size, per pixel of the card's height
local DOT_TOP = 0.25 -- where it starts, per pixel of the card's height: under the badge's ribbon
local RIBBON = 0.16 -- the badge's ribbon across the top, per pixel of the card's height
local RIBBON_LETTERS = 1.25 -- its letters' box, per pixel of its height: capitals and digits have no tails, so they fill it
local MARK = 1.3 -- the star or pin beside them: it sticks out of the ribbon a little
local MARK_GAP = 0.15
-- The picture's box, per pixel of the card's height: its top and height,
-- above the name. Under a ribbon it starts below the ribbon.
local PICTURE_TOP, PICTURE_HEIGHT = 0.06, 0.46
local RIBBON_PICTURE_TOP, RIBBON_PICTURE_HEIGHT = 0.2, 0.33
local NAME_MIDDLE, NAME_HEIGHT = 0.62, 0.25 -- the name's box; the font's air over and under it lies on the picture and the price
local COMPACT_TAB = 2.6 -- a tab narrower than this many times its height shows only its icon
local BULBS = 0.045 -- the marquee bulbs on the drawer's top edge, per pixel of its height
local CHIP_LETTER = 0.34 -- a chip's width per letter of its name, per pixel of its height...
local CHIP_ENDS = 0.8 -- ...plus this for its rounded ends
local ALL_CHIP = "All"
local STATUS_HEIGHT = 0.3 -- the most the hint's plate may take, per pixel of the drawer's height
local OVER_BULBS = 4 -- px it keeps from the bulbs on the drawer's edge

export type Item = {
	id: string,
	name: string,
	icon: string, -- "rbxassetid://..." picture, or "" for the item's IconAtlas icon
}

-- "open": tabs and cards. "tabs": only the tab strip shows (placing,
-- moving, something selected). "hidden": build mode is closed.
export type State = "open" | "tabs" | "hidden"

-- What shows under the tabs: the cards, or `body` (other content).
export type Content = "cards" | "body"

export type Options = {
	gui: ScreenGui,
	categories: { string },
	onTab: (category: string) -> (),
	onCard: (id: string) -> (),
	onChip: (group: string?) -> (), -- a chip: its group, or nil for ALL
}

export type Drawer = {
	frame: Frame,
	status: TextLabel, -- a hint on a plate just above the drawer (BuildController's; Kit.note)
	body: Frame, -- where the cards are, for other content (setContent "body")
	setTab: (category: string) -> (),
	setItems: (items: { Item }) -> (),
	update: (id: string, card: CatalogCards.Card, picked: boolean) -> (),
	-- A dot on a card in the colour a new one comes in (D-030), or none.
	setDot: (id: string, color: Color3?) -> (),
	setState: (state: State) -> (),
	-- ...where it rests in build mode's mode `mode`, looking for land or not
	-- (BuildHud.drawerState).
	rest: (mode: string, forLand: boolean) -> (),
	setContent: (content: Content) -> (),
	-- The open tab's chips (`groups`, after ALL) with `picked` gold (nil:
	-- ALL), or none (nil groups): the row goes and the drawer shrinks back.
	setChips: (groups: { string }?, picked: string?) -> (),
	-- The screen, and its top edge's GUI pixel rows in each state and where it
	-- is going now: what stands above it is laid out from these
	-- (Logic/BuildHud).
	tops: () -> (BuildHud.Screen, BuildHud.Drawer),
	-- Puts the hint just above it, clear of `boxes` (GUI pixels).
	placeStatus: (boxes: { BuildHud.Box }) -> (),
}

type CardView = {
	button: TextButton,
	picture: GuiObject,
	name: TextLabel,
	pill: Frame, -- the green price pill (red when you can't afford it)
	price: TextLabel,
	badge: Frame, -- the ribbon across the top: "Swap", a star and "+15", a pin and "6 tiles"
	badgeText: TextLabel,
	mark: GuiObject, -- the star or the pin
	dot: Frame,
}

local CatalogDrawer = {}

-- A sideways scroller whose children are sized by its height (a scale: the
-- cards, the chips). AutomaticCanvasSize doesn't count such children, so the
-- canvas stayed as wide as the screen and whatever was past its edge was out
-- of reach (catalog test of D-043: the Walls tab's last 2 cards on a PC, and
-- many more on a phone). The canvas follows the layout instead, plus the
-- padding on its two sides.
local function fitCanvas(scroller: ScrollingFrame, layout: UIListLayout, sides: number)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.None
	local function fit()
		scroller.CanvasSize = UDim2.fromOffset(math.ceil(layout.AbsoluteContentSize.X) + sides, 0)
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	fit()
end

local function setPictureTransparency(picture: GuiObject, value: number)
	if picture:IsA("ImageLabel") then
		picture.ImageTransparency = value
	elseif picture:IsA("TextLabel") then
		picture.TextTransparency = value
	end
end

local function makeCard(parent: Instance, item: Item, order: number, onCard: (id: string) -> ()): CardView
	-- A light card with a plum outline (gold while picked, Kit.highlight).
	local button = Instance.new("TextButton")
	button.Name = item.id
	button.AutoButtonColor = false
	button.Text = ""
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(CARD_WIDTH, 1)
	local least = Instance.new("UISizeConstraint")
	least.MinSize = Vector2.new(CARD_LEAST, 0)
	least.Parent = button
	button.LayoutOrder = order
	Kit.surface(button, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0.12, 0))

	local picture: GuiObject
	local page, x, y, w, h = CardPictures.find(item.id)
	if item.icon ~= "" or page ~= nil then
		local image = Instance.new("ImageLabel")
		image.Name = "Picture"
		image.BackgroundTransparency = 1
		if item.icon ~= "" then
			image.Image = item.icon
		elseif page ~= nil then
			image.Image = page
			-- Only the picture's box, not its whole cell: a wide picture (a row
			-- of seats, a floor) fills the card's width.
			image.ImageRectOffset = Vector2.new(x, y)
			image.ImageRectSize = Vector2.new(w, h)
		end
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = button
		picture = image
	else
		picture = Kit.icon(button, IconAtlas.forItem(item.id), { name = "Picture" })
	end
	picture.AnchorPoint = Vector2.new(0.5, 0)
	picture.Position = UDim2.fromScale(0.5, PICTURE_TOP)
	picture.Size = UDim2.fromScale(0.74, PICTURE_HEIGHT)
	local name = Kit.label(button, {
		name = "ItemName",
		text = item.name,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, NAME_MIDDLE),
		size = UDim2.fromScale(0.96, NAME_HEIGHT),
		color = Theme.Colors.ink,
		minText = 9,
		maxText = 18,
	})
	-- The price on a green pill along the bottom.
	local pill = Instance.new("Frame")
	pill.Name = "PricePill"
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.fromScale(0.5, 0.95)
	pill.Size = UDim2.fromScale(0.8, 0.22)
	local go = Theme.Buttons.go
	Kit.surface(pill, go.top, go.bottom, UDim.new(0.5, 0), 2)
	pill.Parent = button
	local price = Kit.label(pill, {
		name = "Price",
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		size = UDim2.fromScale(0.9, 1),
		minText = 10,
		maxText = 20,
		stroke = true,
	})
	-- A ribbon across the top for a badge that comes with a price: "Swap" on
	-- a counter style, a star and "+15", or a pin and "6 tiles". A badge
	-- without a price ("1/1", "Full", "Swap" at the cap) takes the price's
	-- place instead (drawer.update). Inset a little so it stays inside the
	-- rounded corners.
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 3)
	badge.Size = UDim2.new(1, -6, RIBBON, 0)
	badge.ZIndex = 2
	badge.Visible = false
	Kit.surface(badge, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.3, 0), 1.5)
	badge.Parent = button
	local mark = Kit.icon(badge, "star", { name = "Mark", anchor = Vector2.new(0.5, 0.5) })
	mark.SizeConstraint = Enum.SizeConstraint.RelativeYY
	mark.Size = UDim2.fromScale(MARK, MARK)
	mark.ZIndex = 3
	mark.Visible = false
	local badgeText =
		Kit.label(badge, { name = "Text", anchor = Vector2.new(0.5, 0.5), minText = 9, maxText = 16 })
	badgeText.ZIndex = 3
	-- The mark and the words stand together in the middle.
	local function centre()
		local tall = badge.AbsoluteSize.Y
		local taken = if mark.Visible then math.floor(tall * (MARK + MARK_GAP)) else 0
		badgeText.Size = UDim2.new(0.94, -taken, RIBBON_LETTERS, 0)
		badgeText.Position = UDim2.new(0.5, taken // 2, 0.5, 0)
		local half = math.ceil(badgeText.TextBounds.X / 2)
		mark.Position = UDim2.new(0.5, taken // 2 - half - math.floor(tall * (MARK_GAP + MARK / 2)), 0.5, 0)
	end
	badge:GetPropertyChangedSignal("AbsoluteSize"):Connect(centre)
	badgeText:GetPropertyChangedSignal("TextBounds"):Connect(centre)
	mark:GetPropertyChangedSignal("Visible"):Connect(centre)
	centre()
	-- The paint a new one comes in (D-030): a round dot at the picture's top
	-- right, under the ribbon, so it never covers what that says.
	local dot = Instance.new("Frame")
	dot.Name = "PaintDot"
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, -5, DOT_TOP, 0)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	dot.Size = UDim2.fromScale(DOT, DOT)
	dot.ZIndex = 3
	dot.Visible = false
	dot.Parent = button
	Kit.corner(dot, UDim.new(0.5, 0))
	Kit.stroke(dot, Theme.Colors.ink, 2)

	button.Activated:Connect(function()
		Kit.press(button)
		onCard(item.id)
	end)
	button.Parent = parent
	return {
		button = button,
		picture = picture,
		name = name,
		pill = pill,
		price = price,
		badge = badge,
		badgeText = badgeText,
		mark = mark,
		dot = dot,
	}
end

function CatalogDrawer.mount(options: Options): Drawer
	local gui = options.gui
	local frame = Instance.new("Frame")
	frame.Name = "Catalog"
	frame.Active = true -- a tap on the drawer never reaches the floor behind it
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Visible = false
	Kit.surface(frame, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0, 14), 3)
	-- Marquee bulbs along the top edge (they chase while the drawer shows).
	Kit.bulbs(frame, { count = 32, y = 0, size = BULBS, from = 0.02, to = 0.98 })

	-- The hint line rides on top of the drawer, so it stays just above it
	-- when the drawer slides down (placeStatus).
	local status = Kit.note(frame, { name = "Status", anchor = Vector2.new(0, 1), low = true, pops = true })
	status.Visible = false

	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Parent = frame
	-- `top` and `bottom` px over and under what is in `holder`, and room
	-- between it and the frame at its sides.
	local function pad(holder: GuiObject, sides: number, top: number, bottom: number)
		local padding = Kit.padding(holder, sides)
		padding.PaddingTop = UDim.new(0, top)
		padding.PaddingBottom = UDim.new(0, bottom)
	end
	pad(tabs, RIM + SIDE, INSET + 2, INSET - 2)
	local tabsLayout = Instance.new("UIListLayout")
	tabsLayout.FillDirection = Enum.FillDirection.Horizontal
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.Padding = UDim.new(0, INSET)
	tabsLayout.Parent = tabs

	local tabButtons: { [string]: TextButton } = {}
	local count = #options.categories
	for index, category in options.categories do
		local tab = Kit.button(tabs, {
			name = category,
			text = category,
			icon = IconAtlas.TABS[category] or IconAtlas.FALLBACK,
			order = index,
			size = UDim2.new(1 / count, -INSET * (count - 1) / count, 1, 0),
			maxText = 18,
		})
		tab.Activated:Connect(function()
			options.onTab(category)
		end)
		tabButtons[category] = tab
	end
	-- On a narrow screen (a phone) the tabs show only their icons.
	local function fitTabs()
		for category, tab in tabButtons do
			local size = tab.AbsoluteSize
			local compact = size.Y > 0 and size.X < size.Y * COMPACT_TAB
			local text = if compact then "" else category
			if tab.Text ~= text then
				tab.Text = text
			end
		end
	end
	tabs:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTabs)

	-- The chip row (D-043): scrolls sideways when the chips don't fit.
	local chipRow = Instance.new("ScrollingFrame")
	chipRow.Name = "Chips"
	chipRow.BackgroundTransparency = 1
	chipRow.BorderSizePixel = 0
	chipRow.ScrollingDirection = Enum.ScrollingDirection.X
	chipRow.ScrollBarThickness = 0
	chipRow.Visible = false
	chipRow.Parent = frame
	pad(chipRow, SIDE, 2, 2 * INSET - 2) -- the tab strip's own inset is above it
	local chipLayout = Instance.new("UIListLayout")
	chipLayout.FillDirection = Enum.FillDirection.Horizontal
	chipLayout.SortOrder = Enum.SortOrder.LayoutOrder
	chipLayout.Padding = UDim.new(0, INSET)
	chipLayout.Parent = chipRow
	fitCanvas(chipRow, chipLayout, 2 * SIDE)

	local cards = Instance.new("ScrollingFrame")
	cards.Name = "Cards"
	cards.BackgroundTransparency = 1
	cards.BorderSizePixel = 0
	cards.ScrollingDirection = Enum.ScrollingDirection.X
	cards.ScrollBarThickness = 4
	-- The bar lies over the bottom padding, not under it: a bar that took
	-- room would shrink the cards, and so the canvas, and could take itself
	-- away again.
	cards.HorizontalScrollBarInset = Enum.ScrollBarInset.None
	cards.Parent = frame
	pad(cards, SIDE, INSET - LOWER, INSET + LOWER)
	local cardsLayout = Instance.new("UIListLayout")
	cardsLayout.FillDirection = Enum.FillDirection.Horizontal
	cardsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardsLayout.Padding = UDim.new(0, 8)
	cardsLayout.Parent = cards
	fitCanvas(cards, cardsLayout, 2 * SIDE)

	-- Other content (the Paint tab's palette) goes here, where the cards are.
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Visible = false
	body.Parent = frame
	pad(body, RIM + SIDE, INSET, INSET)

	local views: { [string]: CardView } = {}
	local chips: { [string]: TextButton } = {} -- by group ("All" for ALL)
	local chipGroups: { string }? = nil -- the groups the chips show, nil: no chips
	local goldChip = ALL_CHIP -- the picked one
	local state: State = "hidden"
	local content: Content = "cards"
	local sliding = false

	-- The cards or the body, while the drawer is open (or sliding).
	local function showContent(on: boolean)
		cards.Visible = on and content == "cards"
		chipRow.Visible = on and content == "cards" and chipGroups ~= nil
		body.Visible = on and content == "body"
	end

	-- Brings the picked chip into view. On a phone it may be past the row's
	-- edge when no tap picked it: an award's PLACE IT picks AWARDS, the last
	-- one (D-093).
	local function revealChip()
		task.spawn(function()
			for _ = 1, 3 do -- new chips and their canvas take a frame or two to settle
				task.wait()
				local chip: TextButton? = chips[goldChip]
				if chip == nil then
					return
				end
				local left = chip.AbsolutePosition.X - chipRow.AbsolutePosition.X - SIDE
				local past = left + chip.AbsoluteSize.X + 2 * SIDE - chipRow.AbsoluteSize.X
				local move = if left < 0 then left elseif past > 0 then past else 0
				if move ~= 0 then
					chipRow.CanvasPosition += Vector2.new(move, 0)
				end
			end
		end)
	end

	-- What it shows, as Logic/BuildHud counts its height.
	local function look(): "cards" | "chips" | "paint"
		return if content == "body" then "paint" elseif chipGroups ~= nil then "chips" else "cards"
	end

	-- The drawer's height and its tab strip's, in px, from the screen's
	-- height (so a slide's goal never waits for a layout pass).
	local function heights(): (number, number)
		return BuildHud.drawerHeight(gui.AbsoluteSize.Y, look())
	end

	-- Where the drawer's bottom edge goes for `wanted`: open, pushed down
	-- so only the tab strip shows, or just below the screen.
	local function positionFor(wanted: State): UDim2
		local height, strip = heights()
		local drop = if wanted == "open"
			then 0
			elseif wanted == "tabs" then height - strip
			else height + Theme.PADDING
		return UDim2.new(0.5, 0, 1, -Theme.PADDING + math.floor(drop))
	end

	local function layout()
		local height, strip = heights()
		local chipsTall = if look() == "chips" then BuildHud.CHIP_ROW else 0
		frame.Size = UDim2.new(1, -2 * Theme.PADDING, 0, height)
		tabs.Size = UDim2.new(1, 0, 0, strip)
		chipRow.Position = UDim2.fromOffset(RIM, strip)
		chipRow.Size = UDim2.new(1, -2 * RIM, 0, chipsTall)
		cards.Position = UDim2.fromOffset(RIM, strip + chipsTall)
		cards.Size = UDim2.new(1, -2 * RIM, 1, -(strip + chipsTall))
		body.Position = UDim2.fromOffset(0, strip)
		body.Size = UDim2.new(1, 0, 1, -strip)
		if not sliding then
			frame.Position = positionFor(state)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	local drawer = {} :: Drawer
	drawer.frame = frame
	drawer.status = status
	drawer.body = body

	function drawer.setTab(category: string)
		for name, tab in tabButtons do
			Kit.styleButton(tab, if name == category then "gold" else "plain")
		end
	end

	function drawer.setItems(items: { Item })
		for _, view in views do
			view.button:Destroy()
		end
		table.clear(views)
		local oneSize = Kit.oneSize() -- the names, on every card of this list
		for index, item in items do
			local view = makeCard(cards, item, index, options.onCard)
			oneSize(view.name)
			views[item.id] = view
		end
		cards.CanvasPosition = Vector2.zero
	end

	-- What a card says now. Changes it in place (never rebuilds it), so a tap
	-- is never lost to a refresh.
	function drawer.update(id: string, card: CatalogCards.Card, picked: boolean)
		local view = views[id]
		if view == nil then
			return
		end
		local kind = card.kind
		local price = card.price
		local badge = card.badge
		-- A badge with no price ("1/1", "Full", "Swap" at the cap) goes where
		-- the price would be, so the picture keeps its full size. One with a
		-- price ("Swap" and a counter style's price, "6 tiles") is a ribbon.
		local inPill = badge ~= nil and price == nil
		local ribbon = badge ~= nil and not inPill
		view.price.Text = if inPill
			then badge or ""
			elseif price == nil then ""
			elseif price == 0 then "Free"
			else Format.price(price)
		view.pill.Visible = price ~= nil or inPill
		-- Green, red when you can't afford it, or the ribbon's plum for a badge.
		if inPill then
			Kit.gradient(view.pill, Theme.Colors.pillTop, Theme.Colors.pillBottom)
		else
			local pill = if kind == "expensive" then Theme.Buttons.stop else Theme.Buttons.go
			Kit.gradient(view.pill, pill.top, pill.bottom)
		end
		-- Cinema stars (D-082): a decoration's ribbon says what one more adds
		-- (a star and "+15"), or in grey that enough of it count ("Max").
		-- Another badge's ribbon comes first.
		local appealText = if ribbon then nil else CatalogCards.appealText(card.appeal)
		if appealText and (card.appeal or 0) <= 0 then
			Kit.gradient(view.badge, Theme.Buttons.disabled.top, Theme.Buttons.disabled.bottom)
		else
			Kit.gradient(view.badge, Theme.Colors.pillTop, Theme.Colors.pillBottom)
		end
		ribbon = ribbon or appealText ~= nil
		-- With a ribbon, the picture moves down under it, a little smaller, so
		-- the ribbon never hides its top (catalog test note 2).
		view.picture.Position = UDim2.fromScale(0.5, if ribbon then RIBBON_PICTURE_TOP else PICTURE_TOP)
		view.picture.Size = UDim2.fromScale(0.74, if ribbon then RIBBON_PICTURE_HEIGHT else PICTURE_HEIGHT)
		view.badge.Visible = ribbon
		view.badgeText.Text = if appealText then appealText elseif ribbon then badge or "" else ""
		Kit.setIcon(view.mark, if appealText then "star" else "pin")
		view.mark.Visible = appealText ~= nil or kind == "land"
		local dim = kind == "land" or kind == "limit" or kind == "goal"
		view.button.BackgroundTransparency = if dim then DIM else 0
		setPictureTransparency(view.picture, if dim then DIM elseif kind == "expensive" then 0.4 else 0)
		view.name.TextTransparency = if dim then 0.35 else 0
		view.price.TextTransparency = if dim then 0.35 else 0
		Kit.highlight(view.button, picked)
	end

	function drawer.setDot(id: string, color: Color3?)
		local view = views[id]
		if view == nil then
			return
		end
		view.dot.Visible = color ~= nil
		if color then
			view.dot.BackgroundColor3 = color
		end
	end

	function drawer.setChips(groups: { string }?, picked: string?)
		local same = groups ~= nil and chipGroups ~= nil and #groups == #chipGroups
		if same and groups and chipGroups then
			for index, group in groups do
				if chipGroups[index] ~= group then
					same = false
					break
				end
			end
		end
		if not same then
			for _, chip in chips do
				chip:Destroy()
			end
			table.clear(chips)
			chipGroups = if groups then table.clone(groups) else nil
			if groups then
				local all = { ALL_CHIP }
				table.move(groups, 1, #groups, 2, all)
				for index, group in all do
					local chip = Kit.button(chipRow, {
						name = group,
						text = group,
						order = index,
						size = UDim2.fromScale(CHIP_ENDS + CHIP_LETTER * #group, 1),
						maxText = 18,
					})
					chip.SizeConstraint = Enum.SizeConstraint.RelativeYY
					chip.Activated:Connect(function()
						options.onChip(if index == 1 then nil else group)
					end)
					chips[group] = chip
				end
				chipRow.CanvasPosition = Vector2.zero
			end
			layout()
			showContent(state == "open")
		end
		goldChip = picked or ALL_CHIP
		for group, chip in chips do
			Kit.styleButton(chip, if group == goldChip then "gold" else "plain")
		end
		revealChip()
	end

	function drawer.tops(): (BuildHud.Screen, BuildHud.Drawer)
		local size = gui.AbsoluteSize
		local screen: BuildHud.Screen =
			{ width = size.X, height = size.Y, tap = Theme.tapSize(size.Y), pad = Theme.PADDING }
		return screen, BuildHud.drawer(screen, look(), state == "tabs")
	end

	function drawer.placeStatus(boxes: { BuildHud.Box })
		local screen, tops = drawer.tops()
		local height = heights()
		local box = BuildHud.hint(screen, tops, math.floor(height * STATUS_HEIGHT), boxes)
		status.Position = UDim2.fromOffset(box.x0 - Theme.PADDING, box.y1 - tops.now - OVER_BULBS)
		status.Size = UDim2.fromOffset(box.x1 - box.x0, box.y1 - box.y0 - OVER_BULBS)
	end

	-- Cards or other content under the tabs. Takes effect at once.
	function drawer.setContent(wanted: Content)
		if wanted == content then
			return
		end
		content = wanted
		layout()
		showContent(state == "open")
	end

	function drawer.setState(wanted: State)
		if wanted == state then
			return
		end
		local was = state
		state = wanted
		Kit.forget(frame)
		sliding = false
		if wanted == "hidden" then
			frame.Visible = false
			frame.Position = positionFor("hidden")
			return
		end
		showContent(true) -- open, or until the slide down ends
		if was == "hidden" then
			frame.Position = positionFor("hidden") -- slides up from below the screen (5.1)
			frame.Visible = true
		end
		local goal = positionFor(wanted)
		if GuiService.ReducedMotionEnabled then
			frame.Position = goal
			showContent(wanted == "open")
			return
		end
		sliding = true
		local tween = Kit.tween(frame, "position", Theme.Tweens.slide, { Position = goal })
		tween.Completed:Connect(function(playback)
			if playback ~= Enum.PlaybackState.Completed then
				return -- a newer slide took over
			end
			sliding = false
			-- Collapsed, the cards sit below the screen's safe area: hide them.
			showContent(state == "open")
		end)
	end

	function drawer.rest(mode: string, forLand: boolean)
		drawer.setState(BuildHud.drawerState(mode, forLand))
	end

	frame.Position = positionFor("hidden")
	frame.Parent = gui
	return drawer
end

return CatalogDrawer
