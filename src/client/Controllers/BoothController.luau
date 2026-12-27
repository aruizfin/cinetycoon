--!strict
-- BoothController: the moving parts of the booths and the Grand Entrance on
-- this screen (D-102, docs/40-BOOTHS-AND-FIRST-CINEMA.md). [MVP]
--   Bulbs     every other bulb on a sign lights in turn.
--   Popcorn   corn jumps in the machine at the back of a snack bar near you.
--   Entrance  its board says the cinema's name and the film that is on; its
--             two posters show the films this cinema plays.
-- (What the ticket booth does with a sale is BoothFx.)
--
-- Settings (docs/05-UI.md section 8): Effects: Low keeps every bulb lit and
-- the corn still; Other cinemas: Hide leaves out the popcorn of the others.
--
-- COSMETIC ONLY: it reads the show clock and the picks the server leaves on
-- each screen (Systems/Shows) and the owner's CinemaName, which Roblox's text
-- filter passed (Systems/CinemaNames). Works with StreamingEnabled: tagged
-- parts are looked up again each time.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoothModels = require(Shared:WaitForChild("BoothModels"))
local Config = require(Shared:WaitForChild("Config"))
local FilmReels = require(Shared:WaitForChild("FilmReels"))
local Logic = Shared:WaitForChild("Logic")
local CinemaName = require(Logic:WaitForChild("CinemaName"))
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("PlayerSettings"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId" -- Plots: the owner's UserId, 0 for a free plot
local SCREEN_TAG = "CinemaScreen"

local BULB_SECONDS = 0.45 -- a bulb is lit this long, then as long dim
local BULB_DISTANCE = 160 -- studs from the camera: further off they all stay lit
local BULB_DIM = 0.62 -- how far a dim bulb's colour goes to black
local BLACK = Color3.new(0, 0, 0)

local POP_DISTANCE = 45
local POP_GAP = NumberRange.new(0.12, 0.4) -- seconds between two kernels
local POP_SECONDS = 0.55 -- a kernel is in the air this long
local POP_MAX = 14 -- kernels in the air at once, over all machines
local POP_SIZE = NumberRange.new(0.16, 0.26)
local KERNELS =
	{ Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 214, 120) }

local BOARD_SECONDS = 1
local BOARD_DISTANCE = 230

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

-- A kernel in the air: from `from`, up `rise`, landing `land` away.
type Kernel = { part: Part, box: BasePart, from: Vector3, land: Vector3, rise: number, bornAt: number }

local random = Random.new()
local kernels: { Kernel } = {}
local spare: { Part } = {}

local BoothController = {}

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

-- The tagged parts in the world within `reach` studs of `from` (a model
-- waiting in ReplicatedStorage is tagged too).
local function near(tag: string, from: Vector3?, reach: number): { BasePart }
	local found: { BasePart } = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if
			from
			and instance:IsA("BasePart")
			and instance:IsDescendantOf(Workspace)
			and (instance.Position - from).Magnitude <= reach
		then
			table.insert(found, instance)
		end
	end
	return found
end

-- BULBS ------------------------------------------------------------------------

local dimmed: { [BasePart]: boolean } = {}

local function setBulb(bulb: BasePart, on: boolean)
	local color = bulb:GetAttribute(BoothModels.LIT)
	if typeof(color) == "Color3" then
		bulb.Color = if on then color else color:Lerp(BLACK, BULB_DIM)
		if on then
			dimmed[bulb] = nil
		else
			dimmed[bulb] = true
		end
	end
end

local function stepBulbs(beat: number)
	local running: { [BasePart]: boolean } = {}
	if not PlayerSettings.lowEffects() then
		for _, bulb in near(BoothModels.BULBS_TAG, cameraPosition(), BULB_DISTANCE) do
			running[bulb] = true
			setBulb(bulb, bulb:GetAttribute(BoothModels.PHASE) == beat)
		end
	end
	for bulb in dimmed do
		if not running[bulb] then
			setBulb(bulb, true) -- too far now, or Effects went to Low
		end
	end
end

-- POPCORN ----------------------------------------------------------------------

local function takeKernel(): Part
	local kernel = table.remove(spare)
	if kernel then
		return kernel
	end
	local made = Instance.new("Part")
	made.Name = "FxCorn"
	made.Shape = Enum.PartType.Ball
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	return made
end

local function putAway(index: number)
	local kernel = table.remove(kernels, index) :: Kernel
	kernel.part.Parent = nil
	table.insert(spare, kernel.part)
end

