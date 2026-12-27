--!strict
-- ServiceFxController: the "juice" on every sale (Decision D-018).
--   Ticket  -> your character hands it over; the register opens and a ticket
--              is printed and flies to the guest (BoothFx, D-102).
--   Snacks  -> bits of the food pop while you hold E (kernels for popcorn),
--              then each item of the order slides to the guest (D-032).
--   Every sale -> "+$5" floats up (gold "+$75 (x15)" for a Legendary), sound.
--   Legendary -> a burst of gold coins and a fanfare; more for a Mythic (x50,
--              D-045). A Rare or an Epic (x2, x5; D-094) comes too often for
--              a fanfare: the gold text and a few coins.
--   A seat cleaned -> a sparkle and a scrub on the seat (D-028, Cleaning).
--
-- Settings (docs/05-UI.md section 8): Effects: Low leaves out the coin and
-- crumb bursts and the clean sparkle (the "+$" and the flying ticket and
-- snacks stay); Other cinemas: Hide leaves out every sale at someone else's
-- cinema.
--
-- COSMETIC ONLY. The server confirms the sale first and then fires the
-- "ServiceFx" remote to every client; nothing here changes money. Effects are
-- local parts that only this client sees and cleans up.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PayoutText = require(Shared:WaitForChild("Logic"):WaitForChild("PayoutText"))
local BoothFx = require(script.Parent.Parent:WaitForChild("BoothFx"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))
local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))

local MAX_FX_DISTANCE = 150 -- skip effects on cinemas too far away to see
local SEAT_PROBE_RADIUS = 0.5 -- around a seat's cushion top (Build.seatCFrame)
local HAND_OVER_ANIMATION = "rbxassetid://507770453" -- Roblox's built-in "point" emote, until our own [Release]
local HAND_OVER_SECONDS = 0.7
local CLEAN_SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds" -- built into Roblox
local SNACK_TAG = "SnackCounter"
local PLOT_TAG = "Plot"

local GREEN = Color3.fromRGB(90, 230, 110)
local GOLD = Color3.fromRGB(255, 200, 40)
local KERNEL_COLORS =
	{ Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 214, 120) }
local ORDER_ATTRIBUTE = "SnackOrder" -- on the snack bar: the order it would serve now (BoxOffice)
local MAX_ITEMS = 4 -- a longer list in a payload is not ours

-- The smallest rarity multiplier of a star (a tier that announces itself): a
-- sale at that or more gets the fanfare.
local STAR_MULTIPLIER = math.huge
for _, tier in Config.RarityTiers do
	if tier.announce then
		STAR_MULTIPLIER = math.min(STAR_MULTIPLIER, tier.payMultiplier)
	end
end

-- What flies to the guest for each menu item (Config.SnackMenu ids), in the
-- colours of what guests then hold (GuestNpcs), and the bits that pop out
-- of the counter for it.
type SnackLook = {
	size: Vector3,
	color: Color3,
	crumbs: { Color3 },
}

local SNACK_LOOKS: { [string]: SnackLook } = {
	Popcorn = {
		size = Vector3.new(0.8, 1, 0.8),
		color = Color3.fromRGB(245, 242, 232),
		crumbs = KERNEL_COLORS,
	},
	Soda = {
		size = Vector3.new(0.62, 1, 0.62),
		color = Color3.fromRGB(215, 45, 55),
		crumbs = { Color3.fromRGB(225, 245, 255), Color3.fromRGB(170, 215, 255) }, -- ice
	},
	HotDog = {
		size = Vector3.new(0.45, 0.32, 1.15),
		color = Color3.fromRGB(222, 170, 98),
		crumbs = { Color3.fromRGB(222, 170, 98), Color3.fromRGB(170, 60, 40), Color3.fromRGB(250, 205, 30) },
	},
	Nachos = {
		size = Vector3.new(0.95, 0.3, 0.75),
		color = Color3.fromRGB(245, 200, 70),
		crumbs = { Color3.fromRGB(245, 200, 70), Color3.fromRGB(255, 140, 20) },
	},
	Wings = {
		size = Vector3.new(0.85, 0.55, 0.65),
		color = Color3.fromRGB(200, 35, 40),
		crumbs = { Color3.fromRGB(150, 80, 30), Color3.fromRGB(190, 105, 45) },
	},
}

