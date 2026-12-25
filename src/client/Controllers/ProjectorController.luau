--!strict
-- ProjectorController: the light of the projectors (Decision D-033;
-- docs/12-PROJECTOR-AND-FILMS.md section 3). A projector is a build item;
-- BuildItems tags its model "CinemaProjector". Each one aims at the nearest
-- screen of its own cinema in front of its lens (FilmReel.aim). While that
-- screen's film is on, the lens glows, the reels turn and two crossed beams
-- carry the light to the picture (one as wide as the picture, one as tall),
-- flickering with the film.
--
-- LOOKS ONLY and local to this client: the server only places the model.
-- The film clock is the screen's ShowEpoch (Logic/Showtimes), as for the
-- signs (ShowController). Budget (docs/12 section 4): no lights and no
-- particles, two Beams per projector, light only within FILM_DRAW_DISTANCE
-- of the camera, reels turning only within PROJECTOR_SPIN_DISTANCE, updates
-- FILM_FPS times a second; MicroProfiler label "Projector". In a room gone
-- dark for its film (CinemaLightController, D-085) the beams are fainter
-- (CinemaLight.BEAM).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local CinemaLight = require(Logic:WaitForChild("CinemaLight"))
local FilmReel = require(Logic:WaitForChild("FilmReel"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Controllers = script.Parent
local CinemaLightController = require(Controllers:WaitForChild("CinemaLightController"))

local PROJECTOR_TAG = "CinemaProjector"
local SCREEN_TAG = "CinemaScreen"
local PICTURE_NAME = "Screen" -- a screen's picture part (docs/06-BUILD-ITEMS.md)
local LENS_NAME = "Lens"
local UPDATE_SECONDS = 0.2
local AIM_COS = math.cos(math.rad(60)) -- it lights a screen at most 60 degrees off where it faces
local REEL_TURNS_PER_SECOND = 0.6
local BEAM_START_WIDTH = 0.9 -- studs at the lens
local PROFILE_LABEL = "Projector" -- MicroProfiler (docs/15-PERFORMANCE.md)

-- Which axis of its attachments a Beam's width runs along when it does not
-- face the camera. The other two: X along the beam, and the beam's face.
local BEAM_WIDTH_AXIS: "Y" | "Z" = "Y"

local LIGHT = Color3.fromRGB(255, 244, 214)
local BEAM_SEE_THROUGH = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55), -- at the lens
	NumberSequenceKeypoint.new(1, 0.9), -- on the picture
})

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

type Reel = { reel: BasePart, spoke: BasePart, phase: number }

type Rig = {
	model: Model,
	lens: BasePart,
	reels: { Reel },
	starts: { Attachment }, -- [1] the wide beam's, [2] the tall beam's
	ends: { Attachment },
	beams: { Beam },
	lensMaterial: Enum.Material, -- the lens as the server made it
	lensColor: Color3,
	lensTransparency: number,
	lit: boolean,
	spinning: boolean,
	epoch: number?, -- the lit screen's show clock
	frame: number?, -- the film frame shown last
}

local ProjectorController = {}

local rigs: { [Model]: Rig } = {}
local litCount = 0

-- A frame for a beam's attachment at `at` whose width axis runs exactly
-- along `width` (the picture's right or up), with X as near to `along` (the
-- beam) as it can be while square to it. Both ends of a beam then lie in one
-- plane, and its far edge sits flat on the picture even when the projector
-- stands off to one side of the screen's middle line (Studio test on the
-- island: squaring the width to the beam instead left the far edge 5 studs
-- off the picture at each end, 15 degrees off the middle line).
local function beamFrame(at: Vector3, along: Vector3, width: Vector3): CFrame
	local square = along - width * along:Dot(width)
	if square.Magnitude < 1e-4 then
		return CFrame.new(at) -- the beam runs along the picture itself: nothing to light
	end
	local x = square.Unit
	local face = x:Cross(width).Unit
	if BEAM_WIDTH_AXIS == "Y" then
		return CFrame.fromMatrix(at, x, width, face)
	end
	return CFrame.fromMatrix(at, x, -face, width)
end

-- Half of how deep `part` is along `direction` (a unit vector).
local function halfDepth(part: BasePart, direction: Vector3): number
	local here = part.CFrame:VectorToObjectSpace(direction)
	local size = part.Size
	return (math.abs(here.X) * size.X + math.abs(here.Y) * size.Y + math.abs(here.Z) * size.Z) / 2
end

