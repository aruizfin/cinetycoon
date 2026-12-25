--!strict
-- CreatureController: brings creature guests to life on this client.
--   Every frame  -> idle, waddle or sit pose on the creature's Motor6D rig
--                   and on its game-ready mesh's bones, the same pose
--                   (procedural, until the Blender animations exist).
--   Arrival      -> its arrival gag (the species sheet's `gags`, D-081):
--                   the Pellicano's honk, "CIAK CIAK!"; Stellina's
--                   red-carpet pose, a kiss, "MUAH MUAH!", then she peeks
--                   over her shades and winks; the walrus's shiver,
--                   "BRRR!", under a flurry of snow (D-090). And a light show: a
--                   Legendary's sky-blue light pillar and a gush of star
--                   sparkles (D-047), a Mythic's gold pillar and gold sparks.
--   Legendary    -> "projector light" the whole visit (D-047, Logic/StarLook):
--                   a warm spotlight from above, a sky-blue rim light, star
--                   sparkles rising round its feet. No gold light: gold is
--                   the Mythic's.
--   Mythic       -> gold, bigger, and it glitters the whole visit (D-045).
--   Served       -> its served gag (the server calls Creatures.playServed):
--                   the clapperboard beak slams, "CIAK!", chalk dust; or
--                   Stellina's air kiss, "MUAH!", floating hearts. Its sound,
--                   word and burst come at the pose's moment (CreaturePose.hitTime).
--                   A gag's cues (D-090) add more steps on its timeline:
--                   the walrus slurps its slushies up its straws, "GLU GLU!",
--                   the cups crumple, an ice cap freezes on its head and
--                   thaws. Cues show and hide its props on this client only,
--                   and the props go back as they were when the action ends.
--
-- Settings (docs/05-UI.md section 8): Effects: Low skips the sparkle, dust,
-- heart and snow bursts and the slurps, not the props (the sparkles that keep rising stop with every other emitter,
-- SettingsController); Other cinemas: Hide skips another cinema's creatures
-- altogether: no pose, sound or show (GuestFadeController hides them).
--
-- COSMETIC ONLY. The server builds the creature and decides everything; this
-- reads the model's tag and attributes and draws effects only this client sees.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local Logic = Shared:WaitForChild("Logic")
local CreaturePose = require(Logic:WaitForChild("CreaturePose"))
local CreatureSpec = require(Logic:WaitForChild("CreatureSpec"))
local StarLook = require(Logic:WaitForChild("StarLook"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))
local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))

local ANIMATE_DISTANCE = 250 -- studs; farther creatures keep their last pose
local MAX_FX_DISTANCE = 150 -- skip effects too far away to see (same as ServiceFx)
local ARRIVAL_WINDOW = 4 -- seconds: a creature older than this streamed in, it did not just arrive
local POSE_SMOOTHING = 10 -- higher = snappier when it sits down or stands up
local BLEND_SECONDS = 0.4 -- how long that blend lasts
local TELEPORT_SPEED = 60 -- studs/s; faster than this is a snap into place, not walking
-- A creature appears on the street in front of the cinema, about 55 to 60
-- studs from the counters (docs/20-GUEST-ARRIVALS.md), so its arrival honk
-- stays at full volume farther out than other sounds.
local HONK_FULL_VOLUME_STUDS = 60
local MAX_SHORTFALL = 0.5 -- studs; a root lower than this below standing is not standing up

local GOLD = Color3.fromRGB(255, 200, 40)
local CHALK = Color3.fromRGB(242, 242, 242)
local HEART_COLORS =
	{ Color3.fromRGB(255, 79, 123), Color3.fromRGB(255, 140, 180), Color3.fromRGB(226, 33, 62) }
local HEARTS = 5 -- per kiss
local SNOW = Color3.fromRGB(235, 248, 255)
local PUFF = Color3.fromRGB(250, 250, 250)
local SLURP_DROPS = 8 -- per straw

