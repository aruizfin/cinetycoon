--!strict
-- StarArrivalController: the red carpet for a star guest (D-045).
-- When the server rolls a Legendary or a Mythic for any cinema, every client
-- rolls a carpet out of that cinema's door to the kerb, pops camera flashes
-- beside it and sweeps searchlights into the sky above it, tall enough to
-- see from the other plots, while the star walks in from the street. A
-- Mythic gets a gold carpet, four gold searchlights and a confetti burst.
--
-- A star that stops for a photo (D-103, `stage`) stands on a red carpet of
-- its own on the street first, with its own crowd and flashes
-- (RedCarpetController): there it gets only the searchlights and the
-- confetti, for as long as it stays. The door's carpet comes as it walks in,
-- without searchlights: it had them on the street.
--
-- Settings (docs/05-UI.md section 8): Effects: Low skips the confetti;
-- Other cinemas: Hide skips the carpet, flashes and confetti at someone
-- else's cinema (its star is not drawn there), but keeps the searchlights:
-- they are how you see a star came to another cinema.
--
-- Sounds (D-063, shared/Audio): the crowd cheers as the carpet rolls out,
-- and each flash clicks a camera shutter (the click stays when Reduced
-- Motion skips the flash's light). Both come from the carpet.
--
-- COSMETIC ONLY. The server decides who is a star and when; this reads the
-- StarArrival remote's { cframe, rarity, ownerUserId, stage } and draws effects
-- that only this client sees. Camera flashes stay under three a second and are
-- skipped when the player turned on Reduced Motion.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local IslandLayout =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("IslandLayout"))
local RedCarpet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RedCarpet"))
local CameraFlash = require(script.Parent.Parent:WaitForChild("CameraFlash"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))
local SoundBank = require(script.Parent.Parent:WaitForChild("SoundBank"))

local StarArrivalController = {}

type Style = {
	seconds: number, -- how long the door's carpet stays out (the star's walk in)
	carpet: Color3,
	trim: Color3,
	trimMaterial: Enum.Material, -- Neon glows
	beamColors: { Color3 }, -- the searchlights take these in turn
	beams: number, -- searchlights
	flashGap: NumberRange, -- seconds between camera flashes (at least 0.34: under 3 a second)
	confetti: boolean,
}

-- Gold light and gold sparkles belong to the Mythic alone. A Legendary's
-- carpet has gold edges that don't glow and "projector light"
-- searchlights, warm white and sky blue, like its aura in the glow-up art.
local STYLES: { [string]: Style } = {
	Legendary = {
		seconds = 14,
		carpet = Color3.fromRGB(178, 18, 38),
		trim = Color3.fromRGB(255, 200, 40),
		trimMaterial = Enum.Material.Metal,
		beamColors = { Color3.fromRGB(255, 244, 214), Color3.fromRGB(150, 210, 255) },
		beams = 2,
		flashGap = NumberRange.new(0.35, 0.7),
		confetti = false,
	},
	Mythic = {
		seconds = 20,
		carpet = Color3.fromRGB(240, 180, 40),
		trim = Color3.fromRGB(255, 250, 225),
		trimMaterial = Enum.Material.Neon,
		beamColors = { Color3.fromRGB(255, 205, 70) },
		beams = 4,
		flashGap = NumberRange.new(0.34, 0.5),
		confetti = true,
	},
}