local function setLit(rig: Rig, lit: boolean)
	if rig.lit == lit then
		return
	end
	rig.lit = lit
	litCount += if lit then 1 else -1
	for _, beam in rig.beams do
		beam.Enabled = lit
	end
	local lens = rig.lens
	if lit then
		lens.Material = Enum.Material.Neon
		lens.Color = LIGHT
		lens.Transparency = 0
	else
		lens.Material = rig.lensMaterial
		lens.Color = rig.lensColor
		lens.Transparency = rig.lensTransparency
		rig.epoch = nil
		rig.frame = nil
	end
end

-- Points the beams from the lens's front to the middle of `picture`, as
-- wide and as tall as the picture there.
local function aimBeams(rig: Rig, picture: BasePart)
	local lens = rig.lens
	local look = rig.model:GetPivot().LookVector
	local from = lens.Position + look * halfDepth(lens, look)
	local frame = picture.CFrame
	local to = frame * Vector3.new(0, 0, -picture.Size.Z / 2 - 0.05) -- just off the picture's face
	local offset = to - from
	if offset.Magnitude < 1 then
		return
	end
	local along = offset.Unit
	local base = lens.CFrame
	for index, across in { frame.RightVector, frame.UpVector } do
		rig.starts[index].CFrame = base:ToObjectSpace(beamFrame(from, along, across))
		rig.ends[index].CFrame = base:ToObjectSpace(beamFrame(to, along, across))
	end
	rig.beams[1].Width1 = picture.Size.X
	rig.beams[2].Width1 = picture.Size.Y
end

-- The floor a placed item stands on (Build sets "Level"; none = the ground).
local function levelOf(item: Instance): number
	local level = item:GetAttribute("Level")
	return if type(level) == "number" then level else 0
end

-- The screen this projector lights, if any: the nearest one of its cinema
-- in front of its lens with its picture towards it, on its floor or one
-- below (FilmReel.aim).
local function aimedPicture(rig: Rig, screens: { Instance }): (BasePart?, number?)
	local spots: { FilmReel.Spot } = {}
	local pictures: { BasePart } = {}
	local epochs: { number } = {}
	for _, screen in screens do
		if screen.Parent ~= rig.model.Parent then
			continue -- another cinema's screen
		end
		local picture = screen:FindFirstChild(PICTURE_NAME)
		local epoch = screen:GetAttribute("ShowEpoch")
		if picture and picture:IsA("BasePart") and type(epoch) == "number" then
			local frame = picture.CFrame
			local look = frame.LookVector
			table.insert(spots, {
				id = #spots + 1,
				x = frame.X,
				z = frame.Z,
				dx = look.X,
				dz = look.Z,
				level = levelOf(screen),
			})
			table.insert(pictures, picture)
			table.insert(epochs, epoch)
		end
	end
	if #spots == 0 then
		return nil, nil
	end
	local pivot = rig.model:GetPivot()
	local look = pivot.LookVector
	local id = FilmReel.aim(
		{ id = 0, x = pivot.X, z = pivot.Z, dx = look.X, dz = look.Z, level = levelOf(rig.model) },
		spots,
		Config.PROJECTOR_THROW,
		AIM_COS
	)
	if id == nil then
		return nil, nil
	end
	return pictures[id], epochs[id]
end

local function makeRig(model: Model, lens: BasePart): Rig
	local reels: { Reel } = {}
	for index = 1, 2 do
		local reel = model:FindFirstChild(`Reel{index}`)
		local spoke = model:FindFirstChild(`Reel{index}Spoke`)
		if reel and reel:IsA("BasePart") and spoke and spoke:IsA("BasePart") then
			table.insert(reels, { reel = reel, spoke = spoke, phase = index * 1.3 })
		end
	end
	local starts: { Attachment } = {}
	local ends: { Attachment } = {}
	local beams: { Beam } = {}
	for index, name in { "Wide", "Tall" } do
		local start = Instance.new("Attachment")
		start.Name = `Beam{name}Start`
		start.Parent = lens
		local finish = Instance.new("Attachment")
		finish.Name = `Beam{name}End`
		finish.Parent = lens
		local beam = Instance.new("Beam")
		beam.Name = `Beam{name}`
		beam.Attachment0 = start
		beam.Attachment1 = finish
		beam.Width0 = BEAM_START_WIDTH
		beam.Width1 = if index == 1 then 40 else 12
		beam.Color = ColorSequence.new(LIGHT)
		beam.Transparency = BEAM_SEE_THROUGH
		beam.LightEmission = 1 -- adds light to what is behind it
		beam.LightInfluence = 0
		beam.FaceCamera = false
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = lens
		table.insert(starts, start)
		table.insert(ends, finish)
		table.insert(beams, beam)
	end
	return {
		model = model,
		lens = lens,
		reels = reels,
		starts = starts,
		ends = ends,
		beams = beams,
		lensMaterial = lens.Material,
		lensColor = lens.Color,
		lensTransparency = lens.Transparency,
		lit = false,
		spinning = false,
	}
