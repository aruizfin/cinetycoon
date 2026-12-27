--!strict
-- SettingsPanel: the Settings menu (docs/05-UI.md section 8), opened from
-- the gear at the top right (HudController). One card per setting, in
-- SettingsRules.ORDER:
--
--   Sounds         a volume bar: tap or drag it, 0% to 100% in steps of 10.
--                  Letting go plays a sale's "ka-ching" at the new volume.
--   Music          the same bar for the lobby's and the films' music
--                  (D-063); the music playing is the sample. 0% = no music.
--   Effects        Full | Low
--   Other cinemas  Show | Hide
--   Cinema name    the name on your sign, and Rename, which opens the
--                  naming card (Ui/NameCard, D-058). Not a setting: the
--                  server keeps the name (Systems/CinemaNames).
--
-- A change shows at once and goes to the server (PlayerSettings.set), which
-- saves it; SettingsController and the effects put it to work on this
-- screen. The rows share the menu's body, 52 to 84 px each, and their
-- buttons and the volume bar are at least 44 px (Theme.MIN_TAP); on the
-- smallest phones the list scrolls. The hints are short so
-- they fit one line at 12 px on a phone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CinemaName = require(Shared:WaitForChild("Logic"):WaitForChild("CinemaName"))
local MenuLayout = require(Shared:WaitForChild("Logic"):WaitForChild("MenuLayout"))
local SettingsRules = require(Shared:WaitForChild("Logic"):WaitForChild("SettingsRules"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local NameCard = require(Ui:WaitForChild("NameCard"))
local Theme = require(Ui:WaitForChild("Theme"))
local Client = Ui.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))

local MIN_ROW = 52
local MAX_ROW = 84
local GAP = 8 -- the body's list padding (Kit.panel)
local CONTROL_PAD = 8 -- a row's height less its control's, at the least
local MAX_CONTROL = 56 -- the tallest a control gets (as Upgrades' row buttons)
local ICON = 0.86 -- a row's icon, per pixel of the row's height

local player = Players.LocalPlayer

type Copy = { icon: string, title: string, hint: string, choices: { [string]: string }? }

-- What each row says, and its icon (Logic/IconAtlas).
local COPY: { [string]: Copy } = {
	sounds = { icon = "speaker", title = "Sounds", hint = "How loud the game is" },
	music = { icon = "note", title = "Music", hint = "Lobby and film music" },
	effects = {
		icon = "sparkle",
		title = "Effects",
		hint = "Low: for slow phones",
		choices = { full = "Full", low = "Low" },
	},
	otherCinemas = {
		icon = "ticket_booth",
		title = "Other cinemas",
		hint = "Hide: only your guests",
		choices = { show = "Show", hide = "Hide" },
	},
}

local SettingsPanel = {}

export type Mounted = {
	refresh: () -> (),
}

-- A row: a paper card with an icon, the title and a hint on the left half
-- and an empty Control frame on the right for the row's control (its height
-- is set by `fit`).
local function makeRow(body: ScrollingFrame, key: string, order: number, copy: Copy): (Frame, Frame)
	local row = Instance.new("Frame")
	row.Name = `Row_{key}`
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, MAX_ROW)
	Kit.plate(row, "card")
	local icon = Kit.icon(row, copy.icon, {
		size = UDim2.fromScale(ICON, ICON),
		anchor = Vector2.new(0, 0.5),
		position = UDim2.new(0, 8, 0.5, 0),
	})
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local title = Kit.label(row, {
		name = "Title",
		text = copy.title,
		font = "title",
		color = Theme.Cards.text,
		align = Enum.TextXAlignment.Left,
		maxText = 24,
	})
	local hint = Kit.label(row, {
		name = "Hint",
		text = copy.hint,
		color = Theme.Cards.dim,
		align = Enum.TextXAlignment.Left,
		maxText = 18,
	})
	local function placeWords()
		local left = 8 + math.floor(row.AbsoluteSize.Y * ICON) + 8
		title.Position = UDim2.new(0, left, 0.06, 0)
		title.Size = UDim2.new(0.52, -left, 0.52, 0)
		hint.Position = UDim2.new(0, left, 0.5, 0)
		hint.Size = UDim2.new(0.52, -left, 0.42, 0)
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeWords)
	placeWords()
	local control = Instance.new("Frame")
	control.Name = "Control"
	control.BackgroundTransparency = 1
	control.AnchorPoint = Vector2.new(1, 0.5)
	control.Position = UDim2.new(1, -12, 0.5, 0)
	control.Size = UDim2.new(0.48, -12, 0, Theme.MIN_TAP)
	control.Parent = row
	row.Parent = body
	return row, control
