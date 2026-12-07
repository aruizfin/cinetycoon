--!strict
-- Creatures: builds creature guests (Rare and up) from their species sheets
-- (Decisions D-010 to D-012). MVP: one Legendary, Ciak Ciak Pellicano, and
-- its gold version, the Golden Pellicano, as the Mythic (D-045).
--
-- Until each species has its Blender model, build() assembles a blocky
-- stand-in from Parts with a Motor6D rig on the shared skeleton
-- (Logic/CreatureSpec.luau). The model works like an avatar guest: it has a
-- Humanoid, a HumanoidRootPart (the PrimaryPart), a "Head" for nametags and a
-- "RightHand" that holds the popcorn bucket.
--
-- HOOK POINTS, used by GuestNpcs (server; docs/creatures/PELLICANO-DESIGN.md,
-- "In the guest line"):
--   Creatures.speciesFor(rarity)       -> species id, or nil for Common
--   Creatures.nameFor(rarity)          -> the name to announce, if only one species fits
--   Creatures.build(speciesId)         -> a ready Model, or nil if it failed
--   Creatures.isCreature(model)        -> true for a built creature
--   Creatures.playAction(model, "Snap") -> the served "CIAK!" (every client)
-- Clients animate tagged models in Controllers/CreatureController.luau.
-- Nothing here touches money or rules; the server rolls rarity elsewhere.
--
-- Studio preview (Play, switch the command bar to Server, paste):
--   require(game.ReplicatedStorage.Shared.Creatures).preview()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Logic = script.Parent:WaitForChild("Logic")
local CreatureSpec = require(Logic:WaitForChild("CreatureSpec"))
local CreaturePose = require(Logic:WaitForChild("CreaturePose"))

export type Species = CreatureSpec.Species
export type Action = CreaturePose.Action

local Creatures = {}

Creatures.TAG = "Creature"

-- Every species, by id. The type annotations make the checker compare each
-- sheet with CreatureSpec.Species (and a variant sheet with .Variant).
local Pellicano: Species = require(script:WaitForChild("CiakCiakPellicano"))
local GoldenPellicano: CreatureSpec.Variant = require(script:WaitForChild("GoldenPellicano"))
local SPECIES: { [string]: Species } = {
	CiakCiakPellicano = Pellicano,
	GoldenPellicano = CreatureSpec.variant(Pellicano, GoldenPellicano),
}

-- Which species can walk in for each rarity. MVP: Legendary and Mythic
-- (D-010, D-045). [Release]: the wave 1 Rares and Epics (D-038), and so on.
local BY_RARITY: { [string]: { string } } = {
	Legendary = { "CiakCiakPellicano" },
	Mythic = { "GoldenPellicano" },
}

local MATERIALS: { [string]: Enum.Material } = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Plastic = Enum.Material.Plastic,
	Metal = Enum.Material.Metal,
	Fabric = Enum.Material.Fabric,
	Neon = Enum.Material.Neon,
	Wood = Enum.Material.Wood,
	Glass = Enum.Material.Glass,
	Foil = Enum.Material.Foil,
}

local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
}

local FACES: { [string]: Enum.NormalId } = {
	Left = Enum.NormalId.Left,
	Right = Enum.NormalId.Right,
	Front = Enum.NormalId.Front,
	Back = Enum.NormalId.Back,
	Top = Enum.NormalId.Top,
	Bottom = Enum.NormalId.Bottom,
}

local validated: { [string]: boolean } = {}
local actionSerial = 0

local function vector(value: { number }): Vector3
	return Vector3.new(value[1], value[2], value[3])
end

local function restCFrame(part: CreatureSpec.PartSpec): CFrame
	local cframe = CFrame.new(vector(part.position))
	local rotation = part.rotation
	if rotation then
		cframe *= CFrame.Angles(math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3]))
	end
	return cframe
end

-- Cosmetic body part: the Humanoid keeps the creature up (HipHeight), so no
-- part collides, and nothing blocks clicks, prompts or other guests.
local function cosmetic(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function makePart(spec: CreatureSpec.PartSpec): BasePart
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		block.Shape = SHAPES[spec.shape or "Block"] or Enum.PartType.Block
		part = block
	end
	part.Name = spec.name
	part.Size = vector(spec.size)
	part.CFrame = restCFrame(spec)
	part.Color = Color3.fromHex(spec.color)
	part.Material = MATERIALS[spec.material or "SmoothPlastic"] or Enum.Material.SmoothPlastic
	cosmetic(part)
	return part
end

local function addLabel(part: BasePart, label: CreatureSpec.LabelSpec)
	local gui = Instance.new("SurfaceGui")
	gui.Name = `Label{label.face}`
	gui.Face = FACES[label.face] or Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.5
	gui.MaxDistance = 120

	local color = Color3.fromHex(label.color)
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.06, 0.28)
	title.Size = UDim2.fromScale(0.88, 0.48)
	title.Font = Enum.Font.PermanentMarker
	title.Text = label.title
	title.TextColor3 = color
	title.TextScaled = true
	title.Parent = gui

	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.BackgroundTransparency = 1
	subtitle.Position = UDim2.fromScale(0.06, 0.74)
	subtitle.Size = UDim2.fromScale(0.88, 0.2)
	subtitle.Font = Enum.Font.PermanentMarker
	subtitle.Text = label.subtitle
	subtitle.TextColor3 = color
	subtitle.TextScaled = true
	subtitle.Parent = gui

	gui.Parent = part
