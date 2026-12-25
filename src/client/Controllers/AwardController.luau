--!strict
-- AwardController: the YOU WON AN AWARD! banner (Decision D-093, PROPOSED;
-- docs/24-GOALS.md). [Release]
--
-- Nine late goals of the NEXT GOAL chain win an award for the cinema, a
-- golden statue, instead of cash (Logic/GoalChain, `award`). When the
-- server says such a goal is done (the GoalDone remote), a card pops up in
-- the middle of the screen:
--
--   * a gold ribbon: YOU WON AN AWARD!
--   * the award itself in 3D, turning from side to side (Shared/BuildItems;
--     it stands still with Reduced Motion or EFFECTS LOW)
--   * its name, what it is for ("You run 4 screens!") and "3 of 9 awards"
--   * PLACE IT: build mode with the award in hand (free, BuildController)
--     and LATER. Left alone it goes by itself; the award waits in build
--     mode's Decor tab, under Awards.
--
-- It waits a moment after the goal's own cheer (the chip's GOAL DONE!), and
-- while the guide, build mode, a menu, the star banner or the NEW FILM
-- banner has the screen: most of these goals are done in build mode or the
-- Staff menu, where a toast says it at once (GoalController). Awards won
-- together show one after the other. One already on show by then (the
-- player found it first) is not shown.
--
-- Display only: the server decides which awards are won (Systems/Goals) and
-- checks it again when one is placed (Systems/Build).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildItems = require(Shared:WaitForChild("BuildItems"))
local GoalChain = require(Shared:WaitForChild("Logic"):WaitForChild("GoalChain"))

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

local GUI_ORDER = 6 -- with the NEW FILM banner: over the goal chip (4) and the toasts (5)
local AFTER_GOAL_SECONDS = 1.8 -- the chip's GOAL DONE! goes first
local SHOW_SECONDS = 9 -- long enough to read it and press PLACE IT
local CHECK_SECONDS = 0.25 -- how often a waiting banner looks whether it can show
local FORGET_SECONDS = 600 -- still busy after this long: the toast has said it
-- The award in its window: the camera swings SWING degrees to each side.
local FIELD_OF_VIEW = 30
local ROOM = 1.16 -- the view is this much taller than the award
local SWING = 38
local SWING_SECONDS = 5 -- there and back
local LOOK_DOWN = 12 -- degrees
-- The banner's shape, in its own widths (1 = its width): how tall it is,
-- and where each row starts and how tall it is.
local TALL = 0.98
local CARD_TOP = 0.06 -- the ribbon hangs over the card's top edge
local SIDE = 0.06
local VIEW_TOP = 0.13
local VIEW_TALL = 0.41
local NAME_TOP = 0.55
local NAME_TALL = 0.09
local LINE_TOP = 0.642
local LINE_TALL = 0.06
local COUNT_TOP = 0.706
local COUNT_TALL = 0.05
local BUTTONS_TOP = 0.782
local BUTTONS_TALL = 0.15
local OUTLINE = 4 -- px: the CanvasGroup cuts off what is outside it, so the outlines go inside
local WIDTH_SHARE = 0.36 -- of the screen's width
local HEIGHT_SHARE = 0.76 -- the most of the screen's height it takes
local MIN_WIDTH, MAX_WIDTH = 250, 420 -- px

type Entry = { def: ItemDef, at: number }

type Banner = {
	gui: ScreenGui,
	root: CanvasGroup,
	scale: UIScale,
	viewport: ViewportFrame,
	camera: Camera,
	name: TextLabel,
	line: TextLabel,
	count: TextLabel,
}

local player = Players.LocalPlayer

local AwardController = {}

local queue: { Entry } = {}
local banner: Banner? = nil
local showing: Entry? = nil
local closeNow: (() -> ())? = nil -- takes the banner on the screen away

-- How many awards there are (each has its goal).
local total = 0
for _ in GoalChain.byAward do
	total += 1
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

-- A share of the banner's height from a length in its widths.
local function y(units: number): number
	return units / TALL
end