end

local function forget(model: Model)
	local rig = rigs[model]
	if rig == nil then
		return
	end
	setLit(rig, false)
	rigs[model] = nil
	for _, beam in rig.beams do
		beam:Destroy()
	end
	for _, attachment in rig.starts do
		attachment:Destroy()
	end
	for _, attachment in rig.ends do
		attachment:Destroy()
	end
end

local function watchProjector(instance: Instance)
	if not instance:IsA("Model") or rigs[instance] then
		return
	end
	local model = instance
	local lens = model:FindFirstChild(LENS_NAME)
	if lens == nil then
		-- Not streamed in yet: light it when it comes.
		local connection: RBXScriptConnection? = nil
		connection = model.ChildAdded:Connect(function(child)
			if child.Name == LENS_NAME and connection then
				connection:Disconnect()
				watchProjector(model)
			end
		end)
		return
	end
	if not lens:IsA("BasePart") then
		return
	end
	rigs[model] = makeRig(model, lens)
end

local function forgetProjector(instance: Instance)
	if instance:IsA("Model") then
		forget(instance)
	end
end

-- Lights the projectors whose screen's film is on (near the camera only),
-- and aims their beams.
local function update()
	local t = Workspace:GetServerTimeNow()
	local camera = Workspace.CurrentCamera
	local from = if camera then camera.CFrame.Position else nil
	local screens = CollectionService:GetTagged(SCREEN_TAG)
	for model, rig in rigs do
		if model.Parent == nil or rig.lens.Parent == nil then
			forget(model) -- sold or streamed out; the tag's signal may come later
			continue
		end
		local distance = if from then (rig.lens.Position - from).Magnitude else math.huge
		local picture, epoch = nil, nil
		if distance <= Config.FILM_DRAW_DISTANCE then
			picture, epoch = aimedPicture(rig, screens)
		end
		local lit = false
		-- Build mode hides a projector on a floor over the one you build on
		-- (D-037): it stays dark until it shows again.
		if picture and epoch and rig.lens.LocalTransparencyModifier < 1 then
			lit = (Showtimes.signAt(PARAMS, epoch, t))
			if lit then
				aimBeams(rig, picture)
			end
		end
		setLit(rig, lit)
		for _, beam in rig.beams do
			if beam.Enabled ~= lit then
				beam.Enabled = lit -- build mode's hiding turns beams off and on too
			end
		end
		rig.epoch = if lit then epoch else nil
		rig.spinning = lit and distance <= Config.PROJECTOR_SPIN_DISTANCE
	end
end

-- The light flickers with the film (the same noise as the picture's
-- flicker in Ui/FilmPlayer) and the reels turn, FILM_FPS times a second.
local function step()
	if litCount <= 0 then
		return
	end
	debug.profilebegin(PROFILE_LABEL)
	local t = Workspace:GetServerTimeNow()
	local share = CinemaLight.beam(CinemaLightController.lightsDown())
	for _, rig in rigs do
		local epoch = rig.epoch
		if not rig.lit or epoch == nil then
			continue
		end
		local filmOn, left = Showtimes.signAt(PARAMS, epoch, t)
		if not filmOn then
			continue
		end
		local frame = FilmReel.frameAt(Config.FILM_SECONDS - left, Config.FILM_FPS)
		if frame == rig.frame then
			continue
		end
		rig.frame = frame
		local brightness = (0.75 + 0.25 * FilmReel.noise(frame, 3)) * share
		for _, beam in rig.beams do
			beam.Brightness = brightness
		end
		if rig.spinning then
			local seconds = frame / Config.FILM_FPS
			for _, reel in rig.reels do
				local turn = (seconds * REEL_TURNS_PER_SECOND * 2 + reel.phase) * math.pi
				reel.spoke.CFrame = reel.reel.CFrame * CFrame.Angles(turn, 0, 0)
			end
		end
	end
	debug.profileend()
end

function ProjectorController.init() end

function ProjectorController.start()
	CollectionService:GetInstanceAddedSignal(PROJECTOR_TAG):Connect(watchProjector)
	CollectionService:GetInstanceRemovedSignal(PROJECTOR_TAG):Connect(forgetProjector)
	for _, instance in CollectionService:GetTagged(PROJECTOR_TAG) do
		watchProjector(instance)
	end
	RunService.Heartbeat:Connect(step)
	local warned = false
	while true do
		debug.profilebegin(PROFILE_LABEL)
		-- A bug here must not stop the loop for good (looks only).
		local ok, problem = pcall(update :: () -> any)
		debug.profileend()
		if not ok and not warned then
			warned = true
			warn(`[ProjectorController] update failed: {problem}`)
		end
		task.wait(UPDATE_SECONDS)
	end
end

return ProjectorController
