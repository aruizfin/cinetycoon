--!strict
-- SnackBubbleController: what a guest orders, over their head (D-032,
-- docs/11-SNACK-MENU.md section 3). A guest in the snack line shows their
-- order (hot dog and soda icons). A guest who wanted a food you don't sell
-- shows it with a "?" icon, in a red rim, for a few seconds on the way to
-- their seat, so you see why they skipped the snack bar and what to add to
-- the menu.
--
-- Display only: the server (GuestNpcs) tags those guests "SnackBubble" and
-- sets SnackOrder ("HotDog,Soda") or SnackMissed ("HotDog") on the model.
-- Icons come from Shared/Logic/IconAtlas (SNACKS, by snack id), the same as
-- the Upgrades panel's Menu rows; the bubble is cut from card, with a tail
-- that points at who says it (D-104, docs/14-UI-STYLE.md).
--
-- Bubbles are sized in studs, like signs: a line of guests keeps its bubbles
-- apart at any distance. Over a Rare or better guest the bubble sits above
-- their label (GuestNpcs' RarityTag): a star's is sized in pixels, so the
-- bubble keeps a few pixels clear of it however far away the camera is; a
-- Rare's or an Epic's name tag is sized in studs, and so is the gap.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconAtlas = require(Shared:WaitForChild("Logic"):WaitForChild("IconAtlas"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))

local TAG = "SnackBubble"
local BUBBLE_NAME = "SnackBubble"
local RARITY_TAG_NAME = "RarityTag" -- GuestNpcs' rarity label over the head
local RARITY_TAG_STUDS = 2.5 -- that label's StudsOffset (GuestNpcs.decorate)
local RARITY_TAG_CLEAR = 52 -- px: twice (half a star's 40 px label + a 6 px gap)
local NAME_TAG_GAP_STUDS = 0.2 -- from a Rare's or an Epic's name tag to the bubble
local ICON_STUDS = 1.1 -- the bubble's height, and the width of each icon
local PAD_STUDS = 0.5 -- the bubble's ends
local HEAD_GAP_STUDS = 0.6 -- from the top of the head to the bubble
local MAX_DISTANCE = 60 -- studs
local HEAD_WAIT_SECONDS = 5
-- The tail under a bubble, in the bubble's heights: how wide and tall its
-- picture is, and where it starts, on the bubble's own bottom edge.
local TAIL_WIDE, TAIL_TALL, TAIL_TOP = 0.43, 0.51, 0.83

type Bubble = {
	gui: BillboardGui,
	frame: Frame,
	tail: ImageLabel,
	icons: Frame,
	head: BasePart,
	shown: string, -- the icons shown, as one key ("hotdog,soda"); "" when hidden
	connections: { RBXScriptConnection },
}

local SnackBubbleController = {}

local bubbles: { [Instance]: Bubble } = {}

local function iconOf(itemId: string): string
	return IconAtlas.SNACKS[itemId] or IconAtlas.FALLBACK
end

local function stringAttribute(model: Instance, name: string): string?
	local value = model:GetAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

-- The icons the bubble shows, and whether it is a "you don't sell that"
-- bubble. Empty: nothing to show.
local function contentOf(model: Instance): ({ string }, boolean)
	local missed = stringAttribute(model, "SnackMissed")
	if missed then
		return { iconOf(missed), IconAtlas.SNACKS.missing }, true
	end
	local order = stringAttribute(model, "SnackOrder")
	if order then
		local icons: { string } = {}
		for _, id in string.split(order, ",") do
			table.insert(icons, iconOf(id))
		end
		return icons, false
	end
	return {}, false
end

local function makeBubble(head: BasePart): Bubble
	local gui = Instance.new("BillboardGui")
	gui.Name = BUBBLE_NAME
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false -- its shadow and its tail reach past it
	gui.Enabled = false
	-- White card in a dark rim (red for "you don't sell that").
	local frame = Instance.new("Frame")
	frame.Name = "Bubble"
	Kit.plate(frame, "bubble")
	frame.Parent = gui
	local tail = Kit.picture(frame, "tail", {
		name = "Tail",
		size = UDim2.fromScale(TAIL_WIDE, TAIL_TALL),
		position = UDim2.fromScale(0.5, TAIL_TOP),
		anchor = Vector2.new(0.5, 0),
	})
	tail.SizeConstraint = Enum.SizeConstraint.RelativeYY
	-- The icons side by side in the middle, one square each.
	local icons = Instance.new("Frame")
	icons.Name = "Icons"
	icons.BackgroundTransparency = 1
	icons.AnchorPoint = Vector2.new(0.5, 0.5)
	icons.Position = UDim2.fromScale(0.5, 0.47)
	icons.Size = UDim2.fromScale(0.84, 0.8)
	icons.ZIndex = 2
	icons.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = icons
	gui.Parent = head -- on this client only; it goes when the guest goes
	return {
		gui = gui,
		frame = frame,
		tail = tail,
		icons = icons,
		head = head,
		shown = "",
		connections = {},
	}
end

-- Puts `names` in the bubble, left to right.
local function showIcons(bubble: Bubble, names: { string })
	for _, child in bubble.icons:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, name in names do
		Kit.icon(bubble.icons, name, {
			name = `Icon{index}`,
			size = UDim2.fromScale(1 / #names, 1),
			order = index,
		})
	end
end

-- Sizes and lifts the bubble for `icons` icons, over the head or over the
-- rarity label when the guest has one.
local function place(bubble: Bubble, icons: number)
	local width = icons * ICON_STUDS + PAD_STUDS
	local head = bubble.head
	local tag = head:FindFirstChild(RARITY_TAG_NAME)
	bubble.tail.Visible = tag == nil -- it would lie on their name
	if tag and tag:IsA("BillboardGui") and tag.Size.Y.Scale > 0 then
		local top = tag.StudsOffset.Y + tag.Size.Y.Scale / 2
		bubble.gui.Size = UDim2.fromScale(width, ICON_STUDS)
		bubble.gui.StudsOffset = Vector3.new(0, top + NAME_TAG_GAP_STUDS + ICON_STUDS / 2, 0)
		bubble.frame.Size = UDim2.fromScale(1, 1)
	elseif tag then
		-- The gui is the bubble plus RARITY_TAG_CLEAR px under it, centred
		-- half a bubble over the label's middle: the bubble's bottom edge
		-- sits RARITY_TAG_CLEAR / 2 px over that middle at any distance.
		bubble.gui.Size = UDim2.new(width, 0, ICON_STUDS, RARITY_TAG_CLEAR)
		bubble.gui.StudsOffset = Vector3.new(0, RARITY_TAG_STUDS + ICON_STUDS / 2, 0)
		bubble.frame.Size = UDim2.new(1, 0, 1, -RARITY_TAG_CLEAR)
	else
		bubble.gui.Size = UDim2.fromScale(width, ICON_STUDS)
		bubble.gui.StudsOffset = Vector3.new(0, head.Size.Y / 2 + HEAD_GAP_STUDS + ICON_STUDS / 2, 0)
		bubble.frame.Size = UDim2.fromScale(1, 1)
	end
end

local function update(model: Instance)
	local bubble = bubbles[model]
	if bubble == nil then
		return
	end
	local names, missed = contentOf(model)
	if #names == 0 then
		bubble.gui.Enabled = false
		bubble.shown = ""
		return
	end
	local key = table.concat(names, ",")
	if key ~= bubble.shown then
		bubble.shown = key
		showIcons(bubble, names)
		Kit.plate(bubble.frame, if missed then "bubble_no" else "bubble")
		Kit.setPicture(bubble.tail, if missed then "tail_no" else "tail")
		place(bubble, #names)
		bubble.gui.Enabled = true
		Kit.pop(bubble.frame, 1.2)
	end
end

local function remove(model: Instance)
	local bubble = bubbles[model]
	if bubble == nil then
		return
	end
	bubbles[model] = nil
	for _, connection in bubble.connections do
		connection:Disconnect()
	end
	bubble.gui:Destroy()
end

local function add(model: Instance)
	if bubbles[model] or not model:IsA("Model") then
		return
	end
	local head = model:FindFirstChild("Head") or model:WaitForChild("Head", HEAD_WAIT_SECONDS)
	-- The guest may have been untagged (or left) while we waited.
	if
		head == nil
		or not head:IsA("BasePart")
		or bubbles[model]
		or not CollectionService:HasTag(model, TAG)
		or model.Parent == nil
	then
		return
	end
	local bubble = makeBubble(head)
	bubbles[model] = bubble
	for _, name in { "SnackOrder", "SnackMissed" } do
		table.insert(
			bubble.connections,
			model:GetAttributeChangedSignal(name):Connect(function()
				update(model)
			end)
		)
	end
	update(model)
end

function SnackBubbleController.init() end

function SnackBubbleController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
		task.spawn(add, model)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, model in CollectionService:GetTagged(TAG) do
		task.spawn(add, model)
	end
end

return SnackBubbleController