local player = Players.LocalPlayer
local random = Random.new()

type FxEvent = {
	kind: "ticket" | "snack",
	counter: BasePart,
	amount: number,
	multiplier: number, -- the guest's rarity: above 1 is a star's sale
	boost: number, -- the owner's cash pass (2 with 2x Cash, D-059), else 1
	guestId: number,
	actorUserId: number,
	items: { string }, -- a snack sale's order (D-032); empty for a ticket
}

type CleanEvent = {
	position: Vector3,
	actorUserId: number,
}

local ServiceFxController = {}

local handOverTrack: AnimationTrack? = nil
local holdingPrompt: ProximityPrompt? = nil

-- A snack sale's order: a short list of item ids, or nothing.
local function parseItems(value: unknown): { string }?
	if value == nil then
		return {} -- an older server: no list
	end
	if type(value) ~= "table" then
		return nil
	end
	local list = value :: { [unknown]: unknown }
	local items: { string } = {}
	for index = 1, MAX_ITEMS + 1 do
		local item = list[index]
		if item == nil then
			break
		end
		if type(item) ~= "string" or index > MAX_ITEMS then
			return nil
		end
		table.insert(items, item)
	end
	return items
end

-- The server sends a plain table; check every field before trusting its shape.
local function parse(payload: unknown): FxEvent?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local kind = data.kind
	local counter = data.counter
	local amount = data.amount
	local multiplier = data.multiplier
	local boost = if type(data.boost) == "number" then data.boost else 1 -- an older server sends none
	local guestId = data.guestId
	local actorUserId = data.actorUserId
	local items = parseItems(data.items)
	if
		(kind ~= "ticket" and kind ~= "snack")
		or typeof(counter) ~= "Instance"
		or not (counter :: Instance):IsA("BasePart")
		or type(amount) ~= "number"
		or type(multiplier) ~= "number"
		or type(guestId) ~= "number"
		or type(actorUserId) ~= "number"
		or items == nil
	then
		return nil -- e.g. the counter has not streamed in on this client
	end
	return {
		kind = kind :: "ticket" | "snack",
		counter = counter :: BasePart,
		amount = amount :: number,
		multiplier = multiplier :: number,
		boost = boost,
		guestId = guestId :: number,
		actorUserId = actorUserId :: number,
		items = items :: { string },
	}
end

local function parseClean(payload: unknown): CleanEvent?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local position = data.position
	local actorUserId = data.actorUserId
	if typeof(position) ~= "Vector3" or type(actorUserId) ~= "number" then
		return nil
	end
	return { position = position :: Vector3, actorUserId = actorUserId :: number }
end

local function lookOf(itemId: string): SnackLook
	return SNACK_LOOKS[itemId] or SNACK_LOOKS.Popcorn
end

-- The bits the snack bar pops while you hold E: of the order's first food.
local function holdCrumbs(counter: BasePart): { Color3 }
	local order = counter:GetAttribute(ORDER_ATTRIBUTE)
	local first = if type(order) == "string" then string.split(order, ",")[1] else nil
	return lookOf(first or "Popcorn").crumbs
end

