--!strict
-- CarpetFans: the crowd behind the ropes of a red carpet (D-103,
-- docs/38-STAR-PHOTOS.md): blocky people in the guests' own outfit colours,
-- who hold phones up, wave, carry a sign with the star's name, and jump when
-- it makes its big move. Logic/CarpetShow says where they stand and what
-- they do; this builds them on this screen only and moves them.
--
-- A figure is 10 anchored parts or so, with no Humanoid and no joints, like
-- the seated figures (SeatedFigures, D-055), so a dozen cost a phone about as
-- much as one walking guest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Audience = require(Logic:WaitForChild("Audience"))
local CarpetShow = require(Logic:WaitForChild("CarpetShow"))

local FACE_TEXTURE = "rbxasset://textures/face.png" -- Roblox's classic smile
local UNDER = 7 -- studs under the street: where a fan pops up from
local ARM = 1.9 -- studs from the shoulder to the hand, at height 1
local FEET = 0.3

-- Without a list in Config.GuestOutfits: GuestNpcs' defaults.
local DEFAULT_SKIN = Color3.fromRGB(234, 192, 134)
local DEFAULT_SHIRT = Color3.fromRGB(13, 105, 172)
local DEFAULT_PANTS = Color3.fromRGB(27, 42, 53)

-- They dressed up for the evening: most of them wear one of these.
local BRIGHT = {
	Color3.fromRGB(222, 62, 72),
	Color3.fromRGB(247, 196, 66),
	Color3.fromRGB(46, 178, 172),
	Color3.fromRGB(238, 126, 178),
	Color3.fromRGB(72, 134, 230),
	Color3.fromRGB(240, 142, 62),
	Color3.fromRGB(150, 104, 214),
}
local PHONE = Color3.fromRGB(28, 28, 34)
local PHONE_SCREEN = Color3.fromRGB(150, 205, 255)
-- The signs, home-made: a colour of card and one thick pen.
local SIGNS = {
	{ card = Color3.fromRGB(255, 250, 238), pen = Color3.fromRGB(214, 40, 92) },
	{ card = Color3.fromRGB(255, 221, 87), pen = Color3.fromRGB(52, 34, 84) },
}

type Piece = { part: BasePart, at: CFrame }

type Figure = {
	fan: CarpetShow.Fan,
	root: CFrame, -- its feet, looking at the star
	height: number, -- 1 is a plain avatar
	width: number,
	still: { Piece }, -- what moves with the body as one
	left: BasePart,
	right: BasePart,
	phone: BasePart?,
}

export type Fans = {
	-- Moves them to where they are at `t`. `shareOf` says how much of each
	-- fan is up (CarpetShow.share).
	step: (t: number, wild: number, shareOf: (index: number) -> number) -> (),
	-- Where the camera of someone's phone is, for a flash. `roll`: 0 to 1.
	lens: (roll: number) -> Vector3,
	destroy: () -> (),
}

local CarpetFans = {}

local function block(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Parent = parent
	return part
end

local function shape(part: Part, kind: Enum.MeshType): Part
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = kind
	mesh.Parent = part
	return part
end

local function writeSign(board: Part, words: string, color: Color3)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Words"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.5
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.PermanentMarker
		label.Text = words
		label.TextColor3 = color
		label.TextScaled = true
		label.TextWrapped = true
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.9, 0.84)
		label.Parent = gui
	end
end

