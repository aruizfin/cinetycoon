--!strict
-- StarsController: the cinema's stars on screen (D-082, PROPOSED;
-- docs/33-CINEMA-STARS.md). [Release, built early]
--
--   * The stars chip, right of the cash in Roblox's top bar row, a dark
--     plate in a brass rim: five stars, the ones earned gold, and the sales
--     bonus ("+15%"). Where the row has no room for five (a phone), one
--     star, the count and the bonus ("⭐3 +15%"), or on the narrowest screens
--     one star and the count (Logic/TopRow, which also moves the cash). A
--     tap opens the Cinema stars card.
--   * In build mode the chip is the appeal meter: the count and a bar to the
--     next star ("720/1000"), so each decoration placed shows what it did
--     (the catalog's cards say what each would add: CatalogDrawer). A tap
--     there says the rules in a toast.
--   * The Cinema stars card (Panels): the five stars, the bonus, what the
--     next star needs over a bar with the appeal on it, Decorate beside it
--     (build mode on the Decor tab), the two rules and, where a phone held
--     sideways leaves room without a scroll bar, what the headliner wants.
--   * A star earned: it is stamped on the chip, which lights up gold with a
--     fanfare, and a moment later the banner says "3-star cinema!" once
--     build mode and the guide are closed (most stars are earned in build
--     mode, and the banner would cover UNDO and DONE). A star lost (a
--     decoration sold) gets a toast.
--   * The headliner, Ciak Ciak Pellicano, only visits a 3-star cinema (D-103,
--     Logic/Headliner): the first star's banner tells the player so, the
--     third's that he is on the way (Logic/HeadlinerWords).
--
-- It hides while the new-player guide runs (a new player has enough to
-- read) and until the server has counted the cinema. Display only: the
-- server counts the stars from the layout and pays the bonus
-- (Systems/Appeal: the CinemaStars and CinemaAppeal attributes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local Appeal = require(Logic:WaitForChild("Appeal"))
local HeadlinerWords = require(Logic:WaitForChild("HeadlinerWords"))
local TopRow = require(Logic:WaitForChild("TopRow"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local HeadlinerController = require(Controllers:WaitForChild("HeadlinerController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))

local Client = Controllers.Parent
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local STARS_ATTRIBUTE = "CinemaStars"
local APPEAL_ATTRIBUTE = "CinemaAppeal"
local PANEL = "CinemaStars"
local TITLE = "Cinema stars"
local LIT, UNLIT = "star", "star_off" -- a star you have, and one you don't yet
local CHECK_SECONDS = 0.5 -- how often it looks at the guide and build mode
local STAR_SECONDS = 0.7 -- a new star lands on the chip and shines, then its banner comes
local ROW_MAX_WIDTH = 600
local BODY_ENDS = 6 -- px: a little air under the last line on a big screen
local GUEST_ROW_FROM = 194 -- px: a card's body this tall has room for the headliner's line too
local BONUS_COLOR = Theme.Colors.creamBottom -- on the chip's dark plate

type Chip = {
	button: TextButton,
	stars: { GuiObject },
	count: TextLabel,
	bonus: TextLabel,
	meter: Kit.Bar,
	words: TextLabel, -- on the meter
	face: TopRow.Face?, -- how it draws now
	building: boolean, -- build mode was open when it was placed
}

type RuleLine = { frame: Frame, icon: GuiObject, words: TextLabel }

type Card = {
	panel: Kit.Panel,
	starsRow: Frame,
	stars: { GuiObject },
	bonus: TextLabel,
	meterRow: Frame,
	meter: Frame,
	bar: Kit.Bar,
	appeal: TextLabel,
	next: TextLabel,
	rules: { RuleLine },
	guest: RuleLine, -- the headliner's line (D-103)
	decorate: TextButton,
}

local player = Players.LocalPlayer

local StarsController = {}

local chip: Chip? = nil
local card: Card? = nil
local known: number? = nil -- the stars last seen (nil: not counted yet)
local cheerFrom: number? = nil -- a star earned whose banner hasn't shown yet: the stars before it
local cheerAt = 0 -- os.clock(): not before this, the star is still landing on the chip

local function rules(): Appeal.Rules
	return Config.Appeal
end

-- The server's count: nil until it has counted the cinema.
local function starsNow(): number?
	local value = player:GetAttribute(STARS_ATTRIBUTE)
	return if type(value) == "number" then value else nil
end

local function appealNow(): number
	local value = player:GetAttribute(APPEAL_ATTRIBUTE)
	return if type(value) == "number" then value else 0
end

-- "15%": how much more every sale pays at `stars`.
local function percentText(stars: number): string
	local percent = (Appeal.multiplier(rules(), stars) - 1) * 100
	return `{math.floor(percent + 0.5)}%`
end

local function plural(count: number, word: string): string
	return if count == 1 then `{count} {word}` else `{count} {word}s`
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- How full the bar to the next star is (0 to 1) and its words ("720/1000";
-- "2140, top star" at the top).
local function meterOf(points: number): (number, string)
	local nextAt, floorAt = Appeal.nextStar(rules(), points)
	if nextAt == nil then
		return 1, `{points}, top star`
	end
	local share = math.clamp((points - floorAt) / math.max(1, nextAt - floorAt), 0, 1)
	return share, `{points}/{nextAt}`
end

-- CHIP ---------------------------------------------------------------------------------

local function buildChip(gui: ScreenGui): Chip
	local button = Instance.new("TextButton")
	button.Name = "CinemaStars"
	button.Text = ""
	button.AutoButtonColor = false
	button.Visible = false
	Kit.plate(button, "plaque")
	button.Parent = gui

	local stars: { GuiObject } = {}
	for index = 1, #rules().stars do
		local star = Kit.icon(button, UNLIT, { name = `Star{index}` })
		star.ZIndex = 2
		table.insert(stars, star)
	end
	local count = Kit.label(button, {
		name = "Count",
		anchor = Vector2.new(0, 0.5),
		align = Enum.TextXAlignment.Left,
		font = "title",
		minText = 9,
		maxText = 28, -- as big as the bonus next to it
	})
	count.ZIndex = 2
	local bonus = Kit.label(button, {
		name = "Bonus",
		anchor = Vector2.new(1, 0.5),
		align = Enum.TextXAlignment.Right,
		color = BONUS_COLOR,
		font = "title",
		minText = 9,
		maxText = 28,
	})
	bonus.ZIndex = 2

	local meter = Kit.bar(button, "Meter", "fill_gold")
	meter.frame.AnchorPoint = Vector2.new(0, 0.5)
	meter.frame.Visible = false
	meter.frame.ZIndex = 2
	local words = Kit.label(meter.frame, {
		name = "Words",
		size = UDim2.fromScale(0.9, 1),
		position = UDim2.fromScale(0.5, 0.48),
		anchor = Vector2.new(0.5, 0.5),
		font = "title",
		stroke = true, -- it lies over the gold and the dark
		minText = 8,
		maxText = 22,
	})
	words.ZIndex = 2

	return {
		button = button,
		stars = stars,
		count = count,
		bonus = bonus,
		meter = meter,
		words = words,
		face = nil,
		building = false,
	}
end

-- Puts the chip in the top bar row (TopRow: right of the cash pill and as
-- tall, clear of its 2x tag and of the settings gear), drawn the way the
-- room there allows.
local function place(view: Chip)
	local row = HudController.topRow()
	if row == nil then
		return -- not on screen yet
	end
	local building = BuildController.isOpen()
	local face: TopRow.Face, width = TopRow.chip(row, building)
	local height = row.pillHeight
	local sizes = TopRow.chipSizes(height)
	view.face = face
	view.building = building
	view.button.AnchorPoint = Vector2.new((width // 2) / width, 0.5) -- by its middle: it grows evenly
	view.button.Position = UDim2.new(0, row.chipLeft + width // 2, 0.5, 0)
	view.button.Size = UDim2.fromOffset(width, height)

	local middle = UDim.new(0.5, 0)
	local x = sizes.pad
	for index, star in view.stars do
		local shown = index == 1 or face == "full"
		star.Visible = shown
		if shown then
			Kit.box(star, x, math.floor((height - sizes.star) / 2), sizes.star, sizes.star)
			x += sizes.star + sizes.starGap
		end
	end
	view.count.Visible = face ~= "full"
	view.count.Size = UDim2.fromOffset(sizes.count, height)
	view.count.Position = UDim2.new(UDim.new(0, x), middle)
	view.bonus.Visible = face == "full" or face == "compact"
	view.bonus.Size = UDim2.fromOffset(sizes.bonus, height)
	view.bonus.Position = UDim2.new(UDim.new(1, -sizes.pad), middle)
	local meter = view.meter.frame
	meter.Visible = face == "meter"
	meter.Position = UDim2.new(UDim.new(0, sizes.mini - sizes.pad + sizes.inner), middle)
	meter.Size = UDim2.fromOffset(math.max(0, width - sizes.mini - sizes.inner), math.floor(height * 0.6))
end

-- What the chip says now; hidden before the count, during the guide and
-- until the player first needs it (HudReveal, D-100).
local function renderChip()
	local view = chip
	if view == nil then
		return
	end
	local stars = starsNow()
	local shown = stars ~= nil and not TutorialController.isRunning() and HudController.shows("Stars")
	if shown and not view.button.Visible then
		Kit.pop(view.button, 1.25)
	end
	view.button.Visible = shown
	if stars == nil or not shown then
		return
	end
	if view.face == nil or view.building ~= BuildController.isOpen() then
		place(view)
	end
	local full = view.face == "full"
	for index, star in view.stars do
		local lit = if full then index <= stars else stars > 0
		Kit.setIcon(star, if lit then LIT else UNLIT)
	end
	setText(view.count, tostring(stars))
	setText(view.bonus, `+{percentText(stars)}`)
	view.bonus.TextColor3 = if stars > 0 then BONUS_COLOR else Theme.Colors.textDim
	local share, words = meterOf(appealNow())
	view.meter.set(share)
	setText(view.words, words)
end

-- CARD ---------------------------------------------------------------------------------

local function widthLimit(object: GuiObject, width: number)
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(width, math.huge)
	limits.Parent = object
end

-- A line of small print, `height` px tall.
local function fitRule(line: RuleLine, height: number)
	line.frame.Size = UDim2.new(1, 0, 0, height)
	line.icon.Size = UDim2.fromOffset(math.floor(height * 1.45), math.floor(height * 1.45))
	line.words.Size = UDim2.new(1, -math.floor(height * 1.6), 1.2, 0)
end

-- Sizes the card's rows from its body's height, like the Welcome Back
-- card, so a phone's short card needs no scroll bar: the stars take what
-- the other rows leave (24 to 84 px). The rows and their gaps fit a body
-- 170 px tall, with the headliner's line 194; a phone held sideways gives
-- about 175 to 215.
-- `height` is the most the body can be (Kit.panel's hug); returns how tall
-- the rows came out.
local function fitCard(view: Card, height: number): number
	local guestFits = height >= GUEST_ROW_FROM
	view.guest.frame.Visible = guestFits
	local lines = #view.rules + (if guestFits then 1 else 0)
	local around = 18 + (2 + lines) * Theme.PADDING -- the body's padding, the gaps between the rows, 2 px spare
	local room = height - around
	local bonus = math.floor(math.clamp(room * 0.15, 20, 44))
	local meter = math.floor(math.clamp(room * 0.24, Theme.MIN_TAP, 76)) -- Decorate is as tall
	local rule = math.floor(math.clamp(room * 0.11, 16, 34))
	local starSize = math.floor(math.clamp(room - bonus - meter - lines * rule, 24, 84))
	view.starsRow.Size = UDim2.new(1, 0, 0, starSize)
	for _, star in view.stars do
		star.Size = UDim2.fromOffset(starSize, starSize)
	end
	view.bonus.Size = UDim2.new(1, 0, 0, bonus)
	view.meterRow.Size = UDim2.new(1, 0, 0, meter)
	local width = math.min(view.panel.width(), ROW_MAX_WIDTH)
	local button = math.floor(math.clamp(width * 0.36, 120, 220))
	view.decorate.Size = UDim2.new(0, button, 1, 0)
	view.meter.Size = UDim2.new(1, -(button + Theme.PADDING), 1, 0)
	for _, line in view.rules do
		fitRule(line, rule)
	end
	fitRule(view.guest, rule)
	return starSize + bonus + meter + lines * rule + around + BODY_ENDS
end

local function buildCard(): Card
	local panel = Panels.add(PANEL, TITLE)
	local body = panel.body
	local list = body:FindFirstChildOfClass("UIListLayout")
	if list then
		list.VerticalAlignment = Enum.VerticalAlignment.Center -- a tall card's spare room above and below
	end

	local starsRow = Instance.new("Frame")
	starsRow.Name = "Stars"
	starsRow.LayoutOrder = 1
	starsRow.BackgroundTransparency = 1
	starsRow.Size = UDim2.new(1, 0, 0, 60)
	starsRow.Parent = body
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.Parent = starsRow
	local stars: { GuiObject } = {}
	for index = 1, #rules().stars do
		table.insert(stars, Kit.icon(starsRow, UNLIT, { name = `Star{index}`, order = index }))
	end

	local bonus = Kit.label(body, {
		name = "Bonus",
		order = 2,
		size = UDim2.new(1, 0, 0, 30),
		color = Theme.Colors.heading,
		font = "title",
		maxText = 34,
	})
	widthLimit(bonus, ROW_MAX_WIDTH)

	-- What the next star needs, over a bar with the appeal on it, and
	-- Decorate beside them (fitCard sizes both): one row, so the card fits
	-- a phone held sideways.
	local meterRow = Instance.new("Frame")
	meterRow.Name = "MeterRow"
	meterRow.LayoutOrder = 3
	meterRow.BackgroundTransparency = 1
	meterRow.Size = UDim2.new(1, 0, 0, 56)
	widthLimit(meterRow, ROW_MAX_WIDTH)
	meterRow.Parent = body
	local meter = Instance.new("Frame")
	meter.Name = "Meter"
	meter.Size = UDim2.fromScale(0.62, 1)
	Kit.plate(meter, "card")
	meter.Parent = meterRow
	local nextLabel = Kit.label(meter, {
		name = "Next",
		size = UDim2.fromScale(0.92, 0.56),
		position = UDim2.fromScale(0.5, 0.02),
		anchor = Vector2.new(0.5, 0),
		color = Theme.Colors.ink,
		font = "title",
		maxText = 22,
	})
	local bar = Kit.bar(meter, "Bar", "fill_gold")
	bar.frame.AnchorPoint = Vector2.new(0.5, 0)
	bar.frame.Position = UDim2.fromScale(0.5, 0.52)
	bar.frame.Size = UDim2.fromScale(0.9, 0.38)
	local appeal = Kit.label(bar.frame, {
		name = "Appeal",
		size = UDim2.fromScale(0.94, 1.04),
		position = UDim2.fromScale(0.5, 0.48),
		anchor = Vector2.new(0.5, 0.5),
		font = "title",
		stroke = true, -- it lies over the gold and the dark
		minText = 8,
		maxText = 20,
	})
	appeal.ZIndex = 2

	local ruleTexts = {
		"Lights and decorations add appeal: the pricier, the more.",
		`Only the first {rules().perKind} of each one count, so mix them up!`,
	}
	-- A line of small print: its icon and its words.
	local function ruleLine(name: string, icon: string, text: string, order: number, color: Color3): RuleLine
		local line = Instance.new("Frame")
		line.Name = name
		line.LayoutOrder = order
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, 0, 0, 24)
		widthLimit(line, ROW_MAX_WIDTH)
		local mark = Kit.icon(line, icon, {
			position = UDim2.fromScale(0, 0.5),
			anchor = Vector2.new(0, 0.5),
		})
		local words = Kit.label(line, {
			text = text,
			position = UDim2.fromScale(1, 0.5),
			anchor = Vector2.new(1, 0.5),
			align = Enum.TextXAlignment.Left,
			color = color,
			maxText = 22,
		})
		words.Name = "Words"
		line.Parent = body
		return { frame = line, icon = mark, words = words }
	end
	local ruleLines: { RuleLine } = {}
	for index, text in ruleTexts do
		local icon = if index == 1 then "lamp" else "plant"
		table.insert(ruleLines, ruleLine(`Rule{index}`, icon, text, 3 + index, Theme.Colors.textDim))
	end
	-- renderCard writes it: how the headliner stands with this cinema.
	local guest = ruleLine("Guest", LIT, "", 4 + #ruleTexts, Theme.Colors.heading)

	local decorate = Kit.button(meterRow, {
		name = "Decorate",
		text = "Decorate",
		style = "gold",
		icon = "plant",
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		size = UDim2.fromScale(0.36, 1),
		maxText = 28,
	})

	local view: Card = {
		panel = panel,
		starsRow = starsRow,
		stars = stars,
		bonus = bonus,
		meterRow = meterRow,
		meter = meter,
		bar = bar,
		appeal = appeal,
		next = nextLabel,
		rules = ruleLines,
		guest = guest,
		decorate = decorate,
	}
	decorate.Activated:Connect(function()
		Panels.close()
		BuildController.openOn("Decor")
	end)
	panel.hug(function(room: number): number
		return fitCard(view, room)
	end)
	return view
end

local function renderCard()
	local view = card
	if view == nil then
		return
	end
	local stars = starsNow() or 0
	local points = appealNow()
	for index, star in view.stars do
		Kit.setIcon(star, if index <= stars then LIT else UNLIT)
	end
	setText(
		view.bonus,
		if stars > 0
			then `+{percentText(stars)} on every ticket and snack`
			else "Decorate for your first star"
	)
	setText(view.appeal, `Appeal {points}`)
	local star = HeadlinerController.star()
	setText(view.guest.words, HeadlinerWords.card(star))
	local nextAt = Appeal.nextStar(rules(), points)
	if nextAt then
		local brings = HeadlinerWords.reward(star, stars + 1, percentText(stars + 1))
		setText(view.next, `{nextAt - points} more for {plural(stars + 1, "star")} ({brings})`)
	else
		setText(view.next, "Top star: the best cinema in town!")
	end
	view.bar.set((meterOf(points)))
end

local function render()
	renderChip()
	renderCard()
end

-- CHEERS --------------------------------------------------------------------------------

-- The banner can show: not over build mode's buttons or the guide.
local function bannerFree(): boolean
	return not BuildController.isOpen() and not TutorialController.isRunning()
end

local function banner(stars: number)
	local title = `{stars}-star cinema!`
	local percent = percentText(stars)
	local text = HeadlinerWords.banner(HeadlinerController.star(), stars, percent)
		or (
			if stars >= #rules().stars
				then `The best cinema in town! Every ticket and snack pays {percent} more.`
				else `Every ticket and snack now pays {percent} more.`
		)
	ToastController.banner(text, title)
end

-- The banner for a star earned, once it has landed on the chip (it would
-- come down over it) and nothing else has the screen, if the cinema still
-- has more stars than before it.
local function cheerLater()
	local from = cheerFrom
	local stars = starsNow()
	if from == nil or os.clock() < cheerAt or not bannerFree() then
		return
	end
	cheerFrom = nil
	if stars and stars > from then
		banner(stars)
	end
end

-- The server's count went from `before` to `stars`.
local function changed(before: number?, stars: number)
	render()
	if before == nil or stars == before then
		return -- the first count after joining: nothing to cheer
	end
	if stars > before then
		local view = chip
		if view and view.button.Visible then
			-- The new star is stamped on the plate, which gives under it.
			local star = view.stars[if view.face == "full" then stars else 1]
			star.ZIndex = 3 -- over the others while it comes down
			Kit.stamp(star, function()
				star.ZIndex = 2
				Kit.flash(view.button, Theme.Colors.gold)
				Kit.press(view.button)
			end)
		end
		SoundBank.playCue(Audio.ui.land)
		if cheerFrom == nil then
			cheerFrom = before
		end
		cheerAt = os.clock() + STAR_SECONDS
		task.delay(STAR_SECONDS + 0.02, cheerLater)
		return
	end
	local text = if stars == 0
		then "Your cinema lost its star. Decorate to win it back!"
		else `Your cinema is down to {plural(stars, "star")}: sales +{percentText(stars)}.`
	ToastController.show(text, "warning")
end

local function onTap()
	if BuildController.isOpen() then
		ToastController.show(
			`Lights and decorations add appeal: the pricier, the more. Only the first {rules().perKind} of each count.`,
			"info"
		)
		return
	end
	local view = card or buildCard()
	card = view
	renderCard()
	Panels.toggle(PANEL)
end

function StarsController.init() end

function StarsController.start()
	local pill = HudController.cashPill()
	local waited = 0
	while pill == nil and waited < 10 do -- the HUD makes it as it starts
		waited += task.wait(0.25)
		pill = HudController.cashPill()
	end
	local gui = if pill then pill.Parent else nil
	if pill == nil or gui == nil or not gui:IsA("ScreenGui") then
		warn("[StarsController] no cash pill: the stars chip is off")
		return
	end
	local view = buildChip(gui)
	chip = view
	BuildController.keepTagsClear(view.button) -- build mode's land price tags stay out from under it
	view.button.Activated:Connect(function()
		Kit.press(view.button)
		onTap()
	end)
	local function replace()
		place(view)
		renderChip()
	end
	HudController.onTopRow(replace)

	known = starsNow()
	player:GetAttributeChangedSignal(STARS_ATTRIBUTE):Connect(function()
		local stars = starsNow()
		if stars == nil then
			return
		end
		local before = known
		known = stars
		changed(before, stars)
	end)
	player:GetAttributeChangedSignal(APPEAL_ATTRIBUTE):Connect(render)
	BuildController.onChanged(function()
		replace()
		cheerLater()
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			renderChip() -- the guide may have ended
			cheerLater()
		end
	end)
	replace()
end

return StarsController
