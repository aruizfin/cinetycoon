--!strict
-- AudienceController: the audience reacts to its film (Decision D-064,
-- docs/30-AUDIENCE-REACTIONS.md). At each of a film's big moments
-- (FilmMoments) most of the guests watching it laugh, gasp, boo, go "aww" or
-- cheer, and a few say so over their heads ("HAHA", "OOH!", "BOO!"); during
-- most films one guest nods off ("Z") and wakes with a start at a big
-- moment, and one spills their popcorn. A guest whose seat faces away from
-- the screen (it still sells) looks round for what everyone else saw and
-- says "CAN'T SEE!". Who does what is CrowdReactions': the same guests on
-- every client.
--
-- How guests move: a person (a drawn avatar) through their joints, an
-- offset on top of the sit animation each frame (waist, neck, shoulders,
-- a bounce at the root: Roblox's way to layer procedural motion, written in
-- RunService.PreSimulation after the Animator); a seated figure (D-055) by
-- moving its parts (the upper body at the hips, the head at the neck, each
-- arm at its shoulder; the legs stay put), all of them in one BulkMoveTo,
-- and put back after. Moved parts and joints are this client's only.
--
-- Hooks for the film's sound (the sound thread reads these, all local):
--   * each screen model's attribute "Audience": guests watching it here,
--     refreshed about once a second while its film is on, 0 otherwise;
--   * the tag "Dozing" on a dozing guest's model while they sleep;
--   * the tag "Spilling" on a guest's model while they spill their popcorn.
--
-- Budget (phones): only screens within REACT_DISTANCE of the camera, at most
-- MAX_MOVERS guests moving per moment (the nearest), a few words, no work at
-- all between moments. Settings: Effects: Low moves fewer guests and throws
-- fewer kernels; Other cinemas: Hide leaves the hidden cinemas out.
--
-- COSMETIC ONLY: nothing is sent to the server, and the server's guests,
-- seats and money never hear of it. D-028's guests still sit through their
-- film; this only makes them act it out on each screen.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FilmMoments = require(Shared:WaitForChild("FilmMoments"))
local Logic = Shared:WaitForChild("Logic")
local CrowdReactions = require(Logic:WaitForChild("CrowdReactions"))
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local Theme = require(Client:WaitForChild("Ui"):WaitForChild("Theme"))

local SCREEN_TAG = "CinemaScreen" -- Shows tags each screen model
local PICTURE_NAME = "Screen" -- the picture part of a screen model (docs/06-BUILD-ITEMS.md)
local PLOT_TAG = "Plot"
local GUESTS_FOLDER = "Guests" -- GuestNpcs' folder in each plot
local CREATURE_TAG = "Creature" -- Creatures.TAG: a creature (Rare and up), posed by CreatureController
local VANISHING = "Vanishing" -- GuestNpcs: about to be removed
local HELD_NAME = "HeldSnack" -- GuestNpcs: what a guest holds
local POPCORN = "Popcorn" -- Config.SnackMenu's id, on a held snack's "SnackItem"

-- The sound's hooks (see the top).
local AUDIENCE_ATTRIBUTE = "Audience"
local DOZING_TAG = "Dozing"
local SPILLING_TAG = "Spilling"
local SPILLING_SECONDS = 1.6 -- how long a spiller wears "Spilling"

local TICK_SECONDS = 0.1 -- how often the films' clocks are read
local COUNT_SECONDS = 1 -- how often each screen's "Audience" is counted
local REACT_DISTANCE = 160 -- studs from the camera to a screen: its audience reacts
local MOVE_DISTANCE = 130 -- studs from the camera to a guest: they move
local BUBBLE_DISTANCE = 80 -- studs: words over heads show this far
local LATE_SECONDS = 0.6 -- a moment first seen later than this after its time is skipped
local DOZE_PICK_DISTANCE = 70 -- studs: a dozer is picked near the camera if anyone is
local FLOOR_GAP = 8 -- studs: a screen whose picture starts this far over a guest is on a floor above
local MAX_MOVERS = 24
local MAX_MOVERS_LOW = 10
local MAX_BUBBLES = 3
local MAX_BUBBLES_LOW = 2
local LOST_DELAY = 0.35 -- seconds: a guest who can't see reacts to the room's noise, a beat late
local BUBBLE_SPACING = 6 -- studs between two heads that say something at once (a word is 5 wide)
local PROFILE_LABEL = "Audience" -- MicroProfiler (docs/15-PERFORMANCE.md)

-- Words over heads.
local BUBBLE_NAME = "CrowdWord"
local Z_NAME = "CrowdZ"
local BUBBLE_SIZE = Vector2.new(5, 1.7) -- studs
local BUBBLE_RISE = 1.2 -- studs it floats up
local BUBBLE_SECONDS = 1.5
local Z_SIZE = Vector2.new(1.6, 1.1)
local Z_EVERY = 1.6 -- seconds between a dozer's Z's
local Z_SECONDS = 2.2
local KERNEL_SIZE = 0.45 -- studs: chunky cartoon popcorn, seen from across the room
local KERNEL_SIZE_SPREAD = 0.15
local KERNEL_COLORS =
	{ Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 214, 120) }

local ACT_COLORS: { [string]: Color3 } = {
	laugh = Color3.fromRGB(255, 210, 63),
	gasp = Color3.fromRGB(190, 235, 255),
	boo = Color3.fromRGB(255, 99, 120),
	aww = Color3.fromRGB(255, 150, 200),
	cheer = Color3.fromRGB(120, 235, 120),
	wake = Color3.new(1, 1, 1),
	spill = Color3.fromRGB(255, 176, 31),
	lost = Color3.fromRGB(205, 180, 255),
	doze = Color3.fromRGB(170, 205, 255),
}

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