-- One kernel jumps off the heap at the bottom of the machine.
local function pop(box: BasePart)
	local half = box.Size / 2
	local size = random:NextNumber(POP_SIZE.Min, POP_SIZE.Max)
	local part = takeKernel()
	part.Size = Vector3.new(size, size, size)
	part.Color = KERNELS[random:NextInteger(1, #KERNELS)]
	local from =
		Vector3.new(random:NextNumber(-0.7, 0.7) * half.X, -half.Y, random:NextNumber(-0.7, 0.7) * half.Z)
	local to =
		Vector3.new(random:NextNumber(-0.8, 0.8) * half.X, -half.Y, random:NextNumber(-0.8, 0.8) * half.Z)
	part.CFrame = box.CFrame * CFrame.new(from)
	part.Parent = Workspace
	table.insert(kernels, {
		part = part,
		box = box,
		from = from,
		land = to - from,
		rise = random:NextNumber(0.55, 0.95) * box.Size.Y,
		bornAt = os.clock(),
	})
end

local function stepKernels()
	local now = os.clock()
	for index = #kernels, 1, -1 do
		local kernel = kernels[index]
		local along = (now - kernel.bornAt) / POP_SECONDS
		if along >= 1 or kernel.box.Parent == nil then
			putAway(index)
		else
			local height = 4 * along * (1 - along) * kernel.rise
			kernel.part.CFrame = kernel.box.CFrame
				* CFrame.new(kernel.from + kernel.land * along + Vector3.new(0, height, 0))
		end
	end
end

local function popLoop()
	while true do
		task.wait(random:NextNumber(POP_GAP.Min, POP_GAP.Max))
		if PlayerSettings.lowEffects() then
			continue
		end
		for _, box in near(BoothModels.POPCORN_TAG, cameraPosition(), POP_DISTANCE) do
			-- Build mode fades out the floors above the one you build on.
			local seen = box.LocalTransparencyModifier < 1 and not PlayerSettings.hidden(box)
			if seen and #kernels < POP_MAX then
				pop(box)
			end
		end
	end
end

-- THE GRAND ENTRANCE -------------------------------------------------------------

-- What a cinema plays: the film on its first screen now (or next, while
-- the lights are up), and another one it shows.
type Bill = { title: string?, on: boolean, other: string? }

local function plotOf(instance: Instance): Model?
	local current: Instance? = instance
	while current do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function nameOf(plot: Model): string
	local owner = plot:GetAttribute(OWNER_ATTRIBUTE)
	local player = if type(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
	if player == nil then
		return ""
	end
	local name = player:GetAttribute("CinemaName")
	return if type(name) == "string" then name else CinemaName.default(player.DisplayName)
end

local function billOf(plot: Model): Bill
	local bill: Bill = { title = nil, on = false, other = nil }
	local first = math.huge
	local t = Workspace:GetServerTimeNow()
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		local epoch, slot = screen:GetAttribute("ShowEpoch"), screen:GetAttribute("ShowSlot")
		if type(epoch) ~= "number" or type(slot) ~= "number" or not screen:IsDescendantOf(plot) then
			continue
		end
		local even, odd =
			screen:GetAttribute(FilmLoop.ATTRIBUTES[1]), screen:GetAttribute(FilmLoop.ATTRIBUTES[2])
		local show = Showtimes.showAt(PARAMS, epoch, t)
		local title = FilmLoop.titleOf(show, even, odd)
		if slot < first then
			first = slot
			bill.other = bill.title or bill.other
			bill.title = title
			bill.on = (Showtimes.signAt(PARAMS, epoch, t))
			if bill.other == nil then
				-- Its last film, or its next one: the other of its two picks.
				local _, last = FilmLoop.decode(if show % 2 == 0 then odd else even)
				bill.other = last
			end
		elseif title then
			bill.other = title
		end
	end
	return bill
end

local function setText(parent: Instance, name: string, text: string)
	local label = parent:FindFirstChild(name, true)
	if label and label:IsA("TextLabel") and label.Text ~= text then
		label.Text = text
	end
end

local function colorOf(hex: string?, fallback: Color3): Color3
	local ok, color = pcall(Color3.fromHex, hex or "")
	return if ok then color else fallback
end

-- A poster in the film's own lettering and colours (FilmReels).
local function setPoster(poster: Instance?, when: string, title: string?)
	local paper = poster and poster:FindFirstChild("Paper", true)
	if paper == nil then
		return
	end
	local reel = if title then FilmReels.byTitle[title] else nil
	setText(paper, "When", if reel then when else "COMING SOON")
	setText(paper, "Title", if reel then string.upper(reel.title) else "A NEW FILM")
	setText(paper, "Tagline", if reel then reel.tagline else "")
	local shown = if reel then reel.title else ""
	if paper:GetAttribute("Film") == shown then
		return
	end
	paper:SetAttribute("Film", shown)
	local gradient = paper:FindFirstChildOfClass("UIGradient")
	local heading = paper:FindFirstChild("Title")
	if reel == nil or gradient == nil or heading == nil or not heading:IsA("TextLabel") then
		return
	end
	local top = colorOf(reel.paper[1], Color3.fromRGB(120, 18, 38))
	gradient.Color = ColorSequence.new(top, colorOf(reel.paper[#reel.paper], top))
	heading.TextColor3 = colorOf(reel.ink, Color3.new(1, 1, 1))
	local ok, font = pcall(function(): Enum.Font
		return (Enum.Font :: any)[reel.font]
	end)
	heading.Font = if ok then font else Enum.Font.LuckiestGuy
end

local function stepBoards()
	for _, board in near(BoothModels.FRONT_TAG, cameraPosition(), BOARD_DISTANCE) do
		local plot = plotOf(board)
		local model = board.Parent
		if plot == nil or model == nil then
			continue -- a build-mode ghost
		end
		local bill = billOf(plot)
		setText(board, "Name", string.upper(nameOf(plot)))
		setText(
			board,
			"Film",
			if bill.title
				then `{if bill.on then "NOW SHOWING" else "NEXT SHOW"}:  {string.upper(bill.title)}`
				else "WELCOME!"
		)
		setPoster(model:FindFirstChild("Poster1"), if bill.on then "NOW SHOWING" else "NEXT SHOW", bill.title)
		setPoster(model:FindFirstChild("Poster2"), "ALSO SHOWING", bill.other)
	end
end

function BoothController.init() end

function BoothController.start()
	RunService.Heartbeat:Connect(stepKernels)
	task.spawn(popLoop)
	task.spawn(function()
		while true do
			stepBoards()
			task.wait(BOARD_SECONDS)
		end
	end)
	local beat = 0
	while true do
		stepBulbs(beat)
		beat = 1 - beat
		task.wait(BULB_SECONDS)
	end
end

return BoothController
