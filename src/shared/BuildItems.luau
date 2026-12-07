--!strict
-- BuildItems: makes the 3D model for each build-mode item (BuildCatalog).
--
-- Art first: if ReplicatedStorage > BuildItems holds a Model named like the
-- item id (for example "seat_row"), we clone it; see docs/06-BUILD-ITEMS.md
-- for the art contract. Otherwise we build a model from parts, so every item
-- works before its art exists. Walls and floors built from parts are final
-- art (D-030: with paint, Roblox's materials make the variety).
--
-- Every model is built with its pivot at the middle of its footprint on the
-- floor, its front facing -Z. A placed item gets an invisible "Hitbox" part
-- the size of its footprint (taps in build mode hit that, never thin legs).
-- Parts that take the player's paint carry the attribute `Paint` (PaintLook).
--
-- Shared, so build mode's ghost can be the real item (D-031 slice 2): the
-- server builds the placed models, and the client builds the same model as
-- a tinted preview (`preview`: no tags, so no controller mistakes a
-- ghost for a real counter or projector, and no light).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

type ItemDef = BuildCatalog.ItemDef

local BuildItems = {}

-- Placed items pass through guests until guests can path around them
-- (GuestNpcs sets the rule); players still bump into walls.
BuildItems.COLLISION_GROUP = "Layout"
-- A part with this attribute is walked on (a stair's ramp): it stays in the
-- default collision group, which guests and staff stand on too
-- (docs/16-FLOORS.md). Art for the stairs marks its ramp the same way.
BuildItems.WALKABLE = "Walkable"
-- A part with this attribute is an unseen wall up a stair's side, from the
-- floor to over a player's head at its top: the rail alone is low enough to
-- step over (Studio test, PR #34). Players bump into it and guests pass
-- through, like the rest of the item; a ghost drops it, as it drops the
-- ramp.
BuildItems.GUARD = "Guard"
-- On a wall that reaches the ceiling (`toCeiling`): the height it was asked
-- to reach, a floor being over it (nil: it stands in the open). Build draws
-- it again when that changes (docs/16-FLOORS.md, slice F3).
BuildItems.CEILING = "Ceiling"
local ART_FOLDER_NAME = "BuildItems"
local CELL = BuildCatalog.settings.cellSize
local SEAT_TOP = BuildCatalog.settings.seatTop
local DOOR_POST = 1 -- studs: a doorway post's width
local ARM_TOP = 2 -- studs: armrests stop here, under a seated guest's hands
local RAIL_HEIGHT = 3 -- studs: a stair's rail over the ramp's line
local GUARD_OVER = 8 -- studs: a stair's guards reach this far over its top (over a jump)
local NO_SEATS: { BuildCatalog.SeatPoint } = {}

local COLORS = {
	ticket = Color3.fromRGB(200, 60, 60),
	snack = Color3.fromRGB(240, 200, 60),
	frame = Color3.fromRGB(45, 45, 55),
	seat = Color3.fromRGB(150, 30, 40),
	wall = Color3.fromRGB(225, 220, 210),
	trim = Color3.fromRGB(170, 162, 150),
	glass = Color3.fromRGB(170, 210, 240),
	pot = Color3.fromRGB(120, 80, 50),
	leaves = Color3.fromRGB(70, 150, 70),
	bin = Color3.fromRGB(110, 115, 120),
	light = Color3.fromRGB(255, 230, 180),
	red = Color3.fromRGB(170, 30, 40),
	velvet = Color3.fromRGB(140, 18, 36),
	wine = Color3.fromRGB(105, 25, 45),
	brass = Color3.fromRGB(212, 170, 70),
	wood = Color3.fromRGB(160, 110, 70),
	tiles = Color3.fromRGB(225, 225, 220),
	sofa = Color3.fromRGB(70, 60, 110),
	leather = Color3.fromRGB(95, 55, 35),
	beanbag = Color3.fromRGB(235, 125, 40),
	popcorn = Color3.fromRGB(250, 236, 190),
	white = Color3.fromRGB(245, 245, 240),
	screen = Color3.fromRGB(15, 15, 20),
	projector = Color3.fromRGB(58, 60, 70),
	reel = Color3.fromRGB(176, 182, 194),
	-- The catalog's first wave (D-043).
	mint = Color3.fromRGB(120, 205, 185),
	cream = Color3.fromRGB(245, 232, 200),
	pink = Color3.fromRGB(235, 115, 165),
	chrome = Color3.fromRGB(205, 210, 220),
	marble = Color3.fromRGB(236, 233, 226),
	exit = Color3.fromRGB(40, 200, 90),
	pod = Color3.fromRGB(190, 55, 110),
	terracotta = Color3.fromRGB(190, 95, 60),
	trunk = Color3.fromRGB(120, 85, 55),
	yellow = Color3.fromRGB(250, 205, 40),
	panel = Color3.fromRGB(120, 72, 42),
	cone = Color3.fromRGB(32, 32, 38),
	sky = Color3.fromRGB(110, 175, 235),
	stadium = Color3.fromRGB(45, 75, 150),
}

-- Items whose whole model carries a tag a client controller looks for.
local MODEL_TAGS: { [string]: string } = {
	projector = "CinemaProjector", -- its light during a film (ProjectorController, D-033)
}

local function part(model: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local newPart = Instance.new("Part")
	newPart.Name = name
	newPart.Size = size
	newPart.CFrame = CFrame.new(position)
	newPart.Color = color
	newPart.Material = Enum.Material.SmoothPlastic
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	newPart.Parent = model
	return newPart
end

-- Marks a part as one the player's paint goes on (D-030).
local function paintable<T>(target: T & BasePart): T
	target:SetAttribute(PaintLook.ATTRIBUTE, true)
	return target
end

-- A soft part: fabric, and it takes paint (cushions, backs, arms, a rope).
local function soft(model: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local cloth = paintable(part(model, name, size, position, color))
	cloth.Material = Enum.Material.Fabric
	return cloth
end

-- A cylinder standing up (Roblox cylinders lie along X).
local function upright(
	model: Model,
	name: string,
	height: number,
	across: number,
	at: Vector3,
	color: Color3
): Part
	local tube = part(model, name, Vector3.new(height, across, across), at, color)
	tube.Shape = Enum.PartType.Cylinder
	tube.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	return tube
end

-- A cylinder lying along X (as Roblox makes them): a rail, a roll.
local function rod(
	model: Model,
	name: string,
	length: number,
	across: number,
	at: Vector3,
	color: Color3
): Part
	local tube = part(model, name, Vector3.new(length, across, across), at, color)
	tube.Shape = Enum.PartType.Cylinder
	return tube
end

-- A disk facing the front (-Z): its round faces look forward and back.
local function facing(
	model: Model,
	name: string,
	thick: number,
	across: number,
	at: Vector3,
	color: Color3
): Part
	local disk = part(model, name, Vector3.new(thick, across, across), at, color)
	disk.Shape = Enum.PartType.Cylinder
	disk.CFrame = CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0)
	return disk
end

local function glow<T>(target: T & BasePart, color: Color3): T
	target.Color = color
	target.Material = Enum.Material.Neon
	target.CastShadow = false
	return target
end

-- The one light an item may have (the phone budget, docs/21 section 2).
local function bulb(target: BasePart, range: number, brightness: number, color: Color3)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color
	light.Parent = target
end

local function text(target: BasePart, face: Enum.NormalId, value: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = value
	label.Parent = gui
	gui.Parent = target
end

-- Counter: the "Counter" part is where the sale prompt goes (BoxOffice).
-- The counter and its roof take paint; the sign stays readable.
local function counter(model: Model, color: Color3, sign: string)
	paintable(part(model, "Counter", Vector3.new(8, 3.5, 4), Vector3.new(0, 1.75, 0), color))
	for _, x in { -3.75, 3.75 } do
		part(model, "Post", Vector3.new(0.5, 3.3, 0.5), Vector3.new(x, 5.15, 1.75), COLORS.frame)
	end
	paintable(part(model, "Roof", Vector3.new(8.4, 0.4, 4.4), Vector3.new(0, 7, 0), color))
	local board = part(model, "SignBoard", Vector3.new(6, 1.2, 0.3), Vector3.new(0, 6.1, -1.9), COLORS.frame)
	text(board, Enum.NormalId.Front, sign, Color3.new(1, 1, 1))
end

-- The popcorn machine every snack bar comes with, in the slot SnackBar
-- leaves for it (its other machines stand beside it on the counter).
local function popcornMachine(model: Model)
	local machine =
		part(model, "PopcornMachine", Vector3.new(1.6, 1.8, 1.6), Vector3.new(2.6, 4.4, 0.9), COLORS.glass)
	machine.Transparency = 0.4
	machine.Material = Enum.Material.Glass
end

-- A counter style's "Counter" (D-043): the same part as the plain counter,
-- so the sale prompt, the staff and the snack machines all find their place.
local function counterBody(model: Model, color: Color3): Part
	return paintable(part(model, "Counter", Vector3.new(8, 3.5, 4), Vector3.new(0, 1.75, 0), color))
end

local function metal<T>(target: T & BasePart): T
	target.Material = Enum.Material.Metal
	return target
end

-- Armrests between and beside the seats of a row: each arm and where it
-- stands across the row (x, studs from the middle).
local function rowArms(
	model: Model,
	def: ItemDef,
	size: Vector3,
	y: number,
	color: Color3
): { [Part]: number }
	local made: { [Part]: number } = {}
	local half = def.width * CELL / 2
	for index = 0, def.width // 2 do
		local x = math.clamp(-half + index * 2 * CELL, -half + size.X / 2, half - size.X / 2)
		made[part(model, "Arm", size, Vector3.new(x, y, 0.2), color)] = x
	end
	return made
end

-- A row of cinema seats (1, 2, 4 or 6): one dark base, and a cushion and a
-- back for each seat the catalog lists. The cushion's top is SEAT_TOP, where
-- a seated guest's hips go.
local function seatRow(model: Model, def: ItemDef)
	local width = def.width * CELL
	part(model, "Base", Vector3.new(width - 0.6, 0.9, 2.2), Vector3.new(0, 0.45, 0.2), COLORS.frame)
	for _, seat in def.seats or NO_SEATS do
		soft(
			model,
			"Cushion",
			Vector3.new(2.6, 0.6, 2.4),
			Vector3.new(seat.x, SEAT_TOP - 0.3, seat.z),
			COLORS.seat
		)
		soft(model, "Back", Vector3.new(2.6, 2.2, 0.5), Vector3.new(seat.x, 1.9, seat.z + 1.45), COLORS.seat)
	end
end

-- A row of old movie palace seats (D-043): velvet with a rounded top, wood
-- arms between and beside them, on an iron foot.
local function classicRow(model: Model, def: ItemDef)
	local width = def.width * CELL
	part(model, "Base", Vector3.new(width - 0.6, 0.8, 2.0), Vector3.new(0, 0.4, 0.3), COLORS.frame)
	for _, seat in def.seats or NO_SEATS do
		soft(
			model,
			"Cushion",
			Vector3.new(2.6, 0.6, 2.3),
			Vector3.new(seat.x, SEAT_TOP - 0.3, seat.z - 0.05),
			COLORS.velvet
		)
		soft(
			model,
			"Back",
			Vector3.new(2.6, 1.8, 0.5),
			Vector3.new(seat.x, 1.8, seat.z + 1.45),
			COLORS.velvet
		)
		-- Thinner than the back, so its faces never share the back's.
		local crest = paintable(
			facing(model, "Crest", 0.4, 2.5, Vector3.new(seat.x, 2.7, seat.z + 1.45), COLORS.velvet)
		)
		crest.Material = Enum.Material.Fabric
	end
	for arm in rowArms(model, def, Vector3.new(0.35, 1.2, 2.2), 1.4, COLORS.wood) do
		arm.Material = Enum.Material.Wood
	end
end

-- A row of modern stadium seats (D-043): a tall back with a headrest, and
-- a cup holder on each arm.
local function stadiumRow(model: Model, def: ItemDef)
	for _, seat in def.seats or NO_SEATS do
		soft(
			model,
			"Cushion",
			Vector3.new(2.6, 0.7, 2.4),
			Vector3.new(seat.x, SEAT_TOP - 0.35, seat.z - 0.1),
			COLORS.stadium
		)
		soft(
			model,
			"Back",
			Vector3.new(2.6, 2.9, 0.6),
			Vector3.new(seat.x, 2.35, seat.z + 1.45),
			COLORS.stadium
		)
		soft(
			model,
			"Headrest",
			Vector3.new(1.7, 0.8, 0.6),
			Vector3.new(seat.x, 4.1, seat.z + 1.35),
			COLORS.stadium
		)
	end
	for _, x in rowArms(model, def, Vector3.new(0.5, 2.0, 2.4), 1.0, COLORS.frame) do
		upright(model, "CupHolder", 0.3, 0.6, Vector3.new(x, 2.1, -0.6), COLORS.cone)
	end
end

-- A low arm at each end of a couch, under a seated guest's hands.
local function arms(model: Model, halfWidth: number, depth: number, z: number, color: Color3)
	for _, side in { -1, 1 } do
		soft(
			model,
			"Arm",
			Vector3.new(0.4, ARM_TOP - 0.8, depth),
			Vector3.new(side * (halfWidth - 0.2), 0.8 + (ARM_TOP - 0.8) / 2, z),
			color
		)
	end
end

local function floorTile(model: Model, def: ItemDef, color: Color3, material: Enum.Material)
	local tile = paintable(
		part(
			model,
			"Floor",
			Vector3.new(def.width * CELL, 0.1, def.depth * CELL),
			Vector3.new(0, 0.05, 0),
			color
		)
	)
	tile.Material = material
	tile.CanCollide = false
end

local function wallPiece(model: Model, def: ItemDef, height: number)
	paintable(
		part(
			model,
			"Wall",
			Vector3.new(def.width * CELL, height, 1),
			Vector3.new(0, height / 2, 0),
			COLORS.wall
		)
	)
end

-- Thin posts at the ends and a beam on top leave the middle open: guests
-- walk its middle (GuestPath) and are up to 4.7 studs across with their arms.
-- Drawn taller (`height`, up to a ceiling), the opening stays as high and
-- the wall over it grows.
local function doorFrame(model: Model, def: ItemDef, height: number)
	local width = def.width * CELL
	local opening = def.height - 2 -- under the beam
	for _, x in { -width / 2 + DOOR_POST / 2, width / 2 - DOOR_POST / 2 } do
		paintable(
			part(model, "Side", Vector3.new(DOOR_POST, height, 1), Vector3.new(x, height / 2, 0), COLORS.wall)
		)
	end
	paintable(
		part(
			model,
			"Top",
			Vector3.new(width - 2 * DOOR_POST, height - opening, 1),
			Vector3.new(0, (opening + height) / 2, 0),
			COLORS.wall
		)
	)
end

-- Each builder draws an item at rotation 0, `height` studs tall: its own
-- height, or up to a ceiling for a wall that reaches it (`toCeiling`).
local BUILDERS: { [string]: (Model, ItemDef, number) -> () } = {
	ticket_booth = function(model)
		counter(model, COLORS.ticket, "TICKETS")
	end,
	snack_bar = function(model)
		counter(model, COLORS.snack, "SNACKS")
		local machine = part(
			model,
			"PopcornMachine",
			Vector3.new(1.6, 1.8, 1.6),
			Vector3.new(2.6, 4.4, 0.9),
			COLORS.glass
		)
		machine.Transparency = 0.4
		machine.Material = Enum.Material.Glass
	end,
	seat = seatRow,
	seat_pair = seatRow,
	seat_row = seatRow,
	seat_row_6 = seatRow,
	loveseat = function(model, def)
		local width = def.width * CELL
		part(model, "Base", Vector3.new(width - 0.6, 0.9, 3.2), Vector3.new(0, 0.45, 0.2), COLORS.frame)
		soft(
			model,
			"Cushion",
			Vector3.new(width - 1.2, 0.6, 2.6),
			Vector3.new(0, SEAT_TOP - 0.3, 0),
			COLORS.velvet
		)
		soft(model, "Back", Vector3.new(width - 0.4, 2.4, 0.6), Vector3.new(0, 2, 1.5), COLORS.velvet)
		arms(model, width / 2, 3.2, 0.2, COLORS.velvet)
	end,
	sofa = function(model, def)
		local width = def.width * CELL
		part(model, "Base", Vector3.new(width - 0.6, 0.8, 3.4), Vector3.new(0, 0.4, 0.2), COLORS.frame)
		for _, seat in def.seats or NO_SEATS do
			soft(
				model,
				"Cushion",
				Vector3.new(3.6, 0.7, 2.8),
				Vector3.new(seat.x, SEAT_TOP - 0.35, seat.z - 0.1),
				COLORS.sofa
			)
		end
		soft(model, "Back", Vector3.new(width - 0.4, 2.6, 0.8), Vector3.new(0, 2.1, 1.5), COLORS.sofa)
		arms(model, width / 2, 3.4, 0.1, COLORS.sofa)
	end,
	recliner = function(model, def)
		local seats = def.seats
		local z: number = if seats and seats[1] then seats[1].z else 1
		part(model, "Base", Vector3.new(3.4, 0.9, 4.6), Vector3.new(0, 0.45, 0.4), COLORS.frame)
		local leather = Enum.Material.Leather
		local footrest = paintable(
			part(model, "Footrest", Vector3.new(2.8, 0.5, 1.8), Vector3.new(0, 0.9, -1.9), COLORS.leather)
		)
		footrest.Material = leather
		local cushion = paintable(
			part(
				model,
				"Cushion",
				Vector3.new(2.8, 0.6, 2.6),
				Vector3.new(0, SEAT_TOP - 0.3, z - 0.1),
				COLORS.leather
			)
		)
		cushion.Material = leather
		-- The back leans 15 degrees, its top toward the back of the footprint.
		local back = paintable(
			part(model, "Back", Vector3.new(2.8, 2.8, 0.6), Vector3.new(0, 2.6, 2.3), COLORS.leather)
		)
		back.CFrame = CFrame.new(0, 2.6, 2.3) * CFrame.Angles(math.rad(15), 0, 0)
		back.Material = leather
		for _, side in { -1, 1 } do
			local arm = paintable(
				part(
					model,
					"Arm",
					Vector3.new(0.4, ARM_TOP - 1.2, 3),
					Vector3.new(side * 1.7, 1.2 + (ARM_TOP - 1.2) / 2, z - 0.1),
					COLORS.leather
				)
			)
			arm.Material = leather
		end
	end,
	beanbag = function(model)
		local body =
			paintable(upright(model, "Bag", SEAT_TOP, 3.6, Vector3.new(0, SEAT_TOP / 2, 0), COLORS.beanbag))
		body.Material = Enum.Material.Fabric
		local lump = soft(model, "Back", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 1.6, 0.9), COLORS.beanbag)
		lump.Shape = Enum.PartType.Ball
	end,
	screen = function(model, def)
		local width = def.width * CELL
		-- The picture: each client draws the show on its front (ShowController, D-028).
		part(model, "Screen", Vector3.new(width, 12, 0.6), Vector3.new(0, 8, 0), COLORS.screen)
		for _, x in { -width / 2 + 1, width / 2 - 1 } do
			part(model, "Leg", Vector3.new(0.6, 2, 0.6), Vector3.new(x, 1, 0), COLORS.frame)
		end
	end,
	-- The projector (D-033): a stand, a housing with the lens at its front
	-- (-Z) and two reels on top. Each client lights the lens, turns the
	-- reels' spokes and draws the beam during a film (ProjectorController:
	-- the parts named Lens, Reel1, Reel1Spoke, Reel2 and Reel2Spoke). The
	-- stand and the housing take paint.
	projector = function(model)
		paintable(part(model, "Foot", Vector3.new(3.2, 0.4, 3.2), Vector3.new(0, 0.2, 0), COLORS.projector))
		paintable(part(model, "Stand", Vector3.new(1.2, 5, 1.2), Vector3.new(0, 2.9, 0), COLORS.projector))
		paintable(
			part(model, "Housing", Vector3.new(2.4, 2.6, 2.8), Vector3.new(0, 6.7, 0), COLORS.projector)
		)
		local lens = part(model, "Lens", Vector3.new(0.6, 1.4, 1.4), Vector3.new(0, 6.7, -1.7), COLORS.glass)
		lens.Shape = Enum.PartType.Cylinder
		lens.CFrame = CFrame.new(0, 6.7, -1.7) * CFrame.Angles(0, math.pi / 2, 0) -- its round face forward
		lens.Material = Enum.Material.Glass
		lens.Transparency = 0.2
		for index, z in { -0.95, 0.95 } do
			local at = CFrame.new(0, 9.2, z)
			part(model, "ReelArm", Vector3.new(0.3, 1.2, 0.3), Vector3.new(0, 8.5, z), COLORS.frame)
			local reel = part(model, `Reel{index}`, Vector3.new(0.35, 2, 2), at.Position, COLORS.reel)
			reel.Shape = Enum.PartType.Cylinder -- lies along X: its round faces to the sides
			reel.Material = Enum.Material.Metal
			-- A bar across the reel, out of both faces: it shows the reel turning.
			part(model, `Reel{index}Spoke`, Vector3.new(0.45, 1.7, 0.24), at.Position, COLORS.frame)
		end
	end,
	wall = wallPiece,
	wall_short = wallPiece,
	wall_half = wallPiece,
	pillar = function(model, _def, height)
		paintable(
			part(
				model,
				"Shaft",
				Vector3.new(1.6, height - 0.6, 1.6),
				Vector3.new(0, height / 2, 0),
				COLORS.wall
			)
		)
		part(model, "Foot", Vector3.new(2, 0.3, 2), Vector3.new(0, 0.15, 0), COLORS.trim)
		part(model, "Cap", Vector3.new(2, 0.3, 2), Vector3.new(0, height - 0.15, 0), COLORS.trim)
	end,
	doorway = doorFrame,
	doorway_wide = doorFrame,
	curtain_doorway = function(model, def, height)
		doorFrame(model, def, height)
		-- Velvet curtains tied back against the posts, and a valance under
		-- the beam: the opening between them stays more than 6 studs wide.
		-- They stay velvet red; paint goes on the frame, to match the walls.
		local width = def.width * CELL
		local hang = def.height - 2 -- under the beam
		part(
			model,
			"Valance",
			Vector3.new(width - 2 * DOOR_POST, 1.2, 0.4),
			Vector3.new(0, hang - 0.6, -0.4),
			COLORS.velvet
		).Material =
			Enum.Material.Fabric
		for _, side in { -1, 1 } do
			local x = side * (width / 2 - DOOR_POST - 0.7)
			part(model, "Curtain", Vector3.new(1.4, hang, 0.4), Vector3.new(x, hang / 2, -0.4), COLORS.velvet).Material =
				Enum.Material.Fabric
			part(model, "TieBack", Vector3.new(1.5, 0.3, 0.5), Vector3.new(x, 3, -0.4), COLORS.brass).Material =
				Enum.Material.Metal
		end
	end,
	window_wall = function(model, def, height)
		-- The window stays where it is on a taller wall; the wall over it grows.
		local width = def.width * CELL
		local over = def.height - 2 -- the window's top
		paintable(part(model, "Bottom", Vector3.new(width, 3, 1), Vector3.new(0, 1.5, 0), COLORS.wall))
		paintable(
			part(
				model,
				"Top",
				Vector3.new(width, height - over, 1),
				Vector3.new(0, (over + height) / 2, 0),
				COLORS.wall
			)
		)
		local glass = part(
			model,
			"Glass",
			Vector3.new(width, over - 3, 0.3),
			Vector3.new(0, (3 + over) / 2, 0),
			COLORS.glass
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.6
	end,
	glass_wall = function(model, def, height)
		local width = def.width * CELL
		paintable(part(model, "Bottom", Vector3.new(width, 0.6, 1), Vector3.new(0, 0.3, 0), COLORS.frame))
		paintable(
			part(model, "Top", Vector3.new(width, 0.6, 1), Vector3.new(0, height - 0.3, 0), COLORS.frame)
		)
		for _, x in { -width / 2 + 0.2, width / 2 - 0.2 } do
			paintable(
				part(
					model,
					"Side",
					Vector3.new(0.4, height - 1.2, 1),
					Vector3.new(x, height / 2, 0),
					COLORS.frame
				)
			)
		end
		local glass = part(
			model,
			"Glass",
			Vector3.new(width - 0.8, height - 1.2, 0.2),
			Vector3.new(0, height / 2, 0),
			COLORS.glass
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.55
	end,
	stairs = function(model, def)
		-- One smooth ramp is what everyone walks on, so no Humanoid catches a
		-- step (docs/16-FLOORS.md): it climbs from the back (+Z) to the front
		-- (-Z), where the stair arrives on the floor above. A plank with its
		-- top face on that line; under the floor and the slab at its ends.
		local width, length, rise = def.width * CELL, def.depth * CELL, def.height
		local slope = math.atan2(rise, length)
		local along = math.sqrt(rise * rise + length * length)
		local tilt = CFrame.new(0, rise / 2, 0) * CFrame.Angles(slope, 0, 0)
		local ramp = part(model, "Ramp", Vector3.new(width, 1, along), Vector3.zero, COLORS.wood)
		ramp.CFrame = tilt * CFrame.new(0, -0.5, 0)
		ramp.Transparency = 1
		ramp:SetAttribute(BuildItems.WALKABLE, true)
		-- The steps you see sit on the ramp's line, half above it and half
		-- under, and nothing bumps into them.
		local count = def.depth
		local riser = rise / count
		for index = 1, count do
			local top = (index - 0.5) * riser
			local z = length / 2 - (index - 0.5) * CELL
			local step = part(
				model,
				"Step",
				Vector3.new(width - 0.8, top, CELL),
				Vector3.new(0, top / 2, z),
				COLORS.wood
			)
			step.CanCollide = false
		end
		-- A board up each side, a little above the ramp, and a brass rail
		-- over it on three posts (docs/16-FLOORS.md, slice F3); the posts
		-- bump no one. An unseen guard in the rail's line keeps players on
		-- the stairs (BuildItems.GUARD).
		for _, side in { -1, 1 } do
			local x = side * (width / 2 - 0.2)
			local board = part(model, "Side", Vector3.new(0.4, 1.6, along), Vector3.zero, COLORS.frame)
			board.CFrame = tilt * CFrame.new(x, 0, 0)
			local rail = part(model, "Rail", Vector3.new(0.3, 0.3, along), Vector3.zero, COLORS.brass)
			rail.CFrame = CFrame.new(x, rise / 2 + RAIL_HEIGHT, 0) * CFrame.Angles(slope, 0, 0)
			rail.Material = Enum.Material.Metal
			for _, z in { length / 2 - 1, 0, 1 - length / 2 } do
				local foot = rise / 2 - z * rise / length -- the ramp's line under the post
				local post = part(
					model,
					"Post",
					Vector3.new(0.3, RAIL_HEIGHT, 0.3),
					Vector3.new(x, foot + RAIL_HEIGHT / 2, z),
					COLORS.brass
				)
				post.Material = Enum.Material.Metal
				post.CanCollide = false
			end
			local guardHeight = rise + GUARD_OVER
			local guard = part(
				model,
				"Guard",
				Vector3.new(0.2, guardHeight, length),
				Vector3.new(x, guardHeight / 2, 0),
				COLORS.frame
			)
			guard.Transparency = 1
			guard.CastShadow = false
			guard:SetAttribute(BuildItems.GUARD, true)
		end
	end,
	rope_barrier = function(model, def)
		local width = def.width * CELL
		local postX = width / 2 - 0.5
		for _, side in { -1, 1 } do
			local x = side * postX
			upright(model, "Post", 2.8, 0.4, Vector3.new(x, 1.5, 0), COLORS.brass).Material =
				Enum.Material.Metal
			upright(model, "Foot", 0.2, 1, Vector3.new(x, 0.1, 0), COLORS.brass).Material =
				Enum.Material.Metal
			local knob =
				part(model, "Knob", Vector3.new(0.6, 0.6, 0.6), Vector3.new(x, 2.95, 0), COLORS.brass)
			knob.Shape = Enum.PartType.Ball
			knob.Material = Enum.Material.Metal
		end
		-- The rope sags a little to the middle: two straight halves.
		local high, low = 2.6, 2.2
		local length = math.sqrt(postX * postX + (high - low) ^ 2)
		local tilt = math.atan2(high - low, postX)
		for _, side in { -1, 1 } do
			local rope = soft(
				model,
				"Rope",
				Vector3.new(length, 0.3, 0.3),
				Vector3.new(side * postX / 2, (high + low) / 2, 0),
				COLORS.velvet
			)
			rope.Shape = Enum.PartType.Cylinder
			rope.CFrame = CFrame.new(side * postX / 2, (high + low) / 2, 0) * CFrame.Angles(0, 0, side * tilt)
		end
	end,
	carpet = function(model, def)
		floorTile(model, def, COLORS.red, Enum.Material.Fabric)
	end,
	carpet_big = function(model, def)
		floorTile(model, def, COLORS.red, Enum.Material.Fabric)
	end,
	floor_wood = function(model, def)
		floorTile(model, def, COLORS.wood, Enum.Material.WoodPlanks)
	end,
	floor_wood_big = function(model, def)
		floorTile(model, def, COLORS.wood, Enum.Material.WoodPlanks)
	end,
	floor_tiles = function(model, def)
		floorTile(model, def, COLORS.tiles, Enum.Material.CeramicTiles)
	end,
	floor_tiles_big = function(model, def)
		floorTile(model, def, COLORS.tiles, Enum.Material.CeramicTiles)
	end,
	plant = function(model)
		paintable(part(model, "Pot", Vector3.new(1.4, 1.2, 1.4), Vector3.new(0, 0.6, 0), COLORS.pot))
		local leaves =
			part(model, "Leaves", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 2.4, 0), COLORS.leaves)
		leaves.Shape = Enum.PartType.Ball
		leaves.Material = Enum.Material.Grass
	end,
	poster = function(model)
		part(model, "Post", Vector3.new(0.3, 4.5, 0.3), Vector3.new(0, 2.25, 0.3), COLORS.frame)
		local board =
			paintable(part(model, "Board", Vector3.new(1.8, 2.6, 0.2), Vector3.new(0, 3.4, 0), COLORS.frame))
		text(board, Enum.NormalId.Front, "COMING SOON", Color3.fromRGB(255, 200, 40))
	end,
	bin = function(model)
		paintable(upright(model, "Bin", 1.8, 1.4, Vector3.new(0, 0.9, 0), COLORS.bin))
	end,
	lamp = function(model, def)
		paintable(
			part(
				model,
				"Pole",
				Vector3.new(0.4, def.height - 1, 0.4),
				Vector3.new(0, (def.height - 1) / 2, 0),
				COLORS.frame
			)
		)
		local head =
			part(model, "Head", Vector3.new(1.2, 0.6, 1.2), Vector3.new(0, def.height - 0.7, 0), COLORS.light)
		head.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.2
		light.Color = COLORS.light
		light.Parent = head
	end,
	now_showing = function(model, def)
		local width = def.width * CELL
		for _, x in { -width / 2 + 0.6, width / 2 - 0.6 } do
			part(model, "Leg", Vector3.new(0.3, 3.2, 0.3), Vector3.new(x, 1.6, 0), COLORS.frame)
		end
		local board = paintable(
			part(model, "Board", Vector3.new(width - 0.2, 2.6, 0.4), Vector3.new(0, 4.3, 0), COLORS.wine)
		)
		text(board, Enum.NormalId.Front, "NOW SHOWING", COLORS.light)
		-- Marquee lights along its top and bottom edges.
		for _, y in { 5.7, 2.9 } do
			part(model, "Lights", Vector3.new(width - 0.2, 0.2, 0.5), Vector3.new(0, y, 0), COLORS.light).Material =
				Enum.Material.Neon
		end
	end,
	giant_popcorn = function(model)
		paintable(upright(model, "Bucket", 4, 3.2, Vector3.new(0, 2, 0), COLORS.red))
		upright(model, "Rim", 0.4, 3.4, Vector3.new(0, 4.1, 0), COLORS.white)
		-- A heap of popped corn on top.
		for _, spot in
			{
				Vector3.new(0, 4.9, 0),
				Vector3.new(0.8, 4.6, 0.5),
				Vector3.new(-0.8, 4.6, 0.4),
				Vector3.new(0.3, 4.6, -0.9),
				Vector3.new(-0.5, 4.5, -0.6),
				Vector3.new(0.2, 5.4, 0.2),
			}
		do
			local kernel = part(model, "Kernel", Vector3.new(1.2, 1.2, 1.2), spot, COLORS.popcorn)
			kernel.Shape = Enum.PartType.Ball
		end
	end,
	-- WAVE 1 (D-043, docs/21-CATALOG-EXPANSION.md). Original shapes; colour
	-- and material come from paint.
	--
	-- Counter styles keep the plain counter's "Counter" part (counterBody).
	-- A 1950s kiosk: mint, a chrome trim, a rounded roof over a deep fascia.
	ticket_retro = function(model)
		counterBody(model, COLORS.mint)
		metal(part(model, "Trim", Vector3.new(8.1, 0.3, 0.2), Vector3.new(0, 0.3, -2.05), COLORS.chrome))
		metal(part(model, "Rim", Vector3.new(8.1, 0.3, 0.25), Vector3.new(0, 3.35, -2.05), COLORS.chrome))
		for _, x in { -3.85, 3.85 } do
			for _, z in { -1.85, 1.85 } do
				metal(
					part(model, "Post", Vector3.new(0.35, 2.1, 0.35), Vector3.new(x, 4.55, z), COLORS.chrome)
				)
			end
		end
		local glass =
			part(model, "Glass", Vector3.new(7.3, 2.1, 0.12), Vector3.new(0, 4.55, -1.85), COLORS.glass)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.6
		metal(facing(model, "Porthole", 0.14, 1.3, Vector3.new(0, 4.3, -1.95), COLORS.chrome))
		local fascia =
			part(model, "Fascia", Vector3.new(8.4, 1.5, 4.4), Vector3.new(0, 6.35, 0), COLORS.cream)
		text(fascia, Enum.NormalId.Front, "TICKETS", COLORS.red)
		paintable(rod(model, "Dome", 8.6, 3, Vector3.new(0, 7.1, 0), COLORS.mint)) -- its ends clear the fascia's
	end,
	-- A box office of glass in a brass frame, its sign on the roof.
	ticket_glass = function(model)
		counterBody(model, COLORS.wine)
		metal(part(model, "Kick", Vector3.new(8.1, 0.4, 0.2), Vector3.new(0, 0.2, -2.05), COLORS.brass))
		for _, x in { -3.85, 3.85 } do
			for _, z in { -1.85, 1.85 } do
				metal(
					part(model, "Post", Vector3.new(0.35, 3.5, 0.35), Vector3.new(x, 5.25, z), COLORS.brass)
				)
			end
		end
		local front =
			part(model, "Glass", Vector3.new(7.4, 3.3, 0.15), Vector3.new(0, 5.25, -1.85), COLORS.glass)
		front.Material = Enum.Material.Glass
		front.Transparency = 0.55
		for _, x in { -3.85, 3.85 } do
			local side =
				part(model, "SideGlass", Vector3.new(0.15, 3.3, 3.4), Vector3.new(x, 5.25, 0), COLORS.glass)
			side.Material = Enum.Material.Glass
			side.Transparency = 0.55
		end
		metal(facing(model, "Grille", 0.2, 0.9, Vector3.new(0, 4.3, -1.95), COLORS.brass))
		metal(part(model, "Rail", Vector3.new(8.2, 0.3, 4.2), Vector3.new(0, 7.15, 0), COLORS.brass))
		paintable(part(model, "Roof", Vector3.new(8.4, 0.5, 4.4), Vector3.new(0, 7.55, 0), COLORS.wine))
		local sign =
			part(model, "SignBoard", Vector3.new(6.2, 0.8, 0.3), Vector3.new(0, 8.2, -1.9), COLORS.screen)
		text(sign, Enum.NormalId.Front, "BOX OFFICE", COLORS.brass)
	end,
	-- A candy stand: pink, a striped awning, jars of sweets at the front.
	snack_candy = function(model)
		counterBody(model, COLORS.pink)
		for _, y in { 1.2, 2.6 } do
			part(model, "Stripe", Vector3.new(8.1, 0.45, 0.12), Vector3.new(0, y, -2.04), COLORS.white)
		end
		for _, x in { -3.75, 3.75 } do
			part(model, "Post", Vector3.new(0.4, 3.9, 0.4), Vector3.new(x, 5.45, 1.75), COLORS.white)
		end
		-- Four boards, pink and white, sloping down to the front.
		for index, x in { -3.15, -1.05, 1.05, 3.15 } do
			local board = part(model, "Awning", Vector3.new(2.1, 0.2, 4.6), Vector3.zero, COLORS.white)
			board.CFrame = CFrame.new(x, 7.0, 0) * CFrame.Angles(math.rad(-12), 0, 0)
			if index % 2 == 1 then
				board.Color = COLORS.pink
				paintable(board)
			end
		end
		local sign =
			part(model, "SignBoard", Vector3.new(5, 0.9, 0.2), Vector3.new(0, 5.95, -1.95), COLORS.white)
		text(sign, Enum.NormalId.Front, "SNACKS", COLORS.pink)
		-- Jars of sweets along the front of the counter, clear of the machines.
		for index, x in { -2.8, -1.4, 0 } do
			local jar = upright(
				model,
				"Jar",
				1,
				0.8,
				Vector3.new(x, 4.0, -1.3),
				({ COLORS.red, COLORS.yellow, COLORS.mint })[index]
			)
			jar.Material = Enum.Material.Glass
			jar.Transparency = 0.15
		end
		popcornMachine(model)
	end,
	-- A 50s diner counter: red, chrome kick and edge, a cream sign.
	snack_diner = function(model)
		counterBody(model, COLORS.red)
		metal(part(model, "Kick", Vector3.new(8.1, 0.6, 0.2), Vector3.new(0, 0.3, -2.05), COLORS.chrome))
		metal(part(model, "Edge", Vector3.new(8.2, 0.25, 0.25), Vector3.new(0, 3.45, -2.05), COLORS.chrome))
		part(model, "Stripe", Vector3.new(8.1, 0.35, 0.12), Vector3.new(0, 2.2, -2.04), COLORS.white)
		for _, x in { -3.75, 3.75 } do
			metal(part(model, "Post", Vector3.new(0.4, 3.3, 0.4), Vector3.new(x, 5.15, 1.75), COLORS.chrome))
		end
		metal(part(model, "RoofEdge", Vector3.new(8.5, 0.3, 4.5), Vector3.new(0, 6.95, 0), COLORS.chrome))
		paintable(part(model, "Roof", Vector3.new(8.4, 0.45, 4.4), Vector3.new(0, 7.3, 0), COLORS.red))
		local sign =
			part(model, "SignBoard", Vector3.new(6, 1.1, 0.3), Vector3.new(0, 6.15, -1.9), COLORS.cream)
		text(sign, Enum.NormalId.Front, "SNACKS", COLORS.red)
		popcornMachine(model)
	end,
	seat_row_8 = seatRow,
	-- An old movie palace's seats: velvet with a rounded top, wood arms.
	seat_classic = function(model, def)
		classicRow(model, def)
	end,
	seat_classic_row = function(model, def)
		classicRow(model, def)
	end,
	-- Modern stadium seats: a tall back with a headrest, a cup holder in each arm.
	seat_stadium = function(model, def)
		stadiumRow(model, def)
	end,
	seat_stadium_row = function(model, def)
		stadiumRow(model, def)
	end,
	-- A curved shell with a hood for two; they sit back in it.
	love_pod = function(model, def)
		local width = def.width * CELL
		local depth = def.depth * CELL
		part(
			model,
			"Base",
			Vector3.new(width - 0.4, 0.9, depth - 0.6),
			Vector3.new(0, 0.45, 0.1),
			COLORS.frame
		)
		soft(
			model,
			"Cushion",
			Vector3.new(width - 1.2, 0.6, 3.4),
			Vector3.new(0, SEAT_TOP - 0.3, 0.6),
			COLORS.pod
		)
		soft(
			model,
			"Back",
			Vector3.new(width - 0.4, 4.5, 0.7),
			Vector3.new(0, 3.15, depth / 2 - 0.45),
			COLORS.pod
		)
		for _, side in { -1, 1 } do
			soft(
				model,
				"Side",
				Vector3.new(0.4, 4.4, depth - 2),
				Vector3.new(side * (width / 2 - 0.2), 3.1, 0.8),
				COLORS.pod
			)
		end
		local hood = soft(model, "Hood", Vector3.new(width, 0.5, 3.8), Vector3.zero, COLORS.pod)
		hood.CFrame = CFrame.new(0, 5.6, 1.1) * CFrame.Angles(math.rad(-10), 0, 0)
	end,
	-- A tall speaker cabinet: one big cone, a mid cone, a tweeter.
	speaker = function(model, def)
		local width = def.width * CELL
		-- The cabinet sits back a little, so the cones on its face stay inside the footprint.
		paintable(
			part(model, "Cabinet", Vector3.new(width - 0.4, 7.6, 1.8), Vector3.new(0, 3.8, 0.1), COLORS.frame)
		)
		for _, cone in { { 2.0, 2.6 }, { 4.6, 1.6 }, { 6.4, 0.8 } } do
			metal(facing(model, "Cone", 0.2, cone[2], Vector3.new(0, cone[1], -0.85), COLORS.cone))
		end
		metal(facing(model, "Dust", 0.2, 0.9, Vector3.new(0, 2.0, -0.88), COLORS.reel))
	end,
	-- Wood panels to waist height under a rail, plain wall over them. The
	-- wall over grows up to a ceiling; the panels stay as they are.
	wall_panel = function(model, def, height)
		local width = def.width * CELL
		local panels =
			part(model, "Panels", Vector3.new(width, 3.5, 1.1), Vector3.new(0, 1.75, 0), COLORS.panel)
		panels.Material = Enum.Material.WoodPlanks
		local rail = part(model, "Rail", Vector3.new(width, 0.3, 1.3), Vector3.new(0, 3.6, 0), COLORS.wood)
		rail.Material = Enum.Material.Wood
		paintable(
			part(
				model,
				"Wall",
				Vector3.new(width, height - 3.5, 1),
				Vector3.new(0, (3.5 + height) / 2, 0),
				COLORS.wall
			)
		)
	end,
	-- A doorway with a glowing green EXIT sign over it, on both faces.
	door_exit = function(model, def, height)
		doorFrame(model, def, height)
		local opening = def.height - 2
		local sign = glow(
			part(
				model,
				"ExitSign",
				Vector3.new(2.6, 0.9, 1.4),
				Vector3.new(0, opening + 0.75, 0),
				COLORS.exit
			),
			COLORS.exit
		)
		text(sign, Enum.NormalId.Front, "EXIT", Color3.new(1, 1, 1))
		text(sign, Enum.NormalId.Back, "EXIT", Color3.new(1, 1, 1))
	end,
	-- A lobby's glass doors, slid open to the sides on a steel track.
	door_sliding = function(model, def, height)
		doorFrame(model, def, height)
		local width = def.width * CELL
		local opening = def.height - 2
		metal(
			part(
				model,
				"Track",
				Vector3.new(width - 2 * DOOR_POST, 0.4, 1.2),
				Vector3.new(0, opening - 0.2, 0),
				COLORS.chrome
			)
		)
		-- Slid open in front of the posts: the opening stays clear (walkway).
		for _, side in { -1, 1 } do
			local x = side * (width / 2 - 1)
			local door = part(
				model,
				"Door",
				Vector3.new(2, opening - 0.5, 0.2),
				Vector3.new(x, (opening - 0.4) / 2, -0.65),
				COLORS.glass
			)
			door.Material = Enum.Material.Glass
			door.Transparency = 0.5
			metal(
				part(
					model,
					"Handle",
					Vector3.new(0.15, 2.2, 0.15),
					Vector3.new(x - side * 0.8, 3.6, -0.85),
					COLORS.chrome
				)
			)
		end
	end,
	-- Waist-high glass in a brass shoe, under a brass handrail.
	railing_glass = function(model, def)
		local width = def.width * CELL
		metal(
			paintable(
				part(model, "Shoe", Vector3.new(width, 0.3, 0.5), Vector3.new(0, 0.15, 0), COLORS.brass)
			)
		)
		local glass =
			part(model, "Glass", Vector3.new(width - 0.6, 3, 0.2), Vector3.new(0, 1.8, 0), COLORS.glass)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.5
		for _, x in { -width / 2 + 0.15, width / 2 - 0.15 } do
			metal(
				paintable(
					part(model, "Post", Vector3.new(0.3, 3.3, 0.3), Vector3.new(x, 1.8, 0), COLORS.brass)
				)
			)
		end
		metal(paintable(rod(model, "Rail", width, 0.35, Vector3.new(0, 3.45, 0), COLORS.brass)))
	end,
	-- Brass posts with a handrail and a lower rail.
	railing_brass = function(model, def)
		local width = def.width * CELL
		-- The end feet stop at the footprint's edge, so railings in a line never overlap.
		for _, x in { -width / 2 + 0.4, 0, width / 2 - 0.4 } do
			metal(paintable(upright(model, "Post", 3.3, 0.3, Vector3.new(x, 1.75, 0), COLORS.brass)))
			metal(paintable(upright(model, "Foot", 0.2, 0.8, Vector3.new(x, 0.1, 0), COLORS.brass)))
		end
		metal(paintable(rod(model, "Rail", width - 0.4, 0.3, Vector3.new(0, 3.45, 0), COLORS.brass)))
		metal(paintable(rod(model, "LowRail", width - 0.4, 0.2, Vector3.new(0, 1.7, 0), COLORS.brass)))
	end,
	-- A round column with a gold foot and cap; it grows up to a ceiling.
	column_round = function(model, _def, height)
		paintable(upright(model, "Shaft", height - 1.2, 1.5, Vector3.new(0, height / 2, 0), COLORS.wall))
		metal(upright(model, "Foot", 0.6, 1.95, Vector3.new(0, 0.3, 0), COLORS.brass))
		metal(upright(model, "Cap", 0.6, 1.95, Vector3.new(0, height - 0.3, 0), COLORS.brass))
		metal(upright(model, "Ring", 0.2, 1.7, Vector3.new(0, height - 1.0, 0), COLORS.brass))
	end,
	-- A red carpet strip with gold edges; a line of them makes a runner.
	runner_red = function(model, def)
		floorTile(model, def, COLORS.red, Enum.Material.Fabric)
		local length = def.depth * CELL
		for _, side in { -1, 1 } do
			local edge = metal(
				part(
					model,
					"Edge",
					Vector3.new(0.3, 0.12, length),
					Vector3.new(side * (def.width * CELL / 2 - 0.15), 0.06, 0),
					COLORS.brass
				)
			)
			edge.CanCollide = false
		end
	end,
	floor_marble = function(model, def)
		floorTile(model, def, COLORS.marble, Enum.Material.Marble)
	end,
	floor_marble_big = function(model, def)
		floorTile(model, def, COLORS.marble, Enum.Material.Marble)
	end,
	-- A post with a column of marquee bulbs up its front.
	marquee_post = function(model, def)
		paintable(part(model, "Foot", Vector3.new(1.6, 0.3, 1.6), Vector3.new(0, 0.15, 0), COLORS.wine))
		paintable(
			part(
				model,
				"Pole",
				Vector3.new(0.8, def.height - 0.9, 0.8),
				Vector3.new(0, (def.height - 0.6) / 2, 0),
				COLORS.wine
			)
		)
		for index = 0, 5 do
			local light = part(
				model,
				"Bulb",
				Vector3.new(0.4, 0.4, 0.4),
				Vector3.new(0, 1.4 + index * 0.95, -0.45),
				COLORS.light
			)
			light.Shape = Enum.PartType.Ball
			glow(light, COLORS.light)
		end
		local cap = metal(
			part(model, "Cap", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, def.height - 0.4, 0), COLORS.brass)
		)
		cap.Shape = Enum.PartType.Ball
		bulb(cap, 12, 1, COLORS.light)
	end,
	-- A searchlight on a yoke, aimed up and forward at the sky.
	spotlight = function(model)
		paintable(part(model, "Base", Vector3.new(3.2, 0.6, 3.2), Vector3.new(0, 0.3, 0), COLORS.projector))
		for _, x in { -1.45, 1.45 } do
			paintable(
				part(model, "Yoke", Vector3.new(0.4, 2.6, 0.5), Vector3.new(x, 1.9, 0), COLORS.projector)
			)
		end
		local aim = CFrame.new(0, 3.1, 0) * CFrame.Angles(math.rad(60), 0, 0) -- its front tips up 60 degrees
		local drum =
			paintable(part(model, "Drum", Vector3.new(2.6, 2.3, 2.3), Vector3.zero, COLORS.projector))
		drum.Shape = Enum.PartType.Cylinder
		drum.CFrame = aim * CFrame.Angles(0, math.pi / 2, 0)
		local lens =
			glow(part(model, "Lens", Vector3.new(0.2, 2, 2), Vector3.zero, COLORS.light), COLORS.light)
		lens.Shape = Enum.PartType.Cylinder
		lens.CFrame = aim * CFrame.new(0, 0, -1.35) * CFrame.Angles(0, math.pi / 2, 0)
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Right -- the cylinder's round face, out of the drum
		beam.Range = 40
		beam.Angle = 30
		beam.Brightness = 2
		beam.Color = COLORS.light
		beam.Parent = lens
	end,
	-- Bulbs on a wire between two posts; a line of them strings a lobby.
	string_lights = function(model, def)
		local width = def.width * CELL
		local postX = width / 2 - 0.2
		for _, side in { -1, 1 } do
			paintable(
				part(
					model,
					"Post",
					Vector3.new(0.3, def.height, 0.3),
					Vector3.new(side * postX, def.height / 2, 0),
					COLORS.frame
				)
			)
		end
		-- The wire sags to the middle: two straight halves, a bulb every 1.3 studs.
		local high, low = def.height - 0.4, def.height - 1.2
		local length = math.sqrt(postX * postX + (high - low) ^ 2)
		local tilt = math.atan2(high - low, postX)
		for _, side in { -1, 1 } do
			local wire = rod(model, "Wire", length, 0.08, Vector3.zero, COLORS.cone)
			wire.CFrame = CFrame.new(side * postX / 2, (high + low) / 2, 0) * CFrame.Angles(0, 0, side * tilt)
		end
		local colors = { COLORS.red, COLORS.yellow, COLORS.light, COLORS.mint, COLORS.pink }
		for index, x in { -2.6, -1.3, 0, 1.3, 2.6 } do
			local y = low + (high - low) * math.abs(x) / postX - 0.35
			local light = part(model, "Bulb", Vector3.new(0.6, 0.6, 0.6), Vector3.new(x, y, 0), colors[index])
			light.Shape = Enum.PartType.Ball
			glow(light, colors[index])
			if x == 0 then
				bulb(light, 10, 0.8, COLORS.light)
			end
		end
	end,
	-- A lamp that hugs the wall behind it (its back, +Z), at eye height: a
	-- brass plate and arm holding a cup with a glowing candle bulb.
	wall_sconce = function(model)
		metal(
			paintable(
				part(model, "Plate", Vector3.new(0.9, 1.6, 0.2), Vector3.new(0, 5.5, 1.4), COLORS.brass)
			)
		)
		metal(
			paintable(
				part(model, "Arm", Vector3.new(0.25, 0.25, 1.0), Vector3.new(0, 5.2, 0.85), COLORS.brass)
			)
		)
		metal(paintable(upright(model, "Cup", 0.5, 0.9, Vector3.new(0, 5.4, 0.35), COLORS.brass)))
		local candle =
			glow(upright(model, "Bulb", 0.8, 0.4, Vector3.new(0, 6.05, 0.35), COLORS.light), COLORS.light)
		bulb(candle, 12, 1, COLORS.light)
	end,
	-- A potted palm: a trunk and five fronds that droop.
	palm = function(model)
		paintable(upright(model, "Pot", 1.3, 1.6, Vector3.new(0, 0.65, 0), COLORS.terracotta))
		upright(model, "Trunk", 4, 0.4, Vector3.new(0, 3.3, 0), COLORS.trunk).Material = Enum.Material.Wood
		-- Fronds reach a little past the pot's cell, as leaves do, never into the next item's.
		for index = 0, 4 do
			local frond = part(model, "Frond", Vector3.new(0.6, 0.15, 1.5), Vector3.zero, COLORS.leaves)
			frond.CFrame = CFrame.new(0, 5.3, 0)
				* CFrame.Angles(0, math.rad(index * 72), 0)
				* CFrame.new(0, 0, -0.65)
				* CFrame.Angles(math.rad(-28), 0, 0)
			frond.Material = Enum.Material.Grass
		end
	end,
	-- A round cafe table with two chairs facing it (looks only).
	cafe_table = function(model)
		paintable(upright(model, "Top", 0.2, 2.2, Vector3.new(0, 3.0, 0), COLORS.marble))
		metal(upright(model, "Stem", 2.8, 0.25, Vector3.new(0, 1.5, 0), COLORS.frame))
		metal(upright(model, "Foot", 0.15, 1.1, Vector3.new(0, 0.08, 0), COLORS.frame))
		for _, side in { -1, 1 } do
			paintable(
				part(
					model,
					"Chair",
					Vector3.new(1.1, 0.2, 1.1),
					Vector3.new(side * 1.35, 1.8, 0),
					COLORS.wood
				)
			)
			paintable(
				part(
					model,
					"ChairBack",
					Vector3.new(0.15, 1.4, 1.1),
					Vector3.new(side * 1.85, 2.6, 0),
					COLORS.wood
				)
			)
			metal(upright(model, "ChairLeg", 1.7, 0.2, Vector3.new(side * 1.35, 0.85, 0), COLORS.frame))
		end
	end,
	-- A low lounge table with a shelf, a bowl of popcorn and a magazine.
	coffee_table = function(model, def)
		local width = def.width * CELL
		paintable(
			part(model, "Top", Vector3.new(width - 2.4, 0.3, 2.6), Vector3.new(0, 1.45, 0), COLORS.wood)
		)
		paintable(
			part(model, "Shelf", Vector3.new(width - 2.8, 0.15, 2.2), Vector3.new(0, 0.45, 0), COLORS.wood)
		)
		for _, x in { -(width / 2 - 1.4), width / 2 - 1.4 } do
			for _, z in { -1.1, 1.1 } do
				part(model, "Leg", Vector3.new(0.3, 1.3, 0.3), Vector3.new(x, 0.65, z), COLORS.frame)
			end
		end
		upright(model, "Bowl", 0.45, 1.1, Vector3.new(1.3, 1.82, 0), COLORS.red)
		local corn =
			part(model, "Popcorn", Vector3.new(0.9, 0.9, 0.9), Vector3.new(1.3, 2.05, 0), COLORS.popcorn)
		corn.Shape = Enum.PartType.Ball
		local magazine =
			part(model, "Magazine", Vector3.new(1.2, 0.06, 0.9), Vector3.new(-1.4, 1.63, 0.2), COLORS.sky)
		magazine.CFrame = CFrame.new(-1.4, 1.63, 0.2) * CFrame.Angles(0, math.rad(15), 0)
	end,
	-- A small round table for beside a recliner, a soda on it.
	side_table = function(model)
		paintable(upright(model, "Top", 0.2, 1.7, Vector3.new(0, 2.0, 0), COLORS.wood))
		upright(model, "Stem", 1.8, 0.3, Vector3.new(0, 1.0, 0), COLORS.frame)
		upright(model, "Foot", 0.15, 1.1, Vector3.new(0, 0.08, 0), COLORS.frame)
		upright(model, "Cup", 0.6, 0.45, Vector3.new(0.3, 2.4, 0), COLORS.red)
		upright(model, "Straw", 0.5, 0.08, Vector3.new(0.38, 2.9, 0), COLORS.white)
	end,
	-- A giant film reel standing on its edge, a strip of film run out.
	film_reel = function(model)
		part(model, "Base", Vector3.new(3.2, 0.4, 1.6), Vector3.new(0, 0.2, 0), COLORS.frame)
		metal(paintable(facing(model, "Reel", 0.5, 4, Vector3.new(0, 2.6, 0), COLORS.reel)))
		for index = 0, 2 do
			local angle = math.rad(90 + index * 120)
			local at = Vector3.new(math.cos(angle) * 1.1, 2.6 + math.sin(angle) * 1.1, 0)
			facing(model, "Hole", 0.55, 1, at, COLORS.cone)
		end
		facing(model, "Hub", 0.6, 0.6, Vector3.new(0, 2.6, 0), COLORS.cone)
		part(model, "Film", Vector3.new(0.9, 2.2, 0.08), Vector3.new(1.5, 1.4, -0.3), COLORS.screen)
	end,
	-- A yellow folding WET FLOOR sign.
	wet_floor = function(model)
		for _, side in { -1, 1 } do
			local panel =
				paintable(part(model, "Panel", Vector3.new(1.3, 2.3, 0.1), Vector3.zero, COLORS.yellow))
			panel.CFrame = CFrame.new(0, 1.12, side * 0.24) * CFrame.Angles(-side * math.rad(12), 0, 0)
			if side == -1 then
				text(panel, Enum.NormalId.Front, "WET FLOOR", COLORS.screen)
			end
		end
		part(model, "Handle", Vector3.new(0.6, 0.15, 0.2), Vector3.new(0, 2.38, 0), COLORS.yellow)
	end,
}

local function greybox(def: ItemDef, height: number): Model
	local model = Instance.new("Model")
	local build = BUILDERS[def.id]
	if build then
		build(model, def, height)
	else
		-- A new catalog item without a builder yet: a plain box.
		paintable(
			part(
				model,
				"Box",
				Vector3.new(def.width * CELL, height, def.depth * CELL),
				Vector3.new(0, height / 2, 0),
				COLORS.wall
			)
		)
	end
	model.WorldPivot = CFrame.new() -- the middle of the footprint, on the floor
	return model
end

local function artFor(def: ItemDef): Model?
	local folder = ReplicatedStorage:FindFirstChild(ART_FOLDER_NAME)
	local art = folder and folder:FindFirstChild(def.id)
	if art and art:IsA("Model") then
		local copy = art:Clone()
		if def.counterTag and copy:FindFirstChild("Counter", true) == nil then
			warn(`[BuildItems] art for {def.id} has no part named "Counter"; using the greybox`)
			copy:Destroy()
			return nil
		end
		return copy
	end
	return nil
end

-- What a ghost leaves out of the model: anything that lights, sounds, moves,
-- runs code or takes clicks (art may hold any of these). Looks stay.
local PREVIEW_DROPS = {
	"Light",
	"Sound",
	"LuaSourceContainer",
	"ParticleEmitter",
	"Fire",
	"Smoke",
	"Sparkles",
	"Beam",
	"Trail",
	"ProximityPrompt",
	"ClickDetector",
	"DragDetector",
}

local function dropsFromPreview(instance: Instance): boolean
	for _, className in PREVIEW_DROPS do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

-- Builds the model for `def`, pivot on the floor at the footprint's middle,
-- in the paint `color` and `finish` (ids; nil = its own look, D-030).
-- `preview`: a build-mode ghost on one player's screen. It is the same model,
-- but nothing touches, collides with or hits it, and it has no hitbox, no
-- tags and nothing from PREVIEW_DROPS.
-- `ceiling`: for a wall that reaches the ceiling (`toCeiling`) with a floor
-- over it, the room's height (BuildCatalog.roomHeight): it is drawn that
-- tall (docs/16-FLOORS.md, slice F3). Art keeps its own height.
function BuildItems.create(
	def: ItemDef,
	color: string?,
	finish: string?,
	preview: boolean?,
	ceiling: number?
): Model
	local art = artFor(def)
	local height = if art == nil and def.toCeiling and ceiling then ceiling else def.height
	local model = art or greybox(def, height)
	if def.toCeiling then
		model:SetAttribute(BuildItems.CEILING, ceiling)
	end
	local pivot = model:GetPivot()
	model.PrimaryPart = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanTouch = false
			local walkable = descendant:GetAttribute(BuildItems.WALKABLE) == true
			local unseen = walkable or descendant:GetAttribute(BuildItems.GUARD) == true
			if preview and unseen then
				descendant:Destroy() -- an unseen ramp or guard: a ghost's tint would show it
			elseif preview then
				descendant.CanCollide = false
				descendant.CanQuery = false
				descendant.CastShadow = false
			elseif not walkable then
				descendant.CollisionGroup = BuildItems.COLLISION_GROUP
			end
		elseif preview and dropsFromPreview(descendant) then
			descendant:Destroy()
		end
	end
	PaintLook.remember(model) -- before any paint: "Original" goes back to this
	if def.paintable then
		PaintLook.apply(model, color, finish)
	end
	if preview then
		-- No hitbox: an invisible part could still show a Highlight's tint.
		model.WorldPivot = pivot
		return model
	end

	local boxHeight = math.max(height, 0.2)
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(def.width * CELL, boxHeight, def.depth * CELL)
	hitbox.CFrame = pivot * CFrame.new(0, boxHeight / 2, 0)
	hitbox.PivotOffset = CFrame.new(0, -boxHeight / 2, 0)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanTouch = false
	hitbox.CastShadow = false
	hitbox.CollisionGroup = BuildItems.COLLISION_GROUP
	hitbox.Parent = model
	model.PrimaryPart = hitbox -- the pivot is now the hitbox's floor centre (the same point)

	if def.counterTag then
		local counterPart = model:FindFirstChild("Counter", true)
		if counterPart and counterPart:IsA("BasePart") then
			CollectionService:AddTag(counterPart, def.counterTag)
		end
	end
	local tag = MODEL_TAGS[def.id]
	if tag then
		-- Its controller needs all its parts at once: stream it in whole.
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		CollectionService:AddTag(model, tag)
	end
	return model
end

-- Paints a model made by `create` (ids; nil = its own look). Only items
-- that take paint change.
function BuildItems.paint(model: Model, def: ItemDef, color: string?, finish: string?)
	if def.paintable then
		PaintLook.apply(model, color, finish)
	end
end

return BuildItems