-- RIGS ------------------------------------------------------------------------

type JointKey = "root" | "waist" | "neck" | "rightShoulder" | "leftShoulder"

-- A person's joint (a Motor6D, or an AnimationConstraint where Roblox's
-- avatar joint upgrade is on) and what we wrote into it last frame.
type Joint = {
	motor: Motor6D?,
	constraint: AnimationConstraint?,
	reversed: boolean, -- the moving part hangs on Attachment0: turn the other way
	base: CFrame?, -- its Transform before our offset
	written: CFrame?, -- its Transform after it
}

-- The part each joint moves, and the part it hangs from.
local JOINT_OF: { [string]: JointKey } = {
	LowerTorso = "root",
	UpperTorso = "waist",
	Head = "neck",
	RightUpperArm = "rightShoulder",
	LeftUpperArm = "leftShoulder",
}
local PARENT_OF: { [string]: string } = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso",
	LeftUpperArm = "UpperTorso",
}

type Person = {
	kind: "person",
	model: Model,
	root: BasePart,
	head: BasePart,
	animator: Animator?,
	joints: { [string]: Joint }, -- by JointKey
}

-- A seated figure's parts by what moves them.
local BODY, HEAD, RIGHT, LEFT = 1, 2, 3, 4
local LEGS: { [string]: boolean } = { Thighs = true, Shins = true, Feet = true }
local ARM_SIDE: { [string]: number } = {
	RightUpperArm = RIGHT,
	RightForearm = RIGHT,
	LeftUpperArm = LEFT,
	LeftForearm = LEFT,
}

type Figure = {
	kind: "figure",
	model: Model,
	torso: BasePart,
	head: BasePart,
	parts: { BasePart },
	base: { CFrame }, -- where each part was when the reaction started
	groups: { number }, -- BODY, HEAD, RIGHT or LEFT, by part
	hips: CFrame, -- the turning points, in the figure's own axes
	neck: CFrame,
	rightShoulder: CFrame,
	leftShoulder: CFrame,
	written: CFrame?, -- the torso's CFrame as we left it: if it moved, the server moved the figure
}

type Rig = Person | Figure

-- REACTIONS -------------------------------------------------------------------

type Screen = {
	model: Model,
	picture: BasePart,
	plot: Instance?,
	show: number?, -- the show on at the last tick
	filmTime: number?, -- seconds into its film at the last tick; nil: not following it
	dozed: boolean, -- this show's dozers were picked
	reactions: { [number]: Reaction }, -- by guest id
	counted: number, -- os.clock() of the last "Audience" count
}

type Reaction = {
	guestId: number,
	rig: Rig,
	act: CrowdReactions.Act,
	started: number, -- os.clock() at t = 0 (later than now while it waits its turn)
	mirror: boolean, -- the left hand does what the right would (popcorn in the left hand)
	from: number?, -- a wake: how long they had dozed
	fading: number?, -- a doze: os.clock() when its film ended
	pose: CrowdReactions.Pose,
	kernelSeed: number?, -- a spill: the seed of the kernels still to throw
	nextZ: number, -- a doze: os.clock() of its next Z
	tag: string?, -- the sound hook's tag on the model
}

type Watcher = { guestId: number, model: Model, frame: CFrame, distance: number }

local AudienceController = {}

local screens: { [Model]: Screen } = {}
local stepping: RBXScriptConnection? = nil
local broken = false -- the step failed once: warned, and every reaction let go
local fxFolder: Folder? = nil
-- What one tick learned of each plot's guests: who watches which screen,
-- and who has a seat at it but can't see it (their seat faces away).
local watchersByPlot: { [Instance]: { [Screen]: { Watcher } } } = {}
local lostByPlot: { [Instance]: { [Screen]: { Watcher } } } = {}
-- Reused each frame for the figures' BulkMoveTo.
local bulkParts: { BasePart } = {}
local bulkFrames: { CFrame } = {}

local function camera(): Camera?
	return Workspace.CurrentCamera
end

local function idOf(name: string): (string?, number?)
	local personId = string.match(name, "^Guest(%-?%d+)$")
	if personId then
		return "person", tonumber(personId)
	end
	local figureId = string.match(name, "^Seated(%-?%d+)$")
	if figureId then
		return "figure", tonumber(figureId)
	end
	return nil, nil
end

local function plotOf(instance: Instance): Instance?
	local current = instance.Parent
	while current do
		if CollectionService:HasTag(current, PLOT_TAG) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function shown(part: BasePart): boolean
	return part.Parent ~= nil and part.LocalTransparencyModifier < 0.99
end

-- JOINTS (people) -------------------------------------------------------------

local function readJoint(joint: Joint): CFrame
	if joint.motor then
		return joint.motor.Transform
	elseif joint.constraint then
		return joint.constraint.Transform
	end
	return CFrame.identity
end

local function writeJoint(joint: Joint, value: CFrame)
	if joint.motor then
		joint.motor.Transform = value
	elseif joint.constraint then
		joint.constraint.Transform = value
	end
end

-- Puts `offset` on top of what the Animator wrote this frame (or, if it
-- wrote nothing new, on top of what was there before our last offset, so
-- offsets never pile up).
local function offsetJoint(joint: Joint?, offset: CFrame)
	if joint == nil then
		return
	end
	local current = readJoint(joint)
	local base = if joint.written ~= nil and current == joint.written then joint.base or current else current
	local value = if joint.reversed then base * offset:Inverse() else offset * base
	writeJoint(joint, value)
	joint.base = base
	joint.written = value
