--!strict
-- Staff: the cashier, the snack worker and the cleaner (Decision D-022;
-- docs/ECONOMY.md section 5). They are upgrades (Config.Upgrades, category
-- "Staff"): level 1 hires them, levels 2 to 10 train them, and there are no
-- wages. Each works at its rate (Logic/StaffWork) through the same code as
-- the owner's hands, so money and rules are the same:
--   Cashier      -> sells tickets at the booth (BoxOffice.staffSellTicket)
--   Snack worker -> serves popcorn at the snack bar (BoxOffice.staffServeSnack)
--   Cleaner      -> walks to the seat Shows says to clean first (the
--                   nearest seat a guest holds, else the oldest trash:
--                   Shows.nextToClean, D-071) and cleans it like holding E
--                   (Cleaning.clean); from level 6 it walks faster (D-072)
-- The cashier and the snack worker stand behind their counter in uniform
-- and point when they make a sale; the cleaner walks around what is built
-- and up and down stairs (Build.route), to the nearest of the seats it
-- should clean first. The people are cosmetic: if one fails to load, the
-- work is still done. Their walk and idle play on each client
-- (StaffAnimationController), from how fast a worker moves on that screen,
-- so a walk never ends in a glide; the server plays only the point.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local StaffWork = require(Shared:WaitForChild("Logic"):WaitForChild("StaffWork"))

local Systems = script.Parent
local Plots = require(Systems:WaitForChild("Plots"))
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Build = require(Systems:WaitForChild("Build"))
local BoxOffice = require(Systems:WaitForChild("BoxOffice"))
local Shows = require(Systems:WaitForChild("Shows"))
local Cleaning = require(Systems:WaitForChild("Cleaning"))
local GuestNpcs = require(Systems:WaitForChild("GuestNpcs"))

local FOLDER_NAME = "Staff" -- reserved: the code owns this folder inside each plot
local GUEST_GROUP = "Guests" -- staff walk like guests: through players, guests and what is built
local TICK_SECONDS = 0.25
local BEHIND_COUNTER = 2.9 -- studs behind a counter part's middle where its worker stands
local CLEANER_REACH = 2 -- flat studs from the spot behind a seat at which the cleaner cleans it
local OTHER_FLOOR_STUDS = 200 -- of one film's trash, one a floor away counts as this much further
local WALK_SLACK = 3 -- seconds past the time a walk should take; a cleaner still on the way then steps there
local RETRY_SECONDS = 30 -- after a worker failed to load
local TAG_CLEARANCE = 0.4 -- studs between a counter's top and its worker's name tag
-- A worker's name tag is sized in studs, so it shrinks with distance like a
-- sign, up to TAG_MAX_PIXELS up close, and shows within TAG_MAX_DISTANCE
-- (playtest 2026-12-09, finding 8: 150 x 30 px at any distance, up to 60
-- studs away, "CLEANER Lv 2" covered a screen's "15 SEATS TO CLEAN").
local TAG_STUDS = Vector2.new(4, 0.8)
local TAG_MAX_PIXELS = Vector2.new(130, 26)
local TAG_MAX_DISTANCE = 40

local STAFF_TAG = "StaffWorker" -- each client walks and idles these (StaffAnimationController)
local POINT_ANIMATION = "rbxassetid://507770453" -- Roblox's built-in "point" emote: hands over a sale
local POINT_STOP_SECONDS = 0.15 -- the cleaner's point fades this fast as it walks off

-- A staff role: its Config.Upgrades id ("Cashier", "SnackWorker" or "Cleaner").
type Role = string
local ROLES: { Role } = { "Cashier", "SnackWorker", "Cleaner" }

type Uniform = { shirt: Color3, pants: Color3, title: string }
local UNIFORMS: { [Role]: Uniform } = {
	Cashier = { shirt = Color3.fromRGB(200, 40, 50), pants = Color3.fromRGB(30, 30, 40), title = "CASHIER" },
	SnackWorker = {
		shirt = Color3.fromRGB(245, 190, 40),
		pants = Color3.fromRGB(30, 30, 40),
		title = "SNACK BAR",
	},
	Cleaner = { shirt = Color3.fromRGB(60, 160, 90), pants = Color3.fromRGB(40, 60, 90), title = "CLEANER" },
}

type Worker = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	tag: TextLabel, -- "CASHIER Lv 2" over their head
	point: AnimationTrack?,
}

