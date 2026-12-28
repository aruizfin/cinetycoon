--!strict
-- TutorialController: the guided first minutes for a new player (D-029,
-- D-100; docs/08-ONBOARDING.md, docs/37-EARLY-GAME.md). Five steps, one at a
-- time (Logic/Tutorial): sell 3 tickets, serve 2 snacks, clean 3 seats, buy
-- an upgrade, open build mode.
--
--   * A paper card, bottom centre: the thing the step is about (a ticket, a
--     broom), "Step 1 of 5 · 2/3" on a red tag, what to do, and Skip.
--   * A hand bobbing over the thing to use (your booth, your snack bar, the
--     nearest seat with trash) and a gold line on the floor from your feet to
--     it, so you can find it when it is behind the camera. While a step can't
--     be done yet, they lead to the work that waits meanwhile
--     (Tutorial.target).
--   * The Upgrades and Build buttons come in when their step can be done
--     (HudController.guide, Logic/HudReveal), with a hand next to them
--     (HudController.point).
--
-- The guide only points; it changes nothing (the clean step turns the camera
-- toward your screen, Tutorial.LOOK_AT_SCREEN). A step counts when the server
-- says you did it: the ServiceFx and CleanFx remotes name who did a sale or
-- a clean, and Upgrade_<id> attributes go up when you buy. The build step
-- ends as you leave build mode: the next goal waits until you have looked
-- around in there. The guide starts when the server sets the "TutorialRun"
-- attribute on your Player (Systems/Onboarding: a save that never sold a
-- ticket, or the /tutorial dev command). While build mode or a panel is
-- open, the guide steps back. While it runs, the "your line is full"
-- notices stay quiet (ToastController.mute): the card already says what to
-- do (playtest 2026-12-09, finding 7). After it, they wait while build mode
-- is open and the newest shows on DONE (ToastController.hold; playtest
-- 2026-12-25, finding 4).

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Economy = require(Logic:WaitForChild("Economy"))
local Tutorial = require(Logic:WaitForChild("Tutorial"))
local TurnedAway = require(Logic:WaitForChild("TurnedAway"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))
local Panels = require(Ui:WaitForChild("Panels"))

local RUN_ATTRIBUTE = "TutorialRun"
local SOLD_ATTRIBUTE = "TicketsSold" -- the save's tickets (Systems/BoxOffice): there once the save is in
local UPGRADE_PREFIX = "Upgrade_"
local SEAT_ID = "seat" -- what the build step waits for the cash for
local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local ITEM_ATTRIBUTE = "ItemId" -- on each build item's model (Systems/Build)
local UPDATE_SECONDS = 0.5
local DONE_SECONDS = 6 -- the last card ("You're running a cinema!") stays this long
local NEAR_STUDS = 8 -- the floor line hides when you are this close
local SCREEN_TAG = "CinemaScreen" -- on each screen model (Systems/Shows)
local PICTURE_NAME = "Screen" -- a screen model's picture part
local TURN_SECONDS = 0.8 -- the camera's turn toward your screen (Tutorial.LOOK_AT_SCREEN)
local TURN_BIND = "TutorialLookAtScreen"
local HAND_LIFT = 2.5 -- studs between the top of the target (see topOf) and the hand
local LINE_LIFT = 0.3 -- studs over the floor

-- What a step points at in the world: a tag on a part in your plot.
local WORLD_TAG: { [string]: string } = {
	ticket = "TicketCounter",
	snack = "SnackCounter",
	clean = "Trash",
}
-- ...or on the HUD: a rail button.
local RAIL_BUTTON: { [string]: string } = {
	upgrade = "Upgrades",
	build = "Build",
}
-- The thing on the card (an IconAtlas icon).
local STEP_ICON: { [string]: string } = {
	ticket = "ticket",
	snack = "popcorn",
	upgrade = "upgrades",
	clean = "broom",
	build = "build",
}
local DONE_ICON = "star"
-- Hiring the staff for a job during the guide counts as knowing that job.
local STEP_FOR_HIRE: { [string]: Tutorial.Step } = {
	Upgrade_Cashier = "ticket",
	Upgrade_SnackWorker = "snack",
	Upgrade_Cleaner = "clean",
}