end

local function releaseJoint(joint: Joint)
	if joint.written ~= nil and joint.base ~= nil and readJoint(joint) == joint.written then
		writeJoint(joint, joint.base)
	end
	joint.base = nil
	joint.written = nil
end

local function personRig(model: Model): Person?
	local root = model.PrimaryPart
	local head = model:FindFirstChild("Head")
	if root == nil or head == nil or not head:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Joint } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Motor6D") then
			local child, parent = descendant.Part1, descendant.Part0
			if
				descendant.Enabled
				and child
				and parent
				and JOINT_OF[child.Name]
				and PARENT_OF[child.Name] == parent.Name
				and joints[JOINT_OF[child.Name]] == nil -- a constraint found first wins
			then
				joints[JOINT_OF[child.Name]] = { motor = descendant, reversed = false }
			end
		elseif descendant:IsA("AnimationConstraint") then
			-- The avatar joint upgrade's joint: it, not a Motor6D left beside it, moves the part.
			local a0, a1 = descendant.Attachment0, descendant.Attachment1
			local p0 = if a0 then a0.Parent else nil
			local p1 = if a1 then a1.Parent else nil
			if p0 and p1 then
				if JOINT_OF[p1.Name] and PARENT_OF[p1.Name] == p0.Name then
					joints[JOINT_OF[p1.Name]] = { constraint = descendant, reversed = false }
				elseif JOINT_OF[p0.Name] and PARENT_OF[p0.Name] == p1.Name then
					joints[JOINT_OF[p0.Name]] = { constraint = descendant, reversed = true }
				end
			end
		end
	end
	if next(joints) == nil then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return {
		kind = "person",
		model = model,
		root = root,
		head = head,
		animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil,
		joints = joints,
	}
end

local function posePerson(rig: Person, pose: CrowdReactions.Pose)
	local animator = rig.animator
	if animator and animator.EvaluationThrottled then
		return -- the Animator skipped this frame: our last offset still stands
	end
	local joints = rig.joints
	offsetJoint(joints.root, CFrame.new(0, pose.lift, 0))
	offsetJoint(joints.waist, CFrame.Angles(pose.lean, 0, pose.sway))
	offsetJoint(joints.neck, CFrame.Angles(pose.headPitch, pose.headTurn, pose.headTilt))
	offsetJoint(joints.rightShoulder, CFrame.Angles(pose.rightUp, 0, pose.rightOut))
	offsetJoint(joints.leftShoulder, CFrame.Angles(pose.leftUp, 0, -pose.leftOut))
end

-- PARTS (seated figures) ------------------------------------------------------

-- The model's child that `part` belongs to.
local function topOf(model: Model, part: Instance): Instance
	local current = part
	while current.Parent and current.Parent ~= model do
		current = current.Parent
	end
	return current
end

local function figureRig(model: Model): Figure?
	local torso = model:FindFirstChild("Torso")
	local head = model:FindFirstChild("Head")
	if torso == nil or not torso:IsA("BasePart") or head == nil or not head:IsA("BasePart") then
		return nil
	end
	local pivot = model:GetPivot()
	local axes = pivot.Rotation -- x to the figure's right, y up, -z toward the screen
	local function at(point: Vector3): CFrame
		return axes + point
	end
	local function topEnd(part: Instance?, fallback: CFrame): CFrame
		if part and part:IsA("BasePart") then
			return at((part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)).Position)
		end
		return fallback
	end
	local hips = at((torso.CFrame * CFrame.new(0, -torso.Size.Y / 2, 0)).Position)
	local neck = topEnd(torso, hips)
	local parts: { BasePart } = {}
	local base: { CFrame } = {}
	local groups: { number } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local top = topOf(model, descendant)
			local name = top.Name
			if not LEGS[name] then
				local group = BODY
				if name == "Head" or string.sub(name, 1, 4) == "Hair" then
					group = HEAD
				elseif ARM_SIDE[name] then
					group = ARM_SIDE[name]
				elseif name == HELD_NAME and top:IsA("BasePart") then
					group = if pivot:PointToObjectSpace(top.Position).X >= 0 then RIGHT else LEFT
				end
				table.insert(parts, descendant)
				table.insert(base, descendant.CFrame)
				table.insert(groups, group)
			end
		end
	end
	return {
		kind = "figure",
		model = model,
		torso = torso,
		head = head,
		parts = parts,
		base = base,
		groups = groups,
		hips = hips,
		neck = neck,
		rightShoulder = topEnd(model:FindFirstChild("RightUpperArm"), neck),
		leftShoulder = topEnd(model:FindFirstChild("LeftUpperArm"), neck),
		written = torso.CFrame,
	}
end

-- Turns `rotation` about `pivot` (a CFrame in world space): the world
-- transform that does it.
local function about(pivot: CFrame, rotation: CFrame): CFrame
	return pivot * rotation * pivot:Inverse()
end

