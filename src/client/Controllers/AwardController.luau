--!strict
-- AwardController: the "You won an award!" banner (Decision D-093, PROPOSED;
-- docs/24-GOALS.md). [Release]
--
-- Nine late goals of the goal chain win an award for the cinema, a
-- golden statue, instead of cash (Logic/GoalChain, `award`). When the
-- server says such a goal is done (the GoalDone remote), a card pops up in
-- the middle of the screen, under the goal chip (Logic/AwardCard):
--
--   * a lit sign: YOU WON AN AWARD!
--   * the award itself in 3D, turning from side to side (Shared/BuildItems;
--     it stands still with Reduced Motion or EFFECTS LOW)
--   * its name, what it is for ("You run 4 screens!") and "3 of 9 awards"
--   * Place it: build mode with the award in hand (free, BuildController)
--     and Later. Left alone it goes by itself; the award waits in build
--     mode's Decor tab, under Awards.
--
-- It waits a moment after the goal's own cheer (the chip's "Goal done!"), and
-- while the guide, build mode, a menu, the star banner or the new film's
-- banner has the screen: most of these goals are done in build mode or the
-- Staff menu, where a toast says it at once (GoalController). It lets that
-- toast finish too, since it comes up in the same place. A menu or build
-- mode that you open while it is up sends it away at once; after a menu it
-- comes back if you had no time to read it. Awards won together show one
-- after the other. One already on show by then (the player found it first)
-- is not shown.
--
-- Display only: the server decides which awards are won (Systems/Goals) and
-- checks it again when one is placed (Systems/Build).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Audio = require(Shared:WaitForChild("Audio"))
local AwardCard = require(Logic:WaitForChild("AwardCard"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildItems = require(Shared:WaitForChild("BuildItems"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local GoalController = require(Controllers:WaitForChild("GoalController"))
local NewFilmController = require(Controllers:WaitForChild("NewFilmController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Client = Controllers.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

type ItemDef = BuildCatalog.ItemDef

-- With the goal chip, which it never covers, and under the toasts (5): one
-- that comes while it shows goes below it (fit), or, on a phone with no
-- room there, over its top edge, where it can still be read.
local GUI_ORDER = 4
local TOAST_ROOM = 44 -- px under the banner: a toast of one line on a PC, two on a phone
local AFTER_GOAL_SECONDS = 1.8 -- the chip's "Goal done!" goes first
local SHOW_SECONDS = 9 -- long enough to read it and press "Place it"
local READ_SECONDS = 3 -- a menu took its place sooner than this: it shows again after
local CHECK_SECONDS = 0.25 -- how often a waiting banner looks whether it can show
local FORGET_SECONDS = 600 -- still busy after this long: the toast has said it
local TOAST_SECONDS = 8 -- the longest it waits for toasts to go: in a busy cinema they keep coming
-- The award in its window: the camera swings SWING degrees to each side.
local FIELD_OF_VIEW = 30
local ROOM = 1.16 -- the view is this much taller (or wider) than the award
local SWING = 38
local SWING_SECONDS = 5 -- there and back
local LOOK_DOWN = 12 -- degrees
local GLOW = 1.5 -- the soft light behind it, per AwardCard's glow
local EDGE = 6 -- px: the CanvasGroup cuts off what is outside it, so the card's shadow goes inside
local STAR = 0.6 -- studs from the middle of a ticket's star to its points

-- `goal` won the award `def`; `at`: os.clock() when, or when its cheer began.
type Entry = { goal: string, def: ItemDef, at: number }

type Banner = {
	gui: ScreenGui,
	root: CanvasGroup,
	scale: UIScale,
	card: Frame,
	sign: Frame,
	light: ImageLabel,
	viewport: ViewportFrame,
	camera: Camera,
	name: TextLabel,
	line: TextLabel,
	count: TextLabel,
	later: TextButton,
	place: TextButton,
	shape: AwardCard.Shape?, -- as laid out now
}

local player = Players.LocalPlayer

local AwardController = {}

local queue: { Entry } = {}
local banner: Banner? = nil
local showing: Entry? = nil
local shownAt = 0 -- os.clock() when the banner on the screen came
local closeNow: (() -> ())? = nil -- takes the banner on the screen away
local toastsSince: number? = nil -- os.clock() since when only toasts are in the way

-- Each award's number and how many there are. Goals are done in order, so
-- the 3rd award is won when 3 are, also when several come at once.
local numberOf: { [string]: number } = {}
local total = 0
for _, goal in GoalChain.CHAIN do
	if goal.award then
		total += 1
		numberOf[goal.award] = total
	end
end

-- Something else has the screen.
local function busy(): boolean
	return TutorialController.isRunning()
		or BuildController.isOpen()
		or Panels.current() ~= nil
		or ToastController.bannerOn()
		or NewFilmController.isShowing()
end

local function moving(): boolean
	return not GuiService.ReducedMotionEnabled and not PlayerSettings.lowEffects()
end

local function put(piece: GuiObject, box: AwardCard.Box)
	piece.Position = UDim2.fromScale(box.x, box.y)
	piece.Size = UDim2.fromScale(box.w, box.h)
end

-- Puts the pieces where `shape` has them.
local function arrange(view: Banner, shape: AwardCard.Shape)
	if view.shape == shape then
		return
	end
	view.shape = shape
	view.card.Position = UDim2.new(0, EDGE, shape.cardTop, 0)
	view.card.Size = UDim2.new(1, -2 * EDGE, 1 - shape.cardTop, -EDGE)
	put(view.sign, shape.ribbon)
	local window = shape.view
	view.light.Position = UDim2.fromScale(window.x + window.w / 2, window.y + window.h / 2)
	view.light.Size = UDim2.fromScale(shape.glow * GLOW, shape.glow * GLOW)
	put(view.viewport, window)
	put(view.name, shape.name)
	put(view.line, shape.line)
	put(view.count, shape.count)
	put(view.later, shape.later)
	put(view.place, shape.place)
end

-- Sizes the banner from the screen and places it: in the middle, but always
-- below the goal chip, whose cheer may still be on (as the new film's).
local function fit(view: Banner)
	local size = view.gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local chipEnds = GoalController.bottom() - view.gui.AbsolutePosition.Y
	local placed = AwardCard.place(size.X, size.Y, chipEnds, Theme.PADDING)
	arrange(view, placed.shape)
	view.root.Size = UDim2.fromOffset(placed.width, placed.height)
	view.root.Position = UDim2.new(0.5, 0, 0, math.floor(placed.top + placed.height / 2))
	local ends = placed.top + placed.height
	local room = size.Y - ends - 2 * Theme.PADDING >= TOAST_ROOM
	ToastController.setTopOffset(if showing and room then ends else 0, "award")
end

local function row(parent: Instance, name: string, color: Color3): TextLabel
	local label = Kit.label(parent, {
		name = name,
		color = color,
		minText = 9,
		maxText = 24,
	})
	label.ZIndex = 2
	return label
end

local function close()
	local shut = closeNow
	if shut then
		shut()
	end
end

local function build(): Banner
	local gui = Kit.screenGui("Award", GUI_ORDER)
	-- A CanvasGroup, so the card and all on it fade as one.
	local root = Instance.new("CanvasGroup")
	root.Name = "Award"
	root.AnchorPoint = Vector2.new(0.5, 0.5) -- it pops in from its middle; fit places it
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Visible = false
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- A dark board in a red frame, like the new film's.
	local card = Instance.new("Frame")
	card.Name = "Card"
	Kit.plate(card, "frame")
	card.Parent = root

	-- A soft round light behind the award, then the award.
	local light = Kit.picture(root, "glow", { name = "Light", anchor = Vector2.new(0.5, 0.5) })
	light.SizeConstraint = Enum.SizeConstraint.RelativeXX
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "View"
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(170, 160, 150)
	viewport.LightColor = Color3.fromRGB(255, 245, 225)
	viewport.ZIndex = 2
	viewport.Parent = root
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local name = Kit.label(root, {
		name = "Title",
		color = Theme.Colors.heading,
		font = "title",
		minText = 12,
		maxText = 34,
	})
	name.ZIndex = 2
	local line = row(root, "Line", Theme.Colors.text)
	local count = row(root, "Count", Theme.Colors.heading)

	local later = Kit.button(root, { name = "Later", text = "Later", style = "plain" })
	later.ZIndex = 2
	later.Activated:Connect(close)
	local place = Kit.button(root, { name = "Place", text = "Place it", style = "gold" })
	place.ZIndex = 2
	place.Activated:Connect(function()
		local entry = showing
		if entry and closeNow then -- once: a double tap's second lands while it fades
			close()
			BuildController.openOnAward(entry.def.id)
		end
	end)
	local oneSize = Kit.oneSize()
	oneSize(later)
	oneSize(place)

	-- The lit sign, over the card's top.
	local sign = Kit.sign(root, "Sign", "You won an award!", 44)
	sign.ZIndex = 3

	local made: Banner = {
		gui = gui,
		root = root,
		scale = scale,
		card = card,
		sign = sign,
		light = light,
		viewport = viewport,
		camera = camera,
		name = name,
		line = line,
		count = count,
		later = later,
		place = place,
		shape = nil,
	}
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(made)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	fit(made)
	return made
end

-- Points the camera at an award `size` studs big from `angle` degrees to
-- the side of its front (-Z), a little from above, the light behind it.
local function aim(view: Banner, size: Vector3, angle: number)
	local window = view.viewport.AbsoluteSize
	local ratio = if window.Y > 0 then window.X / window.Y else 1
	local across = Vector2.new(size.X, size.Z).Magnitude
	local far = AwardCard.distance(size.Y * ROOM, across * ROOM, ratio, FIELD_OF_VIEW)
	local turn = CFrame.Angles(0, math.rad(180 + angle), 0) * CFrame.Angles(math.rad(-LOOK_DOWN), 0, 0)
	local frame = CFrame.new(0, size.Y / 2, 0) * turn * CFrame.new(0, 0, far)
	view.camera.CFrame = frame
	view.viewport.LightDirection = frame:VectorToWorldSpace(Vector3.new(0.5, -0.9, -1))
end

-- A window like the banner's (a ViewportFrame) draws no words, so a ticket
-- award would show an empty face where it says how many tickets: here it
-- gets a star, like the ticket icon's, in the ticket's ink. Each of its five
-- points is two wedges, back to back from the middle of the star.
local function starOnTicket(model: Model)
	local face, ink = model:FindFirstChild("Face"), model:FindFirstChild("Tear")
	if not (face and ink and face:IsA("BasePart") and ink:IsA("BasePart")) then
		return -- not a ticket
	end
	for point = 0, 4 do
		local toPoint = face.CFrame * CFrame.Angles(0, 0, math.rad(72 * point))
		for _, side in { -1, 1 } do
			local half = Instance.new("WedgePart")
			half.Name = "Star"
			half.Size = Vector3.new(face.Size.Z + 0.1, STAR, STAR / 2)
			half.CFrame = toPoint
				* CFrame.new(side * STAR / 4, STAR / 2, 0)
				* CFrame.Angles(0, math.rad(-90 * side), 0)
			half.Color = ink.Color
			half.Material = Enum.Material.SmoothPlastic
			half.Anchored = true
			half.Parent = model
		end
	end
end

-- Shows one award won, then the next waiting (if any).
local function present(entry: Entry)
	showing = entry
	local view = banner or build()
	banner = view
	local def = entry.def
	view.name.Text = def.name
	view.line.Text = def.wonFor or ""
	view.count.Text = `{numberOf[def.id] or total} of {total} awards`
	local model = BuildItems.create(def, nil, nil, true)
	starOnTicket(model)
	model:PivotTo(CFrame.identity)
	model.Parent = view.viewport
	local size = model:GetExtentsSize()

	fit(view) -- the goal chip may have come or gone since
	aim(view, size, 0)
	view.root.Visible = true
	view.root.GroupTransparency = 1
	local animate = moving()
	view.scale.Scale = if animate then 0.6 else 1
	Kit.tween(view.root, "fade", Theme.Tweens.appear, { GroupTransparency = 0 })
	if animate then
		Kit.tween(view.scale, "scale", Theme.Tweens.open, { Scale = 1 })
		Kit.lightUp(view.sign)
	end
	SoundBank.playCue(Audio.star.cheer) -- applause, as an award deserves
	local started = os.clock()
	shownAt = started
	local connection: RBXScriptConnection? = nil
	if animate then
		connection = RunService.Heartbeat:Connect(function()
			local turn = math.sin((os.clock() - started) / SWING_SECONDS * 2 * math.pi)
			aim(view, size, SWING * turn)
		end)
	end

	local closed = false
	local function shut()
		if closed then
			return
		end
		closed = true
		closeNow = nil
		if moving() then
			Kit.tween(view.scale, "scale", Theme.Tweens.close, { Scale = Theme.CLOSE_TO })
		end
		local out = Kit.tween(view.root, "fade", Theme.Tweens.close, { GroupTransparency = 1 })
		out.Completed:Wait()
		if connection then
			connection:Disconnect()
		end
		view.root.Visible = false
		model:Destroy()
		showing = nil
		ToastController.setTopOffset(0, "award")
	end
	closeNow = shut
	task.delay(SHOW_SECONDS, shut)
end

-- Looks whether the next award won can show: not before the goal's own
-- cheer, not while something else has the screen or a toast is up (they
-- come in the same place), one at a time.
local function step()
	if showing and BuildController.isOpen() then
		close() -- the player went to build: it is in the way
		return
	end
	local entry = queue[1]
	if showing or entry == nil then
		return
	end
	if GoalController.cheersLater(entry.goal) then
		entry.at = os.clock() -- goals done together: the chip is not at this one yet
	end
	local waited = os.clock() - entry.at
	if waited < AFTER_GOAL_SECONDS then
		return
	end
	if waited > FORGET_SECONDS or BuildController.hasItem(entry.def.id) then
		table.remove(queue, 1)
		return
	end
	if busy() then
		toastsSince = nil
		return
	end
	if ToastController.showing() then
		local since = toastsSince or os.clock()
		toastsSince = since
		if os.clock() - since < TOAST_SECONDS then
			return
		end
	end
	toastsSince = nil
	table.remove(queue, 1)
	present(entry)
end

local function onGoalDone(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local id = (payload :: { [string]: unknown }).id
	local goal = if type(id) == "string" then GoalChain.byId[id] else nil
	local award = if goal then goal.award else nil
	local def = if award then BuildCatalog.byId[award] else nil
	if goal and def then
		table.insert(queue, { goal = goal.id, def = def, at = os.clock() })
	end
end

function AwardController.init() end

function AwardController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoalDone")
	assert(remote:IsA("RemoteEvent"), "GoalDone must be a RemoteEvent")
	remote.OnClientEvent:Connect(onGoalDone)
	Panels.onChanged(function(open: string?)
		local entry = showing
		if open == nil or entry == nil or closeNow == nil then
			return
		end
		if os.clock() - shownAt < READ_SECONDS then
			table.insert(queue, 1, entry) -- (step shows it once the menu is closed)
		end
		close()
	end)
	task.spawn(function()
		while true do
			local ok, problem = pcall(step :: () -> any)
			if not ok then
				warn(`[Award] banner step failed: {problem}`)
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return AwardController