type Card = {
	frame: Frame,
	icon: GuiObject,
	step: TextLabel,
	hint: TextLabel,
	says: string, -- the hint, without its line breaks
	skip: TextButton,
}

type Pointer = {
	hand: BillboardGui,
	handAt: Attachment, -- over the target
	lineTo: Attachment, -- at the target's foot
	line: Beam,
	target: BasePart?,
}

local player = Players.LocalPlayer

local TutorialController = {}

local run: Tutorial.State? = nil
local runNumber = 0 -- the TutorialRun this client is showing
local card: Card? = nil
local pointer: Pointer? = nil
local feet: Attachment? = nil -- in your HumanoidRootPart, for the floor line
local levels: { [string]: number } = {} -- Upgrade_<id> -> the level last seen
local lastStep: Tutorial.Step? = nil
local doneUntil = 0 -- os.clock() when the last card goes; 0 while it is not up
local donePending = false -- finished while a menu was open: show the last card after

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function isMine(instance: Instance): boolean
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			local owner = current:GetAttribute(OWNER_ATTRIBUTE)
			return type(owner) == "number" and owner == player.UserId
		end
		current = current.Parent
	end
	return false
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Half a part's height in the world, turned or not (a trash bucket lies on
-- its side).
local function halfHeight(part: BasePart): number
	local cframe, size = part.CFrame, part.Size
	return (
		math.abs(cframe.RightVector.Y) * size.X
		+ math.abs(cframe.UpVector.Y) * size.Y
		+ math.abs(cframe.LookVector.Y) * size.Z
	) / 2
end

-- The height a hand over `target` floats above: the top of the build item
-- it is part of (a booth's roof is over its counter, and the hand is drawn
-- on top of everything, so under the roof it would show through it), else
-- the top of `target` itself (trash on a seat).
local function topOf(target: BasePart): number
	local current: Instance? = target.Parent
	while current ~= nil and current ~= Workspace do
		if current:IsA("Model") and current:GetAttribute(ITEM_ATTRIBUTE) ~= nil then
			local box, size = current:GetBoundingBox()
			return box.Position.Y + size.Y / 2
		end
		current = current.Parent
	end
	return target.Position.Y + halfHeight(target)
end

