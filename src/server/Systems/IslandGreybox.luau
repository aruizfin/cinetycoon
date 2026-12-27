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
-- Round 2 (docs/13 section 10): a sunny afternoon light (an evening since
-- D-085: Logic/CinemaLight), town buildings with window columns, doors and
-- roof boxes, a billboard for each of our films, parked cars and street
-- lamps, a Ciak Ciak Pellicano statue and flower beds on the plaza, a
-- fountain that sprays, and umbrellas, boats, rocks and a lifeguard tower on
-- the beach.
--
-- Round 3 (docs/13 section 11, D-074): town buildings with windows on the
-- back and on the ends the plaza sees, brick, sandstone and tiled roofs, and
-- shop fronts on the corners; the plaza's lawns get more trees and low
-- hedges, and the square terracotta tiles.
--
-- Basements (D-037, docs/16-FLOORS.md slice F4): under each plot the sand
-- terrain is cleared and the island's flat top is cut open, once, as the map
-- is built (Logic/BasementPit has the sizes). Build lines the pit; the land
-- tiles cover it. A real map built in Studio needs the same holes.
--
-- Budget (from the lag thread's measurements, docs/15-PERFORMANCE.md):
-- under 1,500 parts for the whole island, few big parts rather than many
-- small ones, and no shadows from small props. Guests cost far more.

local CollectionService = game:GetService("CollectionService")
local GeometryService = game:GetService("GeometryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BasementPit = require(Shared:WaitForChild("Logic"):WaitForChild("BasementPit"))
local Config = require(Shared:WaitForChild("Config"))
local CinemaLight = require(Shared:WaitForChild("Logic"):WaitForChild("CinemaLight"))
local HeadlinerWords = require(Shared:WaitForChild("Logic"):WaitForChild("HeadlinerWords"))
local IslandLayout = require(Shared:WaitForChild("Logic"):WaitForChild("IslandLayout"))
local FilmReels = require(Shared:WaitForChild("FilmReels"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local Creatures = require(Shared:WaitForChild("Creatures"))

type Params = IslandLayout.Params
type Lot = IslandLayout.Lot
type Box = IslandLayout.Box

-- Where the basements' pits go: each plot's ground floor top (its base's
-- top, turned like the plot), and the pit's sizes.
export type Basements = {
	plots: { CFrame },
	sizes: BasementPit.Sizes,
}

local IslandGreybox = {}

local LAND = 0 -- the top of the island's grass, where hedges, trees and the town stand
local GROUND = 0.2 -- the top of the roads, the plaza and the plots' land tiles
local CURB = 0.45 -- the top of a sidewalk
local BEACH = -2 -- the dry sand (terrain), two studs under the grass
local SEA_RADIUS = 1150 -- studs of sea around the centre; the haze hides the edge
local SEA_FLOOR = -23
local FLOOR_HEIGHT = 10 -- studs per storey of a town building
local SEED = 34 -- the same town every time (D-034)
local STATUE_MESH_WAIT = 20 -- seconds the plaza statue waits for the real Pellicano's mesh (D-066)
local PLAQUE_TAG = "HeadlinerPlaque" -- on the statue's plaque: each client shows its own player's stars on it (HeadlinerController)

local COLORS = {
	asphalt = Color3.fromRGB(58, 60, 68),
	sidewalk = Color3.fromRGB(196, 190, 178),
	paving = Color3.fromRGB(214, 200, 176),
	square = Color3.fromRGB(206, 150, 112), -- warm terracotta tiles round the tower (round 3)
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

local CAR_COLORS = {
	Color3.fromRGB(214, 58, 58),
	Color3.fromRGB(52, 108, 196),
	Color3.fromRGB(245, 200, 60),
	Color3.fromRGB(236, 236, 230),
	Color3.fromRGB(64, 170, 150),
	Color3.fromRGB(240, 130, 50),
	Color3.fromRGB(150, 90, 200),
}

local FLOWER_COLORS = {
	Color3.fromRGB(240, 90, 140),
	Color3.fromRGB(250, 210, 60),
	Color3.fromRGB(230, 60, 60),
	Color3.fromRGB(170, 110, 230),
	Color3.fromRGB(255, 150, 60),
	Color3.fromRGB(245, 245, 245),
}

-- A film's colours and lettering come as text (FilmReels): read them safely.
local function colorOf(hex: string, fallback: Color3): Color3
	local ok, color = pcall(Color3.fromHex, hex)
	return if ok then color else fallback
end

local function fontOf(name: string): Enum.Font
	local ok, font = pcall(function(): any
		return (Enum.Font :: any)[name]
	end)
	return if ok and typeof(font) == "EnumItem" then font :: Enum.Font else Enum.Font.FredokaOne
end

-- PARTS ----------------------------------------------------------------------

type Look = {
	material: Enum.Material?,
	collide: boolean?, -- default true
	shadow: boolean?, -- default false: small props cast no shadow
	shape: Enum.PartType?,
	transparency: number?,
	reflect: number?, -- Reflectance: glass that mirrors the sky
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
	newPart.Reflectance = options.reflect or 0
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

-- One face of a part, to write on. Give it its part once it is written.
local function writing(face: Enum.NormalId, pixelsPerStud: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0
	return gui
end

-- A sign's letters (Shared/Fonts, D-104) as big as their box: it is `tall`
-- of the face's height, with its middle `down` of the way down. Scaled text
-- tops out at 100 pixels, so fewer pixels per stud make bigger letters.
local function letters(gui: SurfaceGui, text: string, color: Color3, down: number, tall: number)
	local textLabel = Instance.new("TextLabel")
	textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	textLabel.Position = UDim2.fromScale(0.5, down)
	textLabel.Size = UDim2.fromScale(1, tall)
	textLabel.BackgroundTransparency = 1
	textLabel.TextScaled = true
	textLabel.FontFace = Fonts.sign
	textLabel.TextColor3 = color
	textLabel.Text = text
	textLabel.Parent = gui
end

-- A sign: text on one face of a part. A line of text keeps air over and
-- under its letters, so its box goes a little past the part's edges and the
-- letters fill the sign.
local function label(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = writing(face, 20)
	letters(gui, text, color, 0.5, 1 + 0.15 / #string.split(text, "\n"))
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

-- LIGHT AND AIR --------------------------------------------------------------

-- The island's light: the look Logic/CinemaLight picks (D-085: a warm,
-- low evening sun; CinemaLight.ACTIVE = "classic" brings back the sunny
-- afternoon of before). Only while the greybox runs: a hand-built map brings
-- its own light. The place's own Atmosphere, Bloom and SunRays are tuned,
-- not doubled. Lights down in the screen rooms and build mode's work light
-- are each player's own (CinemaLightController).
local function rgb(value: CinemaLight.RGB): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function lighting()
	local look = CinemaLight.active()
	local mix = look.mix
	Lighting.ClockTime = look.clockTime
	Lighting.GeographicLatitude = look.latitude
	Lighting.Brightness = mix.brightness
	Lighting.Ambient = rgb(mix.ambient)
	Lighting.OutdoorAmbient = rgb(mix.outdoorAmbient)
	Lighting.ColorShift_Top = rgb(mix.colorShiftTop)
	Lighting.ExposureCompensation = mix.exposure
	Lighting.EnvironmentDiffuseScale = mix.diffuseScale
	Lighting.EnvironmentSpecularScale = mix.specularScale
	Lighting.GlobalShadows = true

	local atmosphere: Atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = look.atmosphere.density
	atmosphere.Offset = look.atmosphere.offset
	atmosphere.Color = rgb(mix.atmosphereColor)
	atmosphere.Decay = rgb(look.atmosphere.decay)
	atmosphere.Glare = mix.glare
	atmosphere.Haze = mix.haze
	atmosphere.Parent = Lighting

	local bloom: BloomEffect = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Enabled = true
	bloom.Intensity = look.bloom.intensity
	bloom.Size = look.bloom.size
	bloom.Threshold = look.bloom.threshold
	bloom.Parent = Lighting

	local rays: SunRaysEffect = Lighting:FindFirstChildOfClass("SunRaysEffect")
		or Instance.new("SunRaysEffect")
	rays.Enabled = true
	rays.Intensity = look.rays.intensity
	rays.Spread = look.rays.spread
	rays.Parent = Lighting

	-- The place's own DepthOfField blurs what is far away: it does little for
	-- this camera and costs a phone's graphics chip (docs/17 section 7.4).
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("DepthOfFieldEffect") then
			effect.Enabled = false
		end
	end

	-- Our own, by name: other code may keep a colour correction of its own.
	local existing = Lighting:FindFirstChild("IslandColor")
	local color: ColorCorrectionEffect = if existing and existing:IsA("ColorCorrectionEffect")
		then existing
		else Instance.new("ColorCorrectionEffect")
	color.Name = "IslandColor"
	color.Saturation = mix.saturation
	color.Contrast = mix.contrast
	color.TintColor = rgb(mix.tint)
	color.Parent = Lighting

	local clouds: Clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = look.clouds.cover
	clouds.Density = look.clouds.density
	clouds.Color = rgb(look.clouds.color)
	clouds.Parent = workspace.Terrain
end

-- GROUND AND TERRAIN ---------------------------------------------------------

-- The island's grass: one flat part, its top at LAND, level with the plots
-- (their land tiles lie on top at GROUND). Not terrain: see fillTerrain.
local ISLAND_THICKNESS = 4 -- studs of the flat top, over the sand

local function islandGround(folder: Folder, p: Params)
	local radius = IslandLayout.islandRadius(p)
	column(
		folder,
		"Island",
		0,
		0,
		LAND - ISLAND_THICKNESS,
		ISLAND_THICKNESS,
		radius * 2,
		COLORS.grass,
		{ material = Enum.Material.Grass }
	)
end

-- Clears the sand under each plot for its basement's pit and the walls
-- round it (the voxels' ragged edge ends inside the walls).
local function carveBasements(basements: Basements)
	local terrain = workspace.Terrain
	local hole = BasementPit.carve(basements.sizes)
	for _, top in basements.plots do
		terrain:FillBlock(
			top * CFrame.new(hole.x, hole.y, hole.z),
			Vector3.new(hole.sx, hole.sy, hole.sz),
			Enum.Material.Air
		)
	end
end

-- Cuts the island's flat top open over every plot (one CSG subtract, a
-- second or so, so it runs after the map is up). Its collision follows the
-- holes exactly, so a dug basement is open to the land tiles over it. If
-- the cut fails the top stays whole: the basement still works, with the
-- island's 4 studs under its ceiling.
local function cutIsland(map: Instance, basements: Basements)
	local folder = map:FindFirstChild("Island")
	local island = if folder then folder:FindFirstChild("Island") else nil
	if folder == nil or island == nil or not island:IsA("BasePart") then
		warn("[IslandGreybox] no island part to cut the basements' pits out of")
		return
	end
	local started = os.clock()
	local hole = BasementPit.cut(basements.sizes, ISLAND_THICKNESS)
	local cutters: { Instance } = {}
	for _, top in basements.plots do
		local cutter = Instance.new("Part")
		cutter.Anchored = true
		cutter.Size = Vector3.new(hole.sx, hole.sy, hole.sz)
		cutter.CFrame = top * CFrame.new(hole.x, hole.y, hole.z)
		table.insert(cutters, cutter)
	end
	local ok, result = pcall(function()
		return GeometryService:SubtractAsync(island, cutters, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		})
	end)
	for _, cutter in cutters do
		cutter:Destroy()
	end
	local made: { Instance }? = if ok and type(result) == "table" then result else nil
	local cut: Instance? = if made then made[1] else nil
	if cut == nil or not cut:IsA("BasePart") then
		warn(
			`[IslandGreybox] could not cut the island over the basements: {if ok then "no result" else result}`
		)
		return
	end
	if cut:IsA("PartOperation") then
		cut.UsePartColor = true
	end
	cut.Name = island.Name
	cut.Anchored = true
	cut.Color = island.Color
	cut.Material = island.Material
	cut.CanCollide = island.CanCollide
	cut.CanQuery = island.CanQuery
	cut.CanTouch = island.CanTouch
	cut.CastShadow = island.CastShadow
	cut.Parent = folder
	island:Destroy()
	print(
		`[IslandGreybox] cut the island over {#basements.plots} basements in {string.format(
			"%.2f",
			os.clock() - started
		)} s`
	)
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
		local gui = writing(face, 6)
		for index, letter in string.split("CINE", "") do
			-- 9 studs tall and 11 apart, all of them under the lit crown
			-- (it hid half of the C until D-104).
			letters(gui, letter, COLORS.glow, (12.2 + 11 * (index - 1)) / 54, 0.32)
		end
		gui.Parent = tower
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

-- The Legendary guest's figure on its plinth: the same model as in the
-- cinemas, three times life size, frozen and still.
local function statueFigure(folder: Folder, at: CFrame)
	-- Its game-ready model (D-066) once Roblox has loaded it; the server has
	-- just started, so wait a little for it.
	local ok, built = pcall(Creatures.build, Config.Headliner.species, STATUE_MESH_WAIT)
	local model = if ok then built else nil
	if model == nil then
		warn("[IslandGreybox] no Pellicano statue: the creature did not build")
		return
	end
	CollectionService:RemoveTag(model, Creatures.TAG) -- not a guest: nothing animates it
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
	model.Name = "PellicanoStatue"
	model:ScaleTo(3)
	-- Stand it on the plinth: its lowest point on the gold top.
	model:PivotTo(at)
	local box, size = model:GetBoundingBox()
	local lift = (at.Y + 3.6) - (box.Position.Y - size.Y / 2)
	model:PivotTo(at + Vector3.new(0, lift, 0))
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = item.Transparency < 1 and item.Size.Magnitude > 4
		elseif item:IsA("JointInstance") then
			item:Destroy() -- anchored parts need no joints
		end
	end
	if folder.Parent then
		model.Parent = folder
	else
		model:Destroy() -- the map was rebuilt while it loaded
	end
end

-- The statue's plaque (D-103): his name, what he wants, and on a dark strip
-- one place for each cinema star he wants. Each client lights as many as its
-- own player's cinema has (HeadlinerController finds the strip's "Words" and
-- "Star1", "Star2" ... by name): everyone reads their own.
local function statuePlaque(plaque: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Text"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	local function line(parent: Instance, name: string, text: string, color: Color3): TextLabel
		local textLabel = Instance.new("TextLabel")
		textLabel.Name = name
		textLabel.BackgroundTransparency = 1
		textLabel.TextScaled = true
		textLabel.FontFace = Fonts.sign
		textLabel.TextColor3 = color
		textLabel.Text = text
		textLabel.Parent = parent
		return textLabel
	end
	local wanted = Config.Headliner.stars
	local species = Creatures.getSpecies(Config.Headliner.species)
	local called = string.upper(if species then species.displayName else "Legendary guest")
	local name = line(gui, "Who", called, COLORS.dark)
	name.Position = UDim2.fromScale(0.04, 0.06)
	name.Size = UDim2.fromScale(0.92, 0.3)
	local wish = `ONLY VISITS {wanted}-STAR CINEMAS`
	local wants = line(gui, "Wants", wish, COLORS.dark)
	wants.Position = UDim2.fromScale(0.04, 0.37)
	wants.Size = UDim2.fromScale(0.92, 0.23)

	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = COLORS.dark
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromScale(0.08, 0.64)
	strip.Size = UDim2.fromScale(0.84, 0.29)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = strip
	strip.Parent = gui
	local words = line(strip, "Words", HeadlinerWords.plaque("away"), COLORS.glow)
	words.Position = UDim2.fromScale(0.06, 0.14)
	words.Size = UDim2.fromScale(0.5, 0.72)
	for index = 1, wanted do
		local star = line(strip, `Star{index}`, "⭐", COLORS.white)
		star.Position = UDim2.fromScale(0.59 + (index - 1) * 0.36 / wanted, 0.1)
		star.Size = UDim2.fromScale(0.36 / wanted, 0.8)
		star.TextTransparency = 0.72 -- not earned: StarsController's faint star
	end
	gui.Parent = plaque
	CollectionService:AddTag(plaque, PLAQUE_TAG)
end

-- The Legendary guest, Ciak Ciak Pellicano (D-024), three times life size
-- on a marble plinth: the star guest every cinema has to earn (D-103). The
-- plinth goes up at once; the figure follows when its model is ready
-- (deferred, so the plaza's folder is in the map by then).
local function statue(folder: Folder, at: CFrame)
	task.defer(statueFigure, folder, at)
	part(folder, "Plinth", Vector3.new(11, 3, 11), at * CFrame.new(0, 1.5, 0), COLORS.marble, {
		material = Enum.Material.Marble,
		shadow = true,
	})
	part(folder, "PlinthTop", Vector3.new(12, 0.6, 12), at * CFrame.new(0, 3.3, 0), COLORS.gold, {
		material = Enum.Material.Metal,
	})
	local plaque = part(
		folder,
		"Plaque",
		Vector3.new(10, 2.7, 0.3),
		at * CFrame.new(0, 1.55, -5.6),
		COLORS.gold,
		{ material = Enum.Material.Metal, collide = false, query = false }
	)
	statuePlaque(plaque)
end

-- A flower bed: a wooden box and three round bushes of flowers.
local function flowerBed(folder: Folder, at: CFrame, random: Random)
	part(folder, "FlowerBed", Vector3.new(10, 1.2, 4), at * CFrame.new(0, 0.6, 0), COLORS.wood, {
		material = Enum.Material.Wood,
	})
	for index = -1, 1 do
		local size = 2.6 + random:NextNumber() * 0.8
		part(
			folder,
			"Flowers",
			Vector3.new(size, size * 0.8, size),
			at * CFrame.new(index * 3, 1.4, 0),
			FLOWER_COLORS[random:NextInteger(1, #FLOWER_COLORS)],
			{ shape = Enum.PartType.Ball, material = Enum.Material.Grass, collide = false, query = false }
		)
	end
end

-- Water that jumps up round the tower's foot and falls back in.
local function spray(folder: Folder)
	local holder =
		part(folder, "Spray", Vector3.new(1, 1, 1), CFrame.new(0, GROUND + 2, 0), COLORS.fountain, {
			transparency = 1,
			collide = false,
			query = false,
		})
	for index = 0, 3 do
		local angle = index * math.pi / 2 + math.pi / 4
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(math.sin(angle) * 11, 0, math.cos(angle) * 11)
		attachment.Parent = holder
		-- Soft white puffs (the engine's own smoke texture) that rise about 8
		-- studs and fall back: small sparkles were hard to see.
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
		emitter.LightEmission = 0.15
		emitter.Size = NumberSequence.new(1.4, 2.6)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.6, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(1.3, 1.6)
		emitter.Rate = 60
		emitter.Speed = NumberRange.new(20, 24)
		emitter.SpreadAngle = Vector2.new(4, 4)
		emitter.Acceleration = Vector3.new(0, -30, 0)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = attachment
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
		COLORS.square,
		{ material = Enum.Material.CeramicTiles }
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
	-- Between the paths: a big tree and a smaller one in the lawn, a low
	-- hedge along its edge (round 3), a lamp and a bench on the rim.
	local lawn = radius - 14
	local slice = math.pi / (2 * p.plotCount) -- half the angle between two paths
	for index = 1, p.plotCount * 2 do
		local angle = lots[1].yaw + (index - 0.5) * math.pi / p.plotCount
		local tx, tz = onCircle(angle, (middle + lawn) / 2 - 4)
		tree(folder, tx, tz, 15, GROUND)
		-- The small one by the hedge, to one side and then the other.
		local sx, sz = onCircle(angle + (if index % 2 == 0 then 0.11 else -0.11), lawn - 26)
		tree(folder, sx, sz, 11, GROUND)
		-- Straight, just inside the lawn's round edge, stopping short of both
		-- paths. Players walk through it: it is only there to be seen.
		local hedgeAt = lawn - 6
		local hx, hz = onCircle(angle, hedgeAt)
		part(
			folder,
			"Hedge",
			Vector3.new(2 * hedgeAt * math.tan(slice - 0.07), 2.6, 2),
			CFrame.new(hx, GROUND + 1.3, hz) * CFrame.Angles(0, angle, 0),
			COLORS.hedge,
			{ material = Enum.Material.Grass, collide = false, query = false }
		)
		local lx, lz = onCircle(angle, radius - 4)
		lamp(folder, lx, lz, GROUND)
		-- On the paved rim, its back to the road, looking at the tower.
		local bx, bz = onCircle(angle + 0.06, radius - 9)
		bench(folder, CFrame.new(bx, GROUND, bz) * CFrame.Angles(0, angle, 0))
	end
	landmark(folder, lots[1].yaw)
	spray(folder)
	-- On the square, between each lot's path and the next street's: the
	-- statue by the first lot's path (the spawn's side), flower beds by the
	-- others, every one facing out.
	local random = Random.new(SEED + 4)
	local step = math.pi / p.plotCount
	for index = 0, 2 * p.plotCount - 1, 2 do
		local angle = lots[1].yaw + (index + 0.5) * step
		local x, z = onCircle(angle, 44)
		local at = CFrame.lookAt(Vector3.new(x, GROUND, z), Vector3.new(x * 2, GROUND, z * 2))
		if index == 0 then
			statue(folder, at)
		else
			flowerBed(folder, at, random)
		end
	end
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
-- A parked car, long side along `cframe`'s Z: a body, a cabin, two axles.
local function car(parent: Instance, cframe: CFrame, color: Color3)
	part(parent, "Car", Vector3.new(4.6, 1.8, 10), cframe * CFrame.new(0, 1.9, 0), color, {
		material = Enum.Material.SmoothPlastic,
		query = false,
	})
	part(parent, "CarCabin", Vector3.new(4.2, 1.7, 5.2), cframe * CFrame.new(0, 3.65, 0.6), COLORS.glass, {
		material = Enum.Material.Glass,
		query = false,
	})
	for _, along in { -3.2, 3.2 } do
		part(
			parent,
			"Wheels",
			Vector3.new(5, 2.2, 2.2),
			cframe * CFrame.new(0, 1.1, along),
			COLORS.dark,
			{ shape = Enum.PartType.Cylinder, query = false }
		)
	end
end

-- Lamps along both sides of each town street, and a few cars parked at
-- the kerb, never in front of the street's first stretch by the ring road.
local function streetLife(folder: Folder, p: Params, streetWidth: number)
	local random = Random.new(SEED + 3)
	for wedge = 1, p.plotCount do
		local street = IslandLayout.townStreet(p, wedge, streetWidth)
		local along = Vector3.new(math.sin(street.yaw), 0, math.cos(street.yaw))
		local across = Vector3.new(math.cos(street.yaw), 0, -math.sin(street.yaw))
		local centre = Vector3.new(street.x, 0, street.z)
		local length = street.depth
		for _, side in { -1, 1 } do
			for _, fraction in { 0.38, 0.72 } do
				local at = centre
					+ along * (length * (fraction - 0.5))
					+ across * side * (streetWidth / 2 + 1)
				lamp(folder, at.X, at.Z, CURB)
			end
		end
		for index, fraction in { 0.3, 0.55, 0.85 } do
			local side = if (wedge + index) % 2 == 0 then 1 else -1
			local at = centre + along * (length * (fraction - 0.5)) + across * side * (streetWidth / 2 - 3)
			local turn = if random:NextNumber() < 0.5 then 0 else math.pi
			local frame = CFrame.lookAt(at, at + along) * CFrame.Angles(0, turn, 0)
				+ Vector3.new(0, GROUND, 0)
			car(folder, frame, CAR_COLORS[random:NextInteger(1, #CAR_COLORS)])
		end
	end
end

local function lotEdges(folder: Folder, p: Params, lots: { Lot }, spots: { IslandLayout.TownSpot })
	local size = p.lotSize
	local open = 24 -- studs of each side left open by the sidewalk
	for _, lot in lots do
		local back = IslandLayout.lotBox(lot, 0, size + 1, size + 4, 2)
		slab(folder, "Hedge", back, LAND + 3, 3, COLORS.hedge, Enum.Material.Grass)
		for _, side in { -1, 1 } do
			local hedge = IslandLayout.lotBox(lot, side * (size / 2 + 1), (size + open) / 2, 2, size - open)
			slab(folder, "Hedge", hedge, LAND + 3, 3, COLORS.hedge, Enum.Material.Grass)
		end
		for _, spot in IslandLayout.cornerLamps(p) do
			local corner = IslandLayout.toWorld(lot, spot.x, spot.z)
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

-- Town buildings (round 3, D-074): windows on the back too, not only the
-- front. A building is a solid shop storey at the bottom, a glass core above
-- it set back behind the wall's face, and bands of wall that wrap all four
-- sides between the rows of windows; piers that run through the building
-- from front to back split each row into windows on the front and the back
-- at once. That is about as many parts as one strip of windows a storey on
-- the front. The first building of each row, whose end faces the plaza, also
-- gets piers from end to end, so that end has windows too.
local SHOP_STOREY = FLOOR_HEIGHT + 3 -- the shop storey's wall, up to the first windows' sill
local WINDOW_ROW = 5 -- studs of glass in every storey above the shop
local GLASS_INSET = 0.3 -- studs the glass sits behind the wall's face
local PIER_INSET = 0.15 -- the piers' face sits between the glass and the bands
local PIER_WIDTH = 2.6

local GLASS = Color3.fromRGB(58, 82, 110) -- shop windows
local GLASS_TINTS = { -- the rows of windows, one tint a building
	GLASS,
	Color3.fromRGB(50, 92, 104),
	Color3.fromRGB(70, 78, 96),
}
local GLASS_SHINE = 0.22 -- Reflectance: the windows mirror the sky a little

-- Red, brown and cream bricks, and warm sandstone.
local BRICK_COLORS = {
	Color3.fromRGB(168, 78, 62),
	Color3.fromRGB(146, 86, 66),
	Color3.fromRGB(190, 112, 82),
	Color3.fromRGB(122, 72, 62),
	Color3.fromRGB(218, 196, 164),
}
local SANDSTONE_COLORS = {
	Color3.fromRGB(226, 196, 150),
	Color3.fromRGB(214, 176, 128),
	Color3.fromRGB(236, 214, 176),
}
local ROOF_TILES = {
	{ color = Color3.fromRGB(176, 78, 54), material = Enum.Material.ClayRoofTiles },
	{ color = Color3.fromRGB(150, 64, 48), material = Enum.Material.ClayRoofTiles },
	{ color = Color3.fromRGB(70, 76, 92), material = Enum.Material.RoofShingles },
	{ color = Color3.fromRGB(98, 74, 62), material = Enum.Material.RoofShingles },
}
local SHOP_BASE = Color3.fromRGB(64, 58, 54) -- the shop storey is the wall's colour darkened towards this
local STONE = Color3.fromRGB(222, 212, 192) -- under brick

type Style = {
	wall: Color3,
	material: Enum.Material,
	base: Color3, -- the shop storey under the windows
	baseMaterial: Enum.Material,
	trim: Color3, -- the cornice
	roof: { color: Color3, material: Enum.Material }?, -- a pitched tiled roof, or nil for a flat one
	glass: Color3, -- the rows of windows
}

-- A building's walls and roof. Its own dice, three throws a building, so
-- the town keeps the storeys and colours it had before round 3.
local function styleOf(big: boolean, storeys: number, wall: Color3, plaster: boolean, dice: Random): Style
	local wallRoll, colourRoll, roofRoll = dice:NextNumber(), dice:NextNumber(), dice:NextNumber()
	local material = if plaster then Enum.Material.Plaster else Enum.Material.Concrete
	if wallRoll < 0.3 then
		wall = BRICK_COLORS[math.floor(colourRoll * #BRICK_COLORS) + 1]
		material = Enum.Material.Brick
	elseif wallRoll < 0.42 then
		wall = SANDSTONE_COLORS[math.floor(colourRoll * #SANDSTONE_COLORS) + 1]
		material = Enum.Material.Sandstone
	end
	-- Small shops of one or two storeys mostly get a tiled roof.
	local roof = if not big
			and storeys <= 2
			and roofRoll < 0.65
		then ROOF_TILES[math.floor(roofRoll / 0.65 * #ROOF_TILES) + 1]
		else nil
	return {
		wall = wall,
		material = material,
		-- Brick above a pale stone shop storey; the others a shade darker below.
		base = if storeys <= 1
			then wall
			elseif material == Enum.Material.Brick then STONE
			else wall:Lerp(SHOP_BASE, 0.14),
		baseMaterial = if storeys > 1 and material == Enum.Material.Brick
			then Enum.Material.Limestone
			else material,
		trim = wall:Lerp(Color3.new(1, 1, 1), 0.45),
		roof = roof,
		glass = GLASS_TINTS[math.floor(colourRoll * 7) % #GLASS_TINTS + 1],
	}
end

-- A roof that slopes down to the street and to the back: two wedges of
-- wall under two tiled slopes that hang over the walls a little.
local function pitchedRoof(
	folder: Folder,
	frame: CFrame,
	spot: IslandLayout.TownSpot,
	top: number,
	style: Style
)
	local roof = style.roof :: { color: Color3, material: Enum.Material }
	local half = spot.depth / 2
	local rise = math.min(half * 0.7, 8)
	for _, side in { -1, 1 } do
		-- A wedge's slope falls towards its -Z: the front half as it is, the back half turned round.
		local turn = if side < 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
		local gable = Instance.new("WedgePart")
		gable.Name = "Gable"
		gable.Anchored = true
		gable.Size = Vector3.new(spot.width, rise, half)
		gable.CFrame = frame * CFrame.new(0, top + rise / 2, side * half / 2) * turn
		gable.Color = style.wall
		gable.Material = style.material
		gable.CastShadow = false
		gable.CanTouch = false
		gable.CanQuery = false
		gable.Parent = folder
		local slope = math.atan2(rise, half)
		local length = math.sqrt(rise * rise + half * half)
		local tiles = frame
			* CFrame.new(0, top + rise / 2, side * half / 2)
			* CFrame.Angles(side * slope, 0, 0)
			* CFrame.new(0, 0.25, 0)
		part(folder, "Roof", Vector3.new(spot.width + 1.6, 0.5, length + 1.2), tiles, roof.color, {
			material = roof.material,
			shadow = true,
		})
	end
end

-- A shop's front on one face of its storey: a window, a door, an awning.
-- `at` puts the face's middle at the ground, its outside towards -Z.
local function shopFront(folder: Folder, at: CFrame, across: number, awning: Color3, door: boolean)
	part(
		folder,
		"ShopWindow",
		Vector3.new(across - 6, 6, 0.4),
		at * CFrame.new(0, 4, -0.1),
		GLASS,
		{ material = Enum.Material.Glass, reflect = GLASS_SHINE, collide = false, query = false }
	)
	if door then
		part(
			folder,
			"Door",
			Vector3.new(4, 6.6, 0.3),
			at * CFrame.new(0, 3.3, -0.4),
			COLORS.wood,
			{ material = Enum.Material.Wood, collide = false, query = false }
		)
	end
	part(
		folder,
		"Awning",
		Vector3.new(across - 4, 0.4, 3),
		at * CFrame.new(0, 8, -1.5) * CFrame.Angles(math.rad(-12), 0, 0),
		awning,
		{ material = Enum.Material.Fabric, collide = false, query = false }
	)
end

-- Where a building stands in its row, and what that adds to it.
type Place = {
	shopIndex: number, -- its name in the list of shop names
	roofProp: boolean, -- a water tank may stand on its roof (none under a billboard)
	corner: boolean, -- first on its side of the street: a shop front on the end facing the plaza too
	endWindows: boolean, -- the plaza sees its end: windows on both ends too
}

-- Builds one town building and returns its roof's top, over the land.
local function townBuilding(
	folder: Folder,
	spot: IslandLayout.TownSpot,
	random: Random,
	detail: Random,
	dice: Random,
	place: Place
): number
	local big = spot.width >= 36
	local storeys = if big then random:NextInteger(3, 6) else random:NextInteger(1, 3)
	local height = storeys * FLOOR_HEIGHT + 4
	local frame = CFrame.new(spot.x, LAND, spot.z) * CFrame.Angles(0, spot.yaw, 0)
	local wall = WALL_COLORS[random:NextInteger(1, #WALL_COLORS)]
	local plaster = random:NextNumber() < 0.5
	local style = styleOf(big, storeys, wall, plaster, dice)
	local width, depth = spot.width, spot.depth
	local solid = if storeys > 1 then SHOP_STOREY else height - 2
	-- The shop storey: the whole of a one-storey shop.
	part(
		folder,
		"Building",
		Vector3.new(width, solid, depth),
		frame * CFrame.new(0, solid / 2, 0),
		style.base,
		{
			material = style.baseMaterial,
			shadow = true,
			query = false,
		}
	)
	-- The top of the walls, cornice and all: a tiled roof sits on it, a
	-- flat one lies on it.
	local wallTop = solid
	if storeys > 1 then
		local rows = storeys - 1
		local windowTop = FLOOR_HEIGHT * rows + 8 -- the top row's head: the cornice starts here
		wallTop = if style.roof then windowTop + 2.5 else height + 1
		part(
			folder,
			"Windows",
			Vector3.new(width - 2 * GLASS_INSET, windowTop - solid + 1, depth - 2 * GLASS_INSET),
			frame * CFrame.new(0, (solid + windowTop) / 2, 0),
			style.glass,
			{ material = Enum.Material.Glass, reflect = GLASS_SHINE, shadow = true, query = false }
		)
		-- Wall between one row of windows and the next, all the way round.
		for row = 1, rows - 1 do
			local bottom = FLOOR_HEIGHT * row + 8
			part(
				folder,
				"Band",
				Vector3.new(width, WINDOW_ROW, depth),
				frame * CFrame.new(0, bottom + WINDOW_ROW / 2, 0),
				style.wall,
				{ material = style.material, collide = false, query = false }
			)
		end
		-- Piers through the building split every row into windows about 9
		-- studs wide, on the front and the back at once; on a corner
		-- building, piers across it do the same on both ends.
		local piers = if width >= 44 then 3 elseif width >= 28 then 2 else 1
		local crossPiers = if not place.endWindows
			then 0
			elseif depth >= 36 then 3
			elseif depth >= 24 then 2
			else 1
		local middle = (solid + windowTop) / 2
		for index = 1, piers + crossPiers do
			local cross = index > piers
			local size = if cross
				then Vector3.new(width - 2 * PIER_INSET, windowTop - solid, PIER_WIDTH)
				else Vector3.new(PIER_WIDTH, windowTop - solid, depth - 2 * PIER_INSET)
			local at = if cross
				then CFrame.new(0, middle, ((index - piers) / (crossPiers + 1) - 0.5) * depth)
				else CFrame.new((index / (piers + 1) - 0.5) * width, middle, 0)
			part(folder, "Pier", size, frame * at, style.wall, {
				material = style.material,
				collide = false,
				query = false,
			})
		end
		-- The cornice over the top row, a little proud of the walls.
		part(
			folder,
			"Cornice",
			Vector3.new(width + 0.8, wallTop - windowTop, depth + 0.8),
			frame * CFrame.new(0, (windowTop + wallTop) / 2, 0),
			style.trim,
			{ material = Enum.Material.Concrete, shadow = true, query = false }
		)
	elseif not style.roof then
		wallTop = solid + 3
		part(
			folder,
			"Cornice",
			Vector3.new(width + 0.6, 3, depth + 0.6),
			frame * CFrame.new(0, solid + 1.5, 0),
			style.trim,
			{ material = Enum.Material.Concrete, query = false }
		)
	end
	local roofTop = wallTop
	if style.roof then
		pitchedRoof(folder, frame, spot, wallTop, style)
	else
		-- A flat roof inside the cornice's edge.
		roofTop = wallTop + 0.4
		part(
			folder,
			"Roof",
			Vector3.new(width - 0.8, 0.4, depth - 0.8),
			frame * CFrame.new(0, wallTop + 0.2, 0),
			COLORS.dark,
			{ material = Enum.Material.Slate }
		)
	end
	-- The front (local -Z) faces the street: a shop window, a door, an
	-- awning, a sign; a corner building's end facing the plaza too.
	local awning = AWNING_COLORS[random:NextInteger(1, #AWNING_COLORS)]
	shopFront(folder, frame * CFrame.new(0, 0, -depth / 2), width, awning, true)
	if place.corner then
		local towardPlaza = if spot.side > 0 then -math.pi / 2 else math.pi / 2
		shopFront(
			folder,
			frame * CFrame.new(spot.side * width / 2, 0, 0) * CFrame.Angles(0, towardPlaza, 0),
			depth,
			awning,
			false
		)
	end
	local names = if big then BIG_SHOPS else SHOPS
	local sign = part(
		folder,
		"ShopSign",
		Vector3.new(math.min(width - 8, 24), 3, 0.4),
		frame * CFrame.new(0, 10.5, -depth / 2 - 0.3),
		COLORS.dark,
		{ collide = false, query = false }
	)
	label(sign, Enum.NormalId.Front, names[(place.shopIndex - 1) % #names + 1], COLORS.glow)
	-- A water tank on the roof of half the big buildings (not under a
	-- billboard). Round 3 dropped the fan boxes on the other half: no one
	-- saw them from the ground, and the parts went into windows. The dice
	-- roll either way, so the other roofs keep theirs.
	if big then
		local at = frame
			* CFrame.new(detail:NextNumber(-width / 4, width / 4), roofTop, detail:NextNumber(0, depth / 4))
		local tank = detail:NextNumber() < 0.5
		if place.roofProp and tank then
			column(folder, "WaterTank", at.X, at.Z, LAND + roofTop, 5, 6, COLORS.wood, {
				material = Enum.Material.WoodPlanks,
				query = false,
			})
		end
	end
	return roofTop
end

-- A rooftop billboard for one of our films, in the film's own colours and
-- lettering (FilmReels), facing the plaza. `roof`: the roof's top.
local function billboard(folder: Folder, spot: IslandLayout.TownSpot, roof: number, film: FilmReels.Film)
	local width, tall, lift = 24, 13, 5
	local position = Vector3.new(spot.x, LAND + roof + lift + tall / 2, spot.z)
	local facing = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
	for _, side in { -1, 1 } do
		local leg = facing * CFrame.new(side * width / 3, -(tall + lift) / 2, 0.6)
		part(folder, "BillboardLeg", Vector3.new(0.8, lift, 0.8), leg, COLORS.dark, { query = false })
	end
	local board = part(folder, "Billboard", Vector3.new(width, tall, 0.8), facing, COLORS.dark, {
		query = false,
		shadow = true,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local paper = Instance.new("Frame")
	paper.Size = UDim2.fromScale(1, 1)
	paper.BackgroundColor3 = Color3.new(1, 1, 1)
	paper.BorderSizePixel = 0
	local gradient = Instance.new("UIGradient")
	local top = colorOf(film.paper[1] or "", COLORS.dark)
	local bottom = colorOf(film.paper[#film.paper] or "", top)
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = paper
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLORS.gold
	stroke.Thickness = 10
	stroke.Parent = paper
	local function line(text: string, y: number, h: number, font: Font, color: Color3)
		local textLabel = Instance.new("TextLabel")
		textLabel.BackgroundTransparency = 1
		textLabel.Position = UDim2.fromScale(0.06, y)
		textLabel.Size = UDim2.fromScale(0.88, h)
		textLabel.TextScaled = true
		textLabel.FontFace = font
		textLabel.TextColor3 = color
		textLabel.Text = text
		textLabel.Parent = paper
	end
	line("NOW SHOWING", 0.05, 0.19, Fonts.sign, COLORS.glow)
	line(film.title, 0.25, 0.42, Font.fromEnum(fontOf(film.font)), colorOf(film.ink, COLORS.white))
	line(film.tagline, 0.7, 0.18, Fonts.sign, COLORS.white)
	paper.Parent = gui
	gui.Parent = board
end

-- The films' billboards: on the big building nearest the plaza on one side
-- of every town street, then on the other sides, so each street shows the
-- plaza a film. Spots come nearest-first along each side of each street.
local function billboardFilms(spots: { IslandLayout.TownSpot }): { [IslandLayout.TownSpot]: FilmReels.Film }
	local firsts: { IslandLayout.TownSpot } = {}
	local taken: { [number]: boolean } = {}
	for _, spot in spots do
		local key = spot.wedge * 2 + (if spot.side < 0 then 0 else 1)
		if spot.width >= 36 and not taken[key] then
			taken[key] = true
			table.insert(firsts, spot)
		end
	end
	table.sort(firsts, function(a: IslandLayout.TownSpot, b: IslandLayout.TownSpot): boolean
		if a.side ~= b.side then
			return a.side < b.side
		end
		return a.wedge < b.wedge
	end)
	local films: { [IslandLayout.TownSpot]: FilmReels.Film } = {}
	for index, film in FilmReels.films do
		local spot = firsts[index]
		if spot then
			films[spot] = film
		end
	end
	return films
end

local function town(folder: Folder, spots: { IslandLayout.TownSpot })
	local random = Random.new(SEED)
	local detail = Random.new(SEED + 2) -- its own dice, so the buildings keep their colours
	local dice = Random.new(SEED + 6) -- walls and roofs (round 3), the same way
	local films = billboardFilms(spots)
	local small, big = 0, 0
	local cornered: { [number]: boolean } = {}
	local bigSeen: { [number]: boolean } = {}
	for _, spot in spots do
		-- Spots come nearest the plaza first on each side of each street.
		local row = spot.wedge * 2 + (if spot.side < 0 then 0 else 1)
		local isBig = spot.width >= 36
		local corner = not cornered[row]
		cornered[row] = true
		-- The first big building of a row stands up behind the small corner
		-- shop, so the plaza sees the whole of its end.
		local firstBig = isBig and not bigSeen[row]
		bigSeen[row] = bigSeen[row] or isBig
		local film = films[spot]
		if isBig then
			big += 1
			local roof = townBuilding(folder, spot, random, detail, dice, {
				shopIndex = big,
				roofProp = film == nil,
				corner = corner,
				endWindows = corner or firstBig,
			})
			if film then
				billboard(folder, spot, roof, film)
			end
		else
			small += 1
			townBuilding(folder, spot, random, detail, dice, {
				shopIndex = small,
				roofProp = true,
				corner = corner,
				endWindows = corner,
			})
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

-- A beach umbrella with a towel in its shade. The canopy is a squashed
-- ball (a sphere mesh stretches to its part's size): a flat disc looked like
-- a plank from the sand.
local function umbrella(parent: Instance, at: CFrame, color: Color3, towel: Color3)
	column(parent, "UmbrellaPole", at.X, at.Z, at.Y, 7.5, 0.35, COLORS.white, { query = false })
	local canopy = part(
		parent,
		"Umbrella",
		Vector3.new(9, 2.6, 9),
		at * CFrame.new(0, 7.4, 0) * CFrame.Angles(math.rad(10), 0, 0),
		color,
		{
			material = Enum.Material.Fabric,
			collide = false,
			query = false,
		}
	)
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere
	dome.Parent = canopy
	part(parent, "Towel", Vector3.new(3.2, 0.15, 6.4), at * CFrame.new(2.6, 0.08, 1), towel, {
		material = Enum.Material.Fabric,
		collide = false,
		query = false,
	})
end

-- A small boat on the water, its long side along `at`'s Z.
local function boat(parent: Instance, at: CFrame, color: Color3)
	part(parent, "Hull", Vector3.new(5.5, 2.4, 14), at * CFrame.new(0, 0.6, 0), color, {
		material = Enum.Material.SmoothPlastic,
		shadow = true,
		query = false,
	})
	part(parent, "HullStripe", Vector3.new(5.7, 0.5, 14.2), at * CFrame.new(0, 1.3, 0), COLORS.white, {
		query = false,
	})
	part(parent, "BoatCabin", Vector3.new(4, 2.6, 4.5), at * CFrame.new(0, 3.1, 1.6), COLORS.white, {
		query = false,
	})
end

-- People things on the sand: umbrellas, boats tied up by the pier, rocks
-- at the water's edge, and a lifeguard tower facing the sea.
local function beachLife(folder: Folder, p: Params, lots: { Lot })
	local island = IslandLayout.islandRadius(p)
	local random = Random.new(SEED + 5)
	local pierAngle = IslandLayout.wedgeAngle(p, 1)
	local function awayFromPier(angle: number): boolean
		return math.abs(math.atan2(math.sin(angle - pierAngle), math.cos(angle - pierAngle))) > 0.1
	end
	-- Umbrellas in little groups, between the palms and the water, on the
	-- flat dry sand (it starts to slope about 40 studs out from the grass).
	for cluster = 1, 6 do
		local middle = lots[1].yaw + (cluster - 0.25) * math.pi / 3
		for member = -1, 1 do
			local angle = middle + member * 0.018
			if awayFromPier(angle) then
				local x, z = onCircle(angle, island + 28 + random:NextNumber() * 6)
				local at = CFrame.new(x, BEACH, z) * CFrame.Angles(0, angle + random:NextNumber() * 0.6, 0)
				umbrella(
					folder,
					at,
					AWNING_COLORS[random:NextInteger(1, #AWNING_COLORS)],
					FLOWER_COLORS[random:NextInteger(1, #FLOWER_COLORS)]
				)
			end
		end
	end
	-- Boats moored along the pier's side, bows out to sea.
	local along = Vector3.new(math.sin(pierAngle), 0, math.cos(pierAngle))
	local across = Vector3.new(along.Z, 0, -along.X)
	for index, distance in { 70, 92, 114 } do
		local side = if index % 2 == 0 then -1 else 1
		local at = along * (island + distance) + across * side * 12 + Vector3.new(0, -4, 0)
		boat(folder, CFrame.lookAt(at, at + along), CAR_COLORS[(index * 2) % #CAR_COLORS + 1])
	end
	-- Rocks where the sand meets the sea.
	for index = 1, 10 do
		local angle = lots[1].yaw + (index + random:NextNumber()) * 2 * math.pi / 10
		if awayFromPier(angle) then
			local x, z = onCircle(angle, island + 52 + random:NextNumber() * 10)
			local size = 4 + random:NextNumber() * 5
			local turn =
				CFrame.Angles(random:NextNumber() * 6, random:NextNumber() * 6, random:NextNumber() * 6)
			part(
				folder,
				"Rock",
				Vector3.new(size, size * 0.7, size * 0.9),
				CFrame.new(x, -3, z) * turn,
				COLORS.sidewalk,
				{
					material = Enum.Material.Slate,
					query = false,
				}
			)
		end
	end
	-- The lifeguard tower, across the island from the pier.
	local towerAngle = pierAngle + math.pi
	local tx, tz = onCircle(towerAngle, island + 30)
	local look = CFrame.lookAt(Vector3.new(tx, BEACH, tz), Vector3.new(tx * 2, BEACH, tz * 2))
	for _, corner in
		{ Vector3.new(-2, 0, -2), Vector3.new(2, 0, -2), Vector3.new(-2, 0, 2), Vector3.new(2, 0, 2) }
	do
		local leg = look * CFrame.new(corner)
		column(folder, "TowerLeg", leg.X, leg.Z, BEACH, 7, 0.6, COLORS.white, { query = false })
	end
	part(folder, "TowerDeck", Vector3.new(6, 0.6, 6), look * CFrame.new(0, 7.3, 0), COLORS.wood, {
		material = Enum.Material.WoodPlanks,
		query = false,
	})
	part(folder, "TowerHut", Vector3.new(5, 4, 4.5), look * CFrame.new(0, 9.6, 0.4), COLORS.red, {
		query = false,
		shadow = true,
	})
	part(folder, "TowerRoof", Vector3.new(6.4, 0.5, 6), look * CFrame.new(0, 11.85, 0.2), COLORS.white, {
		query = false,
	})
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
		-- Players still appear here, but the template's grey pad and black
		-- decal no longer sit on the square next to the statue.
		spawn.Transparency = 1
		spawn.CanCollide = false
		for _, child in spawn:GetChildren() do
			if child:IsA("Decal") then
				child.Transparency = 1
			end
		end
	end
end

-- PUBLIC API -----------------------------------------------------------------

-- Builds the island's scenery into `map`. `tidy` removes the template
-- Baseplate and moves the spawn (do it at runtime; in Edit, by hand).
-- `basements`: the plots to dig a basement's pit under (slice F4).
function IslandGreybox.build(map: Instance, p: Params, tidy: boolean, basements: Basements?)
	local lots = IslandLayout.lots(p)
	local townOptions = IslandLayout.defaultTown()
	local spots = IslandLayout.townSpots(p, townOptions)
	if tidy then
		tidyTemplate(lots)
	end
	fillTerrain(p)
	if basements then
		carveBasements(basements)
	end
	lighting()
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
	group(map, "StreetLife", function(folder)
		streetLife(folder, p, townOptions.streetWidth)
	end)
	group(map, "Beach", function(folder)
		beach(folder, p, lots)
	end)
	group(map, "BeachLife", function(folder)
		beachLife(folder, p, lots)
	end)
	if basements then
		task.spawn(cutIsland, map, basements)
	end
end

return IslandGreybox