local CARPET_LENGTH = 1 + IslandLayout.defaults().sidewalk -- studs: from the door (a stud in from the plot's edge) over the sidewalk to the kerb
local MAX_LIFT = 2 -- studs the carpet may rise to lie on the sidewalk: a kerb, never a wall or a car roof
local CARPET_WIDTH = 6 -- doorways are 6 wide
local CARPET_THICKNESS = 0.12
local TRIM_WIDTH = 0.35
local ROLL_SECONDS = 0.8 -- rolling out; rolling up takes 0.6
local FADE_SECONDS = 1.2 -- the searchlights fade over the last this many seconds
local BEAM_HEIGHT = 380 -- studs: well above the city, seen from the other lots
local BEAM_SWEEP = math.rad(24) -- how far each searchlight swings to each side
local BEAM_SPEED = 0.8 -- radians a second of the swing
local NEAR_STUDS = 300 -- the carpet, flashes and confetti only this close; searchlights from anywhere
local MAX_VISITS = 4 -- carpets at once; the oldest goes first
-- A star's stop for its photo, at the very most: `leaves` ends it.
local STAGE_SECONDS = Config.Photos.comeSeconds + Config.Photos.waitSeconds + Config.Photos.shootSeconds

-- How the carpet's sounds carry: full within the first distance, gone at
-- the second (studs). The cheer reaches into your cinema; a shutter's click
-- only the people near the carpet.
local CHEER_SOUND: SoundBank.Options = {
	rollOffMode = Enum.RollOffMode.Linear,
	minDistance = 40,
	maxDistance = 180,
}
local SHUTTER_SOUND: SoundBank.Options = {
	rollOffMode = Enum.RollOffMode.Linear,
	minDistance = 20,
	maxDistance = 90,
}

local CONFETTI = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 200, 40)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})

type Searchlight = {
	beam: Beam,
	top: Attachment,
	phase: number,
	side: number, -- which way it leans: -1 left, 1 right
}

-- A strip of the carpet: the carpet itself or one of its two gold edges.
type Strip = {
	part: Part,
	x: number, -- studs to the side of the carpet's middle
	lift: number, -- studs above the floor, so the edges sit on top
}

type Visit = {
	folder: Folder,
	origin: CFrame, -- the door, looking out to the street; on a stage, the star's mark
	owner: number?,
	stage: boolean, -- it stands on a carpet of its own: only searchlights and confetti here
	style: Style,
	started: number,
	seconds: number, -- how long all of it stays
	nextFlash: number,
	near: boolean,
	strips: { Strip },
	lights: { Searchlight },
	ending: boolean,
}

local visits: { Visit } = {}
local random = Random.new()
local effectsFolder: Folder? = nil

local function folder(): Folder
	local existing = effectsFolder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "StarArrivals"
	made.Parent = Workspace
	effectsFolder = made
	return made
end

-- An anchored part that nothing can touch, click or collide with.
local function effectPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- How far to lift the carpet so it lies on top of what is in front of the
-- door: the island's sidewalk stands 0.25 studs above a cinema's floor, and
-- a carpet at floor height would vanish under it. Only the map counts: the
-- plots (what players built, and the guests), characters and these effects
-- are left out, and so is anything a ray passes through.
local function groundLift(origin: CFrame): number
	local exclude: { Instance } = { folder() }
	for _, plot in CollectionService:GetTagged("Plot") do
		table.insert(exclude, plot)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(exclude, character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local lift = 0
	for _, along in { CARPET_LENGTH / 2, CARPET_LENGTH - 1 } do
		local spot = (origin * CFrame.new(0, 0, -along)).Position
		local hit = Workspace:Raycast(spot + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), params)
		if hit then
			local up = hit.Position.Y - origin.Position.Y
			if up > lift and up <= MAX_LIFT then
				lift = up
			end
		end
	end
	return lift
end

-- Where a strip lies when `length` of it is rolled out: from the door
-- (origin) toward the street, `x` studs to the side, on the floor.
local function stripCFrame(origin: CFrame, x: number, length: number, lift: number): CFrame
	return origin * CFrame.new(x, CARPET_THICKNESS / 2 + lift, -length / 2)
end

