--!strict
-- BoothModels: draws the ticket booth, the snack bar and the Grand Entrance
-- (D-102, docs/40-BOOTHS-AND-FIRST-CINEMA.md). [MVP]
--
-- Each is drawn in one of two looks: from its Blender meshes
-- (Shared/BoothMeshes, made with tools/booth-models), or from parts while
-- those can't show (not uploaded yet, or Roblox can't load one). A style of
-- a booth (D-043: Retro Kiosk, Candy Stand...) is the same meshes in its own
-- colours (THEMES); from parts, BuildItems draws the styles. Both looks
-- stand on the same unseen parts, so nothing else in the game cares which
-- one it is:
--   Counter    where the sale prompt, the line and the staff find the counter
--              (BuildItems tags it). It says how far behind its middle a
--              worker stands (WORKER_BACK, Systems/Staff) and how high the
--              booth is (TOP, the signs that float over it).
--   Block      what players bump into besides the counter.
--   Sign, TvScreen, PriceFlag, NameBoard, Poster   surfaces with words. The
--              clients change the words of all but the first (BoothFx,
--              Controllers/BoothController).
--   TicketSlot an attachment: where a printed ticket comes out.
--   Slot<Id>   attachments: where a snack machine drawn from parts goes.
--   SodaSoon   a card on the soda fountain's taps until soda is on the menu.
-- And on the meshes: Drawer slides out (Slide) and back (Rest); HotDog,
-- Nachos and Wings show once they are on the menu (Systems/SnackBar); BulbsA
-- and BulbsB light in turn.
--
-- Shared: the server draws the placed ones, build mode's ghost is the same
-- model on the client. Positions are studs from the middle of the footprint
-- on the floor, the front facing -Z.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoothMeshes = require(Shared:WaitForChild("BoothMeshes"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

local BoothModels = {}

BoothModels.WORKER_BACK = "WorkerBack" -- Counter, number: studs behind its middle
BoothModels.TOP = "Top" -- Counter, number: studs from the floor to the booth's highest point
BoothModels.REST = "Rest" -- Drawer, CFrame: where it is when shut, from the Counter
BoothModels.SLIDE = "Slide" -- Drawer, Vector3: how far it slides out, from the Counter
BoothModels.BULBS_TAG = "ChaseBulbs" -- parts whose lights run (BoothController)
BoothModels.PHASE = "Phase" -- on them, 0 or 1: which light in turn
BoothModels.LIT = "Lit" -- on them, Color3: their colour while lit
BoothModels.POPCORN_TAG = "PopcornBox" -- the unseen box corn pops in (BoothController)
BoothModels.FRONT_TAG = "GrandEntrance" -- the NameBoard, for its words and posters (BoothController)
BoothModels.SODA_SOON = "SodaSoon"

-- A piece's name -> its loaded mesh, for every piece of an item's sheet.
export type Meshes = { [string]: MeshPart }

local COLORS = {
	velvet = Color3.fromRGB(196, 32, 52),
	velvetDark = Color3.fromRGB(120, 18, 38),
	plum = Color3.fromRGB(56, 28, 70),
	cream = Color3.fromRGB(250, 234, 204),
	marble = Color3.fromRGB(255, 246, 230),
	gold = Color3.fromRGB(255, 190, 50),
	mint = Color3.fromRGB(66, 200, 182),
	steel = Color3.fromRGB(214, 218, 228),
	ink = Color3.fromRGB(38, 26, 50),
	white = Color3.fromRGB(252, 250, 246),
	red = Color3.fromRGB(224, 40, 48),
	orange = Color3.fromRGB(246, 134, 34),
	butter = Color3.fromRGB(255, 222, 124),
	popcorn = Color3.fromRGB(255, 226, 140),
	bulb = Color3.fromRGB(255, 214, 120),
	face = Color3.fromRGB(255, 236, 196),
	warm = Color3.fromRGB(255, 206, 110),
	screen = Color3.fromRGB(52, 84, 196),
	glass = Color3.fromRGB(225, 242, 250),
}
local TITLE_FONT = Enum.Font.LuckiestGuy

-- PARTS ------------------------------------------------------------------------

local function dressing(target: BasePart)
	target.Anchored = true
	target.CanCollide = false
	target.CanQuery = false
	target.CanTouch = false
end

local function part(model: Instance, name: string, size: Vector3, at: CFrame | Vector3, color: Color3): Part
	local newPart = Instance.new("Part")
	newPart.Name = name
	newPart.Size = size
	newPart.CFrame = if typeof(at) == "CFrame" then at else CFrame.new(at :: Vector3)
	newPart.Color = color
	newPart.Material = Enum.Material.SmoothPlastic
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	dressing(newPart)
	newPart.Parent = model
	return newPart
end

local function paint<T>(target: T & BasePart): T
	target:SetAttribute(PaintLook.ATTRIBUTE, true)
	return target
end

local function glow<T>(target: T & BasePart): T
	target.Material = Enum.Material.Neon
	target.CastShadow = false
	return target
end

local function glass<T>(target: T & BasePart, clear: number): T
	target.Material = Enum.Material.Glass
	target.Transparency = clear
	target.CastShadow = false
	return target
end

local function round<T>(target: T & Part, shape: Enum.PartType): T
	target.Shape = shape
	return target
end

-- An unseen part players bump into. A build-mode ghost leaves it out, as it
-- does the stairs' unseen guards (BuildItems.GUARD).
local function block(model: Instance, name: string, size: Vector3, at: Vector3): Part
	local solid = part(model, name, size, at, COLORS.velvet)
	solid.Transparency = 1
	solid.CastShadow = false
	solid.CanCollide = true
	solid.CanQuery = true
	if name ~= "Counter" then
		solid:SetAttribute("Guard", true)
	end
	return solid
end

-- An unseen surface for words.
local function board(model: Instance, name: string, size: Vector3, at: CFrame | Vector3): Part
	local surface = part(model, name, size, at, COLORS.face)
	surface.Transparency = 1
	surface.CastShadow = false
	return surface
end

local function screenGui(target: BasePart, face: Enum.NormalId, pixels: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = `Words{face.Name}`
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 0 -- a lit sign: as bright at dusk as at noon
	gui.MaxDistance = 220
	gui.Parent = target
	return gui
end

local function words(
	parent: Instance,
	name: string,
	value: string,
	color: Color3,
	y: number,
	height: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.94, height)
	label.BackgroundTransparency = 1
	label.Font = TITLE_FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = value
	label.Parent = parent
	return label
end

local function spot(parent: BasePart, name: string, at: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = parent.CFrame:PointToObjectSpace(at)
	attachment.Parent = parent
end

local function bulbs(target: BasePart, phase: number)
	target:SetAttribute(BoothModels.PHASE, phase)
	target:SetAttribute(BoothModels.LIT, target.Color)
	CollectionService:AddTag(target, BoothModels.BULBS_TAG)
end

-- THEMES -----------------------------------------------------------------------

-- What a booth's colours are besides its picture's: its painted body, its
-- bulbs (every other one can have a second colour), its lit signs and their
-- words, and its lit panels.
type Theme = {
	body: Color3,
	bulbs: Color3,
	bulbs2: Color3?,
	face: Color3,
	words: Color3,
	glow: Color3,
	title: string?, -- on its sign, instead of TICKETS or SNACKS
	tubes: { Color3 }?, -- glowing tubes round its counter: the top one's colour, then the low one's
	panes: boolean?, -- glass over its counter
}

local PLAIN: Theme = {
	body = COLORS.velvet,
	bulbs = COLORS.bulb,
	face = COLORS.face,
	words = COLORS.velvet,
	glow = COLORS.warm,
}

local THEMES: { [string]: Theme } = {
	ticket_booth = PLAIN,
	snack_bar = PLAIN,
	marquee_front = PLAIN,
	-- The styles: their pictures are tools/booth-models/styles.py.
	ticket_retro = {
		body = Color3.fromRGB(120, 212, 190),
		bulbs = Color3.fromRGB(255, 240, 205),
		face = Color3.fromRGB(240, 248, 236),
		words = Color3.fromRGB(210, 58, 66),
		glow = COLORS.warm,
	},
	ticket_glass = {
		body = Color3.fromRGB(112, 26, 48),
		bulbs = Color3.fromRGB(255, 220, 150),
		face = Color3.fromRGB(56, 38, 50),
		words = Color3.fromRGB(236, 190, 92),
		glow = COLORS.warm,
		title = "BOX OFFICE",
		panes = true,
	},
	ticket_marquee = {
		body = Color3.fromRGB(94, 44, 156),
		bulbs = Color3.fromRGB(255, 224, 130),
		bulbs2 = Color3.fromRGB(255, 140, 200),
		face = Color3.fromRGB(255, 238, 200),
		words = Color3.fromRGB(94, 36, 160),
		glow = COLORS.warm,
	},
	ticket_neon = {
		body = Color3.fromRGB(26, 22, 44),
		bulbs = Color3.fromRGB(255, 80, 180),
		bulbs2 = Color3.fromRGB(70, 230, 255),
		face = Color3.fromRGB(30, 22, 54),
		words = Color3.fromRGB(255, 110, 200),
		glow = Color3.fromRGB(255, 110, 200),
		tubes = { Color3.fromRGB(255, 80, 180), Color3.fromRGB(70, 230, 255) },
	},
	snack_candy = {
		body = Color3.fromRGB(246, 128, 180),
		bulbs = Color3.fromRGB(255, 236, 170),
		bulbs2 = Color3.fromRGB(255, 170, 215),
		face = Color3.fromRGB(255, 240, 246),
		words = Color3.fromRGB(222, 60, 134),
		glow = Color3.fromRGB(255, 226, 170),
	},
	snack_diner = {
		body = Color3.fromRGB(58, 178, 182),
		bulbs = Color3.fromRGB(255, 240, 205),
		face = Color3.fromRGB(246, 250, 244),
		words = Color3.fromRGB(206, 38, 48),
		glow = COLORS.warm,
	},
	snack_neon = {
		body = Color3.fromRGB(26, 22, 44),
		bulbs = Color3.fromRGB(70, 230, 255),
		bulbs2 = Color3.fromRGB(255, 226, 70),
		face = Color3.fromRGB(30, 22, 54),
		words = Color3.fromRGB(110, 236, 255),
		glow = Color3.fromRGB(255, 214, 90),
		tubes = { Color3.fromRGB(70, 230, 255), Color3.fromRGB(255, 226, 70) },
	},
}

-- MESHES -----------------------------------------------------------------------

-- The snack bar's machines that come later, by menu id. Its soda fountain
-- stands there from the start.
local HIDDEN = { HotDog = true, Nachos = true, Wings = true }

-- A plain piece's look in a theme, or nil for one that wears the picture.
local function lookOf(theme: Theme, name: string): (Color3?, Enum.Material, number)
	if name == "Body" then
		return theme.body, Enum.Material.SmoothPlastic, 0
	elseif name == "Glass" then
		return COLORS.glass, Enum.Material.Glass, 0.75
	elseif name == "Glow" then
		return theme.glow, Enum.Material.Neon, 0
	elseif name == "Face" then
		return theme.face, Enum.Material.Neon, 0
	elseif name == "BulbsA" then
		return theme.bulbs, Enum.Material.Neon, 0
	elseif name == "BulbsB" then
		return theme.bulbs2 or theme.bulbs, Enum.Material.Neon, 0
	end
	return nil, Enum.Material.SmoothPlastic, 0
end

-- Puts an item's meshes in place, dressed.
local function addMeshes(model: Model, theme: Theme, wear: BoothMeshes.Wear, meshes: Meshes)
	for name, piece in BoothMeshes.sheets[wear.sheet].pieces do
		local mesh = meshes[name]
		mesh.Name = name
		mesh.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
		mesh.CFrame = CFrame.new(piece.at[1], piece.at[2], piece.at[3])
		dressing(mesh)
		local color, material, clear = lookOf(theme, name)
		mesh.Color = color or COLORS.white
		mesh.Material = material
		mesh.Transparency = clear
		mesh.CastShadow = name == "Body" -- the painted body throws the booth's shadow
		if color == nil then
			mesh.TextureID = `rbxassetid://{wear.picture}`
		elseif name == "Body" then
			paint(mesh)
		elseif name == "BulbsA" or name == "BulbsB" then
			bulbs(mesh, if name == "BulbsA" then 0 else 1)
		end
		if HIDDEN[name] then
			mesh.Transparency = 1 -- until it is on the menu (Systems/SnackBar)
		end
		mesh.Parent = model
	end
end

-- THE TICKET BOOTH: 8 x 4 studs ---------------------------------------------------

local REGISTER = CFrame.new(2.6, 3.5, -1.1) * CFrame.Angles(0, math.rad(46), 0)
local TELEVISION = CFrame.new(-2.55, 3.5, -1.05) * CFrame.Angles(0, math.rad(-14), 0)
local DRAWER_OUT = 0.75 -- studs the register's drawer slides

local function ticketFrame(model: Model, theme: Theme)
	local counter = block(model, "Counter", Vector3.new(8, 3.5, 1.6), Vector3.new(0, 1.75, -1.2))
	counter:SetAttribute(BoothModels.WORKER_BACK, 2.1)
	counter:SetAttribute(BoothModels.TOP, 9.5)
	for _, x in { -3.45, 3.45 } do
		block(model, "Block", Vector3.new(0.9, 3.5, 2.4), Vector3.new(x, 1.75, 0.8))
	end
	spot(counter, "TicketSlot", Vector3.new(-0.1, 4.1, -1.35))

	local sign = board(model, "Sign", Vector3.new(5.3, 1.3, 0.02), Vector3.new(-0.55, 7.42, -0.47))
	words(screenGui(sign, Enum.NormalId.Front, 50), "Title", theme.title or "TICKETS", theme.words, 0, 1)

	local tv =
		board(model, "TvScreen", Vector3.new(1.1, 0.94, 0.02), TELEVISION * CFrame.new(0.18, 0.96, -0.52))
	local picture = screenGui(tv, Enum.NormalId.Front, 120)
	local back = Instance.new("Frame")
	back.Name = "Picture"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = COLORS.screen
	back.BorderSizePixel = 0
	back.Parent = picture
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = back
	words(back, "Line1", "ENJOY", COLORS.white, 0.16, 0.36)
	words(back, "Line2", "THE SHOW!", COLORS.butter, 0.54, 0.28)

	local flag = board(model, "PriceFlag", Vector3.new(1.02, 0.46, 0.38), REGISTER * CFrame.new(0, 1.92, 0.3))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = screenGui(flag, face, 100)
		gui.MaxDistance = 90
		local window = Instance.new("Frame")
		window.Name = "Window"
		window.Size = UDim2.fromScale(1, 1)
		window.BackgroundColor3 = COLORS.ink
		window.BorderSizePixel = 0
		window.Parent = gui
		words(window, "Price", "$", COLORS.butter, 0.06, 0.88)
	end
	if theme.panes then
		-- Glass from the counter up to the sign, a gap in the middle to serve through.
		for _, x in { -2.55, 2.55 } do
			glass(
				part(model, "Pane", Vector3.new(1.7, 2.9, 0.08), Vector3.new(x, 5, -0.12), COLORS.glass),
				0.65
			)
		end
	end
end

-- The counter itself seen, and painted: for a booth drawn from parts.
local function showCounter(model: Model, color: Color3): Part
	local counter = model:FindFirstChild("Counter") :: Part
	counter.Transparency = 0
	counter.CastShadow = true
	counter.Color = color
	return paint(counter)
end

-- A frame of glowing tubes on a counter's front, `z` its front edge: only as
-- wide as the front is straight, before its round corners.
local function addTubes(model: Model, colors: { Color3 }, z: number)
	glow(part(model, "Tube", Vector3.new(6.2, 0.16, 0.16), Vector3.new(0, 2.78, z - 0.16), colors[1]))
	glow(part(model, "Tube", Vector3.new(6.2, 0.16, 0.16), Vector3.new(0, 0.62, z - 0.16), colors[2]))
	for _, x in { -3.02, 3.02 } do
		glow(part(model, "Tube", Vector3.new(0.16, 2.16, 0.16), Vector3.new(x, 1.7, z - 0.16), colors[1]))
	end
end

-- From parts, until the meshes can show.
local function ticketParts(model: Model)
	showCounter(model, COLORS.velvet)
	part(model, "Top", Vector3.new(8.4, 0.3, 2.1), Vector3.new(0, 3.37, -1.2), COLORS.marble)
	part(model, "Kick", Vector3.new(8.1, 0.4, 1.7), Vector3.new(0, 0.2, -1.2), COLORS.plum)
	part(model, "Band", Vector3.new(8.15, 0.2, 1.75), Vector3.new(0, 2.95, -1.2), COLORS.gold)
	part(model, "Band", Vector3.new(8.15, 0.2, 1.75), Vector3.new(0, 0.5, -1.2), COLORS.gold)
	for _, x in { -3.45, 3.45 } do
		paint(part(model, "Wing", Vector3.new(0.7, 3.2, 2.3), Vector3.new(x, 1.6, 0.8), COLORS.velvet))
		part(model, "WingTop", Vector3.new(1, 0.3, 2.4), Vector3.new(x, 3.35, 0.78), COLORS.marble)
		for _, z in { 0.05, 1.68 } do
			part(model, "Post", Vector3.new(0.36, 3, 0.36), Vector3.new(x, 5, z), COLORS.cream)
		end
	end
	paint(part(model, "Roof", Vector3.new(7.9, 0.36, 2.2), Vector3.new(0, 6.68, 0.92), COLORS.velvet))
	paint(part(model, "SignBack", Vector3.new(8, 1.9, 0.44), Vector3.new(0, 7.45, -0.08), COLORS.velvet))
	part(model, "SignRim", Vector3.new(7.8, 1.7, 0.1), Vector3.new(0, 7.45, -0.35), COLORS.gold)
	glow(part(model, "Face", Vector3.new(7.2, 1.25, 0.06), Vector3.new(0, 7.45, -0.41), COLORS.face))
	bulbs(
		glow(part(model, "BulbsA", Vector3.new(7.6, 0.16, 0.14), Vector3.new(0, 8.2, -0.41), COLORS.bulb)),
		0
	)
	bulbs(
		glow(part(model, "BulbsB", Vector3.new(7.6, 0.16, 0.14), Vector3.new(0, 6.7, -0.41), COLORS.bulb)),
		1
	)
	-- The register: its body, the slope with the keys, the price flag's box, the drawer.
	part(model, "Register", Vector3.new(1.7, 0.54, 1.4), REGISTER * CFrame.new(0, 0.27, 0), COLORS.mint)
	part(model, "Register", Vector3.new(1.6, 1.1, 0.6), REGISTER * CFrame.new(0, 1.09, 0.36), COLORS.mint)
	part(
		model,
		"Keys",
		Vector3.new(1.5, 0.16, 0.8),
		REGISTER * CFrame.new(0, 0.86, -0.3) * CFrame.Angles(math.rad(-32), 0, 0),
		COLORS.cream
	)
	part(model, "Flag", Vector3.new(1.24, 0.66, 0.34), REGISTER * CFrame.new(0, 1.92, 0.3), COLORS.gold)
	part(model, "Drawer", Vector3.new(1.36, 0.28, 1.1), REGISTER * CFrame.new(0, 0.3, -0.2), COLORS.gold)
	-- The TV, the ticket machine and its roll.
	part(model, "Tv", Vector3.new(1.8, 1.4, 0.95), TELEVISION * CFrame.new(0, 0.96, -0.02), COLORS.orange)
	for _, side in { -1, 1 } do
		part(
			model,
			"Aerial",
			Vector3.new(0.07, 0.9, 0.07),
			TELEVISION * CFrame.new(side * 0.35, 2, 0.1) * CFrame.Angles(0, 0, math.rad(side * -38)),
			COLORS.gold
		)
	end
	part(model, "TicketMachine", Vector3.new(1.3, 0.55, 0.8), Vector3.new(-0.1, 3.78, -1.3), COLORS.gold)
	local roll =
		part(model, "TicketRoll", Vector3.new(0.5, 0.8, 0.8), Vector3.new(0.9, 4.1, -0.76), COLORS.red)
	round(roll, Enum.PartType.Cylinder)
	part(
		model,
		"BigTicket",
		Vector3.new(2.6, 1.3, 0.2),
		CFrame.new(2.95, 8.5, -0.56) * CFrame.Angles(0, 0, math.rad(-14)),
		COLORS.gold
	)
end

-- THE SNACK BAR: 8 x 6 studs ------------------------------------------------------

-- Where a machine drawn from parts stands (its middle, on the counter it
-- stands on), by menu id: the meshes' own places.
local SLOTS: { [string]: Vector3 } = {
	Soda = Vector3.new(-2.56, 3.2, 2),
	HotDog = Vector3.new(2.45, 3.5, -2.1),
	Nachos = Vector3.new(0.55, 3.2, 1.95),
	Wings = Vector3.new(-0.78, 3.2, 1.95),
}

-- The counters every snack bar stands on, whatever its style: a front one
-- for the guests, a back bar for the machines, and room for two workers
-- between them. Unseen; `top`: the booth's highest point.
local function snackFrame(model: Model, top: number)
	local counter = block(model, "Counter", Vector3.new(8, 3.5, 1.85), Vector3.new(0, 1.75, -2.07))
	counter:SetAttribute(BoothModels.WORKER_BACK, 2.15)
	counter:SetAttribute(BoothModels.TOP, top)
	block(model, "Block", Vector3.new(7.8, 9, 1.75), Vector3.new(0, 4.5, 2.1))
	for id, at in SLOTS do
		spot(counter, `Slot{id}`, at)
	end
	local popcorn = board(model, "PopcornBox", Vector3.new(1.7, 1.5, 1.1), Vector3.new(2.52, 4.95, 1.98))
	CollectionService:AddTag(popcorn, BoothModels.POPCORN_TAG)
	-- Hangs on the soda fountain's taps until soda is on the menu (Systems/SnackBar).
	local soon = part(
		model,
		"SodaSoon",
		Vector3.new(1.7, 0.78, 0.08),
		CFrame.new(-2.56, 4.52, 1.06) * CFrame.Angles(0, 0, math.rad(-4)),
		COLORS.butter
	)
	soon.CastShadow = false
	words(screenGui(soon, Enum.NormalId.Front, 70), "Title", "COMING SOON", COLORS.velvet, 0.08, 0.84)
end

-- The popcorn machine from parts, in the snack bar's own place for it.
local function popcornParts(model: Model, color: Color3)
	local at = CFrame.new(2.52, 3.2, 1.98)
	part(model, "Popcorn", Vector3.new(2.5, 0.75, 1.7), at * CFrame.new(0, 0.37, 0), color)
	part(model, "Popcorn", Vector3.new(2.6, 0.55, 1.8), at * CFrame.new(0, 2.92, 0), color)
	for _, x in { -1.1, 1.1 } do
		for _, z in { -0.7, 0.7 } do
			part(model, "PopcornPost", Vector3.new(0.15, 1.95, 0.15), at * CFrame.new(x, 1.7, z), COLORS.gold)
		end
	end
	for _, bump in { { -0.6, 0.75, 1 }, { 0.5, 0.8, 1.1 }, { 0, 0.95, 1.2 } } do
		local heap = part(
			model,
			"PopcornHeap",
			Vector3.new(bump[3], bump[3], bump[3]),
			at * CFrame.new(bump[1], bump[2] + 0.2, 0),
			COLORS.popcorn
		)
		round(heap, Enum.PartType.Ball)
	end
	glass(
		part(model, "PopcornGlass", Vector3.new(2.2, 1.9, 1.5), at * CFrame.new(0, 1.7, 0), COLORS.glass),
		0.7
	)
	local name =
		part(model, "PopcornName", Vector3.new(1.9, 0.44, 0.06), at * CFrame.new(0, 2.92, -0.93), COLORS.face)
	words(screenGui(name, Enum.NormalId.Front, 60), "Title", "POPCORN", COLORS.velvet, 0.04, 0.92)
end

local function snackSign(model: Model, theme: Theme)
	local sign = board(model, "Sign", Vector3.new(4.2, 1.25, 0.02), Vector3.new(-1.42, 7.66, 1.97))
	words(screenGui(sign, Enum.NormalId.Front, 50), "Title", theme.title or "SNACKS", theme.words, 0, 1)
end

local function snackParts(model: Model)
	showCounter(model, COLORS.velvet)
	part(model, "Top", Vector3.new(8.4, 0.3, 2.35), Vector3.new(0, 3.37, -2.07), COLORS.marble)
	part(model, "Kick", Vector3.new(8.1, 0.4, 1.95), Vector3.new(0, 0.2, -2.07), COLORS.plum)
	part(model, "Band", Vector3.new(8.15, 0.2, 2), Vector3.new(0, 2.95, -2.07), COLORS.gold)
	for _, x in { -3.4, -2.4, -1.4 } do
		part(model, "Stripe", Vector3.new(0.5, 2.4, 0.1), Vector3.new(x, 1.65, -3.03), COLORS.white)
	end
	part(model, "CandyFrame", Vector3.new(3.6, 2, 0.12), Vector3.new(1.15, 1.75, -3.03), COLORS.gold)
	glow(part(model, "CandyCase", Vector3.new(3.2, 1.6, 0.14), Vector3.new(1.15, 1.75, -3.05), COLORS.warm))
	paint(part(model, "BackBar", Vector3.new(7.6, 2.95, 1.6), Vector3.new(0, 1.47, 2.1), COLORS.velvet))
	part(model, "BackTop", Vector3.new(7.8, 0.26, 1.75), Vector3.new(0, 3.07, 2.08), COLORS.marble)
	part(model, "Wall", Vector3.new(7.7, 7, 0.24), Vector3.new(0, 3.5, 2.86), COLORS.cream)
	-- The awning: eight boards that slope down to the front.
	for index = 1, 8 do
		local slope = CFrame.new(1.45 - index * 0.6375, 6.48, 1.87) * CFrame.Angles(math.rad(-21), 0, 0)
		local stripe = part(model, "Awning", Vector3.new(0.64, 0.1, 1.95), slope, COLORS.white)
		if index % 2 == 1 then
			stripe.Color = COLORS.velvet
			paint(stripe)
		end
	end
	paint(part(model, "SignBack", Vector3.new(5.2, 1.9, 0.44), Vector3.new(-1.42, 7.7, 2.36), COLORS.velvet))
	part(model, "SignRim", Vector3.new(5, 1.7, 0.1), Vector3.new(-1.42, 7.7, 2.1), COLORS.gold)
	glow(part(model, "Face", Vector3.new(4.5, 1.25, 0.06), Vector3.new(-1.42, 7.7, 2.03), COLORS.face))
	bulbs(
		glow(part(model, "BulbsA", Vector3.new(4.8, 0.16, 0.14), Vector3.new(-1.42, 8.45, 2.03), COLORS.bulb)),
		0
	)
	bulbs(
		glow(part(model, "BulbsB", Vector3.new(4.8, 0.16, 0.14), Vector3.new(-1.42, 6.95, 2.03), COLORS.bulb)),
		1
	)
	popcornParts(model, COLORS.red)
	-- The bucket on top of the popcorn machine.
	local bucket = part(model, "Bucket", Vector3.new(1.9, 1.7, 1.7), Vector3.zero, COLORS.white)
	round(bucket, Enum.PartType.Cylinder).CFrame = CFrame.new(2.52, 7.35, 1.98)
		* CFrame.Angles(0, 0, math.rad(90))
	round(
		part(model, "BucketHeap", Vector3.new(1.9, 1.9, 1.9), Vector3.new(2.52, 8.5, 1.98), COLORS.popcorn),
		Enum.PartType.Ball
	)
end

-- THE GRAND ENTRANCE: 32 x 2 studs, 24 of them open ----------------------------------

local function frontFrame(model: Model)
	for _, x in { -14, 14 } do
		block(model, "Block", Vector3.new(4, 15.4, 2), Vector3.new(x, 7.7, 0))
	end
	local name = board(model, "NameBoard", Vector3.new(21, 2.5, 0.02), Vector3.new(0, 11.6, -5.51))
	local gui = screenGui(name, Enum.NormalId.Front, 30)
	words(gui, "Name", "", COLORS.velvet, 0.02, 0.58)
	words(gui, "Film", "", COLORS.ink, 0.64, 0.32)
	CollectionService:AddTag(name, BoothModels.FRONT_TAG)
	for index, x in { 14, -14 } do
		local poster = board(model, `Poster{index}`, Vector3.new(2.9, 5.1, 0.02), Vector3.new(x, 6.15, -1.66))
		local art = screenGui(poster, Enum.NormalId.Front, 40)
		art.MaxDistance = 140
		local paper = Instance.new("Frame")
		paper.Name = "Paper"
		paper.Size = UDim2.fromScale(1, 1)
		paper.BackgroundColor3 = COLORS.white
		paper.BorderSizePixel = 0
		paper.Parent = art
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(COLORS.velvet, COLORS.plum)
		gradient.Parent = paper
		-- Narrower than the paper: the case's bulbs stand in front of its edge.
		for _, label in
			{
				words(
					paper,
					"When",
					if index == 1 then "NOW SHOWING" else "COMING UP",
					COLORS.butter,
					0.06,
					0.1
				),
				words(paper, "Title", "", COLORS.white, 0.24, 0.44),
				words(paper, "Tagline", "", COLORS.white, 0.74, 0.18),
			}
		do
			label.Size = UDim2.new(UDim.new(0.8, 0), label.Size.Y)
			label.TextWrapped = true
		end
	end
end

local function frontParts(model: Model)
	for _, x in { -14, 14 } do
		paint(part(model, "Tower", Vector3.new(3.8, 14.8, 2.4), Vector3.new(x, 7.7, -0.3), COLORS.velvet))
		part(model, "Foot", Vector3.new(4.1, 0.9, 2.75), Vector3.new(x, 0.45, -0.3), COLORS.plum)
		for _, y in { 0.98, 3.06, 9.24, 15.3 } do
			part(model, "Band", Vector3.new(4.12, 0.26, 2.72), Vector3.new(x, y, -0.3), COLORS.gold)
		end
		part(model, "Case", Vector3.new(3.5, 5.7, 0.2), Vector3.new(x, 6.15, -1.55), COLORS.gold)
		round(
			part(model, "Ball", Vector3.new(1.8, 1.8, 1.8), Vector3.new(x, 16.3, -0.3), COLORS.gold),
			Enum.PartType.Ball
		)
	end
	paint(part(model, "Canopy", Vector3.new(23, 3.6, 4.4), Vector3.new(0, 11.6, -3.2), COLORS.velvet))
	paint(part(model, "Canopy", Vector3.new(32.6, 3.6, 1.4), Vector3.new(0, 11.6, -1.6), COLORS.velvet))
	paint(part(model, "Beam", Vector3.new(24, 4, 1.7), Vector3.new(0, 11.7, 0.05), COLORS.velvet))
	for index, y in { 9.9, 13.3 } do
		part(model, "Rim", Vector3.new(23.4, 0.42, 4.6), Vector3.new(0, y, -3.3), COLORS.gold)
		part(model, "Rim", Vector3.new(33, 0.42, 1.6), Vector3.new(0, y, -1.65), COLORS.gold)
		bulbs(
			glow(part(model, "Bulbs", Vector3.new(23, 0.2, 0.2), Vector3.new(0, y, -5.62), COLORS.bulb)),
			index - 1
		)
	end
	glow(part(model, "Face", Vector3.new(22, 2.6, 0.12), Vector3.new(0, 11.6, -5.42), COLORS.face))
	paint(part(model, "Fin", Vector3.new(4.4, 9.4, 1.5), Vector3.new(0, 18.1, -3.3), COLORS.velvet))
	paint(part(model, "Fin", Vector3.new(2.6, 2.2, 1.5), Vector3.new(0, 23.9, -3.3), COLORS.velvet))
	local letters =
		part(model, "FinFace", Vector3.new(3.2, 8.6, 0.1), Vector3.new(0, 18, -4.1), COLORS.velvetDark)
	words(screenGui(letters, Enum.NormalId.Front, 30), "Title", "C\nI\nN\nE\nM\nA", COLORS.butter, 0.02, 0.96)
end

-- PUBLIC ----------------------------------------------------------------------

-- Draws the item into `model`: in meshes when `meshes` holds every piece of
-- its sheet (they become the model's), else from parts (only the three items
-- themselves: BuildItems draws the styles).
function BoothModels.draw(model: Model, itemId: string, meshes: Meshes?)
	local theme = THEMES[itemId]
	local wear = BoothMeshes.items[itemId]
	assert(theme and wear, `BoothModels has no "{itemId}"`)
	local parts: (Model) -> ()
	if wear.sheet == "ticket_booth" then
		ticketFrame(model, theme)
		parts = ticketParts
	elseif wear.sheet == "snack_bar" then
		snackFrame(model, 9.75)
		snackSign(model, theme)
		parts = snackParts
	else
		frontFrame(model)
		parts = frontParts
	end
	if meshes then
		addMeshes(model, theme, wear, meshes)
		if theme.tubes then
			addTubes(model, theme.tubes, if wear.sheet == "ticket_booth" then -2 else -3)
		end
	else
		parts(model)
	end
	local counter, drawer = model:FindFirstChild("Counter"), model:FindFirstChild("Drawer")
	if counter and counter:IsA("BasePart") and drawer and drawer:IsA("BasePart") then
		drawer:SetAttribute(BoothModels.REST, counter.CFrame:ToObjectSpace(drawer.CFrame))
		drawer:SetAttribute(BoothModels.SLIDE, REGISTER.LookVector * DRAWER_OUT)
	end
end

-- For a style of snack bar drawn from parts (BuildItems' candy stand, diner
-- and neon bar): the counters, the machines' places and the popcorn machine,
-- for its own shapes to stand round. `top`: its highest point.
function BoothModels.snackStyle(model: Model, color: Color3, machine: Color3, top: number)
	snackFrame(model, top)
	showCounter(model, color)
	paint(part(model, "BackBar", Vector3.new(7.8, 3.2, 1.7), Vector3.new(0, 1.6, 2.1), color))
	popcornParts(model, machine)
end

return BoothModels
