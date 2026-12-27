--!strict
-- BoothFx: what a ticket booth does as it sells a ticket (D-102,
-- docs/40-BOOTHS-AND-FIRST-CINEMA.md). [MVP] The register's drawer slides
-- out, its flag shows the price, the little TV says HERE'S YOUR TICKET!, and
-- a ticket comes up out of the machine and flies to the guest. For a sale
-- of your own, your character says it too, now and then.
--
-- A booth without a register, a TV or a ticket machine (a style drawn from
-- parts) does what it can: its ticket flies from the counter's top.
--
-- COSMETIC ONLY: ServiceFxController calls it on this screen, once the
-- server has confirmed the sale.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BoothModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BoothModels"))

local DRAWER_SECONDS = 0.55 -- the drawer stays out this long after the last sale
local DRAWER_OUT = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local DRAWER_IN = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local PRINT = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PRINT_SECONDS = 0.34 -- printed, and held up for a moment
local FLY = TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local TV_SECONDS = 2.5 -- the TV's words stay this long after the last sale
local SAY_SECONDS = 14 -- between two times your character says it
local TICKET_SIZE = Vector3.new(0.72, 1.15, 0.06) -- standing up, as it comes out

local PAPER = Color3.fromRGB(255, 236, 190)
local INK = Color3.fromRGB(196, 32, 52)

type TvLook = { line1: string, line2: string, color: Color3 }
local TV_IDLE: TvLook = { line1 = "ENJOY", line2 = "THE SHOW!", color = Color3.fromRGB(52, 84, 196) }
local TV_SOLD: TvLook = { line1 = "HERE'S YOUR", line2 = "TICKET!", color = INK }
local LINES = { "Here's your ticket!", "Enjoy the show!", "One ticket for you!" }

local player = Players.LocalPlayer

local BoothFx = {}

-- The last sale of a booth, counted: what it started ends only if no newer
-- sale has begun since.
local sales: { [Instance]: number } = {}
local lineIndex = 0
local saidAt = -math.huge
local template: Part? = nil

-- Runs `ending` `seconds` from now, unless `thing` sells again before that.
local function whenQuiet(thing: Instance, seconds: number, ending: () -> ())
	local sale = (sales[thing] or 0) + 1
	sales[thing] = sale
	task.delay(seconds, function()
		if sales[thing] == sale then
			sales[thing] = nil
			ending()
		end
	end)
end

local function slideDrawer(counter: BasePart, drawer: BasePart)
	local rest, slide = drawer:GetAttribute(BoothModels.REST), drawer:GetAttribute(BoothModels.SLIDE)
	if typeof(rest) ~= "CFrame" or typeof(slide) ~= "Vector3" then
		return
	end
	local out = counter.CFrame * (CFrame.new(slide) * rest)
	TweenService:Create(drawer, DRAWER_OUT, { CFrame = out }):Play()
	whenQuiet(drawer, DRAWER_SECONDS, function()
		-- From the counter again: the booth may have moved meanwhile.
		TweenService:Create(drawer, DRAWER_IN, { CFrame = counter.CFrame * rest }):Play()
	end)
end

local function setText(gui: Instance?, name: string, text: string)
	local label = gui and gui:FindFirstChild(name, true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function setTv(tv: Instance, look: TvLook)
	setText(tv, "Line1", look.line1)
	setText(tv, "Line2", look.line2)
	local picture = tv:FindFirstChild("Picture", true)
	if picture and picture:IsA("Frame") then
		picture.BackgroundColor3 = look.color
	end
end

-- The ticket that flies: made once, copied for every sale.
local function ticketTemplate(): Part
	local existing = template
	if existing then
		return existing
	end
	local ticket = Instance.new("Part")
	ticket.Name = "FxTicket"
	ticket.Size = TICKET_SIZE
	ticket.Color = PAPER
	ticket.Material = Enum.Material.SmoothPlastic
	ticket.Anchored = true
	ticket.CanCollide = false
	ticket.CanQuery = false
	ticket.CanTouch = false
	ticket.CastShadow = false
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 80
		gui.LightInfluence = 0
		gui.Parent = ticket
		local band = Instance.new("Frame")
		band.BorderSizePixel = 0
		band.BackgroundColor3 = INK
		band.Position = UDim2.fromScale(0, 0.7)
		band.Size = UDim2.fromScale(1, 0.3)
		band.Parent = gui
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.08, 0.08)
		label.Size = UDim2.fromScale(0.84, 0.56)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = INK
		label.Text = "ADMIT\nONE"
		label.Parent = gui
	end
	template = ticket
	return ticket
end

local function flyTicket(ticket: Part, target: Vector3)
	-- It lies down as it goes, into the guest's hands.
	local tween = TweenService:Create(ticket, FLY, {
		CFrame = CFrame.new(target) * ticket.CFrame.Rotation * CFrame.Angles(math.rad(-65), 0, 0),
	})
	tween.Completed:Once(function()
		ticket:Destroy()
	end)
	tween:Play()
end

local function printTicket(counter: BasePart, target: Vector3)
	local ticket = ticketTemplate():Clone()
	local slot = counter:FindFirstChild("TicketSlot")
	if slot and slot:IsA("Attachment") then
		local at = slot.WorldCFrame
		ticket.CFrame = at * CFrame.new(0, -TICKET_SIZE.Y / 2, 0)
		ticket.Parent = Workspace
		TweenService:Create(ticket, PRINT, { CFrame = at * CFrame.new(0, TICKET_SIZE.Y / 2 - 0.1, 0) }):Play()
		task.delay(PRINT_SECONDS, flyTicket, ticket, target)
	else
		ticket.CFrame = counter.CFrame * CFrame.new(0, counter.Size.Y / 2 + 0.6, 0)
		ticket.Parent = Workspace
		flyTicket(ticket, target)
	end
end

-- Your character says it, at most every SAY_SECONDS.
local function say()
	local character = player.Character
	local now = os.clock()
	if character == nil or character:FindFirstChild("Head") == nil or now - saidAt < SAY_SECONDS then
		return
	end
	saidAt = now
	lineIndex = lineIndex % #LINES + 1
	TextChatService:DisplayBubble(character, LINES[lineIndex])
end

-- A ticket sold at `counter` for `price` ("$5"), to a guest at `target`.
-- `own`: this player sold it.
function BoothFx.sell(counter: BasePart, price: string, target: Vector3, own: boolean)
	local model = counter.Parent
	if model then
		local drawer = model:FindFirstChild("Drawer")
		if drawer and drawer:IsA("BasePart") then
			slideDrawer(counter, drawer)
		end
		local flag = model:FindFirstChild("PriceFlag")
		if flag then
			for _, gui in flag:GetChildren() do
				setText(gui, "Price", price)
			end
		end
		local tv = model:FindFirstChild("TvScreen")
		if tv then
			setTv(tv, TV_SOLD)
			whenQuiet(tv, TV_SECONDS, function()
				setTv(tv, TV_IDLE)
			end)
		end
	end
	printTicket(counter, target)
	if own then
		say()
	end
end

return BoothFx
