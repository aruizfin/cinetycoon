--!strict
-- RedCarpet: the photo spot in front of a cinema (D-103, "Catch it on
-- camera"; docs/36-STAR-PHOTOS.md). [Release]
--
-- A premiere on the street: a wall with the cinema's name all over it, a
-- gold star to stand on, a red carpet toward the door between velvet ropes,
-- and two studio lights. The server puts it up as a star comes and takes it
-- away afterwards (Systems/Photos); each client makes it pop up and brings
-- the crowd (RedCarpetController).
--
-- Its frame: the star's mark is the origin, on the ground, and the star
-- looks along -Z, at the camera. The star comes round the wall from +X, so
-- the ropes leave that corner open. Looks only: nothing touches anything.

local RedCarpet = {}

RedCarpet.TAG = "RedCarpet"
RedCarpet.WALL_WIDTH = 15.4
RedCarpet.WALL_HEIGHT = 10.4
RedCarpet.HALF_CARPET = 3.7 -- studs from its middle to its edge
RedCarpet.ROPE_X = 4.9 -- the ropes, either side
RedCarpet.BEHIND = 5.5 -- the wall's front, behind the mark (IslandLayout's WALL_TO_MARK)
RedCarpet.AHEAD = 12 -- the carpet's end, in front of it (MARK_TO_CARPET_END)

local THICK = 0.12
local TRIM = 0.35
local POST_GAP = 3.2

local COLORS = {
	wall = Color3.fromRGB(74, 40, 140), -- Marquee Night's purple (docs/05-UI.md)
	carpet = Color3.fromRGB(178, 18, 38), -- as the door's carpet (StarArrivalController)
	gold = Color3.fromRGB(255, 200, 40),
	brass = Color3.fromRGB(214, 170, 74),
	velvet = Color3.fromRGB(170, 20, 36),
	dark = Color3.fromRGB(34, 28, 46),
	name = Color3.fromRGB(255, 255, 255),
	star = Color3.fromRGB(255, 206, 72),
	light = Color3.fromRGB(255, 246, 226),
}

-- The wall says the cinema's name in a pattern, like the ones behind real
-- stars: names and stars take turns, so one of each always shows beside
-- whoever stands in front of it.
local ROWS = 6
local COLUMNS = 5