type PlotStaff = {
	owner: Player,
	plot: Model,
	folder: Folder,
	progress: { [Role]: number },
	workers: { [Role]: Worker },
	loading: { [Role]: boolean },
	retryAt: { [Role]: number }, -- after a worker failed to load (os.clock)
	levels: { [Role]: number }, -- shown on the name tags
	cleanTarget: string?, -- the seat the cleaner is on the way to
	cleanDeadline: number, -- (os.clock) a cleaner still on the way then steps there
	cleanToken: number, -- bumped on every new walk, so a stale one stops
}

local Staff = {}

local byOwner: { [Player]: PlotStaff } = {}
local random = Random.new()

local function rateOf(owner: Player, role: Role): number
	return StaffWork.rate(Config.Upgrades[role], Upgrades.level(owner, role))
end

-- Studs a second: the cleaner walks faster from level 6 (D-072).
local function walkSpeedOf(owner: Player, role: Role): number
	return StaffWork.walkSpeed(Config.Upgrades[role], Upgrades.level(owner, role), Config.STAFF_WALK_SPEED)
end

local function standingOffset(worker: Worker): number
	return worker.humanoid.HipHeight + worker.root.Size.Y / 2
end

local function loadTrack(
	animator: Animator,
	id: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn(`[Staff] could not load animation {id}: {track}`)
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

-- Waits for MoveToFinished, but never longer than `timeout` seconds.
local function waitForMove(humanoid: Humanoid, timeout: number)
	local thread = coroutine.running()
	local finished = false
	local connection: RBXScriptConnection? = nil
	local function finish()
		if finished then
			return
		end
		finished = true
		if connection then
			connection:Disconnect()
		end
		task.spawn(thread)
	end
	connection = humanoid.MoveToFinished:Connect(finish)
	task.delay(timeout, finish)
	coroutine.yield()
end

-- WORKERS (cosmetic) ---------------------------------------------------------

local function pick<T>(list: { T }): T?
	return if #list > 0 then list[random:NextInteger(1, #list)] else nil
end

-- A worker in their uniform's plain colours, with a hair from the guests'
-- outfits (D-062), so they look like people too. With `plain`, no hair:
-- what they wear if Roblox can't load it.
local function makeDescription(uniform: Uniform, plain: boolean): HumanoidDescription
	local outfits = Config.GuestOutfits
	local skin = pick(outfits.skinTones) or Color3.fromRGB(234, 192, 134)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = uniform.shirt
	description.LeftLegColor = uniform.pants
	description.RightLegColor = uniform.pants
	local hair = if plain then nil else pick(outfits.hair)
	if hair then
		description.HairAccessory = tostring(hair.id)
	end
	return description
end

local function nameTag(model: Model, title: string): TextLabel
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StaffTag"
	billboard.Size = UDim2.fromScale(TAG_STUDS.X, TAG_STUDS.Y) -- studs (a BillboardGui's scale)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.MaxDistance = TAG_MAX_DISTANCE
	local label = Instance.new("TextLabel")
	-- Up close the tag would grow past TAG_MAX_PIXELS: the label stops
	-- there, centred over the worker's head.
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = TAG_MAX_PIXELS
	limit.Parent = label
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = title
	label.Parent = billboard
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		billboard.Adornee = head
	end
	billboard.Parent = model
	return label
end

-- Where a counter's worker stands: behind its counter part, on the floor,
-- facing the line.
local function counterSpot(counter: BasePart, worker: Worker): CFrame
	local floor = counter.Position.Y - counter.Size.Y / 2
	local behind = (counter.CFrame * CFrame.new(0, 0, BEHIND_COUNTER)).Position
	local position = Vector3.new(behind.X, floor + standingOffset(worker), behind.Z)
	local look = counter.CFrame.LookVector * Vector3.new(1, 0, 1)
	return CFrame.lookAt(position, position + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis))
end

-- A counter style can stand taller than the plain counter (D-043: the Glass
-- Booth is 8.6 studs): its worker's name tag rises to clear its roof.
local function clearTag(worker: Worker, counter: BasePart)
	local tag = worker.tag.Parent
	local head = worker.model:FindFirstChild("Head")
	local item = counter:FindFirstAncestorOfClass("Model")
	if not (tag and tag:IsA("BillboardGui") and head and head:IsA("BasePart") and item) then
		return
	end
	local box, size = item:GetBoundingBox()
	local top = box.Position.Y + size.Y / 2
	local lift = math.max(0, top + TAG_CLEARANCE - (head.Position.Y + tag.StudsOffset.Y))
	tag.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
end

local function placeAtCounter(entry: PlotStaff, role: Role)
	local worker = entry.workers[role]
	local counter = BoxOffice.counter(entry.owner, if role == "Cashier" then "ticket" else "snack")
	if worker == nil or counter == nil then
		return
	end
	worker.model:PivotTo(counterSpot(counter, worker))
	clearTag(worker, counter)
end

local function spawnWorker(entry: PlotStaff, role: Role)
	if entry.workers[role] or entry.loading[role] or (entry.retryAt[role] or 0) > os.clock() then
		return
	end
	entry.loading[role] = true
	task.spawn(function()
		local uniform = UNIFORMS[role]
		local function build(plain: boolean): (boolean, any)
			return pcall(function()
				return Players:CreateHumanoidModelFromDescriptionAsync(
					makeDescription(uniform, plain),
					Enum.HumanoidRigType.R15
				)
			end)
		end
		local ok, result = build(false)
		if not ok then
			warn(`[Staff] could not give the {role} their hair: {result}`)
			ok, result = build(true)
		end
		entry.loading[role] = nil
		if not ok then
			warn(`[Staff] could not create the {role}: {result}`)
			entry.retryAt[role] = os.clock() + RETRY_SECONDS
			return
		end
		local model: Model = result
		if byOwner[entry.owner] ~= entry or entry.workers[role] then
			model:Destroy() -- the owner left while it loaded
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if humanoid == nil or root == nil or not root:IsA("BasePart") then
			model:Destroy()
			return
		end
		local animate = model:FindFirstChild("Animate")
		if animate then
			animate:Destroy() -- does nothing on a server NPC; each client walks it (STAFF_TAG)
		end
		model.Name = role
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.WalkSpeed = walkSpeedOf(entry.owner, role)
		for _, state in
			{
				Enum.HumanoidStateType.FallingDown,
				Enum.HumanoidStateType.Ragdoll,
				Enum.HumanoidStateType.Climbing,
				Enum.HumanoidStateType.Swimming,
			}
		do
			humanoid:SetStateEnabled(state, false)
		end
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CollisionGroup = GUEST_GROUP
			end
		end
		model.PrimaryPart = root
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator == nil then
			local newAnimator = Instance.new("Animator")
			newAnimator.Parent = humanoid
			animator = newAnimator
		end
		local rig = animator :: Animator
		local worker: Worker = {
			model = model,
			humanoid = humanoid,
			root = root,
			tag = nameTag(model, uniform.title),
			point = loadTrack(rig, POINT_ANIMATION, Enum.AnimationPriority.Action, false),
		}
		entry.workers[role] = worker
		entry.levels[role] = -1 -- the tag shows the level on the next tick
		CollectionService:AddTag(model, STAFF_TAG) -- before it is parented, so it arrives tagged
		if role == "Cleaner" then
			entry.cleanTarget = nil -- pick the seat again next tick, so they walk to it
			-- The cleaner comes in where guests do (Build.doors) and walks from there.
			local doors = Build.doors(entry.owner)
			local start = if doors then doors.entrance else entry.plot:GetPivot().Position
			model:PivotTo(CFrame.new(start + Vector3.new(0, standingOffset(worker), 0)))
			model.Parent = entry.folder
			pcall(function()
				root:SetNetworkOwner(nil) -- the server moves staff, not a nearby player
			end)
		else
			root.Anchored = true -- stands at the counter
			model.Parent = entry.folder
			placeAtCounter(entry, role)
		end
	end)
end

-- A worker's level shows on their tag, and sets how fast they walk (D-072).
local function updateTags(entry: PlotStaff)
	for _, role in ROLES do
		local worker = entry.workers[role]
		local level = Upgrades.level(entry.owner, role)
		if worker and entry.levels[role] ~= level then
			entry.levels[role] = level
			worker.tag.Text = `{UNIFORMS[role].title} Lv {level}`
			worker.humanoid.WalkSpeed = walkSpeedOf(entry.owner, role)
		end
	end
end

-- THE CLEANER ----------------------------------------------------------------

-- Where the cleaner stands to clean a seat: behind it, where its guest waits.
local function cleanSpot(owner: Player, seatId: string, y: number): Vector3?
	local seat = Build.seatCFrame(owner, seatId)
	if seat == nil then
		return nil
	end
	local behind = seat.Position - seat.LookVector * Build.SEAT_APPROACH_STUDS
	-- On the seat's floor (docs/16-FLOORS.md): `y` is the ground's height.
	local up = Build.levelAt(owner, seat.Position) * Build.LEVEL_HEIGHT
	return Vector3.new(behind.X, y + up, behind.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

local function walkCleaner(entry: PlotStaff, worker: Worker, target: Vector3)
	entry.cleanToken += 1
	local token = entry.cleanToken
	-- The point after a clean is Roblox's emote, which poses the legs too: it
	-- outranks the stride, so left playing (1.8 s) it held the legs still
	-- while the body glided to the next seat (PR 74's Studio check: 61% of
	-- the cleaner's walking at level 5).
	local gesture = worker.point
	if gesture and gesture.IsPlaying then
		gesture:Stop(POINT_STOP_SECONDS)
	end
	local start = worker.root.Position
	local route = Build.route(entry.owner, start, target)
	local speed = math.max(worker.humanoid.WalkSpeed, 1)
	local length = 0
	local last = start
	for _, point in route do
		length += flatDistance(point, last)
		last = point
	end
	entry.cleanDeadline = os.clock() + length / speed + WALK_SLACK
	task.spawn(function()
		local from = start
		for _, point in route do
			if entry.cleanToken ~= token or worker.model.Parent == nil then
				return
			end
			worker.humanoid:MoveTo(point)
			waitForMove(worker.humanoid, flatDistance(point, from) / speed + 1)
			from = point
		end
	end)
end

-- Ends the cleaner's walk where they are (a walk in progress stops at its
-- next point, and the Humanoid stops heading for the last one).
local function stopWalking(entry: PlotStaff, worker: Worker)
	entry.cleanToken += 1
	worker.humanoid:MoveTo(worker.root.Position)
end

-- The seat the cleaner works on: the one they are on the way to while it
-- still has trash, else the one Shows says to clean first, the nearest of
-- those alike (they set off for it). Nil when every seat is clean.
local function pickSeat(entry: PlotStaff): string?
	local owner = entry.owner
	local current = entry.cleanTarget
	if current ~= nil and Shows.hasTrash(owner, current) then
		return current
	end
	local worker = entry.workers.Cleaner
	local distance: ((seatId: string) -> number)? = nil
	if worker ~= nil then
		-- Straight from where they stand to the spot behind each seat: along
		-- a row, the next seat is the neighbour (Studio test of the staff
		-- branch: in build order the cleaner crossed the room between rows).
		local from = worker.root.Position
		local fromLevel = Build.levelAt(owner, from)
		distance = function(seatId: string): number
			local spot = cleanSpot(owner, seatId, from.Y)
			local seat = Build.seatCFrame(owner, seatId)
			if spot == nil or seat == nil then
				return math.huge
			end
			-- A seat on another floor is a walk to the stairs and back: of one
			-- film's trash, the cleaner finishes this floor first. Older trash
			-- up there still comes before newer trash here, so it climbs once
			-- this floor's share of that film is clean (Showtimes.nextToClean,
			-- docs/16-FLOORS.md; the PR #37 Studio test left it on the ground).
			local floorsAway = math.abs(Build.levelAt(owner, seat.Position) - fromLevel)
			return flatDistance(from, spot) + floorsAway * OTHER_FLOOR_STUDS
		end
	end
	-- A waiting guest the cap on drawn guests hides is no reason to cross
	-- the room: on screen nobody stands there (HUD Studio test, staff re-check).
	local nextSeat = Shows.nextToClean(owner, distance, function(guest: number): boolean
		return GuestNpcs.isDrawn(owner, guest)
	end)
	entry.cleanTarget = nextSeat
	entry.cleanDeadline = os.clock() -- no walk: clean it once ready (a walk sets its own)
	local doors = Build.doors(owner) -- the ground floor's height
	if nextSeat ~= nil and worker ~= nil and doors ~= nil then
		local spot = cleanSpot(owner, nextSeat, doors.entrance.Y)
		if spot then
			walkCleaner(entry, worker, spot)
		end
	end
	return nextSeat
end

local function workCleaner(entry: PlotStaff)
	local seatId = pickSeat(entry)
	local progress = entry.progress.Cleaner
	if seatId == nil or not StaffWork.ready(progress) then
		entry.progress.Cleaner = StaffWork.idle(progress) -- nothing to clean: wait ready
		return
	end
	local owner = entry.owner
	local worker = entry.workers.Cleaner
	local doors = Build.doors(owner) -- the ground floor's height
	local spot = if doors then cleanSpot(owner, seatId, doors.entrance.Y) else nil
	if worker ~= nil and spot ~= nil then
		local standing = worker.root.Position
		-- Right under the seat, a floor down, is not there (docs/16-FLOORS.md).
		local sameFloor = Build.levelAt(owner, standing) == Build.levelAt(owner, spot)
		if flatDistance(standing, spot) > CLEANER_REACH or not sameFloor then
			if os.clock() < entry.cleanDeadline then
				entry.progress.Cleaner = StaffWork.idle(progress) -- still on the way
				return
			end
			-- Stuck (no way through, or the walk is too long): step there.
			worker.model:PivotTo(CFrame.new(spot + Vector3.new(0, standingOffset(worker), 0)))
		end
		stopWalking(entry, worker)
		local seat = Build.seatCFrame(owner, seatId)
		local look = if seat then seat.LookVector * Vector3.new(1, 0, 1) else Vector3.zero
		if look.Magnitude > 0.01 then
			local position = worker.root.Position
			worker.model:PivotTo(CFrame.lookAt(position, position + look.Unit)) -- over the seat's back
		end
		local point = worker.point
		if point then
			point:Play(0.1)
		end
	end
	entry.progress.Cleaner = if Cleaning.clean(owner, seatId, true)
		then StaffWork.done(progress)
		else StaffWork.idle(progress)
	entry.cleanTarget = nil
end

-- THE WORK -------------------------------------------------------------------

local function work(entry: PlotStaff, dt: number)
	local owner = entry.owner
	for _, role in ROLES do
		local rate = rateOf(owner, role)
		if rate <= 0 then
			local worker = entry.workers[role]
			if worker then -- let go (only the /staff 0 dev command does this)
				entry.workers[role] = nil
				worker.model:Destroy()
			end
			entry.progress[role] = 0
			continue
		end
		spawnWorker(entry, role)
		entry.progress[role] = StaffWork.advance(entry.progress[role], dt, rate)
	end
	-- A ready worker makes a sale if there is one to make, else waits ready.
	local cashier = entry.progress.Cashier
	if StaffWork.ready(cashier) then
		entry.progress.Cashier = if BoxOffice.staffSellTicket(owner)
			then StaffWork.done(cashier)
			else StaffWork.idle(cashier)
	end
	local snackWorker = entry.progress.SnackWorker
	if StaffWork.ready(snackWorker) then
		entry.progress.SnackWorker = if BoxOffice.staffServeSnack(owner)
			then StaffWork.done(snackWorker)
			else StaffWork.idle(snackWorker)
	end
	if rateOf(owner, "Cleaner") > 0 then
		workCleaner(entry)
	end
	updateTags(entry)
end

local function onSale(owner: Player, sale: BoxOffice.Sale)
	if not sale.byStaff then
		return
	end
	local entry = byOwner[owner]
	local worker = entry and entry.workers[if sale.kind == "ticket" then "Cashier" else "SnackWorker"]
	local point = worker and worker.point
	if point then
		point:Play(0.1) -- hands it over
	end
end

-- LIFECYCLE ------------------------------------------------------------------

local function clear(owner: Player)
	local entry = byOwner[owner]
	if entry then
		byOwner[owner] = nil
		entry.cleanToken += 1
		entry.folder:Destroy()
	end
end

local function removeLeftovers(plot: Instance)
	-- A plot copied out of a Play session still holds the staff drawn then.
	local leftover = plot:FindFirstChild(FOLDER_NAME)
	if leftover then
		leftover:Destroy()
	end
end

local function onAssigned(owner: Player, plot: Model)
	clear(owner)
	removeLeftovers(plot)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = plot
	byOwner[owner] = {
		owner = owner,
		plot = plot,
		folder = folder,
		progress = { Cashier = 0, SnackWorker = 0, Cleaner = 0 },
		workers = {},
		loading = {},
		retryAt = {},
		levels = {},
		cleanTarget = nil,
		cleanDeadline = 0,
		cleanToken = 0,
	}
end

-- PUBLIC API ---------------------------------------------------------------

function Staff.init() end

function Staff.start()
	for _, plot in CollectionService:GetTagged("Plot") do
		removeLeftovers(plot)
	end
	Plots.onAssigned(onAssigned)
	Plots.onReleased(function(owner)
		clear(owner)
	end)
	BoxOffice.onSale(onSale)
	Build.onChanged(function(owner)
		local entry = byOwner[owner]
		if entry then
			-- The counters may have moved: their workers go with them.
			placeAtCounter(entry, "Cashier")
			placeAtCounter(entry, "SnackWorker")
			entry.cleanTarget = nil -- seats may have moved: pick again
		end
	end)
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < TICK_SECONDS then
			return
		end
		local step = accumulated
		accumulated = 0
		for _, entry in byOwner do
			if BoxOffice.getQueue(entry.owner) then
				work(entry, step)
			end
		end
	end)
end

return Staff
