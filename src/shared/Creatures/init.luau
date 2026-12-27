--!strict
-- Creatures: builds creature guests (Rare and up) from their species sheets
-- (Decisions D-010 to D-012). MVP: one Legendary, Ciak Ciak Pellicano, and
-- its gold version, the Golden Pellicano, as the Mythic (D-045). [Release,
-- built early] D-081: a second Legendary, Muah Muah Stellina, and her
-- Mythic, Diamond Stellina, so a new player's second star (about minute 20,
-- D-067) is a new creature. [Release, built early] D-090: a third
-- Legendary, Glu Glu Tricheco, the walrus with slushie straws. They share
-- the Legendary chance: which one comes is picked after the rarity roll,
-- when the guest is rolled (Logic/SpeciesPick, in BoxOffice), so its banner
-- can name it. [MVP] D-103: the walrus comes first, Stellina second, and
-- the Pellicano only once the cinema has 3 stars (Logic/Headliner).
-- [Release, built early] D-094: the first Rares, Occhio Occhio
-- Tarsio and Bu Bu Opossum, and the first Epic, Mah Mah Volpe; D-096: the
-- second Epic, Hop Hop Scoiattolo. They are no stars (a tier's `announce`):
-- no banner, no red carpet and no lights, only a small name tag, and their
-- gags are quieter.
--
-- build() makes a Model with a Motor6D rig on the shared skeleton
-- (Logic/CreatureSpec.luau). A species with a game-ready Blender model (its
-- sheet's `mesh`, D-066) shows that skinned mesh: the server loads it once
-- with AssetService:CreateMeshPartAsync, gives it its bones and clones it for
-- every guest, and the rig's bone parts stay, invisible, moving with the same
-- poses; its rigid props (the walrus's cups and ice cap) load with it and
-- are welded on, and its faces (the opossum's play-dead one, D-094) wait as
-- attributes on it. If Roblox can't load the mesh, the model's fallback shows
-- instead (D-088: the Pellicano's v02, then v01). A species without one,
-- whose models aren't uploaded yet (their ids all 0) or all fail to load,
-- gets the blocky stand-in built from its Parts. Either way the model works
-- like an avatar guest: it has a Humanoid, a HumanoidRootPart (the
-- PrimaryPart), a "Head" for nametags and a "RightHand" that holds the
-- popcorn bucket.
--
-- HOOK POINTS, used by BoxOffice and GuestNpcs (server;
-- docs/creatures/PELLICANO-DESIGN.md, "In the guest line"):
--   Creatures.speciesList(rarity)      -> the species that can come, in the order a
--                                         new save meets them (D-103)
--   Creatures.speciesFor(rarity)       -> one of them at random, or nil for Common
--   Creatures.findSpecies(rarity, q)   -> the one whose name has `q` in it (dev commands)
--   Creatures.nameFor(rarity)          -> the name to announce, if only one species fits
--   Creatures.preload()                -> starts loading the meshes (server start)
--   Creatures.build(speciesId, wait?)  -> a ready Model, or nil if it failed;
--                                         waits up to `wait` s for a mesh still loading
--   Creatures.isCreature(model)        -> true for a built creature
--   Creatures.playArrival(model)       -> its arrival gag (every client), for the
--                                         Rares and the Epics as they reach the
--                                         door: a star's starts by itself as it
--                                         appears; returns its seconds
--   Creatures.playServed(model)        -> its served gag: the Pellicano's "CIAK!",
--                                         Stellina's "MUAH!", the walrus's
--                                         "GLU GLU!" (every client); returns
--                                         its seconds and if it is for you
--   Creatures.playAction(model, action) -> any one-shot action (every client)
-- Clients animate tagged models in Controllers/CreatureController.luau.
-- Nothing here touches money or rules; the server rolls rarity elsewhere.
--
-- Studio preview (Play, switch the command bar to Server, paste):
--   require(game.ReplicatedStorage.Shared.Creatures).preview()
--   require(game.ReplicatedStorage.Shared.Creatures).preview("MuahMuahStellina")

local AssetService = game:GetService("AssetService")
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
local Stellina: Species = require(script:WaitForChild("MuahMuahStellina"))
local DiamondStellina: CreatureSpec.Variant = require(script:WaitForChild("DiamondStellina"))
local Tricheco: Species = require(script:WaitForChild("GluGluTricheco"))
local Tarsio: Species = require(script:WaitForChild("OcchioOcchioTarsio"))
local Opossum: Species = require(script:WaitForChild("BuBuOpossum"))
local Volpe: Species = require(script:WaitForChild("MahMahVolpe"))
local Scoiattolo: Species = require(script:WaitForChild("HopHopScoiattolo"))
local SPECIES: { [string]: Species } = {
	CiakCiakPellicano = Pellicano,
	GoldenPellicano = CreatureSpec.variant(Pellicano, GoldenPellicano),
	MuahMuahStellina = Stellina,
	DiamondStellina = CreatureSpec.variant(Stellina, DiamondStellina),
	GluGluTricheco = Tricheco,
	OcchioOcchioTarsio = Tarsio,
	BuBuOpossum = Opossum,
	MahMahVolpe = Volpe,
	HopHopScoiattolo = Scoiattolo,
}

-- Which species can walk in for each rarity, in the order a new save meets
-- the stars (D-103, Logic/SpeciesPick): Glu Glu Tricheco is its first,
-- Muah Muah Stellina its second, and the headliner, Ciak Ciak Pellicano,
-- the face of the game's icon, thumbnails and plaza statue, comes last: he
-- only visits a cinema with 3 cinema stars (Logic/Headliner), and the
-- Golden Pellicano never before him. MVP: Legendary and Mythic (D-010,
-- D-045); D-081 adds Stellina to both, D-090 the walrus to Legendary (no
-- Mythic walrus), D-094 the first two Rares and the first Epic, D-096 the
-- second; those have no order. Adding a species here doesn't make its tier
-- more common: the rarity roll comes first, then a species of that rarity:
-- the fox and the squirrel share the fox's chance. A tier with no species
-- here must keep weight 0 in Config.RarityTiers (tests/Rarity.spec.luau).
-- [Release]: the other wave 1 Rares and Epics (D-038), and so on.
local BY_RARITY: { [string]: { string } } = {
	Rare = { "OcchioOcchioTarsio", "BuBuOpossum" },
	Epic = { "MahMahVolpe", "HopHopScoiattolo" },
	Legendary = { "GluGluTricheco", "MuahMuahStellina", "CiakCiakPellicano" },
	Mythic = { "DiamondStellina", "GoldenPellicano" },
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

-- The game-ready meshes, by mesh asset id: loaded once, then cloned. A
-- variant (the Golden Pellicano) shares its base's meshes and bones. A model's
-- fallback starts loading only once the model has failed.
type MeshStatus = "loading" | "ready" | "failed"
type MeshState = { status: MeshStatus, template: MeshPart? }
local meshes: { [number]: MeshState } = {}
local MESH_RETRY_SECONDS = { 3, 15 } -- waits between tries; one more try than waits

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

-- GAME-READY MESHES (D-066) ---------------------------------------------------

-- Loads a species' mesh from Roblox and gives it its bones in their rest pose:
-- each at its pivot, its frame turned like the mesh's (boneTurn), the Root
-- under the MeshPart and every other bone under its parent bone. Its props
-- (D-090) load with it and wait under it until build() places them. Yields
-- while Roblox loads them; errors if it can't load any one of them.
local function makeTemplate(species: Species, mesh: CreatureSpec.MeshSpec): MeshPart
	local body = AssetService:CreateMeshPartAsync(Content.fromAssetId(mesh.meshId), {
		CollisionFidelity = Enum.CollisionFidelity.Box, -- it never collides: the cheapest
		RenderFidelity = Enum.RenderFidelity.Automatic,
	})
	body.Name = "Body"
	cosmetic(body)
	local turn = CFrame.Angles(0, math.rad(mesh.boneTurn), 0)
	local bodyFrame = CFrame.new(vector(mesh.center)) -- the MeshPart sits at its box's centre
	local frames: { [string]: CFrame } = {} -- each bone's rest frame, model space
	local made: { [string]: Bone } = {}
	for _, spec in CreatureSpec.meshBones(species) do
		local frame = CFrame.new(vector(spec.position)) * turn
		local bone = Instance.new("Bone")
		bone.Name = spec.name
		local parentName = spec.parent
		if parentName then
			bone.CFrame = frames[parentName]:Inverse() * frame
			bone.Parent = made[parentName]
		else
			bone.CFrame = bodyFrame:Inverse() * frame
			bone.Parent = body
		end
		frames[spec.name] = frame
		made[spec.name] = bone
	end
	for _, prop in CreatureSpec.propsOf(mesh) do
		local piece = AssetService:CreateMeshPartAsync(Content.fromAssetId(prop.meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		piece.Name = prop.name
		cosmetic(piece)
		piece.Parent = body
	end
	return body
end

-- "the CiakCiakPellicano mesh v02", for warnings.
local function meshName(species: Species, mesh: CreatureSpec.MeshSpec): string
	local version = mesh.version
	return if version then `the {species.id} mesh {version}` else `the {species.id} mesh`
end

local meshState: (species: Species, mesh: CreatureSpec.MeshSpec) -> MeshState

local function loadMesh(species: Species, mesh: CreatureSpec.MeshSpec, state: MeshState)
	for try = 1, #MESH_RETRY_SECONDS + 1 do
		local ok, result = pcall(makeTemplate, species, mesh)
		if ok then
			if result.HasSkinnedMesh then
				state.template = result
				state.status = "ready"
				return
			end
			-- Unskinned, its bones would move nothing: a stiff statue sliding
			-- along. The stand-in at least waddles and snaps.
			warn(`[Creatures] {meshName(species, mesh)} came without skinning`)
			result:Destroy()
			break
		end
		warn(`[Creatures] could not load {meshName(species, mesh)} (try {try}): {result}`)
		local pause = MESH_RETRY_SECONDS[try]
		if pause == nil then
			break
		end
		task.wait(pause)
	end
	state.status = "failed"
	local fallback = mesh.fallback
	if fallback and CreatureSpec.meshReady(fallback) then
		-- Load the next model now, so the next star finds it ready.
		warn(`[Creatures] {meshName(species, mesh)} failed: trying {meshName(species, fallback)}`)
		meshState(species, fallback)
	else
		warn(`[Creatures] {meshName(species, mesh)} failed: using the blocky stand-in`)
	end
end

-- A model's load state, loading it on first ask (server only, once a mesh).
function meshState(species: Species, mesh: CreatureSpec.MeshSpec): MeshState
	local state = meshes[mesh.meshId]
	if state == nil then
		local fresh: MeshState = { status = "loading", template = nil }
		meshes[mesh.meshId] = fresh
		task.spawn(loadMesh, species, mesh, fresh)
		return fresh
	end
	return state
end

-- The model to show and its loaded mesh: the species' model, or the first of
-- its fallbacks that loaded, waiting up to `seconds` in all while one is still
-- loading. nil if it has none, all failed, or the one it waits on is not
-- loaded in time (then this guest is the blocky stand-in; later ones get the
-- model once it is ready).
local function meshTemplate(species: Species, seconds: number): (MeshPart?, CreatureSpec.MeshSpec?)
	if not RunService:IsServer() then
		return nil, nil
	end
	local deadline = os.clock() + seconds
	for _, mesh in CreatureSpec.meshChain(species) do
		if not CreatureSpec.meshReady(mesh) then
			continue -- not uploaded yet (D-090: its ids all 0)
		end
		local state = meshState(species, mesh)
		while state.status == "loading" and os.clock() < deadline do
			task.wait(0.1)
		end
		local template = state.template
		if template then
			return template, mesh
		elseif state.status == "loading" then
			return nil, nil
		end
	end
	return nil, nil
end

-- Server: starts loading every species' game-ready mesh, so the first star of
-- a session finds it ready. Safe to call more than once.
function Creatures.preload()
	if not RunService:IsServer() then
		return
	end
	for _, species in SPECIES do
		local mesh = CreatureSpec.shownMesh(species)
		if mesh then
			meshState(species, mesh)
		end
	end
end

-- The species sheet for an id, or nil.
function Creatures.getSpecies(speciesId: string): Species?
	return SPECIES[speciesId]
end

-- Every sound ID the species use, once each, for the client's SoundBank to
-- keep loaded: their arrival and served sounds and their gags' cues'
-- (CreatureSpec.soundIds, where a new kind of sound must be added too).
function Creatures.soundIds(): { string }
	local ids: { string } = {}
	for _, species in SPECIES do
		for _, soundId in CreatureSpec.soundIds(species) do
			if table.find(ids, soundId) == nil then
				table.insert(ids, soundId)
			end
		end
	end
	return ids
end

-- Every game-ready model's texture, once each, as "rbxassetid://" strings,
-- for clients to fetch when they join (CreatureController).
function Creatures.textureIds(): { string }
	local sheets: { Species } = {}
	for _, species in SPECIES do
		table.insert(sheets, species)
	end
	local ids: { string } = {}
	for _, id in CreatureSpec.textureIds(sheets) do
		table.insert(ids, `rbxassetid://{id}`)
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

-- The species that can arrive at this rarity, in the order a new save meets
-- them, the headliner last (D-103; a copy; empty for Common guests, who are
-- people).
function Creatures.speciesList(rarity: string): { string }
	local list = BY_RARITY[rarity]
	return if list then table.clone(list) else {}
end

-- The species of this rarity whose id or name has `query` in it, any case
-- ("stellina", "diamond"), or nil (also for no query). For dev commands
-- (/legendary stellina).
function Creatures.findSpecies(rarity: string, query: string?): string?
	local list = BY_RARITY[rarity]
	if list == nil or query == nil or query == "" then
		return nil
	end
	local wanted = string.lower(query)
	for _, id in list do
		local species = SPECIES[id]
		local name = if species then string.lower(species.displayName) else ""
		if string.find(string.lower(id), wanted, 1, true) or string.find(name, wanted, 1, true) then
			return id
		end
	end
	return nil
end

-- A species that can arrive at this rarity, at random, or nil (Common
-- guests are people). BoxOffice picks one with SpeciesPick's rules as the
-- guest is rolled; this is for a guest that came without one.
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
-- parented. Pivot it into place, then parent it. Shows the species' mesh if
-- it is loaded, waiting up to `waitSeconds` (default 0) while it loads; else
-- the blocky stand-in. Returns nil (and warns) if the species is unknown or
-- its sheet is broken, so callers can fall back to the avatar placeholder.
function Creatures.build(speciesId: string, waitSeconds: number?): Model?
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

	-- The model that loaded (v02, or its fallback v01), else none: blocky.
	local template, mesh = meshTemplate(species, waitSeconds or 0)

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

	-- With the mesh, only the bone parts and the hands, never seen: the joints
	-- move them like the mesh's bones, so what other code puts on them (the
	-- nametag, snacks, effect points) follows the body. What the mesh leaves
	-- out (its `shown` parts: Stellina's signed photo) stays in view.
	local partSpecs: { CreatureSpec.PartSpec } = if template
		then CreatureSpec.meshParts(species, mesh)
		else species.parts
	local byName: { [string]: BasePart } = { [CreatureSpec.ROOT] = root }
	-- The stand-in's prop parts hidden until a gag's cue shows them (D-090:
	-- the walrus's crumpled cups and ice cap).
	local hidden = if template then {} else CreatureSpec.hiddenParts(species)
	for _, spec in partSpecs do
		local part = makePart(spec)
		if template and not CreatureSpec.showsPart(mesh, spec.name) then
			part.Transparency = 1
			part.CastShadow = false
		elseif hidden[spec.name] then
			part.Transparency = 1
		end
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
	for _, spec in partSpecs do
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

	local _, high = CreatureSpec.height(species)
	local top = high
	local seatHeight = species.seatHeight
	if template and mesh then
		-- The game-ready model: a clone of the loaded mesh with its bones,
		-- welded to the root where its box sits. Clients pose its bones.
		local body = template:Clone()
		body.TextureContent = Content.fromAssetId(mesh.textureId)
		-- Each player's client fetches the texture itself, and until it has
		-- it (or if Roblox can't deliver it) the mesh is drawn in the part's
		-- colour: the creature's own body colour, so it reads as a white
		-- pelican or a gold star, where Roblox's default grey made a stone
		-- one. The texture covers it once it shows.
		body.Color = Color3.fromHex(CreatureSpec.bodyColor(species))
		body.Material = MATERIALS[mesh.material or "SmoothPlastic"] or Enum.Material.SmoothPlastic
		body.CFrame = CFrame.new(vector(mesh.center))
		-- Its other textures (D-094: the opossum's play-dead face), for the
		-- clients to swap in when a gag's cue shows one (CreatureController).
		for _, face in CreatureSpec.facesOf(mesh) do
			body:SetAttribute(CreatureSpec.faceAttribute(face.name), `rbxassetid://{face.textureId}`)
		end
		local weld = Instance.new("Weld")
		weld.Name = "Attach"
		weld.Part0 = root
		weld.Part1 = body
		weld.C0 = root.CFrame:Inverse() * body.CFrame
		weld.Parent = body
		body.Parent = model
		for _, label in species.labels do
			if CreatureSpec.showsPart(mesh, label.part) then
				addLabel(byName[label.part], label)
			end
		end
		for _, point in mesh.points do
			local part = byName[point.part]
			local attachment = Instance.new("Attachment")
			attachment.Name = point.name
			attachment.Position = part.CFrame:PointToObjectSpace(vector(point.position))
			attachment.Parent = part
		end
		-- Its props (D-090), on the body's texture, welded where they sit in
		-- the rest pose to their part: the walrus's cups to the root, which
		-- never moves, its ice cap to the head. One hidden at rest waits for
		-- a gag's cue (CreatureController shows it).
		for _, prop in CreatureSpec.propsOf(mesh) do
			local piece = body:FindFirstChild(prop.name)
			if piece and piece:IsA("MeshPart") then
				piece.TextureContent = body.TextureContent
				piece.Color = Color3.new(1, 1, 1) -- until its texture shows: white cups, white ice
				piece.Material = body.Material
				piece.CFrame = CFrame.new(vector(prop.center))
				piece.Transparency = if prop.hidden then 1 else 0
				local part0 = byName[prop.part]
				local propWeld = Instance.new("Weld")
				propWeld.Name = "Attach"
				propWeld.Part0 = part0
				propWeld.Part1 = piece
				propWeld.C0 = part0.CFrame:Inverse() * piece.CFrame
				propWeld.Parent = piece
				piece.Parent = model
			end
		end
		local tint = mesh.tint
		if tint then
			-- GuestNpcs washes it in this colour with its Highlight.
			model:SetAttribute("TintColor", Color3.fromHex(tint))
			model:SetAttribute("TintTransparency", mesh.tintTransparency or 1)
		end
		top = CreatureSpec.meshTop(mesh)
		seatHeight = mesh.seatHeight
		model:SetAttribute("MeshVersion", mesh.version or "")
	else
		for _, label in species.labels do
			addLabel(byName[label.part], label)
		end
		for _, point in species.points do
			local attachment = Instance.new("Attachment")
			attachment.Name = point.name
			attachment.Position = vector(point.offset)
			attachment.Parent = byName[point.part]
		end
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
	model:SetAttribute("Look", if template then "Mesh" else "Blocky")
	model:SetAttribute("SitHeight", seatHeight) -- GuestNpcs: root height above the seat
	model:SetAttribute("Height", top) -- its top above its feet: CreatureController hangs lights from it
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

-- Server: plays a one-shot action on every client (a served gag's pose).
-- Cosmetic only; safe to call any time, including on a creature still loading.
-- Returns its number: a photo says which one it caught (Systems/Photos).
function Creatures.playAction(model: Model, action: Action): number
	if not CreaturePose.isAction(action) then
		warn(`[Creatures] unknown action "{action}"`)
		return 0
	end
	actionSerial += 1
	-- One attribute, so the name and the counter always arrive together.
	model:SetAttribute("Action", `{action}:{actionSerial}`)
	return actionSerial
end

-- Server: a creature's arrival gag on every client: a Rare or an Epic plays
-- it as it reaches the door (GuestNpcs), walking on. The client adds its
-- word, sound and burst. A star needs no call: each client starts its arrival
-- as it appears on the street. Returns how long it lasts, in seconds.
function Creatures.playArrival(model: Model): number
	local speciesId = model:GetAttribute("Species")
	local species = if type(speciesId) == "string" then SPECIES[speciesId] else nil
	local arrival = (if species then CreatureSpec.gagsOf(species) else CreatureSpec.DEFAULT_GAGS).arrival
	Creatures.playAction(model, arrival.action :: Action)
	return CreaturePose.actionSeconds(arrival.action)
end

-- Server: a creature's served gag on every client, when its order is
-- served: the Pellicano's "CIAK!" snap, Stellina's "MUAH!" kiss. The client
-- adds its word, sound and burst (CreatureController). Returns how long it
-- lasts, in seconds, and whether it is meant for the owner (Gag.atYou):
-- GuestNpcs keeps the star at the counter for it, turned to them.
function Creatures.playServed(model: Model): (number, boolean)
	local speciesId = model:GetAttribute("Species")
	local species = if type(speciesId) == "string" then SPECIES[speciesId] else nil
	local served = (if species then CreatureSpec.gagsOf(species) else CreatureSpec.DEFAULT_GAGS).served
	Creatures.playAction(model, served.action :: Action)
	return CreaturePose.actionSeconds(served.action), served.atYou == true
end

-- STUDIO PREVIEW ----------------------------------------------------------------
-- Spawns a creature in front of the first player and runs it through its
-- moves: arrival, waddle, its served gag ("CIAK!", "MUAH!"), sitting on a
-- test seat, leaving. Server only, Studio only. Returns the model (it
-- cleans itself up).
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
	local model = Creatures.build(id, 10)
	if model == nil or species == nil then
		return nil
	end
	local sitHeight = model:GetAttribute("SitHeight")
	local seatHeight = if type(sitHeight) == "number" then sitHeight else species.seatHeight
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
				Creatures.playServed(model)
			end,
		},
		{
			at = 9.2,
			run = function()
				Creatures.playServed(model)
			end,
		},
		{
			at = 10.5, -- sit on the test seat, like GuestNpcs does
			run = function()
				root.Anchored = true
				model:PivotTo(seat.CFrame * CFrame.new(0, 0.75 + seatHeight, 0))
			end,
		},
		{
			at = 15,
			run = function()
				Creatures.playServed(model)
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
