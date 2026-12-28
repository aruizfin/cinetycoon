--!strict
-- PromptKey: a ProximityPrompt drawn as one of our keys (D-104, docs/05-UI.md
-- section 3): "Sell ticket" at your booth, "Clean" on a dirty seat. Roblox
-- still says when a prompt shows, how long to hold it and when it goes off.
-- This draws it, and tells Roblox when a finger or the mouse holds it
-- (InputHoldBegin, as Roblox's own example of a prompt with its own look does).
--
--   (E)[ ticket  Sell ticket ]     no letter on a phone; a gamepad sees its button
--
-- What it says and its colour come from Logic/PromptLook. While you hold it
-- the key is down and gold runs along it. Let go too soon and it says so.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local PromptLook = require(Logic:WaitForChild("PromptLook"))
local TextFit = require(Logic:WaitForChild("TextFit"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

-- Per pixel of the key's height:
local TEXT = 0.42 -- its words
local BESIDE = 1.75 -- the room its picture and its ends take beside the words
local LETTER = 0.68 -- the side of the tag with the keyboard's letter
local LETTER_AT = -0.08 -- the middle of that tag, from the key's left end

local LOOSE = 1.05 -- Roblox rounds a text's size up, so words come out a little wider
local EDGE = 12 -- px round the key: room for its bounce, and a thumb may miss the key by as much
local POP = 1.12
local DOWN_SECONDS = 0.12 -- it stays down this long after it went off
local HOLD_WORDS = "Hold it"
local HOLD_WORDS_SECONDS = 1
local HOLD_SLACK = 0.05 -- seconds: let go this close to the end, it was long enough

local FOLDER_NAME = "PromptKeys" -- in PlayerGui: a BillboardGui takes taps only there

export type Shown = {
	draw: (look: PromptLook.Look) -> (), -- its words, its colour or its price changed
	remove: () -> (),
}

local PromptKey = {}

local folder: Folder? = nil

local function keysFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = made
	return made
end

-- What to press, on a dark tag over the key's left end: the keyboard's letter
-- or a picture of the gamepad's button. A finger presses the key itself.
local function addLetter(button: TextButton, prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
	if input == Enum.ProximityPromptInputType.Touch then
		return
	end
	local tag = Kit.tag(button, {
		name = "Letter",
		piece = "chip_dark",
		size = UDim2.fromScale(LETTER, LETTER),
		position = UDim2.fromScale(0, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		maxText = 26,
	})
	local frame = tag.frame
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.Position = UDim2.new(0, button.Size.Y.Offset * LETTER_AT, 0.48, 0)
	frame.ZIndex = 4 -- over the picture
	if input == Enum.ProximityPromptInputType.Gamepad then
		local picture = Instance.new("ImageLabel")
		picture.Name = "Button"
		picture.BackgroundTransparency = 1
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.46)
		picture.Size = UDim2.fromScale(0.8, 0.8)
		picture.Image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		picture.ZIndex = 2
		picture.Parent = frame
	else
		-- What that key says on this player's keyboard.
		local letter = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
		tag.label.Text = if letter ~= "" then string.upper(letter) else prompt.KeyboardKeyCode.Name
	end
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- Shows `prompt`, which has just come up for `input`, until `remove`.
function PromptKey.show(
	prompt: ProximityPrompt,
	input: Enum.ProximityPromptInputType,
	first: PromptLook.Look
): Shown
	local look = first
	local camera = Workspace.CurrentCamera
	local height = Theme.promptHeight(if camera then camera.ViewportSize.Y else 0)
	local text = math.floor(height * TEXT)

	local gui = Instance.new("BillboardGui")
	gui.Name = prompt.Name
	gui.Adornee = prompt.Parent :: any
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.ClipsDescendants = false
	gui.Active = true -- a press stays on the key instead of going through to the world
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local button = Kit.button(gui, {
		name = "Key",
		text = look.words,
		icon = look.icon,
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		size = UDim2.fromOffset(height, height),
		maxText = text / Theme.TEXT_GROW.title,
	})
	button.Selectable = false -- a gamepad's selection stays on the menus
	addLetter(button, prompt, input)
	local beyond = 0 -- px its letter stands out over the key's left end
	if input ~= Enum.ProximityPromptInputType.Touch then
		beyond = math.ceil(height * (LETTER / 2 - LETTER_AT))
	end

	-- What a finger or the mouse presses: the key, its letter and EDGE round them.
	local area = Instance.new("TextButton")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Text = ""
	area.Selectable = false
	area.Size = UDim2.new(1, -beyond, 1, 0)
	area.ZIndex = 2 -- over the key
	area.Parent = gui

	local state: "up" | "down" | "done" | "gone" = "up" -- done: it has just gone off
	local since = 0 -- when it went down (os.clock)
	local hint = 0 -- when it said HOLD_WORDS; 0 while it says what it does

	local function draw()
		button.Text = if hint > 0 then HOLD_WORDS else look.words
		local icon = button:FindFirstChild("Icon")
		if icon and icon:IsA("GuiObject") and look.icon then
			Kit.setIcon(icon, look.icon)
		end
		Kit.styleButton(button, look.style)
		if state == "up" then
			Kit.fillButton(button, look.saved, "go")
		end
		local words = TextFit.width(look.words)
		if prompt.HoldDuration > 0 then
			words = math.max(words, TextFit.width(HOLD_WORDS))
		end
		local wide = math.ceil(words * text * LOOSE + height * BESIDE)
		button.Size = UDim2.fromOffset(wide, height)
		gui.Size = UDim2.fromOffset(wide + 2 * (EDGE + beyond), height + 2 * EDGE)
	end

	-- Px from the middle of its part, as the prompt says (UIOffset: Roblox's
	-- own keys do the same). A worker's name that hangs before the counter
	-- sends the key down that way (StaffController).
	local function place(): Vector2
		return Vector2.new(prompt.UIOffset.X / gui.Size.X.Offset, prompt.UIOffset.Y / gui.Size.Y.Offset)
	end

	local function letUp()
		state = "up"
		Kit.holdKey(button, false)
		draw()
	end

	local function sayHold()
		local mine = os.clock()
		hint = mine
		draw()
		task.delay(HOLD_WORDS_SECONDS, function()
			if hint == mine and state ~= "gone" then
				hint = 0
				draw()
			end
		end)
	end

	local connections = {
		prompt:GetPropertyChangedSignal("UIOffset"):Connect(function()
			Kit.tween(gui, "place", Theme.Tweens.slide, { SizeOffset = place() })
		end),
		-- Only a prompt with a HoldDuration has these two.
		prompt.PromptButtonHoldBegan:Connect(function()
			local mine = os.clock()
			state, since, hint = "down", mine, 0
			draw()
			Kit.holdKey(button, true)
			while state == "down" and since == mine do
				if look.style ~= "disabled" then
					Kit.fillButton(button, (os.clock() - mine) / prompt.HoldDuration, "gold")
				end
				task.wait()
			end
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			if state == "down" then
				local short = os.clock() - since < prompt.HoldDuration - HOLD_SLACK
				letUp()
				if short then
					sayHold()
				end
			end
		end),
		prompt.Triggered:Connect(function()
			local mine = os.clock()
			state, since = "done", mine
			Kit.holdKey(button, true)
			if look.style == "disabled" then
				Kit.shake(button) -- not now
			else
				if prompt.HoldDuration > 0 then
					Kit.fillButton(button, 1, "gold")
				end
				Kit.pop(button, POP)
			end
			task.delay(DOWN_SECONDS, function()
				if state == "done" and since == mine then
					letUp()
				end
			end)
		end),
	}

	local pressed = false
	if input == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		area.InputBegan:Connect(function(object)
			if isPress(object) and object.UserInputState == Enum.UserInputState.Begin then
				pressed = true
				prompt:InputHoldBegin()
			end
		end)
		area.InputEnded:Connect(function(object)
			if isPress(object) and pressed then
				pressed = false
				prompt:InputHoldEnd()
			end
		end)
	end

	draw()
	gui.SizeOffset = place()
	gui.Parent = keysFolder() -- on this client only
	Kit.land(button)

	local shown = {} :: Shown

	function shown.draw(new: PromptLook.Look)
		look = new
		draw()
	end

	function shown.remove()
		state = "gone"
		for _, connection in connections do
			connection:Disconnect()
		end
		if pressed then
			pressed = false
			prompt:InputHoldEnd()
		end
		area:Destroy() -- it takes no more presses while it goes
		Kit.leave(button, function()
			Kit.forget(gui)
			gui:Destroy()
		end)
	end

	return shown
end

return PromptKey
