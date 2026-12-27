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
-- The cleaner holds their broom up in front of them (D-101): Roblox's tool
-- hold, which poses the right arm only, so the legs walk on under it. The
-- server's swing at each seat outranks it (Staff.luau, Action2).
--
-- COSMETIC ONLY: animations played on this client are seen by this client.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local StaffTeam = require(Logic:WaitForChild("StaffTeam"))
local WalkPace = require(Logic:WaitForChild("WalkPace"))

local TAG = "StaffWorker" -- Staff.luau tags every worker model
local ID_ATTRIBUTE = "StaffId" -- who they are: a StaffTeam.Member's id
-- Roblox's main R15 idle, as guests use (GuestNpcs): its look-around variant
-- 507766666 swings the arms like a stride.
local IDLE_ANIMATION = "rbxassetid://507766388"
local WALK_ANIMATION = "rbxassetid://507777826" -- Roblox's default R15 walk (pace: Logic/WalkPace)
local RUN_ANIMATION = "rbxassetid://507767714" -- Roblox's default R15 run (pace: Logic/WalkPace)
local HOLD_ANIMATION = "rbxassetid://507768375" -- Roblox's R15 tool hold: the right arm forward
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
	hold: AnimationTrack?, -- the cleaner's broom
	stride: AnimationTrack?, -- the walk or the run while it walks (WalkPace), else nil
	pace: number, -- how fast the stride plays (1 = as made)
	last: Vector3, -- where it was at the last measure
	elapsed: number, -- seconds since the last measure
	previous: Vector3, -- where it was last frame
	walking: boolean?, -- nil until the first measure
}

local StaffAnimationController = {}

local workers: { [Model]: Worker } = {}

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
			hold = nil,
			stride = nil,
			pace = 1,
			last = root.Position,
			elapsed = 0,
			previous = root.Position,
			walking = nil,
		}
		workers[model] = worker
		setWalking(worker, false)
		local id = model:GetAttribute(ID_ATTRIBUTE)
		local member = if type(id) == "string" then StaffTeam.member(id) else nil
		if member and member.role == "Cleaner" then
			local hold = loadTrack(animator, HOLD_ANIMATION, Enum.AnimationPriority.Action)
			worker.hold = hold
			if hold then
				hold:Play(0)
			end
		end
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
	drop(worker.hold)
end

local function step(dt: number)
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