-- Sizes the banner from the screen and places it: in the middle, but always
-- below the goal chip, whose cheer may still be on (as the NEW FILM banner).
local function fit(view: Banner)
	local size = view.gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local width = math.min(size.X * WIDTH_SHARE, size.Y * HEIGHT_SHARE / TALL, MAX_WIDTH)
	width = math.floor(math.max(width, math.min(MIN_WIDTH, size.X - 2 * Theme.PADDING)))
	local height = math.floor(width * TALL)
	local chipEnds = GoalController.bottom() - view.gui.AbsolutePosition.Y
	local top = math.max((size.Y - height) / 2, chipEnds + Theme.PADDING)
	top = math.min(top, size.Y - height)
	view.root.Size = UDim2.fromOffset(width, height)
	view.root.Position = UDim2.new(0.5, 0, 0, math.floor(top + height / 2))
end

local function row(parent: Instance, name: string, top: number, tall: number, color: Color3): TextLabel
	local label = Kit.label(parent, {
		name = name,
		size = UDim2.fromScale(1 - 2 * SIDE, y(tall)),
		position = UDim2.fromScale(0.5, y(top)),
		anchor = Vector2.new(0.5, 0),
		color = color,
		stroke = true,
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

	-- A night-purple card with a gold ring, like the NEW FILM banner's.
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.new(0, OUTLINE, y(CARD_TOP), 0)
	card.Size = UDim2.new(1, -2 * OUTLINE, 1 - y(CARD_TOP), -OUTLINE)
	local ring =
		Kit.surface(card, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0.07, 0), OUTLINE)
	ring.Color = Theme.Colors.gold
	card.Parent = root

	-- A soft round light behind the award, then the award.
	for _, glow in { { across = 0.5, clear = 0.88 }, { across = 0.34, clear = 0.8 } } do
		local light = Instance.new("Frame")
		light.Name = "Light"
		light.AnchorPoint = Vector2.new(0.5, 0.5)
		light.Position = UDim2.fromScale(0.5, y(VIEW_TOP + VIEW_TALL / 2))
		light.Size = UDim2.fromScale(glow.across, glow.across)
		light.SizeConstraint = Enum.SizeConstraint.RelativeXX
		light.BackgroundColor3 = Theme.Colors.gold
		light.BackgroundTransparency = glow.clear
		light.BorderSizePixel = 0
		Kit.corner(light, UDim.new(0.5, 0))
		light.Parent = root
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "View"
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromScale(SIDE, y(VIEW_TOP))
	viewport.Size = UDim2.fromScale(1 - 2 * SIDE, y(VIEW_TALL))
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
		size = UDim2.fromScale(1 - 2 * SIDE, y(NAME_TALL)),
		position = UDim2.fromScale(0.5, y(NAME_TOP)),
		anchor = Vector2.new(0.5, 0),
		color = Theme.Colors.heading,
		font = "title",
		stroke = true,
		minText = 12,
		maxText = 34,
	})
	name.ZIndex = 2
	local line = row(root, "Line", LINE_TOP, LINE_TALL, Theme.Colors.text)
	local count = row(root, "Count", COUNT_TOP, COUNT_TALL, Theme.Colors.heading)

	local half = (1 - 2 * SIDE - 0.03) / 2
	local later = Kit.button(root, {
		name = "Later",
		text = "LATER",
		style = "plain",
		size = UDim2.fromScale(half, y(BUTTONS_TALL)),
		position = UDim2.fromScale(SIDE, y(BUTTONS_TOP)),
	})
	later.ZIndex = 2
	later.Activated:Connect(close)
	local place = Kit.button(root, {
		name = "Place",
		text = "PLACE IT",
		style = "go",
		size = UDim2.fromScale(half, y(BUTTONS_TALL)),
		position = UDim2.fromScale(1 - SIDE - half, y(BUTTONS_TOP)),
	})
	place.ZIndex = 2
	place.Activated:Connect(function()
		local entry = showing
		if entry then
			close()
			BuildController.openOnAward(entry.def.id)
		end
	end)

	-- The ribbon, over the card's top.
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.new(0.5, 0, 0, OUTLINE)
	ribbon.Size = UDim2.new(0.8, 0, y(0.12), -OUTLINE)
	ribbon.ZIndex = 3
	Kit.surface(ribbon, Theme.Buttons.gold.top, Theme.Buttons.gold.bottom, UDim.new(0.3, 0), OUTLINE)
	ribbon.Parent = root
	local ribbonLabel = Kit.label(ribbon, {
		name = "Label",
		text = "YOU WON AN AWARD!",
		size = UDim2.fromScale(0.9, 0.78),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		font = "title",
		minText = 12,
		maxText = 36,
	})
	ribbonLabel.ZIndex = 3

	local made: Banner = {
		gui = gui,
		root = root,
		scale = scale,
		viewport = viewport,
		camera = camera,
		name = name,
		line = line,
		count = count,
	}
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(made)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	fit(made)
	return made
