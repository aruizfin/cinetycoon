--!strict
-- BuildCamera: the camera in build mode (docs/05-UI.md sections 5.1, 5.2).
-- BuildController calls enter() when build mode opens and leave() when it
-- closes. While it is on:
--   * the camera flies (0.4 s) to look down at your plot at 55 degrees and
--     stays over it; your character stands still (the movement keys are
--     sunk and it can't walk or jump, whatever control script the place
--     runs), Roblox's thumbstick and jump button hide, and so do the
--     proximity prompts (E turns the camera here, and must not sell a
--     ticket or buy land by the way);
--   * pan: WASD or the arrow keys, a right-drag, or one finger dragged on
--     the floor (the floor follows the finger); a finger that starts on the
--     ghost drags the ghost instead (setTouchClaim);
--   * zoom: the mouse wheel, I / O, or a pinch, from 30 to 140 studs;
--   * turn: Q / E or the turn buttons (BuildController), 90 degrees a step;
--   * a right click that does not drag calls the onRightClick listeners
--     (BuildController: cancel, or go back one step);
--   * setLift raises the view to the floor being built on (docs/16-FLOORS.md).
-- leave() flies back (0.3 s) and gives back the camera, the controls, the
-- character's walk and jump, the touch buttons and the prompts as they were.
--
-- The view maths are in Shared/Logic/BuildView (tested). This module only
-- reads input and moves the camera: it never changes the game.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildView = require(Logic:WaitForChild("BuildView"))

