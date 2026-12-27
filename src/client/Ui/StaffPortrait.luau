--!strict
-- StaffPortrait: a worker's face on their card in the Staff menu (D-101,
-- docs/36-STAFF.md): the same person in the same uniform as in the cinema
-- (Logic/StaffTeam, Shared/StaffOutfit), alive in a little window on their
-- job's colour, with their job's icon in the corner. They cheer when you
-- hire or train them.
--
-- The model is made once, the first time the menu opens, and it only moves
-- while the menu is open. Until Roblox has it (or if it can't), the card
-- shows the job's icon, as it did before.
--
-- Cosmetic only, on this client.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local StaffOutfit = require(Shared:WaitForChild("StaffOutfit"))
local StaffTeam = require(Logic:WaitForChild("StaffTeam"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local StaffPortrait = {}

local IDLE_ANIMATION = "rbxassetid://507766388" -- Roblox's R15 idle, as in the cinema (StaffAnimationController)
local CHEER_ANIMATION = "rbxassetid://507770677" -- Roblox's built-in cheer
local FIELD_OF_VIEW = 26
local FROM = Vector3.new(-1.5, 0.5, -7) -- studs from the middle of the head: a little to their right, in front
local BELOW = 0.42 -- studs under the middle of the head: the window's middle, so the shoulders show
local RETRY_SECONDS = 30 -- after the model failed to load

export type Portrait = {
	frame: Frame,
	place: (x: number, y: number, width: number, height: number) -> (),
	setOpen: (open: boolean) -> (), -- the menu opened or closed
	cheer: () -> (),
}

local function loadTrack(animator: Animator, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil -- they stand still
	end
	track.Priority = priority
	return track
end

-- The person's model, dressed, or nil when Roblox can't make it now.
local function build(role: StaffTeam.Role, person: StaffTeam.Person): Model?
	for _, plain in { false, true } do -- without the hair, if that is what fails
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				StaffOutfit.describe(role, person, plain),
				Enum.HumanoidRigType.R15
			)
		end)
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			StaffOutfit.dress(result, role, person, false) -- no broom: it would cross the face
			return result
		end
	end
	return nil
end

-- A portrait of the worker at place `id` (a StaffTeam.Member's id) in
-- `parent`, for the player's own team.
function StaffPortrait.new(parent: Instance, id: string): Portrait
	local member = StaffTeam.member(id)
	local person = StaffTeam.person(Players.LocalPlayer.UserId, id)
	local role = if member then member.role else id
	local icon = IconAtlas.UPGRADES[id] or IconAtlas.UPGRADES[role] or IconAtlas.FALLBACK

	local frame = Instance.new("Frame")
	frame.Name = "Portrait"
	local colors = Theme.StaffBackdrops[role] or Theme.StaffBackdrops.Cashier
	Kit.surface(frame, colors.top, colors.bottom, UDim.new(0, 10), 2)
	local standIn = Kit.icon(frame, icon, {
		name = "StandIn",
		size = UDim2.fromScale(0.72, 0.72),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	standIn.SizeConstraint = Enum.SizeConstraint.RelativeYY

	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(190, 180, 180)
	view.LightColor = Color3.fromRGB(255, 246, 232)
	view.LightDirection = Vector3.new(0.6, -0.9, 1) -- over your left shoulder, onto their face
	view.ZIndex = 2
	Kit.corner(view, UDim.new(0, 10))
	local world = Instance.new("WorldModel")
	world.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = frame

	-- The job's icon on a small dark spot in the lower corner, over the shirt:
	-- higher up it would cover an eye in a phone's small portrait.
	local badge = Instance.new("Frame")
	badge.Name = "Job"
	badge.AnchorPoint = Vector2.one
	badge.ZIndex = 3
	local ring = Kit.surface(badge, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 1.5)
	ring.Color = Theme.Colors.gold
	badge.Visible = false
	badge.Parent = frame
	local badgeIcon = Kit.icon(badge, icon, {
		size = UDim2.fromScale(0.78, 0.78),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})
	badgeIcon.ZIndex = 4
	frame.Parent = parent

	local idle: AnimationTrack? = nil
	local happy: AnimationTrack? = nil
	local open = false
	local loading = false
	local ready = false
	local retryAt = 0

	local function move()
		if idle then
			if open and not idle.IsPlaying then
				idle:Play()
			elseif not open and idle.IsPlaying then
				idle:Stop(0)
			end
		end
		if happy and not open then
			happy:Stop(0)
		end
	end

	local function load()
		local who = person
		if ready or loading or who == nil or os.clock() < retryAt then
			return
		end
		loading = true
		task.spawn(function()
			local model = build(role, who)
			loading = false
			if model == nil then
				retryAt = os.clock() + RETRY_SECONDS
				return
			end
			local head = model:FindFirstChild("Head")
			local root = model:FindFirstChild("HumanoidRootPart")
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if
				view.Parent == nil
				or head == nil
				or not head:IsA("BasePart")
				or root == nil
				or not root:IsA("BasePart")
			then
				model:Destroy()
				retryAt = os.clock() + RETRY_SECONDS
				return
			end
			local animate = model:FindFirstChild("Animate")
			if animate then
				animate:Destroy()
			end
			root.Anchored = true
			model:PivotTo(CFrame.new())
			model.Parent = world
			local face = head.Position
			camera.CFrame = CFrame.lookAt(face + FROM, face - Vector3.new(0, BELOW, 0))
			if humanoid then
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator == nil then
					local made = Instance.new("Animator")
					made.Parent = humanoid
					animator = made
				end
				idle = loadTrack(animator :: Animator, IDLE_ANIMATION, Enum.AnimationPriority.Idle)
				happy = loadTrack(animator :: Animator, CHEER_ANIMATION, Enum.AnimationPriority.Action)
				if idle then
					idle.Looped = true
				end
				if happy then
					happy.Looped = false
				end
			end
			ready = true
			standIn.Visible = false
			badge.Visible = true
			move()
		end)
	end

	return {
		frame = frame,
		place = function(x: number, y: number, width: number, height: number)
			frame.Position = UDim2.fromOffset(x, y)
			frame.Size = UDim2.fromOffset(width, height)
			local side = math.clamp(math.floor(height * 0.24), 16, 36)
			local gap = math.floor(side * 0.2)
			badge.Position = UDim2.new(1, -gap, 1, -gap)
			badge.Size = UDim2.fromOffset(side, side)
		end,
		setOpen = function(isOpen: boolean)
			open = isOpen
			if open then
				load()
			end
			move()
		end,
		cheer = function()
			if open and happy and not GuiService.ReducedMotionEnabled then
				happy:Play(0.1)
			end
		end,
	}
end

return StaffPortrait