end

-- The volume bar. Returns a function that shows the current level.
local function volumeBar(control: Frame, key: string): () -> ()
	local steps = SettingsRules.STEPS
	-- The whole control takes the taps, so the bar is easy to hit.
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.Parent = control

	local bar = Kit.bar(hit, "Track", "fill_gold")
	local track = bar.frame
	track.AnchorPoint = Vector2.new(0, 0.5)
	-- Short of the number by half the knob, so at 100% it doesn't cover it.
	local function fit()
		local at = hit.AbsoluteSize
		local left, width = MenuLayout.volumeTrack(at.X, at.Y, Theme.OUTLINE)
		track.Position = UDim2.new(0, left, 0.5, 0)
		track.Size = UDim2.new(0, width, MenuLayout.TRACK_HEIGHT, 0)
	end
	hit:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.SizeConstraint = Enum.SizeConstraint.RelativeYY
	knob.Size = UDim2.fromScale(MenuLayout.KNOB, MenuLayout.KNOB)
	knob.ZIndex = 2
	Kit.plate(knob, "knob")
	knob.Parent = track

	local value = Kit.label(hit, {
		name = "Value",
		text = "100%",
		font = "title",
		color = Theme.Cards.text,
		size = UDim2.fromScale(MenuLayout.VALUE_SHARE, 0.8),
		position = UDim2.fromScale(1, 0.5),
		anchor = Vector2.new(1, 0.5),
		maxText = 26,
	})

	local function show()
		local level = PlayerSettings.get(key)
		local share = if type(level) == "number" then level / steps else 1
		bar.set(share)
		knob.Position = UDim2.fromScale(share, 0.5)
		value.Text = `{math.floor(share * 100 + 0.5)}%`
	end

	local function levelAt(x: number): number
		local width = track.AbsoluteSize.X
		if width <= 0 then
			return steps
		end
		return math.clamp(math.floor((x - track.AbsolutePosition.X) / width * steps + 0.5), 0, steps)
	end

	local function choose(level: number)
		if PlayerSettings.get(key) ~= level then
			PlayerSettings.set(key, level)
		end
	end

	-- Sounds: a sale's "ka-ching" at the new volume (SoundBank plays it in
	-- the settings' SoundGroup), from the camera so it is heard at full
	-- level. Music needs none: the music itself changes.
	local function sample()
		local camera = Workspace.CurrentCamera
		if camera and key == "sounds" then
			SoundBank.play(Config.ServiceSounds.ticketSale, camera)
		end
	end

	local dragging: InputObject? = nil
	hit.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = input
			choose(levelAt(input.Position.X))
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = dragging
		if held == nil then
			return
		end
		local follows = if held.UserInputType == Enum.UserInputType.MouseButton1
			then input.UserInputType == Enum.UserInputType.MouseMovement
			else input == held
		if follows then
			choose(levelAt(input.Position.X))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = dragging
		if held and (input == held or input.UserInputType == held.UserInputType) then
			dragging = nil
			sample()
		end
	end)
	show()
	return show
end