local function cash(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	return if value and value:IsA("NumberValue") then value.Value else 0
end

-- What the cheapest next level in the Upgrades menu costs.
local function cheapestUpgrade(): number
	local cheapest = math.huge
	for id, def in Config.Upgrades do
		if def.category ~= "Staff" then
			local price = Economy.upgradeCost(numberAttribute(UPGRADE_PREFIX .. id), def)
			cheapest = math.min(cheapest, price or math.huge)
		end
	end
	return if cheapest == math.huge then 0 else cheapest -- 0: they are all bought (/tutorial)
end

-- What the thing a step buys costs (0 for the steps that buy nothing).
local function priceFor(step: Tutorial.Step): number
	if step == "upgrade" then
		return cheapestUpgrade()
	elseif step == "build" then
		return BuildCatalog.byId[SEAT_ID].price
	end
	return 0
end

-- The nearest part of yours with `tag`.
local function nearestMine(tag: string): BasePart?
	local root = rootPart()
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(Workspace) and isMine(instance) then
			local distance = if root then (instance.Position - root.Position).Magnitude else 0
			if distance < bestDistance then
				best = instance
				bestDistance = distance
			end
		end
	end
	return best
end

-- CARD ------------------------------------------------------------------------------

local function buildCard(): Card
	local gui = Kit.screenGui("Tutorial", 4)
	-- Bottom centre, between a phone's thumbstick and jump button. Only Skip
	-- takes taps: the card itself is not Active, so a thumb landing on it
	-- still moves the character.
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -8)
	frame.Size = UDim2.fromScale(0.44, 0.15)
	frame.Visible = false
	Kit.plate(frame, "card")
	frame.Parent = gui
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(320, 58)
	limits.MaxSize = Vector2.new(580, 104)
	limits.Parent = frame

	-- It lies over the card's left end, a little taller than the card.
	local icon = Kit.icon(frame, DONE_ICON, { anchor = Vector2.new(0.5, 0.5), rotation = -6 })
	icon.ZIndex = 2

	-- Skip: a square, a full tap target.
	local skip = Kit.button(frame, {
		name = "Skip",
		text = "Skip",
		anchor = Vector2.new(1, 0.5),
		maxText = 20,
	})
	skip.ZIndex = 2

	local tag = Kit.tag(frame, {
		name = "StepTag",
		piece = "chip_stop",
		anchor = Vector2.new(0, 0.5),
		rotation = -2,
		maxText = 18,
	})
	tag.frame.ZIndex = 3

	local hint = Kit.label(frame, {
		name = "Hint",
		align = Enum.TextXAlignment.Left,
		color = Theme.Colors.ink,
		maxText = 22,
	})
	hint.TextYAlignment = Enum.TextYAlignment.Center
	hint.ZIndex = 2

	local function layout()
		local width, height = frame.AbsoluteSize.X, frame.AbsoluteSize.Y
		if width < 1 or height < 1 then
			return
		end
		local side = math.floor(height * 1.18)
		icon.Size = UDim2.fromOffset(side, side)
		icon.Position = UDim2.fromOffset(math.floor(height * 0.4), math.floor(height * 0.46))
		local key = math.floor(math.clamp(height * 0.72, Theme.MIN_TAP, 72))
		skip.Size = UDim2.fromOffset(key + 6, key)
		skip.Position = UDim2.new(1, -8, 0.5, 0)
		local left = math.floor(height * 1.04)
		local tagHeight = math.floor(math.clamp(height * 0.36, 22, 32))
		local letters = utf8.len(tag.label.Text) or #tag.label.Text
		tag.frame.Size = UDim2.fromOffset(math.floor(tagHeight * (0.5 + 0.355 * letters)), tagHeight) -- as wide as its words
		tag.frame.Position = UDim2.fromOffset(left - 2, 0)
		local top = tagHeight // 2 -- under the tag
		hint.Position = UDim2.fromOffset(left, top)
		hint.Size = UDim2.new(1, -(left + key + 6 + 8 + 10), 1, -top - 3)
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	tag.label:GetPropertyChangedSignal("Text"):Connect(layout)
	layout()

	gui.Parent = player:WaitForChild("PlayerGui")
	return { frame = frame, icon = icon, step = tag.label, hint = hint, says = "", skip = skip }
end

local function getCard(): Card
	local existing = card
	if existing then
		return existing
	end
	local made = buildCard()
	card = made
	return made
end

-- Shows `hint` on the card (a pop when it changes), with `icon`.
local function showCard(stepText: string, icon: string, hint: string, visible: boolean)
	local current = getCard()
	current.step.Text = stepText
	Kit.setIcon(current.icon, icon)
	if current.says ~= hint then
		current.says = hint
		Kit.write(current.hint, hint)
		if visible then
			Kit.pop(current.frame, 1.04)
		end
	end
	current.frame.Visible = visible
end

local function hideCard()
	local current = card
	if current then
		current.frame.Visible = false
		current.says = "" -- it pops when it comes back
	end
end

-- POINTER -----------------------------------------------------------------------------

local function getFeet(): Attachment?
	local root = rootPart()
	if root == nil then
		return nil
	end
	local existing = feet
	if existing and existing.Parent == root then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local down = root.Size.Y / 2
		+ (if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight else 2)
	local attachment = Instance.new("Attachment")
	attachment.Name = "TutorialFeet"
	attachment.Position = Vector3.new(0, LINE_LIFT - down, 0)
	attachment.Parent = root -- on this client only; it goes with the character
	feet = attachment
	return attachment
end