end

-- The species sheet for an id, or nil.
function Creatures.getSpecies(speciesId: string): Species?
	return SPECIES[speciesId]
end

-- Every sound ID the species use, once each, for the client's SoundBank to
-- keep loaded. A new key in CreatureSpec.Sounds must be added here too.
function Creatures.soundIds(): { string }
	local ids: { string } = {}
	for _, species in SPECIES do
		for _, soundId in { species.sounds.arrival, species.sounds.snap } do
			if soundId ~= "" and table.find(ids, soundId) == nil then
				table.insert(ids, soundId)
			end
		end
	end
	return ids
end

-- The name to announce for a guest of this rarity: the species' name when
-- only one species has it (MVP: "Ciak Ciak Pellicano" for Legendary), else
-- nil (the guest's species is picked later, when its model is built).
function Creatures.nameFor(rarity: string): string?
	local list = BY_RARITY[rarity]
	if list == nil or #list ~= 1 then
		return nil
	end
	local species = SPECIES[list[1]]
	return if species then species.displayName else nil
end

-- A species that can arrive at this rarity, or nil (Common guests are people).
function Creatures.speciesFor(rarity: string, random: Random?): string?
	local list = BY_RARITY[rarity]
	if list == nil or #list == 0 then
		return nil
	end
	if #list == 1 then
		return list[1]
	end
	local roll = random or Random.new()
	return list[roll:NextInteger(1, #list)]
end

function Creatures.isCreature(instance: Instance): boolean
	return CollectionService:HasTag(instance, Creatures.TAG)
end

-- Builds a creature Model standing on y = 0 at the origin, facing -Z, not
-- parented. Pivot it into place, then parent it. Returns nil (and warns) if
-- the species is unknown or its sheet is broken, so callers can fall back to
-- the avatar placeholder.
function Creatures.build(speciesId: string): Model?
	local species = SPECIES[speciesId]
	if species == nil then
		warn(`[Creatures] unknown species "{speciesId}"`)
		return nil
	end
	if not validated[speciesId] then
		local problems = CreatureSpec.validate(species)
		if #problems > 0 then
			warn(`[Creatures] {speciesId} sheet has problems:\n  {table.concat(problems, "\n  ")}`)
			return nil
		end
		validated[speciesId] = true
	end

	local model = Instance.new("Model")
	model.Name = species.id

	local root = Instance.new("Part")
	root.Name = CreatureSpec.ROOT
	root.Size = vector(species.rootSize)
	root.CFrame = CFrame.new(0, CreatureSpec.rootCentreY(species), 0)
	root.Transparency = 1
	cosmetic(root)
	root.Massless = false -- the one part with mass
	root.Parent = model

	local byName: { [string]: BasePart } = { [CreatureSpec.ROOT] = root }
	for _, spec in species.parts do
		local part = makePart(spec)
		byName[spec.name] = part
		part.Parent = model
	end

	-- Bones: Motor6D named after the bone, inside it, hinged at the pivot.
	for _, joint in species.joints do
		local part0 = byName[joint.parent]
		local part1 = byName[joint.bone]
		local pivot = CFrame.new(vector(joint.pivot))
		local motor = Instance.new("Motor6D")
		motor.Name = joint.bone
		motor.Part0 = part0
		motor.Part1 = part1
		motor.C0 = part0.CFrame:Inverse() * pivot
		motor.C1 = part1.CFrame:Inverse() * pivot
		motor.Parent = part1
	end

	-- Decorations: welded to their part in the rest pose.
	for _, spec in species.parts do
		local attachTo = spec.attachTo
		if attachTo then
			local part0 = byName[attachTo]
			local part1 = byName[spec.name]
			local weld = Instance.new("Weld")
			weld.Name = "Attach"
			weld.Part0 = part0
			weld.Part1 = part1
			weld.C0 = part0.CFrame:Inverse() * part1.CFrame
			weld.Parent = part1
		end
	end

	for _, label in species.labels do
		addLabel(byName[label.part], label)
	end
	for _, point in species.points do
		local attachment = Instance.new("Attachment")
		attachment.Name = point.name
		attachment.Position = vector(point.offset)
		attachment.Parent = byName[point.part]
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15 -- R15 = stands on HipHeight, any body shape
	humanoid.AutomaticScalingEnabled = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	humanoid.HipHeight = species.hipHeight -- after RigType, which can reset it

	model.PrimaryPart = root
	model:SetAttribute("Species", species.id)
	model:SetAttribute("SitHeight", species.seatHeight) -- GuestNpcs: root height above the seat
	-- How far it sticks out in front of its root (the beak) and behind it, in
	-- the rest pose: GuestNpcs gives it that much room in a line.
	local box, size = model:GetBoundingBox()
	local centre = root.CFrame:PointToObjectSpace(box.Position)
	model:SetAttribute("FrontReach", math.max(0, size.Z / 2 - centre.Z))
	model:SetAttribute("BackReach", math.max(0, size.Z / 2 + centre.Z))
	model:SetAttribute("SpawnedAt", Workspace:GetServerTimeNow()) -- clients play the arrival only when fresh
	pcall(function()
		-- Stream the whole creature at once, never half a pelican.
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	CollectionService:AddTag(model, Creatures.TAG)
	return model
end

-- Server: plays a one-shot action on every client ("Snap" when served).
-- Cosmetic only; safe to call any time, including on a creature still loading.
function Creatures.playAction(model: Model, action: Action)
	if not CreaturePose.isAction(action) then
		warn(`[Creatures] unknown action "{action}"`)
		return
	end
	actionSerial += 1
	-- One attribute, so the name and the counter always arrive together.
	model:SetAttribute("Action", `{action}:{actionSerial}`)
end

-- STUDIO PREVIEW ----------------------------------------------------------------
-- Spawns a creature in front of the first player and runs it through its
-- moves: arrival, waddle, "CIAK!" snaps, sitting on a test seat, leaving.
-- Server only, Studio only. Returns the model (it cleans itself up).
function Creatures.preview(speciesId: string?): Model?
	if not RunService:IsServer() or not RunService:IsStudio() then
		warn("[Creatures] preview runs only on the server in Studio (Play, then the Server command bar)")
		return nil
	end
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	local anchor = character and character:FindFirstChild("HumanoidRootPart")
	if anchor == nil or not anchor:IsA("BasePart") then
		warn("[Creatures] preview needs a player character in the game")
		return nil
	end
	local id = speciesId or "CiakCiakPellicano"
	local species = SPECIES[id]
	local model = Creatures.build(id)
	if model == nil or species == nil then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart

	-- The floor under a point: a ray straight down, ignoring the player.
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character :: Model, model }
	local function floorAt(position: Vector3): Vector3
		local hit = Workspace:Raycast(position + Vector3.new(0, 10, 0), Vector3.new(0, -60, 0), rayParams)
		if hit then
			return hit.Position
		end
		return Vector3.new(position.X, anchor.Position.Y - 3, position.Z) -- no floor found: guess
	end

	-- 14 studs in front of the player, facing them, feet on the floor there.
	local look = anchor.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local spot = floorAt(anchor.Position + look * 14)
	local right = look:Cross(Vector3.yAxis)
	model:PivotTo(CFrame.lookAt(spot, spot - look) + Vector3.new(0, CreatureSpec.rootCentreY(species), 0))
	model.Parent = Workspace
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	-- A test seat like the greybox ones, beside the spawn spot, facing the player.
	local seatSpot = floorAt(spot + right * 7)
	local seat = Instance.new("Part")
	seat.Name = "PreviewSeat"
	seat.Anchored = true
	seat.CanCollide = false
	seat.Size = Vector3.new(2.5, 1.5, 2.5)
	seat.Color = Color3.fromRGB(150, 30, 40)
	seat.CFrame = CFrame.lookAt(seatSpot, seatSpot - look) + Vector3.new(0, 0.75, 0)
	seat.Parent = Workspace

	local function walk(target: Vector3)
		if model.Parent then
			humanoid:MoveTo(target)
		end
	end
	type Step = { at: number, run: () -> () }
	local steps: { Step } = {
		{
			at = 2.5, -- waddle sideways and back
			run = function()
				walk(spot + right * 7 - look * 3)
			end,
		},
		{
			at = 5,
			run = function()
				walk(spot)
			end,
		},
		{
			at = 7.5,
			run = function()
				Creatures.playAction(model, "Snap")
			end,
		},
		{
			at = 9,
			run = function()
				Creatures.playAction(model, "Snap")
			end,
		},
		{
			at = 10.5, -- sit on the test seat, like GuestNpcs does
			run = function()
				root.Anchored = true
				model:PivotTo(seat.CFrame * CFrame.new(0, 0.75 + species.seatHeight, 0))
			end,
		},
		{
			at = 15,
			run = function()
				Creatures.playAction(model, "Snap")
			end,
		},
		{
			at = 20, -- stand up and leave
			run = function()
				root.Anchored = false
				model:PivotTo(seat.CFrame * CFrame.new(0, -0.75 + CreatureSpec.rootCentreY(species), -3))
				walk(spot - look * 10)
			end,
		},
		{
			at = 25,
			run = function()
				model:Destroy()
				seat:Destroy()
			end,
		},
	}
	for _, step in steps do
		task.delay(step.at, step.run)
	end
	return model
end

return Creatures
