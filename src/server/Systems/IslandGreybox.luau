--!strict
-- IslandGreybox: the scenery of the greybox island map (D-034,
-- docs/13-CITY-ISLAND-MAP.md): the island's grass (one flat part), the sea
-- and the beach (terrain), the plaza and its landmark, the ring road and
-- the town streets, town buildings, hedges round the lots, trees, palms,
-- and a pier with a lighthouse.
--
-- Grey-box quality on purpose: plain anchored parts in Roblox materials,
-- so the team can see the layout, play on it, and build the real map over
-- it (Greybox.buildIsland). Positions come from Logic/IslandLayout (unit
-- tested); this module only turns them into parts.
--
-- Budget (from the lag thread's measurements, docs/15-PERFORMANCE.md):
-- under 1,500 parts for the whole island, few big parts rather than many
-- small ones, and no shadows from small props. Guests cost far more.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IslandLayout =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("IslandLayout"))

type Params = IslandLayout.Params
type Lot = IslandLayout.Lot
type Box = IslandLayout.Box

local IslandGreybox = {}

local LAND = 0 -- the top of the island's grass, where hedges, trees and the town stand
local GROUND = 0.2 -- the top of the roads, the plaza and the plots' land tiles
local CURB = 0.45 -- the top of a sidewalk
local BEACH = -2 -- the dry sand (terrain), two studs under the grass
local SEA_RADIUS = 1150 -- studs of sea around the centre; the haze hides the edge
local SEA_FLOOR = -23
local FLOOR_HEIGHT = 10 -- studs per storey of a town building
local SEED = 34 -- the same town every time (D-034)

local COLORS = {
	asphalt = Color3.fromRGB(58, 60, 68),
	sidewalk = Color3.fromRGB(196, 190, 178),
	paving = Color3.fromRGB(214, 200, 176),
	line = Color3.fromRGB(245, 205, 60),
	zebra = Color3.fromRGB(240, 240, 235),
	grass = Color3.fromRGB(92, 156, 70),
	lawn = Color3.fromRGB(96, 158, 72),
	hedge = Color3.fromRGB(52, 112, 56),
	trunk = Color3.fromRGB(110, 80, 52),
	leaves = Color3.fromRGB(72, 150, 66),
	palm = Color3.fromRGB(66, 164, 80),
	marble = Color3.fromRGB(236, 232, 222),
	fountain = Color3.fromRGB(70, 160, 210),
	tower = Color3.fromRGB(150, 36, 46),
	gold = Color3.fromRGB(212, 170, 70),
	glow = Color3.fromRGB(255, 214, 120),
	dark = Color3.fromRGB(34, 36, 46),
	glass = Color3.fromRGB(70, 96, 120),
	wood = Color3.fromRGB(150, 110, 70),
	white = Color3.fromRGB(240, 240, 236),
	red = Color3.fromRGB(196, 46, 46),
}

local WALL_COLORS = {
	Color3.fromRGB(240, 226, 196),
	Color3.fromRGB(204, 112, 84),
	Color3.fromRGB(150, 210, 180),
	Color3.fromRGB(140, 190, 230),
	Color3.fromRGB(240, 152, 140),
	Color3.fromRGB(245, 215, 120),
	Color3.fromRGB(190, 160, 220),
	Color3.fromRGB(220, 190, 150),
	Color3.fromRGB(86, 160, 160),
	Color3.fromRGB(235, 235, 230),
}

local AWNING_COLORS = {
	Color3.fromRGB(200, 50, 50),
	Color3.fromRGB(40, 90, 170),
	Color3.fromRGB(40, 130, 80),
	Color3.fromRGB(240, 190, 40),
	Color3.fromRGB(230, 100, 150),
	Color3.fromRGB(240, 130, 40),
}

-- Made-up shops, no brands (D-002 and D-011 apply to the town too).
local SHOPS = {
	"PIZZA",
	"ARCADE",
	"ICE CREAM",
	"BOOKS",
	"BAKERY",
	"CAFE",
	"TOYS",
	"FLOWERS",
	"BURGERS",
	"SURF SHOP",
	"DINER",
	"CANDY",
	"TACOS",
	"NOODLES",
	"DONUTS",
	"MUSIC",
	"BIKES",
	"SALON",
}
local BIG_SHOPS = { "HOTEL", "APARTMENTS", "OFFICES", "BANK", "GYM", "MARKET" }

