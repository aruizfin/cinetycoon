--!strict
-- CreatureFx: what pops out of a creature in its moments, on this client
-- only (CreatureController times it): its comic word ("CIAK!"), and the burst
-- a gag or one of its cues asks for by name (CreatureSpec.EFFECTS):
--   chalk, snow, puff -> dust, a flurry, a small cloud (particles)
--   hearts, stars     -> little signs that float up and fade: Stellina's
--                        kiss, the fox's five stars
--   slurp             -> drops of slushie going up a straw (the walrus)
--   pop3d             -> the tarsier's glasses, out on two springs in a red
--                        and cyan flash
--   popcorn           -> the opossum's popcorn, up in the air and all over
--                        the floor
--   ghost             -> its ghost floats out of its mouth, and is pulled
--                        back in when it stops playing dead
--
-- Nothing to upload: parts, particles and text. The Settings' Effects: Low
-- skips every burst; a word always shows.
--
-- COSMETIC ONLY: made here, seen here, gone in a second or two.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreaturePose = require(Shared:WaitForChild("Logic"):WaitForChild("CreaturePose"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))

local CHALK = Color3.fromRGB(242, 242, 242)
local SNOW = Color3.fromRGB(235, 248, 255)
local PUFF = Color3.fromRGB(250, 250, 250)
local WORD_EDGE = Color3.fromRGB(25, 20, 10)

