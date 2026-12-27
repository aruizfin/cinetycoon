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
--                   A Rare or an Epic (D-094) is no star: it plays its
--                   gag when the server says it reached the door
--                   (Creatures.playArrival), with no lights.
--   Legendary    -> "projector light" the whole visit (D-047, Logic/StarLook):
--                   a warm spotlight from above, a sky-blue rim light, star
--                   sparkles rising round its feet. No gold light: gold is
--                   the Mythic's.
--   Mythic       -> gold, bigger, and it glitters the whole visit (D-045).
--   Epic         -> a few violet glints round it, no light (D-094).
--   Served       -> its served gag (the server calls Creatures.playServed):
--                   the clapperboard beak slams, "CIAK!", chalk dust; or
--                   Stellina's air kiss, "MUAH!", floating hearts. Its sound,
--                   word and burst come at the pose's moment (CreaturePose.hitTime).
--                   A gag's cues (D-090) add more steps on its timeline:
--                   the walrus slurps its slushies up its straws, "GLU GLU!",
--                   the cups crumple, an ice cap freezes on its head and
--                   thaws. Cues show and hide its props on this client only,
--                   change its face (the opossum's X eyes), and drop a prop on
--                   the floor and pick it up (the fox's notepad, D-094). All
--                   of it goes back as it was when the action ends.
--   Carrying     -> its arms hold its snacks up (the model's Carrying
--                   attribute: how many; CreatureSpec.Habits.carry).
-- CreatureFx draws the words and the bursts.
--
-- Settings (docs/05-UI.md section 8): Effects: Low skips the bursts (dust,
-- hearts, snow, popcorn...), not the props (the sparkles that keep rising
-- stop with every other emitter, SettingsController); Other cinemas: Hide
-- skips another cinema's creatures altogether: no pose, sound or show
-- (GuestFadeController hides them).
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
local Rarity = require(Logic:WaitForChild("Rarity"))
local StarLook = require(Logic:WaitForChild("StarLook"))
local CreatureFx = require(script.Parent:WaitForChild("CreatureFx"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))
local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))

local ANIMATE_DISTANCE = 250 -- studs; farther creatures keep their last pose
-- A Rare or an Epic farther than this moves only so often: a full cinema
-- seats several of them, where a star is one alone (D-094).
local NEAR_DISTANCE = 90 -- studs
local FAR_POSE_SECONDS = 1 / 20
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
local EPIC_GLINT = Color3.fromRGB(196, 130, 255)