-- Original street names, one per town street.
local STREETS = { "Popcorn St", "Reel Rd", "Ticket Ln", "Matinee Way", "Encore Ave", "Usher St" }

-- PARTS ----------------------------------------------------------------------

type Look = {
	material: Enum.Material?,
	collide: boolean?, -- default true
	shadow: boolean?, -- default false: small props cast no shadow
	shape: Enum.PartType?,
	transparency: number?,
	query: boolean?, -- default true; props say false, so build mode's taps and the camera pass through
}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	look: Look?
): Part
	local options: Look = look or {}
	local newPart = Instance.new("Part")
	newPart.Name = name
	newPart.Anchored = true
	newPart.Size = size
	newPart.CFrame = cframe
	newPart.Color = color
	newPart.Material = options.material or Enum.Material.SmoothPlastic
	newPart.CanCollide = options.collide ~= false
	newPart.CastShadow = options.shadow == true
	newPart.CanTouch = false
	newPart.CanQuery = options.query ~= false
	newPart.Transparency = options.transparency or 0
	if options.shape then
		newPart.Shape = options.shape
	end
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	newPart.Parent = parent
	return newPart
end

-- A flat piece of ground from a layout box: its top at `top`, `thick` deep.
local function slab(
	parent: Instance,
	name: string,
	box: Box,
	top: number,
	thick: number,
	color: Color3,
	material: Enum.Material
): Part
	local cframe = CFrame.new(box.x, top - thick / 2, box.z) * CFrame.Angles(0, box.yaw, 0)
	return part(
		parent,
		name,
		Vector3.new(box.width, thick, box.depth),
		cframe,
		color,
		{ material = material }
	)
end

