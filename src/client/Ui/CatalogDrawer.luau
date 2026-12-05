--!strict
-- CatalogDrawer: build mode's catalog (docs/05-UI.md 5.3, 5.4). A drawer
-- along the bottom of the screen: tabs on top, one row of cards under them
-- that scrolls sideways. It slides up when build mode opens. While you
-- place, move or look at something you built, it slides down to its tab
-- strip so you can see the floor, and comes back when you are browsing
-- again.
--
-- It only draws. BuildController says which cards to show and what each
-- one says (Shared/Logic/CatalogCards), and gets the taps back.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local CatalogCards = require(Logic:WaitForChild("CatalogCards"))
local Format = require(Logic:WaitForChild("Format"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local DRAWER_HEIGHT = 0.3 -- share of the screen's height, open (section 5.3)
local MIN_HEIGHT = 144 -- px: on a phone's 340 px of game, room for 44 px tabs and readable cards
local MAX_HEIGHT = 240 -- px: a big monitor does not get huge cards
local TABS_SHARE = 0.3 -- of the drawer's height: the tab strip...
local TABS_MAX = 60 -- ...at most this, in px, and at least 44 px buttons plus INSET above and below
local CARD_WIDTH = 0.9 -- a card's width, per pixel of its height
local INSET = 6 -- px inside the drawer
local DIM = 0.5 -- transparency of a card you can't place now (land, limit)

export type Item = {
	id: string,
	name: string,
	icon: string, -- "rbxassetid://..." picture, or "" for the Theme emoji
}

-- "open": tabs and cards. "tabs": only the tab strip shows (placing,
-- moving, something selected). "hidden": build mode is closed.
export type State = "open" | "tabs" | "hidden"

export type Options = {
	gui: ScreenGui,
	categories: { string },
	onTab: (category: string) -> (),
	onCard: (id: string) -> (),
}

export type Drawer = {
	frame: Frame,
	status: TextLabel, -- a one-line hint just above the drawer (BuildController's)
	setTab: (category: string) -> (),
	setItems: (items: { Item }) -> (),
	update: (id: string, card: CatalogCards.Card, picked: boolean) -> (),
	setState: (state: State) -> (),
}

type CardView = {
	button: TextButton,
	picture: GuiObject,
	name: TextLabel,
	price: TextLabel,
	badge: TextLabel,
	stroke: UIStroke,
}

local CatalogDrawer = {}

local function setPictureTransparency(picture: GuiObject, value: number)
	if picture:IsA("ImageLabel") then
		picture.ImageTransparency = value
	elseif picture:IsA("TextLabel") then
		picture.TextTransparency = value
	end
end

local function makeCard(parent: Instance, item: Item, order: number, onCard: (id: string) -> ()): CardView
	local button = Instance.new("TextButton")
	button.Name = item.id
	button.AutoButtonColor = false
	button.Text = ""
	button.BackgroundColor3 = Theme.Colors.row
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Size = UDim2.fromScale(CARD_WIDTH, 1)
	button.LayoutOrder = order
	Kit.corner(button, UDim.new(0.12, 0))
	local stroke = Kit.stroke(button, Theme.Colors.gold, 3)
	stroke.Enabled = false

	local picture: GuiObject
	if item.icon ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Picture"
		image.BackgroundTransparency = 1
		image.Image = item.icon
		image.ScaleType = Enum.ScaleType.Fit
		image.AnchorPoint = Vector2.new(0.5, 0)
		image.Position = UDim2.fromScale(0.5, 0.06)
		image.Size = UDim2.fromScale(0.8, 0.46)
		image.Parent = button
		picture = image
	else
		picture = Kit.label(button, {
			name = "Picture",
			text = Theme.ItemIcons[item.id] or Theme.Icons.item,
			anchor = Vector2.new(0.5, 0),
			position = UDim2.fromScale(0.5, 0.06),
			size = UDim2.fromScale(0.8, 0.46),
			maxText = 64,
		})
	end
	local name = Kit.label(button, {
		name = "ItemName",
		text = item.name,
		anchor = Vector2.new(0.5, 0),
		position = UDim2.fromScale(0.5, 0.54),
		size = UDim2.fromScale(0.94, 0.2),
		minText = 9,
		maxText = 18,
	})
	local price = Kit.label(button, {
		name = "Price",
		anchor = Vector2.new(0.5, 0),
		position = UDim2.fromScale(0.5, 0.76),
		size = UDim2.fromScale(0.94, 0.2),
		minText = 10,
		maxText = 20,
	})
	-- A ribbon across the top: "1/1", "4/4", "FULL", "📍 6 tiles". Inset a
	-- little so it stays inside the card's rounded corners.
	local badge = Kit.label(button, {
		name = "Badge",
		anchor = Vector2.new(0.5, 0),
		position = UDim2.new(0.5, 0, 0, 3),
		size = UDim2.new(1, -6, 0.2, 0),
		minText = 9,
		maxText = 16,
	})
	badge.BackgroundTransparency = 0.15
	badge.BackgroundColor3 = Theme.Colors.panel
	badge.ZIndex = 2
	badge.Visible = false
	Kit.corner(badge, UDim.new(0.3, 0))

	button.Activated:Connect(function()
		Kit.press(button)
		onCard(item.id)
	end)
	button.Parent = parent
	return {
		button = button,
		picture = picture,
		name = name,
		price = price,
		badge = badge,
		stroke = stroke,
	}
end

function CatalogDrawer.mount(options: Options): Drawer
	local gui = options.gui
	local frame = Instance.new("Frame")
	frame.Name = "Catalog"
	frame.Active = true -- a tap on the drawer never reaches the floor behind it
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.new(1, -2 * Theme.PADDING, DRAWER_HEIGHT, 0)
	frame.BackgroundColor3 = Theme.Colors.panel
	frame.BackgroundTransparency = Theme.Colors.panelTransparency
	frame.Visible = false
	Kit.corner(frame, UDim.new(0, 14))
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(0, MIN_HEIGHT)
	limits.MaxSize = Vector2.new(math.huge, MAX_HEIGHT)
	limits.Parent = frame

	-- The hint line rides on top of the drawer, so it stays just above it
	-- when the drawer slides down. Narrow enough to clear the action bar on
	-- the right.
	local status = Kit.label(frame, {
		name = "Status",
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 0, -4),
		size = UDim2.fromScale(0.6, 0.22),
		maxText = 24,
		stroke = true,
	})
	status.Visible = false

	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Parent = frame
	Kit.padding(tabs, INSET)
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
			order = index,
			size = UDim2.new(1 / count, -INSET * (count - 1) / count, 1, 0),
			maxText = 18,
		})
		tab.Activated:Connect(function()
			options.onTab(category)
		end)
		tabButtons[category] = tab
	end

	local cards = Instance.new("ScrollingFrame")
	cards.Name = "Cards"
	cards.BackgroundTransparency = 1
	cards.BorderSizePixel = 0
	cards.ScrollingDirection = Enum.ScrollingDirection.X
	cards.AutomaticCanvasSize = Enum.AutomaticSize.X
	cards.CanvasSize = UDim2.new()
	cards.ScrollBarThickness = 4
	cards.HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	cards.Parent = frame
	Kit.padding(cards, INSET)
	local cardsLayout = Instance.new("UIListLayout")
	cardsLayout.FillDirection = Enum.FillDirection.Horizontal
	cardsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardsLayout.Padding = UDim.new(0, 8)
	cardsLayout.Parent = cards

	local views: { [string]: CardView } = {}
	local state: State = "hidden"
	local sliding = false

	-- The drawer's height and its tab strip's, in px, from the screen's
	-- height (the size constraint's rule, worked out here so a slide's goal
	-- never waits for a layout pass).
	local function heights(): (number, number)
		local height = math.clamp(gui.AbsoluteSize.Y * DRAWER_HEIGHT, MIN_HEIGHT, MAX_HEIGHT)
		local strip = math.floor(math.clamp(height * TABS_SHARE, Theme.MIN_TAP + 2 * INSET, TABS_MAX))
		return height, strip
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
		local _, strip = heights()
		tabs.Size = UDim2.new(1, 0, 0, strip)
		cards.Position = UDim2.fromOffset(0, strip)
		cards.Size = UDim2.new(1, 0, 1, -strip)
		if not sliding then
			frame.Position = positionFor(state)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	local drawer = {} :: Drawer
	drawer.frame = frame
	drawer.status = status

	function drawer.setTab(category: string)
		for name, tab in tabButtons do
			local active = name == category
			tab.BackgroundColor3 = if active then Theme.Colors.gold else Theme.Colors.button
			tab.TextColor3 = if active then Theme.Colors.textOnGold else Theme.Colors.text
		end
	end

	function drawer.setItems(items: { Item })
		for _, view in views do
			view.button:Destroy()
		end
		table.clear(views)
		for index, item in items do
			views[item.id] = makeCard(cards, item, index, options.onCard)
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
		view.price.Text = if price == nil then "" elseif price == 0 then "FREE" else Format.price(price)
		view.price.TextColor3 = if kind == "expensive" then Theme.Colors.stop else Theme.Colors.text
		local badge = card.badge
		-- With a ribbon, the picture moves down under it, a little smaller, so
		-- the ribbon never hides its top (catalog test note 2).
		view.picture.Position = if badge then UDim2.fromScale(0.5, 0.25) else UDim2.fromScale(0.5, 0.06)
		view.picture.Size = if badge then UDim2.fromScale(0.8, 0.28) else UDim2.fromScale(0.8, 0.46)
		view.badge.Visible = badge ~= nil
		view.badge.Text = if badge == nil
			then ""
			elseif kind == "land" then `{Theme.Icons.pin} {badge}`
			else badge
		local dim = kind == "land" or kind == "limit"
		view.button.BackgroundTransparency = if dim then DIM else 0
		setPictureTransparency(view.picture, if dim then DIM elseif kind == "expensive" then 0.4 else 0)
		view.name.TextTransparency = if dim then 0.35 else 0
		view.price.TextTransparency = if dim then 0.35 else 0
		view.stroke.Enabled = picked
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
		cards.Visible = true -- open, or until the slide down ends
		if was == "hidden" then
			frame.Position = positionFor("hidden") -- slides up from below the screen (5.1)
			frame.Visible = true
		end
		local goal = positionFor(wanted)
		if GuiService.ReducedMotionEnabled then
			frame.Position = goal
			cards.Visible = wanted == "open"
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
			cards.Visible = state == "open"
		end)
	end

	frame.Position = positionFor("hidden")
	frame.Parent = gui
	return drawer
end

return CatalogDrawer
