--!strict
-- NewFilmController: the "New film!" banner (Decision D-083, PROPOSED;
-- docs/34-FILM-UNLOCKS.md). [Release]
--
-- A new player's cinema starts with 6 films and wins the other 8 as bonus
-- rewards of goals (Logic/GoalChain). When the server says one is won (the
-- FilmUnlocked remote: { title, owned, total }), a card pops up in the
-- middle of the screen for a few seconds, no tap needed (taps go through
-- it to the game):
--
--   * a lit sign: NEW FILM!
--   * the film's own title card, playing with the old-film flicker
--     (Ui/FilmPlayer; a still with Reduced Motion or EFFECTS LOW)
--   * its title, and "Its premiere is your next show!" (the server puts it
--     on the next show whose doors haven't opened; that screen's sign says
--     PREMIERE)
--   * a row of bulbs, lit for each film owned, a star for the new one, and
--     "7 of 14 films".
--
-- It waits a moment after a goal's own cheer (the chip's "Goal done!" and
-- its coins go first), and while the guide, build mode, a menu or the star
-- banner has the screen; still busy after WAIT_SECONDS, a toast says it
-- instead. A menu or build mode that you open while it is up sends it away
-- at once; if you had no time to read it, it comes back after. Films won
-- together (/films next twice) show one after the other.
--
-- Display only: the server decides which films a player owns.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local FilmReels = require(Shared:WaitForChild("FilmReels"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local GoalController = require(Controllers:WaitForChild("GoalController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Client = Controllers.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local FilmPlayer = require(Ui:WaitForChild("FilmPlayer"))
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local GUI_ORDER = 6 -- with the star banner: over the goal chip (4) and the toasts (5)
local AFTER_GOAL_SECONDS = 1.6 -- the chip's "Goal done!" and its coins go first
local SHOW_SECONDS = 4.5
local READ_SECONDS = 2.5 -- a menu took its place sooner than this: it shows again after
local STAR_SECONDS = 0.45 -- the star on the new film's bulb pops once the banner stands
local CHECK_SECONDS = 0.25 -- how often a waiting banner looks whether it can show
local WAIT_SECONDS = 45 -- still busy after this long: a toast says it instead
local FRESH_SECONDS = 30 -- later than this its premiere has likely begun: other words
-- The film's title card, in seconds into the film (Logic/FilmReel: the
-- leader ends at 2.4 s, scene 1 starts at 6 s): it plays from CARD_FROM
-- and holds at CARD_TO; a still is drawn at CARD_STILL.
local CARD_FROM = 2.8
local CARD_TO = 5.6
local CARD_STILL = 4.2
local FILM_ASPECT = 2.4 -- the title card's frame: its width in its heights
-- The banner's shape, in its own widths (1 = its width): how tall it is,
-- and where each row starts and how tall it is.
local TALL = 0.85
local SIGN_TOP = 0.024 -- the clapper on it is taller than the sign, and the CanvasGroup would cut its top off
local SIGN_TALL = 0.17
local CARD_TOP = 0.105 -- the sign hangs over the card's top edge
local FILM_TOP = 0.2
local FILM_SIDE = 0.075
local TITLE_TOP = 0.565
local TITLE_TALL = 0.115
local LINE_TOP = 0.655
local LINE_TALL = 0.075
local COUNT_TOP = 0.74
local COUNT_TALL = 0.055
local EDGE = 6 -- px: the CanvasGroup cuts off what is outside it, so the card's shadow goes inside
local MIDDLE = 0.44 -- the banner's middle, as a share of the screen's height
local WIDTH_SHARE = 0.36 -- of the screen's width
local HEIGHT_SHARE = 0.62 -- the most of the screen's height it takes
local MIN_WIDTH, MAX_WIDTH = 250, 440 -- px

local NEW_TEXT = "Its premiere is your next show!"
local LATE_TEXT = "Now playing at your cinema!"

type Entry = { title: string, owned: number, total: number, at: number }

type Banner = {
	gui: ScreenGui,
	root: CanvasGroup,
	scale: UIScale,
	sign: Frame,
	player: FilmPlayer.Player,
	screen: Frame,
	title: TextLabel,
	line: TextLabel,
	bulbs: { Frame },
	star: GuiObject, -- over the new film's bulb
	count: TextLabel,
}

local player = Players.LocalPlayer

local NewFilmController = {}

local queue: { Entry } = {}
local banner: Banner? = nil
local showing = false
local makeRoom: (() -> ())? = nil -- takes the banner on the screen away, for a menu

-- Something else has the screen: the guide's steps, build mode, a menu, or
-- the star banner at the top (on a phone it would cover this one's sign).
local function busy(): boolean
	return TutorialController.isRunning()
		or BuildController.isOpen()
		or Panels.current() ~= nil
		or ToastController.bannerOn()
end

local function moving(): boolean
	return not GuiService.ReducedMotionEnabled and not PlayerSettings.lowEffects()
end

-- A share of the banner's height from a length in its widths.
local function y(units: number): number
	return units / TALL
end

-- Sizes the banner from the screen and places it: a little above the
-- middle, but always below the goal chip (on a phone the chip reaches down
-- to where the banner would start, and its cheer is still on).
local function fit(view: Banner)
	local size = view.gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local width = math.min(size.X * WIDTH_SHARE, size.Y * HEIGHT_SHARE / TALL, MAX_WIDTH)
	width = math.floor(math.max(width, math.min(MIN_WIDTH, size.X - 2 * Theme.PADDING)))
	local height = math.floor(width * TALL)
	local chipEnds = GoalController.bottom() - view.gui.AbsolutePosition.Y
	local top = math.max(size.Y * MIDDLE - height / 2, chipEnds + Theme.PADDING)
	top = math.min(top, size.Y - height)
	view.root.Size = UDim2.fromOffset(width, height)
	view.root.Position = UDim2.new(0.5, 0, 0, math.floor(top + height / 2))
end

local function build(): Banner
	local gui = Kit.screenGui("NewFilm", GUI_ORDER)
	-- A CanvasGroup, so the card and all on it fade as one.
	local root = Instance.new("CanvasGroup")
	root.Name = "NewFilm"
	root.AnchorPoint = Vector2.new(0.5, 0.5) -- it pops in from its middle; fit places it
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Visible = false
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- A dark board in a red frame, like the star banner's.
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.new(0, EDGE, y(CARD_TOP), 0)
	card.Size = UDim2.new(1, -2 * EDGE, 1 - y(CARD_TOP), -EDGE)
	Kit.plate(card, "frame")
	card.Parent = root

	-- The film's title card, with a brass edge.
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.Position = UDim2.fromScale(FILM_SIDE, y(FILM_TOP))
	screen.Size = UDim2.fromScale(1 - 2 * FILM_SIDE, y((1 - 2 * FILM_SIDE) / FILM_ASPECT))
	screen.BackgroundColor3 = Color3.fromRGB(12, 12, 18)
	screen.BorderSizePixel = 0
	screen.ClipsDescendants = true
	screen.ZIndex = 2
	Kit.corner(screen, UDim.new(0.03, 0))
	Kit.stroke(screen, Theme.Colors.bulbRing, 2.5)
	screen.Parent = root
	local film = FilmPlayer.new(screen, FILM_ASPECT, Config.FILM_SECONDS, Config.FILM_FPS, 1)

	local title = Kit.label(root, {
		name = "Title",
		size = UDim2.fromScale(1 - 2 * FILM_SIDE, y(TITLE_TALL)),
		position = UDim2.fromScale(0.5, y(TITLE_TOP)),
		anchor = Vector2.new(0.5, 0),
		color = Theme.Colors.heading,
		font = "title",
		minText = 12,
		maxText = 34,
	})
	title.ZIndex = 2
	local line = Kit.label(root, {
		name = "Line",
		size = UDim2.fromScale(1 - 2 * FILM_SIDE, y(LINE_TALL)),
		position = UDim2.fromScale(0.5, y(LINE_TOP)),
		anchor = Vector2.new(0.5, 0),
		minText = 10,
		maxText = 24,
	})
	line.ZIndex = 2

	-- The films owned: one bulb a film, then "7 of 14 films".
	local row = Instance.new("Frame")
	row.Name = "Films"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.fromScale(0.5, y(COUNT_TOP))
	row.Size = UDim2.fromScale(1 - 2 * FILM_SIDE, y(COUNT_TALL))
	row.ZIndex = 2
	row.Parent = root
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = row
	local bulbs: { Frame } = {}
	for index = 1, #Config.FILM_TITLES do
		local bulb = Instance.new("Frame")
		bulb.Name = `Film{index}`
		bulb.SizeConstraint = Enum.SizeConstraint.RelativeYY
		bulb.Size = UDim2.fromScale(0.57, 0.57)
		bulb.LayoutOrder = index
		bulb.ZIndex = 2
		Kit.plate(bulb, "bulb_off")
		bulb.Parent = row
		table.insert(bulbs, bulb)
	end
	local star = Kit.icon(bulbs[1], "star", {
		name = "New",
		size = UDim2.fromScale(2.3, 2.3),
		position = UDim2.fromScale(0.5, 0.45),
		anchor = Vector2.new(0.5, 0.5),
	})
	star.ZIndex = 3
	local count = Kit.label(row, {
		name = "Count",
		size = UDim2.fromScale(4.9, 1.3),
		color = Theme.Colors.heading,
		minText = 9,
		maxText = 22,
		align = Enum.TextXAlignment.Right,
		order = #Config.FILM_TITLES + 1,
	})
	count.SizeConstraint = Enum.SizeConstraint.RelativeYY
	count.ZIndex = 2

	-- The lit sign, over the card's top.
	local sign = Kit.sign(root, "Sign", "New film!", 48)
	sign.AnchorPoint = Vector2.new(0.5, 0)
	sign.Position = UDim2.fromScale(0.5, y(SIGN_TOP))
	sign.Size = UDim2.fromScale(0.62, y(SIGN_TALL))
	sign.ZIndex = 3
	local clapper = Kit.icon(sign, "clapper", {
		size = UDim2.fromScale(1.24, 1.24),
		position = UDim2.fromScale(0.02, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		rotation = -8,
	})
	clapper.SizeConstraint = Enum.SizeConstraint.RelativeYY
	clapper.ZIndex = 3

	local made: Banner = {
		gui = gui,
		root = root,
		scale = scale,
		sign = sign,
		player = film,
		screen = screen,
		title = title,
		line = line,
		bulbs = bulbs,
		star = star,
		count = count,
	}
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(made)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	fit(made)
	return made
end

-- Draws the film's title card at `filmTime`; false if it can't (a bug in
-- the reel, or no reel by that title): the frame stays dark.
local function draw(view: Banner, reel: FilmReels.Film?, filmTime: number, move: boolean): boolean
	if reel == nil then
		return false
	end
	local show = view.player.show :: (FilmReels.Film, number, boolean) -> any -- for pcall's message
	local ok, problem = pcall(show, reel, filmTime, move)
	if not ok then
		warn(`[NewFilm] the title card of "{reel.title}" failed to draw: {problem}`)
	end
	return ok
end

local function lightBulbs(view: Banner, owned: number)
	for index, bulb in view.bulbs do
		Kit.plate(bulb, if index <= owned then "bulb_on" else "bulb_off")
	end
	local newest = view.bulbs[math.clamp(owned, 1, #view.bulbs)]
	view.star.Parent = newest
end

-- Shows one film won, then the next waiting (if any).
local function present(entry: Entry)
	showing = true
	local view = banner or build()
	banner = view
	fit(view) -- the goal chip may have come or gone since
	local reel = FilmReels.byTitle[entry.title]
	view.title.Text = entry.title
	view.line.Text = if os.clock() - entry.at <= FRESH_SECONDS then NEW_TEXT else LATE_TEXT
	view.count.Text = `{entry.owned} of {entry.total} films`
	lightBulbs(view, entry.owned)
	view.root.Visible = true
	view.root.GroupTransparency = 1
	local animate = moving()
	view.scale.Scale = if animate then 0.6 else 1
	Kit.tween(view.root, "fade", Theme.Tweens.appear, { GroupTransparency = 0 })
	if animate then
		Kit.tween(view.scale, "scale", Theme.Tweens.open, { Scale = 1 })
		Kit.lightUp(view.sign)
		task.delay(STAR_SECONDS, Kit.pop, view.star, 1.6) -- on the bulb of the film just won
	end
	SoundBank.playCue(Audio.ui.land)

	-- The title card plays FILM_FPS times a second (a still without motion).
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	if animate and draw(view, reel, CARD_FROM, true) then
		local last = started
		connection = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now - last < 1 / Config.FILM_FPS then
				return
			end
			last = now
			if not draw(view, reel, math.min(CARD_FROM + now - started, CARD_TO), true) then
				local broken = connection
				if broken then
					broken:Disconnect()
				end
			end
		end)
	else
		draw(view, reel, CARD_STILL, false)
	end

	local closed = false
	local function shut()
		if closed then
			return
		end
		closed = true
		makeRoom = nil
		if moving() then
			Kit.tween(view.scale, "scale", Theme.Tweens.close, { Scale = Theme.CLOSE_TO })
		end
		local out = Kit.tween(view.root, "fade", Theme.Tweens.close, { GroupTransparency = 1 })
		out.Completed:Wait()
		if connection then
			connection:Disconnect()
		end
		view.root.Visible = false
		view.player.blank()
		showing = false
	end
	makeRoom = function()
		if os.clock() - started < READ_SECONDS then
			table.insert(queue, 1, entry) -- (step shows it once the menu is closed)
		end
		shut()
	end
	task.delay(SHOW_SECONDS, shut)
end

-- Looks whether the next film won can show: not before the goal's own
-- cheer, not while something else has the screen (a toast after
-- WAIT_SECONDS of that), one at a time.
local function step()
	local leave = makeRoom
	if leave and BuildController.isOpen() then
		leave()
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
	if busy() then
		if waited > WAIT_SECONDS then
			table.remove(queue, 1)
			ToastController.show(
				`New film: {entry.title}! You have {entry.owned} of {entry.total} films.`,
				"success"
			)
		end
		return
	end
	table.remove(queue, 1)
	present(entry)
end

local function onUnlocked(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local title, owned, total = data.title, data.owned, data.total
	if type(title) ~= "string" or type(owned) ~= "number" or type(total) ~= "number" then
		return
	end
	table.insert(queue, { title = title, owned = owned, total = total, at = os.clock() })
end

-- Whether a film won is on the screen now, or waiting to be: the award
-- banner (AwardController, D-093) goes after it.
function NewFilmController.isShowing(): boolean
	return showing or #queue > 0
end

function NewFilmController.init() end

function NewFilmController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FilmUnlocked")
	assert(remote:IsA("RemoteEvent"), "FilmUnlocked must be a RemoteEvent")
	remote.OnClientEvent:Connect(onUnlocked)
	Panels.onChanged(function(open: string?)
		local leave = makeRoom
		if open and leave then
			leave()
		end
	end)
	task.spawn(function()
		while true do
			local ok, problem = pcall(step :: () -> any)
			if not ok then
				warn(`[NewFilm] banner step failed: {problem}`)
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return NewFilmController