-- A cylinder standing up (Roblox cylinders lie along X), its foot at `bottom`.
local function column(
	parent: Instance,
	name: string,
	x: number,
	z: number,
	bottom: number,
	height: number,
	across: number,
	color: Color3,
	look: Look?
): Part
	local options: Look = if look then table.clone(look) else {}
	options.shape = Enum.PartType.Cylinder
	local cframe = CFrame.new(x, bottom + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	return part(parent, name, Vector3.new(height, across, across), cframe, color, options)
end

-- Text on one face of a part. Scaled text tops out at 100 pixels, so fewer
-- pixels per stud make bigger letters (the tower's CINE).
local function label(
	target: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	pixelsPerStud: number?
)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 20
	gui.LightInfluence = 0
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.FredokaOne
	textLabel.TextColor3 = color
	textLabel.Text = text
	textLabel.Parent = gui
	gui.Parent = target
end

local function tree(parent: Instance, x: number, z: number, size: number, base: number)
	column(parent, "Trunk", x, z, base, size * 0.7, size * 0.18, COLORS.trunk, { query = false })
	local crown = size * 0.9
	part(
		parent,
		"Leaves",
		Vector3.new(crown, crown, crown),
		CFrame.new(x, base + size * 0.7 + crown * 0.35, z),
		COLORS.leaves,
		{ material = Enum.Material.Grass, shape = Enum.PartType.Ball, collide = false, query = false }
	)
end

local function palm(parent: Instance, x: number, z: number, height: number, turn: number, ground: number)
	-- A trunk that leans a little, and two crossed fronds on top.
	local lean = CFrame.Angles(0, turn, 0) * CFrame.Angles(math.rad(8), 0, 0)
	local foot = CFrame.new(x, ground, z) * lean
	local trunk = foot * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	part(
		parent,
		"Trunk",
		Vector3.new(height, 1.4, 1.4),
		trunk,
		COLORS.trunk,
		{ shape = Enum.PartType.Cylinder, query = false }
	)
	local top = foot * CFrame.new(0, height, 0)
	for _, angle in { 0, math.pi / 2 } do
		local frond = top * CFrame.Angles(0, angle + turn, 0) * CFrame.Angles(0, 0, math.rad(6))
		part(parent, "Fronds", Vector3.new(16, 0.6, 3.2), frond, COLORS.palm, {
			material = Enum.Material.Grass,
			collide = false,
			query = false,
		})
	end
end

local function lamp(parent: Instance, x: number, z: number, base: number)
	column(parent, "LampPost", x, z, base, 11, 0.6, COLORS.dark, { query = false })
	part(parent, "LampHead", Vector3.new(1.6, 1, 1.6), CFrame.new(x, base + 11.4, z), COLORS.glow, {
		material = Enum.Material.Neon,
		collide = false,
		query = false,
	})
end

local function bench(parent: Instance, cframe: CFrame)
	part(parent, "Bench", Vector3.new(6, 0.5, 2), cframe * CFrame.new(0, 1.6, 0), COLORS.wood, {
		material = Enum.Material.Wood,
		query = false,
	})
	part(parent, "BenchBack", Vector3.new(6, 1.6, 0.4), cframe * CFrame.new(0, 2.6, 0.9), COLORS.wood, {
		material = Enum.Material.Wood,
		query = false,
	})
end

-- Builds a group of scenery out of the world, then puts it in at once.
local function group(map: Instance, name: string, build: (Folder) -> ())
	local folder = Instance.new("Folder")
	folder.Name = name
	build(folder)
	folder.Parent = map
end

local function onCircle(angle: number, radius: number): (number, number)
	return math.sin(angle) * radius, math.cos(angle) * radius
end

-- GROUND AND TERRAIN ---------------------------------------------------------

-- The island's grass: one flat part, its top at LAND, level with the plots
-- (their land tiles lie on top at GROUND). Not terrain: see fillTerrain.
local function islandGround(folder: Folder, p: Params)
	local radius = IslandLayout.islandRadius(p)
	column(folder, "Island", 0, 0, LAND - 4, 4, radius * 2, COLORS.grass, { material = Enum.Material.Grass })
end

-- The beach and the sea. Terrain snaps to 4-stud voxels, so a fill cannot
-- put its surface at any height. Measured in Studio (2026-12-06): a sand
-- FillCylinder whose top is anywhere from -7.5 to -3.5 makes a surface at
-- -2, from -11.5 to -7.5 one at -6 (and so on, every 4 studs); a water fill
-- from -7.5 to -3.5 makes water at -4. A fill from -3.5 to 0 makes a
-- surface at +2, over the roads and the plots, which is why the island's
-- flat top is a part. Each fill below names the surface it gives.
-- Terrain is only filled where there is none yet, so a place that has its
-- own terrain keeps it.
local function fillTerrain(p: Params)
	local terrain = workspace.Terrain
	local ok, cells = pcall(function()
		return terrain:CountCells()
	end)
	if ok and cells > 0 then
		warn("[IslandGreybox] the place already has terrain; the island keeps it and adds no sea")
		return
	end
	local beach = IslandLayout.beachRadius(p)
	local function disc(radius: number, top: number, material: Enum.Material)
		local height = top - SEA_FLOOR
		terrain:FillCylinder(CFrame.new(0, SEA_FLOOR + height / 2, 0), height, radius, material)
	end
	disc(SEA_RADIUS, -5.5, Enum.Material.Water) -- the sea, its surface at -4
	disc(SEA_RADIUS, -21.5, Enum.Material.Sand) -- the sea floor at -18
	disc(beach + 70, -13.5, Enum.Material.Sand) -- -10: the water turns deep here
	disc(beach + 30, -9.5, Enum.Material.Sand) -- -6: shallow, light water over sand
	disc(beach - 20, -5.5, Enum.Material.Sand) -- BEACH (-2): dry sand, under the island too
	-- Turquoise water and pale sand; only while the greybox runs.
	terrain.WaterColor = Color3.fromRGB(32, 150, 170)
	terrain.WaterTransparency = 0.55
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(226, 206, 162))
end

-- PLAZA ----------------------------------------------------------------------

-- The landmark in the middle: a tall cinema tower with a lit crown, CINE on
-- every side, and a golden film reel on top. Seen from every lot.
local function landmark(folder: Folder, facing: number)
	-- The basin's stone shows round the edge; the water sits just above it.
	column(folder, "FountainRim", 0, 0, GROUND, 1.8, 52, COLORS.marble, { material = Enum.Material.Marble })
	column(folder, "FountainWater", 0, 0, GROUND + 1.7, 0.4, 48, COLORS.fountain, { collide = false })
	local tower = part(
		folder,
		"Tower",
		Vector3.new(12, 54, 12),
		CFrame.new(0, GROUND + 27, 0),
		COLORS.tower,
		{ material = Enum.Material.Brick, shadow = true }
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		label(tower, face, "C\nI\nN\nE", COLORS.glow, 8)
	end
	part(folder, "Crown", Vector3.new(15, 4, 15), CFrame.new(0, GROUND + 50, 0), COLORS.glow, {
		material = Enum.Material.Neon,
	})
	part(folder, "Cap", Vector3.new(13, 1.5, 13), CFrame.new(0, GROUND + 54.75, 0), COLORS.gold, {
		material = Enum.Material.Metal,
	})
	-- The reel's face looks at `facing` (and the opposite lot).
	local hub = CFrame.new(0, GROUND + 70.6, 0) * CFrame.Angles(0, facing - math.pi / 2, 0)
	part(folder, "Reel", Vector3.new(3, 30, 30), hub, COLORS.gold, {
		material = Enum.Material.Metal,
		shape = Enum.PartType.Cylinder,
		shadow = true,
	})
	for index = 0, 4 do
		local angle = index * 2 * math.pi / 5
		local hole = hub * CFrame.new(0, math.cos(angle) * 8.5, math.sin(angle) * 8.5)
		part(folder, "ReelHole", Vector3.new(3.2, 7, 7), hole, COLORS.dark, {
			shape = Enum.PartType.Cylinder,
			collide = false,
			query = false,
		})
	end
end

local function plaza(folder: Folder, p: Params, lots: { Lot })
	local radius = IslandLayout.plazaRadius(p)
	local middle = 58
	column(
		folder,
		"Paving",
		0,
		0,
		-0.4,
		GROUND + 0.4,
		radius * 2,
		COLORS.paving,
		{ material = Enum.Material.Pavement }
	)
	column(
		folder,
		"Lawn",
		0,
		0,
		GROUND,
		0.05,
		(radius - 14) * 2,
		COLORS.lawn,
		{ material = Enum.Material.Grass }
	)
	column(
		folder,
		"Square",
		0,
		0,
		GROUND,
		0.1,
		middle * 2,
		COLORS.paving,
		{ material = Enum.Material.Pavement }
	)
	-- Paths: a wide one to each lot's crossing, a narrow one to each town street.
	local length = radius - 14 - middle + 2
	for wedge = 1, p.plotCount do
		for _, path in
			{
				{ angle = lots[wedge].yaw, width = 14 },
				{ angle = IslandLayout.wedgeAngle(p, wedge), width = 10 },
			}
		do
			local x, z = onCircle(path.angle, middle - 1 + length / 2)
			-- Between the lawn's top and the square's, so nothing flickers.
			local cframe = CFrame.new(x, GROUND + 0.04, z) * CFrame.Angles(0, path.angle, 0)
			part(folder, "Path", Vector3.new(path.width, 0.08, length), cframe, COLORS.paving, {
				material = Enum.Material.Pavement,
			})
		end
	end
	-- Between the paths: a tree in the lawn, a lamp and a bench on the rim.
	for index = 1, p.plotCount * 2 do
		local angle = lots[1].yaw + (index - 0.5) * math.pi / p.plotCount
		local tx, tz = onCircle(angle, (middle + radius - 14) / 2)
		tree(folder, tx, tz, 12, GROUND)
		local lx, lz = onCircle(angle, radius - 4)
		lamp(folder, lx, lz, GROUND)
		-- On the paved rim, its back to the road, looking at the tower.
		local bx, bz = onCircle(angle + 0.06, radius - 9)
		bench(folder, CFrame.new(bx, GROUND, bz) * CFrame.Angles(0, angle, 0))
	end
	landmark(folder, lots[1].yaw)
end

-- ROADS ----------------------------------------------------------------------

local function roads(folder: Folder, p: Params, lots: { Lot }, streetWidth: number)
	local apothem = IslandLayout.apothem(p)
	local half = math.pi / p.plotCount
	for index, lot in lots do
		-- Each piece a hair higher than the last, so overlapping corners never flicker.
		local lift = index * 0.002
		slab(
			folder,
			"Road",
			IslandLayout.roadPiece(p, lot),
			GROUND + lift,
			1,
			COLORS.asphalt,
			Enum.Material.Asphalt
		)
		slab(
			folder,
			"Sidewalk",
			IslandLayout.lotSidewalk(p, lot),
			CURB + lift,
			1,
			COLORS.sidewalk,
			Enum.Material.Concrete
		)
		slab(
			folder,
			"Sidewalk",
			IslandLayout.plazaSidewalk(p, lot),
			CURB + lift,
			1,
			COLORS.sidewalk,
			Enum.Material.Concrete
		)
		-- A double yellow line down the middle, corner to corner.
		local middle = apothem - p.sidewalk - p.roadWidth / 2
		local length = 2 * middle * math.tan(half)
		for _, offset in { -0.45, 0.45 } do
			local line = IslandLayout.lotBox(lot, 0, -p.sidewalk - p.roadWidth / 2 + offset, length, 0.4)
			slab(folder, "Line", line, GROUND + lift + 0.02, 0.05, COLORS.line, Enum.Material.SmoothPlastic)
		end
		-- A zebra crossing from the plaza to the cinema's front.
		for bar = -2.5, 2.5 do
			local stripe = IslandLayout.lotBox(lot, 0, -p.sidewalk - p.roadWidth / 2 + bar * 4.5, 12, 2)
			slab(
				folder,
				"Crossing",
				stripe,
				GROUND + lift + 0.02,
				0.05,
				COLORS.zebra,
				Enum.Material.SmoothPlastic
			)
		end
	end
	-- Town streets, with a sidewalk each side and a name sign at the corner.
	for wedge = 1, p.plotCount do
		local street = IslandLayout.townStreet(p, wedge, streetWidth)
		slab(folder, "TownStreet", street, GROUND - 0.01, 1, COLORS.asphalt, Enum.Material.Asphalt)
		local across = Vector3.new(math.cos(street.yaw), 0, -math.sin(street.yaw))
		local startAt = apothem / math.cos(half) -- the corner of the lots' sidewalk
		local endAt = street.depth / 2 + math.sqrt(street.x * street.x + street.z * street.z)
		local along = Vector3.new(math.sin(street.yaw), 0, math.cos(street.yaw))
		local walkLength = endAt - startAt
		local walkMiddle = along * (startAt + walkLength / 2)
		for _, side in { -1, 1 } do
			local centre = walkMiddle + across * side * (streetWidth / 2 + 3)
			local box: Box = { x = centre.X, z = centre.Z, width = 6, depth = walkLength, yaw = street.yaw }
			slab(folder, "Sidewalk", box, CURB - 0.01, 1, COLORS.sidewalk, Enum.Material.Concrete)
		end
		local signAt = along * (startAt + 6) + across * (streetWidth / 2 + 3)
		column(folder, "SignPost", signAt.X, signAt.Z, CURB, 9, 0.5, COLORS.dark, { query = false })
		local board = part(
			folder,
			"StreetSign",
			Vector3.new(9, 1.6, 0.3),
			CFrame.new(signAt.X, CURB + 8.6, signAt.Z) * CFrame.Angles(0, street.yaw + math.pi / 2, 0),
			Color3.fromRGB(30, 110, 60),
			{ collide = false, query = false }
		)
		local name = STREETS[(wedge - 1) % #STREETS + 1]
		label(board, Enum.NormalId.Front, name, COLORS.white)
		label(board, Enum.NormalId.Back, name, COLORS.white)
	end
end

-- LOTS -----------------------------------------------------------------------

-- A low hedge along the back and the sides of every lot (open near the
-- street), lamps at its front corners, and trees in the yard behind it.
local function lotEdges(folder: Folder, p: Params, lots: { Lot }, spots: { IslandLayout.TownSpot })
	local size = p.lotSize
	local open = 24 -- studs of each side left open by the sidewalk
	for _, lot in lots do
		local back = IslandLayout.lotBox(lot, 0, size + 1, size + 4, 2)
		slab(folder, "Hedge", back, LAND + 3, 3, COLORS.hedge, Enum.Material.Grass)
		for _, side in { -1, 1 } do
			local hedge = IslandLayout.lotBox(lot, side * (size / 2 + 1), (size + open) / 2, 2, size - open)
			slab(folder, "Hedge", hedge, LAND + 3, 3, COLORS.hedge, Enum.Material.Grass)
			local corner = IslandLayout.toWorld(lot, side * (size / 2 - 6), -p.sidewalk / 2)
			lamp(folder, corner.x, corner.z, CURB)
		end
		local yard = size + p.backYard / 2
		for x = -size / 2 + 20, size / 2 - 20, 38 do
			local spot = IslandLayout.toWorld(lot, x, yard)
			local free = true
			for _, building in spots do
				if IslandLayout.contains(IslandLayout.grow(building, 8), spot.x, spot.z) then
					free = false
					break
				end
			end
			if free then
				tree(folder, spot.x, spot.z, 14, LAND)
			end
		end
	end
end

-- TOWN -----------------------------------------------------------------------

local function townBuilding(folder: Folder, spot: IslandLayout.TownSpot, random: Random, shopIndex: number)
	local big = spot.width >= 36
	local storeys = if big then random:NextInteger(3, 6) else random:NextInteger(1, 3)
	local height = storeys * FLOOR_HEIGHT + 4
	local frame = CFrame.new(spot.x, LAND, spot.z) * CFrame.Angles(0, spot.yaw, 0)
	local wall = WALL_COLORS[random:NextInteger(1, #WALL_COLORS)]
	local material = if random:NextNumber() < 0.5 then Enum.Material.Plaster else Enum.Material.Concrete
	local body = part(
		folder,
		"Building",
		Vector3.new(spot.width, height, spot.depth),
		frame * CFrame.new(0, height / 2, 0),
		wall,
		{
			material = material,
			shadow = true,
		}
	)
	body.CanQuery = false
	part(
		folder,
		"Roof",
		Vector3.new(spot.width + 1, 1, spot.depth + 1),
		frame * CFrame.new(0, height + 0.5, 0),
		COLORS.dark,
		{
			material = Enum.Material.Slate,
		}
	)
	-- The front (local -Z) faces the street: a shop window, an awning, a sign.
	local front = -spot.depth / 2
	part(
		folder,
		"ShopWindow",
		Vector3.new(spot.width - 6, 6, 0.4),
		frame * CFrame.new(0, 4, front - 0.1),
		COLORS.glass,
		{
			material = Enum.Material.Glass,
			collide = false,
			query = false,
		}
	)
	part(
		folder,
		"Awning",
		Vector3.new(spot.width - 4, 0.4, 3),
		frame * CFrame.new(0, 8, front - 1.5) * CFrame.Angles(math.rad(-12), 0, 0),
		AWNING_COLORS[random:NextInteger(1, #AWNING_COLORS)],
		{ material = Enum.Material.Fabric, collide = false, query = false }
	)
	local names = if big then BIG_SHOPS else SHOPS
	local sign = part(
		folder,
		"ShopSign",
		Vector3.new(math.min(spot.width - 8, 24), 3, 0.4),
		frame * CFrame.new(0, 10.5, front - 0.3),
		COLORS.dark,
		{ collide = false, query = false }
	)
	label(sign, Enum.NormalId.Front, names[(shopIndex - 1) % #names + 1], COLORS.glow)
	-- A band of windows on every upper storey, up to three.
	for storey = 1, math.min(storeys - 1, 3) do
		local y = FLOOR_HEIGHT * storey + 6
		part(
			folder,
			"Windows",
			Vector3.new(spot.width - 6, 3.4, 0.4),
			frame * CFrame.new(0, y, front - 0.1),
			COLORS.glass,
			{
				material = Enum.Material.Glass,
				collide = false,
				query = false,
			}
		)
	end
end

local function town(folder: Folder, spots: { IslandLayout.TownSpot })
	local random = Random.new(SEED)
	local small, big = 0, 0
	for _, spot in spots do
		if spot.width >= 36 then
			big += 1
			townBuilding(folder, spot, random, big)
		else
			small += 1
			townBuilding(folder, spot, random, small)
		end
	end
end

-- BEACH ----------------------------------------------------------------------

local function beach(folder: Folder, p: Params, lots: { Lot })
	local island = IslandLayout.islandRadius(p)
	local beachRadius = IslandLayout.beachRadius(p)
	local random = Random.new(SEED + 1)
	-- The pier and the lighthouse at the end of the first town street.
	local pierAngle = IslandLayout.wedgeAngle(p, 1)
	-- Palms round the beach, not on the pier.
	local count = 22
	for index = 1, count do
		local angle = lots[1].yaw + (index + random:NextNumber() * 0.5) * 2 * math.pi / count
		local gap = math.abs(math.atan2(math.sin(angle - pierAngle), math.cos(angle - pierAngle)))
		if gap > 0.12 then
			local x, z = onCircle(angle, island + 14 + random:NextNumber() * 14)
			palm(folder, x, z, 14 + random:NextNumber() * 6, random:NextNumber() * math.pi, BEACH - 0.3)
		end
	end
	local along = Vector3.new(math.sin(pierAngle), 0, math.cos(pierAngle))
	local from, to = island - 4, beachRadius + 75 -- from the grass's edge out to sea
	local deck = CFrame.lookAt(along * ((from + to) / 2), along * to) + Vector3.new(0, 0.5, 0)
	part(
		folder,
		"Pier",
		Vector3.new(12, 1, to - from),
		deck,
		COLORS.wood,
		{ material = Enum.Material.WoodPlanks, shadow = true }
	)
	for step = 1, 4 do
		local at = along * (from + step * (to - from) / 5)
		for _, side in { -1, 1 } do
			local post = at + Vector3.new(along.Z, 0, -along.X) * side * 5.5
			column(folder, "PierPost", post.X, post.Z, SEA_FLOOR + 4, -SEA_FLOOR - 4, 1, COLORS.trunk)
		end
	end
	local tip = along * (to + 6)
	column(folder, "LighthouseBase", tip.X, tip.Z, SEA_FLOOR + 4, 1 - SEA_FLOOR - 4, 22, COLORS.marble, {
		material = Enum.Material.Rock,
	})
	column(folder, "Lighthouse", tip.X, tip.Z, 1, 36, 11, COLORS.white, { shadow = true })
	column(folder, "LighthouseStripe", tip.X, tip.Z, 15, 7, 11.4, COLORS.red)
	column(folder, "LighthouseLamp", tip.X, tip.Z, 37, 6, 8, COLORS.glow, { material = Enum.Material.Neon })
	column(folder, "LighthouseCap", tip.X, tip.Z, 43, 2, 10, COLORS.red)
	-- An invisible wall out at sea keeps swimmers near the island.
	local wallAt = beachRadius + 110
	local sides = 24
	local width = 2 * wallAt * math.tan(math.pi / sides) + 2
	for index = 1, sides do
		local angle = (index - 0.5) * 2 * math.pi / sides
		local x, z = onCircle(angle, wallAt)
		local wall = part(
			folder,
			"SeaWall",
			Vector3.new(width, 60, 4),
			CFrame.new(x, 10, z) * CFrame.Angles(0, angle, 0),
			COLORS.white,
			{ transparency = 1 }
		)
		wall.CanQuery = false
	end
end

-- TEMPLATE -------------------------------------------------------------------

-- A new place comes with Roblox's grey Baseplate over where the sea goes,
-- and a spawn where the landmark stands: while the greybox runs, the
-- Baseplate goes (nothing is saved) and the spawn moves to the plaza.
local function tidyTemplate(lots: { Lot })
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") and baseplate.Size.X >= 512 then
		baseplate:Destroy()
	end
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
	if spawn then
		local angle = lots[1].yaw
		local x, z = onCircle(angle, 42)
		spawn.CFrame = CFrame.new(x, GROUND + spawn.Size.Y / 2, z) * CFrame.Angles(0, angle, 0)
	end
end

-- PUBLIC API -----------------------------------------------------------------

-- Builds the island's scenery into `map`. `tidy` removes the template
-- Baseplate and moves the spawn (do it at runtime; in Edit, by hand).
function IslandGreybox.build(map: Instance, p: Params, tidy: boolean)
	local lots = IslandLayout.lots(p)
	local townOptions = IslandLayout.defaultTown()
	local spots = IslandLayout.townSpots(p, townOptions)
	if tidy then
		tidyTemplate(lots)
	end
	fillTerrain(p)
	group(map, "Island", function(folder)
		islandGround(folder, p)
	end)
	group(map, "Plaza", function(folder)
		plaza(folder, p, lots)
	end)
	group(map, "Roads", function(folder)
		roads(folder, p, lots, townOptions.streetWidth)
	end)
	group(map, "LotEdges", function(folder)
		lotEdges(folder, p, lots, spots)
	end)
	group(map, "Town", function(folder)
		town(folder, spots)
	end)
	group(map, "Beach", function(folder)
		beach(folder, p, lots)
	end)
end

return IslandGreybox
