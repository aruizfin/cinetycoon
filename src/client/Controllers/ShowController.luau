--!strict
-- ShowController: the show signs (Decision D-028, PROPOSED;
-- docs/07-SHOWTIMES.md rule 8).
--   Each screen    -> its picture shows NEXT SHOW and the countdown while
--                     the doors are open, then lights up with the film's
--                     title card (NOW SHOWING) and the time left; under it,
--                     the seats to clean.
--   The ticket booth -> SOLD OUT over it while it cannot sell, with why.
--
-- COSMETIC ONLY. The server (Shows) sets a few attributes when something
-- changes: on each screen model (tagged "CinemaScreen") ShowEpoch, ShowSlot
-- and SeatsToClean, on the booth's Counter part SoldOut. The countdown
-- ticks here on the server clock (Workspace:GetServerTimeNow()), with the
-- same rules as the server (Logic/Showtimes): no remote every second.
-- Everything here is local to this client and goes when its part goes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Showtimes = require(Shared:WaitForChild("Logic"):WaitForChild("Showtimes"))

local SCREEN_TAG = "CinemaScreen"
local TICKET_TAG = "TicketCounter"
local PICTURE_NAME = "Screen" -- the picture part of a screen model (docs/06-BUILD-ITEMS.md)
local SIGN_NAME = "ShowSign"
local SOLD_OUT_NAME = "SoldOutSign"
local UPDATE_SECONDS = 0.2

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

local DARK = Color3.fromRGB(12, 12, 18)
local LIT_TOP = Color3.fromRGB(70, 60, 170)
local LIT_BOTTOM = Color3.fromRGB(170, 50, 120)
local GOLD = Color3.fromRGB(255, 205, 70)
local WHITE = Color3.fromRGB(245, 245, 255)
local TRASH_ORANGE = Color3.fromRGB(255, 150, 60)
local SOLD_OUT_RED = Color3.fromRGB(230, 40, 50)

-- Why the booth is SOLD OUT (Shows.soldOut), in words.
local SOLD_OUT_REASON: { [string]: string } = {
	trash = "Clean seats to sell more",
	full = "Full house: build more seats",
	noSeats = "Build seats in front of a screen",
}

type Sign = {
	model: Model,
	gui: SurfaceGui,
	background: Frame,
	gradient: UIGradient,
	header: TextLabel,
	title: TextLabel,
	countdown: TextLabel,
	trash: TextLabel,
	lit: boolean?, -- the film is on: the picture shows its title card
}

local ShowController = {}

local signs: { [Model]: Sign } = {}

local function label(parent: Instance, name: string, y: number, height: number, color: Color3): TextLabel
	local newLabel = Instance.new("TextLabel")
	newLabel.Name = name
	newLabel.AnchorPoint = Vector2.new(0.5, 0)
	newLabel.Position = UDim2.fromScale(0.5, y)
	newLabel.Size = UDim2.fromScale(0.9, height)
	newLabel.BackgroundTransparency = 1
	newLabel.Font = Enum.Font.FredokaOne
	newLabel.TextScaled = true
	newLabel.TextColor3 = color
	newLabel.TextStrokeTransparency = 0.6
	newLabel.Text = ""
	newLabel.Parent = parent
	return newLabel
end

local function setText(target: TextLabel, value: string)
	if target.Text ~= value then
		target.Text = value
	end
end

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function makeSign(model: Model, picture: BasePart): Sign
	local old = picture:FindFirstChild(SIGN_NAME)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = SIGN_NAME
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0 -- a screen glows
	gui.MaxDistance = 300

	local background = Instance.new("Frame")
	background.Name = "Picture"
	background.Size = UDim2.fromScale(1, 1)
	background.BorderSizePixel = 0
	background.BackgroundColor3 = WHITE -- the gradient colours it
	background.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(DARK)
	gradient.Parent = background

	local sign: Sign = {
		model = model,
		gui = gui,
		background = background,
		gradient = gradient,
		header = label(background, "Header", 0.05, 0.17, GOLD),
		title = label(background, "Title", 0.24, 0.3, WHITE),
		countdown = label(background, "Countdown", 0.57, 0.22, WHITE),
		trash = label(background, "Trash", 0.82, 0.14, TRASH_ORANGE),
	}
	gui.Parent = picture
	return sign
end