-- A bone of the game-ready mesh (D-066). Poses are written in the model's
-- axes (CreaturePose), but a bone turns about its own, which the mesh's
-- import turned (the Pellicano's: 180 degrees round Y). So its Transform is
-- the pose turned into the bone's frame: unturn * pose * turn.
type BonePose = {
	bone: Bone,
	turn: CFrame, -- the bone's rest frame against the model's axes, rotation only
	unturn: CFrame, -- its inverse
}

type Rig = {
	model: Model,
	root: BasePart,
	species: Creatures.Species,
	body: CreaturePose.Body,
	motors: { [string]: Motor6D },
	bones: { [string]: BonePose },
	base: CreaturePose.Pose, -- smoothed looping pose
	target: CreaturePose.Pose, -- scratch: this frame's looping pose
	out: CreaturePose.Pose, -- scratch: base + action, applied to the motors
	lastPosition: Vector3,
	speed: number, -- smoothed horizontal studs per second
	state: CreaturePose.State,
	blendUntil: number, -- smooth the pose until then (just sat down or stood up)
	standingY: number?, -- the root's height while it last walked (where the Humanoid holds it)
	timeOffset: number, -- so two creatures never move in sync
	action: CreaturePose.Action?,
	actionStart: number,
	lastSerial: number,
	sparkles: ParticleEmitter?, -- a Legendary's star sparkles (its projector light)
	pillar: BasePart?, -- a Legendary's arrival pillar while it glows
	cueGag: CreatureSpec.Gag?, -- the gag whose cues are running (its props may be out)
	cueToken: number, -- counts timelines, so a replaced gag's cues don't fire
	connections: { RBXScriptConnection },
}

local CreatureController = {}

local rigs: { [Model]: Rig } = {}
local random = Random.new()

local function cameraDistance(position: Vector3): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return math.huge
	end
	return (camera.CFrame.Position - position).Magnitude
end

local function findPoint(rig: Rig, name: string): Attachment?
	local found = rig.model:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found else nil
end

-- From the creature, fading out by 140 studs. `fullVolumeStuds` keeps it at
-- full volume that far out (default 10); `stopAfter` cuts it short, faded.
-- SoundBank keeps the sound loaded, so the clap lands with the slam instead
-- of 0.3 s after it.
local function playSound(rig: Rig, soundId: string, fullVolumeStuds: number?, stopAfter: number?)
	SoundBank.play(soundId, rig.root, {
		volume = 0.8,
		rollOffMode = Enum.RollOffMode.InverseTapered,
		minDistance = fullVolumeStuds,
		maxDistance = 140,
		stopAfter = stopAfter,
	})
end

-- Comic text that pops up at a point of the creature, floats up and fades.
-- `lift` starts it higher, e.g. above the rarity nametag.
local function popText(rig: Rig, pointName: string, text: string, color: Color3, scale: number, lift: number)
	local anchor = findPoint(rig, pointName)
	if anchor == nil then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CreatureText"
	billboard.Adornee = anchor
	billboard.Size = UDim2.fromScale(7 * scale, 2.2 * scale)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = MAX_FX_DISTANCE

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(25, 20, 10)
	label.Rotation = random:NextNumber(-8, 8)
	label.Parent = billboard

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 0.2
	uiScale.Parent = label
	billboard.Parent = anchor

	TweenService
		:Create(uiScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	TweenService:Create(billboard, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, lift + 2, 0),
	}):Play()
	task.delay(0.8, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
	end)
	task.delay(1.3, function()
		billboard:Destroy()
	end)
end

local function burst(at: Attachment, color: Color3, count: number, speed: NumberRange, spread: number)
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

-- A gold beam from the sky onto a Mythic, like a premiere spotlight.
local function spotlight(rig: Rig)
	local floorY = rig.root.Position.Y - rig.root.Size.Y / 2 - rig.species.hipHeight
	local height = 30
	local beam = Instance.new("Part")
	beam.Name = "CreatureSpotlight"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.Neon
	beam.Color = GOLD
	beam.Transparency = 1
	beam.Size = Vector3.new(height, 7, 7)
	beam.CFrame = CFrame.new(rig.root.Position.X, floorY + height / 2, rig.root.Position.Z)
		* CFrame.Angles(0, 0, math.pi / 2)
	beam.Parent = Workspace
	TweenService:Create(beam, TweenInfo.new(0.3), { Transparency = 0.78 }):Play()
	task.delay(2.2, function()
		TweenService:Create(beam, TweenInfo.new(1), { Transparency = 1 }):Play()
	end)
	task.delay(3.4, function()
		beam:Destroy()
	end)
