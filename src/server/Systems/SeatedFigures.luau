--!strict
-- SeatedFigures: builds a seated figure (D-055, Logic/Audience): a still
-- copy of a guest sitting on a seat, drawn for a guest who has no person
-- drawn, so every seat with someone on it shows them. Logic/Audience says
-- which parts and where; this makes them: 9 anchored parts (blocks, and a
-- round head) in the colours of the guest's outfit (D-062: their shirt's,
-- their trousers' and shoes', skin where the clothes leave it), with their
-- face, and a cap of their hair (two parts for long hair). No Humanoid, no
-- joints, no animation, and nothing a ray, a touch or a collision can hit,
-- so a figure costs the server nothing a frame and a phone about 230
-- triangles, 350 with hair (a drawn guest is about 5,100 without hair, 186
-- instances and 15 animated joints: PR 57 Studio test).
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

-- The colour of a figure's part painted `paint`, for `look`: its outfit's
-- colours (Config.GuestOutfits), or the plain colours when a list is empty
-- or the guest came in `plain` (GuestNpcs: their outfit didn't load).
local function colorOf(look: Audience.Look, paint: Audience.Paint, plain: boolean): Color3
	local outfits = Config.GuestOutfits
	local skin = outfits.skinTones[look.skin] or DEFAULT_SKIN
	local shirt = if plain then nil else outfits.shirts[look.shirt]
	local pants = if plain then nil else outfits.pants[look.pants]
	if paint == "skin" then
		return skin
	elseif paint == "shirt" or paint == "sleeves" then
		if shirt then
			return if paint == "sleeves" and not shirt.long then skin else shirt.color
		end
		local color = outfits.clothingColors[look.shirt] or DEFAULT_SHIRT
		return if paint == "sleeves" then skin else color -- a plain avatar's arms are skin
	elseif paint == "hair" or paint == "hairBack" then
		local hair = if plain then nil else outfits.hair[look.hair]
		if hair == nil then
			return skin -- no hair part is made then (hairStyle)
		end
		return if paint == "hairBack" then hair.back or hair.color else hair.color
	end
	-- The trousers: "pants", "shins" and "shoes".
	if pants then
		if paint == "shoes" then
			return pants.shoes
		end
		return if paint == "shins" and pants.shorts then skin else pants.color
	end
	return outfits.clothingColors[look.pants] or DEFAULT_PANTS
end

-- How `look`'s hair shows on a figure: nil when they have none (or came in
-- `plain`).
local function hairStyle(look: Audience.Look, plain: boolean): Audience.HairStyle?
	local hair = if plain then nil else Config.GuestOutfits.hair[look.hair]
	if hair == nil then
		return nil
	end
	return if hair.long then "long" else "short"
end

-- A figure wearing `look`, named `name`, with its root at `root`: where a
-- person sitting on that seat has theirs (seat * SIT_HEIGHT up). Its parts
-- go in `group` (the guests' collision group, though nothing collides with
-- them). `face` is the texture of the face their person wears (nil: Roblox's
-- classic smile); `plain`, that their person came in plain colours (their
-- outfit didn't load), so the figure does too. The torso is its PrimaryPart,
-- and the model's pivot is the root, so PivotTo moves it like a person. Not
-- parented: GuestNpcs puts it in the plot's Guests folder.
function SeatedFigures.build(
	look: Audience.Look,
	name: string,
	root: CFrame,
	group: string,
	face: string?,
	plain: boolean?
): Model
	local isPlain = plain == true
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- streams in whole, never half a person
	for _, spec in Audience.figureParts(look, hairStyle(look, isPlain)) do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = colorOf(look, spec.paint, isPlain)
		part.CollisionGroup = group
		part.Size = Vector3.new(spec.sx, spec.sy, spec.sz)
		part.CFrame = root * CFrame.new(spec.x, spec.y, spec.z) * CFrame.Angles(spec.pitch, 0, 0)
		if spec.shape == "Head" or spec.shape == "Cap" then
			-- An upright cylinder filling the part: a plain avatar's head
			-- without its rounded edges, its face upright on its front (and
			-- the cap of hair on it the same shape). 108 triangles; Roblox's
			-- classic head mesh is 1,692, which would put a full 4-screen
			-- cinema over the phone budget (PR 57 Studio test). (A Cylinder
			-- part lies along x: stood up, its face turns sideways.)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Cylinder
			mesh.Parent = part
		end
		if spec.face then
			local decal = Instance.new("Decal")
			decal.Name = "face"
			decal.Texture = face or FACE_TEXTURE
			decal.Face = Enum.NormalId.Front
			decal.Parent = part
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
