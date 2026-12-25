--!strict
-- StarsController: the cinema's stars on screen (D-082, PROPOSED;
-- docs/33-CINEMA-STARS.md). [Release, built early]
--
--   * The stars chip, right of the cash pill in Roblox's top bar row, in
--     the cash pill's look: five stars, the ones earned lit, and the sales
--     bonus ("+15%"). Where the row has no room for five, one star, the
--     count and the bonus ("⭐3 +15%"), or on the narrowest screens one star
--     and the count. A tap opens the CINEMA STARS card.
--   * In build mode the chip is the appeal meter: the count and a bar to the
--     next star ("720/1000"), so each decoration placed shows what it did
--     (the catalog's cards say what each would add: CatalogDrawer). A tap
--     there says the rules in a toast.
--   * The CINEMA STARS card (Panels): the five stars, the bonus, what the
--     next star needs over a bar with the appeal on it, DECORATE beside it
--     (build mode on the Decor tab) and the two rules. Its rows fit a phone
--     held sideways without a scroll bar.
--   * A star earned: the chip pops and flashes gold with a fanfare, and the
--     banner says "3-STAR CINEMA!" once build mode and the guide are closed
--     (most stars are earned in build mode, and the banner would cover UNDO
--     and DONE). A star lost (a decoration sold) gets a toast.
--
-- The stars are emoji (Theme.Emoji.star): the icon set has no plain star,
-- and emoji draw in any font. An unlit star is a faint one.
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

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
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
local STAR = Theme.Emoji.star
local UNLIT = 0.72 -- an unlit star's transparency
local CHECK_SECONDS = 0.5 -- how often it looks at the guide and build mode
local ROW_MAX_WIDTH = 600
local BONUS_COLOR = Theme.Buttons.go.top -- a light green that reads on the plum pill

-- How the chip draws: five stars and the bonus; one star, the count and
-- the bonus; one star and the count (no room for more); or, in build mode,
-- one star, the count and the bar to the next star (one star and the count
-- where the bar would be too short to say anything).
type Face = "full" | "compact" | "mini" | "meter"

type Chip = {
	gui: ScreenGui,
	pill: Frame,
	button: TextButton,
	stars: { TextLabel },
	count: TextLabel,
	bonus: TextLabel,
	track: Frame,
	fill: Frame,
	bar: TextLabel,
	face: Face?,
	building: boolean, -- build mode was open when it was placed
}

type Card = {
	panel: Kit.Panel,
	starsRow: Frame,
	stars: { TextLabel },
	bonus: TextLabel,
	meterRow: Frame,
	meter: Frame,
	appeal: TextLabel,
	next: TextLabel,
	fill: Frame,
	rules: { TextLabel },
	decorate: TextButton,
}

local player = Players.LocalPlayer

local StarsController = {}

local chip: Chip? = nil
local card: Card? = nil
local known: number? = nil -- the stars last seen (nil: not counted yet)
local cheerFrom: number? = nil -- a star earned while the banner can't show: the stars before it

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

local function starLabel(parent: Instance, name: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT
	label.Text = STAR
	label.TextScaled = true
	label.TextColor3 = Theme.Colors.text
	label.Parent = parent
	return label
end

-- How full the bar to the next star is (0 to 1) and its words ("720/1000";
-- "2140 MAX" at the top star).
local function meterOf(points: number): (number, string)
	local nextAt, floorAt = Appeal.nextStar(rules(), points)
	if nextAt == nil then
		return 1, `{points} MAX`
	end
	local share = math.clamp((points - floorAt) / math.max(1, nextAt - floorAt), 0, 1)
	return share, `{points}/{nextAt}`
end

-- A bar: a white track with a gold fill (its size set by the caller).
local function bar(parent: Instance, name: string, top: Color3, bottom: Color3): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Name = name
	Kit.surface(track, top, bottom, UDim.new(0.5, 0), 2)
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Kit.gradient(fill, Theme.Buttons.gold.top, Theme.Buttons.gold.bottom)
	Kit.corner(fill, UDim.new(0.5, 0))
	fill.Parent = track
	return track, fill
end

-- CHIP ---------------------------------------------------------------------------------

local function buildChip(gui: ScreenGui, pill: Frame): Chip
	local button = Instance.new("TextButton")
	button.Name = "CinemaStars"
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0, 0.5)
	button.Visible = false
	local ring = Kit.surface(button, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.5, 0), 3)
	ring.Color = Theme.Colors.gold
	button.Parent = gui

	local stars: { TextLabel } = {}
	for index = 1, #rules().stars do
		local label = starLabel(button, `Star{index}`)
		label.AnchorPoint = Vector2.new(0, 0.5)
		label.ZIndex = 2
		table.insert(stars, label)
	end
	local count = Kit.label(button, {
		name = "Count",
		anchor = Vector2.new(0, 0.5),
		align = Enum.TextXAlignment.Left,
		font = "title",
		stroke = true,
		minText = 9,
		maxText = 30,
	})
	count.ZIndex = 2
	local bonus = Kit.label(button, {
		name = "Bonus",
		anchor = Vector2.new(1, 0.5),
		align = Enum.TextXAlignment.Right,
		color = BONUS_COLOR,
		font = "title",
		stroke = true,
		minText = 9,
		maxText = 30,
	})
	bonus.ZIndex = 2

	local track, fill = bar(button, "Track", Theme.Colors.cardTop, Theme.Colors.cardBottom)
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Visible = false
	track.ZIndex = 2
	fill.ZIndex = 3
	local words = Kit.label(track, {
		name = "Words",
		size = UDim2.fromScale(0.92, 0.8),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.ink,
		font = "title",
		minText = 8,
		maxText = 22,
	})
	words.ZIndex = 4

	return {
		gui = gui,
		pill = pill,
		button = button,
		stars = stars,
		count = count,
		bonus = bonus,
		track = track,
		fill = fill,
		bar = words,
		face = nil,
		building = false,
	}
