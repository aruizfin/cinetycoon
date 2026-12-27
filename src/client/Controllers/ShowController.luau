--!strict
-- ShowController: the show signs and the films on the screens (Decisions
-- D-028, docs/07-SHOWTIMES.md rule 8, and D-033,
-- docs/12-PROJECTOR-AND-FILMS.md).
--   Each screen    -> while the doors are open its picture shows NEXT SHOW,
--                     the film's title and the countdown; under it, the
--                     seats to clean. While the film is on, the film plays
--                     on the picture (Ui/FilmPlayer) over a strip with NOW
--                     SHOWING and the title, the seats to clean and the time
--                     left. A screen farther than FILM_DRAW_DISTANCE shows
--                     the film's title card instead (NOW SHOWING). A film's
--                     first show in this cinema, after the player wins it
--                     (D-083, docs/34-FILM-UNLOCKS.md), says PREMIERE
--                     instead of NEXT SHOW and NOW SHOWING.
--   The ticket booth -> SOLD OUT over it while it cannot sell, with why;
--                     DIRTY SEATS, in orange, when trash holds it up.
--
-- Budget (docs/12 section 4): a film moves on at most FILM_ANIMATED_SCREENS
-- screens, the nearest in view with their picture towards the camera,
-- FILM_FPS times a second. The other screens in range hold a still of the
-- scene on now, redrawn only when the scene changes.
--
-- COSMETIC ONLY. The server (Shows) sets a few attributes when something
-- changes: on each screen model (tagged "CinemaScreen") ShowEpoch, ShowSlot,
-- SeatsToClean and the film of each show (ShowFilm0 for even shows,
-- ShowFilm1 for odd ones: Logic/FilmLoop, set a few seconds before the
-- show's doors open), on the booth's Counter part SoldOut. The countdown
-- and the films run here on the server clock (Workspace:GetServerTimeNow()),
-- with the same rules as the server (Logic/Showtimes): no remote every
-- second, and every player sees the same moment of the same film.
-- Everything here is local to this client and goes when its part goes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoothModels = require(Shared:WaitForChild("BoothModels"))
local Config = require(Shared:WaitForChild("Config"))
local FilmReels = require(Shared:WaitForChild("FilmReels"))
local Logic = Shared:WaitForChild("Logic")
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local FilmReel = require(Logic:WaitForChild("FilmReel"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Ui = script.Parent.Parent:WaitForChild("Ui")
local FilmPlayer = require(Ui:WaitForChild("FilmPlayer"))

local SCREEN_TAG = "CinemaScreen"
local TICKET_TAG = "TicketCounter"
local PICTURE_NAME = "Screen" -- the picture part of a screen model (docs/06-BUILD-ITEMS.md)
local SIGN_NAME = "ShowSign"
local SOLD_OUT_NAME = "SoldOutSign"
local UPDATE_SECONDS = 0.2
local FILM_SHARE = 0.85 -- the film's share of the picture's height; the strip under it has the rest
local PROFILE_LABEL = "FilmPlayer" -- MicroProfiler (docs/15-PERFORMANCE.md)

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

local DARK = Color3.fromRGB(12, 12, 18)
local LIT_TOP = Color3.fromRGB(70, 60, 170)
local LIT_BOTTOM = Color3.fromRGB(170, 50, 120)
local GOLD = Color3.fromRGB(255, 205, 70)
local WHITE = Color3.fromRGB(245, 245, 255)
local TRASH_ORANGE = Color3.fromRGB(255, 150, 60)
local SOLD_OUT_RED = Color3.fromRGB(230, 40, 50)

-- Why the booth is SOLD OUT (Shows.soldOut), in words.
local SOLD_OUT_REASON: { [string]: string } = {
	trash = "Clean them to sell more",
	full = "Full house: build more seats",
	noSeats = "Build seats in front of a screen",
}

-- The sign's headline and colour by why: trash is a chore, not a full
-- house, so it never reads SOLD OUT, and it wears the orange of the
-- screens' "SEATS TO CLEAN" (playtest 2026-12-09, finding 5).
local SOLD_OUT_HEADLINE: { [string]: string } = {
	trash = "DIRTY SEATS",
}
local SOLD_OUT_COLOR: { [string]: Color3 } = {
	trash = TRASH_ORANGE,
}

type Mode = "sign" | "film"

type Sign = {
	model: Model,
	picture: BasePart,
	gui: SurfaceGui,
	background: Frame, -- the sign: NEXT SHOW, or the title card
	gradient: UIGradient,
	header: TextLabel,
	title: TextLabel,
	countdown: TextLabel,
	trash: TextLabel,
	lit: boolean?, -- the film is on: the sign shows its title card
	-- The film (D-033): the film over the strip, instead of the sign.
	filmArea: Frame,
	player: FilmPlayer.Player,
	strip: Frame,
	stripFacts: TextLabel,
	stripTrash: TextLabel,
	stripTime: TextLabel,
	mode: Mode?,
	reel: FilmReels.Film?, -- the film on now
	epoch: number?, -- its screen's show clock (ShowEpoch)
	moving: boolean, -- within the budget: the film moves, FILM_FPS times a second
	frame: number?, -- the film frame drawn last while moving
}

local ShowController = {}

local signs: { [Model]: Sign } = {}
local movingCount = 0 -- signs whose film moves now
-- Films that failed to draw (a bug): they show their title card instead,
-- so one bad film never stops the signs (Studio test: an error in a film
-- used to end the signs' loop and freeze every countdown).
local brokenFilms: { [string]: boolean } = {}

local function label(parent: Instance, name: string, y: number, height: number, color: Color3): TextLabel
	local newLabel = Instance.new("TextLabel")
	newLabel.Name = name
	newLabel.AnchorPoint = Vector2.new(0.5, 0)
	newLabel.Position = UDim2.fromScale(0.5, y)
	newLabel.Size = UDim2.fromScale(0.9, height)
	newLabel.BackgroundTransparency = 1
	newLabel.Font = Enum.Font.FredokaOne
	newLabel.TextScaled = true
	newLabel.TextColor3 = color
	newLabel.TextStrokeTransparency = 0.6
	newLabel.Text = ""
	newLabel.Parent = parent
	return newLabel
end

local function setText(target: TextLabel, value: string)
	if target.Text ~= value then
		target.Text = value
	end
end

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function trashText(count: number): string
	return if count == 0 then "" elseif count == 1 then "1 SEAT TO CLEAN" else `{count} SEATS TO CLEAN`
end

-- Text that goes into a RichText label as it is.
local function escape(value: string): string
	return (string.gsub(value, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

local function stripLabel(
	parent: Instance,
	name: string,
	x: number,
	anchorX: number,
	width: number,
	color: Color3,
	align: Enum.TextXAlignment
): TextLabel
	local newLabel = Instance.new("TextLabel")
	newLabel.Name = name
	newLabel.AnchorPoint = Vector2.new(anchorX, 0.5)
	newLabel.Position = UDim2.fromScale(x, 0.55)
	newLabel.Size = UDim2.fromScale(width, 0.74)
	newLabel.BackgroundTransparency = 1
	newLabel.Font = Enum.Font.FredokaOne
	newLabel.TextScaled = true
	newLabel.TextColor3 = color
	newLabel.TextXAlignment = align
	newLabel.Text = ""
	newLabel.ZIndex = 2
	newLabel.Parent = parent
	return newLabel
end

local function makeSign(model: Model, picture: BasePart): Sign
	local old = picture:FindFirstChild(SIGN_NAME)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = SIGN_NAME
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0 -- a screen glows
	gui.MaxDistance = 300
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the film's layers stack among siblings

	local background = Instance.new("Frame")
	background.Name = "Picture"
	background.Size = UDim2.fromScale(1, 1)
	background.BorderSizePixel = 0
	background.BackgroundColor3 = WHITE -- the gradient colours it
	background.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(DARK)
	gradient.Parent = background

	-- The film: the picture's top FILM_SHARE, as wide as the picture.
	local filmArea = Instance.new("Frame")
	filmArea.Name = "FilmArea"
	filmArea.Size = UDim2.fromScale(1, FILM_SHARE)
	filmArea.BackgroundColor3 = DARK
	filmArea.BorderSizePixel = 0
	filmArea.ClipsDescendants = true
	filmArea.ZIndex = 2
	filmArea.Visible = false
	filmArea.Parent = gui
	local aspect = picture.Size.X / (picture.Size.Y * FILM_SHARE)
	local player = FilmPlayer.new(filmArea, aspect, Config.FILM_SECONDS, Config.FILM_FPS, 1)

	-- The strip under the film: the sign's facts in one line.
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.fromScale(0, 1)
	strip.Size = UDim2.fromScale(1, 1 - FILM_SHARE)
	strip.BackgroundColor3 = DARK
	strip.BorderSizePixel = 0
	strip.ZIndex = 3
	strip.Visible = false
	strip.Parent = gui
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.Size = UDim2.fromScale(1, 0.08)
	edge.BackgroundColor3 = GOLD
	edge.BorderSizePixel = 0
	edge.Parent = strip
	local facts = stripLabel(strip, "Facts", 0.015, 0, 0.56, WHITE, Enum.TextXAlignment.Left)
	facts.RichText = true

	local sign: Sign = {
		model = model,
		picture = picture,
		gui = gui,
		background = background,
		gradient = gradient,
		header = label(background, "Header", 0.05, 0.17, GOLD),
		title = label(background, "Title", 0.24, 0.3, WHITE),
		countdown = label(background, "Countdown", 0.57, 0.22, WHITE),
		trash = label(background, "Trash", 0.82, 0.14, TRASH_ORANGE),
		filmArea = filmArea,
		player = player,
		strip = strip,
		stripFacts = facts,
		stripTrash = stripLabel(strip, "Trash", 0.71, 0.5, 0.26, TRASH_ORANGE, Enum.TextXAlignment.Center),
		stripTime = stripLabel(strip, "Countdown", 0.985, 1, 0.1, WHITE, Enum.TextXAlignment.Right),
		moving = false,
	}
	gui.Parent = picture
	return sign
end

-- The sign, or the film over its strip.
local function setMode(sign: Sign, mode: Mode)
	if sign.mode == mode then
		return
	end
	sign.mode = mode
	local film = mode == "film"
	sign.background.Visible = not film
	sign.filmArea.Visible = film
	sign.strip.Visible = film
	if not film then
		sign.player.blank() -- its shapes go until the next film
		sign.reel = nil
		sign.frame = nil
	end
end

-- Draws the film on the sign's picture; false (and the film marked broken,
-- with a warning once) if it fails.
local function playFilm(sign: Sign, reel: FilmReels.Film, filmTime: number, moving: boolean): boolean
	local show = sign.player.show :: (FilmReels.Film, number, boolean) -> any -- for pcall's message
	local ok, problem = pcall(show, reel, filmTime, moving)
	if not ok and not brokenFilms[reel.title] then
		brokenFilms[reel.title] = true
		warn(
			`[ShowController] the film "{reel.title}" failed to draw, its title card shows instead: {problem}`
		)
	end
	return ok
end

local function setLit(sign: Sign, lit: boolean)
	if sign.lit ~= lit then
		sign.lit = lit
		sign.gradient.Color = if lit then ColorSequence.new(LIT_TOP, LIT_BOTTOM) else ColorSequence.new(DARK)
	end
end

-- `near`: the screen is within FILM_DRAW_DISTANCE of the camera, so its
-- film plays (a still unless `sign.moving`).
local function updateSign(sign: Sign, t: number, near: boolean)
	local epoch = sign.model:GetAttribute("ShowEpoch")
	local toClean = sign.model:GetAttribute("SeatsToClean")
	if type(epoch) ~= "number" then
		return -- the server has not set the clock yet
	end
	local filmOn, left = Showtimes.signAt(PARAMS, epoch, t)
	local show = Showtimes.showAt(PARAMS, epoch, t)
	-- "" until the server's pick for this show arrives (it comes a few
	-- seconds before the doors open).
	local picked, premiere = FilmLoop.titleOf(
		show,
		sign.model:GetAttribute(FilmLoop.ATTRIBUTES[1]),
		sign.model:GetAttribute(FilmLoop.ATTRIBUTES[2])
	)
	local title = picked or ""
	local count = if type(toClean) == "number" then toClean else 0
	local reel = if filmOn and near and not brokenFilms[title] then FilmReels.byTitle[title] else nil
	if reel then
		setMode(sign, "film")
		sign.reel = reel
		sign.epoch = epoch
		local heading = if premiere then "PREMIERE" else "NOW SHOWING"
		setText(sign.stripFacts, `<font color="#FFCD46">{heading}</font>   {escape(title)}`)
		setText(sign.stripTrash, trashText(count))
		setText(sign.stripTime, clock(left))
		-- A still is redrawn only when the scene changes.
		if sign.moving or playFilm(sign, reel, Config.FILM_SECONDS - left, false) then
			return
		end
	end
	setMode(sign, "sign")
	setLit(sign, filmOn)
	setText(sign.header, if premiere then "PREMIERE" elseif filmOn then "NOW SHOWING" else "NEXT SHOW")
	setText(sign.title, title)
	setText(sign.countdown, clock(left))
	setText(sign.trash, trashText(count))
end

-- Whether the camera can see the picture: its front faces the camera and
-- its middle or one of its ends is on screen (walls in between still count).
local function inView(camera: Camera, picture: BasePart): boolean
	local frame = picture.CFrame
	if frame.LookVector:Dot(camera.CFrame.Position - frame.Position) <= 0 then
		return false -- its back
	end
	for _, along in { 0, -0.5, 0.5 } do
		local _, visible = camera:WorldToViewportPoint(frame * Vector3.new(along * picture.Size.X, 0, 0))
		if visible then
			return true
		end
	end
	return false
end

type Candidate = { sign: Sign, distance: number }

-- Gives the films that move to the nearest FILM_ANIMATED_SCREENS screens in
-- view; the others hold a still.
local function pickMoving(camera: Camera?)
	local candidates: { Candidate } = {}
	if camera then
		local from = camera.CFrame.Position
		for _, sign in signs do
			if sign.mode == "film" and inView(camera, sign.picture) then
				table.insert(candidates, { sign = sign, distance = (sign.picture.Position - from).Magnitude })
			end
		end
	end
	table.sort(candidates, function(a: Candidate, b: Candidate)
		return a.distance < b.distance
	end)
	local chosen: { [Sign]: boolean } = {}
	for rank, candidate in candidates do
		if rank > Config.FILM_ANIMATED_SCREENS then
			break
		end
		chosen[candidate.sign] = true
	end
	movingCount = 0
	for _, sign in signs do
		local moving = chosen[sign] == true
		if moving then
			movingCount += 1
		end
		if sign.moving ~= moving then
			sign.moving = moving
			sign.frame = nil
		end
	end
end

-- Moves the films within the budget on to their next frame (FILM_FPS a
-- second, the same frame on every client).
local function stepFilms()
	if movingCount == 0 then
		return
	end
	debug.profilebegin(PROFILE_LABEL)
	local t = Workspace:GetServerTimeNow()
	for _, sign in signs do
		local reel, epoch = sign.reel, sign.epoch
		if sign.moving and reel and epoch then
			local filmOn, left = Showtimes.signAt(PARAMS, epoch, t)
			if filmOn then
				local frame = FilmReel.frameAt(Config.FILM_SECONDS - left, Config.FILM_FPS)
				if frame ~= sign.frame then
					sign.frame = frame
					if not playFilm(sign, reel, frame / Config.FILM_FPS, true) then
						sign.reel = nil -- the sign takes over on its next update
					end
				end
			end
		end
	end
	debug.profileend()
end

local function watchScreen(instance: Instance)
	if not instance:IsA("Model") or signs[instance] then
		return
	end
	local model = instance
	local picture = model:FindFirstChild(PICTURE_NAME)
	if picture == nil then
		-- Not streamed in yet: draw it when it comes.
		local connection: RBXScriptConnection? = nil
		connection = model.ChildAdded:Connect(function(child)
			if child.Name == PICTURE_NAME and connection then
				connection:Disconnect()
				watchScreen(model)
			end
		end)
		return
	end
	if not picture:IsA("BasePart") then
		return
	end
	signs[model] = makeSign(model, picture)
	updateSign(signs[model], Workspace:GetServerTimeNow(), false)
end

local function forgetScreen(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local sign = signs[instance]
	if sign then
		signs[instance] = nil
		sign.player.destroy()
		sign.gui:Destroy()
	end
end

-- SOLD OUT over the ticket booth, while Shows says it cannot sell.
local function watchBooth(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local counter = instance
	local old = counter:FindFirstChild(SOLD_OUT_NAME)
	if old then
		old:Destroy()
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = SOLD_OUT_NAME
	billboard.Size = UDim2.fromScale(9, 3) -- studs: it shrinks with distance, like a sign
	local top = counter:GetAttribute(BoothModels.TOP) -- the booth's highest point (D-102)
	billboard.StudsOffset = Vector3.new(
		0,
		if type(top) == "number"
			then top - counter.Size.Y / 2 + 1.7 -- the sign's middle: its lower edge just over the booth
			else counter.Size.Y / 2 + 6.5,
		0
	)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 150
	billboard.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.15
	frame.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.15, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = SOLD_OUT_RED
	stroke.Thickness = 3
	stroke.Parent = frame
	local soldOut = label(frame, "SoldOut", 0.06, 0.56, SOLD_OUT_RED)
	soldOut.Text = "SOLD OUT"
	local reason = label(frame, "Reason", 0.62, 0.32, WHITE)
	billboard.Parent = counter

	local function update()
		local value = counter:GetAttribute("SoldOut")
		local key = if type(value) == "string" then value else ""
		local why = SOLD_OUT_REASON[key]
		billboard.Enabled = why ~= nil
		reason.Text = why or ""
		local color = SOLD_OUT_COLOR[key] or SOLD_OUT_RED
		soldOut.Text = SOLD_OUT_HEADLINE[key] or "SOLD OUT"
		soldOut.TextColor3 = color
		stroke.Color = color
	end
	counter:GetAttributeChangedSignal("SoldOut"):Connect(update)
	update()
end

function ShowController.init() end

function ShowController.start()
	CollectionService:GetInstanceAddedSignal(SCREEN_TAG):Connect(watchScreen)
	CollectionService:GetInstanceRemovedSignal(SCREEN_TAG):Connect(forgetScreen)
	for _, instance in CollectionService:GetTagged(SCREEN_TAG) do
		watchScreen(instance)
	end
	CollectionService:GetInstanceAddedSignal(TICKET_TAG):Connect(watchBooth)
	for _, instance in CollectionService:GetTagged(TICKET_TAG) do
		watchBooth(instance)
	end

	RunService.Heartbeat:Connect(stepFilms)
	while true do
		debug.profilebegin(PROFILE_LABEL)
		local t = Workspace:GetServerTimeNow()
		local camera = Workspace.CurrentCamera
		local from = if camera then camera.CFrame.Position else nil
		for model, sign in signs do
			if model.Parent == nil or sign.gui.Parent == nil then
				signs[model] = nil -- streamed out or sold; the tag's signal may come later
				sign.player.destroy()
				continue
			end
			local near = from ~= nil and (sign.picture.Position - from).Magnitude <= Config.FILM_DRAW_DISTANCE
			updateSign(sign, t, near)
		end
		pickMoving(camera)
		debug.profileend()
		task.wait(UPDATE_SECONDS)
	end
end

return ShowController
