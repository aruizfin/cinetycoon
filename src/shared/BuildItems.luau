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
local Logic = Shared:WaitForChild("Logic")
local CreatureSpec = require(Logic:WaitForChild("CreatureSpec"))
local StarWallLayout = require(Logic:WaitForChild("StarWallLayout"))
local WallJoints = require(Logic:WaitForChild("WallJoints"))
-- The three Legendary creatures' part sheets (plain data): the golden
-- statues late goals win (D-093) are made of them.
local Creatures = Shared:WaitForChild("Creatures")
local Pellicano: CreatureSpec.Species = require(Creatures:WaitForChild("CiakCiakPellicano"))
local Stellina: CreatureSpec.Species = require(Creatures:WaitForChild("MuahMuahStellina"))
local Tricheco: CreatureSpec.Species = require(Creatures:WaitForChild("GluGluTricheco"))

type ItemDef = BuildCatalog.ItemDef

local BuildItems = {}

-- How a wall piece is drawn where it stands (worked out by WallLook).
export type Look = {
	ceiling: number?, -- studs tall, for one that reaches the ceiling: a floor is over it, or the player made it so
	ends: Vector2?, -- studs longer (below 0: shorter) at its own -X (X) and +X (Y)
}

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
-- On a wall piece whose ends reach past its own cells or stop short of them
-- to meet its neighbours (D-099, WallLook): how far, as it was drawn. Build
-- draws it again when that changes too.
BuildItems.ENDS = "Ends"
local ART_FOLDER_NAME = "BuildItems"
local CELL = BuildCatalog.settings.cellSize
local SEAT_TOP = BuildCatalog.settings.seatTop
local DOOR_POST = 1 -- studs: a doorway post's width
local CAP_OVER = 0.02 -- studs: a pillar's cap over the walls that end inside it, or their tops would flicker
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
	-- The second wave (D-043).
	charcoal = Color3.fromRGB(62, 60, 70),
	gold = Color3.fromRGB(240, 190, 60),
	stone = Color3.fromRGB(150, 150, 145),
	grass = Color3.fromRGB(95, 160, 70),
	hedge = Color3.fromRGB(55, 120, 60),
	neonPink = Color3.fromRGB(255, 80, 180),
	neonCyan = Color3.fromRGB(70, 230, 255),
	bottle = Color3.fromRGB(45, 80, 62),
	purple = Color3.fromRGB(95, 55, 150),
	night = Color3.fromRGB(36, 24, 70), -- an empty frame of the Star Wall (D-103)
	-- The awards (D-093): a creature's darkest and lightest gold.
	goldDark = Color3.fromRGB(150, 100, 24),
	goldLight = Color3.fromRGB(255, 212, 92),
	diamond = Color3.fromRGB(150, 235, 255),
}