end

-- Points the camera at an award `height` studs tall from `angle` degrees
-- to the side of its front (-Z), a little from above, the light behind it.
local function aim(view: Banner, height: number, angle: number)
	local far = height * ROOM / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
	local turn = CFrame.Angles(0, math.rad(180 + angle), 0) * CFrame.Angles(math.rad(-LOOK_DOWN), 0, 0)
	local frame = CFrame.new(0, height / 2, 0) * turn * CFrame.new(0, 0, far)
	view.camera.CFrame = frame
	view.viewport.LightDirection = frame:VectorToWorldSpace(Vector3.new(0.5, -0.9, -1))
end

-- How many awards the player has now, by the server's list.
local function wonCount(): number
	local won = player:GetAttribute("AwardsWon")
	return if type(won) == "string" and won ~= "" then #string.split(won, ",") else 0
end

-- Shows one award won, then the next waiting (if any).
local function present(entry: Entry)
	showing = entry
	local view = banner or build()
	banner = view
	local def = entry.def
	view.name.Text = string.upper(def.name)
	view.line.Text = def.wonFor or ""
	view.count.Text = `{math.max(wonCount(), 1)} of {total} awards`
	local model = BuildItems.create(def, nil, nil, true)
	model:PivotTo(CFrame.identity)
	model.Parent = view.viewport
	aim(view, def.height, 0)

	fit(view) -- the goal chip may have come or gone since
	view.root.Visible = true
	view.root.GroupTransparency = 1
	local animate = moving()
	view.scale.Scale = if animate then 0.6 else 1
	Kit.tween(view.root, "fade", Theme.Tweens.slide, { GroupTransparency = 0 })
	if animate then
		Kit.tween(view.scale, "scale", Theme.Tweens.open, { Scale = 1 })
	end
	SoundBank.playCue(Audio.star.cheer) -- applause, as an award deserves
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	if animate then
		connection = RunService.Heartbeat:Connect(function()
			local turn = math.sin((os.clock() - started) / SWING_SECONDS * 2 * math.pi)
			aim(view, def.height, SWING * turn)
		end)
	end

	local closed = false
	local function shut()
		if closed then
			return
		end
		closed = true
		closeNow = nil
		local out = Kit.tween(view.root, "fade", Theme.Tweens.fade, { GroupTransparency = 1 })
		out.Completed:Wait()
		if connection then
			connection:Disconnect()
		end
		view.root.Visible = false
		model:Destroy()
		showing = nil
	end
	closeNow = shut
	task.delay(SHOW_SECONDS, shut)
end

-- Looks whether the next award won can show: not before the goal's own
-- cheer, not while something else has the screen, one at a time.
local function step()
	if showing and BuildController.isOpen() then
		close() -- the player went to build: it is in the way
		return
	end
	local entry = queue[1]
	if showing or entry == nil then
		return
	end
	local waited = os.clock() - entry.at
	if waited < AFTER_GOAL_SECONDS then
		return
	end
	if waited > FORGET_SECONDS or BuildController.hasItem(entry.def.id) then
		table.remove(queue, 1)
		return
	end
	if not busy() then
		table.remove(queue, 1)
		present(entry)
	end
end

local function onGoalDone(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local id = (payload :: { [string]: unknown }).id
	local goal = if type(id) == "string" then GoalChain.byId[id] else nil
	local award = if goal then goal.award else nil
	local def = if award then BuildCatalog.byId[award] else nil
	if def then
		table.insert(queue, { def = def, at = os.clock() })
	end
end

function AwardController.init() end

function AwardController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoalDone")
	assert(remote:IsA("RemoteEvent"), "GoalDone must be a RemoteEvent")
	remote.OnClientEvent:Connect(onGoalDone)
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