local function getPointer(): Pointer
	local existing = pointer
	if existing then
		return existing
	end
	-- Attachments in Terrain sit at a world position: the target can be
	-- destroyed (a counter moved in build mode) without taking them along.
	local terrain = Workspace.Terrain
	local handAt = Instance.new("Attachment")
	handAt.Name = "TutorialHand"
	handAt.Parent = terrain
	local lineTo = Instance.new("Attachment")
	lineTo.Name = "TutorialLineEnd"
	lineTo.Parent = terrain

	local hand = Instance.new("BillboardGui")
	hand.Name = "Hand"
	hand.AlwaysOnTop = true
	hand.LightInfluence = 0
	hand.Size = UDim2.fromOffset(56, 56) -- pixels: as easy to see far away as near
	hand.Enabled = false
	hand.Adornee = handAt
	Kit.icon(hand, "arrow") -- the gold arrow, pointing down
	hand.Parent = handAt

	local line = Instance.new("Beam")
	line.Name = "TutorialLine"
	line.Attachment1 = lineTo
	line.Color = ColorSequence.new(Theme.Colors.gold)
	line.Transparency = NumberSequence.new(0.25)
	line.LightEmission = 0.6
	line.LightInfluence = 0
	line.Width0 = 0.35
	line.Width1 = 0.35
	line.FaceCamera = true
	line.Segments = 1
	line.Enabled = false
	line.Parent = terrain

	local made: Pointer = { hand = hand, handAt = handAt, lineTo = lineTo, line = line, target = nil }
	pointer = made
	return made
end

-- Points at `target`, or at nothing (nil).
local function pointAt(target: BasePart?)
	if target == nil then
		local current = pointer
		if current then
			current.hand.Enabled = false
			current.line.Enabled = false
			current.target = nil
		end
		return
	end
	local current = getPointer()
	local position = target.Position
	current.handAt.WorldPosition = Vector3.new(position.X, topOf(target) + HAND_LIFT, position.Z)
	current.lineTo.WorldPosition = position - Vector3.new(0, halfHeight(target) - LINE_LIFT, 0)
	if current.target ~= target then
		current.target = target
		current.hand.StudsOffset = Vector3.zero
		if not GuiService.ReducedMotionEnabled then
			Kit.tween(current.hand, "bob", Theme.Tweens.bob, { StudsOffset = Vector3.new(0, 0.8, 0) })
		end
	end
	current.hand.Enabled = true

	local root = rootPart()
	local from = getFeet()
	local far = root ~= nil and (root.Position - target.Position).Magnitude > NEAR_STUDS
	current.line.Attachment0 = from
	current.line.Enabled = far and from ~= nil
end

-- The middle of the picture of your screen nearest to you.
local function nearestScreen(): Vector3?
	local root = rootPart()
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, model in CollectionService:GetTagged(SCREEN_TAG) do
		local picture = model:FindFirstChild(PICTURE_NAME)
		if picture and picture:IsA("BasePart") and picture:IsDescendantOf(Workspace) and isMine(picture) then
			local distance = if root then (picture.Position - root.Position).Magnitude else 0
			if distance < bestDistance then
				best = picture.Position
				bestDistance = distance
			end
		end
	end
	return best
end

-- Turns the camera, over TURN_SECONDS, to look toward your nearest screen
-- (Tutorial.LOOK_AT_SCREEN says when). Only the game's own camera, not in
-- first person, and only its heading: a little each frame round the point
-- it looks at, right after Roblox's camera moved it. That camera starts
-- each frame from where it looks now, so the turn stays, and your own
-- turning still works while it happens.
local turning = false
local function lookAtScreen()
	local camera = Workspace.CurrentCamera
	local screen = nearestScreen()
	if turning or camera == nil or screen == nil or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local focus = camera.Focus.Position
	if (camera.CFrame.Position - focus).Magnitude < 1 then
		return -- first person
	end
	local look = camera.CFrame.LookVector
	local angle = Tutorial.cameraTurn(look.X, look.Z, screen.X - focus.X, screen.Z - focus.Z)
	if angle == nil then
		return
	end
	turning = true
	local elapsed, turned = 0, 0
	RunService:BindToRenderStep(TURN_BIND, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		elapsed += dt
		local t = math.min(elapsed / TURN_SECONDS, 1)
		local step = angle * (1 - (1 - t) ^ 3) - turned -- eases out
		turned += step
		local current = Workspace.CurrentCamera
		if current and current.CameraType == Enum.CameraType.Custom then
			local pivot = current.Focus.Position
			current.CFrame = CFrame.new(pivot)
				* CFrame.Angles(0, step, 0)
				* CFrame.new(-pivot)
				* current.CFrame
		end
		if t >= 1 then
			RunService:UnbindFromRenderStep(TURN_BIND)
			turning = false
		end
	end)