-- Queues the figure's parts for this frame's BulkMoveTo. False: the server
-- moved the figure since (its seat moved): leave it be.
local function poseFigure(rig: Figure, pose: CrowdReactions.Pose): boolean
	local written = rig.written
	if written and (rig.torso.Position - written.Position).Magnitude > 0.01 then
		return false
	end
	local body = about(rig.hips, CFrame.new(0, pose.lift, 0) * CFrame.Angles(pose.lean, 0, pose.sway))
	local byGroup = {
		body,
		body * about(rig.neck, CFrame.Angles(pose.headPitch, pose.headTurn, pose.headTilt)),
		body * about(rig.rightShoulder, CFrame.Angles(pose.rightUp, 0, pose.rightOut)),
		body * about(rig.leftShoulder, CFrame.Angles(pose.leftUp, 0, -pose.leftOut)),
	}
	for index, part in rig.parts do
		if part.Parent then
			local frame = byGroup[rig.groups[index]] * rig.base[index]
			table.insert(bulkParts, part)
			table.insert(bulkFrames, frame)
			if part == rig.torso then
				rig.written = frame
			end
		end
	end
	return true
end

local function releaseFigure(rig: Figure)
	local written = rig.written
	if
		rig.model.Parent == nil
		or written == nil
		or (rig.torso.Position - written.Position).Magnitude > 0.01
	then
		return -- gone, or moved by the server: its own place stands
	end
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for index, part in rig.parts do
		if part.Parent then
			table.insert(parts, part)
			table.insert(frames, rig.base[index])
		end
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	rig.written = nil
end

local function rigOf(model: Model): Rig?
	local kind = idOf(model.Name)
	if kind == "person" then
		return personRig(model)
	elseif kind == "figure" then
		return figureRig(model)
	end
	return nil
end

local function releaseRig(rig: Rig)
	if rig.kind == "person" then
		for _, joint in rig.joints do
			releaseJoint(joint)
		end
	else
		releaseFigure(rig)
	end
end

-- WORDS OVER HEADS ------------------------------------------------------------

local function fx(): Folder
	local folder = fxFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "CrowdFx" -- this client's kernels
		newFolder.Parent = Workspace
		fxFolder = newFolder
		return newFolder
	end
	return folder
end

-- A word over `head` that pops in, floats up and fades: the reaction's words,
-- or one of a dozer's Z's (`z`: smaller, drifting off to the side).
local function showWord(head: BasePart, text: string, color: Color3, z: boolean?)
	if text == "" or not shown(head) then
		return
	end
	local size = if z then Z_SIZE else BUBBLE_SIZE
	local seconds = if z then Z_SECONDS else BUBBLE_SECONDS
	local gui = Instance.new("BillboardGui")
	gui.Name = if z then Z_NAME else BUBBLE_NAME
	gui.Size = UDim2.fromScale(size.X, size.Y) -- studs: it shrinks with distance, like a sign
	local start = if z
		then Vector3.new(0.5, head.Size.Y / 2 + 0.4, 0)
		else Vector3.new(0, head.Size.Y / 2 + 1.1, 0)
	gui.StudsOffset = start
	gui.LightInfluence = 0
	gui.MaxDistance = BUBBLE_DISTANCE
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.title
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Rotation = (math.random() - 0.5) * 16
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.ink
	stroke.Thickness = 2
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = label
	label.Parent = gui
	gui.Parent = head -- goes with the guest
	local rise = if z then Vector3.new(0.9, 1.6, 0) else Vector3.new(0, BUBBLE_RISE, 0)
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = if z then 1.3 else 1,
	}):Play()
	TweenService:Create(gui, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = start + rise,
	}):Play()
	local fadeInfo = TweenInfo.new(0.35)
	task.delay(seconds - 0.35, function()
		if gui.Parent then
			TweenService:Create(label, fadeInfo, { TextTransparency = 1 }):Play()
			TweenService:Create(stroke, fadeInfo, { Transparency = 1 }):Play()
		end
	end)
	task.delay(seconds, function()
		gui:Destroy()
	end)
end

-- POPCORN ---------------------------------------------------------------------

-- The popcorn a guest holds, if any.
local function popcornOf(model: Model): BasePart?
	for _, child in model:GetChildren() do
		if
			child.Name == HELD_NAME
			and child:IsA("BasePart")
			and child:GetAttribute("SnackItem") == POPCORN
		then
			return child
		end
	end
	return nil
end

