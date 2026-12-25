-- Launch art shot helpers for the CLIENT datamodel (execute_luau, Play mode).
-- Paste once per Play session: they live in _G.LA until Play stops.
-- Never prints the player's name or id. Changes are client-only and visual;
-- Stop resets everything.
--   LA.hud(false, {Banner = true}) -> every ScreenGui off except the kept ones
--   LA.hud(true)                   -> all back on
--   LA.sign(false)                 -> hides the cinema name sign's text
--   LA.me(false)                   -> your avatar invisible to the camera
--   LA.cam(eye, target, fov)       -> holds the camera (RenderStep "LA_cam")
--   LA.free()                      -> camera back to normal
--   LA.info()                      -> plot base, viewport size, key parts
--   LA.freeze(screenModel, phase)  -> that screen's show clock held at phase
--   LA.unfreeze()
--   LA.cmd("/legendary")           -> a dev command through chat (doesn't block)
--   LA.rel(Vector3)                -> plot base space (x right, z to the back, y up) to world
--   LA.camRel(eye, target, fov)    -> LA.cam with both points in base space
--   LA.stars()                     -> creature guests in the world, newest first
--   LA.follow(model, offset, fov, aimUp) -> fixed eye beside the model
--                                     (offset in its space: x right, y up, -z ahead),
--                                     re-aimed at it every frame
--   LA.tags(false)                 -> star name tags (RarityTag) drawn in the world, so
--                                     screen_capture shows them; LA.tags(true) puts them back
--   LA.private(true)               -> hud off, sign off, avatar hidden, tags capturable
--   LA.tile(eye, target, 1 | -1, pitch, fovTile) -> the same eye pitched up (1) or
--                                     down (-1) by pitch degrees (default 7.5) at a
--                                     narrower FOV (default 38.5): two captures that
--                                     art/launch/tools/stitch_tiles.py joins into one
--                                     1920 x 1080 picture (vertical FOV 50)
--   LA.tileRel(...)                -> LA.tile with both points in base space
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

pcall(function() RunService:UnbindFromRenderStep("LA_cam") end)
pcall(function() RunService:UnbindFromRenderStep("LA_me") end)
pcall(function() RunService:UnbindFromRenderStep("LA_freeze") end)

local LA = {}
_G.LA = LA
local lp = Players.LocalPlayer

function LA.plot(): Model?
	return Workspace:FindFirstChild("Plot1", true) :: Model?
end

function LA.base(): BasePart?
	local p = LA.plot()
	return if p then p:FindFirstChild("Base") :: BasePart? else nil
end

function LA.hud(on: boolean, keep: { [string]: boolean }?)
	for _, g in lp.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			g.Enabled = if keep and keep[g.Name] then true else on
		end
	end
	local tcs = game:GetService("TextChatService")
	local w = tcs:FindFirstChildOfClass("ChatWindowConfiguration")
	local b = tcs:FindFirstChildOfClass("ChatInputBarConfiguration")
	if w then w.Enabled = on end
	if b then b.Enabled = on end
end

function LA.sign(on: boolean)
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Sign" then
			for _, s in d:GetDescendants() do
				if s:IsA("SurfaceGui") then s.Enabled = on end
			end
		end
	end
end

function LA.me(visible: boolean)
	pcall(function() RunService:UnbindFromRenderStep("LA_me") end)
	local function apply(v: number)
		local c = lp.Character
		if c == nil then return end
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") or p:IsA("Decal") then
				(p :: any).LocalTransparencyModifier = v
			end
		end
	end
	if visible then
		apply(0)
	else
		RunService:BindToRenderStep("LA_me", Enum.RenderPriority.Last.Value + 2, function() apply(1) end)
	end
end

function LA.cam(eye: Vector3, target: Vector3, fov: number?)
	pcall(function() RunService:UnbindFromRenderStep("LA_cam") end)
	local cam = Workspace.CurrentCamera
	local cf = CFrame.lookAt(eye, target)
	RunService:BindToRenderStep("LA_cam", Enum.RenderPriority.Last.Value + 1, function()
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		cam.FieldOfView = fov or 50
	end)
end

function LA.free()
	pcall(function() RunService:UnbindFromRenderStep("LA_cam") end)
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
end

local frozen: { [Instance]: number } = {}
function LA.freeze(screen: Instance, phase: number)
	frozen[screen] = phase
	pcall(function() RunService:UnbindFromRenderStep("LA_freeze") end)
	RunService:BindToRenderStep("LA_freeze", Enum.RenderPriority.First.Value, function()
		local t = Workspace:GetServerTimeNow()
		for s, ph in frozen do
			s:SetAttribute("ShowEpoch", t - ph)
		end
	end)
end

function LA.unfreeze()
	pcall(function() RunService:UnbindFromRenderStep("LA_freeze") end)
	table.clear(frozen)
end

function LA.info(): string
	local out = {}
	local b = LA.base()
	if b then
		local p, l = b.Position, b.CFrame.LookVector
		table.insert(out, string.format("base pos %.1f %.1f %.1f look %.2f %.2f %.2f size %.0f x %.0f", p.X, p.Y, p.Z, l.X, l.Y, l.Z, b.Size.X, b.Size.Z))
	end
	local v = Workspace.CurrentCamera.ViewportSize
	table.insert(out, string.format("viewport %d x %d", v.X, v.Y))
	for _, s in CollectionService:GetTagged("CinemaScreen") do
		local pv = (s :: any):GetPivot().Position
		table.insert(out, string.format("screen %s slot %s at %.1f %.1f %.1f", s.Name, tostring(s:GetAttribute("ShowSlot")), pv.X, pv.Y, pv.Z))
	end
	for _, s in CollectionService:GetTagged("TicketCounter") do
		local pv = (s :: any).Position
		table.insert(out, string.format("ticket counter at %.1f %.1f %.1f", pv.X, pv.Y, pv.Z))
	end
	return table.concat(out, "\n")
end

function LA.cmd(text: string)
	task.spawn(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			(general :: any):SendAsync(text)
		end
	end)
end

function LA.rel(v: Vector3): Vector3
	local b = LA.base()
	assert(b, "no plot base")
	return b.CFrame:PointToWorldSpace(v)
end

function LA.camRel(eye: Vector3, target: Vector3, fov: number?)
	LA.cam(LA.rel(eye), LA.rel(target), fov)
end

function LA.stars(): { Model }
	local list = {}
	for _, m in CollectionService:GetTagged("Creature") do
		if m:IsA("Model") and m:IsDescendantOf(Workspace) and m.PrimaryPart then
			table.insert(list, m)
		end
	end
	table.sort(list, function(a, b)
		return (tonumber(a:GetAttribute("SpawnedAt")) or 0) > (tonumber(b:GetAttribute("SpawnedAt")) or 0)
	end)
	return list
end

function LA.follow(model: Model, offset: Vector3, fov: number?, aimUp: number?): Vector3
	pcall(function() RunService:UnbindFromRenderStep("LA_cam") end)
	local root = model.PrimaryPart
	assert(root, "model has no root")
	local eye = root.CFrame:PointToWorldSpace(offset)
	local cam = Workspace.CurrentCamera
	RunService:BindToRenderStep("LA_cam", Enum.RenderPriority.Last.Value + 1, function()
		local r = model.PrimaryPart
		if r == nil then return end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(eye, r.Position + Vector3.new(0, aimUp or 2, 0))
		cam.FieldOfView = fov or 50
	end)
	return eye
end

function LA.tags(onTop: boolean)
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BillboardGui") and d.Name == "RarityTag" then
			d.AlwaysOnTop = onTop
		end
	end
end

local tagWatch: RBXScriptConnection? = nil
function LA.private(on: boolean)
	LA.hud(not on)
	LA.sign(not on)
	LA.me(not on)
	LA.tags(not on)
	if tagWatch then
		tagWatch:Disconnect()
		tagWatch = nil
	end
	if on then
		-- tags of stars that arrive later
		tagWatch = Workspace.DescendantAdded:Connect(function(d)
			if d:IsA("BillboardGui") and d.Name == "RarityTag" then
				task.defer(function() d.AlwaysOnTop = false end)
			end
		end)
	end
end

function LA.tile(eye: Vector3, target: Vector3, which: number, pitch: number?, fovTile: number?)
	pcall(function() RunService:UnbindFromRenderStep("LA_cam") end)
	local cam = Workspace.CurrentCamera
	local cf = CFrame.lookAt(eye, target) * CFrame.Angles(math.rad((pitch or 7.5) * which), 0, 0)
	RunService:BindToRenderStep("LA_cam", Enum.RenderPriority.Last.Value + 1, function()
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		cam.FieldOfView = fovTile or 38.5
	end)
end

function LA.tileRel(eye: Vector3, target: Vector3, which: number, pitch: number?, fovTile: number?)
	LA.tile(LA.rel(eye), LA.rel(target), which, pitch, fovTile)
end

return "LA ready"