local function setLit(sign: Sign, lit: boolean)
	if sign.lit ~= lit then
		sign.lit = lit
		sign.gradient.Color = if lit then ColorSequence.new(LIT_TOP, LIT_BOTTOM) else ColorSequence.new(DARK)
	end
end

local function updateSign(sign: Sign, t: number)
	local epoch = sign.model:GetAttribute("ShowEpoch")
	local slot = sign.model:GetAttribute("ShowSlot")
	local toClean = sign.model:GetAttribute("SeatsToClean")
	if type(epoch) ~= "number" then
		return -- the server has not set the clock yet
	end
	local filmOn, left = Showtimes.signAt(PARAMS, epoch, t)
	local show = Showtimes.showAt(PARAMS, epoch, t)
	local title = Showtimes.filmTitle(Config.FILM_TITLES, show, if type(slot) == "number" then slot else 1)
	setLit(sign, filmOn)
	setText(sign.header, if filmOn then "NOW SHOWING" else "NEXT SHOW")
	setText(sign.title, title)
	setText(sign.countdown, clock(left))
	local count = if type(toClean) == "number" then toClean else 0
	setText(
		sign.trash,
		if count == 0 then "" elseif count == 1 then "1 SEAT TO CLEAN" else `{count} SEATS TO CLEAN`
	)
end

local function watchScreen(instance: Instance)
	if not instance:IsA("Model") or signs[instance] then
		return
	end
	local model = instance
	local picture = model:FindFirstChild(PICTURE_NAME)
	if picture == nil then
		-- Not streamed in yet: draw it when it comes.
		local connection: RBXScriptConnection? = nil
		connection = model.ChildAdded:Connect(function(child)
			if child.Name == PICTURE_NAME and connection then
				connection:Disconnect()
				watchScreen(model)
			end
		end)
		return
	end
	if not picture:IsA("BasePart") then
		return
	end
	signs[model] = makeSign(model, picture)
	updateSign(signs[model], Workspace:GetServerTimeNow())
end

local function forgetScreen(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local sign = signs[instance]
	if sign then
		signs[instance] = nil
		sign.gui:Destroy()
	end
end

-- SOLD OUT over the ticket booth, while Shows says it cannot sell.
local function watchBooth(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local counter = instance
	local old = counter:FindFirstChild(SOLD_OUT_NAME)
	if old then
		old:Destroy()
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = SOLD_OUT_NAME
	billboard.Size = UDim2.fromScale(9, 3) -- studs: it shrinks with distance, like a sign
	billboard.StudsOffset = Vector3.new(0, counter.Size.Y / 2 + 6.5, 0) -- over the booth's roof
	billboard.LightInfluence = 0
	billboard.MaxDistance = 150
	billboard.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.15
	frame.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.15, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = SOLD_OUT_RED
	stroke.Thickness = 3
	stroke.Parent = frame
	local soldOut = label(frame, "SoldOut", 0.06, 0.56, SOLD_OUT_RED)
	soldOut.Text = "SOLD OUT"
	local reason = label(frame, "Reason", 0.62, 0.32, WHITE)
	billboard.Parent = counter

	local function update()
		local value = counter:GetAttribute("SoldOut")
		local why = if type(value) == "string" then SOLD_OUT_REASON[value] else nil
		billboard.Enabled = why ~= nil
		reason.Text = why or ""
	end
	counter:GetAttributeChangedSignal("SoldOut"):Connect(update)
	update()
end

function ShowController.init() end

function ShowController.start()
	CollectionService:GetInstanceAddedSignal(SCREEN_TAG):Connect(watchScreen)
	CollectionService:GetInstanceRemovedSignal(SCREEN_TAG):Connect(forgetScreen)
	for _, instance in CollectionService:GetTagged(SCREEN_TAG) do
		watchScreen(instance)
	end
	CollectionService:GetInstanceAddedSignal(TICKET_TAG):Connect(watchBooth)
	for _, instance in CollectionService:GetTagged(TICKET_TAG) do
		watchBooth(instance)
	end

	while true do
		local t = Workspace:GetServerTimeNow()
		for model, sign in signs do
			if model.Parent == nil or sign.gui.Parent == nil then
				signs[model] = nil -- streamed out or sold; the tag's signal may come later
				continue
			end
			updateSign(sign, t)
		end
		task.wait(UPDATE_SECONDS)
	end
end

return ShowController