local function build(
	parent: Instance,
	pivot: CFrame,
	fan: CarpetShow.Fan,
	seed: number,
	words: string
): Figure
	local outfits = Config.GuestOutfits
	local look = Audience.lookFor(seed, {
		skins = #outfits.skinTones,
		shirts = #outfits.shirts,
		pants = #outfits.pants,
		colors = #outfits.clothingColors,
		hair = #outfits.hair,
		hairShare = outfits.hairShare,
	})
	local skin = outfits.skinTones[look.skin] or DEFAULT_SKIN
	local shirt, pants, hair = outfits.shirts[look.shirt], outfits.pants[look.pants], outfits.hair[look.hair]
	local top = if shirt then shirt.color else DEFAULT_SHIRT
	if seed % 4 ~= 0 then
		top = BRIGHT[1 + seed % #BRIGHT]
	end
	local h, w = look.height, look.width
	local model = Instance.new("Model")
	model.Name = "Fan"
	local still: { Piece } = {}
	local function put(part: Part, at: CFrame): Part
		local piece: Piece = { part = part, at = at }
		table.insert(still, piece)
		return part
	end

	-- From the ground up, looking along -Z.
	put(
		block(model, "Feet", Vector3.new(2 * w, FEET, 1.08), if pants then pants.shoes else PHONE),
		CFrame.new(0, FEET / 2, -0.04)
	)
	put(
		block(
			model,
			"Legs",
			Vector3.new(2 * w, 2 * h - FEET, 1),
			if pants then pants.color else DEFAULT_PANTS
		),
		CFrame.new(0, h + FEET / 2, 0)
	)
	put(block(model, "Torso", Vector3.new(2 * w, 2 * h, 1), top), CFrame.new(0, 3 * h, 0))
	local headAt = CFrame.new(0, 4 * h + 0.67, 0)
	-- A cylinder lying across it, ear to ear, as the seated figures' heads.
	local head =
		put(shape(block(model, "Head", Vector3.new(1.2, 1.2, 1.2), skin), Enum.MeshType.Cylinder), headAt)
	local face = Instance.new("Decal")
	face.Face = Enum.NormalId.Front
	face.Texture = FACE_TEXTURE
	face.Parent = head
	if hair then
		-- A dome on top, for they are seen from the side too, and the back.
		put(
			shape(block(model, "Hair", Vector3.new(1.5, 0.92, 1.44), hair.color), Enum.MeshType.Sphere),
			headAt * CFrame.new(0, 0.38, 0.08)
		)
		local long = if hair.long then 1.5 else 0.7
		put(
			block(model, "HairBack", Vector3.new(1.24, long, 0.3), hair.back or hair.color),
			headAt * CFrame.new(0, 0.35 - long / 2, 0.56)
		)
	end
	local sleeve = if shirt and shirt.long then top else skin
	local arm = Vector3.new(0.95 * w, ARM * h, 0.95)
	local figure: Figure = {
		fan = fan,
		-- Looking at the star, from wherever it stands.
		root = pivot
			* CFrame.lookAt(Vector3.new(fan.x, 0, fan.z), Vector3.new(0, 0, math.clamp(fan.z, -4, 0))),
		height = h,
		width = w,
		still = still,
		left = block(model, "LeftArm", arm, sleeve),
		right = block(model, "RightArm", arm, sleeve),
		phone = nil,
	}
	if fan.kind == "phone" then
		local phone = block(model, "Phone", Vector3.new(0.62, 1.05, 0.12), PHONE)
		local screen = block(model, "PhoneScreen", Vector3.new(0.52, 0.9, 0.04), PHONE_SCREEN)
		screen.Material = Enum.Material.Neon
		figure.phone = phone
		-- Held upright, the lens to the star and the screen to its owner.
		local hand = CFrame.new(1.4 * w, 4 * h + 0.35, -ARM * h - 0.1)
		put(phone, hand)
		put(screen, hand * CFrame.new(0, 0, 0.08))
	elseif fan.kind == "sign" then
		local paint = SIGNS[1 + seed % #SIGNS]
		local board = block(model, "Sign", Vector3.new(4, 1.7, 0.14), paint.card)
		writeSign(board, words, paint.pen)
		-- Over the head, turned to the star and the camera both.
		local turn = if fan.x < 0 then 1 else -1
		put(
			board,
			CFrame.new(0, 4 * h + 2.3, -0.5)
				* CFrame.Angles(0, turn * math.rad(54), 0)
				* CFrame.Angles(0, 0, turn * math.rad(-4))
		)
	end
	model.Parent = parent
	return figure
end

-- The fans of the carpet whose mark is at `pivot`, in the order of
-- CarpetShow.fans. `seed` picks who came; `words` are on their signs.
function CarpetFans.new(pivot: CFrame, crowd: { CarpetShow.Fan }, seed: number, words: string): Fans
	local folder = Instance.new("Folder")
	folder.Name = "StarFans"
	local figures: { Figure } = {}
	local phones: { BasePart } = {}
	for index, fan in crowd do
		local figure = build(folder, pivot, fan, seed * 64 + index, words)
		table.insert(figures, figure)
		if figure.phone then
			table.insert(phones, figure.phone)
		end
	end

	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local function step(t: number, wild: number, shareOf: (index: number) -> number)
		local count = 0
		local function move(part: BasePart, at: CFrame)
			count += 1
			parts[count] = part
			frames[count] = at
		end
		for index, figure in figures do
			local pose = CarpetShow.pose(figure.fan, t, wild)
			local up = pose.hop - (1 - shareOf(index)) * UNDER
			local body = figure.root * CFrame.new(0, up, 0)
			for _, piece in figure.still do
				move(piece.part, body * piece.at)
			end
			local h, w = figure.height, figure.width
			local reach = CFrame.new(0, -ARM * h / 2 + 0.3, 0)
			local shoulder = 4 * h - 0.3
			move(
				figure.left,
				body * CFrame.new(-1.45 * w, shoulder, 0) * CFrame.Angles(pose.left, 0, 0) * reach
			)
			move(
				figure.right,
				body * CFrame.new(1.45 * w, shoulder, 0) * CFrame.Angles(pose.right, 0, 0) * reach
			)
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	step(0, 0, function()
		return 0
	end)
	folder.Parent = Workspace

	return {
		step = step,
		lens = function(roll: number): Vector3
			local phone = phones[math.clamp(1 + math.floor(roll * #phones), 1, math.max(#phones, 1))]
			return if phone
				then (phone.CFrame * CFrame.new(0, 0.3, -0.2)).Position
				else (pivot * CFrame.new(-6, 5, -3)).Position
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return CarpetFans