-- How much of a show a creature makes (D-094). A star's is for the whole
-- cinema. A Rare comes about once a minute and an Epic every few, so theirs
-- are smaller and heard only from near, or a busy lobby never goes quiet.
type Presence = {
	volume: number, -- of its sounds
	heard: number, -- studs: silent past this
	seen: number, -- studs: no word, burst or sound past this
	word: number, -- how big its words are (1 = a star's)
}
local STAR_PRESENCE: Presence = { volume = 0.8, heard = 140, seen = CreatureFx.MAX_DISTANCE, word = 1 }
local PRESENCE: { [string]: Presence } = {
	Rare = { volume = 0.35, heard = 60, seen = 80, word = 0.75 },
	Epic = { volume = 0.55, heard = 90, seen = 110, word = 0.9 },
}

-- A bone of the game-ready mesh (D-066). Poses are written in the model's
-- axes (CreaturePose), but a bone turns about its own, which the mesh's
-- import turned (the Pellicano's: 180 degrees round Y). So its Transform is
-- the pose turned into the bone's frame: unturn * pose * turn.
type BonePose = {
	bone: Bone,
	turn: CFrame, -- the bone's rest frame against the model's axes, rotation only
	unturn: CFrame, -- its inverse
}

-- A prop on the floor, or on its way there or back (CreatureSpec.Drop): its
-- weld, and what it hung from and how before.
type Loose = { weld: Weld, part0: BasePart, c0: CFrame, tween: Tween? }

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
	played: CreaturePose.Action?, -- the last one it started, also when it is over (CreatureController.actionOf)
	actionStart: number,
	lastSerial: number,
	sparkles: ParticleEmitter?, -- a Legendary's star sparkles (its projector light)
	pillar: BasePart?, -- a Legendary's arrival pillar while it glows
	cueGag: CreatureSpec.Gag?, -- the gag whose cues are running (its props may be out)
	cueToken: number, -- counts timelines, so a replaced gag's cues don't fire
	texture: Content?, -- its body's own texture, while a face covers it (CreatureSpec.MeshFace)
	loose: { [string]: Loose }, -- the props it dropped, by name
	star: boolean, -- its tier announces it: Legendary or Mythic
	presence: Presence,
	carrying: number, -- how many snacks it holds
	waited: number, -- seconds since its last pose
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

-- From the creature, as loud and as far as its rarity goes. `fullVolumeStuds`
-- keeps it at full volume that far out (default 10); `stopAfter` cuts it
-- short, faded. SoundBank keeps the sound loaded, so the clap lands with the
-- slam instead of 0.3 s after it.
local function playSound(rig: Rig, soundId: string, fullVolumeStuds: number?, stopAfter: number?)
	SoundBank.play(soundId, rig.root, {
		volume = rig.presence.volume,
		rollOffMode = Enum.RollOffMode.InverseTapered,
		minDistance = fullVolumeStuds,
		maxDistance = rig.presence.heard,
		stopAfter = stopAfter,
	})
end

-- The floor under the creature, in its root's space (standing).
local function floorOffset(rig: Rig): number
	return -CreatureSpec.rootCentreY(rig.species)
end

-- The height of the floor under it, in the world.
local function floorHeight(rig: Rig): number
	return rig.root.Position.Y + floorOffset(rig)
end

-- True where its words, bursts and sounds play: near enough, and drawn here.
local function inView(rig: Rig): boolean
	return cameraDistance(rig.root.Position) <= rig.presence.seen and not PlayerSettings.hidden(rig.model)
end

-- A gold beam from the sky onto a Mythic, like a premiere spotlight.
local function spotlight(rig: Rig)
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
	beam.CFrame = CFrame.new(rig.root.Position.X, floorHeight(rig) + height / 2, rig.root.Position.Z)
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

-- Shows the creature's props as they are `time` seconds into a gag (D-090),
-- on this client: a game-ready model's props, or the stand-in's parts of the
-- same names with what is welded to them. A name that is one of the model's
-- faces (D-094) is a texture instead: shown, its body wears it. A negative
-- time: as at rest.
local function setProps(rig: Rig, gag: CreatureSpec.Gag, time: number)
	local hidden = CreatureSpec.hiddenAt(rig.species, gag, time)
	local body = rig.model:FindFirstChild(CreatureSpec.MESH_BODY)
	local face: string? = nil
	for _, name in CreatureSpec.cueParts(rig.species, gag) do
		local part = rig.model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Transparency = if hidden[name] then 1 else 0
		end
		local texture = if body then body:GetAttribute(CreatureSpec.faceAttribute(name)) else nil
		if type(texture) == "string" and not hidden[name] then
			face = texture
		end
	end
	if body == nil or not body:IsA("MeshPart") then
		return -- the stand-in
	end
	local own = rig.texture
	if face then
		if own == nil then
			rig.texture = body.TextureContent
		end
		body.TextureContent = Content.fromUri(face)
	elseif own then
		body.TextureContent = own
		rig.texture = nil
	end
end

-- A turn of a sheet: degrees around X, Y, Z (CFrame.Angles order).
local function turned(degrees: CreatureSpec.Vec3): CFrame
	return CFrame.Angles(math.rad(degrees[1]), math.rad(degrees[2]), math.rad(degrees[3]))
end

-- Hangs a loose prop from `part0`, where it is right now, and moves it from
-- there to `goal` (its place against `part0`).
local function moveLoose(loose: Loose, part0: BasePart, goal: CFrame, info: TweenInfo)
	local part = loose.weld.Part1
	if part == nil then
		return
	end
	if loose.tween then
		loose.tween:Cancel()
	end
	loose.weld.C0 = part0.CFrame:ToObjectSpace(part.CFrame)
	loose.weld.Part0 = part0
	local tween = TweenService:Create(loose.weld, info, { C0 = goal })
	loose.tween = tween
	tween:Play()
end

-- Lets go of a prop (D-094: the fox's notepad): it falls from its paw to its
-- place on the floor. It hangs from the root from then on, which stands
-- still, so the body moves on without it.
local function dropProp(rig: Rig, drop: CreatureSpec.Drop)
	local part = rig.model:FindFirstChild(drop.prop)
	local weld = if part then part:FindFirstChild("Attach") else nil
	local part0 = if weld and weld:IsA("Weld") then weld.Part0 else nil
	if weld == nil or not weld:IsA("Weld") or part0 == nil or rig.loose[drop.prop] then
		return
	end
	local loose: Loose = { weld = weld, part0 = part0, c0 = weld.C0, tween = nil }
	rig.loose[drop.prop] = loose
	-- How the prop is turned in the rest pose: like the part it rides on,
	-- then its weld.
	local turn = weld.C0.Rotation
	local spec = CreatureSpec.findPart(rig.species, part0.Name)
	if spec and spec.rotation then
		turn = turned(spec.rotation) * turn
	end
	local at = drop.position
	local goal = CFrame.new(at[1], at[2] + floorOffset(rig), at[3]) * turned(drop.rotation) * turn
	local fall = TweenInfo.new(drop.seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	moveLoose(loose, rig.root, goal, fall)
end

-- Takes a dropped prop back to where it was held.
local function pickProp(rig: Rig, pick: CreatureSpec.Pick)
	local loose = rig.loose[pick.prop]
	if loose then
		local lift = TweenInfo.new(pick.seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		moveLoose(loose, loose.part0, loose.c0, lift)
	end
end

-- Ends the timeline of the creature's gag, if one is running: its props and
-- its face go back as they are at rest, what it dropped is in its paws
-- again, and its cues still to come don't fire.
local function endCues(rig: Rig)
	local gag = rig.cueGag
	if gag then
		rig.cueGag = nil
		setProps(rig, gag, -1)
	end
	for _, loose in rig.loose do
		if loose.tween then
			loose.tween:Cancel()
		end
		loose.weld.Part0 = loose.part0
		loose.weld.C0 = loose.c0
	end
	table.clear(rig.loose)
	rig.cueToken += 1
end

-- A step of a gag's timeline (CreatureSpec.Cue): its props, then its burst
-- and its sound if the creature is near enough to see.
local function playCue(rig: Rig, gag: CreatureSpec.Gag, cue: CreatureSpec.Cue)
	setProps(rig, gag, cue.at)
	if cue.pick then
		pickProp(rig, cue.pick)
	end
	if cue.drop then
		dropProp(rig, cue.drop)
	end
	if not inView(rig) then
		return
	end
	local sound = cue.sound
	if sound then
		playSound(rig, sound, nil, cue.play) -- SoundBank skips ""
	end
	CreatureFx.play(rig, cue.effect, cue.point or gag.point, cue.color, gag.point, floorHeight(rig))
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
	scale: number, -- the word's size, before its rarity's (Presence.word)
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
	rig.played = action
	rig.actionStart = os.clock()
	if moment == nil then
		return
	end
	startCues(rig, moment.gag, CreaturePose.actionSeconds(action))
	if not inView(rig) then
		return -- still animate, but skip sound and effects far away (or not drawn here)
	end
	local function fire()
		if rigs[rig.model] ~= rig then
			return
		end
		local gag = moment.gag
		playSound(rig, moment.sound, moment.fullVolumeStuds)
		if gag.text ~= "" then
			local scale = moment.scale * rig.presence.word
			CreatureFx.word(rig, gag.point, gag.text, moment.color, scale, moment.lift)
		end
		CreatureFx.play(rig, gag.effect, gag.point, nil, gag.point, floorHeight(rig))
	end
	local delay = CreaturePose.hitTime(action)
	if delay > 0 then
		task.delay(delay, fire)
	else
		fire()
	end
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

-- Its arrival gag. Its word in its gag's colour, else the star's own: the
-- projector's warm white, a Mythic's gold. A star's is above its nametag.
local function arrivalMoment(rig: Rig): Moment
	local gag = CreatureSpec.gagsOf(rig.species).arrival
	local projector = StarLook.projectorFor(rig.species.rarity)
	local mythic = rig.species.rarity == "Mythic"
	return {
		gag = gag,
		sound = rig.species.sounds.arrival,
		color = if gag.color
			then Color3.fromHex(gag.color)
			elseif projector then Color3.fromHex(projector.text)
			elseif mythic then GOLD
			else Color3.new(1, 1, 1),
		scale = if mythic then 1.6 elseif rig.star then 1.3 else 1,
		lift = if rig.star then 2.5 else 1,
		fullVolumeStuds = if rig.star then HONK_FULL_VOLUME_STUDS else nil,
	}
end

-- Its served gag.
local function servedMoment(rig: Rig): Moment
	local gag = CreatureSpec.gagsOf(rig.species).served
	return {
		gag = gag,
		sound = rig.species.sounds.snap,
		color = if gag.color then Color3.fromHex(gag.color) else CHALK,
		scale = 1,
		lift = 1,
		fullVolumeStuds = nil,
	}
end

-- A star arrives: its arrival gag, in its own light.
local function playArrival(rig: Rig)
	if not inView(rig) then
		return
	end
	local moment = arrivalMoment(rig)
	startAction(rig, moment.gag.action :: CreaturePose.Action, moment)
	local projector = StarLook.projectorFor(rig.species.rarity)
	if projector then
		projectorArrival(rig, projector)
	elseif rig.species.rarity == "Mythic" then
		spotlight(rig)
		local chest = CreatureFx.findPoint(rig, "ChestFx")
		if chest then
			CreatureFx.burst(chest, GOLD, 70, NumberRange.new(8, 14), 180)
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
	local chest = CreatureFx.findPoint(rig, "ChestFx")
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

-- An Epic's sparkle (D-094): a few soft violet glints round it, and no
-- light, which is a star's. They live in the model, so they go when it leaves.
local function addEpicGlints(rig: Rig)
	local chest = CreatureFx.findPoint(rig, "ChestFx")
	if chest == nil or chest:FindFirstChild("EpicGlints") then
		return
	end
	local glints = Instance.new("ParticleEmitter")
	glints.Name = "EpicGlints"
	glints.Color = ColorSequence.new(EPIC_GLINT, Color3.fromRGB(240, 225, 255))
	glints.LightEmission = 1
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	glints.Lifetime = NumberRange.new(0.9, 1.5)
	glints.Rate = 4
	glints.Speed = NumberRange.new(1.2, 2.4)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Rotation = NumberRange.new(0, 360)
	glints.RotSpeed = NumberRange.new(-60, 60)
	glints.Parent = chest
end

-- The server played an action (Creatures.playAction): its served gag, or a
-- Rare's or an Epic's arrival gag at the door, with the word, sound and
-- burst; anything else is just the pose.
local function onActionChanged(rig: Rig)
	local action: CreaturePose.Action?, serial: number? =
		CreaturePose.parseAction(rig.model:GetAttribute("Action"))
	if action == nil or serial == nil or serial == rig.lastSerial then
		return
	end
	rig.lastSerial = serial
	local gags = CreatureSpec.gagsOf(rig.species)
	if gags.served.action == action then
		startAction(rig, action, servedMoment(rig))
	elseif gags.arrival.action == action then
		startAction(rig, action, arrivalMoment(rig))
	else
		startAction(rig, action)
	end
end

-- How many snacks it holds changed (GuestNpcs hands them over after its
-- served gag): its arms come up for them, or go down again.
local function readCarrying(rig: Rig)
	local carrying = rig.model:GetAttribute("Carrying")
	local count = if type(carrying) == "number" then carrying else 0
	if count ~= rig.carrying then
		rig.carrying = count
		rig.blendUntil = os.clock() + BLEND_SECONDS
	end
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
	local tier = Rarity.find(Config.RarityTiers, species.rarity)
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
		-- One already in its seat is posed there at once, not on its way down.
		state = if root.Anchored then "Sit" else "Walk",
		blendUntil = 0,
		standingY = nil,
		timeOffset = random:NextNumber(0, 100),
		action = nil,
		played = nil,
		actionStart = 0,
		lastSerial = 0,
		sparkles = nil,
		cueGag = nil,
		cueToken = 0,
		texture = nil,
		loose = {},
		star = tier ~= nil and tier.announce,
		presence = PRESENCE[species.rarity] or STAR_PRESENCE,
		carrying = 0,
		waited = 0,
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
	table.insert(
		rig.connections,
		model:GetAttributeChangedSignal("Carrying"):Connect(function()
			readCarrying(rig)
		end)
	)
	readCarrying(rig)
	-- An action that is already set happened before we saw the creature: skip it.
	local _, serial = CreaturePose.parseAction(model:GetAttribute("Action"))
	rig.lastSerial = serial or 0
	rigs[model] = rig
	local projector = StarLook.projectorFor(species.rarity)
	if projector then
		addProjectorLight(rig, projector)
	elseif species.rarity == "Mythic" then
		addMythicAura(rig)
	elseif species.rarity == "Epic" then
		addEpicGlints(rig)
	end

	-- A star's arrival starts as it appears on the street; a Rare's or an
	-- Epic's when the server says so, at the door (onActionChanged).
	local spawnedAt = model:GetAttribute("SpawnedAt")
	if
		rig.star
		and type(spawnedAt) == "number"
		and Workspace:GetServerTimeNow() - spawnedAt < ARRIVAL_WINDOW
	then
		playArrival(rig)
	end
end

local function step(dt: number)
	local now = os.clock()
	for model, rig in rigs do
		if model.Parent == nil then
			removeRig(model)
			continue
		end
		local position = rig.root.Position
		local distance = cameraDistance(position)
		rig.waited += dt
		if distance > ANIMATE_DISTANCE or PlayerSettings.hidden(model) then
			rig.lastPosition = position
			rig.waited = 0
			continue
		end
		if not rig.star and distance > NEAR_DISTANCE and rig.waited < FAR_POSE_SECONDS then
			continue
		end
		local since = rig.waited
		rig.waited = 0

		-- Speed from how far the root moved (works for server-moved NPCs).
		local moved = (position - rig.lastPosition) * Vector3.new(1, 0, 1)
		rig.lastPosition = position
		local speed = if since > 0 then moved.Magnitude / since else 0
		if speed > TELEPORT_SPEED then
			speed = 0
		end
		rig.speed += (speed - rig.speed) * math.min(1, since * 8)

		-- GuestNpcs anchors a seated guest. Standing still is "Walk" at 0
		-- speed (the idle pose), so starting and stopping never jumps.
		local state: CreaturePose.State = if rig.root.Anchored then "Sit" else "Walk"
		if state ~= rig.state then
			rig.state = state
			rig.blendUntil = now + BLEND_SECONDS
		end
		local walk = rig.speed / math.max(Config.GUEST_WALK_SPEED, 1)
		CreaturePose.base(rig.target, state, now + rig.timeOffset, walk, rig.body, rig.carrying)
		-- Smooth only while sitting down or standing up, or taking its snacks;
		-- otherwise use the exact pose, so the lift that keeps the feet out of
		-- the floor stays in step.
		local blending = now < rig.blendUntil
		local alpha = if blending then CreaturePose.smoothingAlpha(since, POSE_SMOOTHING) else 1
		CreaturePose.smooth(rig.base, rig.target, alpha)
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

-- The creature's last move as this screen shows it: its name, the server's
-- count of it (0: this screen started it itself, on its arrival) and how many
-- seconds ago it began. A photo is judged by it (PhotoController, D-103): what
-- counts is what the player saw. Nil for a creature that isn't drawn here, or
-- made no move yet.
function CreatureController.actionOf(model: Model): (string?, number, number)
	local rig = rigs[model]
	local played = if rig then rig.played else nil
	if rig == nil or played == nil then
		return nil, 0, 0
	end
	return played, rig.lastSerial, os.clock() - rig.actionStart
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