-- Items whose whole model carries a tag a client controller looks for. A
-- style of one (D-043: the Old Projector) carries its tag too.
local MODEL_TAGS: { [string]: string } = {
	projector = "CinemaProjector", -- its light during a film (ProjectorController, D-033)
	star_wall = "StarWall", -- the photos in its frames (StarWallController, D-103)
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

-- A right-angled triangle (a WedgePart) in any plane, `thick` studs
-- through: its right angle at `corner`, one leg along `legA` and the other
-- along `legB` (from the corner, in studs). Arches and stars are made of
-- them (D-043 wave 2).
local function triangle(
	model: Model,
	name: string,
	corner: Vector3,
	legA: Vector3,
	legB: Vector3,
	thick: number,
	color: Color3
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	-- A wedge's right angle is along its bottom back edge: its up (Y) runs
	-- along one leg, its front (-Z) along the other.
	local up = legA.Unit
	local back = -legB.Unit
	wedge.Size = Vector3.new(thick, legA.Magnitude, legB.Magnitude)
	wedge.CFrame = CFrame.fromMatrix(corner + legA / 2 + legB / 2, up:Cross(back), up, back)
	wedge.Color = color
	wedge.Material = Enum.Material.SmoothPlastic
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = model
	return wedge
end

-- An arch in a doorway's opening: the wall over a quarter ellipse each side
-- (`steps` straight pieces), from `rise` under the beam (`top`) at the posts
-- up to the beam in the middle. The opening keeps its full height there.
local function arch(model: Model, half: number, top: number, rise: number, steps: number, color: Color3)
	local spring = top - rise
	for _, side in { -1, 1 } do
		local x0, y0 = half, spring
		for step = 1, steps do
			local angle = math.rad(90 * step / steps)
			local x1, y1 = half * math.cos(angle), spring + rise * math.sin(angle)
			-- The corner over the curve from (x0, y0) to (x1, y1)...
			paintable(
				triangle(
					model,
					"Arch",
					Vector3.new(side * x0, y1, 0),
					Vector3.new(0, y0 - y1, 0),
					Vector3.new(side * (x1 - x0), 0, 0),
					1,
					color
				)
			)
			-- ...and the wall over it, up to the beam.
			if top - y1 > 0.01 then
				paintable(
					part(
						model,
						"Arch",
						Vector3.new(x0 - x1, top - y1, 1),
						Vector3.new(side * (x0 + x1) / 2, (y1 + top) / 2, 0),
						color
					)
				)
			end
			x0, y0 = x1, y1
		end
	end
end

-- A five-pointed metal star standing up and facing the front, its points
-- `size` studs from its middle: ten triangles round a disc. Returns the disc.
local function star(model: Model, at: Vector3, size: number, thick: number, color: Color3): Part
	local inner = size * 0.382 -- a regular star's inner corners
	local foot = inner * math.cos(math.rad(36)) -- the middle to the line between two inner corners
	local half = inner * math.sin(math.rad(36)) -- half that line
	for point = 0, 4 do
		local angle = math.rad(90 + point * 72)
		local out = Vector3.new(math.cos(angle), math.sin(angle), 0)
		local across = Vector3.new(-math.sin(angle), math.cos(angle), 0)
		for _, side in { -1, 1 } do
			metal(
				triangle(
					model,
					"Point",
					at + out * foot,
					out * (size - foot),
					across * (side * half),
					thick,
					color
				)
			)
		end
	end
	return metal(facing(model, "Middle", thick, 2 * inner, at, color))
end

-- AWARDS (D-093, docs/24-GOALS.md): what late goals win. Each stands on the
-- same black marble plinth with gold edges and a brass plaque; the plinth
-- takes paint, the gold stays gold.

-- The plinth, the award's words on its plaque. Returns how high its top is,
-- in studs.
local function awardStand(model: Model, def: ItemDef): number
	local plinth =
		paintable(part(model, "Plinth", Vector3.new(3, 1.6, 3), Vector3.new(0, 0.8, 0), COLORS.screen))
	plinth.Material = Enum.Material.Marble
	metal(part(model, "Foot", Vector3.new(3.4, 0.2, 3.4), Vector3.new(0, 0.1, 0), COLORS.gold))
	local rim = metal(part(model, "Rim", Vector3.new(3.3, 0.2, 3.3), Vector3.new(0, 1.7, 0), COLORS.gold))
	bulb(rim, 8, 0.8, COLORS.light)
	local plaque =
		metal(part(model, "Plaque", Vector3.new(2.6, 0.9, 0.1), Vector3.new(0, 0.9, -1.55), COLORS.brass))
	text(plaque, Enum.NormalId.Front, def.plaque or "", COLORS.screen)
	return 1.8
end

-- A creature in gold on the plinth, from its part sheet: the parts it shows
-- at rest, smaller. Its own colours only make the gold lighter or darker,
-- so its face and props still read.
local function awardStatue(model: Model, def: ItemDef, species: CreatureSpec.Species)
	local scale, floor = 0.6, awardStand(model, def)
	for _, spec in species.parts do
		if spec.hidden then
			continue
		end
		local made: BasePart
		if spec.shape == "Wedge" then
			made = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			if spec.shape == "Ball" then
				block.Shape = Enum.PartType.Ball
			elseif spec.shape == "Cylinder" then
				block.Shape = Enum.PartType.Cylinder
			end
			made = block
		end
		made.Name = "Statue"
		made.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) * scale
		local at = Vector3.new(spec.position[1], spec.position[2], spec.position[3]) * scale
		local turn = spec.rotation
		made.CFrame = CFrame.new(at + Vector3.new(0, floor, 0))
			* (
				if turn
					then CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
					else CFrame.identity
			)
		local own = Color3.fromHex(spec.color)
		made.Color = COLORS.goldDark:Lerp(COLORS.goldLight, 0.3 * own.R + 0.59 * own.G + 0.11 * own.B)
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		metal(made).Parent = model
	end
end

-- A big cinema ticket standing in a holder, its notched ends like a real
-- one's, `count` on both sides.
local function awardTicket(
	model: Model,
	def: ItemDef,
	count: string,
	color: Color3,
	material: Enum.Material,
	ink: Color3
)
	local top = awardStand(model, def)
	metal(part(model, "Holder", Vector3.new(2.2, 0.5, 0.9), Vector3.new(0, top + 0.25, 0), COLORS.gold))
	local middle = top + 0.4 + 1.1
	local function plate(name: string, size: Vector3, at: Vector3): Part
		local made = part(model, name, size, at, color)
		made.Material = material
		return made
	end
	plate("Ticket", Vector3.new(3, 2.2, 0.3), Vector3.new(0, middle, 0))
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			plate("Corner", Vector3.new(0.4, 0.75, 0.3), Vector3.new(x * 1.7, middle + y * 0.725, 0))
		end
		part(model, "Tear", Vector3.new(0.08, 2.2, 0.32), Vector3.new(x * 1.3, middle, 0), ink)
	end
	local face = part(model, "Face", Vector3.new(2.3, 1.3, 0.4), Vector3.new(0, middle, 0), COLORS.cream)
	text(face, Enum.NormalId.Front, count, ink)
	text(face, Enum.NormalId.Back, count, ink)
end

-- A neon booth (D-043 wave 2): a dark counter outlined in glowing tube of
-- two colours, under a dark roof with a lit edge, and a lit sign.
local function neonCounter(model: Model, sign: string, main: Color3, second: Color3)
	counterBody(model, COLORS.screen)
	glow(part(model, "Tube", Vector3.new(8.1, 0.2, 0.2), Vector3.new(0, 3.4, -2.05), main), main)
	glow(part(model, "Tube", Vector3.new(8.1, 0.2, 0.2), Vector3.new(0, 0.3, -2.05), second), second)
	for _, x in { -3.95, 3.95 } do
		glow(part(model, "Tube", Vector3.new(0.2, 2.9, 0.2), Vector3.new(x, 1.85, -2.05), main), main)
	end
	for _, x in { -3.75, 3.75 } do
		part(model, "Post", Vector3.new(0.4, 4.5, 0.4), Vector3.new(x, 5.75, 1.75), COLORS.frame)
	end
	paintable(part(model, "Roof", Vector3.new(8.4, 0.4, 4.4), Vector3.new(0, 8.2, 0), COLORS.screen))
	glow(part(model, "Tube", Vector3.new(8.4, 0.2, 0.2), Vector3.new(0, 7.9, -2.1), second), second)
	local board = part(model, "SignBoard", Vector3.new(6, 1.4, 0.3), Vector3.new(0, 7.1, -1.9), COLORS.screen)
	text(board, Enum.NormalId.Front, sign, main)
	bulb(board, 10, 0.8, main)
	glow(part(model, "Tube", Vector3.new(6, 0.15, 0.15), Vector3.new(0, 6.3, -2.0), second), second)
end

-- A sign on the wall behind it (its back, +Z, like the Wall Sconce): a dark
-- board, its word in `color`, a glowing tube of that colour round it, as
-- wide as its 2 squares: signs side by side touch (D-099).
local function wallSign(model: Model, word: string, color: Color3)
	local board = paintable(
		part(model, "SignBoard", Vector3.new(3.7, 1.5, 0.2), Vector3.new(0, 6.9, 1.4), COLORS.screen)
	)
	text(board, Enum.NormalId.Front, word, color)
	bulb(board, 10, 0.8, color)
	for _, y in { 7.725, 6.075 } do
		glow(part(model, "Tube", Vector3.new(4, 0.15, 0.15), Vector3.new(0, y, 1.3), color), color)
	end
	for _, x in { -1.925, 1.925 } do
		glow(part(model, "Tube", Vector3.new(0.15, 1.5, 0.15), Vector3.new(x, 6.9, 1.3), color), color)
	end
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
		part(model, "Cap", Vector3.new(2, 0.3, 2), Vector3.new(0, height - 0.15 + CAP_OVER, 0), COLORS.trim)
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
			paintable(part(model, "Board", Vector3.new(CELL, 2.6, 0.2), Vector3.new(0, 3.4, 0), COLORS.frame))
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
		local board =
			paintable(part(model, "Board", Vector3.new(width, 2.6, 0.4), Vector3.new(0, 4.3, 0), COLORS.wine))
		text(board, Enum.NormalId.Front, "NOW SHOWING", COLORS.light)
		-- Marquee lights along its top and bottom edges.
		for _, y in { 5.7, 2.9 } do
			part(model, "Lights", Vector3.new(width, 0.2, 0.5), Vector3.new(0, y, 0), COLORS.light).Material =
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
		metal(upright(model, "Cap", 0.6, 1.95, Vector3.new(0, height - 0.3 + CAP_OVER, 0), COLORS.brass))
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
	-- WAVE 2 (D-043, docs/21-CATALOG-EXPANSION.md). Original shapes; colour
	-- and material come from paint.
	--
	-- A box office under a marquee: a letter board ringed with bulbs.
	ticket_marquee = function(model)
		counterBody(model, COLORS.wine)
		metal(part(model, "Kick", Vector3.new(8.1, 0.4, 0.2), Vector3.new(0, 0.2, -2.05), COLORS.brass))
		metal(part(model, "Edge", Vector3.new(8.2, 0.25, 0.25), Vector3.new(0, 3.45, -2.05), COLORS.brass))
		for _, x in { -3.75, 3.75 } do
			metal(part(model, "Post", Vector3.new(0.4, 3.3, 0.4), Vector3.new(x, 5.15, 1.75), COLORS.brass))
		end
		paintable(part(model, "Roof", Vector3.new(8.4, 0.4, 4.4), Vector3.new(0, 7, 0), COLORS.wine))
		local board =
			part(model, "Marquee", Vector3.new(8.2, 2.2, 0.5), Vector3.new(0, 8.3, -1.65), COLORS.cream)
		bulb(board, 14, 0.8, COLORS.light)
		local letters =
			part(model, "Letters", Vector3.new(7, 1.3, 0.1), Vector3.new(0, 8.3, -1.92), COLORS.white)
		text(letters, Enum.NormalId.Front, "TICKETS", COLORS.red)
		metal(part(model, "Cap", Vector3.new(8.4, 0.2, 0.7), Vector3.new(0, 9.5, -1.65), COLORS.brass))
		-- Bulbs along the board's face, over and under the letters.
		for index = 0, 8 do
			for _, y in { 9.2, 7.4 } do
				local light = part(
					model,
					"Bulb",
					Vector3.new(0.3, 0.3, 0.3),
					Vector3.new(-3.6 + index * 0.9, y, -1.98),
					COLORS.light
				)
				light.Shape = Enum.PartType.Ball
				glow(light, COLORS.light)
			end
		end
	end,
	-- Neon booths: a dark counter outlined in glowing tube.
	ticket_neon = function(model)
		neonCounter(model, "TICKETS", COLORS.neonPink, COLORS.neonCyan)
	end,
	snack_neon = function(model)
		neonCounter(model, "SNACKS", COLORS.neonCyan, COLORS.yellow)
		popcornMachine(model)
	end,
	-- Three recliners on one base, sharing their arms, a cup holder in each
	-- arm between two seats.
	recliner_row = function(model, def)
		local width = def.width * CELL
		local half = width / 2
		local leather = Enum.Material.Leather
		part(model, "Base", Vector3.new(width - 0.6, 0.9, 4.6), Vector3.new(0, 0.45, 0.4), COLORS.frame)
		local seats = def.seats or NO_SEATS
		local z: number = if seats[1] then seats[1].z else 1
		for _, seat in seats do
			local footrest = paintable(
				part(
					model,
					"Footrest",
					Vector3.new(2.8, 0.5, 1.8),
					Vector3.new(seat.x, 0.9, -1.9),
					COLORS.charcoal
				)
			)
			footrest.Material = leather
			local cushion = paintable(
				part(
					model,
					"Cushion",
					Vector3.new(2.8, 0.6, 2.6),
					Vector3.new(seat.x, SEAT_TOP - 0.3, seat.z - 0.1),
					COLORS.charcoal
				)
			)
			cushion.Material = leather
			-- The back leans 15 degrees, its top toward the back.
			local back =
				paintable(part(model, "Back", Vector3.new(2.8, 2.8, 0.6), Vector3.zero, COLORS.charcoal))
			back.CFrame = CFrame.new(seat.x, 2.6, 2.3) * CFrame.Angles(math.rad(15), 0, 0)
			back.Material = leather
		end
		-- An arm at each end, and one between each two seats.
		local spots = { -half + 0.5 }
		for index = 1, #seats - 1 do
			table.insert(spots, (seats[index].x + seats[index + 1].x) / 2)
		end
		table.insert(spots, half - 0.5)
		for index, x in spots do
			local between = index > 1 and index < #spots
			local arm = paintable(
				part(
					model,
					"Arm",
					Vector3.new(if between then 0.7 else 0.5, ARM_TOP - 1.2, 3),
					Vector3.new(x, 1.2 + (ARM_TOP - 1.2) / 2, z - 0.1),
					COLORS.charcoal
				)
			)
			arm.Material = leather
			if between then
				upright(model, "CupHolder", 0.3, 0.5, Vector3.new(x, ARM_TOP + 0.15, z - 1.2), COLORS.cone)
			end
		end
	end,
	-- A bed for two to watch from: a padded headboard, pillows, and a
	-- blanket over its foot.
	cinema_bed = function(model, def)
		local width, depth = def.width * CELL, def.depth * CELL
		part(
			model,
			"Base",
			Vector3.new(width - 0.4, 0.8, depth - 0.6),
			Vector3.new(0, 0.4, 0.1),
			COLORS.frame
		)
		local mattress = part(
			model,
			"Mattress",
			Vector3.new(width - 0.8, SEAT_TOP - 0.8, depth - 1.05),
			Vector3.new(0, (SEAT_TOP + 0.8) / 2, -0.125),
			COLORS.cream
		)
		mattress.Material = Enum.Material.Fabric
		soft(
			model,
			"Headboard",
			Vector3.new(width - 0.2, def.height - 0.8, 0.6),
			Vector3.new(0, (def.height + 0.8) / 2, depth / 2 - 0.35),
			COLORS.velvet
		)
		for _, seat in def.seats or NO_SEATS do
			local pillow = part(
				model,
				"Pillow",
				Vector3.new(2.6, 0.6, 1),
				Vector3.new(seat.x, SEAT_TOP + 0.3, seat.z + 0.9),
				COLORS.white
			)
			pillow.Material = Enum.Material.Fabric
		end
		soft(
			model,
			"Blanket",
			Vector3.new(width - 0.6, 0.15, 2.2),
			Vector3.new(0, SEAT_TOP + 0.075, -depth / 2 + 1.6),
			COLORS.velvet
		)
	end,
	-- A long padded bench on steel legs, a low bump between each two seats.
	bench_row = function(model, def)
		local width = def.width * CELL
		soft(
			model,
			"Cushion",
			Vector3.new(width - 0.4, 0.5, 2.6),
			Vector3.new(0, SEAT_TOP - 0.25, 0),
			COLORS.beanbag
		)
		metal(
			part(
				model,
				"Frame",
				Vector3.new(width - 0.6, 0.3, 2.2),
				Vector3.new(0, SEAT_TOP - 0.65, 0),
				COLORS.chrome
			)
		)
		for _, x in { -width / 2 + 1, 0, width / 2 - 1 } do
			for _, z in { -0.8, 0.8 } do
				metal(
					part(
						model,
						"Leg",
						Vector3.new(0.3, SEAT_TOP - 0.8, 0.3),
						Vector3.new(x, (SEAT_TOP - 0.8) / 2, z),
						COLORS.chrome
					)
				)
			end
		end
		local seats = def.seats or NO_SEATS
		for index = 1, #seats - 1 do
			soft(
				model,
				"Divider",
				Vector3.new(0.4, 0.5, 2.2),
				Vector3.new((seats[index].x + seats[index + 1].x) / 2, SEAT_TOP + 0.25, 0),
				COLORS.beanbag
			)
		end
	end,
	-- A racing-style gaming chair on a swivel base: wings on its tall back,
	-- a neck pillow, arms under a seated guest's hands. 10 parts: seats are
	-- what a cinema has most of (docs/21 section 2, phone budget).
	gamer_chair = function(model, def)
		local seats = def.seats
		local z: number = if seats and seats[1] then seats[1].z else 0
		for _, angle in { 45, -45 } do
			local leg = part(model, "Leg", Vector3.new(0.35, 0.3, 3.1), Vector3.zero, COLORS.screen)
			leg.CFrame = CFrame.new(0, 0.15, z) * CFrame.Angles(0, math.rad(angle), 0)
		end
		metal(
			upright(
				model,
				"Lift",
				SEAT_TOP - 0.55,
				0.4,
				Vector3.new(0, (SEAT_TOP + 0.05) / 2, z),
				COLORS.chrome
			)
		)
		soft(
			model,
			"Cushion",
			Vector3.new(2.4, 0.5, 2.4),
			Vector3.new(0, SEAT_TOP - 0.25, z - 0.1),
			COLORS.red
		)
		local back = soft(model, "Back", Vector3.new(2.4, 3, 0.5), Vector3.zero, COLORS.red)
		back.CFrame = CFrame.new(0, 3, z + 1.4) * CFrame.Angles(math.rad(8), 0, 0)
		for _, side in { -1, 1 } do
			local wing = part(model, "Wing", Vector3.new(0.4, 2.4, 0.6), Vector3.zero, COLORS.screen)
			wing.CFrame = back.CFrame * CFrame.new(side * 1.3, -0.1, -0.1)
			wing.Material = Enum.Material.Fabric
			-- The side bolster and the armrest in one block, up to ARM_TOP.
			local arm = part(
				model,
				"Arm",
				Vector3.new(0.55, ARM_TOP - SEAT_TOP + 0.25, 2),
				Vector3.new(side * 1.475, (ARM_TOP + SEAT_TOP - 0.25) / 2, z - 0.1),
				COLORS.screen
			)
			arm.Material = Enum.Material.Fabric
		end
		local pillow = part(model, "Pillow", Vector3.new(1.3, 0.6, 0.35), Vector3.zero, COLORS.screen)
		pillow.CFrame = back.CFrame * CFrame.new(0, 1, -0.425)
		pillow.Material = Enum.Material.Fabric
	end,
	-- A screen framed by velvet curtains drawn back, under a valance with a
	-- gold fringe, on a low stage. Its picture (Screen, docs/06) is a little
	-- smaller than the plain screen's; the curtains and valance take paint.
	screen_curtain = function(model, def)
		local width = def.width * CELL
		local half = width / 2
		part(model, "Stage", Vector3.new(width - 1, 1.4, 1.8), Vector3.new(0, 0.7, 0), COLORS.wood).Material =
			Enum.Material.Wood
		part(model, "Frame", Vector3.new(width - 5, 11, 0.5), Vector3.new(0, 6.9, 0.15), COLORS.frame)
		-- The picture: each client draws the show on its front (ShowController, D-028).
		part(model, "Screen", Vector3.new(width - 6, 9.9, 0.6), Vector3.new(0, 7.35, 0), COLORS.screen)
		metal(part(model, "Fringe", Vector3.new(width, 0.3, 0.9), Vector3.new(0, 12.45, -0.45), COLORS.brass))
		soft(model, "Valance", Vector3.new(width, 1.4, 0.8), Vector3.new(0, 13.3, -0.45), COLORS.velvet)
		for _, side in { -1, 1 } do
			-- Three folds each side, gathered at a brass tie.
			for fold = 0, 2 do
				local x = side * (half - 2.4 + fold * 0.8)
				local cloth =
					paintable(upright(model, "Curtain", 11.2, 1.2, Vector3.new(x, 7, -0.4), COLORS.velvet))
				cloth.Material = Enum.Material.Fabric
			end
			metal(
				part(
					model,
					"TieBack",
					Vector3.new(2.7, 0.3, 1.2),
					Vector3.new(side * (half - 1.6), 4, -0.4),
					COLORS.brass
				)
			)
		end
	end,
	-- An old film projector: two big reels on arms over a lamp house with a
	-- chimney, a brass lens barrel and a crank, on a cast iron pedestal. It
	-- keeps the plain projector's Lens, Reel1, Reel2, Reel1Spoke and
	-- Reel2Spoke: each client lights it and turns its reels during a film.
	projector_retro = function(model)
		paintable(upright(model, "Foot", 0.4, 3.4, Vector3.new(0, 0.2, 0), COLORS.bottle))
		paintable(upright(model, "Column", 4.4, 0.9, Vector3.new(0, 2.6, 0), COLORS.bottle))
		metal(part(model, "Table", Vector3.new(2.4, 0.3, 3.2), Vector3.new(0, 4.95, 0), COLORS.brass))
		paintable(part(model, "Housing", Vector3.new(1.8, 2.2, 2.4), Vector3.new(0, 6.2, 0.3), COLORS.bottle))
		paintable(upright(model, "Chimney", 0.8, 0.7, Vector3.new(0, 7.7, 0.3), COLORS.bottle))
		metal(facing(model, "Barrel", 1, 1, Vector3.new(0, 6.1, -1.35), COLORS.brass))
		local lens = facing(model, "Lens", 0.2, 0.8, Vector3.new(0, 6.1, -1.9), COLORS.glass)
		lens.Material = Enum.Material.Glass
		lens.Transparency = 0.2
		metal(rod(model, "Crank", 0.6, 0.15, Vector3.new(1.2, 5.9, 0.6), COLORS.brass))
		local knob =
			part(model, "Knob", Vector3.new(0.35, 0.35, 0.35), Vector3.new(1.55, 5.9, 0.6), COLORS.wood)
		knob.Shape = Enum.PartType.Ball
		for index, z in { -0.9, 1 } do
			local at = Vector3.new(0, 9.2, z)
			part(model, "ReelArm", Vector3.new(0.25, 1.9, 0.25), Vector3.new(0, 8.25, z), COLORS.frame)
			local reel = part(model, `Reel{index}`, Vector3.new(0.35, 1.85, 1.85), at, COLORS.reel)
			reel.Shape = Enum.PartType.Cylinder -- lies along X: its round faces to the sides
			reel.Material = Enum.Material.Metal
			-- A bar across the reel, out of both faces: it shows the reel turning.
			part(model, `Reel{index}Spoke`, Vector3.new(0.45, 1.55, 0.22), at, COLORS.frame)
		end
	end,
	-- A wall with a strip of film along it at eye height (frames and
	-- sprocket holes), on both faces; it stays there on a taller wall.
	wall_film = function(model, def, height)
		wallPiece(model, def, height)
		local width = def.width * CELL
		part(model, "Film", Vector3.new(width, 2.4, 1.1), Vector3.new(0, 5.4, 0), COLORS.screen)
		for frame = -1, 1 do
			part(model, "Frame", Vector3.new(2.2, 1.3, 1.16), Vector3.new(frame * 2.65, 5.4, 0), COLORS.light)
		end
		for hole = 0, 3 do
			for _, y in { 6.35, 4.45 } do
				part(
					model,
					"Hole",
					Vector3.new(0.6, 0.25, 1.16),
					Vector3.new(-3 + hole * 2, y, 0),
					COLORS.white
				)
			end
		end
	end,
	-- A wall with a framed film poster on both faces.
	wall_poster = function(model, def, height)
		wallPiece(model, def, height)
		metal(part(model, "PosterFrame", Vector3.new(3.4, 4.8, 1.12), Vector3.new(0, 5, 0), COLORS.brass))
		local poster = part(model, "Poster", Vector3.new(3, 4.4, 1.16), Vector3.new(0, 5, 0), COLORS.wine)
		text(poster, Enum.NormalId.Front, "PREMIERE", COLORS.light)
		text(poster, Enum.NormalId.Back, "PREMIERE", COLORS.light)
	end,
	-- A wide doorway with an arch over its opening and a brass keystone.
	-- The arch springs 2.5 studs under the beam: the middle keeps the full
	-- opening (docs/06: guests walk the middle).
	door_arch = function(model, def, height)
		doorFrame(model, def, height)
		local opening = def.height - 2
		arch(model, def.width * CELL / 2 - DOOR_POST, opening, 2.5, 4, COLORS.wall)
		metal(
			part(model, "Keystone", Vector3.new(0.9, 1, 1.16), Vector3.new(0, opening + 0.3, 0), COLORS.brass)
		)
	end,
	-- A VIP entrance: gold trim round the opening, a padded panel over it
	-- with VIP in gold on both faces, a lamp at each side.
	door_vip = function(model, def, height)
		doorFrame(model, def, height)
		local opening = def.height - 2
		local inner = def.width * CELL / 2 - DOOR_POST
		for _, side in { -1, 1 } do
			metal(
				part(
					model,
					"Trim",
					Vector3.new(0.2, opening, 1.12),
					Vector3.new(side * (inner - 0.1), opening / 2, 0),
					COLORS.brass
				)
			)
			local lamp = part(
				model,
				"Lamp",
				Vector3.new(0.5, 0.5, 0.5),
				Vector3.new(side * (inner + DOOR_POST / 2), opening + 0.9, -0.7),
				COLORS.light
			)
			lamp.Shape = Enum.PartType.Ball
			glow(lamp, COLORS.light)
			if side == 1 then
				bulb(lamp, 10, 0.8, COLORS.light)
			end
		end
		metal(
			part(
				model,
				"Trim",
				Vector3.new(2 * inner, 0.2, 1.12),
				Vector3.new(0, opening - 0.1, 0),
				COLORS.brass
			)
		)
		local pad = part(
			model,
			"Pad",
			Vector3.new(2 * inner, 1.6, 1.1),
			Vector3.new(0, opening + 0.9, 0),
			COLORS.wine
		)
		pad.Material = Enum.Material.Leather
		text(pad, Enum.NormalId.Front, "VIP", COLORS.gold)
		text(pad, Enum.NormalId.Back, "VIP", COLORS.gold)
	end,
	-- A tall narrow window (2 cells) with white bars, its top where the
	-- Window Wall's is: the wall over it grows up to a ceiling.
	window_slim = function(model, def, height)
		local width = def.width * CELL
		local over = def.height - 2 -- the window's top
		local middle = (1.5 + over) / 2
		paintable(part(model, "Bottom", Vector3.new(width, 1.5, 1), Vector3.new(0, 0.75, 0), COLORS.wall))
		paintable(
			part(
				model,
				"Top",
				Vector3.new(width, height - over, 1),
				Vector3.new(0, (over + height) / 2, 0),
				COLORS.wall
			)
		)
		for _, x in { -width / 2 + 0.25, width / 2 - 0.25 } do
			paintable(
				part(model, "Side", Vector3.new(0.5, over - 1.5, 1), Vector3.new(x, middle, 0), COLORS.wall)
			)
		end
		local glass = part(
			model,
			"Glass",
			Vector3.new(width - 1, over - 1.5, 0.3),
			Vector3.new(0, middle, 0),
			COLORS.glass
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.6
		part(model, "Bar", Vector3.new(0.2, over - 1.5, 0.4), Vector3.new(0, middle, 0), COLORS.white)
		for _, y in { 3.6, 5.8 } do
			part(model, "Bar", Vector3.new(width - 1, 0.2, 0.4), Vector3.new(0, y, 0), COLORS.white)
		end
		part(model, "Sill", Vector3.new(width, 0.25, 1.4), Vector3.new(0, 1.6, 0), COLORS.white)
	end,
	-- A belt barrier for a queue: two steel posts, a fabric belt between
	-- them. A line of them makes a lane.
	queue_belt = function(model, def)
		local postX = def.width * CELL / 2 - 0.6
		for _, side in { -1, 1 } do
			local x = side * postX
			metal(upright(model, "Base", 0.2, 1.2, Vector3.new(x, 0.1, 0), COLORS.chrome))
			metal(upright(model, "Post", 2.6, 0.3, Vector3.new(x, 1.5, 0), COLORS.chrome))
			metal(upright(model, "Cap", 0.3, 0.5, Vector3.new(x, 2.85, 0), COLORS.chrome))
		end
		soft(model, "Belt", Vector3.new(2 * postX, 0.45, 0.06), Vector3.new(0, 2.5, 0), COLORS.stadium)
	end,
	-- A clipped hedge in a long wooden planter; hedges in a line meet.
	hedge = function(model, def)
		local width = def.width * CELL
		paintable(part(model, "Planter", Vector3.new(width, 1.2, 1.8), Vector3.new(0, 0.6, 0), COLORS.wood)).Material =
			Enum.Material.WoodPlanks
		part(model, "Rim", Vector3.new(width, 0.2, 2), Vector3.new(0, 1.2, 0), COLORS.wood).Material =
			Enum.Material.Wood
		part(model, "Leaves", Vector3.new(width, 2.1, 1.5), Vector3.new(0, 2.35, 0), COLORS.hedge).Material =
			Enum.Material.Grass
	end,
	-- A strip of dark carpet with small lights along both edges, to line an
	-- aisle. Its lights glow, with no light of their own (docs/21's budget).
	aisle_lights = function(model, def)
		floorTile(model, def, COLORS.charcoal, Enum.Material.Fabric)
		local length = def.depth * CELL
		for _, x in { -def.width * CELL / 2 + 0.25, def.width * CELL / 2 - 0.25 } do
			for index = -1, 1 do
				local dot = glow(
					part(
						model,
						"Light",
						Vector3.new(0.3, 0.06, 0.3),
						Vector3.new(x, 0.11, index * length / 3),
						COLORS.light
					),
					COLORS.light
				)
				dot.CanCollide = false
			end
		end
	end,
	floor_stone = function(model, def)
		floorTile(model, def, COLORS.stone, Enum.Material.Slate)
	end,
	floor_stone_big = function(model, def)
		floorTile(model, def, COLORS.stone, Enum.Material.Slate)
	end,
	floor_grass = function(model, def)
		floorTile(model, def, COLORS.grass, Enum.Material.Grass)
	end,
	floor_grass_big = function(model, def)
		floorTile(model, def, COLORS.grass, Enum.Material.Grass)
	end,
	-- A glowing green EXIT box on the wall behind it.
	exit_sign = function(model)
		paintable(part(model, "Casing", Vector3.new(3.3, 1.4, 0.2), Vector3.new(0, 6.9, 1.4), COLORS.white))
		local box = glow(
			part(model, "ExitSign", Vector3.new(3, 1.1, 0.2), Vector3.new(0, 6.9, 1.2), COLORS.exit),
			COLORS.exit
		)
		text(box, Enum.NormalId.Front, "EXIT", Color3.new(1, 1, 1))
		bulb(box, 8, 0.6, COLORS.exit)
	end,
	sign_tickets = function(model)
		wallSign(model, "TICKETS", COLORS.neonPink)
	end,
	sign_snacks = function(model)
		wallSign(model, "SNACKS", COLORS.yellow)
	end,
	-- A framed poster on the wall behind it, a little lamp over it. The
	-- frame is as wide as its squares: posters side by side touch (D-099).
	wall_poster_small = function(model, def)
		local width = def.width * CELL
		metal(part(model, "Frame", Vector3.new(width, 4, 0.2), Vector3.new(0, 3.6, 1.4), COLORS.brass))
		local poster = paintable(
			part(
				model,
				"Poster",
				Vector3.new(width - 0.4, 3.6, 0.1),
				Vector3.new(0, 3.6, 1.27),
				COLORS.stadium
			)
		)
		text(poster, Enum.NormalId.Front, "TONIGHT", COLORS.yellow)
		metal(part(model, "LampArm", Vector3.new(0.2, 0.2, 0.7), Vector3.new(0, 5.85, 1.15), COLORS.brass))
		local lamp = glow(
			part(model, "Lamp", Vector3.new(1.8, 0.25, 0.35), Vector3.new(0, 5.8, 0.8), COLORS.light),
			COLORS.light
		)
		bulb(lamp, 6, 0.6, COLORS.light)
	end,
	-- Two clipped balls of leaves on a stem, in a white pot.
	topiary = function(model)
		paintable(upright(model, "Pot", 1.1, 1.4, Vector3.new(0, 0.55, 0), COLORS.white))
		upright(model, "Rim", 0.2, 1.6, Vector3.new(0, 1.15, 0), COLORS.white)
		upright(model, "Stem", 2.6, 0.2, Vector3.new(0, 2.4, 0), COLORS.trunk).Material = Enum.Material.Wood
		for _, ball in { { 2.6, 1.7 }, { 4.15, 1.3 } } do
			local leaves = part(
				model,
				"Leaves",
				Vector3.new(ball[2], ball[2], ball[2]),
				Vector3.new(0, ball[1], 0),
				COLORS.hedge
			)
			leaves.Shape = Enum.PartType.Ball
			leaves.Material = Enum.Material.Grass
		end
	end,
	-- A giant clapperboard on a stand, its striped clapper open.
	clapperboard = function(model)
		paintable(part(model, "Base", Vector3.new(3, 0.3, 1.4), Vector3.new(0, 0.15, 0), COLORS.frame))
		for _, x in { -1.1, 1.1 } do
			part(model, "Leg", Vector3.new(0.2, 0.8, 0.2), Vector3.new(x, 0.7, 0), COLORS.frame)
		end
		local slate = part(model, "Slate", Vector3.new(3.2, 2.2, 0.25), Vector3.new(0, 2.2, 0), COLORS.screen)
		text(slate, Enum.NormalId.Front, "CIAK!", COLORS.white) -- "take!" (the films' Italian spirit)
		-- The stick on the slate, and the clapper hinged at its left end, open.
		local fixed = CFrame.new(0, 3.525, 0)
		local open = CFrame.new(-1.6, 3.75, 0) * CFrame.Angles(0, 0, math.rad(14)) * CFrame.new(1.6, 0.225, 0)
		for _, at in { fixed, open } do
			local stick =
				paintable(part(model, "Stick", Vector3.new(3.2, 0.45, 0.27), Vector3.zero, COLORS.white))
			stick.CFrame = at
			for stripe = -1, 1 do
				local band = part(model, "Stripe", Vector3.new(0.25, 0.38, 0.29), Vector3.zero, COLORS.screen)
				band.CFrame = at * CFrame.new(stripe, 0, 0) * CFrame.Angles(0, 0, math.rad(30))
			end
		end
	end,
	-- A gold star on a black marble plinth with a brass plaque.
	star_trophy = function(model)
		local plinth =
			paintable(part(model, "Plinth", Vector3.new(3, 2.4, 3), Vector3.new(0, 1.2, 0), COLORS.screen))
		plinth.Material = Enum.Material.Marble
		local plaque =
			metal(part(model, "Plaque", Vector3.new(2, 0.7, 0.1), Vector3.new(0, 1.5, -1.55), COLORS.brass))
		text(plaque, Enum.NormalId.Front, "BEST CINEMA", COLORS.screen)
		metal(upright(model, "Stem", 2, 0.5, Vector3.new(0, 3.4, 0), COLORS.gold))
		bulb(star(model, Vector3.new(0, 5, 0), 2, 0.6, COLORS.gold), 12, 1, COLORS.gold)
	end,
	-- An arcade cabinet: a glowing screen tipped back over a control panel
	-- with a stick and buttons, a lit marquee on top (looks only).
	arcade = function(model)
		paintable(part(model, "Cabinet", Vector3.new(3, 5.2, 2.6), Vector3.new(0, 2.6, 0.5), COLORS.purple))
		part(model, "CoinDoor", Vector3.new(1, 1.2, 0.1), Vector3.new(0, 1.3, -0.85), COLORS.screen)
		for _, x in { -0.2, 0.2 } do
			glow(
				part(model, "Coin", Vector3.new(0.12, 0.3, 0.05), Vector3.new(x, 1.5, -0.92), COLORS.red),
				COLORS.red
			)
		end
		local panel = part(model, "Panel", Vector3.new(3, 0.4, 1.2), Vector3.zero, COLORS.screen)
		panel.CFrame = CFrame.new(0, 3.1, -1.25) * CFrame.Angles(math.rad(-15), 0, 0)
		local stick = upright(model, "Stick", 0.5, 0.12, Vector3.zero, COLORS.frame)
		stick.CFrame = panel.CFrame * CFrame.new(-0.7, 0.45, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local ball = part(model, "Ball", Vector3.new(0.35, 0.35, 0.35), Vector3.zero, COLORS.red)
		ball.Shape = Enum.PartType.Ball
		ball.CFrame = panel.CFrame * CFrame.new(-0.7, 0.75, 0)
		for index, color in { COLORS.red, COLORS.yellow, COLORS.sky } do
			local button = upright(model, "Button", 0.12, 0.3, Vector3.zero, color)
			button.CFrame = panel.CFrame
				* CFrame.new(-0.2 + index * 0.4, 0.26, 0)
				* CFrame.Angles(0, 0, math.pi / 2)
		end
		local bezel = part(model, "Bezel", Vector3.new(2.7, 2.2, 0.15), Vector3.zero, COLORS.screen)
		bezel.CFrame = CFrame.new(0, 4.25, -0.85) * CFrame.Angles(math.rad(12), 0, 0)
		local display = glow(
			part(model, "Display", Vector3.new(2.3, 1.8, 0.1), Vector3.zero, COLORS.neonCyan),
			COLORS.neonCyan
		)
		display.CFrame = bezel.CFrame * CFrame.new(0, 0, -0.1)
		local marquee = glow(
			part(model, "Marquee", Vector3.new(3, 0.8, 0.5), Vector3.new(0, 5.6, -0.55), COLORS.light),
			COLORS.light
		)
		text(marquee, Enum.NormalId.Front, "PLAY", COLORS.purple)
		bulb(marquee, 8, 0.6, COLORS.neonCyan)
	end,
	-- An old popcorn cart: a red cart on two big wheels, a glass case full of
	-- popcorn, a striped roof on two poles, a POPCORN sign.
	popcorn_cart = function(model)
		paintable(part(model, "Cart", Vector3.new(3, 1.6, 2), Vector3.new(0, 1.9, 0), COLORS.red))
		for _, x in { -1.75, 1.75 } do
			rod(model, "Wheel", 0.25, 1.6, Vector3.new(x, 0.8, 0.2), COLORS.screen)
		end
		part(model, "Leg", Vector3.new(0.25, 1.1, 0.25), Vector3.new(0, 0.55, -0.8), COLORS.frame)
		-- The push bar, on the cart's back.
		metal(rod(model, "Handle", 2.4, 0.15, Vector3.new(0, 2.5, 1.07), COLORS.brass))
		local case = part(model, "Case", Vector3.new(2.6, 1.6, 1.8), Vector3.new(0, 3.5, 0), COLORS.glass)
		case.Material = Enum.Material.Glass
		case.Transparency = 0.55
		bulb(case, 6, 0.6, COLORS.light)
		for _, spot in { Vector3.new(-0.45, 3.05, 0.05), Vector3.new(0.45, 3.15, -0.15) } do
			local corn = part(model, "Popcorn", Vector3.new(1.15, 1.15, 1.15), spot, COLORS.popcorn)
			corn.Shape = Enum.PartType.Ball
		end
		metal(part(model, "CaseTop", Vector3.new(2.7, 0.15, 1.9), Vector3.new(0, 4.35, 0), COLORS.brass))
		for _, x in { -1.25, 1.25 } do
			metal(part(model, "Pole", Vector3.new(0.15, 1.5, 0.15), Vector3.new(x, 5.15, 0), COLORS.brass))
		end
		-- Five even bands, red at both edges: two white stripes on a red roof.
		paintable(part(model, "Roof", Vector3.new(3.4, 0.3, 2.4), Vector3.new(0, 6.05, 0), COLORS.red))
		for _, x in { -0.68, 0.68 } do
			part(model, "Stripe", Vector3.new(0.68, 0.32, 2.42), Vector3.new(x, 6.05, 0), COLORS.white)
		end
		local sign =
			part(model, "Sign", Vector3.new(2.4, 0.5, 0.1), Vector3.new(0, 5.65, -1.15), COLORS.cream)
		text(sign, Enum.NormalId.Front, "POPCORN", COLORS.red)
	end,
	-- The Star Wall (D-103): a velvet panel in a brass frame under a lit
	-- sign, with an empty frame for every creature there is to meet. Each
	-- player's screen turns the frames wood, silver or gold and puts the
	-- owner's photos in them (StarWallController), by the names "Frame" and
	-- "Photo" and the creature's.
	star_wall = function(model)
		local half, height = StarWallLayout.WIDTH / 2, StarWallLayout.PANEL_TOP
		-- The layout is as seen from the front, where +X is on the left.
		local function board(name: string, box: any, z: number, thick: number, color: Color3): Part
			return part(
				model,
				name,
				Vector3.new(box.width, box.height, thick),
				Vector3.new(-box.x, box.y, z),
				color
			)
		end
		local panel = { x = 0, y = height / 2, width = 2 * half - 0.8, height = height - 0.2 }
		paintable(board("Panel", panel, 0.7, 0.5, COLORS.velvet)).Material = Enum.Material.Fabric
		part(model, "Skirting", Vector3.new(2 * half - 0.8, 0.8, 0.7), Vector3.new(0, 0.4, 0.6), COLORS.panel).Material =
			Enum.Material.Wood
		metal(
			part(
				model,
				"Rail",
				Vector3.new(2 * half, 0.4, 0.8),
				Vector3.new(0, height + 0.1, 0.55),
				COLORS.brass
			)
		)
		for _, x in { -half + 0.25, half - 0.25 } do
			metal(
				part(
					model,
					"Post",
					Vector3.new(0.5, height, 0.8),
					Vector3.new(x, height / 2, 0.55),
					COLORS.brass
				)
			)
		end
		local sign = StarWallLayout.SIGN
		metal(board("SignFrame", sign, 0.3, 0.6, COLORS.gold))
		local face = { x = sign.x, y = sign.y, width = sign.width - 0.4, height = sign.height - 0.4 }
		local letters = board("Sign", face, -0.02, 0.1, COLORS.charcoal)
		text(letters, Enum.NormalId.Front, "STAR WALL", COLORS.gold)
		bulb(letters, 16, 0.7, COLORS.light)
		local plate = board("Plate", StarWallLayout.PLATE, 0.38, 0.16, COLORS.brass)
		metal(plate)
		for _, spot in StarWallLayout.SPOTS do
			local border = 2 * StarWallLayout.BORDER
			board(`Frame{spot.species}`, spot, 0.32, 0.32, COLORS.purple)
			local inside =
				{ x = spot.x, y = spot.y, width = spot.width - border, height = spot.height - border }
			local photo = board(`Photo{spot.species}`, inside, 0.15, 0.06, COLORS.night)
			text(photo, Enum.NormalId.Front, "?", COLORS.gold)
			if spot.size == "star" or spot.size == "mythic" then
				local lamp = { x = spot.x, y = spot.y + spot.height / 2 + 0.3, width = 1.5, height = 0.16 }
				glow(board("Lamp", lamp, 0, 0.6, COLORS.light), COLORS.light)
			end
		end
	end,
	-- AWARDS (D-093), in the order their goals come.
	-- A broom leaning proudly, for a Cleaner at level 6.
	award_broom = function(model, def)
		local top = awardStand(model, def)
		local lean = CFrame.new(0, top, 0) * CFrame.Angles(0, 0, math.rad(-10))
		local function set(target: BasePart, at: CFrame)
			target.CFrame = lean * at
		end
		local straw = Vector3.new(1.5, 1.3, 0.8)
		set(metal(part(model, "Bristles", straw, Vector3.zero, COLORS.gold)), CFrame.new(0, 0.65, 0))
		for _, side in { -1, 1 } do
			-- The bristles spread toward the floor.
			local flare = metal(
				triangle(
					model,
					"Bristles",
					Vector3.new(side * 0.75, 0, 0),
					Vector3.new(0, 1.3, 0),
					Vector3.new(side * 0.45, 0, 0),
					0.8,
					COLORS.gold
				)
			)
			set(flare, flare.CFrame)
		end
		for _, x in { -0.8, -0.4, 0, 0.4, 0.8 } do
			local line = part(model, "Straw", Vector3.new(0.08, 0.95, 0.86), Vector3.zero, COLORS.goldDark)
			set(line, CFrame.new(x, 0.5, 0))
		end
		set(
			part(model, "Band", Vector3.new(1.56, 0.25, 0.86), Vector3.zero, COLORS.velvet),
			CFrame.new(0, 1.35, 0)
		)
		set(
			metal(part(model, "Neck", Vector3.new(1.1, 0.4, 0.66), Vector3.zero, COLORS.gold)),
			CFrame.new(0, 1.65, 0)
		)
		set(
			metal(rod(model, "Stick", 3, 0.36, Vector3.zero, COLORS.gold)),
			CFrame.new(0, 3.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
		)
		local knob = metal(part(model, "Knob", Vector3.one * 0.55, Vector3.zero, COLORS.goldLight))
		knob.Shape = Enum.PartType.Ball
		set(knob, CFrame.new(0, 4.85, 0))
	end,
	-- A chip on its edge under melted cheese, for Nachos on the menu.
	award_nacho = function(model, def)
		local top = awardStand(model, def)
		for _, side in { -1, 1 } do
			local out = Vector3.new(side, 0, 0)
			metal(
				triangle(
					model,
					"Chip",
					Vector3.new(0, top, 0),
					Vector3.yAxis * 3.5,
					out * 1.95,
					0.5,
					COLORS.gold
				)
			)
			triangle(
				model,
				"Cheese",
				Vector3.new(0, top + 1.7, 0),
				Vector3.yAxis * 1.95,
				out * 1.15,
				0.72,
				COLORS.yellow
			)
		end
		-- The cheese runs down in drips, each with a round drop at its end.
		for _, drip in { { -0.8, 0.55 }, { -0.27, 1.1 }, { 0.3, 0.65 }, { 0.83, 0.9 } } do
			local x, length = drip[1], drip[2]
			upright(model, "Drip", length, 0.6, Vector3.new(x, top + 1.8 - length / 2, 0), COLORS.yellow)
			local drop =
				part(model, "Drop", Vector3.one * 0.6, Vector3.new(x, top + 1.8 - length, 0), COLORS.yellow)
			drop.Shape = Enum.PartType.Ball
		end
		for _, spot in { { 0.05, 2.75 }, { -0.4, 2.1 }, { 0.42, 2.15 } } do
			facing(model, "Pepper", 0.84, 0.5, Vector3.new(spot[1], top + spot[2], 0), COLORS.leaves)
			facing(model, "Seeds", 0.88, 0.22, Vector3.new(spot[1], top + spot[2], 0), COLORS.cream)
		end
	end,
	-- The creature whose beak is a clapperboard, for the 4th screen.
	award_pellicano = function(model, def)
		awardStatue(model, def, Pellicano)
	end,
	-- A crispy drumstick held up by its bone, for Wings on the menu.
	award_wing = function(model, def)
		local top = awardStand(model, def)
		local lean = CFrame.new(0, top, 0) * CFrame.Angles(0, 0, math.rad(-16))
		local function ball(name: string, size: number, at: Vector3, color: Color3): Part
			local made = part(model, name, Vector3.one * size, Vector3.zero, color)
			made.Shape = Enum.PartType.Ball
			made.CFrame = lean * CFrame.new(at)
			return made
		end
		for _, knob in { -0.26, 0.26 } do
			ball("Bone", 0.68, Vector3.new(knob, 0.3, 0), COLORS.cream)
		end
		local bone = rod(model, "Bone", 1.5, 0.46, Vector3.zero, COLORS.cream)
		bone.CFrame = lean * CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.pi / 2)
		metal(ball("Meat", 1.15, Vector3.new(0, 1.7, 0), COLORS.gold))
		metal(ball("Meat", 1.75, Vector3.new(0.08, 2.35, 0), COLORS.gold))
		metal(ball("Meat", 2.15, Vector3.new(-0.05, 3.15, 0), COLORS.gold))
		metal(ball("Meat", 1.7, Vector3.new(0.35, 3.75, 0), COLORS.gold))
		-- Crispy bits all over it.
		for _, bit in
			{
				{ -0.75, 2.55, -0.55 },
				{ 0.55, 2.7, -0.75 },
				{ -0.35, 3.3, -0.98 },
				{ 0.5, 3.45, -0.85 },
				{ -0.9, 3.5, -0.35 },
				{ 1.05, 3.6, -0.3 },
				{ 0.1, 4.15, -0.65 },
				{ -0.45, 4.05, -0.3 },
				{ 0.1, 2.05, -0.72 },
			}
		do
			metal(ball("Crisp", 0.5, Vector3.new(bit[1], bit[2], bit[3]), COLORS.goldLight))
		end
	end,
	-- The starfish movie star, for all 5 cinema stars.
	award_stellina = function(model, def)
		awardStatue(model, def, Stellina)
	end,
	-- The walrus, for all the land there is.
	award_tricheco = function(model, def)
		awardStatue(model, def, Tricheco)
	end,
	award_silver = function(model, def)
		awardTicket(model, def, "10,000", COLORS.chrome, Enum.Material.Metal, COLORS.frame)
	end,
	award_gold = function(model, def)
		awardTicket(model, def, "25,000", COLORS.gold, Enum.Material.Metal, COLORS.wine)
	end,
	award_diamond = function(model, def)
		awardTicket(model, def, "100,000", COLORS.diamond, Enum.Material.Glass, COLORS.stadium)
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

-- Moves the two ends of a wall piece's model so it meets its neighbours
-- (Look.ends, D-099): what lies along the wall grows to its new end or is
-- cut there, and what stands near a shorter end moves in with it
-- (WallJoints.fit). Its squares and its hitbox stay the same.
local IN_LINE = 0.25 -- studs: a part this near the wall's middle line is the wall; the rest hangs on it

local function fitEnds(model: Model, def: ItemDef, ends: Vector2)
	local half = def.width * CELL / 2
	for _, child in model:GetChildren() do
		if child:IsA("Part") then
			local size, at, turned = child.Size, child.CFrame.Position, child.CFrame.Rotation
			local straight = child.Shape ~= Enum.PartType.Ball and turned == CFrame.identity
			local across = if straight then size.X else math.max(size.Y, size.Z)
			local hangs = math.abs(at.Z) > IN_LINE
			local start, stop = at.X - across / 2, at.X + across / 2
			local left, right =
				WallJoints.fit(-stop, -start, half, half + ends.X, not straight or (hangs and ends.X > 0))
			start, stop = -right, -left
			start, stop =
				WallJoints.fit(start, stop, half, half + ends.Y, not straight or (hangs and ends.Y > 0))
			if straight then
				child.Size = Vector3.new(stop - start, size.Y, size.Z)
			end
			child.CFrame = CFrame.new((start + stop) / 2, at.Y, at.Z) * turned
		end
	end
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
-- `look`: how a wall piece is drawn where it stands (WallLook): as tall as
-- the room under a floor (docs/16-FLOORS.md, slice F3), its ends up to the
-- walls beside it (D-099). Art keeps its own size.
function BuildItems.create(
	def: ItemDef,
	color: string?,
	finish: string?,
	preview: boolean?,
	look: Look?
): Model
	local art = artFor(def)
	local ceiling = if look then look.ceiling else nil
	local ends = if look then look.ends else nil
	local height = if art == nil and def.toCeiling and ceiling then ceiling else def.height
	local model = art or greybox(def, height)
	if ends and art == nil then
		fitEnds(model, def, ends)
	end
	if def.joins then
		model:SetAttribute(BuildItems.CEILING, ceiling)
		model:SetAttribute(BuildItems.ENDS, ends)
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
		-- A preview stays solid: its tint is a Highlight (BuildPreview).
		PaintLook.apply(model, color, finish, preview == true)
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
	local tag = MODEL_TAGS[def.styleOf or def.id]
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
