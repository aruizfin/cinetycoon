--!strict
-- StaffAnimationController: the walk and idle of hired staff (Staff, D-022),
-- played on this client from how fast each worker moves ON THIS SCREEN.
--
-- Why here and not on the server: the server moves the cleaner, and when it
-- also switched the animation, the "stop walking" reached clients a little
-- before the last of the movement did. Every walk ended in a 1.3 to 2.4 stud
-- glide in the idle pose (Studio test of the staff branch,
-- docs/testing/PR-017-staff.md, finding 2). Judged from this screen's own view of
-- the worker, the legs stop when the body stops. The "point" on each sale
-- or clean still comes from the server, which stops a cleaner's point as it
-- walks off: the emote poses the legs too, so left playing it held them
-- still while the body glided on (PR 74's Studio check).
--
-- Starting is judged every frame and fades in fast, so the legs move with
-- the body: measured only every 0.05 s with a 0.15 s fade, the body slid
-- 0.7 studs on average before the walk showed (HUD Studio test, staff
-- re-check). Stopping keeps the 0.05 s measure, so a walk never flickers.
--
-- The stride keeps pace with the body (Logic/WalkPace): Roblox's run,
-- played as fast as the worker walks, as a player's own avatar does at the
-- same speed. Roblox's walk covers about 13.8 studs a second at 1x on a
-- staff rig, and staff walk at 16 to 24 (D-072): played at 1x, it left the
-- feet sliding over 12% to 43% of the ground. The speed is the worker's
-- WalkSpeed, which the server sets for its level and every client sees, so
-- the pace stays steady and changes when the worker is trained, even
-- mid-walk.
--
-- Name tags: a worker's tag (Staff.luau's "StaffTag") hides on this screen
-- while it would sit on a cinema screen's picture, and shows again once it
-- is clear (Logic/TagCover). From behind the Cleaner, "CLEANER Lv 1" sat on
-- the film title (playtest 2026-12-24, finding 5).
--
-- COSMETIC ONLY: animations played on this client are seen by this client,
-- and so is a hidden tag.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local TagCover = require(Logic:WaitForChild("TagCover"))
local WalkPace = require(Logic:WaitForChild("WalkPace"))

