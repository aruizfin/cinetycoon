--!strict
-- CounterBubbleController: "3 waiting" over YOUR ticket booth and "2 orders"
-- over your snack bar (docs/05-UI.md section 3, "Where things sit"), so the
-- number is where you are looking instead of in a corner of the HUD. A
-- bubble hides while nobody waits, and for good once staff work that counter
-- (a cashier at the booth, a snack worker at the bar).
--
-- A tap on a bubble opens the Staff menu at the one who fixes it, lit up in
-- gold: the cashier for the booth, the snack worker for the bar
-- (HudController.openStaff, docs/19-MENUS.md section 4), once a new
-- player's STAFF button is in (D-100). In build mode the bubbles stay but
-- don't take taps (one thing at a time), so a click goes through to what
-- you build, as before.
--
-- Roblox's chat (top left on a PC) draws over the game and takes every
-- click on it, so a bubble that would sit under it slides sideways, just
-- clear of it (Logic/ScreenDodge; PR 47's Studio test: from where you
-- start, the snack bar's bubble was under the chat and could not be tapped).
--
-- Display only: it reads the GuestsWaiting and SnackOrders attributes the
-- server publishes on your Player. Works with StreamingEnabled: counters are
-- looked up again every half second.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local ScreenDodge =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("ScreenDodge"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local HudController = require(Controllers:WaitForChild("HudController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local UPDATE_SECONDS = 0.5
local MAX_DISTANCE = 60 -- studs: only near your own cinema
local TAP_PAD = 24 -- px of clear tap room round a bubble: from afar it is small
local FOLDER_NAME = "CounterBubbles" -- in PlayerGui: a BillboardGui takes taps only there
local DODGE_NAME = "CounterBubbleDodge" -- the render step that slides bubbles clear of the chat
local DODGE_SPEED = 12 -- how fast a bubble glides to its new spot (per second, of the way left)

type Spec = {
	tag: string,
	count: string, -- the Player attribute with the number
	staff: string, -- the Player attribute that says staff work here
	staffId: string, -- who works here (Config.Upgrades): a tap opens Staff at their card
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
		staffId = "Cashier",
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
		staffId = "SnackWorker",
		icon = "popcorn",
		one = "order",
		many = "orders",
		height = 7.5,
	},
}

type Bubble = {
	gui: BillboardGui,
	label: TextLabel,
	tap: TextButton,
	height: number, -- studs over the counter's middle (its StudsOffset.Y)
	shift: number?, -- px it is slid sideways now, clear of the chat (nil while hidden)
}

local player = Players.LocalPlayer

local CounterBubbleController = {}

local bubbles: { [BasePart]: Bubble } = {}
local folder: Folder? = nil

-- The bubbles' folder in PlayerGui (made again if it went).
local function bubbleFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = player:WaitForChild("PlayerGui")
	folder = made
	return made
end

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
	-- 5.4 x 1.6 studs, so it shrinks with distance like a sign, plus TAP_PAD
	-- px of clear room round it, so it stays easy to tap from afar.
	gui.Size = UDim2.new(5.4, TAP_PAD, 1.6, TAP_PAD)
	gui.Adornee = counter
	gui.StudsOffset = Vector3.new(0, counter.Size.Y / 2 + spec.height, 0)
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Active = true -- a tap opens Staff instead of going through to the world
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.new(1, -TAP_PAD, 1, -TAP_PAD)
	body.Parent = gui
	-- A dark purple pill with a gold ring and the counter's icon over its
	-- left end (D-035). Inset a little so the ring and the icon fit.
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.fromScale(0.97, 0.5)
	frame.Size = UDim2.fromScale(0.8, 0.8)
	local ring = Kit.surface(frame, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 2)
	ring.Color = Theme.Colors.gold
	frame.Parent = body
	local icon = Kit.icon(body, spec.icon, {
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
	-- The whole bubble, pad included, is one clear button.
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.AutoButtonColor = false
	tap.Selectable = false -- a gamepad's selection stays on the menus
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 10
	tap.Parent = gui
	tap.Activated:Connect(function()
		Kit.pop(body, 1.15)
		HudController.openStaff(spec.staffId)
	end)
	gui.Parent = bubbleFolder() -- on this client only
	return { gui = gui, label = label, tap = tap, height = gui.StudsOffset.Y, shift = nil }
end

-- Where Roblox's chat is on screen (its messages, and the box you type in),
-- in px under the top bar. Empty when the game turns it off.
local function chatRects(): { ScreenDodge.Rect }
	local rects: { ScreenDodge.Rect } = {}
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window and window.Enabled then
		local at, size = window.AbsolutePosition, window.AbsoluteSize
		table.insert(rects, { x = at.X, y = at.Y, w = size.X, h = size.Y })
	end
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if bar and bar.Enabled then
		local at, size = bar.AbsolutePosition, bar.AbsoluteSize
		table.insert(rects, { x = at.X, y = at.Y, w = size.X, h = size.Y })
	end
	return rects
end

-- Every frame, after the camera moves: each bubble on show slides sideways
-- just clear of the chat (or back over its counter), gliding there.
local function dodge(dt: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local blockers: { ScreenDodge.Rect }? = nil
	local inset = GuiService:GetGuiInset()
	local view = camera.ViewportSize
	local pxPerStudAtOne = view.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	for counter, bubble in bubbles do
		local gui = bubble.gui
		if not gui.Enabled then
			bubble.shift = nil -- hidden: it starts from its new spot when it shows again
			continue
		end
		local over = counter.Position + camera.CFrame:VectorToWorldSpace(Vector3.new(0, bubble.height, 0))
		local point = camera:WorldToViewportPoint(over)
		local target = 0
		if point.Z > 0.1 then
			blockers = blockers or chatRects()
			local size = gui.AbsoluteSize
			local rect = {
				x = point.X - inset.X - size.X / 2,
				y = point.Y - inset.Y - size.Y / 2,
				w = size.X,
				h = size.Y,
			}
			target = ScreenDodge.shift(rect, blockers :: { ScreenDodge.Rect }, view.X - inset.X)
		end
		local shift = bubble.shift
		shift = if shift == nil then target else shift + (target - shift) * math.min(1, dt * DODGE_SPEED)
		bubble.shift = shift
		-- px to studs at the bubble's depth (StudsOffset is along the camera's axes).
		local studs = if point.Z > 0.1 then shift * point.Z / pxPerStudAtOne else 0
		gui.StudsOffset = Vector3.new(studs, bubble.height, 0)
	end
end

local function update()
	local building = BuildController.isOpen()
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
				-- In build mode a click goes through to what you build.
				bubble.gui.Active = not building
				bubble.tap.Visible = not building
				if show and bubble.label.Text ~= text then
					bubble.label.Text = text
					Kit.pop(bubble.label, 1.15)
				end
			end
		end
	end
	for counter, bubble in bubbles do
		if counter.Parent == nil or bubble.gui.Parent == nil or bubble.gui.Adornee ~= counter then
			bubble.gui:Destroy() -- the counter moved (a new part), or streamed out
			bubbles[counter] = nil
		end
	end
end

function CounterBubbleController.init() end

function CounterBubbleController.start()
	BuildController.onChanged(function()
		update() -- build mode opened or closed: bubbles take taps or let them through
	end)
	-- After the camera (and build mode's camera, at Camera + 1) has moved.
	RunService:BindToRenderStep(DODGE_NAME, Enum.RenderPriority.Camera.Value + 2, dodge)
	while true do
		update()
		task.wait(UPDATE_SECONDS)
	end
end

return CounterBubbleController