-- A little sign that floats up (hearts, stars): text, so no image to upload.
-- Emoji only: the game's font has no such signs of its own, and Roblox draws
-- nothing at all for one that is no emoji (★; PR #26's Studio test, finding 1).
-- What floats out of a creature, five at a time. `fan`: they open like a hand
-- of cards, all of one size, so each one shows.
type Sign = { glyph: string, colors: { Color3 }, edge: Color3, fan: boolean? }
local HEART: Sign = {
	glyph = "♥",
	colors = { Color3.fromRGB(255, 79, 123), Color3.fromRGB(255, 140, 180), Color3.fromRGB(226, 33, 62) },
	edge = Color3.fromRGB(90, 10, 30),
}
local STAR: Sign = {
	glyph = "⭐",
	colors = { Color3.new(1, 1, 1), Color3.fromRGB(255, 226, 120) }, -- the emoji is gold already
	edge = Color3.fromRGB(96, 58, 6),
	fan = true,
}
local SIGNS = 5 -- at a time: a kiss's hearts, a review's five stars
local FAN_STEP = 28 -- degrees from one to the next
local FAN_REACH = 2.1 -- studs from where they start
local FAN_SIZE = 0.95 -- studs each: they end up side by side
local FLOAT = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- their way out

local SLURP_DROPS = 8 -- per straw

-- The 3D glasses' colours, and the springs they jump out on: one behind each
-- lens, from the face until the glasses are back on it.
local LENS_RED = Color3.fromRGB(240, 60, 84)
local LENS_CYAN = Color3.fromRGB(60, 192, 232)
local SPRING_SIDE = 0.6 -- studs from the glasses' middle to each spring
local SPRING_BACK = 0.24 -- studs from the bridge, on the face, to the back of the lenses
local SPRING_COILS = 6
local SPRING_RADIUS = 0.17
local SPRING_WIRE = 0.05
local SPRING_SECONDS = CreaturePose.OCCHIO_LAND_TIME - CreaturePose.OCCHIO_HIT_TIME

-- A popped kernel: three little balls stuck together (size, where, colour).
type Puff = { size: number, at: Vector3, color: Color3 }
local KERNEL: { Puff } = {
	{ size = 0.36, at = Vector3.new(0, 0, 0), color = Color3.fromRGB(255, 246, 220) },
	{ size = 0.29, at = Vector3.new(0.17, 0.07, 0.04), color = Color3.fromRGB(255, 236, 184) },
	{ size = 0.23, at = Vector3.new(-0.1, 0.14, -0.08), color = Color3.fromRGB(250, 208, 104) },
}
local KERNELS = 9
local KERNEL_GRAVITY = 40 -- studs/s²: a cartoon's, so you see them fly
local KERNEL_UP = NumberRange.new(1.4, 3.2) -- studs over the box, at the top
local KERNEL_OUT = NumberRange.new(1, 2.8) -- studs from the box, where they land
local KERNEL_HOP = 0.25 -- studs: one little bounce
local KERNEL_LIES = 0.45 -- seconds on the floor
local KERNEL_GONE = 0.2 -- seconds to shrink to nothing

local GHOST_UP = 2.6 -- studs over its mouth
local GHOST_RISE = 0.35 -- seconds
local GHOST_BACK = 0.16 -- pulled back in this fast
-- It is out until its owner gets up again (the sheet's cue is at 0.55).
local GHOST_OUT = CreaturePose.DEAD_UP_TIME - 0.55

-- Who an effect comes from: a creature's model and root.
export type Source = { model: Model, root: BasePart }

local CreatureFx = {}

CreatureFx.MAX_DISTANCE = 150 -- studs; no effect farther than this from the camera (same as ServiceFx)

local random = Random.new()

function CreatureFx.findPoint(source: Source, name: string): Attachment?
	local found = source.model:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found else nil
end

-- A sign or a word over an attachment: a billboard with one line of text,
-- which pops up to its full size.
local function sign(
	at: Attachment,
	name: string,
	size: UDim2,
	text: string,
	color: Color3,
	edge: Color3,
	popSeconds: number
): (BillboardGui, TextLabel, UIScale)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = name
	billboard.Adornee = at
	billboard.Size = size
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = CreatureFx.MAX_DISTANCE

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Fonts.title
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = edge
	label.Parent = billboard

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 0.2
	uiScale.Parent = label
	billboard.Parent = at
	TweenService:Create(
		uiScale,
		TweenInfo.new(popSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	return billboard, label, uiScale
end

-- Moves a billboard to `offset` (studs, world axes) over `seconds`.
local function floatTo(billboard: BillboardGui, offset: Vector3, seconds: number)
	TweenService:Create(billboard, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = offset,
	}):Play()
end

-- Fades a sign's text out from `after` seconds on, then removes it.
local function fadeAfter(billboard: BillboardGui, label: TextLabel, after: number, seconds: number)
	task.delay(after, function()
		TweenService
			:Create(label, TweenInfo.new(seconds), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
	end)
	task.delay(after + seconds + 0.1, function()
		billboard:Destroy()
	end)
end

-- Comic text that pops up at a point of the creature, floats up and fades.
-- `scale` is its size; `lift` starts it higher, e.g. above the rarity
-- nametag.
function CreatureFx.word(
	source: Source,
	pointName: string,
	text: string,
	color: Color3,
	scale: number,
	lift: number
)
	local point = CreatureFx.findPoint(source, pointName)
	if point == nil then
		return
	end
	-- It hangs over the root, from where the point is now: a head that falls
	-- (the opossum's) leaves its word in the air.
	local at = Instance.new("Attachment")
	at.Name = "CreatureWord"
	at.Position = source.root.CFrame:PointToObjectSpace(point.WorldPosition)
	at.Parent = source.root
	local size = UDim2.fromScale(7 * scale, 2.2 * scale)
	local billboard, label = sign(at, "CreatureText", size, text, color, WORD_EDGE, 0.25)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	label.Rotation = random:NextNumber(-8, 8)
	floatTo(billboard, Vector3.new(0, lift + 2, 0), 1.2)
	fadeAfter(billboard, label, 0.8, 0.4)
	task.delay(1.4, function()
		at:Destroy()
	end)
end

-- A burst of small bright specks (chalk dust, a Mythic's gold).
function CreatureFx.burst(at: Attachment, color: Color3, count: number, speed: NumberRange, spread: number)
	if PlayerSettings.lowEffects() then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.4
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = speed
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Drag = 4
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Parent = at
	emitter:Emit(count)
	task.delay(1.5, function()
		emitter:Destroy()
	end)
end

-- Signs that float out of a point and fade: a kiss thrown toward the front
-- and up (Stellina, D-081), or five stars that open like a fan (the fox,
-- D-094).
local function signs(source: Source, at: Attachment, look: Sign)
	local frame = source.root.CFrame
	for index = 1, SIGNS do
		task.delay((index - 1) * 0.06, function()
			if at.Parent == nil then
				return
			end
			local width = if look.fan then FAN_SIZE else random:NextNumber(0.9, 1.4)
			local color = look.colors[random:NextInteger(1, #look.colors)]
			local billboard, label =
				sign(at, "CreatureSign", UDim2.fromScale(width, width), look.glyph, color, look.edge, 0.2)
			label.TextStrokeTransparency = 0.3
			if look.fan then
				-- Left to right as you see it, from wherever you look.
				local lean = (index - (SIGNS + 1) / 2) * FAN_STEP
				local angle = math.rad(lean)
				label.Rotation = lean
				TweenService:Create(billboard, FLOAT, {
					StudsOffset = Vector3.new(math.sin(angle), math.cos(angle), 0) * FAN_REACH,
				}):Play()
			else
				label.Rotation = random:NextNumber(-20, 20)
				-- Out toward the front (a creature faces its root's -Z), up and a little sideways.
				local drift = frame.LookVector * random:NextNumber(1.5, 3)
					+ Vector3.yAxis * random:NextNumber(1.5, 3)
					+ frame.RightVector * random:NextNumber(-1.3, 1.3)
				floatTo(billboard, drift, FLOAT.Time)
			end
			fadeAfter(billboard, label, 0.6, 0.5)
		end)
	end
end

-- Snowflakes that burst out of a point and drift down (the walrus, D-090).
local function snowfall(at: Attachment, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.3
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1, 1.6)
	emitter.Speed = NumberRange.new(3, 6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -6, 0)
	emitter.Drag = 2
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Parent = at
	emitter:Emit(26)
	task.delay(2, function()
		emitter:Destroy()
	end)
end

-- A small ball nothing touches, moved by hand: a drop, a bit of popcorn.
-- Kept in Workspace, so a star's outline (a Highlight) leaves it alone.
local function ball(name: string, size: number, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Material = material
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Drops of slushie going up a straw, from a cup's point into the mouth's,
-- one after another for most of a second (the walrus's slurp, D-090).
local function slurp(from: Attachment, to: Attachment, color: Color3)
	for index = 1, SLURP_DROPS do
		task.delay((index - 1) * 0.09, function()
			if from.Parent == nil or to.Parent == nil then
				return
			end
			local drop = ball("SlurpDrop", 0.28, color, Enum.Material.Neon)
			drop.CFrame = CFrame.new(from.WorldPosition)
			drop.Parent = Workspace
			TweenService:Create(drop, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(to.WorldPosition),
				Size = Vector3.new(0.12, 0.12, 0.12),
			}):Play()
			task.delay(0.32, function()
				drop:Destroy()
			end)
		end)
	end
end

-- The tarsier's glasses jump off its face (D-094): a flash in their two
-- colours, and a spring behind each lens. A spring is a SpringConstraint that
-- pulls at nothing: Roblox draws its coil between its two ends, one on the
-- face and one on the glasses, and stretches it as they fly.
local function pop3d(source: Source, at: Attachment)
	CreatureFx.burst(at, LENS_RED, 12, NumberRange.new(6, 10), 180)
	CreatureFx.burst(at, LENS_CYAN, 12, NumberRange.new(6, 10), 180)
	local glasses = source.model:FindFirstChild("Glasses")
	local hinge = if glasses then glasses:FindFirstChildOfClass("Motor6D") else nil
	local face = if hinge then hinge.Part0 else nil
	if glasses == nil or hinge == nil or face == nil then
		return
	end
	for _, side in { -1, 1 } do
		local from = Instance.new("Attachment")
		from.Name = "SpringFace"
		from.CFrame = hinge.C0 * CFrame.new(side * SPRING_SIDE, 0, 0)
		from.Parent = face
		local to = Instance.new("Attachment")
		to.Name = "SpringLens"
		to.CFrame = hinge.C1 * CFrame.new(side * SPRING_SIDE, 0, -SPRING_BACK)
		to.Parent = glasses
		local spring = Instance.new("SpringConstraint")
		spring.Name = "GlassesSpring"
		spring.Attachment0 = from
		spring.Attachment1 = to
		spring.Stiffness = 0
		spring.Damping = 0
		spring.MaxForce = 0
		spring.Coils = SPRING_COILS
		spring.Radius = SPRING_RADIUS
		spring.Thickness = SPRING_WIRE
		-- The lens on its left is the red one.
		spring.Color = BrickColor.new(if side < 0 then LENS_RED else LENS_CYAN)
		spring.Visible = true
		spring.Parent = glasses
		task.delay(SPRING_SECONDS, function()
			spring:Destroy()
			from:Destroy()
			to:Destroy()
		end)
	end
end

-- One popped kernel in the air: where it started, how it flies, how it spins.
type Kernel = {
	parts: { Part },
	from: Vector3,
	out: Vector3, -- to where it lands, along the floor
	rise: number, -- studs a second, up, as it leaves
	flight: number, -- seconds until it lands
	hop: number, -- seconds of its one bounce
	spin: Vector3, -- radians a second
	turn: CFrame,
}

-- Where a kernel is, how it is turned and how much of it is left `t`
-- seconds after the box threw it: up and down in an arc, one little bounce, a
-- rest on the floor (its middle at height `lowest`), gone.
local function kernelAt(kernel: Kernel, t: number, lowest: number): (CFrame, number)
	local flight, hop = kernel.flight, kernel.hop
	local g = KERNEL_GRAVITY
	local air = math.min(t, flight + hop)
	local position: Vector3
	if air < flight then
		position = kernel.from
			+ kernel.out * (air / flight)
			+ Vector3.yAxis * (kernel.rise * air - g * air * air / 2)
	else
		local after = air - flight
		local along = kernel.from + kernel.out * (1 + 0.35 * after / flight) -- it rolls on a little
		position = Vector3.new(along.X, lowest + g * after * (hop - after) / 2, along.Z)
	end
	local spin = kernel.spin * air
	local left = 1 - math.clamp((t - flight - hop - KERNEL_LIES) / KERNEL_GONE, 0, 1)
	return CFrame.new(position) * CFrame.Angles(spin.X, spin.Y, spin.Z) * kernel.turn, left
end

-- The opossum's popcorn goes up in the air and lands all round it (D-094).
local function popcorn(at: Attachment, floorY: number)
	local from = at.WorldPosition
	local lowest = floorY + KERNEL[1].size / 2
	local kernels: { Kernel } = {}
	local parts: { BasePart } = {}
	local longest = 0
	for index = 1, KERNELS do
		-- All the way round, each in its own slice.
		local angle = (index + random:NextNumber(-0.4, 0.4)) / KERNELS * 2 * math.pi
		local reach = random:NextNumber(KERNEL_OUT.Min, KERNEL_OUT.Max)
		local up = random:NextNumber(KERNEL_UP.Min, KERNEL_UP.Max)
		local down = math.max(from.Y + up - lowest, 0)
		local flight = math.sqrt(2 * up / KERNEL_GRAVITY) + math.sqrt(2 * down / KERNEL_GRAVITY)
		local kernel: Kernel = {
			parts = {},
			from = from,
			out = Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach),
			rise = math.sqrt(2 * KERNEL_GRAVITY * up),
			flight = flight,
			hop = 2 * math.sqrt(2 * KERNEL_HOP / KERNEL_GRAVITY),
			spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9)),
			turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		}
		for _, puff in KERNEL do
			local part = ball("Popcorn", puff.size, puff.color, Enum.Material.SmoothPlastic)
			part.CFrame = CFrame.new(from)
			part.Parent = Workspace
			table.insert(kernel.parts, part)
			table.insert(parts, part)
		end
		longest = math.max(longest, flight + kernel.hop + KERNEL_LIES + KERNEL_GONE)
		table.insert(kernels, kernel)
	end
	local start = os.clock()
	local frames: { CFrame } = table.create(#parts, CFrame.identity)
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local t = os.clock() - start
		if t >= longest then
			connection:Disconnect()
			for _, part in parts do
				part:Destroy()
			end
			return
		end
		local index = 0
		for _, kernel in kernels do
			local frame, left = kernelAt(kernel, t, lowest)
			for which, puff in KERNEL do
				index += 1
				frames[index] = frame * CFrame.new(puff.at * left)
				if left < 1 then
					local size = math.max(puff.size * left, 0.05)
					kernel.parts[which].Size = Vector3.new(size, size, size)
				end
			end
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

-- Its ghost floats out of its mouth and sways over it, until it stops
-- playing dead: then the ghost is pulled back in (D-094).
local function ghost(at: Attachment)
	local billboard, label, uiScale =
		sign(at, "CreatureGhost", UDim2.fromScale(2, 2), "👻", Color3.new(1, 1, 1), WORD_EDGE, GHOST_RISE)
	label.TextStrokeTransparency = 1
	label.TextTransparency = 0.1
	label.Position = UDim2.fromScale(-0.16, 0)
	TweenService:Create(
		label,
		TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.fromScale(0.16, 0) }
	):Play()
	floatTo(billboard, Vector3.new(0, GHOST_UP, 0), GHOST_RISE)
	task.delay(GHOST_OUT, function()
		local back = TweenInfo.new(GHOST_BACK, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(billboard, back, { StudsOffsetWorldSpace = Vector3.zero }):Play()
		TweenService:Create(uiScale, back, { Scale = 0.1 }):Play()
	end)
	task.delay(GHOST_OUT + GHOST_BACK, function()
		billboard:Destroy()
	end)
end

-- The burst called `effect` (CreatureSpec.EFFECTS) at one of the creature's
-- points, in `color` (hex) or its own colours. A slurp goes from the point to
-- `toPoint`; popcorn lands on the floor, at height `floorY`.
function CreatureFx.play(
	source: Source,
	effect: string?,
	pointName: string,
	color: string?,
	toPoint: string,
	floorY: number
)
	if effect == nil or PlayerSettings.lowEffects() then
		return
	end
	local at = CreatureFx.findPoint(source, pointName)
	if at == nil then
		return
	end
	local tint = if color then Color3.fromHex(color) else nil
	if effect == "chalk" then
		CreatureFx.burst(at, tint or CHALK, 14, NumberRange.new(5, 9), 70) -- chalk dust off the slate
	elseif effect == "hearts" then
		signs(source, at, HEART)
	elseif effect == "stars" then
		signs(source, at, STAR)
	elseif effect == "snow" then
		snowfall(at, tint or SNOW)
	elseif effect == "puff" then
		CreatureFx.burst(at, tint or PUFF, 12, NumberRange.new(2, 4), 180)
	elseif effect == "slurp" then
		local to = CreatureFx.findPoint(source, toPoint)
		if to then
			slurp(at, to, tint or SNOW)
		end
	elseif effect == "pop3d" then
		pop3d(source, at)
	elseif effect == "popcorn" then
		popcorn(at, floorY)
	elseif effect == "ghost" then
		ghost(at)
	end
end

return CreatureFx