end

-- Sizes the chip from the cash pill (as tall, a clear gap right of it and
-- of its 2X tag) and the room left before the settings gear, and picks how
-- it draws. The pill's own size, not its popped one: it pops on every sale.
local function place(view: Chip)
	local pill = view.pill
	local scale = pill:FindFirstChild("KitScale")
	local factor = if scale and scale:IsA("UIScale") and scale.Scale > 0 then scale.Scale else 1
	local height = math.floor(pill.AbsoluteSize.Y / factor)
	local width = pill.AbsoluteSize.X / factor
	if height <= 0 then
		return
	end
	local gui = view.gui
	local centre = pill.AbsolutePosition + pill.AbsoluteSize / 2 - gui.AbsolutePosition
	local gap = math.max(8, math.floor(height * 0.42)) -- the 2X tag sticks out of the pill's right end
	local left = math.floor(centre.X + width / 2 + gap)
	local room = gui.AbsoluteSize.X - left - (gui.AbsoluteSize.Y + 12) -- the settings gear and its margin

	local pad = math.floor(height * 0.28)
	local star = math.floor(height * 0.74)
	local starGap = math.max(1, math.floor(height * 0.04))
	local countWidth = math.floor(height * 0.5)
	local inner = math.floor(height * 0.14)
	local bonusWidth = math.floor(height * 1.8)
	local full = pad + 5 * star + 4 * starGap + inner + bonusWidth + pad
	local compact = pad + star + countWidth + inner + bonusWidth + pad
	local mini = pad + star + countWidth + pad
	local start = mini - pad + inner -- where the meter's bar begins
	local meterLeast = mini + math.floor(height * 1.8) -- a shorter bar says nothing
	local building = BuildController.isOpen()
	local face: Face = if building and room >= meterLeast
		then "meter"
		elseif building then "mini"
		elseif room >= full then "full"
		elseif room >= compact then "compact"
		else "mini"
	if face == "mini" and room < mini then
		-- The narrowest phones: thinner ends, so the chip stops short of the gear.
		pad = math.max(math.floor(height * 0.1), math.floor((room - star - countWidth) / 2))
		mini = pad + star + countWidth + pad
	end
	local size = if face == "full"
		then full
		elseif face == "compact" then compact
		elseif face == "mini" then mini
		else math.clamp(room, meterLeast, mini + inner + math.floor(height * 3.4))
	view.face = face
	view.building = building
	view.button.Position = UDim2.fromOffset(left, math.floor(centre.Y))
	view.button.Size = UDim2.fromOffset(size, height)

	local middle = UDim.new(0.5, 0)
	local x = pad
	for index, label in view.stars do
		local shown = index == 1 or face == "full"
		label.Visible = shown
		if shown then
			label.Size = UDim2.fromOffset(star, star)
			label.Position = UDim2.new(UDim.new(0, x), middle)
			x += star + starGap
		end
	end
	view.count.Visible = face ~= "full"
	view.count.Size = UDim2.fromOffset(countWidth, math.floor(height * 0.66))
	view.count.Position = UDim2.new(UDim.new(0, x), middle)
	view.bonus.Visible = face == "full" or face == "compact"
	view.bonus.Size = UDim2.fromOffset(bonusWidth, math.floor(height * 0.62))
	view.bonus.Position = UDim2.new(UDim.new(1, -pad), middle)
	view.track.Visible = face == "meter"
	view.track.Position = UDim2.new(UDim.new(0, start), middle)
	view.track.Size = UDim2.fromOffset(math.max(10, size - start - pad), math.floor(height * 0.56))