local function isNearCamera(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= MAX_FX_DISTANCE
end

-- Build mode hides the floors above the one you build on, on this screen only
-- (docs/16-FLOORS.md). A seat up there is hidden when everything at its
-- cushion (the seat, its trash, the floor) is faded out.
local function isHiddenSeat(position: Vector3): boolean
	local parts = Workspace:GetPartBoundsInRadius(position, SEAT_PROBE_RADIUS)
	for _, part in parts do
		if part.LocalTransparencyModifier < 1 then
			return false
		end
	end
	return #parts > 0
end

local function counterTop(counter: BasePart): Vector3
	return counter.Position + Vector3.new(0, counter.Size.Y / 2 + 0.5, 0)
end

local function guestRoot(counter: BasePart, guestId: number): BasePart?
	local plot: Instance? = counter
	while plot ~= nil and not (plot:IsA("Model") and CollectionService:HasTag(plot, PLOT_TAG)) do
		plot = plot.Parent
	end
	local guests = plot and plot:FindFirstChild("Guests")
	local model = guests and guests:FindFirstChild(`Guest{guestId}`)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function effectPart(name: string, size: Vector3, color: Color3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = cframe
	part.Parent = Workspace
	return part
end

-- Slides a local part to `target`, then removes it.
local function fly(part: BasePart, target: Vector3, seconds: number)
	local tween = TweenService:Create(
		part,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(target) * part.CFrame.Rotation }
	)
	tween.Completed:Once(function()
		part:Destroy()
	end)
	tween:Play()
end

local function floatText(counter: BasePart, text: string, color: Color3)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PayoutText"
	billboard.Adornee = counter
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, counter.Size.Y / 2 + 2, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = billboard
	billboard.Parent = player:WaitForChild("PlayerGui")

	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffset = billboard.StudsOffset + Vector3.new(0, 3, 0) })
		:Play()
	local fade = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade.Completed:Once(function()
		billboard:Destroy()
	end)
	fade:Play()
end