local RENDER_NAME = "BuildCamera"
local FLY_IN_SECONDS = 0.4
local FLY_OUT_SECONDS = 0.3
local SMOOTHING = 12 -- per second: how fast the camera catches up (turns, wheel, keys)
local KEY_PAN_SPEED = 1.2 -- studs per second for each stud of distance (zoomed out pans faster)
local KEY_ZOOM_SPEED = 1.5 -- I / O: e-folds per second
local WHEEL_STEP = 0.85 -- distance multiplier per wheel notch towards you
local SEEN = 0.42 -- a spot this much of the screen from its middle is seen; further out the camera goes there
local DRAG_PIXELS = 12 -- a press that moves less is a click or tap (BuildController's TAP_MAX_PIXELS)
local CLICK_SECONDS = 0.6 -- a longer right press is not a click
-- While building these are sunk, so no control script moves the character
-- with them (the camera reads WASD and the arrows with IsKeyDown, which
-- sinking does not change).
local HOLD_ACTION = "BuildCameraHoldStill"
local HOLD_INPUTS: { Enum.KeyCode } = {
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
}

type State = "Off" | "On" | "Leaving"

type Drag = {
	start: Vector3,
	last: Vector3,
	at: number,
	dragging: boolean,
}

-- A character held still: what its Humanoid could do before.
type Held = {
	humanoid: Humanoid,
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
}

type Saved = {
	cameraType: Enum.CameraType,
	cframe: CFrame,
	touchControls: boolean,
	prompts: boolean,
	controls: any, -- the PlayerModule's controls, if they were turned off
	held: Held?, -- the character's Humanoid, held still
}

local player = Players.LocalPlayer

local BuildCamera = {}

local state: State = "Off"
local base: BasePart? = nil
local limits = BuildView.limits(0, 0)
local target: BuildView.View? = nil -- where the camera is going
-- What the camera shows now, easing towards `target`.
local shownX, shownZ, shownAngle, shownDistance = 0, 0, 0, 0
-- How high over the plot's floor the view looks (the floor being built on).
local liftTo, shownLift = 0, 0
local snapPan = false -- a finger or mouse drag moves the camera at once (no lag)
local flyFrom: CFrame? = nil
local flyStart = 0
local saved: Saved? = nil
local rightDrag: Drag? = nil
local touches: { [InputObject]: Drag } = {}
local rightClickListeners: { () -> () } = {}
local touchClaim: ((input: InputObject) -> boolean)? = nil
local started = false

-- CONTROLS ---------------------------------------------------------------------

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

-- Proximity prompts for this player only (the property is not replicated).
local function setPrompts(enabled: boolean)
	pcall(function()
		ProximityPromptService.Enabled = enabled
	end)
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

-- Turning the PlayerModule's controls off is not enough: a place can run
-- its own (the build camera test's Studio had no PlayerModule where
-- getControls looks, and WASD walked the character off). So the movement
-- keys are sunk and the Humanoid can't walk or jump; release() undoes both.
local function sinkMovement(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(HOLD_ACTION, function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, table.unpack(HOLD_INPUTS))
	else
		ContextActionService:UnbindAction(HOLD_ACTION)
	end
end

local function holdHumanoid(humanoid: Humanoid): Held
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

local function holdCharacter(): Held?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid then holdHumanoid(humanoid) else nil
end

-- Gives back what holdHumanoid took, unless something changed it since.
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

-- THE VIEW ---------------------------------------------------------------------

local function ease(t: number): number
	return 1 - (1 - t) ^ 3
end

-- The floor the view looks at: the top of the plot's Base part, raised to
-- the floor being built on, in the plot's own rotation.
local function floorOf(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, part.Size.Y / 2 + shownLift, 0)
end

-- The camera's CFrame for what it shows now, and the focus point.
local function shownCFrame(part: BasePart): (CFrame, Vector3)
	local floor = floorOf(part)
	-- Aimed a little nearer than the focus (BuildView.LOOK_AHEAD), so the
	-- focus sits in the middle of what the catalog leaves visible.
	local lookX, lookZ = BuildView.aimPoint(shownX, shownZ, shownAngle, shownDistance)
	local dx, dy, dz = BuildView.eyeOffset(shownAngle, shownDistance)
	local lookAt = floor:PointToWorldSpace(Vector3.new(lookX, 0, lookZ))
	local eye = floor:PointToWorldSpace(Vector3.new(lookX + dx, dy, lookZ + dz))
	local focus = floor:PointToWorldSpace(Vector3.new(shownX, 0, shownZ))
	return CFrame.lookAt(eye, lookAt, floor.UpVector), focus
end

local function finish()
	RunService:UnbindFromRenderStep(RENDER_NAME)
	local was = saved
	state = "Off"
	saved = nil
	target = nil
	base = nil
	liftTo, shownLift = 0, 0
	flyFrom = nil
	rightDrag = nil
	table.clear(touches)
	if was then
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CFrame = was.cframe
			camera.CameraType = was.cameraType
		end
		GuiService.TouchControlsEnabled = was.touchControls
		setPrompts(was.prompts)
		setControls(was.controls, true)
		sinkMovement(false)
		release(was.held)
	end
end

-- Keys held down this frame: WASD / arrows pan, I / O zoom.
local function readKeys(view: BuildView.View, dt: number)
	if UserInputService:GetFocusedTextBox() then
		return -- typing in chat
	end
	local function held(key: Enum.KeyCode, other: Enum.KeyCode?): number
		local down = UserInputService:IsKeyDown(key) or (other ~= nil and UserInputService:IsKeyDown(other))
		return if down then 1 else 0
	end
	local right = held(Enum.KeyCode.D, Enum.KeyCode.Right) - held(Enum.KeyCode.A, Enum.KeyCode.Left)
	local forward = held(Enum.KeyCode.W, Enum.KeyCode.Up) - held(Enum.KeyCode.S, Enum.KeyCode.Down)
	if right ~= 0 or forward ~= 0 then
		local studs = view.distance * KEY_PAN_SPEED * dt / math.sqrt(right * right + forward * forward)
		BuildView.pan(limits, view, right * studs, forward * studs)
	end
	local zoom = held(Enum.KeyCode.O) - held(Enum.KeyCode.I)
	if zoom ~= 0 then
		BuildView.zoom(limits, view, math.exp(zoom * KEY_ZOOM_SPEED * dt))
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local part = base
	local view = target
	if camera == nil or part == nil or view == nil or not part:IsDescendantOf(Workspace) then
		finish() -- the plot went away (left the game, or a reset): give the camera back
		return
	end
	if state == "On" then
		readKeys(view, dt)
	end
	local catchUp = 1 - math.exp(-SMOOTHING * dt)
	if snapPan then
		snapPan = false
		shownX, shownZ = view.x, view.z
	else
		shownX += (view.x - shownX) * catchUp
		shownZ += (view.z - shownZ) * catchUp
	end
	shownAngle += (BuildView.angle(view.turns) - shownAngle) * catchUp
	shownDistance += (view.distance - shownDistance) * catchUp
	shownLift += (liftTo - shownLift) * catchUp

	-- Roblox's camera scripts stop while it is Scriptable, but a respawn or
	-- shift lock can still change it: keep it ours, with a free mouse.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default

	local goal, focus = shownCFrame(part)
	local was = saved
	if state == "Leaving" and was then
		goal = was.cframe
	end
	local from = flyFrom
	if from then
		local t = (os.clock() - flyStart) / (if state == "Leaving" then FLY_OUT_SECONDS else FLY_IN_SECONDS)
		if t < 1 then
			goal = from:Lerp(goal, ease(t))
		else
			flyFrom = nil
			if state == "Leaving" then
				finish()
				return
			end
		end
	elseif state == "Leaving" then
		finish()
		return
	end
	camera.CFrame = goal
	camera.Focus = CFrame.new(focus) -- the plot gets full detail
end

-- INPUT --------------------------------------------------------------------------

local function panPixels(dx: number, dy: number)
	local view = target
	local camera = Workspace.CurrentCamera
	if view == nil or camera == nil then
		return
	end
	local perPixel = BuildView.studsPerPixel(view.distance, camera.FieldOfView, camera.ViewportSize.Y)
	local right, forward = BuildView.dragPan(dx, dy, perPixel)
	BuildView.pan(limits, view, right, forward)
	snapPan = true
end

local function zoomBy(factor: number, now: boolean)
	local view = target
	if view == nil then
		return
	end
	BuildView.zoom(limits, view, factor)
	if now then
		shownDistance = view.distance -- a pinch follows the fingers
	end
end

-- A press that moved further than a tap pans; the floor follows the pointer
-- from where the press started, so it never slips.
local function dragTo(drag: Drag, position: Vector3)
	if not drag.dragging then
		if (position - drag.start).Magnitude < DRAG_PIXELS then
			return
		end
		drag.dragging = true
	end
	local delta = position - drag.last
	drag.last = position
	panPixels(delta.X, delta.Y)
end

local function touchMoved(input: InputObject, drag: Drag)
	local other: Drag? = nil
	for key, value in touches do
		if key ~= input then
			other = value
			break
		end
	end
	if other == nil then
		dragTo(drag, input.Position)
		return
	end
	-- Two fingers: pinch to zoom, and their middle pans.
	local position = input.Position
	local before = (drag.last - other.last).Magnitude
	local after = (position - other.last).Magnitude
	drag.dragging = true
	other.dragging = true
	if before > 1 and after > 1 then
		zoomBy(before / after, true)
	end
	local delta = position - drag.last
	drag.last = position
	panPixels(delta.X / 2, delta.Y / 2)
end

local function onInputBegan(input: InputObject, processed: boolean)
	if state ~= "On" or processed then
		return -- not building, typing in chat, or pressing a button
	end
	local kind = input.UserInputType
	if input.KeyCode == Enum.KeyCode.Q then
		BuildCamera.turn(-1)
	elseif input.KeyCode == Enum.KeyCode.E then
		BuildCamera.turn(1)
	elseif kind == Enum.UserInputType.MouseButton2 then
		rightDrag = { start = input.Position, last = input.Position, at = os.clock(), dragging = false }
	elseif kind == Enum.UserInputType.Touch then
		local claim = touchClaim
		if claim and claim(input) then
			return -- someone else's finger (the ghost being dragged): no pan, no pinch
		end
		touches[input] = { start = input.Position, last = input.Position, at = os.clock(), dragging = false }
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if state ~= "On" then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseWheel then
		if not processed then -- over the catalog, the wheel scrolls it instead
			zoomBy(WHEEL_STEP ^ input.Position.Z, false)
		end
	elseif kind == Enum.UserInputType.MouseMovement then
		local drag = rightDrag
		if drag then
			dragTo(drag, input.Position)
		end
	elseif kind == Enum.UserInputType.Touch then
		local drag = touches[input]
		if drag then
			touchMoved(input, drag)
		end
	end
end

local function onInputEnded(input: InputObject)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton2 then
		local drag = rightDrag
		rightDrag = nil
		if drag and not drag.dragging and state == "On" and os.clock() - drag.at <= CLICK_SECONDS then
			for _, listener in rightClickListeners do
				task.spawn(listener)
			end
		end
	elseif kind == Enum.UserInputType.Touch then
		touches[input] = nil
	end
end

-- PUBLIC -------------------------------------------------------------------------

-- Flies the camera over the plot whose floor is `part`, looking at (x, z)
-- (plot-local studs) from `distance` studs away, from the street side.
function BuildCamera.enter(part: BasePart, x: number, z: number, distance: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if state == "Off" then
		local controls = getControls()
		saved = {
			cameraType = camera.CameraType,
			cframe = camera.CFrame,
			touchControls = GuiService.TouchControlsEnabled,
			prompts = ProximityPromptService.Enabled,
			controls = controls,
			held = holdCharacter(),
		}
		setControls(controls, false)
		sinkMovement(true)
		GuiService.TouchControlsEnabled = false
		setPrompts(false)
		RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
	-- From "Leaving": keep what was saved the first time, fly from here.
	state = "On"
	base = part
	limits = BuildView.limits(part.Size.X / 2, part.Size.Z / 2)
	local view = BuildView.new(limits, x, z, distance)
	target = view
	shownX, shownZ, shownDistance = view.x, view.z, view.distance
	shownAngle = BuildView.angle(view.turns)
	snapPan = false
	flyFrom = camera.CFrame
	flyStart = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable
end

-- Flies back to where the camera was before enter(), then gives it back.
function BuildCamera.leave()
	if state ~= "On" then
		return
	end
	local camera = Workspace.CurrentCamera
	state = "Leaving"
	rightDrag = nil
	table.clear(touches)
	flyFrom = if camera then camera.CFrame else nil
	flyStart = os.clock()
end

function BuildCamera.isOn(): boolean
	return state == "On"
end

-- Looks at the floor `studs` over the plot's ground (docs/16-FLOORS.md:
-- 16 a floor), easing there like a turn.
function BuildCamera.setLift(studs: number)
	liftTo = studs
end

-- Quarter turns: 1 turns right, -1 left.
function BuildCamera.turn(steps: number)
	local view = target
	if state == "On" and view then
		BuildView.turn(view, steps)
	end
end

-- Glides over to look at (x, z), plot-local studs, keeping the zoom, and
-- with `side` (BuildView.side) turns the short way to look from there: a
-- screen's ghost put where it fits shows in the middle, facing you (D-065).
function BuildCamera.lookAt(x: number, z: number, side: number?)
	local view = target
	if state == "On" and view then
		view.x, view.z = x, z
		if side then
			BuildView.turnTo(view, side)
		end
		BuildView.clamp(limits, view)
		snapPan = false
	end
end

-- Glides over to look at (x, z), as `lookAt`, but only if the player can't
-- see it: `spot`, the same place in the world, is off the screen or near its
-- edge, or under a button (`covered`, asked with a point as
-- UserInputService:GetMouseLocation counts them).
function BuildCamera.show(x: number, z: number, spot: Vector3, covered: (at: Vector2) -> boolean)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local at, visible = camera:WorldToViewportPoint(spot)
	local size = camera.ViewportSize
	if
		not visible
		or math.abs(at.X / size.X - 0.5) > SEEN
		or math.abs(at.Y / size.Y - 0.5) > SEEN
		or covered(Vector2.new(at.X, at.Y))
	then
		BuildCamera.lookAt(x, z)
	end
end

-- Where the camera is going (a copy), and the height of the floor it looks
-- at over the plot's ground (setLift); nil while it is not on.
function BuildCamera.view(): (BuildView.View?, number)
	local view = target
	if state ~= "On" or view == nil then
		return nil, 0
	end
	return table.clone(view), liftTo
end

-- Glides to look at focus (x, z), plot-local studs, from `distance`,
-- keeping the turn: BuildLand frames the land's price tags this way.
function BuildCamera.frameTo(x: number, z: number, distance: number)
	local view = target
	if state == "On" and view then
		view.x, view.z, view.distance = x, z, distance
		BuildView.clamp(limits, view)
		snapPan = false
	end
end

-- `listener()` runs on a right click that did not drag, while building.
function BuildCamera.onRightClick(listener: () -> ())
	table.insert(rightClickListeners, listener)
end

-- `claim(input)` runs when a finger touches the screen while building; if
-- it returns true the finger is the caller's (BuildController: a finger on
-- the ghost drags the ghost) and never moves the camera (05-UI.md 5.5: a
-- drag moves the ghost or the camera, never both). One claimer.
function BuildCamera.setTouchClaim(claim: ((input: InputObject) -> boolean)?)
	touchClaim = claim
end

-- Connects the input once (BuildController.start calls it).
function BuildCamera.start()
	if started then
		return
	end
	started = true
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	UserInputService.InputEnded:Connect(onInputEnded)
	-- A respawn while building: the PlayerModule can turn its controls back
	-- on, and the new Humanoid can walk.
	player.CharacterAdded:Connect(function(character: Model)
		local was = saved
		if state == "Off" or was == nil then
			return
		end
		task.defer(setControls, was.controls, false)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and saved == was then
			was.held = holdHumanoid(humanoid)
		end
	end)
end

return BuildCamera
