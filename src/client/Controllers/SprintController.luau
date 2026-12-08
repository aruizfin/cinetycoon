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
local Sprint = require(Shared:WaitForChild("Logic"):WaitForChild("Sprint"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))

local Ui = Controllers.Parent:WaitForChild("Ui")
local Theme = require(Ui:WaitForChild("Theme"))

local ACTION = "Sprint"
local WALK = Config.PLAYER_WALK_SPEED
local SPRINT = Config.PLAYER_SPRINT_SPEED

local SprintController = {}

local player = Players.LocalPlayer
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
	showButton()
end

local function unbind()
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
	player.CharacterAdded:Connect(onCharacter)
	local character = player.Character
	if character then
		task.spawn(onCharacter, character)
	end
end

return SprintController
