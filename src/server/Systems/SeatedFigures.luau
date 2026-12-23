--!strict
-- SeatedFigures: builds a seated figure (D-055, Logic/Audience): a still
-- copy of a guest sitting on a seat, drawn for a guest who has no person
-- drawn, so every seat with someone on it shows them. Logic/Audience says
-- which parts and where; this makes them: 9 anchored parts (blocks, and a
-- round head) in the guest's colours, sitting as a person sits, with
-- Roblox's classic face. No Humanoid, no joints, no animation, and nothing a
-- ray, a touch or a collision can hit, so a figure costs the server nothing
-- a frame and a phone about 230 triangles (a drawn guest is about 5,100,
-- 186 instances and 15 animated joints: PR 57 Studio test).
--
-- A helper of GuestNpcs, which owns the figures (when they come and go, what
-- they hold), not a system: Main doesn't start it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Audience = require(Shared:WaitForChild("Logic"):WaitForChild("Audience"))

local SeatedFigures = {}

-- Roblox's classic smile: the face a plain avatar wears.
local FACE_TEXTURE = "rbxasset://textures/face.png"
-- If a list in Config.GuestOutfits is empty (index 0): GuestNpcs' defaults.
local DEFAULT_SKIN = Color3.fromRGB(234, 192, 134)
local DEFAULT_SHIRT = Color3.fromRGB(13, 105, 172)
local DEFAULT_PANTS = Color3.fromRGB(27, 42, 53)

local function colorOf(look: Audience.Look, paint: Audience.Paint): Color3
	local outfits = Config.GuestOutfits
	if paint == "skin" then
		return outfits.skinTones[look.skin] or DEFAULT_SKIN
	elseif paint == "shirt" then
		return outfits.clothingColors[look.shirt] or DEFAULT_SHIRT
	end
	return outfits.clothingColors[look.pants] or DEFAULT_PANTS
end

-- A figure wearing `look`, named `name`, with its root at `root`: where a
-- person sitting on that seat has theirs (seat * SIT_HEIGHT up). Its parts
-- go in `group` (the guests' collision group, though nothing collides with
-- them). The torso is its PrimaryPart, and the model's pivot is the root, so
-- PivotTo moves it like a person. Not parented: GuestNpcs puts it in the
-- plot's Guests folder.
function SeatedFigures.build(look: Audience.Look, name: string, root: CFrame, group: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- streams in whole, never half a person
	for _, spec in Audience.figureParts(look) do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = colorOf(look, spec.paint)
		part.CollisionGroup = group
		part.Size = Vector3.new(spec.sx, spec.sy, spec.sz)
		part.CFrame = root * CFrame.new(spec.x, spec.y, spec.z) * CFrame.Angles(spec.pitch, 0, 0)
		if spec.shape == "Head" then
			-- An upright cylinder filling the part: a plain avatar's head
			-- without its rounded edges, its face upright on its front. 108
			-- triangles; Roblox's classic head mesh is 1,692, which would put
			-- a full 4-screen cinema over the phone budget (PR 57 Studio test).
			-- (A Cylinder part lies along x: stood up, its face turns sideways.)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Cylinder
			mesh.Parent = part
		end
		if spec.face then
			local face = Instance.new("Decal")
			face.Name = "face"
			face.Texture = FACE_TEXTURE
			face.Face = Enum.NormalId.Front
			face.Parent = part
		end
		part.Parent = model
		if spec.name == "Torso" then
			model.PrimaryPart = part
			part.PivotOffset = part.CFrame:ToObjectSpace(root) -- the torso leans; the pivot stays on the root
		end
	end
	return model
end

return SeatedFigures