local function part(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Material = Enum.Material.SmoothPlastic
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Parent = model
	return made
end

local function metal(target: Part): Part
	target.Material = Enum.Material.Metal
	return target
end

-- A cylinder standing up (Roblox cylinders lie along X).
local function upright(
	model: Model,
	name: string,
	height: number,
	across: number,
	x: number,
	z: number,
	y: number
): Part
	local at = CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	local tube = metal(part(model, name, Vector3.new(height, across, across), at, COLORS.brass))
	tube.Shape = Enum.PartType.Cylinder
	return tube
end

local function surface(target: BasePart, face: Enum.NormalId, studs: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = studs
	gui.LightInfluence = 0.35 -- readable in the evening, still part of the street
	gui.Parent = target
	return gui
end

local function words(parent: Instance, value: string, color: Color3, at: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.Text = value
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = at
	label.Size = size
	label.Parent = parent
	return label
end

-- The wall's front: the pattern. Its back, to the plaza: what is going on.
local function writeWall(wall: Part, cinema: string)
	local front = surface(wall, Enum.NormalId.Front, 40)
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			local at = UDim2.fromScale((column - 0.5) / COLUMNS, (row - 0.5) / ROWS)
			if (row + column) % 2 == 0 then
				words(front, cinema, COLORS.name, at, UDim2.fromScale(0.86 / COLUMNS, 0.6 / ROWS))
			else
				words(front, "★", COLORS.star, at, UDim2.fromScale(0.5 / COLUMNS, 0.62 / ROWS))
			end
		end
	end
	local back = surface(wall, Enum.NormalId.Back, 24)
	words(back, "★ A STAR IS HERE ★", COLORS.star, UDim2.fromScale(0.5, 0.3), UDim2.fromScale(0.9, 0.22))
	words(back, cinema, COLORS.name, UDim2.fromScale(0.5, 0.62), UDim2.fromScale(0.86, 0.34))
end

-- A rope between two posts sags a little to the middle: two straight halves.
local function rope(model: Model, x: number, fromZ: number, toZ: number)
	local high, low = 2.75, 2.2
	local half = math.abs(toZ - fromZ) / 2
	local length = math.sqrt(half * half + (high - low) ^ 2)
	local tilt = math.atan2(high - low, half)
	local middle = (fromZ + toZ) / 2
	for _, side in { -1, 1 } do
		-- Along Z, tipped down toward the middle.
		local at = CFrame.new(x, (high + low) / 2, middle + side * half / 2)
			* CFrame.Angles(-side * tilt, 0, 0)
			* CFrame.Angles(0, math.pi / 2, 0)
		local piece = part(model, "Rope", Vector3.new(length, 0.34, 0.34), at, COLORS.velvet)
		piece.Shape = Enum.PartType.Cylinder
		piece.Material = Enum.Material.Fabric
	end
end

-- A row of brass posts with ropes along one side of the carpet, from `fromZ`
-- toward the camera.
local function ropes(model: Model, x: number, fromZ: number)
	local z = fromZ
	local last: number? = nil
	while z >= -RedCarpet.AHEAD do
		upright(model, "Post", 2.7, 0.36, x, z, 0.15)
		upright(model, "Foot", 0.18, 1.3, x, z, 0)
		local knob =
			metal(part(model, "Knob", Vector3.new(0.72, 0.72, 0.72), CFrame.new(x, 3.1, z), COLORS.brass))
		knob.Shape = Enum.PartType.Ball
		if last then
			rope(model, x, last, z)
		end
		last = z
		z -= POST_GAP
	end
end

-- A studio light on a stand, turned to the star.
local function studioLight(model: Model, x: number)
	local spot = Vector3.new(x, 9, -9.5)
	local pole = part(model, "LightPole", Vector3.new(0.3, 8.6, 0.3), CFrame.new(x, 4.3, -9.5), COLORS.dark)
	pole.Material = Enum.Material.Metal
	local look = CFrame.lookAt(spot, Vector3.new(0, 4.6, 0))
	part(model, "LightBox", Vector3.new(2.4, 1.9, 0.7), look * CFrame.new(0, 0, 0.4), COLORS.dark)
	local glow = part(model, "LightGlow", Vector3.new(2.1, 1.6, 0.1), look, COLORS.light)
	glow.Material = Enum.Material.Neon
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 62
	beam.Range = 30
	beam.Brightness = 1.1
	beam.Color = COLORS.light
	beam.Shadows = false
	beam.Parent = glow
end

-- A red carpet for the cinema called `cinema` (filtered already:
-- Plots.cinemaName). Not parented: pivot it onto the star's mark.
function RedCarpet.build(cinema: string): Model
	local model = Instance.new("Model")
	model.Name = "RedCarpet"

	local root = part(model, "Mark", Vector3.new(4.6, 0.05, 4.6), CFrame.new(0, THICK + 0.03, 0), COLORS.gold)
	root.Transparency = 1
	model.PrimaryPart = root
	root.PivotOffset = CFrame.new(0, -THICK - 0.03, 0)
	-- The star on the floor points at the camera, like everything here.
	local mark = surface(root, Enum.NormalId.Top, 40)
	words(mark, "★", COLORS.star, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.2, 1.2))

	-- The carpet and its gold edges.
	local length = RedCarpet.BEHIND + RedCarpet.AHEAD - 0.3
	local middle = (RedCarpet.BEHIND - 0.3 - RedCarpet.AHEAD) / 2
	local carpet = part(
		model,
		"Carpet",
		Vector3.new(2 * RedCarpet.HALF_CARPET, THICK, length),
		CFrame.new(0, THICK / 2, middle),
		COLORS.carpet
	)
	carpet.Material = Enum.Material.Fabric
	for _, side in { -1, 1 } do
		metal(
			part(
				model,
				"Trim",
				Vector3.new(TRIM, THICK, length),
				CFrame.new(side * (RedCarpet.HALF_CARPET - TRIM / 2), THICK / 2 + 0.02, middle),
				COLORS.gold
			)
		)
	end

	-- The wall in its gold frame, on two feet behind it.
	local width, height = RedCarpet.WALL_WIDTH, RedCarpet.WALL_HEIGHT
	local wallZ = RedCarpet.BEHIND + 0.2
	local wall = part(
		model,
		"Wall",
		Vector3.new(width, height, 0.4),
		CFrame.new(0, 0.5 + height / 2, wallZ),
		COLORS.wall
	)
	wall.CastShadow = true
	writeWall(wall, cinema)
	for _, side in { -1, 1 } do
		metal(
			part(
				model,
				"Frame",
				Vector3.new(0.5, height + 1, 0.7),
				CFrame.new(side * (width / 2 + 0.05), 0.5 + height / 2, wallZ),
				COLORS.gold
			)
		)
		metal(
			part(
				model,
				"Frame",
				Vector3.new(width, 0.5, 0.7),
				CFrame.new(0, 0.5 + height / 2 + side * (height / 2 + 0.05), wallZ),
				COLORS.gold
			)
		)
		part(
			model,
			"Brace",
			Vector3.new(0.5, 7, 0.5),
			CFrame.new(side * 5, 3.2, wallZ + 1.6) * CFrame.Angles(math.rad(-22), 0, 0),
			COLORS.dark
		)
	end

	ropes(model, -RedCarpet.ROPE_X, 4.4)
	ropes(model, RedCarpet.ROPE_X, 4.4 - 2 * POST_GAP)
	studioLight(model, -11)
	studioLight(model, 11)
	return model
end

return RedCarpet
