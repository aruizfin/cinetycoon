--!strict
-- NewFilmController: the NEW FILM! banner (Decision D-083, PROPOSED;
-- docs/34-FILM-UNLOCKS.md). [Release]
--
-- A new player's cinema starts with 6 films and wins the other 8 as bonus
-- rewards of goals (Logic/GoalChain). When the server says one is won (the
-- FilmUnlocked remote: { title, owned, total }), a card pops up in the
-- middle of the screen for a few seconds, no tap needed (taps go through
-- it to the game):
--
--   * a red velvet ribbon: NEW FILM!
--   * the film's own title card, playing with the old-film flicker
--     (Ui/FilmPlayer; a still with Reduced Motion or EFFECTS LOW)
--   * its title, and "Its premiere is your next show!" (the server puts it
--     on the next show whose doors haven't opened; that screen's sign says
--     PREMIERE)
--   * a row of film tiles, gold for each film owned and red for the new
--     one, and "7 of 14 films".
--
-- It waits a moment after a goal's own cheer (the chip's GOAL DONE! and
-- its coins go first), and while the guide, build mode, a menu or the star
-- banner has the screen; still busy after WAIT_SECONDS, a toast says it
-- instead. Films won together (/films next twice) show one after the other.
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
local AFTER_GOAL_SECONDS = 1.6 -- the chip's GOAL DONE! and its coins go first
local SHOW_SECONDS = 4.5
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
local TALL = 0.83
local CARD_TOP = 0.06 -- the ribbon hangs over the card's top edge
local FILM_TOP = 0.15
local FILM_SIDE = 0.06
local TITLE_TOP = 0.545
local TITLE_TALL = 0.085
local LINE_TOP = 0.635
local LINE_TALL = 0.06
local COUNT_TOP = 0.715
local COUNT_TALL = 0.055
local OUTLINE = 4 -- px: the CanvasGroup cuts off what is outside it, so the outlines go inside
local MIDDLE = 0.44 -- the banner's middle, as a share of the screen's height
local WIDTH_SHARE = 0.36 -- of the screen's width
local HEIGHT_SHARE = 0.62 -- the most of the screen's height it takes
local MIN_WIDTH, MAX_WIDTH = 250, 440 -- px

local NEW_TEXT = "Its premiere is your next show!"
local LATE_TEXT = "Now playing at your cinema!"

local OWNED_TOP = Color3.fromRGB(255, 235, 122)
local EMPTY_TILE = Color3.fromRGB(71, 37, 140)

type Entry = { title: string, owned: number, total: number, at: number }

type Banner = {
	gui: ScreenGui,
	root: CanvasGroup,
	scale: UIScale,
	player: FilmPlayer.Player,
	screen: Frame,
	title: TextLabel,
	line: TextLabel,
	tiles: { Frame },
	count: TextLabel,
}

local player = Players.LocalPlayer

local NewFilmController = {}

local queue: { Entry } = {}
local banner: Banner? = nil
local showing = false

