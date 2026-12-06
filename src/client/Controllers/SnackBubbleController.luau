--!strict
-- SnackBubbleController: what a guest orders, over their head (D-032,
-- docs/11-SNACK-MENU.md section 3). A guest in the snack line shows their
-- order ("🌭🥤"). A guest who wanted a food you don't sell shows it with a
-- "?" ("🌭?") for a few seconds on the way to their seat, so you see why
-- they skipped the snack bar and what to add to the menu.
--
-- Display only: the server (GuestNpcs) tags those guests "SnackBubble" and
-- sets SnackOrder ("HotDog,Soda") or SnackMissed ("HotDog") on the model.
-- Icons come from Ui/Theme by each item's upgrade (Config.SnackMenu), the
-- same ones as the Upgrades panel's Menu rows.
--
-- Bubbles are sized in studs, like signs: a line of guests keeps its bubbles
-- apart at any distance. Over a Rare or better guest the bubble sits above
-- the "LEGENDARY" label (GuestNpcs' RarityTag, sized in pixels), a fixed
-- few pixels clear of it however far away the camera is.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SnackOrders = require(Shared:WaitForChild("Logic"):WaitForChild("SnackOrders"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local TAG = "SnackBubble"
local BUBBLE_NAME = "SnackBubble"
local RARITY_TAG_NAME = "RarityTag" -- GuestNpcs' rarity label over the head
local RARITY_TAG_STUDS = 2.5 -- that label's StudsOffset (GuestNpcs.decorate)
local RARITY_TAG_CLEAR = 52 -- px: twice (half the label's 40 px + a 6 px gap)
local ICON_STUDS = 1.1 -- the bubble's height, and the width of each icon
local PAD_STUDS = 0.5 -- the bubble's ends
local HEAD_GAP_STUDS = 0.6 -- from the top of the head to the bubble
local MAX_DISTANCE = 60 -- studs
local HEAD_WAIT_SECONDS = 5

type Bubble = {
	gui: BillboardGui,
	frame: Frame,
	stroke: UIStroke,
	label: TextLabel,
	head: BasePart,
	text: string,
	connections: { RBXScriptConnection },
}

local SnackBubbleController = {}

local bubbles: { [Instance]: Bubble } = {}

local function iconOf(itemId: string): string
	local item = SnackOrders.find(Config.SnackMenu, itemId)
	return (if item then Theme.Icons[item.upgrade] else nil) or Theme.Icons.item
end

local function stringAttribute(model: Instance, name: string): string?
	local value = model:GetAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

-- What the bubble says, how many icons wide it is, and whether it is a
-- "you don't sell that" bubble. Nil: nothing to show.
local function contentOf(model: Instance): (string?, number, boolean)
	local missed = stringAttribute(model, "SnackMissed")
	if missed then
		return iconOf(missed) .. Theme.Icons.missing, 2, true
	end
	local order = stringAttribute(model, "SnackOrder")
	if order then
		local icons: { string } = {}
		for _, id in string.split(order, ",") do
			table.insert(icons, iconOf(id))
		end
		return table.concat(icons), #icons, false
	end
	return nil, 0, false
end

local function makeBubble(head: BasePart): Bubble
	local gui = Instance.new("BillboardGui")
	gui.Name = BUBBLE_NAME
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Name = "Bubble"
	frame.BackgroundColor3 = Theme.Colors.panel
	frame.BackgroundTransparency = 0.1
	frame.Parent = gui
	Kit.corner(frame, UDim.new(0.5, 0))
	local stroke = Kit.stroke(frame, Theme.Colors.gold, 2)
	local label = Kit.label(frame, {
		name = "Icons",
		size = UDim2.fromScale(0.84, 0.8),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		minText = 8,
		maxText = 48,
	})
	gui.Parent = head -- on this client only; it goes when the guest goes
	return {
		gui = gui,
		frame = frame,
		stroke = stroke,
		label = label,
		head = head,
		text = "",
		connections = {},
	}
end

-- Sizes and lifts the bubble for `icons` icons, over the head or over the
-- rarity label when the guest has one.
local function place(bubble: Bubble, icons: number)
	local width = icons * ICON_STUDS + PAD_STUDS
	local head = bubble.head
	if head:FindFirstChild(RARITY_TAG_NAME) then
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
	local text, icons, missed = contentOf(model)
	if text == nil then
		bubble.gui.Enabled = false
		bubble.text = ""
		return
	end
	if text ~= bubble.text then
		bubble.text = text
		bubble.label.Text = text
		bubble.stroke.Color = if missed then Theme.Colors.stop else Theme.Colors.gold
		place(bubble, icons)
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