local TAG = "StaffWorker" -- Staff.luau tags every worker model
local NAME_TAG = "StaffTag" -- the BillboardGui Staff.luau puts on each worker
local SCREEN_TAG = "CinemaScreen" -- Shows.luau tags every screen model
local PICTURE_NAME = "Screen" -- a screen model's picture part: the film shows on its front (ShowController)
local TAG_CHECK_SECONDS = 0.1 -- how often the tags are checked against the pictures
-- Roblox's main R15 idle, as guests use (GuestNpcs): its look-around variant
-- 507766666 swings the arms like a stride.
local IDLE_ANIMATION = "rbxassetid://507766388"
local WALK_ANIMATION = "rbxassetid://507777826" -- Roblox's default R15 walk (pace: Logic/WalkPace)
local RUN_ANIMATION = "rbxassetid://507767714" -- Roblox's default R15 run (pace: Logic/WalkPace)
local SAMPLE_SECONDS = 0.05 -- how often the speed is measured: a stop shows within about this
local WALKING_SPEED = 1 -- studs a second: faster than this is a walk
local START_SPEED = 3 -- studs a second within ONE frame: a walk starts (well above a standing worker's jitter)
local TELEPORT_SPEED = 60 -- studs a second: faster than this is a jump into place, not a walk
local START_FADE_SECONDS = 0.05 -- legs start almost at once
local FADE_SECONDS = 0.15 -- stopping, back to idle
local WAIT_SECONDS = 10 -- for a streamed-in worker's parts

type Worker = {
	root: BasePart,
	humanoid: Humanoid,
	idle: AnimationTrack?,
	walk: AnimationTrack?,
	run: AnimationTrack?,
	stride: AnimationTrack?, -- the walk or the run while it walks (WalkPace), else nil
	pace: number, -- how fast the stride plays (1 = as made)
	last: Vector3, -- where it was at the last measure
	elapsed: number, -- seconds since the last measure
	previous: Vector3, -- where it was last frame
	walking: boolean?, -- nil until the first measure
}

local StaffAnimationController = {}

local workers: { [Model]: Worker } = {}
local hiddenTags: { [BillboardGui]: boolean } = {} -- tags this client hid, so it shows them again
local clearSince: { [BillboardGui]: number? } = {} -- when a hidden tag was first seen clear (TagCover.settle)
local sinceTagCheck = 0

local function loadTrack(animator: Animator, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn(`[StaffAnimation] could not load animation {id}: {track}`)
		return nil
	end
	track.Priority = priority
	track.Looped = true
	return track
end

-- The stride for how fast the worker walks, and how fast it plays
-- (Logic/WalkPace). If that stride's animation didn't load, the other one
-- at its own pace.
local function strideOf(worker: Worker): (AnimationTrack?, number)
	local humanoid = worker.humanoid
	local speed = humanoid.WalkSpeed
	local scale = WalkPace.heightScale(humanoid.HipHeight)
	local stride: WalkPace.Stride = WalkPace.stride(speed, scale)
	if stride == "run" and worker.run == nil then
		stride = "walk"
	elseif stride == "walk" and worker.walk == nil then
		stride = "run"
	end
	local track = if stride == "run" then worker.run else worker.walk
	return track, WalkPace.playback(stride, speed, scale)
end

-- Plays the worker's stride at its pace: starts it, swaps it for the other
-- one, or only changes its pace (trained mid-walk).
local function keepPace(worker: Worker, fade: number)
	local track, pace = strideOf(worker)
	local playing = worker.stride
	if track ~= playing then
		if playing then
			playing:Stop(fade)
		end
		worker.stride = track
		worker.pace = pace
		if track then
			track:Play(fade, 1, pace)
		end
	elseif track and pace ~= worker.pace then
		worker.pace = pace
		track:AdjustSpeed(pace)
	end
end

local function setWalking(worker: Worker, walking: boolean)
	if worker.walking == walking then
		if walking then
			keepPace(worker, FADE_SECONDS)
		end
		return
	end
	worker.walking = walking
	if walking then
		keepPace(worker, START_FADE_SECONDS)
	else
		local playing = worker.stride
		if playing then
			playing:Stop(FADE_SECONDS)
		end
		worker.stride = nil
	end
	local idle = worker.idle
	if idle then
		if walking then
			idle:Stop(START_FADE_SECONDS)
		else
			idle:Play(FADE_SECONDS)
		end
	end
end

local function add(instance: Instance)
	if not instance:IsA("Model") or workers[instance] then
		return
	end
	local model = instance
	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", WAIT_SECONDS)
		local root = model:WaitForChild("HumanoidRootPart", WAIT_SECONDS)
		local animator = if humanoid then humanoid:WaitForChild("Animator", WAIT_SECONDS) else nil
		if
			humanoid == nil
			or not humanoid:IsA("Humanoid")
			or root == nil
			or not root:IsA("BasePart")
			or animator == nil
			or not animator:IsA("Animator")
		then
			return
		end
		if
			workers[model]
			or not model:IsDescendantOf(Workspace)
			or not CollectionService:HasTag(model, TAG)
		then
			return -- set up already, or gone while its parts arrived
		end
		local worker: Worker = {
			root = root,
			humanoid = humanoid,
			idle = loadTrack(animator, IDLE_ANIMATION, Enum.AnimationPriority.Idle),
			walk = loadTrack(animator, WALK_ANIMATION, Enum.AnimationPriority.Movement),
			run = loadTrack(animator, RUN_ANIMATION, Enum.AnimationPriority.Movement),
			stride = nil,
			pace = 1,
			last = root.Position,
			elapsed = 0,
			previous = root.Position,
			walking = nil,
		}
		workers[model] = worker
		setWalking(worker, false)
	end)
end

local function drop(track: AnimationTrack?)
	if track then
		track:Stop(0)
		track:Destroy()
	end
end

local function remove(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local worker = workers[instance]
	if worker == nil then
		return
	end
	workers[instance] = nil
	drop(worker.idle)
	drop(worker.walk)
	drop(worker.run)
end

-- What a screen's picture covers on this screen, with its front's middle
-- and the way it faces; nil if this camera can't see its front.
type Picture = { box: TagCover.Box, centre: Vector3, normal: Vector3 }

local function pictureOf(camera: Camera, model: Instance, view: Vector2): Picture?
	local part = model:FindFirstChild(PICTURE_NAME)
	if part == nil or not part:IsA("BasePart") then
		return nil
	end
	local frame, size = part.CFrame, part.Size
	local normal = frame.LookVector -- the Front face, where the film shows
	local centre = frame.Position + normal * (size.Z / 2)
	if (camera.CFrame.Position - centre):Dot(normal) <= 0 then
		return nil -- seen from behind or edge on: no picture there
	end
	-- The front's corners in order round it, cut where the picture passes
	-- the camera (TagCover.inFront), then projected.
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local around: { TagCover.Point } = {}
	local depths: { number } = {}
	for _, corner in
		{ Vector3.new(-1, -1, -1), Vector3.new(1, -1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, -1) }
	do
		local world = frame * (corner * size / 2)
		table.insert(around, { x = world.X, y = world.Y, z = world.Z })
		table.insert(depths, (world - eye):Dot(look))
	end
	local corners: { TagCover.Point } = {}
	for _, point in TagCover.inFront(around, depths, TagCover.NEAR) do
		local projected = camera:WorldToViewportPoint(Vector3.new(point.x, point.y, point.z))
		table.insert(corners, { x = projected.X, y = projected.Y, z = projected.Z })
	end
	local box = TagCover.pictureBox(corners, view.X, view.Y)
	return if box then { box = box, centre = centre, normal = normal } else nil
end

local function showTag(billboard: BillboardGui, shown: boolean)
	if shown then
		clearSince[billboard] = nil
		if hiddenTags[billboard] then
			hiddenTags[billboard] = nil
			billboard.Enabled = true
		end
	elseif not hiddenTags[billboard] then
		hiddenTags[billboard] = true
		billboard.Enabled = false
	end
end

-- Each worker's tag is hidden while it would sit on a picture behind it,
-- and shows again once it has been clear for a moment (Logic/TagCover). The
-- tag's size is read off the tag: its Size in studs and its text's
-- UISizeConstraint.
local function checkTags(camera: Camera)
	for billboard in hiddenTags do
		if billboard.Parent == nil then
			hiddenTags[billboard] = nil
			clearSince[billboard] = nil
		end
	end
	local view = camera.ViewportSize
	local eye = camera.CFrame.Position
	local pictures: { Picture } = {}
	for _, model in CollectionService:GetTagged(SCREEN_TAG) do
		local picture = pictureOf(camera, model, view)
		if picture then
			table.insert(pictures, picture)
		end
	end
	local atOneStud = view.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	for model in workers do
		local billboard = model:FindFirstChild(NAME_TAG)
		if billboard == nil or not billboard:IsA("BillboardGui") then
			continue
		end
		local head: Instance? = billboard.Adornee
		if head == nil or not head:IsA("BasePart") then
			showTag(billboard, true)
			continue
		end
		local middle = head.Position
			+ billboard.StudsOffsetWorldSpace
			+ camera.CFrame:VectorToWorldSpace(billboard.StudsOffset)
		if (middle - eye).Magnitude > billboard.MaxDistance then
			continue -- too far to show anyway: left as it is
		end
		local point = camera:WorldToViewportPoint(middle)
		local label = billboard:FindFirstChildOfClass("TextLabel")
		local limit = if label then label:FindFirstChildOfClass("UISizeConstraint") else nil
		local maxSize = if limit then limit.MaxSize else Vector2.new(math.huge, math.huge)
		local box = TagCover.tagBox(
			{ x = point.X, y = point.Y, z = point.Z },
			billboard.Size.X.Scale,
			billboard.Size.Y.Scale,
			atOneStud,
			maxSize.X,
			maxSize.Y
		)
		if box == nil then
			continue -- behind the camera
		end
		local behind: { TagCover.Box } = {}
		for _, picture in pictures do
			if (middle - picture.centre):Dot(picture.normal) > 0 then
				table.insert(behind, picture.box) -- the tag is in front of it
			end
		end
		local wasHidden = hiddenTags[billboard] == true
		local hidden, since = TagCover.settle(
			wasHidden,
			TagCover.hidden(box, behind, wasHidden),
			clearSince[billboard],
			os.clock()
		)
		showTag(billboard, not hidden)
		clearSince[billboard] = since
	end
end

local function step(dt: number)
	sinceTagCheck += dt
	if sinceTagCheck >= TAG_CHECK_SECONDS then
		sinceTagCheck = 0
		local camera = Workspace.CurrentCamera
		if camera then
			checkTags(camera)
		end
	end
	for model, worker in workers do
		if worker.root.Parent == nil or not model:IsDescendantOf(Workspace) then
			remove(model)
			continue
		end
		local position = worker.root.Position
		if worker.walking ~= true and dt > 0 then
			-- Starting: judged every frame, so the legs move with the body.
			local frameSpeed = ((position - worker.previous) * Vector3.new(1, 0, 1)).Magnitude / dt
			if frameSpeed > START_SPEED and frameSpeed < TELEPORT_SPEED then
				worker.previous = position
				worker.last = position
				worker.elapsed = 0
				setWalking(worker, true)
				continue
			end
		end
		worker.previous = position
		worker.elapsed += dt
		if worker.elapsed >= SAMPLE_SECONDS then
			local moved = ((position - worker.last) * Vector3.new(1, 0, 1)).Magnitude
			local speed = moved / worker.elapsed
			worker.last = position
			worker.elapsed = 0
			setWalking(worker, speed > WALKING_SPEED and speed < TELEPORT_SPEED)
		end
	end
end

function StaffAnimationController.init() end

function StaffAnimationController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
	RunService.Heartbeat:Connect(step)
end

return StaffAnimationController