end

-- STEPS -------------------------------------------------------------------------------

-- The work waiting in your cinema now.
local function jobsNow(): Tutorial.Jobs
	return {
		ticket = numberAttribute("GuestsWaiting") > 0,
		snack = numberAttribute("SnackOrders") > 0,
		clean = nearestMine(WORLD_TAG.clean) ~= nil,
	}
end

-- Whether the player can do `step` right now.
local function isReady(step: Tutorial.Step, jobs: Tutorial.Jobs): boolean
	if step == "ticket" then
		return jobs.ticket
	elseif step == "snack" then
		return jobs.snack
	elseif step == "clean" then
		return jobs.clean
	elseif step == "upgrade" then
		return HudController.canAffordUpgrade()
	end
	return cash() >= priceFor(step)
end

local function finish()
	local state = run
	run = nil
	lastStep = nil
	pointAt(nil)
	HudController.point(nil)
	HudController.guide(nil, false)
	if state and Tutorial.finished(state) then
		donePending = true
	else
		donePending = false
		doneUntil = 0
		hideCard()
	end
end

-- The last card: "All done!" for a few seconds, once no menu is open. The
-- card's screen is drawn over build mode's and the panels', so an open menu
-- hides it, and ends "All done!" early.
local function showDone(busy: boolean)
	if busy then
		if donePending or doneUntil > 0 then
			doneUntil = 0
			hideCard()
		end
		return
	end
	if donePending then
		donePending = false
		doneUntil = os.clock() + DONE_SECONDS
		local current = getCard()
		current.skip.Visible = false
		showCard("All done!", DONE_ICON, Tutorial.DONE_TEXT, true)
		Kit.flash(current.frame, Theme.Colors.go)
		Kit.pop(current.frame, 1.08)
	elseif doneUntil > 0 and os.clock() >= doneUntil then
		doneUntil = 0
		hideCard()
	end
end

-- Whether the guide's steps are showing, or about to (a run the server
-- just started that this client has not picked up yet). Not its last card,
-- "All done!".
local function running(): boolean
	return run ~= nil or numberAttribute(RUN_ATTRIBUTE) > runNumber
end

local function update()
	ToastController.mute(TurnedAway.TOPIC, running())
	ToastController.hold(TurnedAway.TOPIC, BuildController.isOpen())
	local busy = BuildController.isOpen() or Panels.current() ~= nil
	local state = run
	if state == nil then
		-- No guide, or not any more. Before the save is in, nobody knows yet.
		local known = numberAttribute(RUN_ATTRIBUTE) > 0 or numberAttribute(SOLD_ATTRIBUTE) > 0
		if known and not running() then
			HudController.guide(nil, false)
		end
		showDone(busy)
		return
	end
	local step: Tutorial.Step? = Tutorial.current(state)
	if step == nil then
		finish()
		showDone(busy)
		return
	end
	local entered = lastStep ~= step
	if lastStep ~= nil and entered and card then
		Kit.flash(card.frame, Theme.Colors.go) -- the last step is done
	end
	lastStep = step
	if entered and not busy and Tutorial.LOOK_AT_SCREEN[step] then
		lookAtScreen()
	end

	local jobs = jobsNow()
	local ready = isReady(step, jobs)
	local at = Tutorial.target(step, ready, jobs)
	local tag = if at then WORLD_TAG[at] else nil
	local target = if tag and not busy then nearestMine(tag) else nil
	local hint = Tutorial.hint(step, ready, Tutorial.count(state, step), priceFor(step))
	showCard(Tutorial.title(state, step), STEP_ICON[at or step] or DONE_ICON, hint, not busy)
	pointAt(target)
	HudController.guide(step, ready) -- first: it brings in the button to point at
	HudController.point(if ready and not busy then RAIL_BUTTON[step] else nil)