-- Two keys side by side; the picked one is gold, the other plain. Returns a
-- function that shows the current choice.
local function choiceButtons(control: Frame, key: string, labels: { [string]: string }): () -> ()
	local rule = SettingsRules.RULES[key]
	local choices: { string } = rule.choices or {}
	local buttons: { [string]: TextButton } = {}
	for index, choice in choices do
		local share = 1 / #choices
		local button = Kit.button(control, {
			name = choice,
			text = labels[choice] or choice,
			style = "plain",
			size = UDim2.new(share, -6, 1, 0),
			position = UDim2.new(share * (index - 1), 3, 0, 0),
			maxText = 24,
		})
		button.Activated:Connect(function()
			PlayerSettings.set(key, choice)
		end)
		buttons[choice] = button
	end
	local function show()
		local current = PlayerSettings.get(key)
		for choice, button in buttons do
			Kit.styleButton(button, if choice == current then "gold" else "plain")
		end
	end
	show()
	return show
end

-- The cinema's name (D-058): the one on your sign, and Rename, which opens
-- the naming card.
local function nameRow(body: ScrollingFrame, order: number): (Frame, Frame)
	local function shown(): string
		local name = player:GetAttribute("CinemaName")
		return if type(name) == "string" then name else CinemaName.default(player.DisplayName)
	end
	local row, control =
		makeRow(body, "cinemaName", order, { icon = "now_showing", title = "Cinema name", hint = shown() })
	local found = row:FindFirstChild("Hint")
	if found and found:IsA("TextLabel") then
		local hint: TextLabel = found
		hint.TextColor3 = Theme.Cards.ribbon -- red, like a sign's frame
		player:GetAttributeChangedSignal("CinemaName"):Connect(function()
			hint.Text = shown()
		end)
	end
	local rename = Kit.button(control, {
		name = "Rename",
		text = "Rename",
		style = "plain",
		size = UDim2.fromScale(1, 1),
		maxText = 24,
	})
	rename.Activated:Connect(function()
		NameCard.open() -- in Settings' place: one menu at a time
	end)
	return row, control
end

-- Fills `panel` with the settings rows.
function SettingsPanel.mount(panel: Kit.Panel): Mounted
	local body = panel.body
	local rows: { Frame } = {}
	local controls: { Frame } = {}
	local shows: { [string]: () -> () } = {}
	for order, key in SettingsRules.ORDER do
		local copy = COPY[key]
		assert(copy, `no words for setting {key}`)
		local row, control = makeRow(body, key, order, copy)
		table.insert(rows, row)
		table.insert(controls, control)
		local rule = SettingsRules.RULES[key]
		if rule.kind == "volume" then
			shows[key] = volumeBar(control, key)
		else
			shows[key] = choiceButtons(control, key, copy.choices or {})
		end
	end
	local nameStrip, nameControl = nameRow(body, #SettingsRules.ORDER + 1)
	table.insert(rows, nameStrip)
	table.insert(controls, nameControl)

	-- Each row an equal share of the body's height (less the gaps), 52 to
	-- 84 px; its control as tall as the row allows, 44 to 56 px.
	local function fit()
		local height = body.AbsoluteSize.Y
		if height <= 0 then
			return
		end
		local each = (height - GAP * (#rows + 1)) / #rows
		local size = math.floor(math.clamp(each, MIN_ROW, MAX_ROW))
		local controlHeight = math.clamp(size - CONTROL_PAD, Theme.MIN_TAP, MAX_CONTROL)
		for index, row in rows do
			if row.Size.Y.Offset ~= size then
				row.Size = UDim2.new(1, 0, 0, size)
			end
			local control = controls[index]
			if control.Size.Y.Offset ~= controlHeight then
				control.Size = UDim2.new(0.48, -12, 0, controlHeight)
			end
		end
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	PlayerSettings.onChanged(function(key: string)
		local show = shows[key]
		if show then
			show()
		end
	end)

	return {
		refresh = function()
			for _, show in shows do
				show()
			end
		end,
	}
end

return SettingsPanel
