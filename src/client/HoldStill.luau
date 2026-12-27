--!strict
-- HoldStill: the avatar stands still while another screen has the controls
-- (the photo camera, PhotoController, D-103). [Release]
--
-- Turning the PlayerModule's controls off is not enough, as build mode found
-- out (BuildCamera, which has its own copy of this): so the movement keys are
-- sunk and the Humanoid can't walk or jump either. The B key is sunk too:
-- build mode can't open meanwhile. No thumbstick, no JUMP, no prompts.
-- HoldStill.off gives everything back as it was.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local ACTION = "HoldStill"
local INPUTS = {
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D,
	Enum.KeyCode.Up,
	Enum.KeyCode.Down,
	Enum.KeyCode.Left,
	Enum.KeyCode.Right,
	Enum.KeyCode.Space,
	Enum.KeyCode.Thumbstick1,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.B,
}

type Held = {
	humanoid: Humanoid,
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
}

type Saved = {
	controls: any, -- the PlayerModule's, if there is one
	touchControls: boolean,
	prompts: boolean,
	held: Held?,
	spawned: RBXScriptConnection,
}

local player = Players.LocalPlayer

local HoldStill = {}

local saved: Saved? = nil

-- Roblox's PlayerModule controls (WASD, thumbstick, jump), or nil if the
-- place replaced the PlayerModule.
local function getControls(): any
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controls = pcall(function()
		return (require :: any)(module):GetControls()
	end)
	return if ok then controls else nil
end

local function setControls(controls: any, enabled: boolean)
	if controls == nil then
		return
	end
	pcall(function()
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

local function setPrompts(enabled: boolean)
	pcall(function()
		ProximityPromptService.Enabled = enabled
	end)
end

local function hold(character: Model?): Held?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local held: Held = {
		humanoid = humanoid,
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
	}
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid:Move(Vector3.zero)
	return held
end

-- Gives back what `hold` took, unless something changed it since.
local function release(held: Held?)
	if held == nil then
		return
	end
	local humanoid = held.humanoid
	if humanoid.WalkSpeed == 0 then
		humanoid.WalkSpeed = held.walkSpeed
	end
	if humanoid.JumpPower == 0 then
		humanoid.JumpPower = held.jumpPower
	end
	if humanoid.JumpHeight == 0 then
		humanoid.JumpHeight = held.jumpHeight
	end
end

function HoldStill.on()
	if saved then
		return
	end
	local controls = getControls()
	local state: Saved
	state = {
		controls = controls,
		touchControls = GuiService.TouchControlsEnabled,
		prompts = ProximityPromptService.Enabled,
		held = hold(player.Character),
		-- A new character (a reset) stands still too.
		spawned = player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 5)
			if saved == state then
				state.held = hold(character)
			end
		end),
	}
	saved = state
	setControls(controls, false)
	ContextActionService:BindActionAtPriority(ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(INPUTS))
	GuiService.TouchControlsEnabled = false
	setPrompts(false)
end

function HoldStill.off()
	local state = saved
	if state == nil then
		return
	end
	saved = nil
	state.spawned:Disconnect()
	ContextActionService:UnbindAction(ACTION)
	GuiService.TouchControlsEnabled = state.touchControls
	setPrompts(state.prompts)
	setControls(state.controls, true)
	release(state.held)
end

return HoldStill