-- Something else has the screen: the guide's steps, build mode, a menu, or
-- the star banner at the top (on a phone it would cover this one's ribbon).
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

	-- A night-purple card with a gold ring, like the star banner's.
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.new(0, OUTLINE, y(CARD_TOP), 0)
	card.Size = UDim2.new(1, -2 * OUTLINE, 1 - y(CARD_TOP), -OUTLINE)
	local ring =
		Kit.surface(card, Theme.Colors.panelTop, Theme.Colors.panelBottom, UDim.new(0.07, 0), OUTLINE)
	ring.Color = Theme.Colors.gold
	card.Parent = root

	-- The film's title card, in a dark frame with a plum outline.
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.Position = UDim2.fromScale(FILM_SIDE, y(FILM_TOP))
	screen.Size = UDim2.fromScale(1 - 2 * FILM_SIDE, y((1 - 2 * FILM_SIDE) / FILM_ASPECT))
	screen.BackgroundColor3 = Color3.fromRGB(12, 12, 18)
	screen.BorderSizePixel = 0
	screen.ClipsDescendants = true
	screen.ZIndex = 2
	Kit.corner(screen, UDim.new(0.04, 0))
	Kit.stroke(screen, Theme.Colors.ink, 3)
	screen.Parent = root
	local film = FilmPlayer.new(screen, FILM_ASPECT, Config.FILM_SECONDS, Config.FILM_FPS, 1)

	local title = Kit.label(root, {
		name = "Title",
		size = UDim2.fromScale(1 - 2 * FILM_SIDE, y(TITLE_TALL)),
		position = UDim2.fromScale(0.5, y(TITLE_TOP)),
		anchor = Vector2.new(0.5, 0),
		color = Theme.Colors.heading,
		font = "title",
		stroke = true,
		minText = 12,
		maxText = 34,
	})
	title.ZIndex = 2
	local line = Kit.label(root, {
		name = "Line",
		size = UDim2.fromScale(1 - 2 * FILM_SIDE, y(LINE_TALL)),
		position = UDim2.fromScale(0.5, y(LINE_TOP)),
		anchor = Vector2.new(0.5, 0),
		stroke = true,
		minText = 10,
		maxText = 24,
	})
	line.ZIndex = 2

	-- The films owned: one tile a film, then "7 of 14 films".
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
	local tiles: { Frame } = {}
	for index = 1, #Config.FILM_TITLES do
		local tile = Instance.new("Frame")
		tile.Name = `Film{index}`
		tile.SizeConstraint = Enum.SizeConstraint.RelativeYY
		tile.Size = UDim2.fromScale(0.62, 0.9)
		tile.LayoutOrder = index
		tile.ZIndex = 2
		Kit.surface(tile, EMPTY_TILE, EMPTY_TILE, UDim.new(0.2, 0), 1)
		tile.Parent = row
		table.insert(tiles, tile)
	end
	local count = Kit.label(row, {
		name = "Count",
		size = UDim2.fromScale(4.4, 1),
		color = Theme.Colors.heading,
		stroke = true,
		minText = 9,
		maxText = 22,
		order = #Config.FILM_TITLES + 1,
	})
	count.SizeConstraint = Enum.SizeConstraint.RelativeYY
	count.ZIndex = 2

	-- The ribbon: NEW FILM! in cream on red velvet, over the card's top.
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.new(0.5, 0, 0, OUTLINE)
	ribbon.Size = UDim2.new(0.5, 0, y(0.12), -OUTLINE)
	ribbon.ZIndex = 3
	Kit.surface(ribbon, Theme.Colors.velvetTop, Theme.Colors.velvetBottom, UDim.new(0.3, 0), OUTLINE)
	ribbon.Parent = root
	local ribbonLabel = Kit.label(ribbon, {
		name = "Label",
		text = "NEW FILM!",
		size = UDim2.fromScale(0.86, 0.78),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.creamTop,
		font = "title",
		stroke = true,
		minText = 12,
		maxText = 40,
	})
	ribbonLabel.ZIndex = 3

	local made: Banner = {
		gui = gui,
		root = root,
		scale = scale,
		player = film,
		screen = screen,
		title = title,
		line = line,
		tiles = tiles,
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

local function paintTiles(view: Banner, owned: number)
	for index, tile in view.tiles do
		local top, bottom = EMPTY_TILE, EMPTY_TILE
		if index == owned then
			top, bottom = Theme.Colors.velvetTop, Theme.Colors.velvetBottom
		elseif index < owned then
			top, bottom = OWNED_TOP, Theme.Colors.gold
		end
		Kit.gradient(tile, top, bottom)
	end
end

-- Shows one film won, then the next waiting (if any).
local function present(entry: Entry)
	showing = true
	local view = banner or build()
	banner = view
	fit(view) -- the goal chip may have come or gone since
	local reel = FilmReels.byTitle[entry.title]
	view.title.Text = string.upper(entry.title)
	view.line.Text = if os.clock() - entry.at <= FRESH_SECONDS then NEW_TEXT else LATE_TEXT
	view.count.Text = `{entry.owned} of {entry.total} films`
	paintTiles(view, entry.owned)
	view.root.Visible = true
	view.root.GroupTransparency = 1
	local animate = moving()
	view.scale.Scale = if animate then 0.6 else 1
	Kit.tween(view.root, "fade", Theme.Tweens.slide, { GroupTransparency = 0 })
	if animate then
		Kit.tween(view.scale, "scale", Theme.Tweens.open, { Scale = 1 })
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

	task.delay(SHOW_SECONDS, function()
		local out = Kit.tween(view.root, "fade", Theme.Tweens.fade, { GroupTransparency = 1 })
		out.Completed:Wait()
		if connection then
			connection:Disconnect()
		end
		view.root.Visible = false
		view.player.blank()
		showing = false
	end)
end

-- Looks whether the next film won can show: not before the goal's own
-- cheer, not while something else has the screen (a toast after
-- WAIT_SECONDS of that), one at a time.
local function step()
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