end

-- What the chip says now; hidden during the guide and before the count.
local function renderChip()
	local view = chip
	if view == nil then
		return
	end
	local stars = starsNow()
	local shown = stars ~= nil and not TutorialController.isRunning()
	view.button.Visible = shown
	if stars == nil or not shown then
		return
	end
	if view.face == nil or view.building ~= BuildController.isOpen() then
		place(view)
	end
	local full = view.face == "full"
	for index, label in view.stars do
		local lit = if full then index <= stars else stars > 0
		label.TextTransparency = if lit then 0 else UNLIT
	end
	setText(view.count, tostring(stars))
	setText(view.bonus, `+{percentText(stars)}`)
	view.bonus.TextColor3 = if stars > 0 then BONUS_COLOR else Theme.Colors.textDim
	local share, words = meterOf(appealNow())
	view.fill.Size = UDim2.fromScale(share, 1)
	view.fill.Visible = share > 0
	setText(view.bar, words)
end

-- CARD ---------------------------------------------------------------------------------

local function widthLimit(object: GuiObject, width: number)
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(width, math.huge)
	limits.Parent = object
end

-- Sizes the card's rows from its body's height, like the Welcome Back
-- card, so a phone's short card needs no scroll bar: the stars take what
-- the other rows leave (24 to 84 px). The rows and their gaps fit a body
-- 162 px tall; a phone held sideways gives about 175 to 215.
local function fitCard(view: Card)
	local body = view.panel.body
	local height = body.AbsoluteSize.Y
	if height <= 0 then
		return
	end
	local room = height - 18 - 4 * Theme.PADDING -- the body's padding, the gaps between 5 rows, 2 px spare
	local bonus = math.floor(math.clamp(room * 0.12, 16, 40))
	local meter = math.floor(math.clamp(room * 0.22, Theme.MIN_TAP, 72)) -- DECORATE is as tall
	local rule = math.floor(math.clamp(room * 0.1, 14, 34))
	local starSize = math.floor(math.clamp(room - bonus - meter - 2 * rule, 24, 84))
	view.starsRow.Size = UDim2.new(1, 0, 0, starSize)
	for _, label in view.stars do
		label.Size = UDim2.fromOffset(starSize, starSize)
	end
	view.bonus.Size = UDim2.new(1, 0, 0, bonus)
	view.meterRow.Size = UDim2.new(1, 0, 0, meter)
	local width = math.min(body.AbsoluteSize.X - 28, ROW_MAX_WIDTH) -- the body's side padding
	local button = math.floor(math.clamp(width * 0.36, 120, 220))
	view.decorate.Size = UDim2.new(0, button, 1, 0)
	view.meter.Size = UDim2.new(1, -(button + Theme.PADDING), 1, 0)
	for _, label in view.rules do
		label.Size = UDim2.new(1, 0, 0, rule)
	end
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
	local stars: { TextLabel } = {}
	for index = 1, #rules().stars do
		local label = starLabel(starsRow, `Star{index}`)
		label.LayoutOrder = index
		table.insert(stars, label)
	end

	local bonus = Kit.label(body, {
		name = "Bonus",
		order = 2,
		size = UDim2.new(1, 0, 0, 30),
		color = BONUS_COLOR,
		font = "title",
		stroke = true,
		maxText = 36,
	})
	widthLimit(bonus, ROW_MAX_WIDTH)

	-- What the next star needs, over a bar with the appeal on it, and
	-- DECORATE beside them (fitCard sizes both): one row, so the card fits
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
	Kit.surface(meter, Theme.Colors.rowTop, Theme.Colors.rowBottom, UDim.new(0, 12), 2)
	meter.Parent = meterRow
	local nextLabel = Kit.label(meter, {
		name = "Next",
		size = UDim2.fromScale(0.92, 0.42),
		position = UDim2.fromScale(0.5, 0.07),
		anchor = Vector2.new(0.5, 0),
		stroke = true,
		maxText = 22,
	})
	local track, fill = bar(meter, "Track", Theme.Colors.pillTop, Theme.Colors.pillBottom)
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.fromScale(0.5, 0.54)
	track.Size = UDim2.fromScale(0.92, 0.36)
	local appeal = Kit.label(track, {
		name = "Appeal",
		size = UDim2.fromScale(0.94, 0.86),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		stroke = true,
		minText = 8,
		maxText = 20,
	})
	appeal.ZIndex = fill.ZIndex + 1 -- over the gold

	local ruleTexts = {
		`{STAR} Lights and decorations add appeal: the pricier, the more.`,
		`{STAR} Only the first {rules().perKind} of each one count, so mix them up!`,
	}
	local ruleLabels: { TextLabel } = {}
	for index, text in ruleTexts do
		local label = Kit.label(body, {
			name = `Rule{index}`,
			text = text,
			order = 3 + index,
			size = UDim2.new(1, 0, 0, 24),
			align = Enum.TextXAlignment.Left,
			stroke = true,
			maxText = 24,
		})
		widthLimit(label, ROW_MAX_WIDTH)
		table.insert(ruleLabels, label)
	end

	local decorate = Kit.button(meterRow, {
		name = "Decorate",
		text = "DECORATE",
		style = "go",
		icon = "plant",
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		size = UDim2.fromScale(0.36, 1),
		maxText = 30,
	})

	local view: Card = {
		panel = panel,
		starsRow = starsRow,
		stars = stars,
		bonus = bonus,
		meterRow = meterRow,
		meter = meter,
		appeal = appeal,
		next = nextLabel,
		fill = fill,
		rules = ruleLabels,
		decorate = decorate,
	}
	decorate.Activated:Connect(function()
		Panels.close()
		BuildController.openOn("Decor")
	end)
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fitCard(view)
	end)
	fitCard(view)
	return view
