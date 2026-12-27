--!strict
-- Build: build mode on the server (Decisions D-016, D-017, D-022, D-027,
-- D-030, D-031). Players place, move, paint and sell the items in
-- BuildCatalog on land they own, lay a whole line or floor area in one go,
-- swap wall pieces (a Doorway into a Wall) and undo their last actions.
-- The cinema they build is saved (profile.layout, save format v3) and drawn
-- in the plot's "Layout" folder (models from BuildItems). A new player gets
-- the starter cinema; the counters and screens can be moved, never sold.
--
-- The rules are BuildGrid (pure, unit tested). The client runs the same
-- rules to tint its preview, but that is only a hint: this module checks
-- every request again and decides. Contract: docs/05-UI.md section 9.
--
-- SERVER-AUTHORITATIVE: each request is checked for its types, the rate,
-- the player's plot and save, the item's limits, the spot and the cash,
-- in that order, before anything changes. The answer goes back on
-- BuildResult with one reason code (BuildCatalog.Reasons).
--
-- Floors (docs/16-FLOORS.md, D-037, D-044): an item can stand on a level
-- above the ground or in the basement. In the basement that is on the tiles
-- dug there (Land); above the ground, on the floor the player laid there
-- (profile.floorAreas, FloorAreas), which needs the tile bought (unlocked)
-- and something below to hold it (FloorSupport). Each level is drawn
-- `settings.levelHeight` studs over the one below; its floor is slab parts
-- in the plot's "Floors" folder, open over each stair, and the folder's
-- "Areas" attribute tells clients where the floor is laid.
--
-- Other systems read the result through the API at the bottom:
-- BoxOffice (seats bring guests, how long the line can be), Shows (each
-- seat and screen, by id), GuestNpcs (where each line stands, where each
-- seat is, the way around what is built) and Cleaning (where the trash goes).
--
-- The way in (D-049, docs/22-BUILDING-PASS.md): guests step onto the plot
-- in front of the way into the cinema the player built, not at one fixed
-- square. After each change, Build.doors works out the front row's square
-- with the shortest walk to the ticket line (and from the seats, for the
-- way out) and aims the street's ways at it (Logic/GuestEntry).
--
-- Star Paint (D-059, docs/26-GAMEPASSES.md): its four finishes go on only
-- with the pass (paletteFor, checked on each paint and placement; a paint
-- request answers NeedsPass). Paint already on an item stays as it is.
--
-- Awards (D-093, docs/24-GOALS.md): the golden statues late goals win. One
-- can be placed only once its goal is done (lockedAward, checked on every
-- placement: NeedsGoal), free, and removed for $0 as often as you like.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BasementPit = require(Logic:WaitForChild("BasementPit"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local BuildPaint = require(Logic:WaitForChild("BuildPaint"))
local FloorAreas = require(Logic:WaitForChild("FloorAreas"))
local FloorSupport = require(Logic:WaitForChild("FloorSupport"))
local GuestPath = require(Logic:WaitForChild("GuestPath"))
local GuestEntry = require(Logic:WaitForChild("GuestEntry"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))
local PayoutText = require(Logic:WaitForChild("PayoutText"))
local BuildJournal = require(Logic:WaitForChild("BuildJournal"))
local GoalChain = require(Logic:WaitForChild("GoalChain"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Plots = require(Systems:WaitForChild("Plots"))
local Land = require(Systems:WaitForChild("Land"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Passes = require(Systems:WaitForChild("Passes"))
local BuildItems = require(Shared:WaitForChild("BuildItems"))
local FilmPoster = require(Shared:WaitForChild("FilmPoster"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

type Placement = BuildGrid.Placement
type Profile = ProfileSchema.Profile

local FOLDER_NAME = "Layout" -- reserved: the code owns this folder inside each plot
local FLOORS_FOLDER_NAME = "Floors" -- reserved too: the slabs of the floors laid above the ground
local SLAB_THICKNESS = BuildCatalog.settings.slabThickness -- studs: the bottom of a level's 16 (docs/16-FLOORS.md)
local SLAB_COLOR = Color3.fromRGB(91, 93, 105) -- the colour of owned land (Land)
-- Paint on a laid floor (the Paint tab, D-044) is a thin layer on the
-- slab's top, so the ceiling under it keeps the slab's own look. Walked
-- through, not on: feet and items stand on the slab, under a carpet's 0.1.
local PAINT_LAYER = 0.04
local BASEMENT_FOLDER_NAME = "Basement" -- reserved too: the pit under the plot (slice F4)
local PIT_COLOR = Color3.fromRGB(128, 122, 116) -- bare concrete: the pit's walls and floor, and earth not dug
-- A point up to this far under a level's floor still counts as on that level.
local LEVEL_SLACK = 2
local REQUEST_COOLDOWN_SECONDS = 0.1
local MAX_PLACED_ID = 1e6 -- placed ids only grow; a save past this is broken
local COUNTER_TAGS = { "TicketCounter", "SnackCounter" }
local TICKET_TAG = COUNTER_TAGS[1] -- guests come in by the square nearest its line (D-049)

local settings = BuildCatalog.settings
local tools = BuildCatalog.tools -- drags, swaps and undo (D-031)
local Reasons = BuildCatalog.Reasons
-- Every colour and finish there is (D-030): paint ids are checked against these.
local palette: BuildPaint.Palette = { colors = BuildCatalog.colorById, finishes = BuildCatalog.finishById }

-- The paint `player` may put on now (D-059): Star Paint's finishes only
-- with its pass. Paint already on an item stays whatever happens (cleanPaint).
local function paletteFor(player: Player): BuildPaint.Palette
	return BuildPaint.unlocked(palette, function(pass: string): boolean
		return Passes.has(player, pass)
	end)
end

-- Keeps a saved item's paint when the palette still knows it (BuildGrid.sanitize).
local function cleanPaint(color: unknown, finish: unknown): (string?, string?)
	local paint = BuildPaint.clean(palette, color, finish)
	return paint.color, paint.finish
end
local params =
	BuildGrid.paramsFor(Config.Land.cols, Config.Land.rows, Config.Land.tileSize, settings.cellSize)
-- The pit a basement is dug in (docs/16-FLOORS.md slice F4). The land
-- tiles lie on the island's grass, so the grass is a tile's thickness
-- under the ground floor.
local PIT: BasementPit.Sizes = {
	width = Config.Land.cols * Config.Land.tileSize,
	depth = Config.Land.rows * Config.Land.tileSize,
	tileSize = Config.Land.tileSize,
	levelHeight = settings.levelHeight,
	slabThickness = SLAB_THICKNESS,
	tileThickness = Land.TILE_HEIGHT,
	islandTop = -Land.TILE_HEIGHT,
}

-- BuildGrid only needs the shape of each item: list the catalog in its type.
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end

-- Items every cinema keeps (the counters and the first screen), in catalog
-- order: one of each kind, its plain style (D-043: any style counts).
local REQUIRED_IDS: { string } = {}
for _, def in BuildCatalog.items do
	if def.required and (def.styleOf == nil or def.styleOf == def.id) then
		table.insert(REQUIRED_IDS, def.id)
	end
end

-- A seat in the world, by an id that stays the same when its item moves
-- ("placedId:n", the n-th seat of the item): on the cushion, facing the
-- way a guest sits, on its floor (`level`, 0 = the ground).
export type SeatPlace = { id: string, cframe: CFrame, level: number }

-- A screen in the world, by its placed id: in the middle of its floor,
-- facing out of its picture, with the seats it shows a film to, on its
-- floor (`level`, 0 = the ground).
export type ScreenPlace = { id: number, cframe: CFrame, audience: number, level: number }

-- Where guests step onto the plot from the street and off it again, and
-- the street's ways to and from those squares (D-049): world positions.
-- On the front row of cells, in front of the way into the cinema.
export type Doors = {
	entrance: Vector3,
	exit: Vector3,
	waysIn: { { Vector3 } }, -- each ends on the sidewalk in front of the entrance
	waysOut: { { Vector3 } }, -- each starts on the sidewalk in front of the exit
	extraSeconds: number, -- how much longer the ways in take than the street's own (BoxOffice waits that much more)
	-- Nothing guests need (the ticket line, a seat) can be walked to from the
	-- front row: entrance and exit are the plot's own squares, and every
	-- line and seat counts as out of reach (findUnreachable).
	shut: boolean,
}

-- The plot's own markers (Greybox): the squares guests used before D-049,
-- now where the street's ways were made to end and start. Read once.
type Street = {
	entrance: Vector3?,
	exit: Vector3?,
	ins: { { Vector3 } },
	outs: { { Vector3 } },
	reach: number, -- studs from the plot's middle along the street that its ways go (its sidewalk)
}

type PlotState = {
	owner: Player,
	plot: Model,
	base: BasePart, -- the plot's reference part: its top is the floor
	folder: Folder,
	models: { [number]: Model }, -- by placedId
	reserved: { [number]: boolean }, -- cells kept clear around the plot's markers
	lines: { [string]: { Vector3 } }, -- counter tag -> line spots in the world, spot 1 at the counter
	lineItems: { [string]: number }, -- counter tag -> placed id of the counter whose line it is
	lineRoom: { [string]: number }, -- counter tag -> guests the line holds before it runs into something
	seats: { CFrame }, -- every seat in the world: on the cushion, facing the way a guest sits
	seatPlaces: { SeatPlace }, -- the same seats with their ids, in layout order
	seatById: { [string]: CFrame },
	screens: { ScreenPlace }, -- in the order they were placed
	upper: BuildGrid.Upper, -- the floor tiles bought over and under the ground (Land), and the floor laid upstairs
	occupancy: BuildGrid.Occupancy?, -- what the layout fills, as of the last recompute (walls that meet: D-049)
	areas: { FloorAreas.Area }, -- the floor laid upstairs (D-044), saved as profile.floorAreas
	floors: GuestPath.Floors, -- each level's cells guests walk around, and the stairs between them (Build.route)
	stairs: { LevelRect }, -- each stair's cells: a guest there is on its ramp
	slabFolder: Folder,
	slabs: { [string]: BasePart }, -- slab key ("level:x0:z0:x1:z1") -> its part (level 0: the ground round a hole)
	pit: Folder?, -- the basement's pit, while the basement is open (slice F4)
	earth: { [string]: BasePart }, -- earth not dug, "col0:row0:col1:row1" -> its block
	unreachable: number, -- seats, line starts and the exit guests cannot walk to
	street: Street,
	doors: Doors?, -- nil on a plot with no GuestEntrance and GuestExit markers
}

-- Cells on one level: a stair's (on the level it stands on), a slab's.
type LevelRect = { level: number, rect: BuildGrid.Rect }

-- A slab part to draw: its cells, and upstairs the paint of its area.
-- A part of the floors: a slab, or (`layer`) the paint on a laid one.
type SlabPiece = { level: number, rect: BuildGrid.Rect, color: string?, finish: string?, layer: boolean? }

-- A request that passed the checks every request shares.
type Request = {
	id: number,
	state: PlotState,
	profile: Profile,
}

local Build = {}

-- Placed items are in this collision group (GuestNpcs lets guests walk through it).
Build.COLLISION_GROUP = BuildItems.COLLISION_GROUP
-- A guest walks to this far behind a seat, then sits down (GuestNpcs).
Build.SEAT_APPROACH_STUDS = 2.5
-- Studs from one floor to the next (docs/16-FLOORS.md; Build.levelAt).
Build.LEVEL_HEIGHT = BuildCatalog.settings.levelHeight

local states: { [Player]: PlotState } = {}
local journals: { [Player]: BuildJournal.Journal } = {} -- build actions UNDO can take back (D-031), in memory only
local limiter = RateLimiter.new(REQUEST_COOLDOWN_SECONDS)
local changedCallbacks: { (Player) -> () } = {}
local NO_SPOTS: { Vector3 } = {} -- never written to
local NO_SEAT_PLACES: { SeatPlace } = {}
local NO_SCREENS: { ScreenPlace } = {}

-- WORLD POSITIONS ------------------------------------------------------------

local function baseOf(plot: Model): BasePart?
	if plot.PrimaryPart then
		return plot.PrimaryPart
	end
	local base = plot:FindFirstChild("Base")
	return if base and base:IsA("BasePart") then base else nil
end

-- A point `height` studs above the floor, (x, z) studs from the plot's centre.
local function onFloor(state: PlotState, x: number, height: number, z: number): CFrame
	return state.base.CFrame * CFrame.new(x, state.base.Size.Y / 2 + height, z)
end

-- The build-grid cell under a world position on this plot (can be off it).
local function cellOf(state: PlotState, position: Vector3): GuestPath.Cell
	local spot = state.base.CFrame:PointToObjectSpace(position)
	local x, z = BuildGrid.cellAt(params, spot.X, spot.Z)
	return { x = x, z = z }
end

-- How far a level's floor is over the ground's, in studs (docs/16-FLOORS.md).
local function lift(level: number): number
	return level * settings.levelHeight
end

-- The level a world position is on, from its height over the ground floor.
local function levelAt(state: PlotState, position: Vector3): number
	local height = state.base.CFrame:PointToObjectSpace(position).Y - state.base.Size.Y / 2
	return math.clamp(
		(height + LEVEL_SLACK) // settings.levelHeight,
		state.upper.bottom or 0,
		state.upper.top
	)
end

-- The level and cell of a world position, for guests' walks (GuestPath).
local function spotOf(state: PlotState, position: Vector3): GuestPath.Spot
	local cell = cellOf(state, position)
	return { level = levelAt(state, position), x = cell.x, z = cell.z }
end

-- The same quarter turns as BuildGrid.rotate.
local function turn(rotation: number): CFrame
	return CFrame.Angles(0, rotation * math.pi / 2, 0)
end

-- Where an item stands: on its level's floor, raised (or lowered) as far
-- as the player set it (`placement.lift`, D-049).
local function itemCFrame(state: PlotState, def: BuildCatalog.ItemDef, placement: Placement): CFrame
	local x, z = BuildGrid.centreStuds(params, def, placement)
	local height = lift(BuildGrid.levelOf(placement)) + BuildGrid.liftOf(placement)
	return onFloor(state, x, height, z) * turn(placement.rotation)
end

-- Cells kept clear around the plot's markers in settings.clearMarkers (the
-- owner spawn; D-049 freed the guests' old squares: Build.doors).
local function reservedCells(plot: Model, base: BasePart): { [number]: boolean }
	local reserved: { [number]: boolean } = {}
	for _, name in settings.clearMarkers do
		local marker = Plots.marker(plot, name)
		if marker then
			local spot = base.CFrame:PointToObjectSpace(marker.Position)
			local x, z = BuildGrid.cellAt(params, spot.X, spot.Z)
			BuildGrid.reserveAround(params, reserved, x, z, settings.keepClear)
		end
	end
	return reserved
end

-- Land tiles the player owns, start tiles included (only real tiles count).
local function ownedTileCount(owned: LandGrid.Owned): number
	local count = 0
	for row = 1, Config.Land.rows do
		for col = 1, Config.Land.cols do
			if owned[LandGrid.key(col, row)] then
				count += 1
			end
		end
	end
	return count
end

local function contextFor(state: PlotState, layout: { Placement }, owned: LandGrid.Owned): BuildGrid.Context
	return {
		owned = owned,
		occupancy = BuildGrid.occupancy(params, catalog, layout),
		reserved = state.reserved,
		upper = state.upper,
	}
end

-- The floor tiles a player bought over and under the ground, and the
-- floor laid upstairs (`areas`, D-044), as the rules read them.
local function upperFor(player: Player, areas: { FloorAreas.Area }): BuildGrid.Upper
	return {
		land = Land.floorTiles(player),
		top = settings.topLevel,
		bottom = settings.bottomLevel,
		laid = BuildGrid.laidCells(params, areas),
	}
end

-- The highest and lowest levels with a floor tile bought on them (0, 0: the
-- ground only).
local function floorSpan(upper: BuildGrid.Upper): (number, number)
	local highest, lowest = 0, 0
	for key in upper.land do
		local _, _, level = LandGrid.parseFloorKey(key)
		if level then
			highest = math.max(highest, level)
			lowest = math.min(lowest, level)
		end
	end
	return math.min(highest, upper.top), math.max(lowest, upper.bottom or 0)
end

-- MODELS ---------------------------------------------------------------------

local function setAttributes(model: Model, placement: Placement)
	model:SetAttribute("ItemId", placement.itemId)
	model:SetAttribute("PlacedId", placement.placedId)
	model:SetAttribute("GridX", placement.x)
	model:SetAttribute("GridZ", placement.z)
	model:SetAttribute("Rotation", placement.rotation)
	model:SetAttribute("Level", placement.level) -- nil on the ground (docs/16-FLOORS.md)
	model:SetAttribute("Lift", placement.lift) -- studs raised (D-049); nil where it stands
	model:SetAttribute("Tall", placement.tall) -- a wall piece's height (D-053); nil = its own
	model:SetAttribute("Gift", placement.gift) -- a starter piece: sells for $0 (D-056); nil = bought
	-- Its paint (D-030), for build mode's Paint tab; nil = its own look.
	model:SetAttribute("Color", placement.color)
	model:SetAttribute("Finish", placement.finish)
end

-- How tall a wall that reaches the ceiling is drawn where it stands: the
-- room's height where a floor is over it (slice F3), up to the level above
-- where a wall piece stands on it there (D-049), as tall as the player
-- made it in the open, nil for its own height; on top of another wall,
-- from there up (D-053), never shorter than its model draws right.
local function ceilingFor(state: PlotState, def: BuildCatalog.ItemDef, placement: Placement): number?
	if not def.toCeiling then
		return nil
	end
	local reach = BuildGrid.wallReach(params, state.upper, state.occupancy, def, placement)
	local level = BuildGrid.levelOf(placement)
	return BuildCatalog.wallHeight(level, reach, BuildGrid.liftOf(placement), placement.tall, def.tallMin)
end

local function addModel(state: PlotState, placement: Placement)
	local def = BuildCatalog.byId[placement.itemId]
	if def == nil then
		return
	end
	local model =
		BuildItems.create(def, placement.color, placement.finish, false, ceilingFor(state, def, placement))
	model.Name = `{def.id}_{placement.placedId}`
	setAttributes(model, placement)
	FilmPoster.number(model, placement.placedId) -- a wall's poster: a film for each number (D-102)
	model:PivotTo(itemCFrame(state, def, placement))
	model.Parent = state.folder
	state.models[placement.placedId] = model
end

local function moveModel(state: PlotState, placement: Placement)
	local model: Model? = state.models[placement.placedId]
	local def = BuildCatalog.byId[placement.itemId]
	if model == nil or def == nil then
		addModel(state, placement)
		return
	end
	setAttributes(model, placement)
	model:PivotTo(itemCFrame(state, def, placement))
end

local function removeModel(state: PlotState, placedId: number)
	local model = state.models[placedId]
	if model then
		model:Destroy()
		state.models[placedId] = nil
	end
end

-- Draws again each wall whose ceiling changed: a floor bought over it, or
-- the wall moved under one or out from under one (slice F3), or a wall
-- piece put on it or taken off it upstairs (D-049).
local function fitWalls(state: PlotState, layout: { Placement })
	for _, placement in layout do
		local def = BuildCatalog.byId[placement.itemId]
		local model = state.models[placement.placedId]
		if
			def
			and def.toCeiling
			and model
			and model:GetAttribute(BuildItems.CEILING) ~= ceilingFor(state, def, placement)
		then
			removeModel(state, placement.placedId)
			addModel(state, placement)
		end
	end
end

local function clearModels(state: PlotState)
	for _, model in state.models do
		model:Destroy()
	end
	table.clear(state.models)
end

-- FLOORS (docs/16-FLOORS.md) ----------------------------------------------------

-- Draws the floors: upstairs, one slab part per piece of each rectangle of
-- floor laid there (D-044), with a thin layer of its area's paint on top
-- when it has some; in the basement, per rectangle of BuildGrid.slabRects
-- (a tile, or its pieces round a stairwell).
-- Parts that stay the same are kept, and new ones are made before old ones
-- go, so nobody standing on a floor drops through it while it is redrawn
-- (paint changes only the layer).
-- Shows a land tile, or hides it where basement stairs open the ground
-- (its pieces round the hole are slabs then). A tile over a dug basement
-- casts no shadow, so the basement stays light, as under a slab.
local function setTile(tile: BasePart, open: boolean, dugUnder: boolean)
	local transparency = if open then 1 else 0
	if tile.Transparency ~= transparency then
		tile.Transparency = transparency
	end
	tile.CanCollide = not open
	tile.CanQuery = not open
	tile.CastShadow = not open and not dugUnder
end

-- Every land tile as the ground floor needs it: whole, or open over
-- basement stairs (`opened`, by tile key). Empty `opened` and no `upper`
-- put every tile back as Land drew it (the plot is let go).
local function setGround(plot: Model, opened: { [string]: { BuildGrid.Rect } }, upper: BuildGrid.Upper?)
	local land = plot:FindFirstChild("Land")
	if land == nil then
		return -- Land lays the tiles; this runs again on its next change
	end
	for _, tile in land:GetChildren() do
		local col, row = tile:GetAttribute("Col"), tile:GetAttribute("Row")
		if tile:IsA("BasePart") and type(col) == "number" and type(row) == "number" then
			local dug = upper ~= nil and upper.land[LandGrid.floorKey(col, row, -1)] == true
			setTile(tile, opened[LandGrid.key(col, row)] ~= nil, dug)
		end
	end
end

local function drawSlabs(state: PlotState, occupancy: BuildGrid.Occupancy)
	local wanted: { [string]: SlabPiece } = {}
	for _, level in LandGrid.floorLevels(state.upper.top, state.upper.bottom) do
		if level < 0 then
			for _, rect in BuildGrid.slabRects(params, state.upper, occupancy, level) do
				wanted[`{level}:{rect.x0}:{rect.z0}:{rect.x1}:{rect.z1}`] = { level = level, rect = rect }
			end
		end
	end
	for _, area in state.areas do
		local painted = area.color ~= nil or area.finish ~= nil
		for _, laid in area.rects do
			for _, rect in BuildGrid.slabPieces(params, laid, occupancy, area.level) do
				local at = `{area.level}:{rect.x0}:{rect.z0}:{rect.x1}:{rect.z1}`
				wanted[at] = { level = area.level, rect = rect }
				if painted then
					wanted[`{at}:paint:{area.color or ""}:{area.finish or ""}`] = {
						level = area.level,
						rect = rect,
						color = area.color,
						finish = area.finish,
						layer = true,
					}
				end
			end
		end
	end
	-- The ground over basement stairs (slice F4): the land tile gives way to
	-- pieces round the hole, a tile thick.
	local opened = BuildGrid.groundPieces(params, occupancy)
	for _, pieces in opened do
		for _, rect in pieces do
			wanted[`0:{rect.x0}:{rect.z0}:{rect.x1}:{rect.z1}`] = { level = 0, rect = rect }
		end
	end
	setGround(state.plot, opened, state.upper)
	local size = params.cellSize
	for key, piece in wanted do
		if state.slabs[key] then
			continue
		end
		local rect = piece.rect
		local slab = Instance.new("Part")
		-- Level 1 is "Floor 2" to players, level -1 the basement, level 0 the
		-- ground round basement stairs (as thin as the land tile it stands for).
		slab.Name = if piece.layer
			then "FloorPaint"
			elseif piece.level < 0 then "Basement"
			elseif piece.level == 0 then "Ground"
			else `Floor{piece.level + 1}`
		local thickness = if piece.layer
			then PAINT_LAYER
			elseif piece.level == 0 then Land.TILE_HEIGHT
			else SLAB_THICKNESS
		slab.Size = Vector3.new((rect.x1 - rect.x0) * size, thickness, (rect.z1 - rect.z0) * size)
		-- A slab's top is the level's floor, and paint lies on it
		-- (plot-local studs from the plot's centre).
		local x = ((rect.x0 + rect.x1) / 2 - params.cols / 2) * size
		local z = ((rect.z0 + rect.z1) / 2 - params.rows / 2) * size
		local y = if piece.layer then lift(piece.level) + thickness / 2 else lift(piece.level) - thickness / 2
		slab.CFrame = onFloor(state, x, y, z)
		slab.Anchored = true
		slab.CanTouch = false
		slab.CastShadow = false -- the floor below stays light
		if piece.layer then
			slab.CanCollide = false -- feet, items and guests stand on the slab
			PaintLook.floor(slab, piece.color, piece.finish, SLAB_COLOR)
		else
			slab.Material = Enum.Material.SmoothPlastic
			slab.Color = SLAB_COLOR -- the ceiling under it too: paint is on top
		end
		slab.TopSurface = Enum.SurfaceType.Smooth
		slab.BottomSurface = Enum.SurfaceType.Smooth
		-- The default collision group: guests, staff and players all stand on it.
		slab:SetAttribute("Level", piece.level)
		slab.Parent = state.slabFolder
		state.slabs[key] = slab
	end
	for key, slab in state.slabs do
		if wanted[key] == nil then
			slab:Destroy()
			state.slabs[key] = nil
		end
	end
end

-- One part of the basement's pit (slice F4), in bare concrete.
local function pitPart(state: PlotState, folder: Folder, piece: BasementPit.Box): BasePart
	local part = Instance.new("Part")
	part.Name = piece.name
	part.Size = Vector3.new(piece.sx, piece.sy, piece.sz)
	part.CFrame = onFloor(state, piece.x, piece.y, piece.z)
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.Concrete
	part.Color = PIT_COLOR
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = folder
	return part
end

-- The earth left under the plot: a block over every rectangle of tiles not
-- dug in the basement, up to the land tiles' underside. Blocks that stay
-- the same are kept; digging a tile takes its earth away.
local function drawEarth(state: PlotState)
	local folder = state.pit
	if folder == nil then
		return
	end
	local wanted: { [string]: BasementPit.Box } = {}
	local rects = LandGrid.earthRects(Config.Land, state.upper.land, -1)
	for index, piece in BasementPit.earth(PIT, rects) do
		local r = rects[index]
		wanted[`{r.col0}:{r.row0}:{r.col1}:{r.row1}`] = piece
	end
	for key, block in state.earth do
		if wanted[key] == nil then
			block:Destroy()
			state.earth[key] = nil
		end
	end
	for key, piece in wanted do
		if not state.earth[key] then
			state.earth[key] = pitPart(state, folder, piece)
		end
	end
end

-- THE WAY IN (D-049) ----------------------------------------------------------

-- The plot's markers and the street's ways, read once when the plot is yours.
local function streetOf(plot: Model, base: BasePart): Street
	local entrance = Plots.marker(plot, "GuestEntrance")
	local exit = Plots.marker(plot, "GuestExit")
	local ins = Plots.markerWays(plot, "StreetIn")
	local outs = Plots.markerWays(plot, "StreetOut")
	local reach = 0
	for _, ways in { ins, outs } do
		for _, way in ways do
			for _, position in way do
				reach = math.max(reach, math.abs(base.CFrame:PointToObjectSpace(position).X))
			end
		end
	end
	return {
		entrance = if entrance then entrance.Position else nil,
		exit = if exit then exit.Position else nil,
		ins = ins,
		outs = outs,
		reach = reach,
	}
end

-- Cells on the ground to walk to or from, for `positions` (the ticket
-- line's first spot, the seats): its own cell for each on the ground; for
-- any on another floor, the foot of every stair on the ground.
local function groundCells(
	state: PlotState,
	positions: { Vector3 },
	stairs: { BuildGrid.GuestStair }
): { GuestPath.Cell }
	local cells: { GuestPath.Cell } = {}
	local viaStairs = false
	for _, position in positions do
		if levelAt(state, position) == 0 then
			table.insert(cells, cellOf(state, position))
		else
			viaStairs = true
		end
	end
	if viaStairs then
		for _, stair in stairs do
			if stair.level == 0 then
				table.insert(cells, stair.low)
			elseif stair.level == -1 then
				table.insert(cells, stair.high)
			end
		end
	end
	return cells
end

-- The front row's cell (its x) with the shortest walk from `sources` that
-- is open and on the player's land; between ones as near as each other,
-- the one nearest the plot's own marker. Nil when none can be walked to.
local function frontDoor(
	state: PlotState,
	ground: GuestPath.Grid,
	owned: LandGrid.Owned,
	sources: { GuestPath.Cell },
	marker: Vector3
): number?
	if #sources == 0 then
		return nil
	end
	local candidates: { number } = {}
	local goals: { [number]: boolean } = {} -- the same cells, by index (row 0: the index is x)
	for x = 0, params.cols - 1 do
		local col, row = BuildGrid.tileOf(params, x, 0)
		if owned[LandGrid.key(col, row)] and GuestPath.isOpen(ground, x, 0) then
			table.insert(candidates, x)
			goals[x] = true
		end
	end
	if #candidates == 0 then
		return nil
	end
	local steps = GuestPath.stepsFrom(ground, sources, goals)
	return GuestEntry.pick(steps, params.cols, 0, candidates, cellOf(state, marker).x)
end

-- The middle of the front row's cell `x`, as high as the plot's marker.
local function frontSpot(state: PlotState, x: number, marker: Vector3): Vector3
	local frame = state.base.CFrame
	local studX = (x + 0.5 - params.cols / 2) * params.cellSize
	local studZ = (0.5 - params.rows / 2) * params.cellSize
	-- (One value: PointToWorldSpace returns as many as it is given.)
	return (frame:PointToWorldSpace(Vector3.new(studX, frame:PointToObjectSpace(marker).Y, studZ)))
end

-- The street's ways, made for a marker at plot-local x `fromX`, aimed at a
-- square at `toX` instead (GuestEntry.aimIn or aimOut). Each point keeps
-- the height of the point it came from.
local function aimWays(
	state: PlotState,
	ways: { { Vector3 } },
	fromX: number,
	toX: number,
	aim: (
		way: { GuestEntry.Point },
		fromX: number,
		toX: number,
		reach: number
	) -> { GuestEntry.Point }
): { { Vector3 } }
	local frame = state.base.CFrame
	local aimed: { { Vector3 } } = {}
	for _, way in ways do
		local points: { GuestEntry.Point } = {}
		local heights: { number } = {}
		for _, position in way do
			local spot = frame:PointToObjectSpace(position)
			table.insert(points, { x = spot.X, z = spot.Z })
			table.insert(heights, spot.Y)
		end
		local moved: { Vector3 } = {}
		for index, point in aim(points, fromX, toX, state.street.reach) do
			local height = heights[index] or heights[#heights]
			table.insert(moved, (frame:PointToWorldSpace(Vector3.new(point.x, height, point.z))))
		end
		table.insert(aimed, moved)
	end
	return aimed
end

-- Ways as flat points, to measure them (GuestEntry.extraSeconds).
local function flatWays(ways: { { Vector3 } }): { { GuestEntry.Point } }
	local flat: { { GuestEntry.Point } } = {}
	for _, way in ways do
		local points: { GuestEntry.Point } = {}
		for _, position in way do
			table.insert(points, { x = position.X, z = position.Z })
		end
		table.insert(flat, points)
	end
	return flat
end

-- Where guests step on and off the plot (Doors): the front row's square
-- with the shortest walk to the ticket line, and the one with the shortest
-- walk from the seats, so a cinema with one door uses it both ways. When
-- one can't be walked to, the other; when neither, the plot's own squares
-- (and build mode warns: checkReach).
local function doorsFor(
	state: PlotState,
	ground: GuestPath.Grid,
	owned: LandGrid.Owned,
	stairs: { BuildGrid.GuestStair }
): Doors?
	local street = state.street
	local entranceMarker, exitMarker = street.entrance, street.exit
	if entranceMarker == nil or exitMarker == nil then
		return nil
	end
	local ticket = state.lines[TICKET_TAG]
	local inSources: { GuestPath.Cell } = if ticket and ticket[1]
		then groundCells(state, { ticket[1] }, stairs)
		else {}
	local inX = frontDoor(state, ground, owned, inSources, entranceMarker)
	local approaches: { Vector3 } = {}
	for _, seat in state.seatPlaces do
		table.insert(approaches, seat.cframe.Position - seat.cframe.LookVector * Build.SEAT_APPROACH_STUDS)
	end
	local outSources = groundCells(state, approaches, stairs)
	local outX = frontDoor(state, ground, owned, outSources, exitMarker)
	-- Walled in: the plot's own squares stand in below, and a walk from
	-- them could start on the inside of a wall, so it proves nothing.
	local shut = inX == nil and outX == nil and (#inSources > 0 or #outSources > 0)
	inX, outX = inX or outX, outX or inX
	local frame = state.base.CFrame
	local entrance, waysIn = entranceMarker, street.ins
	if inX and inX ~= cellOf(state, entranceMarker).x then
		entrance = frontSpot(state, inX, entranceMarker)
		local fromX, toX = frame:PointToObjectSpace(entranceMarker).X, frame:PointToObjectSpace(entrance).X
		waysIn = aimWays(state, street.ins, fromX, toX, GuestEntry.aimIn)
	end
	local exit, waysOut = exitMarker, street.outs
	if outX and outX ~= cellOf(state, exitMarker).x then
		exit = frontSpot(state, outX, exitMarker)
		local fromX, toX = frame:PointToObjectSpace(exitMarker).X, frame:PointToObjectSpace(exit).X
		waysOut = aimWays(state, street.outs, fromX, toX, GuestEntry.aimOut)
	end
	return {
		entrance = entrance,
		exit = exit,
		waysIn = waysIn,
		waysOut = waysOut,
		extraSeconds = GuestEntry.extraSeconds(
			flatWays(street.ins),
			flatWays(waysIn),
			Config.GUEST_WALK_SPEED
		),
		shut = shut,
	}
end

-- Works out the lines and seats other systems read. Run after every change
-- to the layout or the land (the line stops where your land ends).
local function recompute(state: PlotState, layout: { Placement })
	local context = contextFor(state, layout, Land.ownedTiles(state.owner))
	local lines: { [string]: { Vector3 } } = {}
	local lineItems: { [string]: number } = {}
	local lineRoom: { [string]: number } = {}
	local seats: { CFrame } = {}
	local seatPlaces: { SeatPlace } = {}
	local seatById: { [string]: CFrame } = {}
	local screens: { ScreenPlace } = {}
	local stairs: { LevelRect } = {}
	-- A walk grid for each level from the lowest floor bought to the highest
	-- (GuestPath).
	local grids: { [number]: GuestPath.Grid } = {}
	local highest, lowest = floorSpan(state.upper)
	for level = lowest, highest do
		grids[level] = {
			cols = params.cols,
			rows = params.rows,
			blocked = BuildGrid.blockedForGuests(
				params,
				catalog,
				layout,
				context.occupancy,
				level,
				state.upper
			),
			doors = BuildGrid.walkways(catalog, layout, level),
		}
	end
	for _, placement in layout do
		local def = BuildCatalog.byId[placement.itemId]
		if def == nil then
			continue
		end
		local up = lift(BuildGrid.levelOf(placement))
		if def.stairs then
			table.insert(
				stairs,
				{ level = BuildGrid.levelOf(placement), rect = BuildGrid.footprint(def, placement) }
			)
		end
		local tag = def.counterTag
		if tag and def.lane then
			local spots = BuildGrid.lineSpots(
				params,
				def,
				placement,
				settings.lineSpots,
				settings.lineSpacing,
				settings.lineGap,
				settings.lineFold
			)
			local world: { Vector3 } = {}
			for _, spot in spots do
				table.insert(world, onFloor(state, spot.x, up, spot.z).Position)
			end
			lines[tag] = world
			lineItems[tag] = placement.placedId
			lineRoom[tag] = BuildGrid.lineRoom(params, context, spots, placement.placedId)
		end
		for index, seat in BuildGrid.seatSpots(params, def, placement) do
			local cframe = onFloor(state, seat.x, up + settings.seatTop, seat.z) * turn(seat.rotation)
			local id = `{placement.placedId}:{index}`
			table.insert(seats, cframe)
			table.insert(seatPlaces, { id = id, cframe = cframe, level = BuildGrid.levelOf(placement) })
			seatById[id] = cframe
		end
		local audience = def.audience
		if audience then
			table.insert(screens, {
				id = placement.placedId,
				cframe = itemCFrame(state, def, placement),
				audience = audience,
				level = BuildGrid.levelOf(placement),
			})
		end
	end
	table.sort(screens, function(a: ScreenPlace, b: ScreenPlace): boolean
		return a.id < b.id -- placed ids only grow: the order screens were placed
	end)
	-- New tables (not cleared old ones), so a list another system holds stays whole.
	state.lines = lines
	state.lineItems = lineItems
	state.lineRoom = lineRoom
	state.seats = seats
	state.seatPlaces = seatPlaces
	state.seatById = seatById
	state.screens = screens
	local walked = BuildGrid.stairsOf(catalog, layout)
	state.floors = GuestPath.floorsOf(grids, walked)
	state.stairs = stairs
	state.occupancy = context.occupancy
	state.doors = doorsFor(state, grids[0], context.owned, walked)
	fitWalls(state, layout)
	drawSlabs(state, context.occupancy)
	drawEarth(state)
end

local function changed(player: Player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- The places guests need (the exit, the start of each line, every seat)
-- that they cannot walk to from the entrance, and the placed items they
-- belong to. Guests still get there (they pass through what is in the way),
-- but it looks broken, so the owner hears about it (D-027; GAME_VISION
-- "Guests").
type Unreachable = {
	seats: number,
	upstairs: number, -- of those seats, how many are on a floor above or under the ground
	lines: number,
	exit: boolean,
	shut: boolean, -- walled in from the street (Doors.shut): every line and seat counts
	items: { [number]: boolean }, -- placed ids: a seat or row with a seat, a counter
}

local function findUnreachable(state: PlotState): Unreachable
	local found: Unreachable = { seats = 0, upstairs = 0, lines = 0, exit = false, shut = false, items = {} }
	local doors = state.doors
	if doors == nil then
		return found
	end
	-- Over every level: a seat upstairs counts when a stair leads to it.
	-- Walled in from the street, nothing is reached (the exit then goes
	-- unmarked: it is the plot's own square, not one the owner chose).
	found.shut = doors.shut
	local reach = if doors.shut
		then nil
		else GuestPath.reachableOver(state.floors, spotOf(state, doors.entrance))
	local function reached(position: Vector3): boolean
		return reach ~= nil and GuestPath.canReachOver(state.floors, reach, spotOf(state, position))
	end
	if not doors.shut and not reached(doors.exit) then
		found.exit = true
	end
	for tag, spots in state.lines do
		if spots[1] and not reached(spots[1]) then
			found.lines += 1
			local placedId = state.lineItems[tag]
			if placedId then
				found.items[placedId] = true
			end
		end
	end
	for _, seat in state.seatPlaces do
		local cframe = seat.cframe
		if not reached(cframe.Position - cframe.LookVector * Build.SEAT_APPROACH_STUDS) then
			found.seats += 1
			if levelAt(state, cframe.Position) ~= 0 then
				found.upstairs += 1
			end
			local placedId = tonumber(string.match(seat.id, "^(%d+):"))
			if placedId then
				found.items[placedId] = true
			end
		end
	end
	return found
end

-- Build mode's warning that stays (docs/05-UI.md 5.7) reads these: counts on
-- the plot, and "Unreachable" on each item guests can't get to. Cosmetic;
-- nil when all is well.
local function markUnreachable(state: PlotState, found: Unreachable?)
	local plot = state.plot
	plot:SetAttribute("UnreachableSeats", if found and found.seats > 0 then found.seats else nil)
	plot:SetAttribute("UnreachableLines", if found and found.lines > 0 then found.lines else nil)
	plot:SetAttribute("UnreachableExit", if found and found.exit then true else nil)
	-- Where the way out is, for build mode to show it (D-049: no fixed square).
	local doors = state.doors
	plot:SetAttribute("GuestExitAt", if found and found.exit and doors then doors.exit else nil)
	for placedId, model in state.models do
		model:SetAttribute("Unreachable", if found and found.items[placedId] then true else nil)
	end
end

-- Tells the owner when guests can no longer walk somewhere they need to,
-- once per change that makes it worse (and once on joining), and marks
-- what they can't reach for build mode.
local function checkReach(state: PlotState)
	local before = state.unreachable
	local found = findUnreachable(state)
	state.unreachable = found.seats + found.lines + (if found.exit then 1 else 0)
	markUnreachable(state, found)
	if state.unreachable > before then
		local count = state.unreachable
		-- Seats on another floor with no way there need stairs, not a door
		-- (docs/16-FLOORS.md). A counter's line or the exit out of reach
		-- means the ground floor is shut, often the way in from the street
		-- (docs/20-GUEST-ARRIVALS.md): that comes first, as nothing upstairs
		-- can be reached through it either.
		local groundShut = found.shut or found.lines > 0 or found.exit
		local fix = if found.upstairs > 0 and not groundShut
			then "Build Stairs to them"
			else "Leave a way in, or build a Doorway"
		Remotes.get("Announce"):FireClient(
			state.owner,
			`Guests can't walk to {count} {if count == 1 then "place" else "places"} in your cinema. {fix}.`,
			"warning"
		)
	end
end

-- REQUESTS -------------------------------------------------------------------

-- What a request did, for build mode's note: an undo (the kind it took
-- back), the floor tool ("floor": cells changed; "room": walls copied up,
-- with `cells` laid or taken up). Cash spent is negative.
type UndoInfo = { kind: string, count: number, cash: number, cells: number? }

local function reply(player: Player, requestId: number, ok: boolean, reason: string?, info: UndoInfo?)
	Remotes.get("BuildResult"):FireClient(player, requestId, ok, reason, info)
end

-- Checks every request shares: an id we can answer, the rate, and a loaded
-- player on their own plot. Returns nil after answering when one fails.
local function begin(player: Player, requestId: unknown): Request?
	if type(requestId) ~= "number" or requestId ~= requestId or requestId % 1 ~= 0 then
		return nil -- a real client always sends a whole number; there is nothing to answer
	end
	if not limiter:allow(player, os.clock()) then
		reply(player, requestId, false, Reasons.RateLimited)
		return nil
	end
	local state = states[player]
	local profile = PlayerData.get(player)
	if state == nil or profile == nil or Plots.getPlot(player) ~= state.plot then
		reply(player, requestId, false, Reasons.NotYourPlot)
		return nil
	end
	return { id = requestId, state = state, profile = profile }
end

-- Finishes a request that changed the layout.
local function commit(player: Player, request: Request, info: UndoInfo?)
	recompute(request.state, request.profile.layout)
	reply(player, request.id, true, nil, info)
	checkReach(request.state)
	changed(player)
end

-- The floor laid upstairs is now `areas`: kept, saved, read by the rules,
-- and shown to every client (the "Areas" attribute of the "Floors" folder).
-- Lists of areas are never changed in place (FloorAreas returns new ones).
local function setAreas(player: Player, state: PlotState, profile: Profile, areas: { FloorAreas.Area })
	state.areas = areas
	profile.floorAreas = FloorAreas.encode(areas)
	state.upper = upperFor(player, areas)
	state.slabFolder:SetAttribute("Areas", FloorAreas.toText(areas))
end

-- Would taking item `goneId` away, and putting `instead` in (a move's or a
-- swap's new placement), leave laid floor upstairs with nothing holding it
-- (D-044)? Sales, moves and swaps ask; undo doesn't, as it only walks back
-- to layouts that held.
local function dropsFloor(
	state: PlotState,
	layout: { Placement },
	goneId: number,
	instead: Placement?
): boolean
	return BuildGrid.dropsFloor(
		params,
		catalog,
		state.upper,
		layout,
		{ [goneId] = true },
		if instead then { instead } else nil,
		function(holds)
			return FloorSupport.held(params.cols, params.rows, holds)
		end
	)
end

-- UNDO (D-031) ----------------------------------------------------------------

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- Tells build mode until when UNDO works (server time; 0 = nothing to undo).
local function publishUndo(player: Player)
	local journal = journals[player]
	player:SetAttribute("UndoUntil", if journal then BuildJournal.expiresAt(journal) else 0)
end

-- Remembers a build action that went through, so UNDO can take it back.
local function record(
	player: Player,
	kind: string,
	before: { Placement },
	after: { Placement },
	paid: { number },
	cash: number,
	floors: { FloorAreas.Area }? -- "floor", or "paint" that painted floor: the floor laid upstairs before it (D-044)
)
	local journal = journals[player]
	if journal == nil then
		journal = BuildJournal.new(tools.undoMax, tools.undoSeconds)
		journals[player] = journal
	end
	local copiedBefore: { Placement } = {}
	for _, placement in before do
		table.insert(copiedBefore, BuildJournal.copy(placement))
	end
	local copiedAfter: { Placement } = {}
	for _, placement in after do
		table.insert(copiedAfter, BuildJournal.copy(placement))
	end
	BuildJournal.push(journal, {
		kind = kind,
		at = serverNow(),
		before = copiedBefore,
		after = copiedAfter,
		paid = table.clone(paid),
		cash = cash,
		floors = floors,
	})
	publishUndo(player)
end

local function forgetUndo(player: Player)
	local journal = journals[player]
	if journal then
		BuildJournal.clear(journal)
	end
	publishUndo(player)
end

-- The level a request builds on (docs/16-FLOORS.md): nil or 0 is the
-- ground (what a client from before floors sends). Any other number is
-- kept for BuildGrid.check, which takes whole levels up to the top floor
-- only. False when it is not a number at all. An item's height (`lift`,
-- D-049) is read the same way: nil or 0 is where it stands, and
-- BuildGrid.check takes whole studs in the item's range only.
local function readLevel(value: unknown): (boolean, number?)
	if value == nil or value == 0 then
		return true, nil
	end
	if type(value) ~= "number" then
		return false, nil
	end
	return true, value
end

-- An award (D-093) the player has not won: its goal is not done yet.
local function lockedAward(profile: Profile, itemId: string): boolean
	local def = BuildCatalog.byId[itemId]
	return def ~= nil and def.award == true and not GoalChain.hasAward(profile.goals, itemId)
end

local function onRequestPlace(
	player: Player,
	requestId: unknown,
	itemId: unknown,
	x: unknown,
	z: unknown,
	rotation: unknown,
	color: unknown,
	finish: unknown,
	level: unknown,
	height: unknown,
	tall: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local levelOk, onLevel = readLevel(level)
	local liftOk, raised = readLevel(height)
	local tallOk, stands = readLevel(tall)
	if
		type(itemId) ~= "string"
		or type(x) ~= "number"
		or type(z) ~= "number"
		or type(rotation) ~= "number"
		or not levelOk
		or not liftOk
		or not tallOk
	then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local def = BuildCatalog.byId[itemId]
	if def == nil then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	if lockedAward(profile, def.id) then
		reply(player, request.id, false, Reasons.NeedsGoal)
		return
	end
	local owned = Land.ownedTiles(player)
	-- Limits first (item cap, land the next screen needs, seats per screen)...
	local canAdd, limitReason =
		BuildGrid.canAdd(catalog, profile.layout, def.id, ownedTileCount(owned), settings.maxItems)
	if not canAdd then
		reply(player, request.id, false, limitReason)
		return
	end
	-- ...then the spot (BuildGrid.check rejects fractions, NaN and bad turns)...
	-- The paint it comes in (D-030): ids the server doesn't know are dropped,
	-- so a stale client still places the item, in its own look. So is a
	-- Star Paint finish without the pass (D-059).
	local paint: BuildPaint.Paint = if def.paintable
		then BuildPaint.clean(paletteFor(player), color, finish)
		else {}
	local placement: Placement = {
		placedId = profile.nextPlacedId,
		itemId = def.id,
		x = x,
		z = z,
		rotation = rotation,
		color = paint.color,
		finish = paint.finish,
		level = onLevel,
		lift = raised, -- BuildGrid.check takes only a height the item goes to
		tall = stands, -- and a wall's height in its range (D-053)
	}
	local fits, spotReason =
		BuildGrid.check(params, catalog, contextFor(request.state, profile.layout, owned), placement, nil)
	if not fits then
		reply(player, request.id, false, spotReason)
		return
	end
	-- ...then the cash, at the price the SERVER works out.
	local price = BuildGrid.priceFor(def, BuildGrid.countKind(catalog, profile.layout, def.id))
	if price == nil or not Cash.trySpend(player, price, `build:{def.id}`) then
		reply(player, request.id, false, Reasons.TooExpensive)
		return
	end
	table.insert(profile.layout, placement)
	profile.nextPlacedId += 1
	addModel(request.state, placement)
	record(player, "place", {}, { placement }, { price }, 0)
	commit(player, request)
end

local function onRequestMove(
	player: Player,
	requestId: unknown,
	placedId: unknown,
	x: unknown,
	z: unknown,
	rotation: unknown,
	level: unknown,
	height: unknown,
	tall: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local levelOk, onLevel = readLevel(level)
	local liftOk, raised = readLevel(height)
	local tallOk, stands = readLevel(tall)
	if
		type(placedId) ~= "number"
		or type(x) ~= "number"
		or type(z) ~= "number"
		or type(rotation) ~= "number"
		or not levelOk
		or not liftOk
		or not tallOk
	then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	local current, index = BuildGrid.find(profile.layout, placedId)
	if current == nil or index == nil then
		reply(player, request.id, false, Reasons.Invalid) -- not one of yours (or already sold)
		return
	end
	local moved: Placement = {
		placedId = current.placedId,
		itemId = current.itemId,
		x = x,
		z = z,
		rotation = rotation,
		color = current.color,
		finish = current.finish,
		level = onLevel, -- the level the player is building on, maybe another one
		lift = if height == nil then current.lift else raised, -- nil: as high as it was (D-049)
		tall = if tall == nil then current.tall else stands, -- nil: as tall as it was (D-053)
		gift = current.gift, -- a starter piece moved is still one (D-056)
	}
	local context = contextFor(request.state, profile.layout, Land.ownedTiles(player))
	local fits, reason = BuildGrid.check(params, catalog, context, moved, current.placedId)
	if not fits then
		reply(player, request.id, false, reason)
		return
	end
	if BuildGrid.holdsUp(params, catalog, context.occupancy, current, moved) then
		reply(player, request.id, false, Reasons.HoldsUp) -- a wall on top of it (D-053)
		return
	end
	if dropsFloor(request.state, profile.layout, current.placedId, moved) then
		reply(player, request.id, false, Reasons.HoldsFloor)
		return
	end
	profile.layout[index] = moved
	moveModel(request.state, moved)
	record(player, "move", { current }, { moved }, {}, 0)
	commit(player, request)
end

-- Paints placed items (D-030, docs/09-BUILD-CATALOG.md section 4) and the
-- floor laid upstairs (D-044, the Paint tab). `color` and `finish` are each
-- BuildPaint.KEEP (""), BuildPaint.ORIGINAL or an id. `floors`, when sent,
-- names rectangles of floor (FloorAreas.readRects; cells with no floor are
-- left alone), and `placedIds` may then be empty. Paint is free and changes
-- nothing guests do: only the floor's paint layer is drawn again. Ids that
-- are gone (sold) or can't take paint are skipped; nothing painted at all is
-- Invalid. What one request paints is one UNDO.
local function onRequestPaint(
	player: Player,
	requestId: unknown,
	placedIds: unknown,
	color: unknown,
	finish: unknown,
	floors: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local brush = BuildPaint.brush(paletteFor(player), color, finish)
	if brush == nil and BuildPaint.passFor(palette, finish) ~= nil then
		reply(player, request.id, false, Reasons.NeedsPass) -- a Star Paint finish without the pass (D-059)
		return
	end
	local rects: { FloorAreas.LevelRect }? = if floors == nil
		then {}
		else FloorAreas.readRects(floors, params, settings.topLevel)
	local floorsOnly = rects ~= nil
		and #rects > 0
		and type(placedIds) == "table"
		and next(placedIds :: any) == nil
	local ids: { number }? = if floorsOnly then {} else BuildPaint.idList(placedIds, settings.maxItems)
	if ids == nil or brush == nil or rects == nil then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	-- The floor first, level by level, so paint past the limits changes nothing.
	local state = request.state
	local byLevel: { [number]: { BuildGrid.Rect } } = {}
	for _, entry in rects do
		local list = byLevel[entry.level] or {}
		table.insert(list, entry.rect)
		byLevel[entry.level] = list
	end
	local areas, cells = state.areas, 0
	for level = 1, settings.topLevel do
		local list = byLevel[level]
		if list then
			local repainted
			areas, repainted = FloorAreas.repaint(areas, level, list, function(oldColor, oldFinish)
				local paint = BuildPaint.apply({ color = oldColor, finish = oldFinish }, brush)
				return paint.color, paint.finish
			end)
			cells += repainted
		end
	end
	if
		cells > 0 and (#areas > FloorAreas.MAX_AREAS or FloorAreas.rectCount(areas) > FloorAreas.MAX_RECTS)
	then
		reply(player, request.id, false, Reasons.LimitReached)
		return
	end
	local painted = 0
	local before: { Placement } = {}
	for _, placedId in ids do
		local current = BuildGrid.find(request.profile.layout, placedId)
		local def = if current then BuildCatalog.byId[current.itemId] else nil
		if current == nil or def == nil or not def.paintable then
			continue
		end
		table.insert(before, BuildJournal.copy(current))
		local paint = BuildPaint.apply({ color = current.color, finish = current.finish }, brush)
		current.color = paint.color
		current.finish = paint.finish
		local model = state.models[current.placedId]
		if model then
			BuildItems.paint(model, def, paint.color, paint.finish)
			setAttributes(model, current)
		end
		painted += 1
	end
	if painted == 0 and cells == 0 then
		-- Floor already painted so is no mistake; anything else is.
		reply(player, request.id, floorsOnly, if floorsOnly then nil else Reasons.Invalid)
	elseif cells > 0 then
		record(player, "paint", before, {}, {}, 0, state.areas) -- UNDO puts the floor back too
		setAreas(player, state, request.profile, areas)
		commit(player, request) -- draws the floor's new paint
	else
		record(player, "paint", before, {}, {}, 0)
		reply(player, request.id, true)
	end
end

local function onRequestSell(player: Player, requestId: unknown, placedId: unknown)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	if type(placedId) ~= "number" then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	local current, index = BuildGrid.find(profile.layout, placedId)
	if current == nil or index == nil then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local def = BuildCatalog.byId[current.itemId]
	local canSell, reason = BuildGrid.canSell(catalog, profile.layout, current.itemId)
	if def == nil or not canSell then
		reply(player, request.id, false, reason or Reasons.NotSellable)
		return
	end
	local occupancy = request.state.occupancy or BuildGrid.occupancy(params, catalog, profile.layout)
	if BuildGrid.holdsUp(params, catalog, occupancy, current) then
		reply(player, request.id, false, Reasons.HoldsUp) -- a wall on top of it (D-053)
		return
	end
	if dropsFloor(request.state, profile.layout, current.placedId) then
		reply(player, request.id, false, Reasons.HoldsFloor)
		return
	end
	-- Half of what the last one bought cost (the same price for most items);
	-- nothing for a starter piece, which cost nothing (D-056).
	local refund = BuildGrid.sellRefund(catalog, profile.layout, current, settings.sellRefund)
	table.remove(profile.layout, index)
	if refund > 0 then
		Cash.add(player, refund, `sell:{def.id}`)
	end
	removeModel(request.state, current.placedId)
	record(player, "sell", { current }, {}, {}, refund)
	commit(player, request)
end

-- The items a drag lays (D-031): a plain list of 1 to tools.batchMax
-- { itemId, x, z, rotation, level?, lift?, tall? } of items a drag may hold, or
-- nil. The spots, heights, limits and cash are checked after
-- (BuildGrid.fitMany).
local function readEntries(value: unknown): { Placement }?
	if type(value) ~= "table" then
		return nil
	end
	local list = value :: { [any]: any }
	local count = #list
	if count < 1 or count > tools.batchMax then
		return nil
	end
	local entries: { Placement } = {}
	local keys = 0
	for key, entry in list do
		keys += 1
		if keys > count or type(key) ~= "number" or type(entry) ~= "table" then
			return nil -- holes or extra keys: not a plain list
		end
		local itemId, x, z, rotation = entry.itemId, entry.x, entry.z, entry.rotation
		local levelOk, level = readLevel(entry.level)
		local liftOk, raised = readLevel(entry.lift)
		local tallOk, stands = readLevel(entry.tall)
		if
			type(itemId) ~= "string"
			or type(x) ~= "number"
			or type(z) ~= "number"
			or type(rotation) ~= "number"
			or not levelOk
			or not liftOk
			or not tallOk
		then
			return nil
		end
		if not BuildGrid.dragsAllow(tools, itemId) then
			return nil -- counters, screens and doorways go one at a time
		end
		table.insert(entries, {
			placedId = 0,
			itemId = itemId,
			x = x,
			z = z,
			rotation = rotation,
			level = level,
			lift = raised,
			tall = stands,
		})
	end
	if keys ~= count then
		return nil
	end
	return entries
end

-- A whole line or floor area at once (D-031): every item is checked like a
-- single placement, against the cinema plus the items before it in the same
-- request, and the total against the cash. All of them are built, or none.
local function onRequestPlaceMany(
	player: Player,
	requestId: unknown,
	entries: unknown,
	color: unknown,
	finish: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local wanted = readEntries(entries)
	if wanted == nil then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	for _, entry in wanted do
		if lockedAward(profile, entry.itemId) then
			reply(player, request.id, false, Reasons.NeedsGoal)
			return
		end
	end
	local owned = Land.ownedTiles(player)
	local fit = BuildGrid.fitMany(
		params,
		catalog,
		contextFor(request.state, profile.layout, owned),
		profile.layout,
		wanted,
		ownedTileCount(owned),
		settings.maxItems,
		Cash.get(player)
	)
	if #fit.ok < #wanted then
		-- The first one that can't go says why (the client draws the same line).
		local firstReason: string? = nil
		for index = 1, #wanted do
			if fit.reasons[index] then
				firstReason = fit.reasons[index]
				break
			end
		end
		reply(player, request.id, false, firstReason or Reasons.Invalid)
		return
	end
	if not Cash.trySpend(player, fit.total, "build:many") then
		reply(player, request.id, false, Reasons.TooExpensive)
		return
	end
	-- The paint they come in (D-030), on the items that take paint.
	local brush = BuildPaint.clean(paletteFor(player), color, finish)
	local built: { Placement } = {}
	for _, entry in fit.ok do
		local def = BuildCatalog.byId[entry.itemId]
		local paintable = def ~= nil and def.paintable == true
		local placement: Placement = {
			placedId = profile.nextPlacedId,
			itemId = entry.itemId,
			x = entry.x,
			z = entry.z,
			rotation = entry.rotation,
			color = if paintable then brush.color else nil,
			finish = if paintable then brush.finish else nil,
			level = entry.level,
			lift = entry.lift,
			tall = entry.tall,
		}
		profile.nextPlacedId += 1
		table.insert(profile.layout, placement)
		addModel(request.state, placement)
		table.insert(built, placement)
	end
	record(player, "place", {}, built, fit.prices, 0)
	commit(player, request)
end

-- A wall piece into another of the same size, in place (D-031): a Doorway,
-- Window Wall, Glass Wall or Half Wall into a Wall, or back. Or a style
-- into another of its kind (D-043): a Glass Booth into the Ticket Booth.
-- It keeps the spot, the turn and the paint; the player pays the
-- difference, or gets it back, both pieces at full price (BuildGrid.swapPrice).
local function onRequestSwap(player: Player, requestId: unknown, placedId: unknown, itemId: unknown)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	if type(placedId) ~= "number" or type(itemId) ~= "string" then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	local current, index = BuildGrid.find(profile.layout, placedId)
	local def = BuildCatalog.byId[itemId]
	if
		current == nil
		or index == nil
		or def == nil
		or not BuildGrid.canSwap(catalog, tools, current, itemId)
	then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	-- Another style of the same kind keeps the count (D-043); a new kind needs room for one more.
	local sameKind = BuildGrid.kindOf(catalog, current.itemId) == BuildGrid.kindOf(catalog, itemId)
	if
		not sameKind
		and def.maxCount ~= nil
		and BuildGrid.countKind(catalog, profile.layout, itemId) >= def.maxCount
	then
		reply(player, request.id, false, Reasons.LimitReached)
		return
	end
	local price = BuildGrid.swapPrice(catalog, profile.layout, current, itemId)
	if price == nil then
		reply(player, request.id, false, Reasons.LimitReached)
		return
	end
	local swapped: Placement = {
		placedId = profile.nextPlacedId,
		itemId = def.id,
		x = current.x,
		z = current.z,
		rotation = current.rotation,
		color = if def.paintable then current.color else nil,
		finish = if def.paintable then current.finish else nil,
		level = current.level,
		lift = if BuildGrid.isLift(def, current.lift) then current.lift else nil, -- D-049
		-- As tall as the wall it takes the place of, when it can be (D-053).
		tall = if BuildGrid.isTall(def, current.tall, current.lift) then current.tall else nil,
	}
	local context = contextFor(request.state, profile.layout, Land.ownedTiles(player))
	local fits, reason = BuildGrid.check(params, catalog, context, swapped, current.placedId)
	if not fits then
		reply(player, request.id, false, reason)
		return
	end
	if BuildGrid.holdsUp(params, catalog, context.occupancy, current, swapped) then
		reply(player, request.id, false, Reasons.HoldsUp) -- a wall on top: the new piece must hold it the same (D-053)
		return
	end
	if dropsFloor(request.state, profile.layout, current.placedId, swapped) then
		reply(player, request.id, false, Reasons.HoldsFloor)
		return
	end
	if price > 0 then
		if not Cash.trySpend(player, price, `swap:{def.id}`) then
			reply(player, request.id, false, Reasons.TooExpensive)
			return
		end
	elseif price < 0 then
		Cash.add(player, -price, `swap:{def.id}`)
	end
	profile.nextPlacedId += 1
	profile.layout[index] = swapped
	removeModel(request.state, current.placedId)
	addModel(request.state, swapped)
	record(player, "swap", { current }, { swapped }, {}, price)
	commit(player, request)
end

-- FLOORS YOU LAY (D-044, docs/16-FLOORS.md) ----------------------------------

-- Where a floor laid on `level` holds over `layout` (FloorSupport), by cell
-- number on the level.
local function heldOn(layout: { Placement }, level: number): { [number]: boolean }
	return FloorSupport.held(
		params.cols,
		params.rows,
		BuildGrid.holdingCells(params, catalog, layout, level - 1)
	)
end

-- A whole number a client may send for a cell or a level, or nil.
local function wholeOrNil(value: unknown): number?
	if type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) <= 1e4 then
		return value
	end
	return nil
end

-- Lays (`lay`) or takes up the floor over `rects` on `level`, after the
-- same checks as BuildGrid gives the client's preview. Like a drag of items
-- (D-031), the cells at fault are left out and the rest is done: the
-- preview shows those red. Nothing is paid: the floor tile bought there was
-- the price (Land). Returns the reason it can't (none of it can change, or
-- what can is done already, so the player learns why) and how many cells
-- changed (then it is on the undo list). The caller answers and commits.
local function changeFloor(
	player: Player,
	request: Request,
	lay: boolean,
	level: number,
	rects: { BuildGrid.Rect }
): (string?, number)
	local state, profile = request.state, request.profile
	local context = contextFor(state, profile.layout, Land.ownedTiles(player))
	local ok, reason, bad
	if lay then
		ok, reason, bad = BuildGrid.checkLay(params, context, level, rects, heldOn(profile.layout, level))
	else
		ok, reason, bad = BuildGrid.checkErase(params, context, level, rects)
	end
	if not ok then
		-- A bad request (no cells at fault) changes nothing at all.
		local rest = if next(bad) ~= nil then FloorAreas.without(params.cols, params.rows, rects, bad) else {}
		if #rest == 0 then
			return reason or Reasons.Invalid, 0
		end
		rects = rest
	end
	local areas, count
	if lay then
		areas, count = FloorAreas.lay(state.areas, level, rects)
	else
		areas, count = FloorAreas.erase(state.areas, level, rects)
	end
	if count == 0 then
		return if ok then nil else reason, 0 -- laid (or bare) already
	end
	if #areas > FloorAreas.MAX_AREAS or FloorAreas.rectCount(areas) > FloorAreas.MAX_RECTS then
		return Reasons.LimitReached, 0
	end
	record(player, "floor", {}, {}, {}, 0, state.areas)
	setAreas(player, state, profile, areas)
	return nil, count
end

-- The floor tool's drag: lays ("lay") or takes up ("erase") the floor over
-- cells [x0, x1) x [z0, z1) of `level`. Answers how many cells changed.
local function onRequestFloor(
	player: Player,
	requestId: unknown,
	action: unknown,
	level: unknown,
	x0: unknown,
	z0: unknown,
	x1: unknown,
	z1: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local onLevel = wholeOrNil(level)
	local left, front, right, back = wholeOrNil(x0), wholeOrNil(z0), wholeOrNil(x1), wholeOrNil(z1)
	if
		(action ~= "lay" and action ~= "erase")
		or onLevel == nil
		or left == nil
		or front == nil
		or right == nil
		or back == nil
	then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local rects = { { x0 = left, z0 = front, x1 = right, z1 = back } }
	local reason, count = changeFloor(player, request, action == "lay", onLevel, rects)
	if reason then
		reply(player, request.id, false, reason)
	elseif count > 0 then
		commit(player, request, { kind = "floor", count = count, cash = 0 })
	else
		reply(player, request.id, true, nil, { kind = "floor", count = 0, cash = 0 })
	end
end

-- The floor tool's tap on a room: on `level`, over the room round cell
-- (x, z) of the level below and its walls (FloorSupport.roomAt), lays a
-- floor ("lay"), lays it and copies the walls up too ("walls"), or takes
-- it up ("erase"). Copied walls (doorways, windows and pillars too) are
-- paid like any item: as many as fit and the cash allows, in layout order.
-- Undo takes the walls back first, then the floor.
local function onRequestFloorRoom(
	player: Player,
	requestId: unknown,
	level: unknown,
	x: unknown,
	z: unknown,
	action: unknown
)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local onLevel, cellX, cellZ = wholeOrNil(level), wholeOrNil(x), wholeOrNil(z)
	if
		onLevel == nil
		or cellX == nil
		or cellZ == nil
		or onLevel < 1
		or onLevel > settings.topLevel
		or (action ~= "lay" and action ~= "walls" and action ~= "erase")
	then
		reply(player, request.id, false, Reasons.Invalid)
		return
	end
	local profile = request.profile
	local holds = BuildGrid.holdingCells(params, catalog, profile.layout, onLevel - 1)
	local room = FloorSupport.roomAt(params.cols, params.rows, holds, cellX, cellZ)
	if room == nil then
		reply(player, request.id, false, Reasons.NotARoom)
		return
	end
	local rects = FloorAreas.rectsOf(params.cols, params.rows, room)
	local reason, cells = changeFloor(player, request, action ~= "erase", onLevel, rects)
	-- Walls go up onto the floor laid there, so a floor laid before is no
	-- reason to stop.
	local walls = action == "walls" and FloorAreas.has(request.state.areas, onLevel, cellX, cellZ)
	if reason and not walls then
		reply(player, request.id, false, reason)
		return
	end
	local copied, spent = 0, 0
	if walls then
		local wanted = BuildGrid.wallsUp(params, catalog, profile.layout, onLevel, room, tools.batchMax)
		local owned = Land.ownedTiles(player)
		local fit = BuildGrid.fitMany(
			params,
			catalog,
			contextFor(request.state, profile.layout, owned),
			profile.layout,
			wanted,
			ownedTileCount(owned),
			settings.maxItems,
			Cash.get(player)
		)
		if #fit.ok > 0 and Cash.trySpend(player, fit.total, "build:walls-up") then
			local built: { Placement } = {}
			for _, entry in fit.ok do
				local placement: Placement = table.clone(entry)
				placement.placedId = profile.nextPlacedId
				profile.nextPlacedId += 1
				table.insert(profile.layout, placement)
				addModel(request.state, placement)
				table.insert(built, placement)
			end
			record(player, "place", {}, built, fit.prices, 0)
			copied, spent = #built, fit.total
		end
	end
	local info: UndoInfo = { kind = "room", count = copied, cash = -spent, cells = cells }
	if cells > 0 or copied > 0 then
		commit(player, request, info)
	elseif reason then
		reply(player, request.id, false, reason) -- nothing changed: say why
	else
		reply(player, request.id, true, nil, info)
	end
end

-- Undoes a floor action: the floor goes back to how it was, unless
-- something now stands where it would come up.
local function undoFloor(
	player: Player,
	request: Request,
	journal: BuildJournal.Journal,
	entry: BuildJournal.Entry,
	now: number
)
	local before = (entry.floors or {}) :: { FloorAreas.Area }
	local state = request.state
	local context = contextFor(state, request.profile.layout, Land.ownedTiles(player))
	for level = 1, settings.topLevel do
		-- Cells laid now that were bare before come up.
		local was: { [number]: boolean } = {}
		for _, rect in FloorAreas.rectsOn(before, level) do
			for z = rect.z0, rect.z1 - 1 do
				for x = rect.x0, rect.x1 - 1 do
					was[z * params.cols + x] = true
				end
			end
		end
		local up: { [number]: boolean } = {}
		for _, rect in FloorAreas.rectsOn(state.areas, level) do
			for z = rect.z0, rect.z1 - 1 do
				for x = rect.x0, rect.x1 - 1 do
					if not was[z * params.cols + x] then
						up[z * params.cols + x] = true
					end
				end
			end
		end
		if next(up) ~= nil then
			local rects = FloorAreas.rectsOf(params.cols, params.rows, up)
			if not BuildGrid.checkErase(params, context, level, rects) then
				forgetUndo(player)
				reply(player, request.id, false, Reasons.CantUndo)
				return
			end
		end
	end
	BuildJournal.pop(journal, now)
	setAreas(player, state, request.profile, before)
	publishUndo(player)
	commit(player, request, { kind = "floor", count = 1, cash = 0 })
end

-- Puts an item that stays back as it was: its spot, turn and paint.
local function restoreModel(state: PlotState, placement: Placement)
	local model = state.models[placement.placedId]
	local def = BuildCatalog.byId[placement.itemId]
	if model and def then
		BuildItems.paint(model, def, placement.color, placement.finish)
	end
	moveModel(state, placement)
end

-- Takes back the player's newest build action (D-031), checked against the
-- cinema as it is now (BuildGrid.undoPlan). Buying a sale back needs the
-- cash it gave: without it the action waits (TooExpensive). One that doesn't
-- add up any more (CantUndo) is forgotten with all the older ones.
-- Undoes a paint that painted floor upstairs (D-044): the items still there
-- get their paint back, and the floor all of its paint (nothing done since
-- is left to undo first, so the floor laid is the same).
local function undoPaint(
	player: Player,
	request: Request,
	journal: BuildJournal.Journal,
	entry: BuildJournal.Entry,
	now: number
)
	local state, profile = request.state, request.profile
	local count = 1 -- the floor
	if #entry.before > 0 then
		local context = contextFor(state, profile.layout, Land.ownedTiles(player))
		local plan = BuildGrid.undoPlan(params, catalog, context, profile.layout, entry, settings.maxItems)
		if plan then -- nil: none of the items is still there
			BuildGrid.applyUndo(profile.layout, plan, profile.nextPlacedId)
			for _, placement in plan.restore do
				restoreModel(state, placement)
			end
			count += plan.count
		end
	end
	BuildJournal.pop(journal, now)
	setAreas(player, state, profile, (entry.floors or state.areas) :: { FloorAreas.Area })
	publishUndo(player)
	local info: UndoInfo = { kind = "paint", count = count, cash = 0 }
	commit(player, request, info)
end

local function onRequestUndo(player: Player, requestId: unknown)
	local request = begin(player, requestId)
	if request == nil then
		return
	end
	local journal = journals[player]
	local now = serverNow()
	local newest = if journal then BuildJournal.peek(journal, now) else nil
	if journal == nil or newest == nil then
		publishUndo(player)
		reply(player, request.id, false, Reasons.NothingToUndo)
		return
	end
	if newest.kind == "floor" then
		undoFloor(player, request, journal, newest, now)
		return
	end
	local paintedFloor = newest.floors ~= nil -- a "paint" that painted floor too
	if paintedFloor then
		undoPaint(player, request, journal, newest, now)
		return
	end
	local profile = request.profile
	local context = contextFor(request.state, profile.layout, Land.ownedTiles(player))
	local plan, reason =
		BuildGrid.undoPlan(params, catalog, context, profile.layout, newest, settings.maxItems)
	if plan == nil then
		forgetUndo(player)
		reply(player, request.id, false, reason or Reasons.CantUndo)
		return
	end
	if plan.cash < 0 then
		if not Cash.trySpend(player, -plan.cash, `undo:{newest.kind}`) then
			reply(player, request.id, false, Reasons.TooExpensive)
			return
		end
	elseif plan.cash > 0 then
		Cash.add(player, plan.cash, `undo:{newest.kind}`)
	end
	BuildJournal.pop(journal, now)
	for _, placedId in plan.remove do
		removeModel(request.state, placedId)
	end
	local nextId, added = BuildGrid.applyUndo(profile.layout, plan, profile.nextPlacedId)
	profile.nextPlacedId = nextId
	for _, placement in plan.restore do
		restoreModel(request.state, placement)
	end
	for index, placement in added do
		addModel(request.state, placement)
		-- Older actions that name it follow its new id (D-027: ids are never reused).
		BuildJournal.remap(journal, plan.add[index].placedId, placement.placedId)
	end
	publishUndo(player)
	commit(player, request, { kind = newest.kind, count = plan.count, cash = plan.cash })
end

-- PLOTS ----------------------------------------------------------------------

local function clear(player: Player)
	journals[player] = nil -- what UNDO could take back was on this plot
	local state = states[player]
	if state == nil then
		return
	end
	states[player] = nil
	markUnreachable(state, nil) -- the plot goes to someone else
	state.folder:Destroy()
	state.slabFolder:Destroy()
	if state.pit then
		state.pit:Destroy()
	end
	setGround(state.plot, {}, nil) -- holes over basement stairs close again
end

local function removeLeftovers(plot: Instance)
	-- A plot copied out of a Play session still holds the items drawn then.
	for _, name in { FOLDER_NAME, FLOORS_FOLDER_NAME, BASEMENT_FOLDER_NAME } do
		local leftover = plot:FindFirstChild(name)
		if leftover then
			leftover:Destroy()
		end
	end
end

-- Counters are build items now. One left over from the old fixed cinema
-- (a plot saved in the place before build mode) would sell tickets too.
local function warnOldCounters(plot: Instance)
	for _, tag in COUNTER_TAGS do
		for _, counter in CollectionService:GetTagged(tag) do
			if counter:IsDescendantOf(plot) and counter:FindFirstAncestor(FOLDER_NAME) == nil then
				warn(
					`[Build] {counter:GetFullName()} is an old fixed counter: delete it, counters are build items now (docs/04-BUILDING-A-PLOT.md)`
				)
			end
		end
	end
end

local function onAssigned(player: Player, plot: Model)
	clear(player)
	removeLeftovers(plot)
	local base = baseOf(plot)
	if base == nil then
		warn(`[Build] {plot:GetFullName()} has no PrimaryPart or "Base" part; nothing can be built there`)
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = plot
	local slabFolder = Instance.new("Folder")
	slabFolder.Name = FLOORS_FOLDER_NAME
	slabFolder.Parent = plot
	local ground: GuestPath.Grid = { cols = params.cols, rows = params.rows, blocked = {} }
	states[player] = {
		owner = player,
		plot = plot,
		base = base,
		folder = folder,
		models = {},
		reserved = reservedCells(plot, base),
		lines = {},
		lineItems = {},
		lineRoom = {},
		seats = {},
		seatPlaces = {},
		seatById = {},
		screens = {},
		upper = { land = {}, top = settings.topLevel, bottom = settings.bottomLevel, laid = {} },
		areas = {},
		floors = GuestPath.floorsOf({ [0] = ground }, {}),
		stairs = {},
		slabFolder = slabFolder,
		slabs = {},
		pit = nil,
		earth = {},
		unreachable = 0,
		street = streetOf(plot, base),
		doors = nil, -- Build.refresh works them out
	}
	if settings.bottomLevel < 0 then
		-- The basement's pit: its floor and walls stay while the plot is
		-- yours; the earth comes and goes with what you dig (drawEarth).
		local state = states[player]
		local pit = Instance.new("Folder")
		pit.Name = BASEMENT_FOLDER_NAME
		for _, piece in BasementPit.shell(PIT) do
			pitPart(state, pit, piece)
		end
		pit.Parent = plot
		state.pit = pit
	end
	Build.refresh(player)
end

-- PUBLIC API -------------------------------------------------------------------

-- Redraws a player's cinema from their save (on join, and after /resetdata).
-- Cleans the save first: saves come from outside the code. An empty layout
-- gets the starter cinema; a missing counter or screen comes back.
function Build.refresh(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	forgetUndo(player) -- the cinema is drawn again from the save
	clearModels(state)
	local profile = PlayerData.get(player)
	if profile == nil then
		recompute(state, {}) -- drawn once the save loads
		changed(player)
		return
	end
	local owned = Land.ownedTiles(player)
	-- The floor laid upstairs (D-044), kept to the tiles bought there. Before
	-- the layout: items upstairs need their floor.
	local tiles = Land.floorTiles(player)
	local laid = FloorAreas.clean(
		profile.floorAreas,
		params,
		settings.topLevel,
		function(col: number, row: number, level: number): boolean
			return tiles[LandGrid.floorKey(col, row, level)] == true
		end,
		cleanPaint
	)
	local storedAreas: any = profile.floorAreas -- put back if the cinema can't load (below)
	setAreas(player, state, profile, laid)
	local stored: any = profile.layout
	local layout, nextId, dropped, moved = BuildGrid.sanitize(
		params,
		catalog,
		stored,
		owned,
		state.reserved,
		settings.maxItems,
		cleanPaint,
		state.upper
	)
	-- A saved item the rules no longer allow is left out (for one, on the
	-- cells kept clear round the guest entrance and exit, which moved to the
	-- street edge: docs/20-GUEST-ARRIVALS.md), and what it cost is given
	-- back below (D-076). Say so, so a test notices.
	local left = (if type(stored) == "table" then #stored else 0) - #layout
	if left > 0 and #layout > 0 then
		warn(`[Build] {left} saved item(s) no longer fit and were left out of {player.Name}'s cinema`)
	end
	if #layout == 0 and #dropped > 0 then
		-- Not one item of a saved cinema fits: an update gone wrong, not a
		-- new player. Never the starter cinema over it (D-076): the save
		-- keeps its cinema as it was, and the player is asked to come back
		-- later, as when a save can't load (PlayerData).
		profile.floorAreas = storedAreas
		warn(
			`[Build] none of the {#dropped} saved item(s) in {player.Name}'s cinema fit; their save is kept as it was (D-076)`
		)
		player:Kick("Your cinema could not load with this update. It is safe: please try again later.")
		return
	end
	if #layout == 0 then
		-- A new player (or a reset): the starter cinema (D-017, D-022), every
		-- piece a gift and in its own paint (D-056).
		local starter = BuildGrid.fromStarter(BuildCatalog.starter, nextId)
		layout, nextId = BuildGrid.sanitize(
			params,
			catalog,
			starter,
			owned,
			state.reserved,
			settings.maxItems,
			cleanPaint,
			state.upper
		)
	end
	-- Never hand out an id again, even one of a sold item.
	local storedNext: any = profile.nextPlacedId
	if
		type(storedNext) == "number"
		and storedNext % 1 == 0
		and storedNext > nextId
		and storedNext < MAX_PLACED_ID
	then
		nextId = storedNext
	end
	layout, nextId = BuildGrid.ensureRequired(
		params,
		catalog,
		layout,
		REQUIRED_IDS,
		BuildCatalog.starter,
		owned,
		state.reserved,
		nextId
	)
	profile.layout = layout
	profile.nextPlacedId = nextId
	if #dropped > 0 then
		-- What the items left out cost, back (D-076). Once: the layout saved
		-- from now on is the clean one.
		local refund = BuildGrid.dropRefund(catalog, layout, dropped, BuildCatalog.retiredPrices)
		if refund > 0 then
			Cash.add(player, refund, "update refund")
		end
		local back = if refund > 0 then `: ${PayoutText.withCommas(refund)} back` else ""
		Remotes.get("Announce"):FireClient(
			player,
			`{#dropped} {if #dropped == 1 then "item" else "items"} no longer fit after an update{back}.`,
			"success"
		)
	end
	if moved > 0 and #dropped == 0 then
		-- A counter an update left no room for where it stood (D-102).
		Remotes.get("Announce"):FireClient(
			player,
			"Your snack bar is bigger now, so it moved over a little. Check where it stands!",
			"info"
		)
	end
	-- Each wall drawn as tall as the walls stacked on it want (D-049) the
	-- first time, not again in recompute's fitWalls.
	state.occupancy = BuildGrid.occupancy(params, catalog, layout)
	for _, placement in layout do
		addModel(state, placement)
	end
	recompute(state, layout)
	state.unreachable = 0
	checkReach(state) -- a saved cinema that is walled in: say so once
	changed(player)
end

-- Draws every placed `itemId` again, in every cinema: its art has come in
-- (Systems/ItemArt).
function Build.redraw(itemId: string)
	local drawn: { Player } = {}
	for player, state in states do
		local profile = PlayerData.get(player)
		if profile == nil then
			continue -- drawn with its new art once the save loads
		end
		local any = false
		for _, placement in profile.layout do
			if placement.itemId == itemId and state.models[placement.placedId] then
				removeModel(state, placement.placedId)
				addModel(state, placement)
				any = true
			end
		end
		if any then
			table.insert(drawn, player)
		end
	end
	for _, player in drawn do
		changed(player)
	end
end

-- Where guests stand in a counter's line, in the world (spot 1 at the
-- counter), for `tag` "TicketCounter" or "SnackCounter". READ ONLY.
function Build.lineSpots(player: Player, tag: string): { Vector3 }
	local state = states[player]
	return if state then state.lines[tag] or NO_SPOTS else NO_SPOTS
end

-- How many guests a counter's line holds before it runs into something you
-- built, a wall of your land or a kept-clear spot. 0 = no such counter.
function Build.lineRoom(player: Player, tag: string): number
	local state = states[player]
	return if state then state.lineRoom[tag] or 0 else 0
end

-- Every seat in the player's cinema with its id, in layout order (Shows).
-- READ ONLY; a new list after every change.
function Build.seatPlaces(player: Player): { SeatPlace }
	local state = states[player]
	return if state then state.seatPlaces else NO_SEAT_PLACES
end

-- Where the seat with this id is now (GuestNpcs, Cleaning), or nil when it
-- is gone (sold).
function Build.seatCFrame(player: Player, seatId: string): CFrame?
	local state = states[player]
	return if state then state.seatById[seatId] else nil
end

-- Every screen in the player's cinema, in the order they were placed
-- (Shows). READ ONLY; a new list after every change.
function Build.screens(player: Player): { ScreenPlace }
	local state = states[player]
	return if state then state.screens else NO_SCREENS
end

-- The model drawn for a placed item (Shows sets a screen's sign on it), or nil.
function Build.itemModel(player: Player, placedId: number): Model?
	local state = states[player]
	return if state then state.models[placedId] else nil
end

-- Seats that bring guests (D-021): every seat, up to what the screens show
-- a film to (24 a screen).
function Build.guestSeats(player: Player): number
	local profile = PlayerData.get(player)
	if profile == nil or states[player] == nil then
		return 0
	end
	return BuildGrid.guestSeats(catalog, profile.layout)
end

-- A guest's walk across this player's plot from `from` to `to` (world
-- positions): the corners to pass, then `to` itself, going around what the
-- player built (GuestPath). Just { to } when the way is clear, and also when
-- there is no way around: guests pass through built items (they are in a
-- collision group that does not collide) rather than get stuck.
-- Between floors (docs/16-FLOORS.md) the walk goes to a stair, then to its
-- other end: a Humanoid walks up or down the ramp by itself. Each corner is
-- as high over its own floor as `to` is over its floor.
function Build.route(player: Player, from: Vector3, to: Vector3): { Vector3 }
	local state = states[player]
	local route: { Vector3 } = {}
	if state then
		local goal = spotOf(state, to)
		for _, spot in GuestPath.cornersOver(state.floors, spotOf(state, from), goal) do
			local x = (spot.x + 0.5 - params.cols / 2) * params.cellSize
			local z = (spot.z + 0.5 - params.rows / 2) * params.cellSize
			local corner = onFloor(state, x, 0, z).Position
			table.insert(route, Vector3.new(corner.X, to.Y + lift(spot.level - goal.level), corner.Z))
		end
	end
	table.insert(route, to)
	return route
end

-- Is the rest of a guest's walk still clear of what the player built? From
-- `from` through `points` (world positions: the corners still ahead of the
-- guest, then where they are going). False once the player builds in the
-- way, so the guest asks Build.route for a new walk.
function Build.routeIsClear(player: Player, from: Vector3, points: { Vector3 }): boolean
	local state = states[player]
	if state == nil then
		return true
	end
	local start = spotOf(state, from)
	for _, stair in state.stairs do
		local rect = stair.rect
		local onIt = start.x >= rect.x0 and start.x < rect.x1 and start.z >= rect.z0 and start.z < rect.z1
		if onIt and (start.level == stair.level or start.level == stair.level + 1) then
			return true -- on a ramp: they finish the climb first (a new walk from here could cut across a floor's edge)
		end
	end
	local spots: { GuestPath.Spot } = {}
	for _, point in points do
		table.insert(spots, spotOf(state, point))
	end
	return GuestPath.stillClearOver(state.floors, start, spots)
end

-- The level a world position on this player's plot is on (0 = the ground,
-- -1 the basement; docs/16-FLOORS.md): guests and staff walk to a spot by a seat on the
-- floor the seat is on.
function Build.levelAt(player: Player, position: Vector3): number
	local state = states[player]
	return if state then levelAt(state, position) else 0
end

-- Where guests step onto this player's plot from the street and off it,
-- and the street's ways there (D-049: in front of the way into the cinema
-- they built). Nil when the plot has no guest markers. READ ONLY; new
-- after every change.
function Build.doors(player: Player): Doors?
	local state = states[player]
	return if state then state.doors else nil
end

-- Runs `callback(player)` after the player's cinema changes (built, moved,
-- sold, redrawn, or new land that makes a line longer).
function Build.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function Build.init()
	if not PhysicsService:IsCollisionGroupRegistered(Build.COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(Build.COLLISION_GROUP)
	end
end

function Build.start()
	for _, plot in CollectionService:GetTagged("Plot") do
		removeLeftovers(plot)
		warnOldCounters(plot)
	end
	Plots.onAssigned(onAssigned)
	Plots.onReleased(function(player)
		clear(player)
	end)
	PlayerData.onLoaded(function(player)
		Build.refresh(player)
	end)
	Land.onChanged(function(player)
		local state = states[player]
		local profile = PlayerData.get(player)
		if state and profile then
			state.upper = upperFor(player, state.areas) -- land or a floor tile: both can change the rules
			recompute(state, profile.layout)
			checkReach(state)
			changed(player)
		end
	end)
	Remotes.get("RequestPlace").OnServerEvent:Connect(onRequestPlace)
	Remotes.get("RequestMove").OnServerEvent:Connect(onRequestMove)
	Remotes.get("RequestSell").OnServerEvent:Connect(onRequestSell)
	Remotes.get("RequestPaint").OnServerEvent:Connect(onRequestPaint)
	Remotes.get("RequestPlaceMany").OnServerEvent:Connect(onRequestPlaceMany)
	Remotes.get("RequestSwap").OnServerEvent:Connect(onRequestSwap)
	Remotes.get("RequestUndo").OnServerEvent:Connect(onRequestUndo)
	Remotes.get("RequestFloor").OnServerEvent:Connect(onRequestFloor)
	Remotes.get("RequestFloorRoom").OnServerEvent:Connect(onRequestFloorRoom)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
		journals[player] = nil
	end)
end

return Build
