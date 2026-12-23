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
-- still comes from the server.
--
-- Starting is judged every frame and fades in fast, so the legs move with
-- the body: measured only every 0.05 s with a 0.15 s fade, the body slid
-- 0.7 studs on average before the walk showed (HUD Studio test, staff
-- re-check). Stopping keeps the 0.05 s measure, so a walk never flickers.
--
-- COSMETIC ONLY: animations played on this client are seen by this client.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "StaffWorker" -- Staff.luau tags every worker model
-- Roblox's main R15 idle, as guests use (GuestNpcs): its look-around variant
-- 507766666 swings the arms like a stride.
local IDLE_ANIMATION = "rbxassetid://507766388"
local WALK_ANIMATION = "rbxassetid://507777826" -- Roblox's default R15 walk
local SAMPLE_SECONDS = 0.05 -- how often the speed is measured: a stop shows within about this
local WALKING_SPEED = 1 -- studs a second: faster than this is a walk
local START_SPEED = 3 -- studs a second within ONE frame: a walk starts (well above a standing worker's jitter)
local TELEPORT_SPEED = 60 -- studs a second: faster than this is a jump into place, not a walk
local START_FADE_SECONDS = 0.05 -- legs start almost at once
local FADE_SECONDS = 0.15 -- stopping, back to idle
local WAIT_SECONDS = 10 -- for a streamed-in worker's parts

type Worker = {
	root: BasePart,
	idle: AnimationTrack?,
	walk: AnimationTrack?,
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

local function setWalking(worker: Worker, walking: boolean)
	if worker.walking == walking then
		return
	end
	worker.walking = walking
	local walk, idle = worker.walk, worker.idle
	if walk then
		if walking then
			walk:Play(START_FADE_SECONDS)
		else
			walk:Stop(FADE_SECONDS)
		end
	end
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
		if root == nil or not root:IsA("BasePart") or animator == nil or not animator:IsA("Animator") then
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
			idle = loadTrack(animator, IDLE_ANIMATION, Enum.AnimationPriority.Idle),
			walk = loadTrack(animator, WALK_ANIMATION, Enum.AnimationPriority.Movement),
			last = root.Position,
			elapsed = 0,
			previous = root.Position,
			walking = nil,
		}
		workers[model] = worker
		setWalking(worker, false)
	end)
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
	local idle, walk = worker.idle, worker.walk
	if idle then
		idle:Stop(0)
		idle:Destroy()
	end
	if walk then
		walk:Stop(0)
		walk:Destroy()
	end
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
