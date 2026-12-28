--!strict
-- StaffController: your staff as people you can walk up to (D-101,
-- docs/36-STAFF.md). In his playtest of 2026-12-27 Andres had a cashier and
-- found "not like a menu to see her name or to upgrade her": the menu was
-- there, but nothing in the cinema led to it. Now every worker has their
-- name over their head (sizes and rules: Logic/StaffTag), and on yours:
--
--   * a tap or a click, on the name or on the worker, opens their card in
--     the Staff menu (HudController.openStaff);
--   * close to them the name grows a green TRAIN button, with its key on it
--     (F, or Y on a gamepad): a ProximityPrompt drawn our own way, so it
--     never lies on top of the counter's "E Sell ticket";
--   * a green arrow says you can afford to train them. When they can't keep
--     up either, they say so now and then: "7 in line! Train me!"
--     (Logic/StaffTalk);
--   * a thin bar fills once per job, so you see how fast they work;
--   * someone you just hired says hello under a gold arrow until you tap
--     them. If they are out of sight, the arrow points at the STAFF button.
--
-- Everyone's staff smile; yours look worried while they can't keep up.
--
-- A name folds to a round pin with the job's icon while it would sit on a
-- film you can see, and opens again once it is clear (Logic/TagCover,
-- StaffTag.shape). From behind the Cleaner, "CLEANER Lv 1" sat on the film
-- title (playtest 2026-12-24, finding 5). Close to one of yours, or while
-- they have something to say, the name stays: at the starter's booth the
-- screen is right behind the Cashier (PR 114's Studio test). While you watch
-- a film in its room the pins go too. In build mode every name is gone: one
-- thing at a time. Where the top bar or the NEXT GOAL box covers one of
-- yours, it hangs under their chin instead (StaffTag.Place), and the counter's
-- own key ("Sell ticket") makes way for it (StaffTag.keyDown).
--
-- Display only: the server puts who a worker is on their model (Staff.luau),
-- and training is the Staff menu's request, checked by the server.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Economy = require(Logic:WaitForChild("Economy"))
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local StaffOutfit = require(Shared:WaitForChild("StaffOutfit"))
local StaffTag = require(Logic:WaitForChild("StaffTag"))
local StaffTalk = require(Logic:WaitForChild("StaffTalk"))
local StaffTeam = require(Logic:WaitForChild("StaffTeam"))
local StaffWork = require(Logic:WaitForChild("StaffWork"))
local TagCover = require(Logic:WaitForChild("TagCover"))

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local CinemaLightController = require(Controllers:WaitForChild("CinemaLightController"))
local GoalController = require(Controllers:WaitForChild("GoalController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local TAG = "StaffWorker" -- Staff.luau tags every worker's model, and says who they are in these:
local ID_ATTRIBUTE = "StaffId"
local OWNER_ATTRIBUTE = "StaffOwner"
local LEVEL_ATTRIBUTE = "StaffLevel"
local LIFT_ATTRIBUTE = "StaffTagLift"
local SCREEN_TAG = "CinemaScreen" -- Shows.luau tags every screen model
local PICTURE_NAME = "Screen" -- a screen model's picture part: the film shows on its front (ShowController)
local COUNTER_ROLES: { [string]: StaffTeam.Role } = { ticket = "Cashier", snack = "SnackWorker" } -- by ServiceFx kind
local COUNTER_TAGS: { [string]: StaffTeam.Role } = { TicketCounter = "Cashier", SnackCounter = "SnackWorker" } -- by a counter part's tag

local FOLDER_NAME = "StaffTags" -- in PlayerGui: a BillboardGui takes taps only there
local UPDATE_SECONDS = 0.25 -- how often the names are read again
local COVER_SECONDS = 0.1 -- how often they are checked against the pictures
local SIGHT_STEPS = 12 -- see-through things and guests in a row that a look passes (inSight)
local SIGHT_SHORT = 0.5 -- studs before its point where a look ends: what you look at is no wall itself
local WAIT_SECONDS = 10 -- for a streamed-in worker's parts
local NEAR_STUDS = 10 -- this close to a worker their name grows a TRAIN button
local TRAIN_KEY = Enum.KeyCode.F -- (E is the counters' and the trash's)
local TRAIN_BUTTON = Enum.KeyCode.ButtonY
local CLEANED_STUDS = 10 -- a seat cleaned this close to your cleaner was theirs
local HELLO_SECONDS = 12 -- how long someone new waves at you, while you could see it
local CLICK_SIZE = Vector3.new(5, 6.6, 3.4) -- the clear box that takes your clicks: round the body, hat and all
local CLICK_AT = CFrame.new(0, 0.3, 0) -- its middle, from the root's
local STAFF_MENU = "Staff" -- HudController's rail button
local KEY_HEIGHT = 72 -- px: Roblox's own key on a prompt

local GOLD_HEX = Theme.Colors.gold:ToHex()

-- What only your own staff have.
type Own = {
	tap: TextButton,
	train: TextButton,
	key: Frame,
	keyText: TextLabel,
	up: Frame,
	bar: Frame,
	fill: Frame,
	talk: Frame,
	talkText: TextLabel,
	arrow: GuiObject,
	prompt: ProximityPrompt,
	click: ClickDetector,
	box: Part, -- round their body: what a click lands on
	outline: Highlight?, -- while the mouse is over them
	near: boolean, -- you are close: TRAIN shows
	working: boolean, -- their next job is on its way: the bar shows
	keyed: boolean, -- with its key on it (not on a touch screen)
	doneAt: number?, -- when their last job was done (os.clock)
	trouble: StaffTag.Trouble?, -- they can't keep up, and you can afford to train them
	stop: StaffTalk.Stop?, -- what stops the booth now
	asked: string?, -- what they say about it now
	greeting: boolean, -- they say hello under the gold arrow
	bouncing: boolean,
}

type Worker = {
	model: Model,
	head: BasePart,
	id: string, -- their Config.Upgrades id
	role: StaffTeam.Role,
	name: string,
	gui: BillboardGui,
	body: Frame,
	pill: Frame,
	icon: GuiObject,
	label: TextLabel,
	own: Own?,
	top: StaffTag.Part, -- the part farthest from the pill that shows now (StaffTag.box)
	wide: boolean,
	shape: StaffTag.Shape,
	covered: boolean, -- a film is behind it now
	clear: TagCover.Clocks, -- since when a covered one is clear of it
	place: StaffTag.Place,
	freeSince: number?, -- the same for one under the chin: when its place over the head was first free
	lift: number, -- studs from the middle of the head up to it, over the head
	inView: boolean, -- on this screen now, and close enough to show
	reach: number, -- studs: how far it shows
}

local player = Players.LocalPlayer

local StaffController = {}

local workers: { [Model]: Worker } = {}
local keys: { [ProximityPrompt]: StaffTeam.Role } = {} -- your counters' prompts that show now, and who works there
local owned: { [string]: number } = {} -- your levels as last seen, by upgrade id
local greet: { [string]: number? } = {} -- someone just hired -> seconds of hello left
local pointing = false -- at the STAFF button
local folder: Folder? = nil

-- The names' folder in PlayerGui (made again if it went).
local function tagFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = player:WaitForChild("PlayerGui")
	folder = made
	return made
end

local function numberAttribute(instance: Instance, name: string): number?
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

local function attributeOf(name: string): unknown
	return player:GetAttribute(name)
end

local function ownLevel(id: string): number
	return numberAttribute(player, `Upgrade_{id}`) or 0
end

local function getCash(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	return if value and value:IsA("NumberValue") then value.Value else 0
end

local function touching(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- DRAWING ------------------------------------------------------------------------

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- Puts `object` in a slot of the tag: `x` and `width` as shares of its width.
local function put(object: GuiObject, slot: StaffTag.Slot, x: number, width: number)
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromScale(x, slot.y)
	object.Size = UDim2.fromScale(width, slot.h)
end

local PILL_SHARE = 1 / StaffTag.WIDE -- the pill's share of the tag's width
local HIGH_SHARE = StaffTag.MAX.h / StaffTag.MAX.w * PILL_SHARE -- the pill's height as a share of the tag's width
local BEFORE_CHEST = 2 -- studs toward the camera from the middle of the head, under the chin
local KEY_SHARE = 0.62 -- the key's side, in pill heights

local BAR_SHARE = PILL_SHARE * 0.7
local SLOT_HEIGHT = StaffTag.slot("pill", "over").h -- the pill's height as a share of the tag's
local ARROW = StaffTag.slot("arrow", "over")

-- The name in the middle; close to one of yours it moves to the left and
-- the pill grows to hold TRAIN beside it. Folded, only the icon in its ring.
-- What they say and the bar are over and under it, or both under it while it
-- hangs under their chin.
local function layout(worker: Worker)
	local own = worker.own
	local place: StaffTag.Place = worker.place
	local slot = StaffTag.slot("pill", place)
	local pin = worker.shape == "pin"
	if own then
		put(own.talk, StaffTag.slot("talk", place), 0, 1)
		put(own.bar, StaffTag.slot("bar", place), (1 - BAR_SHARE) / 2, BAR_SHARE)
		own.train.Position = UDim2.fromScale(PILL_SHARE + 0.005, slot.y + slot.h * 0.09)
		own.key.Position = UDim2.fromScale(1, slot.y)
	end
	worker.label.Visible = not pin
	worker.pill.SizeConstraint = if pin
		then Enum.SizeConstraint.RelativeYY
		else Enum.SizeConstraint.RelativeXY
	if pin then
		local top, bottom = StaffTag.span(place, "pill", true)
		worker.pill.AnchorPoint = Vector2.new(0.5, 0)
		worker.pill.Position = UDim2.fromScale(0.5, top)
		worker.pill.Size = UDim2.fromScale(bottom - top, bottom - top)
		worker.icon.Position = UDim2.fromScale(0.5, (top + bottom) / 2)
		if own then
			own.up.Position =
				UDim2.fromScale(0.5 + HIGH_SHARE * StaffTag.PIN * 0.45, bottom - (bottom - top) * 0.1)
		end
		return
	end
	local train = own ~= nil and own.train.Visible
	local left = if train then 0 else (1 - PILL_SHARE) / 2
	put(worker.pill, slot, left, if train then 1 else PILL_SHARE)
	-- The icon over the pill's left end, a little bigger than the pill.
	worker.icon.Position = UDim2.fromScale(left + PILL_SHARE * 0.09, slot.y + slot.h / 2)
	-- The green arrow takes the right end while it shows.
	local arrow = own ~= nil and own.up.Visible
	local right = if arrow then 0.8 else 0.94
	worker.label.Position = UDim2.fromScale(left + PILL_SHARE * 0.21, slot.y + slot.h * 0.12)
	worker.label.Size = UDim2.fromScale(PILL_SHARE * (right - 0.21), slot.h * 0.78)
	if own then
		own.up.Position = UDim2.fromScale(left + PILL_SHARE * 0.9, slot.y + slot.h / 2)
	end
end

-- Stands the tag over the hat, or hangs it under the chin: there it is
-- before their chest, and in front of everything while you need it, because
-- your own avatar is often between the camera and them.
local function stand(worker: Worker)
	local gui, body, own = worker.gui, worker.body, worker.own
	local over = worker.place == "over"
	gui.StudsOffsetWorldSpace = Vector3.new(0, if over then worker.lift else -StaffTag.UNDER_HEAD, 0)
	gui.StudsOffset = Vector3.new(0, 0, if over then 0 else BEFORE_CHEST)
	gui.SizeOffset = Vector2.new(0, if over then 0.5 else -0.5)
	gui.AlwaysOnTop = not over and own ~= nil and (own.near or own.talk.Visible)
	body.AnchorPoint = Vector2.new(0.5, if over then 1 else 0)
	body.Position =
		UDim2.new(0.5, 0, if over then 1 else 0, if over then -StaffTag.PAD / 2 else StaffTag.PAD / 2)
end

local function makePill(body: Frame, id: string, mine: boolean): (Frame, GuiObject, TextLabel)
	-- The Marquee Night pill (D-035): dark purple, a gold ring on yours, a
	-- lilac one on other players' staff.
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	local ring = Kit.surface(pill, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 2)
	ring.Color = if mine then Theme.Colors.gold else Theme.Colors.textDim
	pill.Parent = body
	local icon = Kit.icon(body, IconAtlas.UPGRADES[id] or IconAtlas.FALLBACK, {
		size = UDim2.fromScale(SLOT_HEIGHT * 1.15, SLOT_HEIGHT * 1.15),
		anchor = Vector2.new(0.5, 0.5),
	})
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.ZIndex = 3
	local label = Kit.label(body, {
		name = "Who",
		minText = 8,
		maxText = 22,
		rich = true,
		stroke = true,
	})
	label.ZIndex = 3
	return pill, icon, label
end

-- A white bubble with what they say.
local function makeTalk(body: Frame): (Frame, TextLabel)
	local talk = Instance.new("Frame")
	talk.Name = "Talk"
	Kit.surface(talk, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0.45, 0), 2)
	talk.Visible = false
	talk.ZIndex = 2
	talk.Parent = body
	local text = Kit.label(talk, {
		name = "Text",
		size = UDim2.fromScale(0.92, 0.74),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Cards.busy,
		minText = 8,
		maxText = 20,
	})
	text.ZIndex = 3
	return talk, text
end

-- The bar under the name: it fills once per job.
local function makeBar(body: Frame): (Frame, Frame)
	local bar = Instance.new("Frame")
	bar.Name = "Work"
	bar.BackgroundColor3 = Theme.Colors.ink
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	Kit.corner(bar, UDim.new(0.5, 0))
	bar.Visible = false
	bar.Parent = body
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Kit.gradient(fill, Theme.Buttons.go.top, Theme.Buttons.go.bottom)
	Kit.corner(fill, UDim.new(0.5, 0))
	fill.Parent = bar
	return bar, fill
end

-- A green spot with a gold arrow up: you can afford their next level.
local function makeUp(body: Frame): Frame
	local up = Instance.new("Frame")
	up.Name = "CanTrain"
	up.AnchorPoint = Vector2.new(0.5, 0.5)
	up.SizeConstraint = Enum.SizeConstraint.RelativeYY
	up.Size = UDim2.fromScale(SLOT_HEIGHT * 0.74, SLOT_HEIGHT * 0.74)
	Kit.surface(up, Theme.Buttons.go.top, Theme.Buttons.go.bottom, UDim.new(0.5, 0), 1.5)
	up.Visible = false
	up.ZIndex = 3
	up.Parent = body
	local arrow = Kit.icon(up, "arrow", {
		size = UDim2.fromScale(0.82, 0.82),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		rotation = 180, -- drawn pointing down
	})
	arrow.ZIndex = 4
	return up
end

-- TRAIN, inside the pill's right end, with its key on the corner.
local function makeTrain(body: Frame): (TextButton, Frame, TextLabel)
	local train = Kit.button(body, { name = "Train", text = "Train", style = "go", maxText = 22 })
	train.Size = UDim2.fromScale(1 - PILL_SHARE - 0.02, SLOT_HEIGHT * 0.82)
	train.Selectable = false -- a gamepad has its own button for it
	train.Visible = false
	train.ZIndex = 3
	local key = Instance.new("Frame")
	key.Name = "Key"
	key.AnchorPoint = Vector2.new(0.6, 0.45)
	key.SizeConstraint = Enum.SizeConstraint.RelativeYY
	key.Size = UDim2.fromScale(SLOT_HEIGHT * KEY_SHARE, SLOT_HEIGHT * KEY_SHARE)
	Kit.surface(key, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0.25, 0), 1.5)
	key.Visible = false
	key.ZIndex = 6
	key.Parent = body
	local keyText = Kit.label(key, {
		name = "Text",
		size = UDim2.fromScale(0.8, 0.8),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		minText = 8,
		maxText = 18,
		font = "title",
	})
	keyText.ZIndex = 7
	return train, key, keyText
end

-- Their card in the Staff menu, from a tap, a click or the key.
local function openCard(worker: Worker)
	if BuildController.isOpen() then
		return
	end
	greet[worker.id] = nil -- they found it
	Kit.pop(worker.body, 1.1)
	SoundBank.playClick(Audio.ui.tap)
	HudController.openStaff(worker.id)
end

-- Whether you can see `point` from `eye`: no wall between them. What you see
-- through (glass, an item's clear Hitbox) and what moves (a guest) is no
-- wall, and `sight` skips it from then on.
local function inSight(eye: Vector3, point: Vector3, sight: RaycastParams): boolean
	local way = point - eye
	way -= way.Unit * SIGHT_SHORT
	for _ = 1, SIGHT_STEPS do
		local hit = Workspace:Raycast(eye, way, sight)
		if hit == nil then
			return true
		end
		local part = hit.Instance
		if part.Anchored and math.max(part.Transparency, part.LocalTransparencyModifier) < 0.5 then
			return false
		end
		sight:AddToFilter(part)
	end
	return true
end

local function newSight(): RaycastParams
	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude
	return sight
end

-- Yours along a ray from the camera, if you can see them there. A guest in
-- between doesn't count: in a full cinema they walk past your staff all day,
-- and every fourth click landed on one (PR 114's Studio test).
local function workerAlong(ray: Ray): Worker?
	local boxes: { Instance } = {}
	for _, worker in workers do
		if worker.own then
			table.insert(boxes, worker.own.box)
		end
	end
	if #boxes == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = boxes
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * StaffTag.OWN_DISTANCE, params)
	if hit == nil or not inSight(ray.Origin, hit.Position, newSight()) then
		return nil
	end
	for _, worker in workers do
		if worker.own and worker.own.box == hit.Instance then
			return worker
		end
	end
	return nil
end

-- Yours under the mouse.
local function workerAtMouse(): Worker?
	local camera = Workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	return if camera then workerAlong(camera:ViewportPointToRay(mouse.X, mouse.Y)) else nil
end

-- A gold outline round the worker while the mouse is on them or their name.
local function hover(worker: Worker, on: boolean)
	local own = worker.own
	if own == nil then
		return
	end
	local wanted = on and not touching() and not BuildController.isOpen()
	local current = own.outline
	if current and not wanted then
		current:Destroy()
		own.outline = nil
	elseif wanted and current == nil then
		local outline = Instance.new("Highlight")
		outline.FillTransparency = 1
		outline.OutlineColor = Theme.Colors.gold
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.Parent = worker.model
		own.outline = outline
	end
end

-- Whether the mouse is on them still: on their name, or on their body.
-- Roblox stops telling while a menu or a button is under the mouse, so an
-- outline stayed on for good: asked while one shows.
local function pointedAt(worker: Worker, own: Own): boolean
	if Panels.current() ~= nil then
		return false
	elseif worker.gui.Enabled and own.tap.GuiState ~= Enum.GuiState.Idle then
		return true
	end
	return workerAtMouse() == worker
end

local function makeOwn(body: Frame, model: Model, root: BasePart): Own
	local train, key, keyText = makeTrain(body)
	local bar, fill = makeBar(body)
	local talk, talkText = makeTalk(body)
	local up = makeUp(body)
	local arrow = Kit.icon(body, "arrow", { name = "Here", anchor = Vector2.new(0.5, 0) })
	arrow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	arrow.Size = UDim2.fromScale(ARROW.h, ARROW.h)
	arrow.Position = UDim2.fromScale(0.5, ARROW.y)
	arrow.Visible = false
	-- One clear button over the name and what they say (update sizes it).
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.AutoButtonColor = false
	tap.Selectable = false -- a gamepad's selection stays on the menus
	tap.AnchorPoint = Vector2.new(0.5, 1)
	tap.ZIndex = 10
	tap.Parent = body

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Train"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- the name draws it (TRAIN)
	prompt.KeyboardKeyCode = TRAIN_KEY
	prompt.GamepadKeyCode = TRAIN_BUTTON
	prompt.MaxActivationDistance = NEAR_STUDS
	prompt.RequiresLineOfSight = false -- they stand behind a counter
	prompt.ActionText = "Train"
	prompt.Parent = root
	-- One clear box round the whole body takes the mouse and the finger
	-- (workerAlong). The ClickDetector on it only gives the hand cursor and says
	-- when the mouse comes: its own clicks got lost whenever the body swayed
	-- or a guest walked by between press and release (PR 114's Studio test).
	local box = Instance.new("Part")
	box.Name = "Click"
	box.Size = CLICK_SIZE
	box.Transparency = 1
	box.CanCollide = false
	box.CanTouch = false
	box.CastShadow = false
	box.Massless = true
	box.CFrame = root.CFrame * CLICK_AT
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = box
	weld.C0 = CLICK_AT
	weld.Parent = box
	box.Parent = model
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = StaffTag.OWN_DISTANCE
	click.Parent = model
	return {
		tap = tap,
		train = train,
		key = key,
		keyText = keyText,
		up = up,
		bar = bar,
		fill = fill,
		talk = talk,
		talkText = talkText,
		arrow = arrow,
		prompt = prompt,
		click = click,
		box = box,
		outline = nil,
		near = false,
		working = false,
		keyed = false,
		doneAt = nil,
		trouble = nil,
		stop = nil,
		asked = nil,
		greeting = false,
		bouncing = false,
	}
end

local function makeWorker(model: Model, head: BasePart, root: BasePart, member: StaffTeam.Member): Worker
	local owner = numberAttribute(model, OWNER_ATTRIBUTE) or 0
	local mine = owner == player.UserId
	local person = StaffTeam.person(owner, member.id)

	local gui = Instance.new("BillboardGui")
	gui.Name = `{member.id}Tag`
	gui.Adornee = head
	local studs, px, most = StaffTag.STUDS, StaffTag.PIXELS, StaffTag.MAX
	local wide, tall = StaffTag.WIDE, StaffTag.TALL
	gui.Size =
		UDim2.new(studs.w * wide, px.w * wide + StaffTag.PAD, studs.h * tall, px.h * tall + StaffTag.PAD)
	local reach = if mine then StaffTag.OWN_DISTANCE else StaffTag.DISTANCE
	gui.MaxDistance = reach
	gui.LightInfluence = 0 -- readable in a dark cinema
	gui.ResetOnSpawn = false
	gui.Active = mine -- a tap opens their card instead of going through to the world
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -StaffTag.PAD, 1, -StaffTag.PAD)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(most.w * wide, most.h * tall)
	limit.Parent = body
	body.Parent = gui

	local pill, icon, label = makePill(body, member.id, mine)
	local worker: Worker = {
		model = model,
		head = head,
		id = member.id,
		role = member.role,
		name = if person then person.name else member.id,
		gui = gui,
		body = body,
		pill = pill,
		icon = icon,
		label = label,
		own = if mine then makeOwn(body, model, root) else nil,
		top = "pill",
		wide = false,
		shape = "whole",
		covered = false,
		clear = {},
		place = "over",
		freeSince = nil,
		lift = StaffTag.OVER_HEAD,
		inView = false,
		reach = reach,
	}
	layout(worker)
	stand(worker)
	local own = worker.own
	if own then
		own.tap.Activated:Connect(function()
			Kit.press(own.train)
			openCard(worker)
		end)
		for _, over in { own.click.MouseHoverEnter, own.tap.MouseEnter } :: { RBXScriptSignal } do
			over:Connect(function()
				hover(worker, true)
			end)
		end
		for _, away in { own.click.MouseHoverLeave, own.tap.MouseLeave } :: { RBXScriptSignal } do
			away:Connect(function()
				hover(worker, pointedAt(worker, own)) -- (a guest walked in between)
			end)
		end
		own.prompt.PromptShown:Connect(function(input: Enum.ProximityPromptInputType)
			own.near = true
			own.keyed = input ~= Enum.ProximityPromptInputType.Touch
			setText(own.keyText, if input == Enum.ProximityPromptInputType.Gamepad then "Y" else "F")
		end)
		own.prompt.PromptHidden:Connect(function()
			own.near = false
		end)
		own.prompt.Triggered:Connect(function()
			openCard(worker)
		end)
	end
	gui.Parent = tagFolder() -- on this client only
	return worker
end

-- READING ------------------------------------------------------------------------

-- The green spot and the gold arrow move only while they have something to say.
local function bounce(own: Own, on: boolean)
	if own.bouncing == on then
		return
	end
	own.bouncing = on
	local arrow = own.arrow
	if on and not GuiService.ReducedMotionEnabled then
		arrow.Position = UDim2.fromScale(0.5, ARROW.y)
		Kit.tween(
			arrow,
			"bob",
			Theme.Tweens.bob,
			{ Position = UDim2.fromScale(0.5, ARROW.y - ARROW.h * 0.16) }
		)
	else
		Kit.forget(arrow)
	end
end

-- Draws one of yours. Returns how they feel about it.
local function drawOwn(worker: Worker, own: Own, level: number, cash: number, now: number): StaffOutfit.Mood
	local def = Config.Upgrades[worker.id]
	local role = worker.role
	local rate = StaffWork.rate(def, level)
	local waiting = numberAttribute(player, StaffTalk.COUNTS[role] or "") or 0
	local stop = StaffTalk.stop(own.stop, StaffTalk.reason(attributeOf), now)
	own.stop = stop
	local why = if stop then stop.why else nil
	local price = Economy.upgradeCost(level, def)
	local badge = StaffTag.badge(price, cash, StaffTalk.behind(role, waiting, rate, why))
	own.trouble = StaffTag.trouble(own.trouble, badge == "urgent", now)

	local said: string? = nil
	if own.greeting then
		said = StaffTalk.hello(worker.name, touching())
	elseif StaffTag.speaks(own.trouble, now) then
		-- When the line gets shorter meanwhile they repeat themselves: a calm
		-- "3 in line" in the same red would only confuse.
		local line = StaffTalk.line(role, waiting, rate, price == nil, true, why)
		said = if line and line.mood == "busy" then line.text else own.asked
	end
	own.asked = if own.greeting then nil else said
	local talks = said ~= nil
	if said then
		setText(own.talkText, said)
		own.talkText.TextColor3 = if own.greeting then Theme.Colors.ink else Theme.Cards.busy
	end
	if talks and not own.talk.Visible then
		Kit.pop(own.talk, 1.15)
	end
	own.talk.Visible = talks
	local pointed = own.greeting and worker.place == "over"
	own.arrow.Visible = pointed
	bounce(own, pointed)

	local train = own.near and price ~= nil
	local moved = own.train.Visible ~= train
	own.train.Visible = train
	own.key.Visible = train and own.keyed
	if train then
		Kit.styleButton(own.train, if badge then "go" else "plain")
	end
	local arrow = badge ~= nil and not train -- TRAIN says it already
	moved = moved or own.up.Visible ~= arrow
	own.up.Visible = arrow
	if moved then
		layout(worker)
		Kit.pop(worker.pill, 1.06)
	end

	own.working = StaffTag.working(if own.doneAt then now - own.doneAt else nil, rate, waiting)

	worker.wide = talks or train
	worker.top = if own.greeting then "arrow" elseif talks then "talk" else "pill"
	if own.greeting then
		return "glad"
	end
	return if StaffTalk.mood(role, waiting, rate, why) == "busy" then "sad" else "happy"
end

-- Whole, folded to its pin or gone, from what is behind it now, in its
-- place, and the clear button with it: over what shows, with PAD px round it.
local function reshape(worker: Worker)
	local own = worker.own
	stand(worker)
	local greeting = own ~= nil and own.greeting
	local wanted = own ~= nil and (own.near or own.talk.Visible)
	local shape: StaffTag.Shape =
		StaffTag.shape(worker.covered, CinemaLightController.isWatching(), wanted, greeting)
	if shape ~= worker.shape then
		worker.shape = shape
		layout(worker)
	end
	if own then
		local pin = shape == "pin"
		own.bar.Visible = own.working and not pin
		local top, bottom = StaffTag.span(worker.place, worker.top, pin)
		own.tap.Position = UDim2.new(0.5, 0, bottom, StaffTag.PAD / 2)
		own.tap.Size = UDim2.new(
			if pin then HIGH_SHARE * StaffTag.PIN elseif worker.wide then 1 else PILL_SHARE,
			StaffTag.PAD,
			bottom - top,
			StaffTag.PAD
		)
	end
	worker.gui.Enabled = shape ~= "gone"
		and not BuildController.isOpen()
		and (own ~= nil or not PlayerSettings.hidden(worker.model))
end

local function drop(model: Model)
	local worker = workers[model]
	if worker == nil then
		return
	end
	workers[model] = nil
	local own = worker.own
	if own then
		hover(worker, false)
		Kit.forget(own.arrow)
		Kit.forget(own.fill)
		own.prompt:Destroy()
		own.click:Destroy()
		own.box:Destroy()
	end
	worker.gui:Destroy()
end

-- Whether someone new could catch your eye now: no menu, no build mode and
-- no new-player guide in the way.
local function canGreet(): boolean
	return not BuildController.isOpen() and Panels.current() == nil and not TutorialController.isRunning()
end

-- Someone you just hired says hello for HELLO_SECONDS, or until you tap
-- them. While they are out of sight, the arrow is on the STAFF button.
local function greetNew(dt: number)
	local id = next(greet)
	local free = canGreet()
	local newcomer: Worker? = nil
	for _, worker in workers do
		local own = worker.own
		if own then
			own.greeting = free and worker.id == id
			if own.greeting then
				newcomer = worker
			end
		end
	end
	if id ~= nil and free then
		local left = (greet[id] or 0) - dt
		greet[id] = if left > 0 then left else nil
	end
	local wanted = id ~= nil and free and not (newcomer ~= nil and newcomer.inView)
	if wanted ~= pointing then
		pointing = wanted
		if wanted then
			HudController.point(STAFF_MENU)
		elseif not TutorialController.isRunning() then
			HudController.point(nil) -- (the guide has its own say on that arrow)
		end
	end
end

local function update(dt: number)
	local now = os.clock()
	local building = BuildController.isOpen()
	local cash = getCash()
	greetNew(dt)
	for model, worker in workers do
		if not model:IsDescendantOf(Workspace) or worker.head.Parent == nil then
			drop(model)
			continue
		end
		local own = worker.own
		local level = if own then ownLevel(worker.id) else numberAttribute(model, LEVEL_ATTRIBUTE) or 0
		local text = worker.name
		if level > 0 then
			text ..= ` <font color="#{GOLD_HEX}">Lv {level}</font>`
		end
		setText(worker.label, text)
		worker.lift = StaffTag.lift(numberAttribute(model, LIFT_ATTRIBUTE))
		local mood: StaffOutfit.Mood = "happy"
		if own then
			mood = drawOwn(worker, own, level, cash, now)
			own.click.MaxActivationDistance = if building then 0 else worker.reach
			own.box.CanQuery = not building
			if own.outline and (building or not pointedAt(worker, own)) then
				hover(worker, false)
			end
		end
		StaffOutfit.face(model, mood) -- each time: their point at a sale moves the mouth too
		reshape(worker)
	end
end

-- THE FILMS -----------------------------------------------------------------------

-- What a screen's picture covers on this screen, with its front's middle
-- and the way it faces; nil if this camera is behind it.
type Picture = { box: TagCover.Box, centre: Vector3, normal: Vector3, frame: CFrame, size: Vector3 }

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
	return if box then { box = box, centre = centre, normal = normal, frame = frame, size = size } else nil
end

-- Whether you see the film past the pixel (x, y).
local function filmAt(camera: Camera, picture: Picture, look: TagCover.Look, sight: RaycastParams): boolean
	local ray = camera:ViewportPointToRay(look.x, look.y)
	local facing = ray.Direction:Dot(picture.normal)
	if facing >= 0 then
		return false -- looks away from it
	end
	local point = ray.Origin + ray.Direction * ((picture.centre - ray.Origin):Dot(picture.normal) / facing)
	local onIt = picture.frame:PointToObjectSpace(point)
	return math.abs(onIt.X) <= picture.size.X / 2
		and math.abs(onIt.Y) <= picture.size.Y / 2
		and inSight(ray.Origin, point, sight)
end

-- Whether some of a film shows behind the name `over` a worker's head, or
-- within `margin` px of its box.
local function filmBehind(
	camera: Camera,
	pictures: { Picture },
	over: Vector3,
	box: TagCover.Box,
	margin: number,
	sight: RaycastParams
): boolean
	for _, picture in pictures do
		if
			(over - picture.centre):Dot(picture.normal) <= 0 -- the name is behind the screen
			or not TagCover.near(box, picture.box, margin)
		then
			continue
		end
		for _, look in TagCover.looks(box, margin) do
			if filmAt(camera, picture, look, sight) then
				return true
			end
		end
	end
	return false
end

-- What the game's own buttons cover at the top of this screen, in viewport
-- px: the top bar, and the NEXT GOAL box while it shows.
local function hudBoxes(view: Vector2): { TagCover.Box }
	local bar = GuiService:GetGuiInset().Y
	local boxes: { TagCover.Box } = { { x0 = 0, y0 = -math.huge, x1 = view.X, y1 = bar } }
	local goal = GoalController.box()
	if goal then
		table.insert(
			boxes,
			{ x0 = goal.Min.X, y0 = goal.Min.Y + bar, x1 = goal.Max.X, y1 = goal.Max.Y + bar }
		)
	end
	return boxes
end

-- Each name folds while it would sit on a film you can see behind it, and
-- opens again once it has been clear for a moment (Logic/TagCover, reshape).
-- One of yours hangs under their chin while a button is over its place. Also
-- notes which ones are on this screen at all.
local function checkCover(camera: Camera)
	local view = camera.ViewportSize
	local eye = camera.CFrame.Position
	local pictures: { Picture } = {}
	for _, model in CollectionService:GetTagged(SCREEN_TAG) do
		local picture = pictureOf(camera, model, view)
		if picture then
			table.insert(pictures, picture)
		end
	end
	local buttons = hudBoxes(view)
	local atOneStud = view.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local sight = newSight()
	for _, worker in workers do
		worker.inView = false
		local over = worker.head.Position + Vector3.new(0, worker.lift, 0)
		if (over - eye).Magnitude > worker.reach then
			continue -- too far to show anyway: left as it is
		end
		local projected = camera:WorldToViewportPoint(over)
		local point: StaffTag.Point = { x = projected.X, y = projected.Y, z = projected.Z }
		local box = StaffTag.box(point, atOneStud, worker.top, worker.wide)
		if box == nil then
			continue -- behind the camera
		end
		local was = worker.covered
		local margin = TagCover.MARGIN + if was then TagCover.SWAY else 0
		local on = filmBehind(camera, pictures, over, box, margin, sight)
		local by = was
			and not on
			and (
				filmBehind(camera, pictures, over, box, TagCover.CLEAR / 2, sight)
				or filmBehind(camera, pictures, over, box, TagCover.CLEAR, sight)
			)
		local covered = TagCover.folds(was, on, by, worker.clear, os.clock())
		worker.covered = covered
		local moved = covered ~= was
		local own = worker.own
		if own then
			-- The words count, not the gold arrow: it may pass behind a button.
			local words =
				StaffTag.box(point, atOneStud, if own.talk.Visible then "talk" else "pill", worker.wide)
			local hung = worker.place == "under"
			local under, freeSince = TagCover.settle(
				hung,
				words ~= nil and TagCover.hidden(words, buttons, hung, TagCover.HUD_CLEAR),
				worker.freeSince,
				os.clock()
			)
			worker.freeSince = freeSince
			if under ~= hung then
				moved = true
				worker.place = if under then "under" else "over"
				layout(worker)
				Kit.pop(worker.body, 1.06)
			end
		end
		if moved then
			reshape(worker) -- at once
		end
		local face = camera:WorldToViewportPoint(worker.head.Position)
		worker.inView = face.X > 0 and face.X < view.X and face.Y > 0 and face.Y < view.Y
	end
end

-- The key on each counter goes down until the names that hang there are free
-- (StaffTag.keyDown), and back when they are over the hats again.
local function moveKeys(camera: Camera)
	local atOneStud = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	for prompt, role in keys do
		local counter = prompt.Parent
		if counter == nil or not counter:IsA("BasePart") then
			keys[prompt] = nil
			continue
		end
		local middle = camera:WorldToViewportPoint(counter.Position).Y
		local low = -math.huge
		for _, worker in workers do
			local gui = worker.gui
			if worker.own == nil or worker.role ~= role or worker.place == "over" or not gui.Enabled then
				continue
			end
			local from = camera:WorldToViewportPoint(
				worker.head.Position
					+ gui.StudsOffsetWorldSpace
					+ camera.CFrame:VectorToWorldSpace(gui.StudsOffset)
			)
			if from.Z > 0 then
				local hangs = StaffTag.hangs(atOneStud / from.Z, worker.top, worker.shape == "pin")
				low = math.max(low, from.Y + hangs - middle)
			end
		end
		local was = -prompt.UIOffset.Y -- (its Y goes up)
		local down = StaffTag.keyDown(low, KEY_HEIGHT, was)
		if down ~= was then
			prompt.UIOffset = Vector2.new(0, -down)
		end
	end
end

-- THEIR WORK -----------------------------------------------------------------------

-- Yours with job `role` nearest to `position` (nil when none is within
-- `reach` studs).
local function nearestOwn(role: StaffTeam.Role, position: Vector3, reach: number): Worker?
	local best: Worker? = nil
	local least = reach
	for _, worker in workers do
		if worker.own and worker.role == role then
			local away = (worker.head.Position - position).Magnitude
			if away <= least then
				best, least = worker, away
			end
		end
	end
	return best
end

-- They did a job: the bar starts over and fills in the time the next takes.
local function jobDone(worker: Worker?)
	local own = if worker then worker.own else nil
	if worker == nil or own == nil then
		return
	end
	own.doneAt = os.clock()
	local seconds = StaffWork.secondsPerJob(StaffWork.rate(Config.Upgrades[worker.id], ownLevel(worker.id)))
	if seconds == math.huge then
		return
	end
	own.fill.Size = UDim2.fromScale(0, 1)
	Kit.tween(
		own.fill,
		"fill",
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(1, 1) }
	)
end

-- The server's sale and clean effects: actorUserId 0 is staff.
local function onSale(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local counter = data.counter
	local role = COUNTER_ROLES[tostring(data.kind)]
	if
		data.actorUserId == 0
		and role ~= nil
		and typeof(counter) == "Instance"
		and counter:IsA("BasePart")
	then
		jobDone(nearestOwn(role, counter.Position, CLEANED_STUDS))
	end
end

local function onClean(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local position = data.position
	if data.actorUserId == 0 and typeof(position) == "Vector3" then
		jobDone(nearestOwn("Cleaner", position, CLEANED_STUDS))
	end
end

local function remote(name: string): RemoteEvent
	local instance = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	assert(instance:IsA("RemoteEvent"), `{name} must be a RemoteEvent`)
	return instance
end

-- COMING AND GOING -------------------------------------------------------------------

local function add(instance: Instance)
	if not instance:IsA("Model") or workers[instance] then
		return
	end
	local model = instance
	task.spawn(function()
		local id = model:GetAttribute(ID_ATTRIBUTE)
		local member = if type(id) == "string" then StaffTeam.member(id) else nil
		local head = model:WaitForChild("Head", WAIT_SECONDS)
		local root = model:WaitForChild("HumanoidRootPart", WAIT_SECONDS)
		if member == nil or head == nil or not head:IsA("BasePart") then
			return
		end
		if
			root == nil
			or not root:IsA("BasePart")
			or workers[model]
			or not model:IsDescendantOf(Workspace)
			or not CollectionService:HasTag(model, TAG)
		then
			return -- set up already, or gone while its parts arrived
		end
		workers[model] = makeWorker(model, head, root, member)
		update(0)
	end)
end

function StaffController.init() end

function StaffController.start()
	for id in Config.Upgrades do
		owned[id] = numberAttribute(player, `Upgrade_{id}`) or -1 -- -1: the server hasn't said yet
	end
	player.AttributeChanged:Connect(function(attribute: string)
		local id = string.match(attribute, "^Upgrade_(.+)$")
		if id == nil or StaffTeam.member(id) == nil then
			return
		end
		local before, level = owned[id], ownLevel(id)
		owned[id] = level
		if before == 0 and level >= 1 then
			greet[id] = HELLO_SECONDS
		end
	end)

	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			drop(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
	-- A click or a tap on one of yours opens their card.
	UserInputService.InputBegan:Connect(function(input: InputObject, taken: boolean)
		if taken or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local worker = workerAtMouse()
		if worker then
			openCard(worker)
		end
	end)
	UserInputService.TouchTap:Connect(function(fingers: { Vector2 }, taken: boolean)
		local camera = Workspace.CurrentCamera
		if taken or camera == nil or #fingers ~= 1 then
			return
		end
		local at = fingers[1]
		local worker = workerAlong(camera:ScreenPointToRay(at.X, at.Y)) -- (under the top bar)
		if worker then
			openCard(worker)
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		local counter, camera = prompt.Parent, Workspace.CurrentCamera
		for tag, role in COUNTER_TAGS do
			if counter and CollectionService:HasTag(counter, tag) then
				keys[prompt] = role
			end
		end
		if camera and keys[prompt] then
			moveKeys(camera) -- at once: it comes up where it stays
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		keys[prompt] = nil
	end)
	remote("ServiceFx").OnClientEvent:Connect(onSale)
	remote("CleanFx").OnClientEvent:Connect(onClean)
	BuildController.onChanged(function()
		update(0) -- at once: the names go, or come back
	end)

	local sinceUpdate, sinceCover = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		sinceUpdate += dt
		sinceCover += dt
		if sinceCover >= COVER_SECONDS then
			sinceCover = 0
			local camera = Workspace.CurrentCamera
			if camera and next(workers) ~= nil then
				checkCover(camera)
			end
			if camera then
				moveKeys(camera)
			end
		end
		if sinceUpdate >= UPDATE_SECONDS then
			local passed = sinceUpdate
			sinceUpdate = 0
			update(passed)
		end
	end)
end

return StaffController
