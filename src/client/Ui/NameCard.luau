--!strict
-- NameCard: the NAME YOUR CINEMA card (D-058, docs/27-CINEMA-NAMES.md). [MVP]
--
-- Opened by the first NEXT GOAL, "Name your cinema" (GoalController), and
-- by SETTINGS > CINEMA NAME > RENAME (SettingsPanel). A centred panel
-- (Panels: one open at a time, the X or the dark area closes it) with:
--
--   * The sign: a red marquee with gold bulbs, like the one at your lot's
--     corner, and the name on it is the box you type in. It starts with
--     your cinema's own name, or empty until it has one ("Your cinema's
--     name"); the X at its right end clears it.
--   * A line under it: "Everyone sees this name on your sign." and how many
--     letters are used (12/24), or what is wrong, in red, as you type
--     (Logic/CinemaName: the server's own rules).
--   * SAVE NAME: green when there is a name to send (also Enter on a
--     keyboard). The server checks it again, runs Roblox's text filter and
--     puts it on the sign (Systems/CinemaNames): the button says
--     CHECKING... until it answers, then the card closes (the server says
--     "Welcome to ...!") or says why not.
--
-- Display and requests only: the server judges every name.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CinemaName =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("CinemaName"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local Theme = require(Ui:WaitForChild("Theme"))

local PANEL = "CinemaName"
local TITLE = "Name your cinema"
local ANSWER_SECONDS = 10 -- no answer by then: the card lets you try again
local SAME_TEXT = "That's its name now. Type a new one!"

-- The sign on your lot (Greybox): red fabric, gold letters.
local SIGN_TOP = Color3.fromRGB(186, 44, 62)
local SIGN_BOTTOM = Color3.fromRGB(122, 18, 36)
local SIGN_GOLD = Color3.fromRGB(255, 214, 120)
local PLACEHOLDER = Color3.fromRGB(214, 150, 120)
local PROBLEM = Color3.fromRGB(255, 138, 138) -- Theme.Buttons.stop's top: reads on purple

local player = Players.LocalPlayer

type Card = {
	panel: Kit.Panel,
	sign: Frame,
	box: TextBox,
	clear: TextButton,
	hintRow: Frame,
	hint: TextLabel,
	count: TextLabel,
	save: TextButton,
}

local NameCard = {}

local card: Card? = nil
local nextRequest = 0
local pending: number? = nil -- the request waiting for the server's answer
local problemText: string? = nil -- what is wrong, until the name changes

-- The name on your sign now, and whether it is one you gave it.
local function current(): (string, boolean)
	local shown = player:GetAttribute("CinemaName")
	local named = player:GetAttribute("CinemaNamed") == true
	return if type(shown) == "string" then shown else CinemaName.default(player.DisplayName), named
end

-- The name in the box as the server would take it, or why it can't be
-- sent: a CinemaName message, or SAME_TEXT for the name already on the
-- sign (a cinema with no name of its own may keep the one it has).
local function check(view: Card): (string?, string?)
	local name: string?, problem: CinemaName.Problem? = CinemaName.clean(view.box.Text)
	if name == nil then
		return nil, CinemaName.message(problem or "chars")
	end
	local shown, named = current()
	if named and name == shown then
		return nil, SAME_TEXT
	end
	return name, nil
end

-- Brings the hint, the count and the button up to date.
local function refresh(view: Card)
	local name, problem = check(view)
	local typed = CinemaName.length(view.box.Text)
	view.count.Text = `{typed}/{CinemaName.MAX_LENGTH}`
	local shown = problemText
	if shown == nil and problem and problem ~= SAME_TEXT and view.box.Text ~= "" then
		shown = problem -- a problem with what you typed (not an empty box: the placeholder asks)
	end
	view.hint.Text = shown or CinemaName.HINT
	view.hint.TextColor3 = if shown then PROBLEM else Theme.Colors.textDim
	if pending then
		view.save.Text = "CHECKING..."
		Kit.styleButton(view.save, "disabled")
	else
		view.save.Text = "SAVE NAME"
		Kit.styleButton(view.save, if name then "go" else "disabled")
	end
end

local function say(view: Card, text: string)
	problemText = text
	refresh(view)
	Kit.shake(view.box)
end

local function send(view: Card)
	if pending then
		return
	end
	local name, problem = check(view)
	if name == nil then
		say(view, problem or CinemaName.message("empty"))
		return
	end
	nextRequest += 1
	local id = nextRequest
	pending = id
	problemText = nil
	view.box.TextEditable = false
	refresh(view)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestCinemaName")
	assert(remote:IsA("RemoteEvent"), "RequestCinemaName must be a RemoteEvent")
	remote:FireServer(id, name)
	task.delay(ANSWER_SECONDS, function()
		if pending == id then
			pending = nil
			view.box.TextEditable = true
			say(view, CinemaName.message("busy"))
		end
	end)
end

local function onResult(requestId: unknown, ok: unknown, problem: unknown, seconds: unknown)
	local view = card
	if view == nil or requestId ~= pending then
		return -- not the request waited for (a late answer)
	end
	pending = nil
	view.box.TextEditable = true
	if ok == true then
		problemText = nil
		refresh(view)
		if Panels.current() == PANEL then
			Panels.close()
		end
		return
	end
	local why: CinemaName.Problem = if CinemaName.isProblem(problem)
		then problem :: CinemaName.Problem
		else "busy"
	say(view, CinemaName.message(why, if type(seconds) == "number" then seconds else nil))
end

-- Sizes from the body's height: the sign as big as it fits (64 to 170 px),
-- the line under it, and a tap-sized button.
local function fit(view: Card)
	local height = view.panel.body.AbsoluteSize.Y
	if height <= 0 then
		return
	end
	local room = height - 16 - 2 * Theme.PADDING -- the body's padding and the list's gaps
	local signHeight = math.floor(math.clamp(room * 0.52, 64, 170))
	local hintHeight = math.floor(math.clamp(room * 0.14, 24, 36))
	local buttonHeight = math.floor(math.clamp(room * 0.26, Theme.MIN_TAP, 64))
	view.sign.Size = UDim2.new(1, 0, 0, signHeight)
	view.hintRow.Size = UDim2.new(1, 0, 0, hintHeight)
	view.save.Size = UDim2.new(0.5, 0, 0, buttonHeight)
	local clearSize = math.floor(math.clamp(signHeight * 0.42, Theme.MIN_TAP, 56))
	view.clear.Size = UDim2.fromOffset(clearSize, clearSize)
	view.box.Size = UDim2.new(1, -(clearSize + 36), 0.6, 0)
end

local function build(): Card
	local panel = Panels.add(PANEL, TITLE)
	local body = panel.body

	local sign = Instance.new("Frame")
	sign.Name = "Sign"
	sign.LayoutOrder = 1
	Kit.surface(sign, SIGN_TOP, SIGN_BOTTOM, UDim.new(0, 14), Theme.BOARD_OUTLINE)
	local signLimits = Instance.new("UISizeConstraint")
	signLimits.MaxSize = Vector2.new(600, math.huge)
	signLimits.Parent = sign
	for _, y in { 0.11, 0.89 } do
		Kit.bulbs(sign, { count = 15, y = y, size = 0.1, from = 0.03, to = 0.97, watch = panel.root })
	end
	sign.Parent = body

	local box = Instance.new("TextBox")
	box.Name = "NameBox"
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = false
	box.MultiLine = false
	box.Font = Theme.FONT
	box.TextColor3 = SIGN_GOLD
	box.PlaceholderText = "Your cinema's name"
	box.PlaceholderColor3 = PLACEHOLDER
	box.TextScaled = true
	box.TextWrapped = true
	box.Text = ""
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.new(0, 16, 0.5, 0)
	box.Size = UDim2.new(1, -80, 0.6, 0)
	box.ZIndex = 3
	local boxLimits = Instance.new("UITextSizeConstraint")
	boxLimits.MinTextSize = 14
	boxLimits.MaxTextSize = 56
	boxLimits.Parent = box
	Kit.outline(box, 56)
	box.Parent = sign

	local clear = Kit.button(sign, {
		name = "Clear",
		style = "plain",
		icon = "close",
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -12, 0.5, 0),
		size = UDim2.fromOffset(Theme.MIN_TAP, Theme.MIN_TAP),
	})
	clear.ZIndex = 3

	local hintRow = Instance.new("Frame")
	hintRow.Name = "HintRow"
	hintRow.LayoutOrder = 2
	hintRow.BackgroundTransparency = 1
	hintRow.Size = UDim2.new(1, 0, 0, 30)
	local hintLimits = Instance.new("UISizeConstraint")
	hintLimits.MaxSize = signLimits.MaxSize -- as wide as the sign, so the line starts under its edge
	hintLimits.Parent = hintRow
	hintRow.Parent = body
	local hint = Kit.label(hintRow, {
		name = "Hint",
		text = CinemaName.HINT,
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Left,
		size = UDim2.fromScale(0.82, 1),
		maxText = 20,
		stroke = true,
	})
	local count = Kit.label(hintRow, {
		name = "Count",
		text = `0/{CinemaName.MAX_LENGTH}`,
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Right,
		size = UDim2.fromScale(0.18, 1),
		position = UDim2.fromScale(0.82, 0),
		maxText = 20,
		stroke = true,
	})

	local save = Kit.button(body, {
		name = "Save",
		text = "SAVE NAME",
		style = "go",
		size = UDim2.new(0.5, 0, 0, 56),
		order = 3,
		maxText = 30,
	})
	local saveLimits = Instance.new("UISizeConstraint")
	saveLimits.MaxSize = Vector2.new(320, math.huge)
	saveLimits.Parent = save

	local view: Card = {
		panel = panel,
		sign = sign,
		box = box,
		clear = clear,
		hintRow = hintRow,
		hint = hint,
		count = count,
		save = save,
	}

	box:GetPropertyChangedSignal("Text"):Connect(function()
		local cut = CinemaName.clamp(box.Text)
		if cut ~= box.Text then
			local cursor = box.CursorPosition
			box.Text = cut -- fires this again, with the cut text
			box.CursorPosition = math.min(cursor, #cut + 1)
			return
		end
		problemText = nil
		refresh(view)
	end)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			send(view)
		end
	end)
	clear.Activated:Connect(function()
		if pending then
			return
		end
		box.Text = ""
		box:CaptureFocus()
	end)
	save.Activated:Connect(function()
		send(view)
	end)
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(view)
	end)
	fit(view)

	local result = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CinemaNameResult")
	assert(result:IsA("RemoteEvent"), "CinemaNameResult must be a RemoteEvent")
	result.OnClientEvent:Connect(onResult)
	return view
end

-- Opens the card with the cinema's own name in the box, or none yet
-- (CinemaName.startText: never the default name).
function NameCard.open()
	local view: Card = card or build()
	card = view
	if pending == nil then
		local shown, named = current()
		problemText = nil
		view.box.Text = CinemaName.startText(shown, named, player.DisplayName)
		refresh(view)
	end
	Panels.open(PANEL)
end

-- Whether the card is open.
function NameCard.isOpen(): boolean
	return Panels.current() == PANEL
end

return NameCard
