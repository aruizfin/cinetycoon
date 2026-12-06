--!strict
-- CounterBubbleController: "3 waiting" over YOUR ticket booth and "2 orders"
-- over your snack bar (docs/05-UI.md section 3, "Where things sit"), so the
-- number is where you are looking instead of in a corner of the HUD. A
-- bubble hides while nobody waits, and for good once staff work that counter
-- (a cashier at the booth, a snack worker at the bar).
--
-- Display only: it reads the GuestsWaiting and SnackOrders attributes the
-- server publishes on your Player. Works with StreamingEnabled: counters are
-- looked up again every half second.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local UPDATE_SECONDS = 0.5
local MAX_DISTANCE = 60 -- studs: only near your own cinema

type Spec = {
	tag: string,
	count: string, -- the Player attribute with the number
	staff: string, -- the Player attribute that says staff work here
	icon: string, -- an IconAtlas name, on the bubble's left
	one: string,
	many: string,
	height: number, -- studs over the counter's top
}

local SPECS: { Spec } = {
	-- Over the booth's SOLD OUT sign (ShowController), which ends 8 studs up.
	{
		tag = "TicketCounter",
		count = "GuestsWaiting",
		staff = "Upgrade_Cashier",
		icon = "ticket",
		one = "waiting",
		many = "waiting",
		height = 10,
	},
	-- Over the "+$" pop-ups (ServiceFxController), which rise to about 5.
	{
		tag = "SnackCounter",
		count = "SnackOrders",
		staff = "Upgrade_SnackWorker",
		icon = "popcorn",
		one = "order",
		many = "orders",
		height = 7.5,
	},
}

type Bubble = {
	gui: BillboardGui,
	label: TextLabel,
}

local player = Players.LocalPlayer

local CounterBubbleController = {}

local bubbles: { [BasePart]: Bubble } = {}

local function ownerUserIdOf(instance: Instance): number?
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			local owner = current:GetAttribute(OWNER_ATTRIBUTE)
			return if type(owner) == "number" then owner else nil
		end
		current = current.Parent
	end
	return nil
end

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- "17 waiting": the number in Luckiest Guy, the word in Fredoka One.
local function bubbleText(count: number, word: string): string
	return `<font face="{Theme.TITLE_FONT_NAME}">{count}</font> {word}`
end

local function makeBubble(counter: BasePart, spec: Spec): Bubble
	local gui = Instance.new("BillboardGui")
	gui.Name = `{spec.tag}Bubble`
	gui.Size = UDim2.fromScale(5.4, 1.6) -- studs: it shrinks with distance, like a sign
	gui.StudsOffset = Vector3.new(0, counter.Size.Y / 2 + spec.height, 0)
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	-- A dark purple pill with a gold ring and the counter's icon over its
	-- left end (D-035). Inset a little so the ring and the icon fit.
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.fromScale(0.97, 0.5)
	frame.Size = UDim2.fromScale(0.8, 0.8)
	local ring = Kit.surface(frame, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 2)
	ring.Color = Theme.Colors.gold
	frame.Parent = gui
	local icon = Kit.icon(gui, spec.icon, {
		size = UDim2.fromScale(1, 1),
		position = UDim2.fromScale(0, 0.5),
		anchor = Vector2.new(0, 0.5),
	})
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.ZIndex = 2
	local label = Kit.label(frame, {
		name = "Count",
		size = UDim2.fromScale(0.72, 0.74),
		position = UDim2.fromScale(0.6, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		minText = 8,
		maxText = 40,
		rich = true,
		stroke = true,
	})
	gui.Parent = counter -- on this client only; it goes when the counter goes
	return { gui = gui, label = label }
end

local function update()
	for _, spec in SPECS do
		local count = numberAttribute(spec.count)
		local staffed = numberAttribute(spec.staff) >= 1
		local text = bubbleText(count, if count == 1 then spec.one else spec.many)
		for _, instance in CollectionService:GetTagged(spec.tag) do
			if not instance:IsA("BasePart") then
				continue
			end
			local mine = ownerUserIdOf(instance) == player.UserId
			local bubble = bubbles[instance]
			if bubble == nil and mine then
				bubble = makeBubble(instance, spec)
				bubbles[instance] = bubble
			end
			if bubble then
				local show = mine and count > 0 and not staffed
				bubble.gui.Enabled = show
				if show and bubble.label.Text ~= text then
					bubble.label.Text = text
					Kit.pop(bubble.label, 1.15)
				end
			end
		end
	end
	for counter, bubble in bubbles do
		if counter.Parent == nil or bubble.gui.Parent ~= counter then
			bubble.gui:Destroy() -- the counter moved (a new part), or streamed out
			bubbles[counter] = nil
		end
	end
end

function CounterBubbleController.init() end

function CounterBubbleController.start()
	while true do
		update()
		task.wait(UPDATE_SECONDS)
	end
end

return CounterBubbleController
