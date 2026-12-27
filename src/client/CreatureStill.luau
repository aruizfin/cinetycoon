--!strict
-- CreatureStill: a copy of a creature that stands still in one of its moves,
-- for its photo (D-103, "Catch it on camera"; docs/38-STAR-PHOTOS.md).
-- [Release]
--
-- The copies come from ReplicatedStorage.PhotoModels: Systems/Photos puts one
-- of each species there, because the meshes load on the server only. A photo
-- is drawn in a ViewportFrame, which runs no physics: nothing in it follows a
-- joint. So this puts every part where its joints would hold it, with the
-- poses (Logic/CreaturePose), props and faces (Logic/CreatureSpec) that
-- CreatureController gives a creature that walks about, takes out what isn't
-- seen, and hands over a plain model that never moves again.
--
-- Looks only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Creatures = require(Shared:WaitForChild("Creatures"))
local CreaturePose = require(Logic:WaitForChild("CreaturePose"))
local CreatureSpec = require(Logic:WaitForChild("CreatureSpec"))

local MODELS = "PhotoModels" -- Systems/Photos

type Species = CreatureSpec.Species

local CreatureStill = {}

local function templateOf(species: string): Model?
	local folder = ReplicatedStorage:FindFirstChild(MODELS)
	local template = if folder then folder:FindFirstChild(species) else nil
	return if template and template:IsA("Model") then template else nil
end

-- The gag this move belongs to: its cues say which props and which face show.
local function gagOf(species: Species, action: string?): CreatureSpec.Gag?
	local gags = CreatureSpec.gagsOf(species)
	if gags.served.action == action then
		return gags.served
	end
	return if gags.arrival.action == action then gags.arrival else nil
end

local function frameOf(joint: CreaturePose.JointPose): CFrame
	return CFrame.new(joint.x, joint.y, joint.z) * CFrame.Angles(joint.pitch, joint.yaw, joint.roll)
end

local function turned(degrees: CreatureSpec.Vec3): CFrame
	return CFrame.Angles(math.rad(degrees[1]), math.rad(degrees[2]), math.rad(degrees[3]))
end

-- A mesh bone's rest frame against the model's axes (as CreatureController).
local function restTurn(bone: Bone): CFrame
	local frame = bone.CFrame
	local parent = bone.Parent
	while parent ~= nil and parent:IsA("Bone") do
		frame = parent.CFrame * frame
		parent = parent.Parent
	end
	return frame.Rotation
end

-- Puts every part and bone of `model` where they are `at` seconds into
-- `action` (nil: it just stands there).
local function strike(model: Model, root: BasePart, species: Species, action: string?, at: number)
	local standing, pose = CreaturePose.newPose(), CreaturePose.newPose()
	CreaturePose.base(standing, "Walk", 0, 0, CreatureSpec.body(species))
	CreaturePose.overlay(pose, standing, action, at)

	local holders: { [BasePart]: JointInstance } = {} -- the joint each part hangs from
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("Weld") then
			local part = item.Part1
			if part then
				holders[part] = item
			end
		elseif item:IsA("Bone") and pose[item.Name] then
			local turn = restTurn(item)
			item.Transform = turn:Inverse() * frameOf(pose[item.Name]) * turn
		end
	end

	local placed: { [BasePart]: boolean } = { [root] = true }
	local function place(part: BasePart)
		if placed[part] then
			return
		end
		placed[part] = true
		local joint = holders[part]
		local held = if joint then joint.Part0 else nil
		if held == nil then
			return
		end
		place(held) -- what it hangs from comes first
		local move = if joint:IsA("Motor6D") and pose[joint.Name]
			then frameOf(pose[joint.Name])
			else CFrame.identity
		part.CFrame = held.CFrame * joint.C0 * move * joint.C1:Inverse()
	end
	for part in holders do
		place(part)
	end
end

-- Shows the props and the face of this moment, and puts what it let go of on
-- the floor.
local function dress(model: Model, root: BasePart, species: Species, gag: CreatureSpec.Gag, at: number)
	local hidden = CreatureSpec.hiddenAt(species, gag, at)
	local body = model:FindFirstChild(CreatureSpec.MESH_BODY)
	for _, name in CreatureSpec.cueParts(species, gag) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Transparency = if hidden[name] then 1 else 0
		end
		local face = if body then body:GetAttribute(CreatureSpec.faceAttribute(name)) else nil
		if type(face) == "string" and not hidden[name] and body and body:IsA("MeshPart") then
			body.TextureContent = Content.fromUri(face)
		end
	end
	local floor = -CreatureSpec.rootCentreY(species)
	for name, drop in CreatureSpec.droppedAt(gag, at) do
		local part = model:FindFirstChild(name)
		local weld = if part then part:FindFirstChild("Attach") else nil
		local holder = if weld and weld:IsA("Weld") then weld.Part0 else nil
		if part and part:IsA("BasePart") and weld and weld:IsA("Weld") and holder then
			local turn = weld.C0.Rotation
			local spec = CreatureSpec.findPart(species, holder.Name)
			if spec and spec.rotation then
				turn = turned(spec.rotation) * turn
			end
			local spot = drop.position
			part.CFrame = root.CFrame
				* CFrame.new(spot[1], spot[2] + floor, spot[3])
				* turned(drop.rotation)
				* turn
		end
	end
end

-- Only what is seen stays, in plain plastic: a ViewportFrame has no sky for
-- foil or glass to shine with.
local function strip(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			if item.Transparency >= 1 then
				item:Destroy()
			else
				item.Material = Enum.Material.SmoothPlastic
			end
		elseif item:IsA("JointInstance") or item:IsA("SurfaceGui") then
			item:Destroy()
		end
	end
end

-- A copy of the creature, `at` seconds into `action` (nil: it just stands
-- there), in its own frame: feet on y = 0, facing -Z. Nil while its model
-- isn't there yet (`whenReady`).
function CreatureStill.make(species: string, action: string?, at: number?): Model?
	local sheet = Creatures.getSpecies(species)
	local template = templateOf(species)
	if sheet == nil or template == nil then
		return nil
	end
	local model = template:Clone()
	local root = model.PrimaryPart
	if root == nil then
		model:Destroy()
		return nil
	end
	root.CFrame = CFrame.new(0, CreatureSpec.rootCentreY(sheet), 0)
	local second = at or 0
	strike(model, root, sheet, action, second)
	local gag = gagOf(sheet, action)
	if gag then
		dress(model, root, sheet, gag, second)
	end
	strip(model)
	return model
end

-- Paints a still in one flat colour: the shape of a creature nobody has a
-- photo of yet.
function CreatureStill.darken(model: Model, color: Color3)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = color
			item.Material = Enum.Material.Neon -- one flat colour, whatever the light
			if item:IsA("MeshPart") then
				item.TextureContent = Content.none
			end
		elseif item:IsA("Decal") then
			item:Destroy()
		end
	end
end

-- Runs `callback` once the species' model is there: now, or when the server
-- has loaded it. Returns what stops waiting for it.
function CreatureStill.whenReady(species: string, callback: () -> ()): () -> ()
	if templateOf(species) then
		callback()
		return function() end
	end
	local connection: RBXScriptConnection? = nil
	local stopped = false
	local function stop()
		stopped = true
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(MODELS, 60)
		if folder == nil or stopped then
			return
		end
		local function check()
			if not stopped and templateOf(species) then
				stop()
				callback()
			end
		end
		connection = folder.ChildAdded:Connect(check)
		check()
	end)
	return stop
end

return CreatureStill