-- The carpet and its two gold edges roll out from the door.
local function rollOut(visit: Visit)
	local style = visit.style
	local strips = visit.strips
	local carpet = effectPart(
		"Carpet",
		Vector3.new(CARPET_WIDTH, CARPET_THICKNESS, 0.1),
		style.carpet,
		Enum.Material.Fabric
	)
	table.insert(strips, { part = carpet, x = 0, lift = 0.02 })
	for _, side in { -1, 1 } do
		local trim =
			effectPart("Trim", Vector3.new(TRIM_WIDTH, CARPET_THICKNESS, 0.1), style.trim, style.trimMaterial)
		table.insert(strips, { part = trim, x = side * (CARPET_WIDTH / 2 - TRIM_WIDTH / 2), lift = 0.04 })
	end
	local info = TweenInfo.new(ROLL_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, strip in strips do
		local part = strip.part
		part.CFrame = stripCFrame(visit.origin, strip.x, 0.1, strip.lift)
		part.Parent = visit.folder
		local size = Vector3.new(part.Size.X, CARPET_THICKNESS, CARPET_LENGTH)
		TweenService:Create(part, info, {
			Size = size,
			CFrame = stripCFrame(visit.origin, strip.x, CARPET_LENGTH, strip.lift),
		}):Play()
	end
	SoundBank.playCue(Audio.star.cheer, carpet, CHEER_SOUND)
end

-- The carpet rolls back up to the door.
local function rollUp(visit: Visit)
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, strip in visit.strips do
		local part = strip.part
		TweenService:Create(part, info, {
			Size = Vector3.new(part.Size.X, CARPET_THICKNESS, 0.1),
			CFrame = stripCFrame(visit.origin, strip.x, 0.1, strip.lift),
		}):Play()
	end
end

-- Searchlights stand at the street end of the carpet and swing over it; a
-- stage has them behind its wall.
local function addSearchlights(visit: Visit)
	local style = visit.style
	local streetEnd = visit.origin
		* CFrame.new(0, 0, if visit.stage then RedCarpet.BEHIND + 4 else -CARPET_LENGTH)
	for index = 1, style.beams do
		local color = style.beamColors[(index - 1) % #style.beamColors + 1]
		local side = if index % 2 == 0 then 1 else -1
		local spread = math.ceil(index / 2) -- 1, 1, 2, 2: the second pair stands farther out
		local base = effectPart("SearchlightBase", Vector3.new(1, 1, 1), color, Enum.Material.Neon)
		base.Transparency = 1
		base.CFrame =
			CFrame.new((streetEnd * CFrame.new(side * (CARPET_WIDTH / 2 + 2 * spread), 0, 0)).Position)
		base.Parent = visit.folder
		local bottom = Instance.new("Attachment")
		bottom.Name = "Bottom"
		bottom.Parent = base
		local top = Instance.new("Attachment")
		top.Name = "Top"
		top.Position = Vector3.new(0, BEAM_HEIGHT, 0)
		top.Parent = base
		local beam = Instance.new("Beam")
		beam.Attachment0 = bottom
		beam.Attachment1 = top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = 3
		beam.Width1 = 24
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(color)
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = base
		table.insert(visit.lights, {
			beam = beam,
			top = top,
			phase = (index - 1) * math.pi / 2 + (if side > 0 then math.pi else 0),
			side = side,
		})
	end
end

local function confetti(visit: Visit)
	local spot =
		effectPart("Confetti", Vector3.new(1, 1, 1), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	spot.Transparency = 1
	spot.CFrame = visit.origin * CFrame.new(0, 4, -2)
	spot.Parent = visit.folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = CONFETTI
	emitter.LightEmission = 0.2
	emitter.Size = NumberSequence.new(0.35)
	emitter.Lifetime = NumberRange.new(1.5, 2.5)
	emitter.Speed = NumberRange.new(18, 28)
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Drag = 1.5
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = spot
	emitter:Emit(90)
end

-- One camera flash beside the carpet: a white pop and a burst of light.
local function flash(visit: Visit)
	local side = if random:NextNumber() < 0.5 then -1 else 1
	local x = side * (CARPET_WIDTH / 2 + random:NextNumber(1.5, 3.5))
	local spot = visit.origin
		* CFrame.new(x, random:NextNumber(3.5, 5.5), -random:NextNumber(2, CARPET_LENGTH - 1))
	CameraFlash.pop(visit.folder, spot.Position)
end

local function finish(visit: Visit)
	local index = table.find(visits, visit)
	if index then
		table.remove(visits, index)
	end
	visit.folder:Destroy()
end

-- Does this player's star stand, or did it just stand, on its own carpet?
local function isOnStage(ownerUserId: number?): boolean
	for _, visit in visits do
		if visit.stage and visit.owner ~= nil and visit.owner == ownerUserId then
			return true
		end
	end
	return false
end

local function onStarArrival(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if typeof(data.cframe) ~= "CFrame" or type(data.rarity) ~= "string" then
		return
	end
	local rarity = data.rarity :: string
	local door = data.cframe :: CFrame
	local stage = data.stage == true
	local origin = if stage then door else door + Vector3.new(0, groundLift(door), 0)
	local style = STYLES[rarity] or STYLES.Legendary
	if #visits >= MAX_VISITS then
		finish(visits[1])
	end
	local camera = Workspace.CurrentCamera
	local owner = data.ownerUserId
	local othersHidden = PlayerSettings.hideOtherCinemas()
		and type(owner) == "number"
		and owner ~= Players.LocalPlayer.UserId
	local near = camera ~= nil
		and not othersHidden
		and (camera.CFrame.Position - origin.Position).Magnitude <= NEAR_STUDS
	local visitFolder = Instance.new("Folder")
	visitFolder.Name = `Star{rarity}`
	visitFolder.Parent = folder()
	local now = os.clock()
	local visit: Visit = {
		folder = visitFolder,
		origin = origin,
		owner = if type(owner) == "number" then owner else nil,
		stage = stage,
		style = style,
		started = now,
		seconds = if stage then STAGE_SECONDS else style.seconds,
		nextFlash = now + ROLL_SECONDS,
		near = near,
		strips = {},
		lights = {},
		ending = false,
	}
	table.insert(visits, visit)
	if near then
		if not stage then
			rollOut(visit)
		end
		if style.confetti and not GuiService.ReducedMotionEnabled and not PlayerSettings.lowEffects() then
			confetti(visit)
		end
	end
	-- A star that posed on its own carpet has its searchlights there. The
	-- door's stand where its photographer's camera is, so it gets none here.
	if stage or not isOnStage(visit.owner) then
		addSearchlights(visit)
	end
end

local function step()
	local now = os.clock()
	for index = #visits, 1, -1 do
		local visit = visits[index]
		local age = now - visit.started
		local left = visit.seconds - age
		if left <= -0.7 then
			finish(visit)
			continue
		end
		if left <= 0 and not visit.ending then
			visit.ending = true
			if visit.near and not visit.stage then
				rollUp(visit)
			end
		end

		-- The searchlights fade in, swing, and fade out at the end.
		local fade = math.clamp(math.min(age / 0.5, left / FADE_SECONDS), 0, 1)
		local foot = 1 - 0.55 * fade -- at the foot of the beam: 0.45 at full strength, 1 = gone
		local transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, foot),
			NumberSequenceKeypoint.new(1, 1),
		})
		local right = visit.origin.RightVector
		local out = visit.origin.LookVector
		for _, light in visit.lights do
			local angle = light.side * 0.35 * BEAM_SWEEP
				+ BEAM_SWEEP * math.sin(age * BEAM_SPEED + light.phase)
			light.top.Position = (right * math.sin(angle) + out * 0.12 + Vector3.yAxis * math.cos(angle))
				* BEAM_HEIGHT
			light.beam.Transparency = transparency
		end

		if visit.near and not visit.stage and not visit.ending and now >= visit.nextFlash then
			if not GuiService.ReducedMotionEnabled then
				flash(visit)
			end
			local carpet = visit.strips[1]
			if carpet then
				SoundBank.playCue(Audio.star.shutter, carpet.part, SHUTTER_SOUND)
			end
			visit.nextFlash = now + random:NextNumber(visit.style.flashGap.Min, visit.style.flashGap.Max)
		end
	end
end

-- The star of this player's cinema has left its carpet on the street
-- (RedCarpetController): the searchlights over it fade.
function StarArrivalController.leaves(ownerUserId: number)
	local now = os.clock()
	for _, visit in visits do
		if visit.stage and visit.owner == ownerUserId then
			visit.seconds = math.min(visit.seconds, now - visit.started + FADE_SECONDS)
		end
	end
end

function StarArrivalController.init() end

function StarArrivalController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StarArrival")
	assert(remote:IsA("RemoteEvent"), "StarArrival must be a RemoteEvent")
	remote.OnClientEvent:Connect(onStarArrival)
	RunService.Heartbeat:Connect(step)
end

return StarArrivalController