end

local function renderCard()
	local view = card
	if view == nil then
		return
	end
	local stars = starsNow() or 0
	local points = appealNow()
	for index, label in view.stars do
		label.TextTransparency = if index <= stars then 0 else UNLIT
	end
	if stars > 0 then
		setText(view.bonus, `+{percentText(stars)} ON EVERY TICKET AND SNACK`)
		view.bonus.TextColor3 = BONUS_COLOR
	else
		setText(view.bonus, "DECORATE FOR YOUR FIRST STAR")
		view.bonus.TextColor3 = Theme.Colors.heading
	end
	setText(view.appeal, `Appeal {points}`)
	local nextAt = Appeal.nextStar(rules(), points)
	if nextAt then
		setText(view.next, `{nextAt - points} more: {plural(stars + 1, "star")} (+{percentText(stars + 1)})`)
	else
		setText(view.next, "Top star: the best cinema in town!")
	end
	local share = meterOf(points)
	view.fill.Size = UDim2.fromScale(share, 1)
	view.fill.Visible = share > 0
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
	local title = `{stars}-STAR CINEMA!`
	local text = if stars >= #rules().stars
		then `The best cinema in town! Every ticket and snack pays {percentText(stars)} more.`
		else `Every ticket and snack now pays {percentText(stars)} more.`
	ToastController.banner(text, title)
end

-- The banner for a star earned while it couldn't show, if the cinema
-- still has more stars than before it.
local function cheerLater()
	local from = cheerFrom
	local stars = starsNow()
	if from == nil or not bannerFree() then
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
			Kit.pop(view.button, 1.25)
			Kit.flash(view.button, Theme.Colors.gold)
		end
		SoundBank.playCue(Audio.ui.land)
		if bannerFree() then
			banner(stars)
		elseif cheerFrom == nil then
			cheerFrom = before
		end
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
			`{STAR} Lights and decorations add appeal: the pricier, the more. Only the first {rules().perKind} of each count.`,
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
	local view = buildChip(gui, pill)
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
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(replace)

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
