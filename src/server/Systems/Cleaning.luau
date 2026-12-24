--!strict
-- Cleaning: the trash on seats after a film, and cleaning it (Decision
-- D-028, PROPOSED; docs/07-SHOWTIMES.md rule 7).
--
-- Shows decides which seats have trash; this module draws it (an empty
-- popcorn bucket and a cup on the cushion, cosmetic Parts like the bucket
-- guests carry) with a hold-E "Clean" prompt on each, and cleans a seat
-- when its owner holds E on it. ProximityPrompt.Triggered fires on the
-- SERVER, so no RemoteEvent comes from the client; we still check the plot
-- owner, distance and cooldown, like the counters. After a clean, every
-- client hears it ("CleanFx" remote) to play the sparkle and the sound.
--
-- Cleaning.clean(owner, seatId, byStaff) is the one way to clean a seat:
-- the hired cleaner (Systems/Staff, D-022) calls it too, on
-- Shows.nextToClean.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RateLimiter = require(Shared:WaitForChild("Logic"):WaitForChild("RateLimiter"))

local Systems = script.Parent
local Plots = require(Systems:WaitForChild("Plots"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Build = require(Systems:WaitForChild("Build"))
local Shows = require(Systems:WaitForChild("Shows"))

local FOLDER_NAME = "Trash" -- reserved: the code owns this folder inside each plot
local TRASH_TAG = "Trash" -- PlotPromptController shows the prompt to the owner only
local PROMPT_NAME = "CleanPrompt"
local PROMPT_DISTANCE = 8 -- seats sit close together: the nearest one's prompt shows (one per key)
local CLEAN_COOLDOWN_SECONDS = 0.15
local BUCKET_WHITE = Color3.fromRGB(245, 242, 232)
local BUCKET_RED = Color3.fromRGB(200, 30, 40)
local CUP_RED = Color3.fromRGB(215, 45, 55)
local KERNEL_YELLOW = Color3.fromRGB(255, 236, 170)

type PlotTrash = {
	plot: Model,
	folder: Folder,
	models: { [string]: Model }, -- by seat id
}

local Cleaning = {}

local byOwner: { [Player]: PlotTrash } = {}
local cleanedCallbacks: { (Player, boolean) -> () } = {}
local limiter = RateLimiter.new(CLEAN_COOLDOWN_SECONDS)

local function cosmeticPart(
	name: string,
	size: Vector3,
	color: Color3,
	cframe: CFrame,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function isNear(player: Player, position: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - position).Magnitude <= Config.INTERACT_MAX_DISTANCE
end

local function onCleanPrompt(player: Player, bucket: BasePart, seatId: string)
	if Plots.ownerOf(bucket) ~= player then
		return -- someone else's cinema
	end
	if not limiter:allow(player, os.clock()) then
		return
	end
	if not isNear(player, bucket.Position) then
		return
	end
	Cleaning.clean(player, seatId)
end

-- An empty bucket on its side and a cup, on the cushion of the seat at
-- `seat` (its top, facing the way a guest sits). The model pivots on the
-- seat, so moving the seat moves it with PivotTo.
local function makeTrash(seatId: string, seat: CFrame, folder: Folder): Model
	local model = Instance.new("Model")
	model.Name = `Trash_{seatId}`
	model:SetAttribute("SeatId", seatId)

	local bucketCFrame = seat * CFrame.new(-0.45, 0.42, -0.05) * CFrame.Angles(0, math.rad(25), math.rad(90))
	local bucket = cosmeticPart("Bucket", Vector3.new(0.8, 1, 0.8), BUCKET_WHITE, bucketCFrame, model)
	cosmeticPart(
		"Band",
		Vector3.new(0.84, 0.18, 0.84),
		BUCKET_RED,
		bucketCFrame * CFrame.new(0, 0.25, 0),
		model
	)
	-- A Cylinder's length runs along its X axis: stand the cup up.
	local cup = cosmeticPart(
		"Cup",
		Vector3.new(0.9, 0.55, 0.55),
		CUP_RED,
		seat * CFrame.new(0.55, 0.45, 0.25) * CFrame.Angles(0, 0, math.rad(90)),
		model
	)
	cup.Shape = Enum.PartType.Cylinder
	local kernel = cosmeticPart(
		"Kernel",
		Vector3.new(0.35, 0.35, 0.35),
		KERNEL_YELLOW,
		seat * CFrame.new(0.2, 0.18, -0.75),
		model
	)
	kernel.Shape = Enum.PartType.Ball
	model.WorldPivot = seat

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Clean"
	prompt.ObjectText = "Seat"
	prompt.HoldDuration = Config.CLEAN_HOLD_SECONDS
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		onCleanPrompt(player, bucket, seatId)
	end)
	prompt.Parent = bucket
	CollectionService:AddTag(bucket, TRASH_TAG)

	model.Parent = folder
	return model
end

local function sameSpot(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.01 and a.LookVector:Dot(b.LookVector) > 0.999
end

-- Draws the trash Shows says is there, where its seats are now.
local function sync(owner: Player)
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	local wanted: { [string]: CFrame } = {}
	for _, seatId in Shows.trashSeats(owner) do
		local seat = Build.seatCFrame(owner, seatId)
		if seat then
			wanted[seatId] = seat
		end
	end
	for seatId, model in entry.models do
		if not wanted[seatId] then
			model:Destroy()
			entry.models[seatId] = nil
		end
	end
	for seatId, seat in wanted do
		local model = entry.models[seatId]
		if not model then
			entry.models[seatId] = makeTrash(seatId, seat, entry.folder)
		elseif not sameSpot(model:GetPivot(), seat) then
			model:PivotTo(seat) -- the seat moved: its trash goes with it
		end
	end
end

local function clear(owner: Player)
	local entry = byOwner[owner]
	if entry then
		byOwner[owner] = nil
		entry.folder:Destroy()
	end
end

local function removeLeftovers(plot: Instance)
	-- A plot copied out of a Play session still holds the trash drawn then.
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
	byOwner[owner] = { plot = plot, folder = folder, models = {} }
	sync(owner)
end

-- PUBLIC API ---------------------------------------------------------------

-- Cleans a seat of the owner's cinema (the owner holding E, or the hired
-- cleaner when byStaff). True when it had trash: its waiting guest sits
-- down, and every client plays the clean effect there.
function Cleaning.clean(owner: Player, seatId: string, byStaff: boolean?): boolean
	local seat = Build.seatCFrame(owner, seatId)
	if not Shows.clean(owner, seatId) then
		return false
	end
	if seat then
		Remotes.get("CleanFx"):FireAllClients({
			position = seat.Position,
			actorUserId = if byStaff then 0 else owner.UserId, -- 0: the cleaner, nobody's hands
		})
	end
	for _, callback in cleanedCallbacks do
		task.spawn(callback, owner, byStaff == true)
	end
	return true
end

-- Runs `callback` after every seat cleaned: the cinema's owner, and
-- whether the hired cleaner did it (the new-player funnel, Funnel).
function Cleaning.onCleaned(callback: (owner: Player, byStaff: boolean) -> ())
	table.insert(cleanedCallbacks, callback)
end

function Cleaning.init() end

function Cleaning.start()
	for _, plot in CollectionService:GetTagged("Plot") do
		removeLeftovers(plot)
	end
	Plots.onAssigned(onAssigned)
	Plots.onReleased(function(owner)
		clear(owner)
	end)
	Shows.onChanged(sync) -- after every build change too: Shows hears those first
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
end

return Cleaning