end

-- Hearts that float out of a point toward the front and up, and fade: a
-- kiss thrown (Stellina, D-081). Text hearts, so no image to upload.
local function hearts(rig: Rig, pointName: string, count: number)
	if PlayerSettings.lowEffects() then
		return
	end
	local anchor = findPoint(rig, pointName)
	if anchor == nil then
		return
	end
	local frame = rig.root.CFrame
	for index = 1, count do
		task.delay((index - 1) * 0.06, function()
			if anchor.Parent == nil then
				return
			end
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "CreatureHeart"
			billboard.Adornee = anchor
			local size = random:NextNumber(0.9, 1.4)
			billboard.Size = UDim2.fromScale(size, size)
			billboard.AlwaysOnTop = true
			billboard.LightInfluence = 0
			billboard.MaxDistance = MAX_FX_DISTANCE

			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.FredokaOne
			label.Text = "♥"
			label.TextColor3 = HEART_COLORS[random:NextInteger(1, #HEART_COLORS)]
			label.TextScaled = true
			label.TextStrokeTransparency = 0.3
			label.TextStrokeColor3 = Color3.fromRGB(90, 10, 30)
			label.Rotation = random:NextNumber(-20, 20)
			label.Parent = billboard

			local uiScale = Instance.new("UIScale")
			uiScale.Scale = 0.3
			uiScale.Parent = label
			billboard.Parent = anchor

			-- Out toward the front (a creature faces its root's -Z), up and a little sideways.
			local drift = frame.LookVector * random:NextNumber(1.5, 3)
				+ Vector3.yAxis * random:NextNumber(1.5, 3)
				+ frame.RightVector * random:NextNumber(-1.3, 1.3)
			TweenService:Create(
				uiScale,
				TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
			TweenService
				:Create(billboard, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					StudsOffsetWorldSpace = drift,
				})
				:Play()
			task.delay(0.6, function()
				TweenService
					:Create(label, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end)
			task.delay(1.2, function()
				billboard:Destroy()
			end)
		end)
	end
end

-- Snowflakes that burst out of a point and drift down (the walrus, D-090).
local function snowfall(at: Attachment, color: Color3)
	if PlayerSettings.lowEffects() then
		return
	end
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

-- Drops of slushie going up a straw, from a cup's point into the mouth's,
-- one after another for most of a second (the walrus's slurp, D-090).
local function slurp(rig: Rig, fromName: string, toName: string, color: Color3)
	if PlayerSettings.lowEffects() then
		return
	end
	local from, to = findPoint(rig, fromName), findPoint(rig, toName)
	if from == nil or to == nil then
		return
	end
	for index = 1, SLURP_DROPS do
		task.delay((index - 1) * 0.09, function()
			if from.Parent == nil or to.Parent == nil then
				return
			end
			local drop = Instance.new("Part")
			drop.Name = "SlurpDrop"
			drop.Shape = Enum.PartType.Ball
			drop.Size = Vector3.new(0.28, 0.28, 0.28)
			drop.Material = Enum.Material.Neon
			drop.Color = color
			drop.Anchored = true
			drop.CanCollide = false
			drop.CanQuery = false
			drop.CanTouch = false
			drop.CastShadow = false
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

-- A burst at one of the creature's points (CreatureSpec.EFFECTS), in
-- `color` (hex) or its own colours. A slurp goes from the point to `toPoint`.
local function playEffect(rig: Rig, effect: string?, pointName: string, color: string?, toPoint: string)
	if effect == nil then
		return
	end
	local tint = if color then Color3.fromHex(color) else nil
	if effect == "hearts" then
		hearts(rig, pointName, HEARTS)
		return
	elseif effect == "slurp" then
		slurp(rig, pointName, toPoint, tint or SNOW)
		return
	end
	local at = findPoint(rig, pointName)
	if at == nil then
		return
	end
	if effect == "chalk" then
		burst(at, tint or CHALK, 14, NumberRange.new(5, 9), 70) -- chalk dust off the slate
	elseif effect == "snow" then
		snowfall(at, tint or SNOW)
	elseif effect == "puff" then
		burst(at, tint or PUFF, 12, NumberRange.new(2, 4), 180)
	end
end

-- Shows the creature's props as they are `time` seconds into a gag (D-090),
-- on this client: a game-ready model's props, or the stand-in's parts of the
-- same names with what is welded to them. A negative time: as at rest.
local function setProps(rig: Rig, gag: CreatureSpec.Gag, time: number)
	local hidden = CreatureSpec.hiddenAt(rig.species, gag, time)
	for _, name in CreatureSpec.cueParts(rig.species, gag) do
		local part = rig.model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Transparency = if hidden[name] then 1 else 0
		end
	end
end

-- Ends the timeline of the creature's gag, if one is running: its props go
-- back as they are at rest, and its cues still to come don't fire.
local function endCues(rig: Rig)
	local gag = rig.cueGag
	if gag then
		rig.cueGag = nil
		setProps(rig, gag, -1)
	end
	rig.cueToken += 1
end

-- A step of a gag's timeline (CreatureSpec.Cue): its props, then its burst
-- and its sound if the creature is near enough to see.
local function playCue(rig: Rig, gag: CreatureSpec.Gag, cue: CreatureSpec.Cue)
	setProps(rig, gag, cue.at)
	if cameraDistance(rig.root.Position) > MAX_FX_DISTANCE or PlayerSettings.hidden(rig.model) then
		return
	end
	local sound = cue.sound
	if sound then
		playSound(rig, sound, nil, cue.play) -- SoundBank skips ""
	end
	playEffect(rig, cue.effect, cue.point or gag.point, cue.color, gag.point)
end

-- Starts a gag's timeline: each cue at its time, and the end of it when the
-- action ends (or, through startAction, when another starts).
local function startCues(rig: Rig, gag: CreatureSpec.Gag, seconds: number)
	local cues = CreatureSpec.cuesOf(gag)
	if #cues == 0 then
		return
	end
	rig.cueGag = gag
	local token = rig.cueToken
	for _, cue in cues do
		task.delay(cue.at, function()
			if rig.cueToken == token then
				playCue(rig, gag, cue)
			end
		end)
	end
	task.delay(seconds, function()
		if rig.cueToken == token then
			endCues(rig)
		end
	end)
end

-- A gag's moment, as the creature plays it: its word in this colour, its
-- sound and its burst (CreatureSpec.Gag).
type Moment = {
	gag: CreatureSpec.Gag,
	sound: string,
	color: Color3,
	scale: number, -- the word's size
	lift: number, -- how high over its point the word starts
	fullVolumeStuds: number?,
}

-- Starts a one-shot action on the creature. With a gag's `moment`, its
-- sound, word and burst come at the action's moment (CreaturePose.hitTime:
-- the beak's slam, the kiss leaving the glove, the pose landing), and its
-- cues at their times; the props they change go back when it ends.
local function startAction(rig: Rig, action: CreaturePose.Action, moment: Moment?)
	endCues(rig) -- the last gag's props go back first
	rig.action = action
	rig.actionStart = os.clock()
	if moment == nil then
		return
	end
	startCues(rig, moment.gag, CreaturePose.actionSeconds(action))
	if cameraDistance(rig.root.Position) > MAX_FX_DISTANCE or PlayerSettings.hidden(rig.model) then
		return -- still animate, but skip sound and effects far away (or not drawn here)
	end
	local function fire()
		if rigs[rig.model] ~= rig then
			return
		end
		local gag = moment.gag
		playSound(rig, moment.sound, moment.fullVolumeStuds)
		if gag.text ~= "" then
			popText(rig, gag.point, gag.text, moment.color, moment.scale, moment.lift)
		end
		playEffect(rig, gag.effect, gag.point, nil, gag.point)
	end
	local delay = CreaturePose.hitTime(action)
	if delay > 0 then
		task.delay(delay, fire)
	else
		fire()
	end
end

-- The floor under the creature, in its root's space (standing).
local function floorOffset(rig: Rig): number
	return -(rig.root.Size.Y / 2 + rig.species.hipHeight)
end

-- A point on the creature's root: it stays upright and turns with the
-- creature, and goes when the creature leaves.
local function rootPoint(rig: Rig, name: string, position: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Name = name
	point.Position = position
	point.Parent = rig.root
	return point
end

-- A Legendary arrives under its projector light (D-047): a sky-blue pillar
-- glows round it and follows it as it walks in, while its star sparkles
-- gush; then the pillar fades and they calm down.
local function projectorArrival(rig: Rig, look: StarLook.Projector)
	local pillar = look.pillar
	local tube = Instance.new("Part")
	tube.Name = "ProjectorPillar"
	tube.Shape = Enum.PartType.Cylinder -- along its X axis: turned upright below
	tube.Material = Enum.Material.Neon
	tube.Color = Color3.fromHex(pillar.color)
	tube.Transparency = 1
	tube.Size = Vector3.new(pillar.height, pillar.diameter, pillar.diameter)
	tube.CanCollide = false
	tube.CanQuery = false
	tube.CanTouch = false
	tube.CastShadow = false
	tube.Massless = true
	tube.CFrame = rig.root.CFrame
		* CFrame.new(0, floorOffset(rig) + pillar.height / 2, 0)
		* CFrame.Angles(0, 0, math.pi / 2)
	-- Outside the model, so its gold outline (a Highlight) leaves the light
	-- alone; removeRig clears it if the creature leaves while it glows.
	tube.Parent = Workspace
	local weld = Instance.new("WeldConstraint") -- follows it as it walks
	weld.Part0 = rig.root
	weld.Part1 = tube
	weld.Parent = tube
	rig.pillar = tube
	TweenService:Create(tube, TweenInfo.new(pillar.openSeconds), { Transparency = pillar.transparency })
		:Play()

	local sparkles = rig.sparkles
	if sparkles and not PlayerSettings.lowEffects() then
		sparkles:Emit(look.sparkles.burst)
		sparkles.Rate = look.sparkles.arrivalRate
	end
	task.delay(pillar.seconds, function()
		TweenService:Create(tube, TweenInfo.new(pillar.closeSeconds), { Transparency = 1 }):Play()
		if sparkles then
			sparkles.Rate = look.sparkles.rate
		end
	end)
	task.delay(pillar.seconds + pillar.closeSeconds + 0.1, function()
		tube:Destroy()
		if rig.pillar == tube then
			rig.pillar = nil
		end
	end)
end

local function playArrival(rig: Rig)
	if cameraDistance(rig.root.Position) > MAX_FX_DISTANCE or PlayerSettings.hidden(rig.model) then
		return
	end
	local gag = CreatureSpec.gagsOf(rig.species).arrival
	local projector = StarLook.projectorFor(rig.species.rarity)
	local mythic = rig.species.rarity == "Mythic"
	-- Its word in its gag's colour, else the star's own: the projector's warm
	-- white, a Mythic's gold. Above the nametag.
	local color = if gag.color
		then Color3.fromHex(gag.color)
		elseif projector then Color3.fromHex(projector.text)
		elseif mythic then GOLD
		else Color3.new(1, 1, 1)
	startAction(rig, gag.action :: CreaturePose.Action, {
		gag = gag,
		sound = rig.species.sounds.arrival,
		color = color,
		scale = if mythic then 1.6 else 1.3,
		lift = 2.5,
		fullVolumeStuds = HONK_FULL_VOLUME_STUDS,
	})
	if projector then
		projectorArrival(rig, projector)
	elseif mythic then
		spotlight(rig)
		local chest = findPoint(rig, "ChestFx")
		if chest then
			burst(chest, GOLD, 70, NumberRange.new(8, 14), 180)
		end
	end
end

-- A Legendary's projector light the whole visit (D-047): a warm spotlight
-- from above, a sky-blue rim light behind its head, and star sparkles rising
-- from a ring round its feet. All of it lives in the model, so it goes when
-- the creature leaves.
local function addProjectorLight(rig: Rig, look: StarLook.Projector)
	if rig.root:FindFirstChild("ProjectorSpot") then
		-- Already lit: the same model seen again.
		local stars = rig.model:FindFirstChild("ProjectorStars", true)
		rig.sparkles = if stars and stars:IsA("ParticleEmitter") then stars else nil
		return
	end
	local floor = floorOffset(rig)
	-- Its highest point, in its root's space: the server says how tall the
	-- model it built is (the mesh is taller than the stand-in's parts).
	local height = rig.model:GetAttribute("Height")
	local _, high = CreatureSpec.height(rig.species)
	local top = (if type(height) == "number" then height else high) - CreatureSpec.rootCentreY(rig.species)

	-- Under a room's ceiling, whatever floor it is on (StarLook says why).
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom -- straight down: the root stays upright
	spot.Color = Color3.fromHex(look.spot.color)
	spot.Brightness = look.spot.brightness
	spot.Range = look.spot.range
	spot.Angle = look.spot.angle
	spot.Shadows = look.spot.shadows
	spot.Parent = rootPoint(rig, "ProjectorSpot", Vector3.new(0, floor + look.spot.height, 0))

	local rim = Instance.new("PointLight")
	rim.Color = Color3.fromHex(look.rim.color)
	rim.Brightness = look.rim.brightness
	rim.Range = look.rim.range
	rim.Shadows = false
	-- +Z is behind: a creature faces its root's -Z, like every Roblox part.
	rim.Parent = rootPoint(rig, "ProjectorRim", Vector3.new(0, top + look.rim.above, look.rim.behind))

	-- A ParticleEmitter takes the shape of a part, not of an attachment: an
	-- invisible flat disc under its feet, welded on, that nothing touches.
	local stars = look.sparkles
	local ring = Instance.new("Part")
	ring.Name = "ProjectorSparkles"
	ring.Size = Vector3.new(stars.ring, 0.1, stars.ring)
	ring.Transparency = 1
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Massless = true
	ring.CFrame = rig.root.CFrame * CFrame.new(0, floor + 0.1, 0)
	ring.Parent = rig.model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rig.root
	weld.Part1 = ring
	weld.Parent = ring

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "ProjectorStars"
	sparkles.Shape = Enum.ParticleEmitterShape.Disc
	sparkles.ShapePartial = stars.partial -- from a ring, not the whole disc
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.Color = ColorSequence.new(Color3.fromHex(stars.from), Color3.fromHex(stars.to))
	sparkles.LightEmission = 1
	sparkles.LightInfluence = 0
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, stars.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Lifetime = NumberRange.new(stars.lifetime.min, stars.lifetime.max)
	sparkles.Speed = NumberRange.new(stars.speed.min, stars.speed.max)
	sparkles.Rotation = NumberRange.new(0, 360)
	sparkles.RotSpeed = NumberRange.new(-stars.spin, stars.spin)
	sparkles.Rate = stars.rate
	sparkles.Parent = ring
	rig.sparkles = sparkles
end

-- A Mythic glitters the whole visit: gold sparkles off its chest and a warm
-- glow. Both live in the model, so they go when it leaves.
local function addMythicAura(rig: Rig)
	local chest = findPoint(rig, "ChestFx")
	if chest then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "MythicSparkles"
		sparkles.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 250, 225))
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparkles.Lifetime = NumberRange.new(0.8, 1.4)
		sparkles.Rate = 8
		sparkles.Speed = NumberRange.new(1, 2.5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = chest
	end
	local glow = Instance.new("PointLight")
	glow.Name = "MythicGlow"
	glow.Color = GOLD
	glow.Brightness = 1.5 * StarLook.glowOf(rig.species.id)
	glow.Range = 10
	glow.Shadows = false
	glow.Parent = rig.root
end

-- The server played an action (Creatures.playAction): its served gag, with
-- its word, sound and burst, or just the pose.
local function onActionChanged(rig: Rig)
	local action: CreaturePose.Action?, serial: number? =
		CreaturePose.parseAction(rig.model:GetAttribute("Action"))
	if action == nil or serial == nil or serial == rig.lastSerial then
		return
	end
	rig.lastSerial = serial
	local gag = CreatureSpec.gagsOf(rig.species).served
	if gag.action ~= action then
		startAction(rig, action)
		return
	end
	startAction(rig, action, {
		gag = gag,
		sound = rig.species.sounds.snap,
		color = if gag.color then Color3.fromHex(gag.color) else CHALK,
		scale = 1,
		lift = 1,
		fullVolumeStuds = nil,
	})
end

-- A mesh bone's rest frame against the model's axes: the turns of its own
-- and its parent bones' frames, down from the MeshPart (which the server
-- welds square to the root).
local function restTurn(bone: Bone): CFrame
	local frame = bone.CFrame
	local parent = bone.Parent
	while parent ~= nil and parent:IsA("Bone") do
		frame = parent.CFrame * frame
		parent = parent.Parent
	end
	return frame.Rotation
end

-- Picks up a joint of the rig: a stand-in Motor6D, or a mesh bone named
-- after a joint (not the Root, which the poses never move).
local function addJoint(rig: Rig, thing: Instance)
	if rig.base[thing.Name] == nil then
		return
	end
	if thing:IsA("Motor6D") then
		rig.motors[thing.Name] = thing
	elseif thing:IsA("Bone") then
		local turn = restTurn(thing)
		rig.bones[thing.Name] = { bone = thing, turn = turn, unturn = turn:Inverse() }
	end
end

local function collectMotors(rig: Rig)
	for _, descendant in rig.model:GetDescendants() do
		addJoint(rig, descendant)
	end
end

local function removeRig(model: Model)
	local rig = rigs[model]
	if rig == nil then
		return
	end
	rigs[model] = nil
	endCues(rig)
	for _, connection in rig.connections do
		connection:Disconnect()
	end
	if rig.pillar then
		rig.pillar:Destroy()
		rig.pillar = nil
	end
end

local function addRig(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	if rigs[model] then
		return
	end
	local speciesId = model:GetAttribute("Species")
	local species = if type(speciesId) == "string" then Creatures.getSpecies(speciesId) else nil
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if species == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	if not CollectionService:HasTag(model, Creatures.TAG) or not model:IsDescendantOf(Workspace) then
		return -- removed while we waited
	end
	local rig: Rig = {
		model = model,
		root = root,
		species = species,
		body = CreatureSpec.body(species),
		motors = {},
		bones = {},
		base = CreaturePose.newPose(),
		target = CreaturePose.newPose(),
		out = CreaturePose.newPose(),
		lastPosition = root.Position,
		speed = 0,
		state = "Walk",
		blendUntil = 0,
		standingY = nil,
		timeOffset = random:NextNumber(0, 100),
		action = nil,
		actionStart = 0,
		lastSerial = 0,
		sparkles = nil,
		cueGag = nil,
		cueToken = 0,
		connections = {},
	}
	collectMotors(rig)
	-- Anything that arrives after the model (slow replication) is picked up too.
	table.insert(
		rig.connections,
		model.DescendantAdded:Connect(function(descendant)
			addJoint(rig, descendant)
		end)
	)
	table.insert(
		rig.connections,
		model:GetAttributeChangedSignal("Action"):Connect(function()
			onActionChanged(rig)
		end)
	)
	-- An action that is already set happened before we saw the creature: skip it.
	local _, serial = CreaturePose.parseAction(model:GetAttribute("Action"))
	rig.lastSerial = serial or 0
	rigs[model] = rig
	local projector = StarLook.projectorFor(species.rarity)
	if projector then
		addProjectorLight(rig, projector)
	elseif species.rarity == "Mythic" then
		addMythicAura(rig)
	end

	local spawnedAt = model:GetAttribute("SpawnedAt")
	if type(spawnedAt) == "number" and Workspace:GetServerTimeNow() - spawnedAt < ARRIVAL_WINDOW then
		playArrival(rig)
	end
end

local function step(dt: number)
	local now = os.clock()
	local alpha = CreaturePose.smoothingAlpha(dt, POSE_SMOOTHING)
	for model, rig in rigs do
		if model.Parent == nil then
			removeRig(model)
			continue
		end
		local position = rig.root.Position
		if cameraDistance(position) > ANIMATE_DISTANCE or PlayerSettings.hidden(model) then
			rig.lastPosition = position
			continue
		end

		-- Speed from how far the root moved (works for server-moved NPCs).
		local moved = (position - rig.lastPosition) * Vector3.new(1, 0, 1)
		rig.lastPosition = position
		local speed = if dt > 0 then moved.Magnitude / dt else 0
		if speed > TELEPORT_SPEED then
			speed = 0
		end
		rig.speed += (speed - rig.speed) * math.min(1, dt * 8)

		-- GuestNpcs anchors a seated guest. Standing still is "Walk" at 0
		-- speed (the idle pose), so starting and stopping never jumps.
		local state: CreaturePose.State = if rig.root.Anchored then "Sit" else "Walk"
		if state ~= rig.state then
			rig.state = state
			rig.blendUntil = now + BLEND_SECONDS
		end
		local walk = rig.speed / math.max(Config.GUEST_WALK_SPEED, 1)
		CreaturePose.base(rig.target, state, now + rig.timeOffset, walk, rig.body)
		-- Smooth only while sitting down or standing up; otherwise use the exact
		-- pose, so the lift that keeps the feet out of the floor stays in step.
		local blending = now < rig.blendUntil
		CreaturePose.smooth(rig.base, rig.target, if blending then alpha else 1)
		-- How far the root is below its standing height: a seat holds it a
		-- little lower than the Humanoid stands (0.1 stud for the Pellicano),
		-- and after standing up it takes about 0.25 s to rise (PR #13 test).
		if state == "Walk" and not blending and rig.speed > 1 then
			rig.standingY = position.Y
		end
		local standingY = rig.standingY
		local shortfall = if standingY then math.clamp(standingY - position.Y, 0, MAX_SHORTFALL) else 0
		if blending or (state == "Walk" and shortfall > 0.01) then
			-- Part-way there, each joint is between its two poses: the legs
			-- still forward, the body already low. Lift it so the feet stay
			-- out of the floor, also while the root is still low.
			CreaturePose.liftFeet(rig.base, rig.body, shortfall)
		end

		local elapsed = now - rig.actionStart
		if rig.action ~= nil and elapsed >= CreaturePose.actionSeconds(rig.action) then
			rig.action = nil
		end
		CreaturePose.overlay(rig.out, rig.base, rig.action, elapsed)

		for _, joint in CreaturePose.JOINTS do
			local motor = rig.motors[joint]
			local bone = rig.bones[joint]
			if motor or bone then
				local pose = rig.out[joint]
				local frame = CFrame.new(pose.x, pose.y, pose.z)
					* CFrame.Angles(pose.pitch, pose.yaw, pose.roll)
				if motor then
					motor.Transform = frame
				end
				if bone then
					bone.bone.Transform = bone.unturn * frame * bone.turn
				end
			end
		end
	end
end

-- Fetches the game-ready models' textures now, so the first star of the
-- session is drawn textured, not in one plain colour (Creatures.build) while
-- its texture downloads. One line in the Output for a texture that doesn't
-- come: that star then shows in its plain body colour on this client.
-- Yields: own thread.
local function preloadTextures()
	local decals: { Instance } = {}
	for _, textureId in Creatures.textureIds() do
		local decal = Instance.new("Decal")
		decal.Texture = textureId
		table.insert(decals, decal)
	end
	if #decals == 0 then
		return
	end
	local ok, err = pcall(function()
		ContentProvider:PreloadAsync(decals, function(contentId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				warn(
					`[Creatures] texture {contentId} did not load ({status.Name}): its star shows in a plain colour`
				)
			end
		end)
	end)
	if not ok then
		warn(`[Creatures] texture preload failed: {err}`)
	end
	for _, decal in decals do
		decal:Destroy()
	end
end

function CreatureController.init() end

function CreatureController.start()
	task.spawn(SoundBank.preload, Creatures.soundIds())
	task.spawn(preloadTextures)
	CollectionService:GetInstanceAddedSignal(Creatures.TAG):Connect(function(instance)
		task.spawn(addRig, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(Creatures.TAG):Connect(function(instance)
		if instance:IsA("Model") then
			removeRig(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Creatures.TAG) do
		task.spawn(addRig, instance)
	end
	-- After the Animator (so nothing overrides these poses), before physics.
	RunService.PreSimulation:Connect(step)
end

return CreatureController