end

local function did(step: Tutorial.Step)
	local state = run
	if state and Tutorial.record(state, step) then
		update()
	end
end

-- A new TutorialRun from the server: start again from step 1.
local function onRun()
	local number = numberAttribute(RUN_ATTRIBUTE)
	if number <= 0 or number == runNumber then
		return
	end
	runNumber = number
	run = Tutorial.new()
	lastStep = nil
	donePending = false
	doneUntil = 0
	getCard().skip.Visible = true
	-- What you own now is not a purchase: only a level going up from here is.
	for name, value in player:GetAttributes() do
		if string.sub(name, 1, #UPGRADE_PREFIX) == UPGRADE_PREFIX and type(value) == "number" then
			levels[name] = value
		end
	end
	update()
end

local function onAttribute(name: string)
	if name == RUN_ATTRIBUTE then
		onRun()
		return
	end
	if string.sub(name, 1, #UPGRADE_PREFIX) ~= UPGRADE_PREFIX then
		return
	end
	local value = player:GetAttribute(name)
	if type(value) ~= "number" then
		return
	end
	local before = levels[name]
	levels[name] = value
	local state = run
	if state == nil or before == nil or value <= before then
		return -- no guide, or not a purchase (what you owned when it started)
	end
	local hired: Tutorial.Step? = if before < 1 then STEP_FOR_HIRE[name] else nil
	local changed = Tutorial.record(state, "upgrade")
	if hired and Tutorial.complete(state, hired) then
		changed = true
	end
	if changed then
		update()
	end
end

-- Who did it: the remotes carry actorUserId (0 = staff).
local function actorOf(payload: unknown): number?
	if type(payload) ~= "table" then
		return nil
	end
	local actor = (payload :: { [string]: unknown }).actorUserId
	return if type(actor) == "number" then actor else nil
end

local function remote(name: string): RemoteEvent
	local instance = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	assert(instance:IsA("RemoteEvent"), `{name} must be a RemoteEvent`)
	return instance
end

-- Whether the guide's steps are showing, or about to (a run the server
-- just started that this client has not picked up yet). Not its last card,
-- "All done!", which points at the goal chip: GoalController shows the
-- chip then.
function TutorialController.isRunning(): boolean
	return running()
end

-- Whether the last card, "All done!", is up or about to be: the chip it points
-- at stays open then, also while a film plays (D-098).
function TutorialController.pointsAtGoal(): boolean
	return donePending or doneUntil > 0
end

function TutorialController.init() end

function TutorialController.start()
	remote("ServiceFx").OnClientEvent:Connect(function(payload: unknown)
		if actorOf(payload) ~= player.UserId then
			return
		end
		local kind = (payload :: { [string]: unknown }).kind
		if kind == "ticket" then
			did("ticket")
		elseif kind == "snack" then
			did("snack")
		end
	end)
	remote("CleanFx").OnClientEvent:Connect(function(payload: unknown)
		if actorOf(payload) == player.UserId then
			did("clean")
		end
	end)
	BuildController.onChanged(function(open: boolean)
		if not open then
			did("build")
		end
		update()
	end)
	Panels.onChanged(function()
		update()
	end)
	player.AttributeChanged:Connect(onAttribute)
	getCard().skip.Activated:Connect(function()
		local state = run
		if state then
			Tutorial.skip(state)
			finish()
		end
	end)
	onRun()

	while true do
		task.wait(UPDATE_SECONDS)
		update()
	end
end

return TutorialController