-- Kernels fly out of the bucket, bounce off the seats and the floor, and
-- fade: this client's own little balls, gone in a few seconds.
local function throwKernels(rig: Rig, seed: number)
	local bucket = popcornOf(rig.model)
	if bucket == nil or not shown(bucket) then
		return
	end
	local count = if PlayerSettings.lowEffects() then CrowdReactions.KERNELS_LOW else CrowdReactions.KERNELS
	local frame = rig.model:GetPivot()
	local top = (bucket.CFrame * CFrame.new(0, bucket.Size.Y / 2 + 0.2, 0)).Position
	local folder = fx()
	local kernels: { BasePart } = {}
	for index, velocity in CrowdReactions.kernelVelocities(count, seed) do
		local kernel = Instance.new("Part")
		kernel.Name = "Kernel"
		kernel.Shape = Enum.PartType.Ball
		local size = KERNEL_SIZE + KERNEL_SIZE_SPREAD * ((index * 7) % 5) / 4
		kernel.Size = Vector3.new(size, size, size)
		kernel.Color = KERNEL_COLORS[(index % #KERNEL_COLORS) + 1]
		kernel.Material = Enum.Material.SmoothPlastic
		kernel.CastShadow = false
		kernel.CanQuery = false
		kernel.CanTouch = false
		kernel.CustomPhysicalProperties = PhysicalProperties.new(0.2, 0.6, 0.35)
		kernel.CFrame =
			CFrame.new(top + Vector3.new((index % 3 - 1) * 0.15, 0, ((index // 3) % 3 - 1) * 0.15))
		kernel.AssemblyLinearVelocity =
			frame:VectorToWorldSpace(Vector3.new(velocity.x, velocity.y, velocity.z))
		kernel.AssemblyAngularVelocity = Vector3.new(velocity.z, velocity.x, velocity.y)
		kernel.Parent = folder
		table.insert(kernels, kernel)
	end
	task.delay(CrowdReactions.KERNEL_SECONDS, function()
		local fade = TweenInfo.new(0.35)
		for _, kernel in kernels do
			if kernel.Parent then
				TweenService:Create(kernel, fade, { Transparency = 1 }):Play()
			end
		end
		task.wait(0.4)
		for _, kernel in kernels do
			kernel:Destroy()
		end
	end)
end

-- WHO WATCHES WHAT ------------------------------------------------------------

-- The screen a guest sitting at `frame` has a seat at, of `list`, and
-- whether they can see it. The nearest one ahead of them, with them on its
-- picture side, not on a floor above (Shows gives each seat its screen the
-- same way, first of all); else the nearest on their own floor (a seat
-- facing away from every screen still sells: Showtimes rule 3). Whether
-- they see it: CrowdReactions.sees (facing its front, and some of it in
-- front of them).
local function watched(frame: CFrame, list: { Screen }): (Screen?, boolean)
	local best: Screen? = nil
	local bestDistance = math.huge
	local sameFloor: Screen? = nil
	local sameFloorDistance = math.huge
	local at, look = frame.Position, frame.LookVector
	for _, screen in list do
		local picture = screen.picture
		local toScreen = picture.Position - at
		local bottom = picture.Position.Y - picture.Size.Y / 2
		local ahead = toScreen:Dot(look) > 0
		local facing = picture.CFrame.LookVector:Dot(-toScreen) > 0
		local below = bottom <= at.Y + FLOOR_GAP
		local distance = toScreen.Magnitude
		if ahead and facing and below and distance < bestDistance then
			best = screen
			bestDistance = distance
		end
		if math.abs(bottom - at.Y) <= FLOOR_GAP and distance < sameFloorDistance then
			sameFloor = screen
			sameFloorDistance = distance
		end
	end
	local screen = best or sameFloor
	if screen == nil then
		return nil, false
	end
	local picture = screen.picture
	local toScreen = picture.Position - at
	local front = picture.CFrame.LookVector
	return screen,
		CrowdReactions.sees(toScreen.X, toScreen.Z, look.X, look.Z, front.X, front.Z, picture.Size.X / 2)
end

-- Who watches each screen of `plot` right now (worked out once a tick): the
-- seated guests drawn here, people and figures, but no creatures (a Rare or
-- an Epic can be a seated figure too, D-094), nobody leaving and nobody
-- hidden.
local function watchersIn(plot: Instance): { [Screen]: { Watcher } }
	local known = watchersByPlot[plot]
	if known then
		return known
	end
	local result: { [Screen]: { Watcher } } = {}
	local lost: { [Screen]: { Watcher } } = {}
	watchersByPlot[plot] = result
	lostByPlot[plot] = lost
	local list: { Screen } = {}
	for _, screen in screens do
		if screen.plot == plot then
			table.insert(list, screen)
			result[screen] = {}
			lost[screen] = {}
		end
	end
	local folder = plot:FindFirstChild(GUESTS_FOLDER)
	local view = camera()
	if folder == nil or #list == 0 or view == nil then
		return result
	end
	local from = view.CFrame.Position
	for _, child in folder:GetChildren() do
		if
			child:IsA("Model")
			and child:GetAttribute(VANISHING) ~= true
			and not CollectionService:HasTag(child, CREATURE_TAG)
		then
			local kind, guestId = idOf(child.Name)
			local head = child:FindFirstChild("Head")
			local frame: CFrame? = nil
			if kind == "person" then
				local root = child.PrimaryPart
				if root and root.Anchored then -- sitting (GuestNpcs anchors a seated guest)
					frame = root.CFrame
				end
			elseif kind == "figure" then
				frame = child:GetPivot()
			end
			if frame and guestId and head and head:IsA("BasePart") and shown(head) then
				local screen, sees = watched(frame, list)
				if screen then
					table.insert(if sees then result[screen] else lost[screen], {
						guestId = guestId,
						model = child,
						frame = frame,
						distance = (frame.Position - from).Magnitude,
					})
				end
			end
		end
	end
	return result
end

local function watchersOf(screen: Screen): { Watcher }
	local plot = screen.plot
	if plot == nil then
		return {}
	end
	return watchersIn(plot)[screen] or {}
end

-- The guests with a seat at `screen` who can't see it.
local function lostOf(screen: Screen): { Watcher }
	local plot = screen.plot
	if plot == nil then
		return {}
	end
	watchersIn(plot)
	local lost = lostByPlot[plot]
	return if lost then lost[screen] or {} else {}
end

local function byDistance(a: Watcher, b: Watcher): boolean
	return a.distance < b.distance
end

local function onScreen(part: BasePart): boolean
	local view = camera()
	if view == nil then
		return false
	end
	local _, visible = view:WorldToViewportPoint(part.Position)
	return visible
end

-- STARTING AND ENDING ---------------------------------------------------------

local step: (deltaTime: number) -> ()

local function setTag(reaction: Reaction, tag: string?)
	local model = reaction.rig.model
	if reaction.tag and reaction.tag ~= tag then
		CollectionService:RemoveTag(model, reaction.tag)
	end
	if tag then
		CollectionService:AddTag(model, tag)
	end
	reaction.tag = tag
end

local function finish(screen: Screen, reaction: Reaction)
	if screen.reactions[reaction.guestId] == reaction then
		screen.reactions[reaction.guestId] = nil
	end
	setTag(reaction, nil)
	releaseRig(reaction.rig)
end

local function begin(
	screen: Screen,
	watcher: Watcher,
	act: CrowdReactions.Act,
	delay: number,
	mirror: boolean?
): Reaction?
	if broken then
		return nil -- stopped for this session (see step)
	end
	local old = screen.reactions[watcher.guestId]
	if old then
		finish(screen, old)
	end
	local rig = rigOf(watcher.model)
	if rig == nil then
		return nil
	end
	local now = os.clock()
	local reaction: Reaction = {
		guestId = watcher.guestId,
		rig = rig,
		act = act,
		started = now + delay,
		mirror = mirror == true,
		pose = CrowdReactions.rest(),
		nextZ = now + 0.8,
	}
	screen.reactions[watcher.guestId] = reaction
	if stepping == nil and not broken then
		stepping = RunService.PreSimulation:Connect(step)
	end
	return reaction
end

-- Their film ended, or the screen is out of reach or hidden: everyone sits
-- back. `gently`: a dozer eases out of it; the others stop at once.
local function endAll(screen: Screen, gently: boolean)
	local now = os.clock()
	for _, reaction in screen.reactions do
		if gently and reaction.act == "doze" then
			if reaction.fading == nil then
				reaction.fading = now
				setTag(reaction, nil)
			end
		else
			finish(screen, reaction)
		end
	end
end

-- The dozers of this show nod off (picked from who watches now, near the
-- camera if anyone is).
local function startDoze(screen: Screen, film: FilmMoments.Film, seed: number)
	screen.dozed = true
	local near: { number } = {}
	local all: { number } = {}
	local byId: { [number]: Watcher } = {}
	for _, watcher in watchersOf(screen) do
		local busy = screen.reactions[watcher.guestId]
		if watcher.distance <= MOVE_DISTANCE and busy == nil then
			byId[watcher.guestId] = watcher
			table.insert(all, watcher.guestId)
			if watcher.distance <= DOZE_PICK_DISTANCE then
				table.insert(near, watcher.guestId)
			end
		end
	end
	local pool = if #near > 0 then near else all
	for _, guestId in CrowdReactions.dozers(pool, film.dozers or 1, seed) do
		local reaction = begin(screen, byId[guestId], "doze", 0)
		if reaction then
			setTag(reaction, DOZING_TAG)
		end
	end
end

-- One of a film's moments: most of the audience reacts, a few say so, a
-- dozer wakes, someone spills their popcorn.
local function trigger(screen: Screen, moment: FilmMoments.Moment, index: number, seed: number)
	local low = PlayerSettings.lowEffects()
	local watchers = table.clone(watchersOf(screen))
	table.sort(watchers, byDistance)
	local taken: { [number]: boolean } = {}
	-- The words this moment puts over heads (a waking dozer's and a
	-- spiller's first, then the audience's), at most maxWords, each head
	-- BUBBLE_SPACING from the others so no two words overlap.
	local words = 0
	local spoken: { Vector3 } = {}
	local maxWords = if low then MAX_BUBBLES_LOW else MAX_BUBBLES
	local view = camera()
	local function said(head: BasePart, near: boolean?)
		if near or (view and (head.Position - view.CFrame.Position).Magnitude <= BUBBLE_DISTANCE) then
			table.insert(spoken, head.Position)
			words += 1
		end
	end
	local function roomy(head: BasePart): boolean
		for _, other in spoken do
			local gap = head.Position - other
			if Vector2.new(gap.X, gap.Z).Magnitude < BUBBLE_SPACING then
				return false
			end
		end
		return true
	end

	-- The dozers: woken with a start, or left asleep.
	for guestId, reaction in screen.reactions do
		if reaction.act == "doze" and reaction.fading == nil then
			taken[guestId] = true
			if moment.wake then
				-- The same reaction goes on as a wake, from the doze pose it
				-- is in (no frame back at rest between the two).
				local now = os.clock()
				reaction.from = math.max(now - reaction.started, 0)
				reaction.act = "wake"
				reaction.started = now
				setTag(reaction, nil)
				for _, child in reaction.rig.head:GetChildren() do
					if child.Name == Z_NAME then
						child:Destroy() -- no more Z's over someone wide awake
					end
				end
				showWord(
					reaction.rig.head,
					CrowdReactions.word("wake", guestId, seed, index),
					ACT_COLORS.wake
				)
				said(reaction.rig.head)
			end
		end
	end

	-- The spill: the nearest guest holding popcorn, where you can see them,
	-- whose "MY POPCORN!" has room beside a waking dozer's word (else the
	-- nearest one, without the word).
	if moment.spill then
		local spiller: Watcher? = nil
		local spillerRoomy = false
		for _, watcher in watchers do
			if watcher.distance > MOVE_DISTANCE then
				break
			end
			local bucket = if taken[watcher.guestId] then nil else popcornOf(watcher.model)
			if bucket and onScreen(bucket) then
				local head = watcher.model:FindFirstChild("Head")
				local hasRoom = head ~= nil and head:IsA("BasePart") and roomy(head)
				if spiller == nil or hasRoom then
					spiller = watcher
					spillerRoomy = hasRoom
				end
				if hasRoom then
					break
				end
			end
		end
		if spiller then
			local bucket = popcornOf(spiller.model) :: BasePart
			local left = spiller.frame:PointToObjectSpace(bucket.Position).X < 0
			local reaction = begin(screen, spiller, "spill", 0, left)
			if reaction then
				taken[spiller.guestId] = true
				reaction.kernelSeed = seed
				setTag(reaction, SPILLING_TAG)
				if spillerRoomy then
					showWord(
						reaction.rig.head,
						CrowdReactions.word("spill", spiller.guestId, seed, index),
						ACT_COLORS.spill
					)
					said(reaction.rig.head)
				end
			end
		end
	end

	-- A guest whose seat faces away from the screen looks round for what
	-- everyone else saw, and says so: one a moment (another one each moment
	-- when there are several), only where their word can show.
	if words < maxWords then
		local lost: { Watcher } = {}
		for _, watcher in lostOf(screen) do
			local head = watcher.model:FindFirstChild("Head")
			if
				watcher.distance <= BUBBLE_DISTANCE
				and screen.reactions[watcher.guestId] == nil
				and head
				and head:IsA("BasePart")
				and roomy(head)
				and onScreen(head)
			then
				table.insert(lost, watcher)
			end
		end
		if #lost > 0 then
			table.sort(lost, byDistance)
			local watcher = lost[(index - 1) % #lost + 1]
			local reaction = begin(screen, watcher, "lost", LOST_DELAY)
			if reaction then
				local head = reaction.rig.head
				local word = CrowdReactions.word("lost", watcher.guestId, seed, index)
				said(head, true)
				task.delay(LOST_DELAY, function()
					showWord(head, word, ACT_COLORS.lost)
				end)
			end
		end
	end

	-- Everyone else who reacts, nearest first, up to the budget.
	local act: CrowdReactions.Act = moment.kind
	local movers = 0
	local maxMovers = if low then MAX_MOVERS_LOW else MAX_MOVERS
	for _, watcher in watchers do
		if movers >= maxMovers or watcher.distance > MOVE_DISTANCE then
			break
		end
		local guestId = watcher.guestId
		if not taken[guestId] and CrowdReactions.reacts(moment.kind, guestId, seed, index) then
			local delay = CrowdReactions.delay(guestId, seed, index)
			local reaction = begin(screen, watcher, act, delay)
			if reaction then
				movers += 1
				local head = reaction.rig.head
				if
					words < maxWords
					and roomy(head)
					and watcher.distance <= BUBBLE_DISTANCE
					and onScreen(head)
				then
					local word = CrowdReactions.word(act, guestId, seed, index, words)
					said(head, true)
					local color = ACT_COLORS[act] or ACT_COLORS.wake
					task.delay(delay, function()
						showWord(head, word, color)
					end)
				end
			end
		end
	end
end

-- THE FRAME -------------------------------------------------------------------

-- A dozer whose person just turned into a seated figure (D-055) dozes on as
-- the figure; the "Dozing" tag goes with them.
local function followDozer(screen: Screen, reaction: Reaction)
	local rig = reaction.rig
	if rig.kind ~= "person" or screen.plot == nil then
		return
	end
	local folder = (screen.plot :: Instance):FindFirstChild(GUESTS_FOLDER)
	local figure = if folder then folder:FindFirstChild(`Seated{reaction.guestId}`) else nil
	if figure and figure:IsA("Model") and figure:GetAttribute(VANISHING) ~= true then
		local newRig = figureRig(figure)
		if newRig then
			local tag = reaction.tag
			setTag(reaction, nil)
			releaseRig(rig)
			reaction.rig = newRig
			setTag(reaction, tag)
			-- Nodding already, from its first frame.
			local pose = reaction.pose
			CrowdReactions.pose(
				reaction.act,
				os.clock() - reaction.started,
				pose,
				reaction.mirror,
				reaction.from
			)
			table.clear(bulkParts)
			table.clear(bulkFrames)
			if poseFigure(newRig, pose) and #bulkParts > 0 then
				Workspace:BulkMoveTo(bulkParts, bulkFrames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
	end
end

local function stepReaction(reaction: Reaction, now: number): boolean
	local rig = reaction.rig
	if rig.model.Parent == nil then
		return false
	end
	if rig.kind == "person" and not rig.root.Anchored then
		return false -- stood up: the film is over for them
	end
	local t = now - reaction.started
	local act: CrowdReactions.Act = reaction.act
	if CrowdReactions.over(act, t) then
		return false
	end
	local pose = reaction.pose
	CrowdReactions.pose(act, t, pose, reaction.mirror, reaction.from)
	if act == "doze" then
		local fading = reaction.fading
		if fading then
			local left = CrowdReactions.dozeLeft(now - fading)
			if left <= 0 then
				return false
			end
			CrowdReactions.scale(pose, left)
		elseif now >= reaction.nextZ then
			reaction.nextZ = now + Z_EVERY
			local view = camera()
			if view and (rig.head.Position - view.CFrame.Position).Magnitude <= BUBBLE_DISTANCE then
				showWord(rig.head, if math.random() < 0.5 then "Z" else "z", ACT_COLORS.doze, true)
			end
		end
	elseif act == "spill" then
		local seed = reaction.kernelSeed
		if seed and t >= CrowdReactions.SPILL_LAUNCH then
			reaction.kernelSeed = nil
			throwKernels(rig, seed)
		end
		if reaction.tag and t >= SPILLING_SECONDS then
			setTag(reaction, nil)
		end
	end
	if t <= 0 then
		return true -- waiting for its turn
	end
	if rig.kind == "person" then
		posePerson(rig, pose)
		return true
	end
	return poseFigure(rig, pose)
end

step = function(_deltaTime: number)
	debug.profilebegin(PROFILE_LABEL)
	local now = os.clock()
	table.clear(bulkParts)
	table.clear(bulkFrames)
	local any = false
	local ok, problem = pcall(function()
		for _, screen in screens do
			for _, reaction in screen.reactions do
				any = true
				if not stepReaction(reaction, now) then
					finish(screen, reaction)
				end
			end
		end
		if #bulkParts > 0 then
			Workspace:BulkMoveTo(bulkParts, bulkFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
	if not ok then
		-- A bug: let every guest go and stop for this session, never a frozen pose.
		broken = true
		warn(`[AudienceController] reactions stopped: {problem}`)
		for _, screen in screens do
			for _, reaction in screen.reactions do
				pcall(finish, screen, reaction)
			end
		end
	end
	if (not any or broken) and stepping then
		stepping:Disconnect()
		stepping = nil
	end
	debug.profileend()
end

-- THE CLOCK -------------------------------------------------------------------

local function setAudience(screen: Screen, count: number)
	if screen.model:GetAttribute(AUDIENCE_ATTRIBUTE) ~= count then
		screen.model:SetAttribute(AUDIENCE_ATTRIBUTE, count)
	end
end

-- Follows one screen's film: fires its moments as the clock passes them.
local function tickScreen(screen: Screen, t: number, from: Vector3?)
	local model = screen.model
	local epoch = model:GetAttribute("ShowEpoch")
	if type(epoch) ~= "number" then
		return
	end
	local filmOn, left = Showtimes.signAt(PARAMS, epoch, t)
	local show = Showtimes.showAt(PARAMS, epoch, t)
	local near = from ~= nil
		and (screen.picture.Position - from).Magnitude <= REACT_DISTANCE
		and not PlayerSettings.hidden(model)
	if not filmOn or not near or show ~= screen.show then
		endAll(screen, true)
		screen.filmTime = nil
		if show ~= screen.show then
			screen.show = show
			screen.dozed = false
		end
	end
	if not filmOn or not near then
		setAudience(screen, 0)
		return
	end
	local now = os.clock()
	if now - screen.counted >= COUNT_SECONDS then
		screen.counted = now
		setAudience(screen, #watchersOf(screen))
	end
	-- Dozers caught by the person-to-figure swap keep dozing as the figure.
	for _, reaction in screen.reactions do
		if reaction.act == "doze" and reaction.rig.model.Parent ~= nil and reaction.rig.kind == "person" then
			followDozer(screen, reaction)
		end
	end
	-- The server's pick for this show (Shows, D-083: ShowFilm0/ShowFilm1).
	local title = FilmLoop.titleOf(
		show,
		model:GetAttribute(FilmLoop.ATTRIBUTES[1]),
		model:GetAttribute(FilmLoop.ATTRIBUTES[2])
	)
	local film = if title then FilmMoments.forTitle(title) else nil
	local filmTime = Config.FILM_SECONDS - left
	local last = screen.filmTime
	screen.filmTime = filmTime
	if film == nil then
		return
	end
	local placedId = model:GetAttribute("PlacedId")
	local seed = CrowdReactions.seedFor(if type(placedId) == "number" then placedId else 0, show)
	if last ~= nil then
		for index, moment in film.moments do
			if moment.at > last and moment.at <= filmTime and filmTime - moment.at <= LATE_SECONDS then
				trigger(screen, moment, index, seed)
			end
		end
	end
	-- Someone nods off (also when you walk in after the moment: they are
	-- already nodding off), until the moment that wakes them.
	local dozeAt = film.dozeAt
	if dozeAt and not screen.dozed and filmTime >= dozeAt then
		local wakeAt = Config.FILM_SECONDS - 3
		for _, moment in film.moments do
			if moment.wake and moment.at > dozeAt then
				wakeAt = moment.at
				break
			end
		end
		if filmTime < wakeAt - 1.5 then
			startDoze(screen, film, seed)
		else
			screen.dozed = true
		end
	end
end

local function watchScreen(instance: Instance)
	if not instance:IsA("Model") or screens[instance] then
		return
	end
	local model = instance
	local picture = model:FindFirstChild(PICTURE_NAME)
	if picture == nil then
		-- Not streamed in yet: follow it when it comes.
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
	screens[model] = {
		model = model,
		picture = picture,
		plot = plotOf(model),
		show = nil,
		filmTime = nil,
		dozed = false,
		reactions = {},
		counted = 0,
	}
end

local function forgetScreen(instance: Instance)
	local screen = if instance:IsA("Model") then screens[instance] else nil
	if screen then
		endAll(screen, false)
		screens[instance :: Model] = nil
	end
end

function AudienceController.init() end

function AudienceController.start()
	CollectionService:GetInstanceAddedSignal(SCREEN_TAG):Connect(watchScreen)
	CollectionService:GetInstanceRemovedSignal(SCREEN_TAG):Connect(forgetScreen)
	for _, instance in CollectionService:GetTagged(SCREEN_TAG) do
		watchScreen(instance)
	end
	while true do
		local ok, problem = pcall(function()
			debug.profilebegin(PROFILE_LABEL)
			table.clear(watchersByPlot)
			table.clear(lostByPlot)
			local t = Workspace:GetServerTimeNow()
			local view = camera()
			local from = if view then view.CFrame.Position else nil
			for model, screen in screens do
				if model.Parent == nil or screen.picture.Parent == nil then
					forgetScreen(model) -- streamed out or sold; the tag's signal may come later
				else
					tickScreen(screen, t, from)
				end
			end
			debug.profileend()
		end)
		if not ok then
			debug.profileend()
			warn(`[AudienceController] {problem}`)
		end
		task.wait(TICK_SECONDS)
	end
end

return AudienceController
