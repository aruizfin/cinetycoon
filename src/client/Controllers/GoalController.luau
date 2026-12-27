--!strict
-- GoalController: the NEXT GOAL chip (D-054, docs/24-GOALS.md). [MVP]
--
-- Playtest 2026-12-09, finding 1: after the 5-step guide a new player had
-- nothing to aim for. The chip, top centre right under the cash, shows one
-- goal at a time from Logic/GoalChain ("Hire a Cleaner", "Reach 20
-- seats"), its reward and how far along it is:
--
--   * The bar: a count ("13/16 seats", "Lv 1/3", "Best show: 14/20") or,
--     for a goal that is one thing to buy, your cash toward its price
--     ("$312 / $400", then "Ready to buy!"). The chip's outline turns gold
--     while you can pay for the next step.
--   * The reward: cash ("+$750"), or a star and AWARD for a late goal that
--     wins a golden statue instead (D-093). The YOU WON AN AWARD! banner
--     (AwardController) shows it when it is won.
--   * A red NEW FILM pill by the reward when the goal also wins a film the
--     player doesn't own yet (D-083, docs/34-FILM-UNLOCKS.md); the header
--     says GOAL 2/27 then, to leave it room. The NEW FILM banner
--     (NewFilmController) shows the film when it is won. "Earn 3 cinema
--     stars" has a PELLICANO pill there: it brings the star guest who only
--     visits a cinema with 3 stars (D-103, HeadlinerController).
--   * A tap takes you there: build mode on the right tab (seats, screens),
--     on the land's price tags, the Upgrades or Staff menu at the goal's
--     card, lit up in gold, or the naming card (the first goal, D-058).
--     "Get 20 guests into one show" and "Sell 25 tickets" have no one
--     place: a tap says how (sell tickets yourself or train the Cashier,
--     keep the seats clean). "Train all 3 staff" opens the card of the one
--     furthest behind, "Put 10 things on Floor 2" build mode up there
--     (D-093).
--   * When the server says a goal is done (the GoalDone remote) the chip
--     cheers: GOAL DONE!, a green flash, the reward's coins fly to the
--     cash, a "ka-ching" (an award: no coins, its banner comes after);
--     then the next goal pops in as NEW GOAL! Done
--     while the chip is hidden (a menu or build mode open, where most
--     goals get done), a toast says so at once, and the next goal pops in
--     as NEW GOAL! when the chip comes back.
--
-- It folds to its icon while the player watches a film in its room (D-098,
-- Logic/GoalFold), so the film's title and the guests' jokes show. A tap on
-- the icon opens it for a few seconds; a goal done opens it for its cheer.
--
-- It hides while the guide's steps show (the guide's last card points at
-- it), in build mode, while a menu is open and once every goal is done.
-- Toasts sit under it while it shows. It slides right, clear of Roblox's
-- chat window, when the two would meet (Logic/ScreenDodge).
--
-- Display only: the server judges and pays every goal (Systems/Goals) and
-- puts the goal shown on Player attributes (GoalId, GoalNumber,
-- GoalProgress, GoalTarget, GoalCost, GoalFilm). Nothing here can finish
-- one.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local AwardCard = require(Logic:WaitForChild("AwardCard"))
local CardPictures = require(Logic:WaitForChild("CardPictures"))
local Format = require(Logic:WaitForChild("Format"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))
local GoalFold = require(Logic:WaitForChild("GoalFold"))
local HeadlinerWords = require(Logic:WaitForChild("HeadlinerWords"))
local ScreenDodge = require(Logic:WaitForChild("ScreenDodge"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local CinemaLightController = require(Controllers:WaitForChild("CinemaLightController"))
local HeadlinerController = require(Controllers:WaitForChild("HeadlinerController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Client = Controllers.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local NameCard = require(Ui:WaitForChild("NameCard"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

-- With the HUD and the guide's card: over the menus' dark backdrop (3),
-- under the toasts (5), which sit under the chip while it shows.
local GUI_ORDER = 4
local CHECK_SECONDS = 0.25 -- how often it looks at what hides it, and at the chat
local CHEER_SECONDS = 2.2 -- GOAL DONE! on the chip
local CHEER_SECONDS_QUEUED = 1.2 -- when more done goals wait their turn (/goals N)
local NEW_SECONDS = 2.5 -- the header says NEW GOAL! this long
local COINS = 6
local COIN_SECONDS = 0.55
local SOUND_VOLUME = 0.6
local LAND_HINT = "Tap a price tag to buy that land."
local BOOTH_HINT = "Sell tickets yourself or train your Cashier, and keep the seats clean!"
local TICKETS_HINT = "Your tickets and your Cashier's both count. Keep the seats clean!"
local FIRST_TICKETS_HINT = "Press Sell ticket at your booth when a guest waits there." -- no Cashier yet
local FILM_PILL = "NEW FILM"
local AWARD_PILL = "AWARD"
local LAST_TEXT = "Every goal done! Keep growing your cinema."
local GOAL_ATTRIBUTES: { [string]: true } = {
	GoalId = true,
	GoalNumber = true,
	GoalProgress = true,
	GoalTarget = true,
	GoalCost = true,
	GoalFilm = true,
	CinemaAppeal = true, -- the way to the star a goal wants (Systems/Appeal)
	Headliner = true, -- the PELLICANO pill (D-103)
}

type Chip = {
	gui: ScreenGui,
	button: TextButton,
	disc: Frame,
	icon: GuiObject,
	body: Frame, -- all but the icon: gone while it is folded (D-098)
	header: TextLabel,
	goal: TextLabel,
	reward: Frame,
	rewardIcon: GuiObject, -- a coin
	prize: ImageLabel, -- the award itself, in the coin's place (D-093)
	prizeId: string?, -- the award it shows
	rewardLabel: TextLabel,
	pill: Frame, -- NEW FILM (D-083) or PELLICANO (D-103)
	pillLabel: TextLabel,
	track: Frame,
	fill: Frame,
	bar: TextLabel,
	width: number, -- px, set by layout
	height: number,
	headerWidth: number, -- px the header has without the pill
	pillSpace: number, -- px the pill takes from it
	share: number, -- how full the bar is drawn
	shift: number, -- px right of the middle, clear of the chat (dodge)
	fold: GoalFold.State,
	folding: Tween?, -- on its way to `position` and `size`
	position: UDim2?, -- where it is, or goes
	size: UDim2?,
}

type Cheer = { goal: GoalChain.Goal, reward: number }

local player = Players.LocalPlayer

local GoalController = {}

local chip: Chip? = nil
local shown = false -- the chip is on screen
local cheers: { Cheer } = {} -- goals done while it showed, waiting their turn to cheer
local cheering: Cheer? = nil
local lastShownId: string? = nil -- the goal the chip showed last
local newUntil = 0 -- os.clock() until the header says NEW GOAL!
local peekUntil = 0 -- os.clock() until a tap on the folded chip keeps it open
local cash = 0

local function attribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- The staff's levels, as the server shows them on the player.
local function staffLevels(): { [string]: number }
	local levels: { [string]: number } = {}
	for _, id in GoalChain.STAFF do
		levels[id] = attribute(`Upgrade_{id}`)
	end
	return levels
end

-- The goal the server shows now: nil before it judged the cinema, and once
-- every goal is done.
local function liveGoal(): GoalChain.Goal?
	local id = player:GetAttribute("GoalId")
	return if type(id) == "string" then GoalChain.byId[id] else nil
end

-- Something else has the screen: the guide's steps, build mode, a menu.
local function busy(): boolean
	return TutorialController.isRunning() or BuildController.isOpen() or Panels.current() ~= nil
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- CHIP -------------------------------------------------------------------------------

-- A cream card like the guide's (D-035): a gold disc with the goal's icon,
-- "NEXT GOAL 3/17" over the goal, the reward in a gold pill, and the bar.
local function buildChip(): Chip
	local gui = Kit.screenGui("Goals", GUI_ORDER)
	local button = Instance.new("TextButton")
	button.Name = "NextGoal"
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Visible = false -- `place` puts it on the screen
	Kit.surface(button, Theme.Colors.creamTop, Theme.Colors.creamBottom, UDim.new(0, 14))
	button.Parent = gui

	local gold = Theme.Buttons.gold
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	Kit.surface(disc, gold.top, gold.bottom, UDim.new(0.5, 0), 2)
	disc.Parent = button
	local icon = Kit.icon(disc, "star", {
		size = UDim2.fromScale(0.7, 0.7),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	})

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = button
	local header = Kit.label(body, {
		name = "Header",
		align = Enum.TextXAlignment.Left,
		color = Theme.Cards.dim,
		font = "title",
		minText = 8,
		maxText = 18,
	})
	local goal = Kit.label(body, {
		name = "Goal",
		align = Enum.TextXAlignment.Left,
		color = Theme.Cards.text,
		minText = 9,
		maxText = 24,
	})

	local reward = Instance.new("Frame")
	reward.Name = "Reward"
	reward.AnchorPoint = Vector2.new(1, 0)
	Kit.surface(reward, gold.top, gold.bottom, UDim.new(0.5, 0), 2)
	reward.Parent = body
	local coin = Kit.icon(reward, "coin", {
		name = "Coin",
		size = UDim2.fromScale(1.2, 1.2),
		position = UDim2.fromScale(0, 0.5),
		anchor = Vector2.new(0.35, 0.5),
	})
	coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coin.ZIndex = 2
	local prize = Instance.new("ImageLabel")
	prize.Name = "Prize"
	prize.BackgroundTransparency = 1
	prize.AnchorPoint = Vector2.new(0.4, 0.55)
	prize.Position = UDim2.fromScale(0, 0.5)
	prize.Size = UDim2.fromScale(1.6, 1.6)
	prize.SizeConstraint = Enum.SizeConstraint.RelativeYY
	prize.ScaleType = Enum.ScaleType.Fit
	prize.ZIndex = 2
	prize.Visible = false
	prize.Parent = reward
	local rewardLabel = Kit.label(reward, {
		name = "Amount",
		size = UDim2.fromScale(0.76, 0.9), -- 13 px on a phone (11 at 0.78)
		position = UDim2.fromScale(0.6, 0.52),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		font = "title",
		minText = 8,
		maxText = 18,
	})

	-- NEW FILM: red velvet like the theatre's seats, left of the reward. Or
	-- PELLICANO, on the goal that brings him: a goal never has both.
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Visible = false
	Kit.surface(pill, Theme.Colors.velvetTop, Theme.Colors.velvetBottom, UDim.new(0.5, 0), 2)
	pill.Parent = body
	local pillLabel = Kit.label(pill, {
		name = "Label",
		text = FILM_PILL,
		size = UDim2.fromScale(0.84, 0.86),
		position = UDim2.fromScale(0.5, 0.54),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.creamTop,
		font = "title",
		minText = 8,
		maxText = 16,
	})

	local track = Instance.new("Frame")
	track.Name = "Track"
	Kit.surface(track, Theme.Colors.cardTop, Theme.Colors.cardBottom, UDim.new(0.5, 0), 2)
	track.Parent = body
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Visible = false
	Kit.gradient(fill, Theme.Buttons.go.top, Theme.Buttons.go.bottom)
	Kit.corner(fill, UDim.new(0.5, 0))
	fill.Parent = track
	local bar = Kit.label(track, {
		name = "Bar",
		size = UDim2.fromScale(0.94, 0.82),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		minText = 8,
		maxText = 16,
	})
	bar.ZIndex = 2
	-- Kit.label's TextWrapped stays on: turning it off turns TextScaled off
	-- too, and every line then drew at 8 px (PR 55's Studio test). Scaled
	-- text in a row this flat stays on one line and shrinks to fit instead.

	gui.Parent = player:WaitForChild("PlayerGui")
	return {
		gui = gui,
		button = button,
		disc = disc,
		icon = icon,
		body = body,
		header = header,
		goal = goal,
		reward = reward,
		rewardIcon = coin,
		prize = prize,
		prizeId = nil,
		rewardLabel = rewardLabel,
		pill = pill,
		pillLabel = pillLabel,
		track = track,
		fill = fill,
		bar = bar,
		width = 0,
		height = 0,
		headerWidth = 0,
		pillSpace = 0,
		share = 0,
		shift = 0,
		fold = GoalFold.new(),
		folding = nil,
		position = nil,
		size = nil,
	}
end

-- The reward pill's picture: a coin, or the award the goal wins (its card's
-- picture; the star icon until that is uploaded).
local function showPrize(view: Chip, award: string?)
	if view.prizeId ~= award then
		view.prizeId = award
		local page: string?, x, y, w, h = nil, 0, 0, 0, 0
		if award then
			page, x, y, w, h = CardPictures.find(award)
		end
		view.prize.Image = page or ""
		view.prize.ImageRectOffset = Vector2.new(x, y)
		view.prize.ImageRectSize = Vector2.new(w, h)
		view.prize.Visible = page ~= nil
		view.rewardIcon.Visible = page == nil
	end
	Kit.setIcon(view.rewardIcon, if award then "star" else "coin")
end

-- The header's width: less the pill's room while it shows.
local function fitHeader(view: Chip)
	local width = view.headerWidth - (if view.pill.Visible then view.pillSpace else 0)
	view.header.Size = UDim2.fromOffset(math.max(width, 0), math.floor(view.height * 0.23))
end

-- Puts the chip where it belongs: whole, or folded to its icon (D-098). It
-- slides there with `slide` (never with Reduced Motion, nor while hidden),
-- else it is there at once. The words go before it folds and come back once
-- it is open.
local function place(view: Chip, slide: boolean)
	local folded = view.fold.folded
	local offset, width = GoalFold.place(view.width, view.height, view.shift, folded)
	local position = UDim2.new(0.5, offset, 0, Theme.PADDING)
	local size = UDim2.fromOffset(width, view.height)
	if position == view.position and size == view.size and (slide or view.folding == nil) then
		return -- there, or on its way
	end
	view.position, view.size = position, size
	if view.folding then
		view.folding:Cancel()
		view.folding = nil
	end
	if not slide or not shown or GuiService.ReducedMotionEnabled then
		view.button.Position = position
		view.button.Size = size
		view.body.Visible = not folded
		return
	end
	view.body.Visible = false
	local tween = Kit.tween(view.button, "fold", Theme.Tweens.slide, { Position = position, Size = size })
	view.folding = tween
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and view.folding == tween then
			view.folding = nil
			view.body.Visible = not folded
		end
	end)
end

-- Folds the chip while the player watches a film in its room, and opens it
-- for news and after the film. For a cheer it is open at once: the reward's
-- coins fly from where its pill is.
local function fold(view: Chip)
	local now = os.clock()
	local news = cheering ~= nil or now < newUntil or now < peekUntil or TutorialController.pointsAtGoal()
	GoalFold.step(view.fold, now, CinemaLightController.isWatching(), news)
	place(view, cheering == nil)
end

-- Sizes the chip from the screen: 56 to 72 px tall (a tap target on a
-- phone), about 5.6 times as wide, at most half the screen.
local function layout(view: Chip)
	local size = view.gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local height = math.floor(math.clamp(size.Y * 0.115, 56, 72))
	local widest = math.min(440, math.max(size.X * 0.5, 300), size.X - 2 * Theme.PADDING)
	local width = math.floor(math.clamp(height * 5.6, math.min(280, widest), widest))
	if width == view.width and height == view.height then
		return
	end
	view.width, view.height = width, height
	place(view, false)
	local pad = math.floor(height * 0.1)
	local disc = height - 2 * pad
	view.disc.Size = UDim2.fromOffset(disc, disc)
	view.disc.Position = UDim2.fromOffset(pad, pad)
	local left = pad + disc + math.floor(height * 0.14)
	local inner = width - left - pad
	local rewardWidth = math.floor(math.max(width * 0.24, height * 1.2))
	view.reward.Size = UDim2.fromOffset(rewardWidth, math.floor(height * 0.28))
	view.reward.Position = UDim2.fromOffset(width - pad, math.floor(height * 0.05))
	-- The pill: as tall as the reward, 1.4 chip heights wide (NEW FILM's
	-- letters about 13 px on a phone), a small gap left of it.
	local gap = math.max(math.floor(pad * 0.8), 3)
	local pillWidth = math.floor(height * 1.4)
	view.pill.Size = UDim2.fromOffset(pillWidth, math.floor(height * 0.28))
	view.pill.Position = UDim2.fromOffset(width - pad - rewardWidth - gap, math.floor(height * 0.05))
	-- Rows: header 6-29%, goal 32-63%, bar 65-93% (the bar's words were
	-- 10 px on a phone at 67-91%).
	view.headerWidth = inner - rewardWidth - pad
	view.pillSpace = pillWidth + gap
	fitHeader(view)
	view.header.Position = UDim2.fromOffset(left, math.floor(height * 0.06))
	view.goal.Size = UDim2.fromOffset(inner, math.floor(height * 0.31))
	view.goal.Position = UDim2.fromOffset(left, math.floor(height * 0.32))
	view.track.Size = UDim2.fromOffset(inner, math.floor(height * 0.28))
	view.track.Position = UDim2.fromOffset(left, math.floor(height * 0.65))
	if shown then
		ToastController.setTopOffset(height + Theme.PADDING, "goal")
	end
end

-- Where Roblox's chat is (its messages and the box you type in), in px
-- under the top bar: the space of AbsolutePosition. Empty when it is off.
local function chatRects(): { ScreenDodge.Rect }
	local rects: { ScreenDodge.Rect } = {}
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window and window.Enabled then
		local at, size = window.AbsolutePosition, window.AbsoluteSize
		table.insert(rects, { x = at.X, y = at.Y, w = size.X, h = size.Y })
	end
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if bar and bar.Enabled then
		local at, size = bar.AbsolutePosition, bar.AbsoluteSize
		table.insert(rects, { x = at.X, y = at.Y, w = size.X, h = size.Y })
	end
	return rects
end

-- Slides the chip sideways just clear of the chat (Roblox draws its chat
-- over the game and takes clicks there), or back to the middle. Never off
-- the screen: on a screen too narrow to clear the chat it stops at the
-- edge, partly under the chat, still readable and tappable beside it.
local function dodge(view: Chip)
	local origin, size = view.gui.AbsolutePosition, view.gui.AbsoluteSize
	local rect = {
		x = origin.X + (size.X - view.width) / 2,
		y = origin.Y + Theme.PADDING,
		w = view.width,
		h = view.height,
	}
	local slack = math.max(0, math.floor((size.X - view.width) / 2) - Theme.PADDING)
	local wanted = ScreenDodge.shift(rect, chatRects(), origin.X + size.X)
	view.shift = math.clamp(math.floor(wanted + 0.5), -slack, slack)
	place(view, view.folding ~= nil) -- a fold on its way goes on
end

local function show(view: Chip, on: boolean)
	if on == shown then
		return
	end
	shown = on
	view.button.Visible = on
	if not on then
		view.fold = GoalFold.new() -- it comes back open
		place(view, false)
	end
	ToastController.setTopOffset(if on then view.height + Theme.PADDING else 0, "goal")
end

-- Draws the goal being cheered, or the goal the server shows now; hides
-- the chip when something else has the screen or no goal is left.
local function render()
	local view = chip
	if view == nil then
		return
	end
	local entry = cheering
	local goal = if entry then entry.goal else liveGoal()
	if goal == nil or busy() then
		show(view, false)
		return
	end
	show(view, true)
	local count = #GoalChain.CHAIN
	local number = GoalChain.number(goal.id) or attribute("GoalNumber")
	if entry == nil and goal.id ~= lastShownId then
		-- A goal the chip has not shown yet: after one done, NEW GOAL!
		if lastShownId ~= nil then
			newUntil = os.clock() + NEW_SECONDS
		end
		lastShownId = goal.id
		Kit.pop(view.button, 1.08)
		Kit.flash(view.button, Theme.Colors.gold)
	end

	-- The goal wins a film the player doesn't own yet (D-083): the server
	-- says which (GoalFilm). Or it brings the headliner, who hasn't come yet
	-- (D-103). Not while it cheers: a banner shows what it won.
	local film = player:GetAttribute("GoalFilm")
	local pill: string? = nil
	if entry == nil and type(film) == "string" and film ~= "" then
		pill = FILM_PILL
	elseif entry == nil and goal.headliner then
		pill = HeadlinerWords.pill(HeadlinerController.star())
	end
	if pill then
		setText(view.pillLabel, pill)
	end
	if view.pill.Visible ~= (pill ~= nil) then
		view.pill.Visible = pill ~= nil
		fitHeader(view)
	end
	local header = if pill then `GOAL {number}/{count}` else `NEXT GOAL {number}/{count}`
	if entry then
		header = "GOAL DONE!"
	elseif os.clock() < newUntil then
		header = if pill then "NEW GOAL!" else `NEW GOAL! {number}/{count}`
	end
	setText(view.header, header)
	view.header.TextColor3 = if entry then Theme.Cards.nextValue else Theme.Cards.dim
	setText(view.goal, goal.text)
	Kit.setIcon(view.icon, if entry then "check" else goal.icon)
	showPrize(view, goal.award)
	setText(
		view.rewardLabel,
		if goal.award then AWARD_PILL else `+{Format.price(if entry then entry.reward else goal.reward)}`
	)

	local cost = if entry then 0 else attribute("GoalCost")
	local share, words = 1, "DONE!"
	if entry == nil then
		local star = if goal.kind == "stars" then Config.Appeal.stars[goal.target] else nil
		local appeal = if star then { points = attribute("CinemaAppeal"), needed = star } else nil
		share, words = GoalChain.barOf(goal, attribute("GoalProgress"), cost, cash, Format.price, appeal)
	end
	setText(view.bar, words)
	if math.abs(share - view.share) > 0.001 then
		view.share = share
		view.fill.Visible = share > 0
		Kit.tween(view.fill, "size", Theme.Tweens.count, { Size = UDim2.fromScale(share, 1) })
	end
	Kit.highlight(view.button, cost > 0 and cash >= cost)
	fold(view)
end

-- CHEERS ------------------------------------------------------------------------------

-- The reward's coins fly from the chip's gold pill to the cash (not with
-- Reduced Motion, nor the Settings' EFFECTS LOW).
local function coinBurst(view: Chip)
	local pill = HudController.cashPill()
	if GuiService.ReducedMotionEnabled or PlayerSettings.lowEffects() or pill == nil then
		return
	end
	local origin = view.gui.AbsolutePosition
	local from = view.reward.AbsolutePosition + view.reward.AbsoluteSize / 2 - origin
	local pillHeight = pill.AbsoluteSize.Y
	local to = pill.AbsolutePosition + Vector2.new(pillHeight * 0.25, pillHeight / 2) - origin -- its coin
	local size = math.floor(view.height * 0.4)
	local burst = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fly = TweenInfo.new(COIN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for index = 1, COINS do
		local coin = Kit.icon(view.gui, "coin", {
			name = "RewardCoin",
			size = UDim2.fromOffset(size, size),
			position = UDim2.fromOffset(from.X, from.Y),
			anchor = Vector2.new(0.5, 0.5),
		})
		coin.ZIndex = 5
		local spread = Vector2.new(math.random(-size, size), math.random(-size, 0))
		task.delay((index - 1) * 0.06, function()
			if coin.Parent == nil then
				return
			end
			local out = from + spread
			local first = Kit.tween(coin, "move", burst, { Position = UDim2.fromOffset(out.X, out.Y) })
			first.Completed:Once(function()
				local second = Kit.tween(coin, "move", fly, {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(size * 0.6, size * 0.6),
				})
				second.Completed:Once(function()
					Kit.forget(coin)
					coin:Destroy()
					if index == COINS then
						Kit.pop(pill, 1.15)
					end
				end)
			end)
		end)
	end
end

local function ching()
	local camera = Workspace.CurrentCamera
	if camera then
		SoundBank.play(Config.ServiceSounds.ticketSale, camera, { volume = SOUND_VOLUME })
	end
end

-- What a goal done won, in words: "+$750", "You won The Pellicano!" or
-- "You won the Golden Nacho!"
local function wonText(entry: Cheer): string
	local award = entry.goal.award
	local def = if award then BuildCatalog.byId[award] else nil
	return if def then `You won {AwardCard.inWords(def.name)}!` else `+{Format.price(entry.reward)}`
end

-- A goal done while the chip is hidden: a toast says it now.
local function toastDone(entry: Cheer)
	ToastController.showQuiet(`Goal done: {entry.goal.text}! {wonText(entry)}`, "success")
	ching()
	if GoalChain.number(entry.goal.id) == #GoalChain.CHAIN then
		ToastController.showQuiet(LAST_TEXT, "success")
	end
end

local update: () -> ()

local function startCheer(view: Chip, entry: Cheer)
	cheering = entry
	render()
	Kit.flash(view.button, Theme.Colors.go)
	Kit.pop(view.button, 1.1)
	Kit.pop(view.reward, 1.3)
	ching()
	if entry.reward > 0 then
		coinBurst(view)
	end
	task.delay(if #cheers > 0 then CHEER_SECONDS_QUEUED else CHEER_SECONDS, function()
		if cheering ~= entry then
			return
		end
		cheering = nil
		-- Whatever comes next pops in as NEW GOAL!, even if the server's
		-- next goal arrived before this cheer did.
		lastShownId = entry.goal.id
		-- None left: the chain's last goal, or for a save that had done the
		-- others before, one of the 2 goals D-083 added.
		if #cheers == 0 and liveGoal() == nil then
			ToastController.showQuiet(LAST_TEXT, "success")
		end
		update()
	end)
end

function update()
	local view = chip
	if view == nil then
		return
	end
	if cheering == nil and #cheers > 0 then
		if busy() then
			-- Hidden before their turn came: toasts say it instead.
			for _, entry in cheers do
				toastDone(entry)
			end
			table.clear(cheers)
		else
			startCheer(view, table.remove(cheers, 1) :: Cheer)
			return
		end
	end
	render()
	if shown then
		dodge(view)
	end
end

local function onGoalDone(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local id, reward = data.id, data.reward
	if type(id) ~= "string" or type(reward) ~= "number" then
		return
	end
	local goal = GoalChain.byId[id]
	if goal == nil then
		return
	end
	local entry: Cheer = { goal = goal, reward = reward }
	if shown and not busy() then
		table.insert(cheers, entry)
	else
		toastDone(entry)
	end
	update()
end

-- A tap: off to where the goal is done. On the folded chip it only opens it
-- for a moment: an icon alone doesn't say where it would take you.
local function onTap()
	local view = chip
	local goal = liveGoal()
	if view == nil or goal == nil or cheering ~= nil then
		return
	end
	Kit.press(view.button)
	if view.fold.folded then
		peekUntil = os.clock() + GoalFold.PEEK_SECONDS
		update()
		return
	end
	local go = goal.go
	if Config.Upgrades[go] then
		HudController.openCard(go)
	elseif go == "Land" then
		BuildController.openOnLand(LAND_HINT) -- framed so every price tag shows (round 3, finding 3)
	elseif go == "Name" then
		NameCard.open() -- the first goal: name your cinema (D-058)
	elseif go == "Booth" then
		-- A full show or tickets sold have no one place to go (D-083).
		local alone = goal.kind == "tickets" and (staffLevels().Cashier or 0) < 1
		ToastController.show(
			if alone then FIRST_TICKETS_HINT elseif goal.kind == "tickets" then TICKETS_HINT else BOOTH_HINT,
			"info"
		)
	elseif go == "Staff" then
		HudController.openCard(GoalChain.behind(staffLevels())) -- the one to train next (D-093)
	elseif go == "Upstairs" then
		BuildController.openUpstairs() -- Floor 2 (D-093)
	else
		BuildController.openOn(go)
	end
	update()
end

local function watchCash()
	local value = player:WaitForChild("leaderstats"):WaitForChild("Cash")
	if not value:IsA("NumberValue") then
		return
	end
	cash = value.Value
	value.Changed:Connect(function(amount: number)
		cash = amount
		update()
	end)
	update()
end

-- How far down the chip reaches, in px under the top bar (the space of
-- AbsolutePosition), whether or not something hides it now; 0 with no goal
-- to show. The NEW FILM and award banners (NewFilmController,
-- AwardController) start below it.
function GoalController.bottom(): number
	local view = chip
	if view == nil or (cheering == nil and liveGoal() == nil) then
		return 0
	end
	return view.gui.AbsolutePosition.Y + Theme.PADDING + view.height
end

-- What the chip covers now, in px under the top bar (the space of
-- AbsolutePosition); nil while it doesn't show. The name over a worker of
-- yours keeps clear of it (StaffController).
function GoalController.box(): Rect?
	local view = chip
	if view == nil or not shown then
		return nil
	end
	local from = view.button.AbsolutePosition
	return Rect.new(from, from + view.button.AbsoluteSize)
end

-- Whether a done goal still waits for its GOAL DONE!: goals done together
-- cheer one after the other, and an award's banner comes after its own
-- (AwardController).
function GoalController.cheersLater(goalId: string): boolean
	for _, entry in cheers do
		if entry.goal.id == goalId then
			return true
		end
	end
	return false
end

function GoalController.init() end

function GoalController.start()
	local view = buildChip()
	chip = view
	view.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout(view)
	end)
	layout(view)
	view.button.Activated:Connect(onTap)
	player.AttributeChanged:Connect(function(name: string)
		if GOAL_ATTRIBUTES[name] then
			update()
		end
	end)
	Panels.onChanged(function()
		update()
	end)
	BuildController.onChanged(function()
		update()
	end)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoalDone")
	assert(remote:IsA("RemoteEvent"), "GoalDone must be a RemoteEvent")
	remote.OnClientEvent:Connect(onGoalDone)
	task.spawn(watchCash)
	-- The guide ending and the chat opening fire nothing here: look often.
	task.spawn(function()
		while true do
			local ok, problem = pcall(update :: () -> any)
			if not ok then
				warn(`[Goals] chip update failed: {problem}`)
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return GoalController
