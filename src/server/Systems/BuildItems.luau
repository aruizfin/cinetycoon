--!strict
-- BuildItems: makes the 3D model for each build-mode item (BuildCatalog).
--
-- Art first: if ReplicatedStorage > BuildItems holds a Model named like the
-- item id (for example "seat_row"), we clone it; see docs/06-BUILD-ITEMS.md
-- for the art contract. Otherwise we build a simple greybox model from
-- parts, so every item works before its art exists.
--
-- Every model is built with its pivot at the middle of its footprint on the
-- floor, its front facing -Z. It always gets an invisible "Hitbox" part the
-- size of its footprint (taps in build mode hit that, never thin legs).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BuildCatalog"))

type ItemDef = BuildCatalog.ItemDef

local BuildItems = {}

-- Placed items pass through guests until guests can path around them
-- (GuestNpcs sets the rule); players still bump into walls.
BuildItems.COLLISION_GROUP = "Layout"
local ART_FOLDER_NAME = "BuildItems"
local CELL = BuildCatalog.settings.cellSize
local SEAT_TOP = BuildCatalog.settings.seatTop
local DOOR_POST = 1 -- studs: a doorway post's width

local COLORS = {
	ticket = Color3.fromRGB(200, 60, 60),
	snack = Color3.fromRGB(240, 200, 60),
	frame = Color3.fromRGB(45, 45, 55),
	seat = Color3.fromRGB(150, 30, 40),
	wall = Color3.fromRGB(225, 220, 210),
	glass = Color3.fromRGB(170, 210, 240),
	pot = Color3.fromRGB(120, 80, 50),
	leaves = Color3.fromRGB(70, 150, 70),
	bin = Color3.fromRGB(110, 115, 120),
	light = Color3.fromRGB(255, 230, 180),
	red = Color3.fromRGB(170, 30, 40),
	blue = Color3.fromRGB(40, 70, 160),
	screen = Color3.fromRGB(15, 15, 20),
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
local function counter(model: Model, color: Color3, sign: string)
	part(model, "Counter", Vector3.new(8, 3.5, 4), Vector3.new(0, 1.75, 0), color)
	for _, x in { -3.75, 3.75 } do
		part(model, "Post", Vector3.new(0.5, 3.3, 0.5), Vector3.new(x, 5.15, 1.75), COLORS.frame)
	end
	part(model, "Roof", Vector3.new(8.4, 0.4, 4.4), Vector3.new(0, 7, 0), color)
	local board = part(model, "SignBoard", Vector3.new(6, 1.2, 0.3), Vector3.new(0, 6.1, -1.9), COLORS.frame)
	text(board, Enum.NormalId.Front, sign, Color3.new(1, 1, 1))
end

local function seatAt(model: Model, x: number)
	part(model, "Cushion", Vector3.new(2.5, SEAT_TOP, 2.5), Vector3.new(x, SEAT_TOP / 2, 0), COLORS.seat)
end

-- One cushion per seat the catalog lists (seats sit in a row along X).
local function seatsOf(model: Model, def: ItemDef)
	local seats = def.seats
	if seats then
		for _, seat in seats do
			seatAt(model, seat.x)
		end
	end
end

local BUILDERS: { [string]: (Model, ItemDef) -> () } = {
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
	seat = function(model, def)
		seatsOf(model, def)
		part(model, "Back", Vector3.new(2.5, 2, 0.5), Vector3.new(0, SEAT_TOP + 0.25, 1.5), COLORS.seat)
	end,
	seat_row = function(model, def)
		seatsOf(model, def)
		part(
			model,
			"Back",
			Vector3.new(def.width * CELL - 0.5, 2, 0.5),
			Vector3.new(0, SEAT_TOP + 0.25, 1.5),
			COLORS.seat
		)
	end,
	screen = function(model, def)
		local width = def.width * CELL
		local panel = part(model, "Screen", Vector3.new(width, 12, 0.6), Vector3.new(0, 8, 0), COLORS.screen)
		text(panel, Enum.NormalId.Front, "NOW SHOWING: Popcorn Planet 3", Color3.fromRGB(240, 240, 255))
		for _, x in { -width / 2 + 1, width / 2 - 1 } do
			part(model, "Leg", Vector3.new(0.6, 2, 0.6), Vector3.new(x, 1, 0), COLORS.frame)
		end
	end,
	wall = function(model, def)
		part(
			model,
			"Wall",
			Vector3.new(def.width * CELL, def.height, 1),
			Vector3.new(0, def.height / 2, 0),
			COLORS.wall
		)
	end,
	doorway = function(model, def)
		-- Thin posts at the ends leave a 6-stud opening: guests walk its middle
		-- (GuestPath) and are up to 4.7 studs across with their arms.
		local width = def.width * CELL
		local height = def.height
		for _, x in { -width / 2 + DOOR_POST / 2, width / 2 - DOOR_POST / 2 } do
			part(model, "Side", Vector3.new(DOOR_POST, height, 1), Vector3.new(x, height / 2, 0), COLORS.wall)
		end
		part(
			model,
			"Top",
			Vector3.new(width - 2 * DOOR_POST, 2, 1),
			Vector3.new(0, height - 1, 0),
			COLORS.wall
		)
	end,
	window_wall = function(model, def)
		local width = def.width * CELL
		local height = def.height
		part(model, "Bottom", Vector3.new(width, 3, 1), Vector3.new(0, 1.5, 0), COLORS.wall)
		part(model, "Top", Vector3.new(width, 2, 1), Vector3.new(0, height - 1, 0), COLORS.wall)
		local glass = part(
			model,
			"Glass",
			Vector3.new(width, height - 5, 0.3),
			Vector3.new(0, 3 + (height - 5) / 2, 0),
			COLORS.glass
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.6
	end,
	carpet_red = function(model, def)
		local carpet = part(
			model,
			"Carpet",
			Vector3.new(def.width * CELL, 0.1, def.depth * CELL),
			Vector3.new(0, 0.05, 0),
			COLORS.red
		)
		carpet.Material = Enum.Material.Fabric
		carpet.CanCollide = false
	end,
	carpet_blue = function(model, def)
		local carpet = part(
			model,
			"Carpet",
			Vector3.new(def.width * CELL, 0.1, def.depth * CELL),
			Vector3.new(0, 0.05, 0),
			COLORS.blue
		)
		carpet.Material = Enum.Material.Fabric
		carpet.CanCollide = false
	end,
	plant = function(model)
		part(model, "Pot", Vector3.new(1.4, 1.2, 1.4), Vector3.new(0, 0.6, 0), COLORS.pot)
		local leaves =
			part(model, "Leaves", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 2.4, 0), COLORS.leaves)
		leaves.Shape = Enum.PartType.Ball
		leaves.Material = Enum.Material.Grass
	end,
	poster = function(model)
		part(model, "Post", Vector3.new(0.3, 4.5, 0.3), Vector3.new(0, 2.25, 0.3), COLORS.frame)
		local board = part(model, "Board", Vector3.new(1.8, 2.6, 0.2), Vector3.new(0, 3.4, 0), COLORS.frame)
		text(board, Enum.NormalId.Front, "COMING SOON", Color3.fromRGB(255, 200, 40))
	end,
	bin = function(model)
		local bin = part(model, "Bin", Vector3.new(1.8, 1.4, 1.4), Vector3.new(0, 0.9, 0), COLORS.bin)
		bin.Shape = Enum.PartType.Cylinder
		bin.CFrame = CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.pi / 2) -- stand the cylinder up
	end,
	lamp = function(model, def)
		part(
			model,
			"Pole",
			Vector3.new(0.4, def.height - 1, 0.4),
			Vector3.new(0, (def.height - 1) / 2, 0),
			COLORS.frame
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
}

local function greybox(def: ItemDef): Model
	local model = Instance.new("Model")
	local build = BUILDERS[def.id]
	if build then
		build(model, def)
	else
		-- A new catalog item without a builder yet: a plain box.
		part(
			model,
			"Box",
			Vector3.new(def.width * CELL, def.height, def.depth * CELL),
			Vector3.new(0, def.height / 2, 0),
			COLORS.wall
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

-- Builds the model for `def`, pivot on the floor at the footprint's middle.
function BuildItems.create(def: ItemDef): Model
	local model = artFor(def) or greybox(def)
	local pivot = model:GetPivot()
	model.PrimaryPart = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanTouch = false
			descendant.CollisionGroup = BuildItems.COLLISION_GROUP
		end
	end

	local height = math.max(def.height, 0.2)
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(def.width * CELL, height, def.depth * CELL)
	hitbox.CFrame = pivot * CFrame.new(0, height / 2, 0)
	hitbox.PivotOffset = CFrame.new(0, -height / 2, 0)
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
	return model
end

return BuildItems