-- Little balls that jump out of the counter and fall: popcorn, or gold coins.
local function burst(origin: Vector3, count: number, colors: { Color3 }, size: number)
	if PlayerSettings.lowEffects() then
		return
	end
	for _ = 1, count do
		local kernel = Instance.new("Part")
		kernel.Name = "FxKernel"
		kernel.Shape = Enum.PartType.Ball
		kernel.Size = Vector3.new(size, size, size)
		kernel.Color = colors[random:NextInteger(1, #colors)]
		kernel.Material = Enum.Material.SmoothPlastic
		kernel.CanQuery = false
		kernel.CanTouch = false
		kernel.CastShadow = false
		kernel.Position = origin
		kernel.Parent = Workspace
		kernel.AssemblyLinearVelocity =
			Vector3.new(random:NextNumber(-6, 6), random:NextNumber(14, 22), random:NextNumber(-6, 6))
		task.delay(1.5, function()
			kernel:Destroy()
		end)
	end
end

-- The Legendary fanfare peaks about 3.7 times louder than the cash register
-- at the same volume (PR #13 Studio test), so it plays at half the default.
local LEGENDARY_VOLUME = 0.25

-- Each sound comes from its counter and fades with distance (Roblox's
-- default: full volume within 10 studs). SoundBank keeps every sale sound
-- loaded, so it starts the moment the sale shows.
local function playSound(soundId: string, parent: Instance, options: SoundBank.Options?)
	SoundBank.play(soundId, parent, options)
end

local function playHandOver()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return
	end
	if handOverTrack == nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = HAND_OVER_ANIMATION
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return
		end
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		handOverTrack = track
	end
	local track = handOverTrack :: AnimationTrack
	track:Play(0.1)
	task.delay(HAND_OVER_SECONDS, function()
		track:Stop(0.2)
	end)
end

local function onServiceFx(event: FxEvent)
	local counter = event.counter
	local top = counterTop(counter)
	if not isNearCamera(top) or PlayerSettings.hidden(counter) then
		return
	end
	local creature = event.multiplier > 1 -- it pays more: gold text and coins
	local star = event.multiplier >= STAR_MULTIPLIER
	local target = guestRoot(counter, event.guestId)
	local targetPosition = if target
		then target.Position + Vector3.new(0, 1, 0)
		else top + Vector3.new(0, 0, 4)
	-- Build mode hides the counters while you build in the basement under
	-- them (docs/16-FLOORS.md): the sale still rings, but nothing flies out
	-- of a counter you can't see.
	local seen = counter.LocalTransparencyModifier < 1

	if event.kind == "ticket" then
		if seen then
			local price = `${PayoutText.withCommas(event.amount)}`
			BoothFx.sell(counter, price, targetPosition, event.actorUserId == player.UserId)
		end
		playSound(Config.ServiceSounds.ticketSale, counter)
	else
		local items: { string } = if #event.items > 0 then event.items else { "Popcorn" }
		if seen then
			burst(top, 10, lookOf(items[1]).crumbs, 0.35)
			-- Each item slides over, side by side, one just after the other.
			for index, id in items do
				local look = lookOf(id)
				local side = Vector3.new((index - (#items + 1) / 2) * 0.9, 0, 0)
				local snack = effectPart(`Fx{id}`, look.size, look.color, CFrame.new(top + side))
				task.delay((index - 1) * 0.08, fly, snack, targetPosition + side * 0.5, 0.4)
			end
		end
		playSound(Config.ServiceSounds.snackServe, counter)
	end

	if seen then
		floatText(
			counter,
			PayoutText.format(event.amount, event.multiplier, event.boost),
			if creature then GOLD else GREEN
		)
	end
	if creature and seen then
		burst(top, PayoutText.coins(event.multiplier), { GOLD, Color3.fromRGB(255, 230, 120) }, 0.5)
	end
	if star then
		playSound(Config.ServiceSounds.legendary, counter, { volume = LEGENDARY_VOLUME })
	end
	if event.actorUserId == player.UserId then
		playHandOver()
	end
end

-- A seat was cleaned: a sparkle on it and a scrub (the server cleaned it first).
local function onCleanFx(event: CleanEvent)
	if not isNearCamera(event.position) then
		return
	end
	local spot = effectPart(
		"FxClean",
		Vector3.new(1, 1, 1),
		Color3.new(1, 1, 1),
		CFrame.new(event.position + Vector3.new(0, 0.8, 0))
	)
	spot.Transparency = 1
	-- A seat on a floor build mode hides still sounds clean, but sparkles
	-- nothing over the floor you build on.
	if not isHiddenSeat(event.position) and not PlayerSettings.lowEffects() then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = CLEAN_SPARKLE_TEXTURE
		sparkle.Color = ColorSequence.new(Color3.new(1, 1, 1), GOLD)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Speed = NumberRange.new(3, 7)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Rotation = NumberRange.new(0, 360)
		sparkle.Rate = 0 -- only the burst below
		sparkle.Parent = spot
		sparkle:Emit(16)
	end
	playSound(Config.ServiceSounds.cleanSeat, spot)
	task.delay(2, function()
		spot:Destroy()
	end)
end

-- Bits of the order pop out of the counter while you hold E on your snack
-- bar: kernels for popcorn, bun and mustard for a hot dog (D-032).
local function popWhileHolding(prompt: ProximityPrompt)
	local counter = prompt.Parent
	if counter == nil or not counter:IsA("BasePart") or not CollectionService:HasTag(counter, SNACK_TAG) then
		return
	end
	holdingPrompt = prompt
	local crumbs = holdCrumbs(counter)
	local stopAt = os.clock() + Config.SNACK_HOLD_SECONDS + 0.5
	task.spawn(function()
		while holdingPrompt == prompt and os.clock() < stopAt and counter.Parent ~= nil do
			burst(counterTop(counter), 2, crumbs, 0.3)
			task.wait(0.1)
		end
	end)
end

local function stopPopping(prompt: ProximityPrompt)
	if holdingPrompt == prompt then
		holdingPrompt = nil
	end
end

function ServiceFxController.init() end

function ServiceFxController.start()
	task.spawn(SoundBank.preload, {
		Config.ServiceSounds.ticketSale,
		Config.ServiceSounds.snackServe,
		Config.ServiceSounds.legendary,
		Config.ServiceSounds.cleanSeat,
	})
	player.CharacterAdded:Connect(function()
		handOverTrack = nil -- the new character has a new Animator
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(popWhileHolding)
	ProximityPromptService.PromptButtonHoldEnded:Connect(stopPopping)
	ProximityPromptService.PromptTriggered:Connect(stopPopping)

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ServiceFx")
	assert(remote:IsA("RemoteEvent"), "ServiceFx must be a RemoteEvent")
	remote.OnClientEvent:Connect(function(payload: unknown)
		local event = parse(payload)
		if event then
			onServiceFx(event)
		end
	end)
	local cleanRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CleanFx")
	assert(cleanRemote:IsA("RemoteEvent"), "CleanFx must be a RemoteEvent")
	cleanRemote.OnClientEvent:Connect(function(payload: unknown)
		local event = parseClean(payload)
		if event then
			onCleanFx(event)
		end
	end)
end

return ServiceFxController
