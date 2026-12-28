--!strict
-- SprintController: run while Shift is held, or after a tap on the RUN
-- button on a phone (D-049, docs/22-BUILDING-PASS.md). [MVP]
--
-- Andres's playtest #2: the walk speed is fine; add a sprint on Shift, and
-- something for phones. A player's character moves on their own client, so
-- its speed is set here (the server gives every character the walk speed
-- it starts with: Plots). Moving earns and costs nothing, so the server has
-- nothing to check.
--
--   * PC: hold Shift (either one) to run.
--   * Phone or tablet: a RUN button by the jump button (ContextActionService
--     draws it, in Roblox's own style), tapped on and off; gold while on.
--     A running shoe on it says what it does, like the arrow on Roblox's
--     jump button (the word RUN until the shoe's picture is uploaded).
--     ContextActionService's own spot for it is under the jump button on
--     phones, so it is placed here (Logic/TouchButtons) and follows the jump
--     button when the screen turns or changes size.
--   * Gamepad: press the left stick in, on and off.
--
-- Build mode holds the character still (BuildCamera: WalkSpeed 0) and
-- gives back the speed it had. This only ever swaps the walk speed and the
-- sprint speed (Logic/Sprint), so it never fights that hold; the RUN button
-- goes away while build mode is open, and running stops. Roblox's Shift
-- Lock (the mouse lock on Shift) is off in this game, so Shift only runs.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Logic = Shared:WaitForChild("Logic")
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local Sprint = require(Logic:WaitForChild("Sprint"))
local TouchButtons = require(Logic:WaitForChild("TouchButtons"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local ACTION = "Sprint"
local SHOE = 0.86 -- the shoe on the RUN button, per pixel of the button
local JUMP_BUTTON = "JumpButton" -- Roblox's, in PlayerGui.TouchGui
local WALK = Config.PLAYER_WALK_SPEED
local SPRINT = Config.PLAYER_SPRINT_SPEED

local SprintController = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local bound = false -- the action is on (build mode is closed)
local following: { RBXScriptConnection } = {} -- what RUN's place depends on
local held = false -- Shift is down
local toggled = false -- the RUN button (or the left stick) turned running on
local humanoid: Humanoid? = nil
local speedWatch: RBXScriptConnection? = nil

-- Puts the character's speed right for running or walking (Logic/Sprint).
local function apply()
	local current = humanoid
	if current == nil or current.Parent == nil then
		return
	end
	local speed = Sprint.speedFor(current.WalkSpeed, held or toggled, WALK, SPRINT)
	if speed then
		current.WalkSpeed = speed
	end
end

-- The RUN button is gold while running is on.
local function showButton()
	local button = ContextActionService:GetButton(ACTION)
	if button then
		button.ImageColor3 = if toggled then Theme.Colors.gold else Color3.new(1, 1, 1)
	end
end

-- The running shoe on it. Roblox keeps the button and hands it out again
-- after build mode, shoe and all.
local function putShoe()
	local button = ContextActionService:GetButton(ACTION)
	local page = IconAtlas.find("run")
	if button == nil or page == nil or page == "" then
		return
	end
	if button:FindFirstChild("Shoe") == nil then
		Kit.icon(button, "run", {
			name = "Shoe",
			size = UDim2.fromScale(SHOE, SHOE),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
		})
	end
	ContextActionService:SetTitle(ACTION, "")
end

local function boxOf(gui: GuiBase2d): TouchButtons.Box
	local at, size = gui.AbsolutePosition, gui.AbsoluteSize
	return { x0 = at.X, y0 = at.Y, x1 = at.X + size.X, y1 = at.Y + size.Y }
end

-- Roblox's jump button, or nil while there is none (a PC, or before
-- Roblox's touch controls have loaded).
local function jumpButton(): GuiObject?
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local found = if touchGui then touchGui:FindFirstChild(JUMP_BUTTON, true) else nil
	return if found and found:IsA("GuiObject") then found else nil
end

-- Puts the RUN button beside the jump button (Logic/TouchButtons).
local function placeButton()
	local button = ContextActionService:GetButton(ACTION)
	local holder = if button then button.Parent else nil
	local layer = if button then button:FindFirstAncestorWhichIsA("ScreenGui") else nil
	if button == nil or layer == nil or holder == nil or not holder:IsA("GuiBase2d") then
		return
	end
	local area = boxOf(layer)
	local jump = jumpButton()
	local drawn = jump ~= nil and jump.AbsoluteSize.X > 0
	local box = TouchButtons.run(if jump and drawn then boxOf(jump) else TouchButtons.jump(area), area)
	local size = box.x1 - box.x0
	local corner = holder.AbsolutePosition
	button.AnchorPoint = Vector2.zero
	button.Size = UDim2.fromOffset(size, size)
	button.Position = UDim2.fromOffset(box.x0 - corner.X, box.y0 - corner.Y)
	local title = button:FindFirstChild("ActionTitle")
	if title and title:IsA("TextLabel") then
		title.TextSize = TouchButtons.titleSize(size)
	end
end

local function unfollow()
	for _, connection in following do
		connection:Disconnect()
	end
	table.clear(following)
end

-- Places the RUN button now, and again whenever the jump button or the
-- screen moves or changes size.
local function followJump()
	unfollow()
	local button = ContextActionService:GetButton(ACTION)
	if button == nil then
		return -- no touch screen
	end
	local measured: { GuiBase2d } = {}
	local jump = jumpButton()
	if jump then
		table.insert(measured, jump)
	end
	local layer = button:FindFirstAncestorWhichIsA("ScreenGui")
	if layer then
		table.insert(measured, layer)
	end
	for _, gui in measured do
		for _, property in { "AbsolutePosition", "AbsoluteSize" } do
			table.insert(following, gui:GetPropertyChangedSignal(property):Connect(placeButton))
		end
	end
	placeButton()
end

local function onAction(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if Sprint.isHeldKey(input.KeyCode.Name) then
		held = state == Enum.UserInputState.Begin
	elseif state == Enum.UserInputState.Begin then
		toggled = not toggled
		showButton()
	end
	apply()
	return Enum.ContextActionResult.Pass -- other bindings on these keys still see them
end

local function bind()
	ContextActionService:BindAction(
		ACTION,
		onAction,
		true, -- a button on touch screens
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.ButtonL3
	)
	ContextActionService:SetTitle(ACTION, "RUN")
	putShoe()
	bound = true
	showButton()
	followJump()
end

local function unbind()
	bound = false
	unfollow()
	ContextActionService:UnbindAction(ACTION)
	held, toggled = false, false
	apply()
end

local function onCharacter(character: Model)
	if speedWatch then
		speedWatch:Disconnect()
		speedWatch = nil
	end
	local found = character:WaitForChild("Humanoid", 10)
	if found == nil or not found:IsA("Humanoid") or player.Character ~= character then
		return
	end
	humanoid = found
	-- The server's speed for a new character, and build mode's hold and
	-- give-back, arrive here: run or walk as wanted from then on.
	speedWatch = found:GetPropertyChangedSignal("WalkSpeed"):Connect(apply)
	apply()
end

function SprintController.init() end

function SprintController.start()
	-- Shift runs, so Roblox's Shift Lock is off: the server sets that default
	-- for every player who joins (Plots.init). A client can't set it itself
	-- (Roblox refuses and warns in the output).
	BuildController.onChanged(function(open: boolean)
		if open then
			unbind()
		else
			bind()
		end
	end)
	if not BuildController.isOpen() then
		bind()
	end
	-- Roblox's touch controls load after this, and may make a new jump button
	-- later (another screen size, touch on a laptop).
	playerGui.DescendantAdded:Connect(function(added: Instance)
		if bound and added.Name == JUMP_BUTTON then
			followJump()
		end
	end)
	player.CharacterAdded:Connect(onCharacter)
	local character = player.Character
	if character then
		task.spawn(onCharacter, character)
	end
end

return SprintController
