--!strict
-- BuildController: build mode (docs/05-UI.md section 5). The build-mode UI
-- is being built in slices on branch feature/build-ui: done so far are
-- entering and leaving (5.1), the build camera (5.2, BuildCamera), the
-- catalog drawer with its cards (5.3, 5.4, Ui/CatalogDrawer), the ghost
-- controls with the action bar (5.5, Ui/ActionBar), and the land: the grid
-- and buying land from above (5.1 step 3, 5.6, BuildLand), warnings that
-- stay while guests can't reach something (5.7), a pop when something
-- lands (BuildFx), and the Paint tab (D-030, docs/09-BUILD-CATALOG.md
-- section 4, Ui/PaintPalette). Keep the same data flow: read the plot,
-- preview with BuildGrid (BuildPaint for paint), send RequestPlace /
-- RequestMove / RequestSell / RequestPaint / RequestPlaceMany / RequestSwap
-- / RequestUndo, wait for BuildResult.
--
--   Build on the HUD's left rail (or B): the rail hides, the camera flies
--   over your plot, your character stands still and the catalog slides up.
--   DONE (top right) or B leaves. Pan with WASD, a right-drag or one
--   finger; zoom with the wheel, I / O or a pinch; turn with Q / E or the
--   turn buttons.
--   Pick a tab and a card: its ghost appears in the middle of the screen.
--   Aim with the mouse (on a phone: drag the ghost, or tap the floor), turn
--   it with R / ROTATE, place it with a click / PLACE (lit only while the
--   ghost is green). It stays picked, so you can place several. Click or
--   tap something you built to MOVE, ROTATE or SELL it (SELL asks SURE?
--   first). CANCEL / BACK or a right click goes back one step. While you
--   place, move or look at something you built, the catalog slides down to
--   its tabs and the action bar sits on its right. A card you can't buy yet
--   says why when tapped. Tap a price tag on land for sale (or the tile) to
--   buy it from above: CANCEL or BUY $750.
--   The Paint tab (last) shows colors and materials instead of cards: pick
--   one or both, tap the things to paint (each shows the new look at once,
--   outlined in gold; tap again to leave it out), then APPLY. BACK puts
--   everything back as it was. Paint is free. A new item comes in the paint
--   you last used on its kind (a dot on its card shows the color).
--   Easier building (D-031, docs/10-EASIER-BUILDING.md): with a wall piece,
--   a seat, a rope or decor picked, click and drag from the ghost for a
--   whole line; with a floor picked, drag to cover an area. Every item it
--   lays shows (green, or red where one can't go) with the total price;
--   let go to build the green ones. On a phone, LINE (or AREA) in the
--   action bar turns the same drag on for a finger on the ghost; PLACE then
--   builds it. A Doorway, Window Wall, Glass Wall or Half Wall aimed at a
--   Wall (or the other way round) snaps onto it in gold: placing it swaps
--   them, paying only the difference. UNDO (top right) or Ctrl+Z takes back
--   your last build actions, newest first (the server keeps 20, for 2
--   minutes each).
--   Floors (D-037, docs/16-FLOORS.md): ▲ ▼ on the left (or Page Up / Page
--   Down) pick the floor you build on: the basement, the ground or Floor 2
--   to 4. Everything above it hides on this screen, the camera rises (or
--   sinks) with it, and tags on the tiles there unlock a floor up ("$1,000,
--   TAP TO UNLOCK") or dig one down ("$1,500, TAP TO DIG"). Up there you lay
--   the floor yourself (D-044): FLOOR (or F) opens the floor tool. Click or
--   tap a room below to floor it in one go (+ WALLS copies its walls up
--   too), or drag any shape; ERASE takes floor up. It must rest on walls,
--   pillars or stairs below (3 squares out at most) or over a walled room:
--   the preview shows green what it lays, red what it can't, and says why.
--   Laying is free. A selected wall, doorway, window or pillar gets UP (or
--   U): the same piece on the floor above.
--
-- The preview runs the same rules as the server (BuildGrid) to tint the
-- ghost green or red and say why. That is only a hint: every change is a
-- request the server checks again and answers on BuildResult. The client
-- never moves a model or money itself.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local BuildPaint = require(Logic:WaitForChild("BuildPaint"))
local BuildView = require(Logic:WaitForChild("BuildView"))
local CatalogCards = require(Logic:WaitForChild("CatalogCards"))
local FloorAreas = require(Logic:WaitForChild("FloorAreas"))
local FloorSupport = require(Logic:WaitForChild("FloorSupport"))
local Format = require(Logic:WaitForChild("Format"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))
local PayoutText = require(Logic:WaitForChild("PayoutText"))
local PaintLook = require(Shared:WaitForChild("PaintLook"))

local BuildCamera = require(script.Parent:WaitForChild("BuildCamera"))
local BuildFx = require(script.Parent:WaitForChild("BuildFx"))
local BuildLand = require(script.Parent:WaitForChild("BuildLand"))
local BuildPreview = require(script.Parent:WaitForChild("BuildPreview"))
local DragPreview = require(script.Parent:WaitForChild("DragPreview"))
local FloorPreview = require(script.Parent:WaitForChild("FloorPreview"))
local ToastController = require(script.Parent:WaitForChild("ToastController"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local ActionBar = require(Ui:WaitForChild("ActionBar"))
local CatalogDrawer = require(Ui:WaitForChild("CatalogDrawer"))
local FloorSwitch = require(Ui:WaitForChild("FloorSwitch"))
local Kit = require(Ui:WaitForChild("Kit"))
local PaintPalette = require(Ui:WaitForChild("PaintPalette"))
local Theme = require(Ui:WaitForChild("Theme"))

type Placement = BuildGrid.Placement
type ItemDef = BuildCatalog.ItemDef
type Mode = "Off" | "Browse" | "Place" | "Selected" | "Move" | "Land" | "Paint" | "Floor"
type RequestKind = "place" | "move" | "rotate" | "sell" | "paint" | "many" | "swap" | "undo" | "floor" | "up"

-- Something picked to paint: its model shows the brush's look on this
-- screen only, outlined in gold, until APPLY or BACK.
type Mark = {
	model: Model,
	itemId: string,
	box: SelectionBox,
}

-- A floor picked to paint upstairs (D-044): a room, or what was laid in one
-- go; its parts show the brush's look over it, outlined in gold.
type FloorPaintMark = {
	level: number,
	rects: { BuildGrid.Rect },
	parts: { BasePart },
}

-- What the client knows about its plot, read from the world (all replicated).
type View = {
	layout: { Placement },
	ownedTiles: number,
	grid: BuildGrid.Context,
	madeAt: number,
}

type Ghost = {
	model: Model,
	body: Part, -- invisible, the item's box: the label hangs on it
	front: Part,
	lane: Part,
	drop: Part, -- a thin line down to the floor under something raised (D-049)
	label: TextLabel,
	items: BuildPreview.Set, -- the real item, tinted (D-031 slice 2)
	paintKey: string, -- what `paint` was worked out for
	paint: BuildPaint.Paint, -- the paint it comes in
}

-- A drag from the ghost (D-031): a line of items or a floor area.
type Drag = {
	itemId: string,
	kind: "line" | "area" | "room",
	start: Placement, -- the ghost when the drag began: always its first item
	pressX: number, -- the cell the drag began on
	pressZ: number,
	toX: number, -- the cell the drag reaches now
	toZ: number,
	offsetX: number, -- from the finger's cell to the cell it drags (phones: it
	offsetZ: number, -- may land off the ghost's middle); 0 for the mouse
	moved: boolean, -- it reached another cell: a drag, not a click
	input: InputObject?, -- the finger, on a phone; nil for the mouse
	done: boolean, -- the finger let go: the drag waits for PLACE (phones)
	waiting: boolean, -- sent: shown as it was until the server answers
	entries: { Placement }, -- what it lays now...
	fit: BuildGrid.Fit, -- ...and which of them can be built
	key: string, -- what `entries` and `fit` were worked out for
}

-- The floor tool's drag (D-044): a rectangle of cells on the floor you
-- build on, from where the mouse went down (or a finger on the picked
-- square) to where it is now.
type FloorDrag = {
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	input: InputObject?, -- the finger, on a phone; nil for the mouse
	moved: boolean, -- it reached another cell: a drag, not a click
	done: boolean, -- the finger let go: LAY lays it (phones)
}

-- What the floor tool would do now, as shown: the room (with its walls) or
-- the square aimed at, or the rectangle dragged. Cells by number on the
-- level (z * cols + x).
type FloorPick = {
	room: boolean, -- over a walled room on the floor below
	x: number, -- the cell aimed at (a room's: where the request points)
	z: number,
	rects: { BuildGrid.Rect }, -- what it covers
	good: { [number]: boolean }, -- the cells it lays (or takes up)
	count: number, -- how many
	bad: { [number]: boolean }, -- the cells it can't change...
	reason: string?, -- ...and why
	walls: BuildGrid.Fit?, -- + WALLS: which of the room's walls go up, and their price...
	wanted: { Placement }?, -- ...of these (BuildGrid.wallsUp)
	layers: { FloorPreview.Layer }, -- what the preview shows
	key: string, -- what it was worked out for
}

local PLOT_TAG = "Plot"
local ROOM_CARD = "room" -- the Room card's id in the Walls tab (D-031 slice 2)
local OWNER_ATTRIBUTE = "OwnerUserId"
local REPLY_TIMEOUT_SECONDS = 3
local AWAY_STUDS = 24 -- how far past your plot's edge build mode still opens (section 4.2)
local VIEW_MAX_AGE_SECONDS = 0.3 -- re-read the plot this often while building
local STATUS_SECONDS = 3
local TAP_MAX_SECONDS = 0.35 -- a longer touch is a camera drag, not a tap
local TAP_MAX_PIXELS = 12
local RAY_LENGTH = 1000
local FOLLOW_PIXELS = 6 -- the mouse moves this far from where placing began before the ghost follows it
local GRAB_PIXELS = 48 -- a finger this near the ghost's middle on screen grabs it (5.5)
local GRAB_STUDS = 0.5 -- ...as does one on the ghost's box, this much bigger all round
local SHAKE_SECONDS = 0.3 -- the ghost shakes when the server says no
local SHAKE_STUDS = 0.35
local WARNING_ID = "BuildUnreachable" -- the sticky toast's id (5.7)
local FLASHES = 3 -- a tap on the warning flashes what guests can't reach this many times
local FLASH_SECONDS = 0.25 -- on, then off, each this long
local LIFTED_FADE = 0.6 -- the item you move fades where it stands (5.5: "item lifted")
local REST_PIXELS = 4 -- the mouse counts as resting while it stays this near one spot...
local REST_SECONDS = 0.15 -- ...for this long: the ghost is then where the player aims
local REST_KEEP_SECONDS = 1.5 -- reaching the buttons this soon after a rest puts the ghost back there
local LANDED_LOOKS = 20 -- look for the model that landed this many times...
local LANDED_LOOK_SECONDS = 0.05 -- ...this far apart (it can reach this screen after the answer)
local PAINT_TAB = "Paint" -- the drawer's last tab: the palette instead of cards (D-030)
local PAINT_FLASHES = 24 -- painted items that flash at most (Roblox draws 31 Highlights at once)

local COLORS = {
	ok = Color3.fromRGB(80, 220, 110),
	bad = Color3.fromRGB(235, 70, 70),
	swap = Color3.fromRGB(255, 200, 40), -- a wall piece about to swap in (D-031)
	lane = Color3.fromRGB(255, 210, 60),
	front = Color3.fromRGB(255, 255, 255),
	below = Color3.fromRGB(120, 200, 255), -- upstairs: where the walls of the floor below stand
	erase = Color3.fromRGB(255, 150, 60), -- floor the floor tool takes up (D-044)
	text = Color3.fromRGB(255, 255, 255),
}

-- One friendly sentence per reason code (BuildCatalog.Reasons); players
-- never see a code. `explain` adds the details for a few of them.
local REASON_TEXT: { [string]: string } = {
	NotYourPlot = "You can only build in your own cinema.",
	LandNotOwned = "Buy this land first.",
	Overlap = "Something is already there.",
	BlocksLane = "Keep the space in front of the counters clear for the line.",
	TooExpensive = "You need more cash for that.",
	LimitReached = "You already have as many of these as you can.",
	NeedsMoreLand = "Buy more land first.",
	NotSellable = "Your cinema needs this. You can move it, not sell it.",
	OutOfBounds = "That is outside your plot.",
	RateLimited = "One thing at a time!",
	Invalid = "That did not work. Try again.",
	-- Client only: the server answers Overlap for these cells (a kept-clear
	-- cell is "taken"), but the player sees white squares, not an item.
	KeepClear = "Keep the white squares clear: guests and players walk in there.",
	-- Client only: ROTATE on a placed item found no turn that fits there.
	NoRoomToTurn = "No room to turn it here. Press MOVE, then ROTATE.",
	-- Client only: the Paint tab (D-030).
	NotPaintable = "That can't be painted.",
	NoBrush = "Pick a color or a material first.",
	-- Undo (D-031).
	NothingToUndo = "Nothing to undo.",
	CantUndo = "That can't be undone any more.",
	-- Floors (D-037) and floors you lay (D-044).
	NeedsFloor = "Unlock this floor first: tap a price tag on its tiles.",
	GroundOnly = "Counters stay on the ground floor, where guests come in.",
	BlocksStairs = "Keep the stairs, their landings and the opening over them clear.",
	NoFloorAbove = "Stairs need floor laid above where they arrive.",
	FloorNotLaid = "Lay a floor here first: press FLOOR.",
	NeedsSupport = "Needs support: build a wall or a pillar under it.",
	FloorInUse = "Something stands on that floor: move it first.",
	NotARoom = "That's not a walled room: drag to lay a floor there.",
	HoldsFloor = "It holds up the floor above. Add a pillar near it first, or take that floor up.",
	-- Wall heights and pieces on top of walls (D-053).
	HoldsUp = "Something stands on top of it. Move or sell that first.",
	NotOnWall = "On top, it needs a wall under all of it, all one height.",
	TooTall = "Too tall to fit on top of that wall. Make the wall shorter, or use a smaller piece.",
	-- Gamepasses (D-059).
	NeedsPass = "That paint comes with Star Paint, in the Shop.",
	-- Awards (D-093); explain names the goal.
	NeedsGoal = "That award is still to be won: follow your goals.",
}

local player = Players.LocalPlayer
local settings = BuildCatalog.settings
local tools = BuildCatalog.tools -- drags, swaps and undo (D-031)
local params =
	BuildGrid.paramsFor(Config.Land.cols, Config.Land.rows, Config.Land.tileSize, settings.cellSize)

-- BuildGrid only needs the shape of each item: list the catalog in its type.
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end

local BuildController = {}

local mode: Mode = "Off"
local plot: Model? = nil
local base: BasePart? = nil
local view: View? = nil
local pickedId: string? = nil -- the catalog item being placed
local selectedId: number? = nil -- placedId of the item picked in the world
local aimX, aimZ = 0, 0 -- the cell under the pointer (the ghost's middle)
local hasAim = false
local rotation = 0
local lastRotation: { [string]: number } = {}
local ghost: Ghost? = nil
local guides: Folder? = nil -- yellow line spaces and white kept-clear cells
local guidesKey: string? = nil -- what the guides show now, to redraw only on a change
local selectionBox: SelectionBox? = nil
-- The request the server hasn't answered yet; `target` is where a placed,
-- moved or turned item should land (its placedId is 0 for a new one).
-- A paint or undo request has no item: its itemId is "". A drag's request
-- keeps what it builds in `batch`; a sell remembers whether it was a starter
-- piece (`gift`, D-056) so the answer says "removed", not "sold".
local pending: {
	id: number,
	kind: RequestKind,
	itemId: string,
	target: Placement?,
	batch: { Placement }?,
	gift: boolean?,
}? =
	nil
local nextRequestId = 0
local sellAsking = false -- SELL's question is open: the bar shows KEEP and SELL +$X (5.5)
local currentTab = BuildCatalog.categories[1]
local statusToken = 0
local statusHeld = false -- the status line stays until the next one (a question, a hint)
local touches: { [InputObject]: { position: Vector3, at: number } } = {}
-- Placing with a mouse: where it was when placing began; the ghost follows
-- it once it moves (so it does not jump to the card you clicked).
local mouseAnchor: Vector2? = nil
-- Where the mouse last rested while placing, and the ghost's cell then: on
-- the way to the action bar the ghost follows the mouse across the floor,
-- so reaching a button puts it back there (placing test, note 1).
local restSpot: Vector2? = nil
local restSince = 0
local restAim: { x: number, z: number, at: number }? = nil
local wasOverButtons = false
-- Placing with a finger on the ghost (5.5): where the drag started.
local ghostDrag: { input: InputObject, fromX: number, fromZ: number, aimX: number, aimZ: number }? = nil
local claimed: { [InputObject]: boolean } = {} -- fingers on the ghost: never taps or camera drags
local ghostOk: boolean? = nil -- the ghost's tint as last drawn (PLACE is off while red)
local ghostReason: string? = nil
local shakeUntil = 0
local lifted: Model? = nil -- the item being moved, faded on this screen only
local landAsk: BuildLand.Tile? = nil -- the tile for sale whose question is open (5.6)
local landAfford: boolean? = nil -- whether you could pay for it, as last asked
local warningShown: string? = nil -- the warning that stays, as shown (5.7)
local flashing: Folder? = nil -- red boxes on what guests can't reach, while they flash
-- The Paint tab (D-030): what painting does to each side (it stays picked
-- for the session), what is picked to paint (by placedId), the item tab to
-- go back to, and the paint you last applied to each kind of item (a new
-- one comes in it).
local brush: BuildPaint.Brush = { color = BuildPaint.KEEP, finish = BuildPaint.KEEP }
local marks: { [number]: Mark } = {}
local itemTab = BuildCatalog.categories[1]
local rememberedPaint: { [string]: BuildPaint.Paint } = {}
-- Easier building (D-031): the drag in progress, and whether a finger on the
-- ghost draws a line or area (phones; LINE / AREA in the action bar).
local drag: Drag? = nil
local lineMode = false

local started = false
local changedListeners: { (open: boolean) -> () } = {}
local tooExpensiveListeners: { () -> () } = {}

-- Set in start().
local remotes: Folder
local gui: ScreenGui
local drawer: CatalogDrawer.Drawer -- the catalog, bottom (Ui/CatalogDrawer)
local bar: ActionBar.Bar -- the buttons above the catalog, right (Ui/ActionBar)
local topBar: Frame -- UNDO, turn buttons and DONE, top right
local undoButton: TextButton? = nil -- in the top bar (D-031)
local paintPalette: PaintPalette.Palette -- the Paint tab's chips, in the drawer's body

-- Defined further down.
local hintFor: () -> string? -- what to do now, while placing or moving
local setMode: (newMode: Mode) -> ()
local refreshActions: () -> ()
local refreshCatalog: () -> ()
local buildItemButtons: () -> ()

-- Easier building (D-031) keeps its functions in these tables, filled in
-- further down, instead of a local each: Luau allows 200 locals in one
-- function, this file's main chunk included, and it is close to that
-- (tests/Compile.spec.luau compiles every file to catch it).
local Drags = {} :: { -- a line, a floor area or a room, dragged from the ghost
	room: boolean, -- the Room card is picked: a drag walls a rectangle (slice 2)
	kindOf: (itemId: string?) -> ("line" | "area" | "room")?,
	reach: (to: number, low: number, high: number, forward: boolean) -> (number, number),
	entries: (current: View, d: Drag) -> { Placement },
	boxes: (d: Drag) -> { DragPreview.Box },
	reason: (d: Drag) -> string?,
	label: (d: Drag) -> (string, Color3),
	refresh: () -> (),
	clear: () -> (),
	begin: (input: InputObject?) -> boolean,
	moveTo: (x: number, z: number) -> (),
	turn: () -> (),
	send: () -> (),
	pop: (batch: { Placement }?) -> (),
}
local Swaps = {} :: { -- a wall piece, or a style (D-043), swapped in for the one it aims at
	target: (current: View) -> Placement?,
	placement: (target: Placement, itemId: string) -> Placement,
	evaluate: (current: View, target: Placement, itemId: string) -> (boolean, string?, number?),
	kindName: (def: ItemDef) -> string,
	partnerName: (def: ItemDef?) -> string,
	styleCost: (layout: { Placement }, def: ItemDef) -> number?,
}
local Chips = {} :: { -- the chips under the tabs (D-043, docs/21 section 6)
	byTab: { [string]: string? }, -- the picked chip of each tab: a group, or none for ALL
	of: (category: string) -> { string }?,
	pick: (group: string?) -> (),
}
Chips.byTab = {}
local Undo = {} :: { -- UNDO and Ctrl+Z
	can: () -> boolean,
	refresh: () -> (),
	text: (info: unknown) -> string,
	run: () -> (),
}
local Copy = {} :: { -- COPY: more of a placed item, turned and painted like it (slice 2)
	itemId: string?, -- what is being copied (nil: placing from the catalog)
	paint: BuildPaint.Paint?, -- ...in the paint of the one copied
	paintFor: (itemId: string) -> BuildPaint.Paint,
	can: (itemId: string) -> boolean,
	why: (itemId: string) -> (),
	start: () -> (),
	press: () -> (),
}
local Floors = {} :: { -- the floor you build on (D-037, docs/16-FLOORS.md)
	level: number, -- 0 the ground, 1 to 3 Floor 2 to 4, -1 the basement
	bought: { [string]: boolean }, -- floor tiles bought (unlocked), "col,row,level" (LandGrid.floorKey), as last read
	areas: { FloorAreas.Area }, -- the floor laid upstairs (D-044), from the plot's "Floors" folder
	areasText: string, -- ...its "Areas" attribute, as last read
	boughtKey: string, -- `bought` in one line, sorted: to see it changed
	laid: { [number]: boolean }, -- ...its cells (BuildGrid.laidCells)
	switch: FloorSwitch.Switch?, -- ▲ the floor's name ▼, on the left
	hidden: { [Instance]: boolean }, -- models, slabs and land hidden on this screen: above the level built on
	paused: { [Instance]: boolean }, -- their lights, signs and effects turned off meanwhile
	lift: (level: number?) -> number,
	name: (level: number) -> string,
	range: () -> (number, number),
	read: (folder: Instance?) -> { [string]: boolean },
	price: (current: View) -> number,
	go: (delta: number) -> (),
	refresh: () -> (),
	hide: () -> (),
	fade: (instance: Instance, hidden: boolean) -> (),
	showAll: () -> (),
}
local FloorTool = {} :: { -- FLOOR upstairs: floors you lay (D-044, docs/16-FLOORS.md)
	erase: boolean, -- ERASE on: it takes floor up
	walls: boolean, -- + WALLS on: a room's walls go up onto its new floor
	drag: FloorDrag?,
	pick: FloorPick?, -- as last shown
	waiting: boolean, -- sent: shown as it was until the server answers
	sent: { rects: { BuildGrid.Rect }, erase: boolean }?, -- what the request covers, for the note and the pop
	wanted: { Placement }?, -- the walls wallsFit last worked out
	held: { key: string, cells: { [number]: boolean }, holds: { [number]: boolean } }?,
	dropped: { key: string, drops: boolean }?, -- the last answer of `drops`
	keeps: number?, -- the red squares showKeeps shows, while they show (its token)
	flashes: number, -- how many times showKeeps has shown them (the next token)
	paints: { [string]: FloorPaintMark }, -- floors picked in the Paint tab, by their cells
	paintFolder: Folder?,
	start: () -> (),
	toggle: () -> (),
	support: (current: View) -> ({ [number]: boolean }, { [number]: boolean }),
	rectOf: (d: FloorDrag) -> BuildGrid.Rect,
	wallsFit: (current: View, room: { [number]: boolean }, good: { [number]: boolean }) -> BuildGrid.Fit,
	work: (current: View) -> FloorPick?,
	label: (pick: FloorPick) -> (string, Color3),
	refresh: () -> (),
	clear: () -> (),
	press: (input: InputObject?) -> (),
	claim: (input: InputObject) -> boolean,
	moveTo: (x: number, z: number) -> (),
	release: (input: InputObject?) -> (),
	send: () -> (),
	answered: (ok: boolean, info: unknown) -> (),
	hint: () -> string,
	actions: () -> { ActionBar.Action },
	upPlacement: (current: View) -> Placement?,
	up: () -> (),
	unlaid: (current: View, level: number) -> { [number]: boolean },
	drops: (current: View, goneId: number, instead: Placement?) -> boolean,
	showKeeps: (goneId: number, instead: Placement?) -> (),
	paintTarget: (current: View, x: number, z: number) -> { BuildGrid.Rect }?,
	paintTap: (ray: Ray) -> (),
	showPaint: () -> (),
	clearPaint: () -> (),
	paintCount: () -> number,
	paintList: () -> { number },
	paintDone: () -> number,
}
local Warning = {} :: { -- the warning that stays while guests can't reach something (5.7)
	list: (plotModel: Model) -> string?,
	flash: () -> (),
	update: () -> (),
}
local Rest = {} :: { -- where the mouse last rested while placing (placing test, note 1)
	remember: (now: number) -> (),
	note: (at: Vector2, now: number) -> (),
	back: (now: number) -> (),
	forget: () -> (),
}
local Height = {} :: { -- ▲ ▼ (T, G): height for lights and decor (D-049), walls (D-053)
	value: number, -- studs the ghost is raised now (below 0: lowered); a wall piece: how tall it stands
	byItem: { [string]: number }, -- the height last set for each item, like lastRotation
	onTop: boolean, -- ▲ on a wall the picked piece would swap with: on top of it instead (D-053)
	shown: string, -- what the ghost does now: "floor", "top" (on a wall) or "swap" (D-053)
	wall: number?, -- the wall piece the pointer is on, when the ghost aims there (D-053)
	switch: FloorSwitch.Switch?, -- ▲ HEIGHT ▼, left of the action bar
	itemId: () -> string?,
	clamp: (itemId: string, value: number) -> number,
	start: (itemId: string, value: number?) -> (),
	step: (delta: number) -> (),
	apply: (placements: { Placement }) -> (),
	refresh: () -> (),
	show: (shown: string) -> (),
	stateOf: (current: View, placement: Placement, movingId: number?) -> (string, Placement?),
	stack: (current: View, def: ItemDef, placement: Placement, movingId: number?) -> Placement?,
	wallAim: (ray: Ray) -> (number?, number?),
	topHint: () -> string,
}
Height.value = 0
Height.byItem = {}
Height.onTop = false
Height.shown = "floor"
Drags.room = false
Floors.level = 0
Floors.bought = {}
Floors.areas = {}
Floors.areasText = ""
Floors.boughtKey = ""
Floors.laid = {}
Floors.hidden = {}
Floors.paused = {}
FloorTool.erase = false
FloorTool.walls = false
FloorTool.waiting = false
FloorTool.flashes = 0
FloorTool.paints = {}

-- READING THE PLOT -------------------------------------------------------------

local function findMyPlot(): (Model?, BasePart?)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		if instance:IsA("Model") and instance:GetAttribute(OWNER_ATTRIBUTE) == player.UserId then
			local candidate = instance.PrimaryPart or instance:FindFirstChild("Base")
			if candidate and candidate:IsA("BasePart") then
				return instance, candidate
			end
		end
	end
	return nil, nil
end

-- An item's paint as the server last set it (the model's attributes; none
-- means its own look).
local function paintOf(model: Instance): BuildPaint.Paint
	local color, finish = model:GetAttribute("Color"), model:GetAttribute("Finish")
	return {
		color = if type(color) == "string" then color else nil,
		finish = if type(finish) == "string" then finish else nil,
	}
end

-- The placed items, from the attributes the server puts on each model.
local function readLayout(folder: Instance?): { Placement }
	local layout: { Placement } = {}
	if folder == nil then
		return layout
	end
	for _, child in folder:GetChildren() do
		local itemId, placedId = child:GetAttribute("ItemId"), child:GetAttribute("PlacedId")
		local x, z, turn =
			child:GetAttribute("GridX"), child:GetAttribute("GridZ"), child:GetAttribute("Rotation")
		if
			type(itemId) == "string"
			and type(placedId) == "number"
			and type(x) == "number"
			and type(z) == "number"
			and type(turn) == "number"
		then
			local paint = paintOf(child)
			local level = child:GetAttribute("Level") -- nil on the ground (D-037)
			local raised = child:GetAttribute("Lift") -- nil where it stands (D-049)
			local tall = child:GetAttribute("Tall") -- nil: its own height (D-053)
			table.insert(layout, {
				placedId = placedId,
				itemId = itemId,
				x = x,
				z = z,
				rotation = turn,
				color = paint.color,
				finish = paint.finish,
				level = if type(level) == "number" and level ~= 0 then level else nil,
				lift = if type(raised) == "number" and raised ~= 0 then raised else nil,
				tall = if type(tall) == "number" then tall else nil,
				gift = if child:GetAttribute("Gift") == true then true else nil, -- a starter piece (D-056)
			})
		end
	end
	return layout
end

-- Owned land, from the tiles' "Owned" attributes (Land.luau).
local function readOwned(folder: Instance?): ({ [string]: boolean }, number)
	local owned: { [string]: boolean } = {}
	local count = 0
	if folder == nil then
		return owned, count
	end
	for _, tile in folder:GetChildren() do
		local col, row = tile:GetAttribute("Col"), tile:GetAttribute("Row")
		if tile:GetAttribute("Owned") == true and type(col) == "number" and type(row) == "number" then
			owned[LandGrid.key(col, row)] = true
			count += 1
		end
	end
	return owned, count
end

-- The floor tiles bought over and under each land tile, from its "TopFloor"
-- and "BottomFloor" attributes (Land.luau): "col,row,level" keys.
function Floors.read(folder: Instance?): { [string]: boolean }
	local bought: { [string]: boolean } = {}
	if folder == nil then
		return bought
	end
	for _, tile in folder:GetChildren() do
		local col, row = tile:GetAttribute("Col"), tile:GetAttribute("Row")
		local top, bottom = tile:GetAttribute("TopFloor"), tile:GetAttribute("BottomFloor")
		if type(col) == "number" and type(row) == "number" then
			for level = 1, if type(top) == "number" then math.min(top, settings.topLevel) else 0 do
				bought[LandGrid.floorKey(col, row, level)] = true
			end
			for level = -1, if type(bottom) == "number" then math.max(bottom, settings.bottomLevel) else 0, -1 do
				bought[LandGrid.floorKey(col, row, level)] = true
			end
		end
	end
	return bought
end

-- Cells kept clear around the plot's markers (the same rule as Build.luau).
local function readReserved(plotModel: Model, basePart: BasePart): { [number]: boolean }
	local reserved: { [number]: boolean } = {}
	local markers = plotModel:FindFirstChild("Markers")
	for _, name in settings.clearMarkers do
		local marker = markers and markers:FindFirstChild(name)
		if marker and marker:IsA("BasePart") then
			local spot = basePart.CFrame:PointToObjectSpace(marker.Position)
			local x, z = BuildGrid.cellAt(params, spot.X, spot.Z)
			BuildGrid.reserveAround(params, reserved, x, z, settings.keepClear)
		end
	end
	return reserved
end

local function getView(): View?
	local plotModel, basePart = plot, base
	if plotModel == nil or basePart == nil then
		return nil
	end
	local now = os.clock()
	local current = view
	if current and now - current.madeAt < VIEW_MAX_AGE_SECONDS then
		return current
	end
	local layout = readLayout(plotModel:FindFirstChild("Layout"))
	local owned, ownedTiles = readOwned(plotModel:FindFirstChild("Land"))
	Floors.bought = Floors.read(plotModel:FindFirstChild("Land"))
	local tiles: { string } = {}
	for tile in Floors.bought do
		table.insert(tiles, tile)
	end
	table.sort(tiles)
	Floors.boughtKey = table.concat(tiles, ";")
	-- Where the floor is laid upstairs (D-044): read again only when it changed.
	local slabs = plotModel:FindFirstChild("Floors")
	local text = if slabs then slabs:GetAttribute("Areas") else nil
	local areasText = if type(text) == "string" then text else ""
	if areasText ~= Floors.areasText then
		Floors.areasText = areasText
		Floors.areas = FloorAreas.fromText(areasText)
		Floors.laid = BuildGrid.laidCells(params, Floors.areas)
	end
	local fresh: View = {
		layout = layout,
		ownedTiles = ownedTiles,
		grid = {
			owned = owned,
			occupancy = BuildGrid.occupancy(params, catalog, layout),
			reserved = readReserved(plotModel, basePart),
			upper = {
				land = Floors.bought,
				top = settings.topLevel,
				bottom = settings.bottomLevel,
				laid = Floors.laid,
			},
			level = if Floors.level ~= 0 then Floors.level else nil, -- drags build on it
		},
		madeAt = now,
	}
	view = fresh
	return fresh
end

-- How tall a wall is drawn where it would stand: up to the floor over it,
-- or to the wall on top of it (D-049), as tall as ▲ ▼ made it, or from the
-- wall it sits on up to the ceiling (D-053), as the server draws it
-- (BuildItems.create, docs/16-FLOORS.md slice F3).
local function ceilingOf(current: View, def: BuildCatalog.ItemDef, placement: Placement): number?
	if not def.toCeiling then
		return nil
	end
	local reach = BuildGrid.wallReach(params, current.grid.upper, current.grid.occupancy, def, placement)
	local level = BuildGrid.levelOf(placement)
	return BuildCatalog.wallHeight(level, reach, BuildGrid.liftOf(placement), placement.tall, def.tallMin)
end

local function cash(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Cash")
	return if value and value:IsA("NumberValue") then value.Value else 0
end

local function money(amount: number): string
	return `${PayoutText.withCommas(amount)}`
end

local function modelOf(placedId: number): Model?
	local folder = plot and plot:FindFirstChild("Layout")
	if folder == nil then
		return nil
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("PlacedId") == placedId then
			return child
		end
	end
	return nil
end

local function placementOf(current: View, placedId: number): Placement?
	return (BuildGrid.find(current.layout, placedId))
end

-- RULES (a preview of what the server will say) -------------------------------

-- Same checks, same order as Build.luau: limits, then the spot, then cash.
local function evaluate(current: View, placement: Placement, movingId: number?): (boolean, string?)
	local def = BuildCatalog.byId[placement.itemId]
	if def == nil then
		return false, "Invalid"
	end
	if movingId == nil then
		local ok, reason =
			BuildGrid.canAdd(catalog, current.layout, def.id, current.ownedTiles, settings.maxItems)
		if not ok then
			return false, reason
		end
	end
	local fits, reason = BuildGrid.check(params, catalog, current.grid, placement, movingId)
	if not fits then
		if reason == "Overlap" and not def.floor and BuildGrid.levelOf(placement) == 0 then
			local rect = BuildGrid.footprint(def, placement)
			for z = rect.z0, rect.z1 - 1 do
				for x = rect.x0, rect.x1 - 1 do
					if current.grid.reserved[BuildGrid.cellIndex(params, x, z)] then
						return false, "KeepClear"
					end
				end
			end
		end
		return false, reason
	end
	local moving = if movingId ~= nil then placementOf(current, movingId) else nil
	if moving and BuildGrid.holdsUp(params, catalog, current.grid.occupancy, moving, placement) then
		return false, "HoldsUp" -- a wall piece on top of it (D-053): the server checks it next
	end
	if movingId ~= nil and FloorTool.drops(current, movingId, placement) then
		return false, "HoldsFloor" -- the server checks it after the spot too
	end
	if movingId == nil then
		local price = BuildGrid.priceFor(def, BuildGrid.countKind(catalog, current.layout, def.id))
		if price == nil or price > cash() then
			return false, "TooExpensive"
		end
	end
	return true, nil
end

-- What a style's kind is called (D-043): "ticket booth" for every style
-- of the Ticket Booth.
function Swaps.kindName(def: ItemDef): string
	local plain = if def.styleOf then BuildCatalog.byId[def.styleOf] else nil
	return string.lower(if plain then plain.name else def.name)
end

-- What a wall piece can be swapped in for (D-031, D-043): a piece swaps
-- only with one as wide, so a Slim Window goes into a short wall and an
-- Arch Doorway into another wide doorway.
function Swaps.partnerName(def: ItemDef?): string
	local width = if def then def.width else 4
	if width == 2 then
		return "a short wall"
	elseif width == 6 then
		return "a wide doorway"
	end
	return "a wall"
end

local function explain(reason: string?, itemId: string?): string
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	if reason == "NeedsGoal" and def then
		local number, goal = BuildController.awardGoal(def.id)
		if number and goal then
			return `Goal {number} wins {def.name}: {goal}.`
		end
	end
	local current = getView()
	if reason == "LimitReached" and current and #current.layout >= settings.maxItems then
		local full = `Your cinema holds at most {settings.maxItems} things.`
		-- A wall piece or a style can still take another's place (D-031, D-043): say how.
		if def and def.styleOf then
			return `{full} Aim at your {Swaps.kindName(def)} to swap this in.`
		end
		return if itemId and tools.swap[itemId]
			then `{full} Aim at {Swaps.partnerName(def)} to swap this in.`
			else full
	end
	if reason == "LimitReached" and def and def.styleOf then
		return `Aim at your {Swaps.kindName(def)} to swap in the {def.name}.`
	end
	if def and current then
		local count = BuildGrid.countKind(catalog, current.layout, def.id)
		local landNeeded = def.landNeeded
		local needed = if landNeeded then landNeeded[count + 1] else nil
		if reason == "NeedsMoreLand" and needed then
			-- One tile short, and a tag wears FITS A SCREEN: that tile is
			-- the one to buy (PR 65 test, finding 3; D-065).
			if def.audience and needed == current.ownedTiles + 1 and BuildLand.hasSigns() then
				return `Buy the land tile marked FITS A SCREEN to add {def.name} #{count + 1}.`
			end
			return `Own {needed} land tiles to add {def.name} #{count + 1} (you own {current.ownedTiles}).`
		end
		if reason == "NotSellable" and def.audience and def.sellable then
			return "Your cinema needs at least one screen. You can move it, not sell it."
		end
		if reason == "LimitReached" and def.seats then
			local screen = BuildCatalog.byId.screen
			local perScreen = if screen and screen.audience then screen.audience else 24
			return `Each screen seats {perScreen}. Add a screen for more seats.`
		end
	end
	return REASON_TEXT[reason or "Invalid"] or REASON_TEXT.Invalid
end

-- STATUS LINE ------------------------------------------------------------------

-- One line just above the catalog, near the thumbs (the top centre is the
-- toasts'). It rides on the drawer, so it shows only in build mode.
-- `hold`: stays until the next status (SELL's question stays while it is
-- open); otherwise it goes after a few seconds.
local function status(text: string, color: Color3?, hold: boolean?)
	statusToken += 1
	local token = statusToken
	local statusLabel = drawer.status
	statusLabel.Text = text
	statusLabel.TextColor3 = color or COLORS.text
	statusLabel.Visible = text ~= ""
	statusHeld = hold == true
	if hold then
		return
	end
	task.delay(STATUS_SECONDS, function()
		if statusToken == token then
			-- While placing or moving, what to do comes back (catalog test
			-- note 4: a slow reader lost it).
			local hint = hintFor()
			if hint then
				status(hint, nil, true)
			else
				statusLabel.Visible = false
			end
		end
	end)
end

-- Closes SELL's question, if it is open, and the question's text with it.
local function stopAsking()
	if sellAsking then
		sellAsking = false
		status("")
	end
end

-- The layout as BuildPaint reads it, made once for a whole tab of cards.
local function paintedItems(): { BuildPaint.PaintedItem }
	local items: { BuildPaint.PaintedItem } = {}
	local current = getView()
	if current then
		for _, placed in current.layout do
			table.insert(items, placed)
		end
	end
	return items
end

-- The paint a new `itemId` comes in (section 4, step 6): what you last
-- painted its kind with, else the newest one's, else its own look.
local function paintForNew(itemId: string, items: { BuildPaint.PaintedItem }): BuildPaint.Paint
	local def = BuildCatalog.byId[itemId]
	if def == nil or not def.paintable then
		return { color = nil, finish = nil }
	end
	return BuildPaint.forNew(itemId, rememberedPaint, items)
end

-- The paint a new `itemId` comes in now: the copied one's while copying it
-- (COPY, slice 2), else as above.
function Copy.paintFor(itemId: string): BuildPaint.Paint
	local copied = Copy.paint
	if copied and Copy.itemId == itemId then
		return copied
	end
	return paintForNew(itemId, paintedItems())
end

-- GHOST (the real item, tinted: D-031 slice 2) -----------------------------------

local function ghostPart(parent: Instance, name: string, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency
	part.Size = Vector3.new(1, 1, 1)
	part.Parent = parent
	return part
end

-- Lays `part` flat on the plot floor over the cells of `rect`, `lift` studs up
-- (carpets are 0.1 tall, so guides float just above them).
local function onCells(
	part: BasePart,
	basePart: BasePart,
	rect: BuildGrid.Rect,
	lift: number,
	thickness: number
)
	local cx = ((rect.x0 + rect.x1) / 2 - params.cols / 2) * params.cellSize
	local cz = ((rect.z0 + rect.z1) / 2 - params.rows / 2) * params.cellSize
	part.Size =
		Vector3.new((rect.x1 - rect.x0) * params.cellSize, thickness, (rect.z1 - rect.z0) * params.cellSize)
	part.CFrame = basePart.CFrame * CFrame.new(cx, basePart.Size.Y / 2 + lift, cz)
end

local function makeGhost(): Ghost
	local model = Instance.new("Model")
	model.Name = "BuildGhost"
	local body = ghostPart(model, "Body", COLORS.ok, 1) -- the real item shows instead
	local front = ghostPart(model, "Front", COLORS.front, 0.2) -- shows which way it faces
	local lane = ghostPart(model, "Lane", COLORS.lane, 0.7) -- a counter's line space
	local drop = ghostPart(model, "Drop", COLORS.front, 1) -- under something raised (D-049)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(320, 56)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT
	label.TextScaled = true
	Kit.outline(label, 40)
	label.Parent = billboard
	billboard.Parent = body
	model.Parent = Workspace -- made on the client, so only this player sees it
	local items = BuildPreview.new("BuildGhostItem", {
		ok = COLORS.ok,
		bad = COLORS.bad,
		swap = COLORS.swap,
		wait = COLORS.front,
	})
	return {
		model = model,
		body = body,
		front = front,
		lane = lane,
		drop = drop,
		label = label,
		items = items,
		paintKey = "",
		paint = { color = nil, finish = nil },
	}
end

local function hideGhost()
	if ghost then
		ghost.items.destroy()
		ghost.model:Destroy()
		ghost = nil
	end
end

-- Where the ghost is now: the picked item (or the one being moved) with its
-- middle on the aimed cell.
local function ghostPlacement(current: View): (Placement?, number?)
	if not hasAim then
		return nil, nil
	end
	local itemId: string? = nil
	local movingId: number? = nil
	if mode == "Place" then
		itemId = pickedId
	elseif mode == "Move" and selectedId then
		local placed = placementOf(current, selectedId)
		if placed then
			itemId = placed.itemId
			movingId = placed.placedId
		end
	end
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	if def == nil then
		return nil, nil
	end
	local x, z = BuildGrid.anchorAt(def, rotation, aimX, aimZ)
	-- On the floor you build on: an item being moved goes there too (D-037).
	local level = if Floors.level ~= 0 then Floors.level else nil
	-- As high as ▲ ▼ set it, if it goes up and down (D-049), or as tall,
	-- for a wall piece (D-053).
	local raised = if BuildGrid.canLift(def) then Height.clamp(def.id, Height.value) else 0
	local tall = if BuildGrid.canTall(def) then Height.clamp(def.id, Height.value) else def.height
	local placement: Placement = {
		placedId = movingId or 0,
		itemId = def.id,
		x = x,
		z = z,
		rotation = rotation,
		level = level,
		lift = if raised ~= 0 then raised else nil,
		tall = if tall ~= def.height then tall else nil,
	}
	-- Aimed at a wall it can go on top of: there instead (D-053).
	return Height.stack(current, def, placement, movingId) or placement, movingId
end

-- With a wall piece picked, the wall piece of the same size it aims at, if
-- any (D-031): placing the ghost there swaps them.
function Swaps.target(current: View): Placement?
	local itemId = pickedId
	if mode ~= "Place" or itemId == nil or not hasAim then
		return nil
	end
	return BuildGrid.swapTargetAt(params, catalog, tools, current.grid, current.layout, itemId, aimX, aimZ)
end

-- `itemId` where `target` stands, as the server swaps it in: as tall as
-- the old piece, if it can be (D-053).
function Swaps.placement(target: Placement, itemId: string): Placement
	local def = catalog[itemId]
	return {
		placedId = 0,
		itemId = itemId,
		x = target.x,
		z = target.z,
		rotation = target.rotation,
		level = target.level,
		tall = if def and BuildGrid.isTall(def, target.tall, target.lift) then target.tall else nil,
	}
end

-- Whether a swap onto `target` can happen now, as the server will check it.
function Swaps.evaluate(current: View, target: Placement, itemId: string): (boolean, string?, number?)
	local price = BuildGrid.swapPrice(catalog, current.layout, target, itemId)
	if price == nil then
		return false, "LimitReached", nil
	end
	local swapped = Swaps.placement(target, itemId)
	if BuildGrid.holdsUp(params, catalog, current.grid.occupancy, target, swapped) then
		return false, "HoldsUp", price -- what stands on it would end up in the air or in it (D-053)
	end
	if FloorTool.drops(current, target.placedId, swapped) then
		return false, "HoldsFloor", price -- a half wall holds no floor up
	end
	if price > cash() then
		return false, "TooExpensive", price
	end
	return true, nil, price
end

local function drawGhost()
	local current = getView()
	local basePart = base
	if current == nil or basePart == nil or (mode ~= "Place" and mode ~= "Move") then
		hideGhost()
		return
	end
	local dragging = drag
	if dragging and dragging.moved then
		hideGhost() -- the drag's own boxes show instead (DragPreview)
		Height.show("floor") -- a line stands on the floor (D-053)
		return
	end
	local placement, movingId = ghostPlacement(current)
	-- Aimed at a wall piece it can swap with: it snaps onto it (D-031),
	-- unless it sits on top of that wall (D-053).
	local shown: string, swapping: Placement? = "floor", nil
	if placement then
		shown, swapping = Height.stateOf(current, placement, movingId)
	end
	if placement and swapping then
		placement = Swaps.placement(swapping, placement.itemId)
	end
	Height.show(shown)
	local onTop = shown == "top"
	local def = if placement then BuildCatalog.byId[placement.itemId] else nil
	if placement == nil or def == nil then
		hideGhost()
		if ghostOk ~= false then -- nothing to place yet: PLACE is off
			ghostOk, ghostReason = false, nil
			refreshActions()
		end
		return
	end
	local g = ghost or makeGhost()
	ghost = g
	local ok, reason = evaluate(current, placement, movingId)
	local swapPrice: number? = nil
	if swapping then
		ok, reason, swapPrice = Swaps.evaluate(current, swapping, placement.itemId)
	end
	local waiting = pending ~= nil
		and (pending.kind == "place" or pending.kind == "move" or pending.kind == "swap")
	if not waiting and (ok ~= ghostOk or reason ~= ghostReason) then
		ghostOk, ghostReason = ok, reason
		refreshActions() -- PLACE turns on or off with the tint
	end
	local cx, cz = BuildGrid.centreStuds(params, def, placement)
	local up = Floors.lift(placement.level)
	local raised = BuildGrid.liftOf(placement) -- D-049
	local floor = basePart.CFrame
		* CFrame.new(cx, basePart.Size.Y / 2 + up + raised, cz)
		* CFrame.Angles(0, placement.rotation * math.pi / 2, 0)
	local now = os.clock()
	if now < shakeUntil then -- the server said no: a quick shake side to side
		floor *= CFrame.new(math.sin(now * 70) * SHAKE_STUDS, 0, 0)
	end
	local width, depth = def.width * params.cellSize, def.depth * params.cellSize
	local ceiling = ceilingOf(current, def, placement) -- a wall as tall as it will be (D-049, D-053)
	local height = math.max(ceiling or def.height, 0.4)
	g.body.Size = Vector3.new(width, height, depth)
	g.body.CFrame = floor * CFrame.new(0, height / 2, 0)
	-- The item itself, in the paint it will come in (the one it has when
	-- moving it, the wall's when swapping into it), tinted like the label.
	local keeps = movingId or (if swapping then swapping.placedId else nil)
	local paintKey = `{def.id}|{keeps or 0}|{current.madeAt}|{Copy.itemId or ""}`
	if paintKey ~= g.paintKey then
		g.paintKey = paintKey
		local model = if keeps then modelOf(keeps) else nil
		g.paint = if model then paintOf(model) else Copy.paintFor(def.id)
	end
	g.items.show({
		{
			itemId = def.id,
			color = g.paint.color,
			finish = g.paint.finish,
			cframe = floor,
			tint = if waiting then "wait" elseif not ok then "bad" elseif swapping then "swap" else "ok",
			ceiling = ceiling,
		},
	})
	g.front.Size = Vector3.new(width, 0.3, 0.6)
	g.front.CFrame = floor * CFrame.new(0, 0.15, -depth / 2 - 0.3)
	local lane = BuildGrid.laneRect(def, placement)
	if lane then
		onCells(g.lane, basePart, lane, up + 0.1, 0.2)
		g.lane.Transparency = 0.7
	else
		g.lane.Transparency = 1
	end
	-- Raised off its floor (D-049): a thin line down to the floor shows
	-- where it stands, and how high.
	local lowest = if BuildGrid.canLift(def) then BuildGrid.spanOf(def, placement) else 0
	if lowest > 0.5 and not onTop then -- (on a wall, the wall shows where)
		g.drop.Size = Vector3.new(0.2, lowest, 0.2)
		g.drop.CFrame = floor * CFrame.new(0, lowest / 2 - raised, 0)
		g.drop.Transparency = 0.35
	else
		g.drop.Transparency = 1
	end
	if waiting then
		g.label.Text = "..."
	elseif not ok then
		g.label.Text = explain(reason, def.id)
	elseif movingId then
		g.label.Text = if onTop then "Move here, on top" else "Move here"
	elseif swapping and swapPrice then
		g.label.Text = if swapPrice >= 0
			then `Swap in {def.name}: {money(swapPrice)}`
			else `Swap in {def.name}: +{money(-swapPrice)} back`
		if def.stackable then
			g.label.Text ..= Height.topHint() -- it could go on top of that wall instead (D-053)
		end
	else
		local price = BuildGrid.priceFor(def, BuildGrid.countKind(catalog, current.layout, def.id)) or 0
		local name = if onTop then `{def.name} on top` else def.name
		g.label.Text = if price > 0 then `{name}: {money(price)}` else name
	end
	g.label.TextColor3 = if waiting
		then COLORS.front
		elseif not ok then COLORS.bad
		elseif swapping then COLORS.swap
		else COLORS.ok
end

-- GUIDES (what build mode shows on the floor) -----------------------------------

-- While building, every counter's line space shows as a yellow strip and the
-- cells kept clear around the entrance, exit and spawn as white squares, so a
-- red ghost always has something visible to point at. Client only. Those are
-- on the ground; on every floor, the landings at each end of the stairs
-- there show as white squares too (D-037). Upstairs, the walls of the floor
-- below (the full-height ones: walls, doorways, windows, pillars) show as
-- blue strips on the floor you build on, so a wall goes right on top of a
-- wall (Andres's playtest, 2026-12-07: he couldn't find how), and the
-- tiles unlocked there but not laid yet show a faint white wash: where
-- the floor tool may lay a floor (D-044).
local function clearGuides()
	if guides then
		guides:Destroy()
		guides = nil
	end
	guidesKey = nil
end

local function drawGuides()
	local current = getView()
	local basePart = base
	if current == nil or basePart == nil or mode == "Off" then
		clearGuides()
		return
	end
	-- The counter being moved shows its lane on the ghost instead.
	local movingId = if mode == "Move" then selectedId else nil
	local level = Floors.level
	local up = Floors.lift(level)
	local lanes: { { placement: Placement, shape: BuildGrid.ItemShape } } = {}
	local landings: { BuildGrid.Rect } = {}
	local below: { BuildGrid.Rect } = {} -- upstairs: the walls of the floor below
	local keys: { string } = {}
	for _, placed in current.layout do
		local shape = catalog[placed.itemId]
		local at = BuildGrid.levelOf(placed)
		if shape and shape.lane and placed.placedId ~= movingId and level == 0 then
			table.insert(lanes, { placement = placed, shape = shape })
			table.insert(keys, `{placed.placedId}:{placed.x},{placed.z},{placed.rotation}`)
		end
		-- Stairs: their landing on this level, the low one or the high one.
		local low: BuildGrid.Rect?, high: BuildGrid.Rect? = nil, nil
		if shape then
			low, high = BuildGrid.landingRects(shape, placed)
		end
		if low and high and (at == level or at + 1 == level) and placed.placedId ~= movingId then
			table.insert(landings, if at == level then low else high)
			table.insert(keys, `{placed.placedId}:{placed.x},{placed.z},{placed.rotation},{at}`)
		end
		local def = BuildCatalog.byId[placed.itemId]
		if shape and def and def.toCeiling and level >= 1 and at == level - 1 then
			table.insert(below, BuildGrid.footprint(shape, placed))
			table.insert(keys, `b{placed.placedId}:{placed.x},{placed.z},{placed.rotation}`)
		end
	end
	table.sort(keys)
	local key = `{level}|{table.concat(keys, ";")}`
	if level >= 1 then
		key ..= `|{Floors.areasText}|{Floors.boughtKey}` -- the wash where no floor is laid yet
	end
	if guides and key == guidesKey then
		return
	end
	local open: { [number]: boolean } = if level >= 1 then FloorTool.unlaid(current, level) else {}
	-- Where something below holds a floor up (the 3 squares round a wall,
	-- pillar or stair, or a walled room) the wash shows brighter, so where
	-- the floor tool can lay shows before a drag turns squares red (PR 43
	-- Studio test, note). The rest of the unlocked squares stay faint.
	local held: { [number]: boolean } = if level >= 1 then (FloorTool.support(current)) else {}
	local canLay: { [number]: boolean } = {}
	for cell in open do
		if held[cell] then
			canLay[cell] = true
			open[cell] = nil
		end
	end
	clearGuides()
	local folder = Instance.new("Folder")
	folder.Name = "BuildGuides"
	for _, lane in lanes do
		local rect = BuildGrid.laneRect(lane.shape, lane.placement)
		if rect then
			onCells(ghostPart(folder, "Lane", COLORS.lane, 0.75), basePart, rect, 0.15, 0.05)
		end
	end
	if level == 0 then
		for cell in current.grid.reserved do
			local x, z = cell % params.cols, cell // params.cols
			local square = { x0 = x, z0 = z, x1 = x + 1, z1 = z + 1 }
			onCells(ghostPart(folder, "KeepClear", COLORS.front, 0.7), basePart, square, 0.15, 0.05)
		end
	end
	for _, rect in landings do
		onCells(ghostPart(folder, "Landing", COLORS.front, 0.7), basePart, rect, up + 0.15, 0.05)
	end
	for _, rect in below do
		onCells(ghostPart(folder, "WallBelow", COLORS.below, 0.55), basePart, rect, up + 0.12, 0.05)
	end
	for _, rect in FloorAreas.rectsOf(params.cols, params.rows, canLay) do
		onCells(ghostPart(folder, "CanLay", COLORS.front, 0.75), basePart, rect, up + 0.02, 0.05)
	end
	for _, rect in FloorAreas.rectsOf(params.cols, params.rows, open) do
		onCells(ghostPart(folder, "Unlaid", COLORS.front, 0.92), basePart, rect, up + 0.02, 0.05)
	end
	folder.Parent = Workspace
	guides = folder
	guidesKey = key
end

-- POINTER ----------------------------------------------------------------------

-- Where a screen ray meets the floor you build on, in the plot's own space
-- (a flat plane, so items and guests in the way do not matter).
local function floorSpot(ray: Ray): Vector3?
	local basePart = base
	if basePart == nil then
		return nil
	end
	local up = basePart.CFrame.UpVector
	local floorPoint = basePart.Position + up * (basePart.Size.Y / 2 + Floors.lift(Floors.level))
	local facing = ray.Direction:Dot(up)
	if math.abs(facing) < 1e-4 then
		return nil
	end
	local distance = (floorPoint - ray.Origin):Dot(up) / facing
	if distance < 0 then
		return nil
	end
	local spot: Vector3 = basePart.CFrame:PointToObjectSpace(ray.Origin + ray.Direction * distance)
	return spot
end

-- The cell where a screen ray meets the plot's floor.
local function cellOnFloor(ray: Ray): (number?, number?)
	local spot = floorSpot(ray)
	if spot == nil then
		return nil, nil
	end
	return BuildGrid.cellAt(params, spot.X, spot.Z)
end

-- The land tile for sale where a screen ray meets the floor, if any (5.6);
-- on another floor, a tile you can build up (or dig down) there (D-037).
local function tileForSale(ray: Ray): BuildLand.Tile?
	local spot = floorSpot(ray)
	local current = getView()
	if spot == nil or current == nil then
		return nil
	end
	if Floors.level ~= 0 then
		return BuildLand.floorForSaleAt(current.grid.owned, Floors.bought, Floors.level, spot.X, spot.Z)
	end
	return BuildLand.forSaleAt(current.grid.owned, spot.X, spot.Z)
end

local function aimWith(ray: Ray)
	-- On the wall piece under the pointer, for a piece that goes on top of
	-- it (D-053); else where the ray meets the floor.
	local wallX, wallZ = Height.wallAim(ray)
	local x, z = wallX, wallZ
	if x == nil or z == nil then
		x, z = cellOnFloor(ray)
	end
	if x and z then
		aimX, aimZ = x, z
		hasAim = true
	end
end

local function mouseRay(): Ray?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local position = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(position.X, position.Y)
end

-- The placed item under a screen ray, if it is on your plot and on the
-- floor you build on (D-037: the floors above are hidden, the ones below
-- are not yours to pick from here), and where the ray hits it. `skip`: an
-- item the ray goes through (the one being moved).
local function itemUnder(ray: Ray, skip: Instance?): (Model?, Vector3?)
	local folder = plot and plot:FindFirstChild("Layout")
	if folder == nil then
		return nil, nil
	end
	local onLevel: { Instance } = {}
	for _, child in folder:GetChildren() do
		local level = child:GetAttribute("Level")
		if child ~= skip and (if type(level) == "number" then level else 0) == Floors.level then
			table.insert(onLevel, child)
		end
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = onLevel
	local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, rayParams)
	local current: Instance? = if result then result.Instance else nil
	while current and current.Parent ~= folder do
		current = current.Parent
	end
	if current and current:IsA("Model") and result then
		return current, result.Position
	end
	return nil, nil
end

local function followsMouse(): boolean
	return UserInputService.MouseEnabled and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch
end

-- A phone or tablet with no mouse: hints say "tap", not "click".
local function touchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

-- The grid on your land and the price tags on land for sale (5.1 step 3,
-- 5.6; Controllers/BuildLand). Cheap unless something it shows changed.
local function drawLand()
	local current = getView()
	local plotModel, basePart = plot, base
	if mode == "Off" or current == nil or plotModel == nil or basePart == nil then
		BuildLand.clear()
		return
	end
	local price = Floors.price(current)
	-- Where build mode's UI would hide a tag or take its tap. GUI positions
	-- are counted from under Roblox's top bar; the tags' screen pixels from
	-- the window's top, so the inset is added.
	local inset = GuiService:GetGuiInset()
	local huge = math.huge
	local keepOut: { BuildView.ScreenBox } = {
		-- The catalog, open or down to its tabs, from its top edge down. A tag
		-- just under its edge rises over it instead of hiding (BuildView.tagLifts).
		{ x0 = -huge, y0 = drawer.frame.AbsolutePosition.Y + inset.Y, x1 = huge, y1 = huge, lift = true },
	}
	-- The top row is BuildLand's: only its buttons, the cash pill and
	-- Roblox's own buttons, so on a short window the tags between them show.
	-- The action bar, the floor switch on the left (D-037) and the height
	-- switch beside the bar (D-049).
	local boxes: { Rect } = {}
	local actions = bar.bounds()
	if actions then
		table.insert(boxes, actions)
	end
	for _, switch in { Floors.switch, Height.switch } do
		local switchBox = if switch then switch.bounds() else nil
		if switchBox then
			table.insert(boxes, switchBox)
		end
	end
	for _, box in boxes do
		table.insert(keepOut, {
			x0 = box.Min.X + inset.X,
			y0 = box.Min.Y + inset.Y,
			x1 = box.Max.X + inset.X,
			y1 = box.Max.Y + inset.Y,
		})
	end
	-- No price tags in the floor tool (D-044): a tag floats over its tile
	-- and, seen from the build camera, over the rooms beside it, so a click
	-- meant for a room's floor asked to unlock land instead (PR 43 test,
	-- finding 1). The gold dashes still show the tiles to unlock; BACK
	-- brings the tags back.
	if mode == "Floor" then
		table.insert(keepOut, { x0 = -huge, y0 = -huge, x1 = huge, y1 = huge })
	end
	-- While another screen can go in once one more tile is bought, tags of
	-- tiles that would make room for it wear a sign (D-065). One more tile
	-- must also meet the screen's land rule (landNeeded), so a sign never
	-- promises a screen that "Own 10 land tiles" would then refuse.
	local moreScreens =
		BuildGrid.canAdd(catalog, current.layout, "screen", current.ownedTiles + 1, settings.maxItems)
	BuildLand.update({
		base = basePart,
		land = plotModel:FindFirstChild("Land"),
		owned = current.grid.owned,
		level = Floors.level,
		floors = Floors.bought,
		price = price,
		canAfford = cash() >= price,
		touch = touchOnly(),
		asked = landAsk,
		keepOut = keepOut,
		screens = if moreScreens then { grid = current.grid, layout = current.layout } else nil,
	})
end

-- WARNINGS THAT STAY (5.7) -----------------------------------------------------

-- What guests can't walk to, from the plot's attributes (Systems/Build marks
-- them), as "4 seats", "4 seats and a counter's line" or "a seat, 2 counter
-- lines and the exit"; nil when they can reach it all.
function Warning.list(plotModel: Model): string?
	local parts: { string } = {}
	local seats = plotModel:GetAttribute("UnreachableSeats")
	if type(seats) == "number" and seats > 0 then
		table.insert(parts, if seats == 1 then "a seat" else `{seats} seats`)
	end
	local lines = plotModel:GetAttribute("UnreachableLines")
	if type(lines) == "number" and lines > 0 then
		table.insert(parts, if lines == 1 then "a counter's line" else `{lines} counter lines`)
	end
	if plotModel:GetAttribute("UnreachableExit") == true then
		table.insert(parts, "the exit")
	end
	if #parts == 0 then
		return nil
	end
	local last = table.remove(parts) :: string
	return if #parts == 0 then last else `{table.concat(parts, ", ")} and {last}`
end

-- A tap on the warning: red boxes flash on the items guests can't reach,
-- and on the exit if they can't reach it.
function Warning.flash()
	local plotModel = plot
	if plotModel == nil then
		return
	end
	local old = flashing
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BuildWarnings"
	local boxes: { SelectionBox } = {}
	local function box(target: PVInstance)
		local outline = Instance.new("SelectionBox")
		outline.Adornee = target
		outline.Color3 = COLORS.bad
		outline.SurfaceColor3 = COLORS.bad
		outline.SurfaceTransparency = 0.6
		outline.LineThickness = 0.12
		outline.Parent = folder
		table.insert(boxes, outline)
	end
	local layout = plotModel:FindFirstChild("Layout")
	if layout then
		for _, model in layout:GetChildren() do
			if model:IsA("Model") and model:GetAttribute("Unreachable") == true then
				box(model)
			end
		end
	end
	if plotModel:GetAttribute("UnreachableExit") == true then
		-- The way out guests use (Build.doors, D-049): a square on the front
		-- row, outlined on a stand-in part.
		local at = plotModel:GetAttribute("GuestExitAt")
		if typeof(at) == "Vector3" then
			local spot = Instance.new("Part")
			spot.Name = "GuestExitSpot"
			spot.Anchored = true
			spot.CanCollide = false
			spot.CanQuery = false
			spot.CanTouch = false
			spot.Transparency = 1
			spot.Size = Vector3.new(4, 0.4, 4)
			spot.Position = at
			spot.Parent = folder
			box(spot)
		end
	end
	folder.Parent = Workspace
	flashing = folder
	task.spawn(function()
		for step = 1, FLASHES * 2 do
			for _, outline in boxes do
				outline.Visible = step % 2 == 1
			end
			task.wait(FLASH_SECONDS)
			if flashing ~= folder then
				return -- a newer flash took over
			end
		end
		folder:Destroy()
		flashing = nil
	end)
end

-- Shows the warning that stays while you build and something can't be
-- reached (a sticky amber toast at the top), changes it as you build, and
-- takes it away once guests can walk everywhere again or build mode closes.
function Warning.update()
	local plotModel = plot
	local list = if mode ~= "Off" and plotModel then Warning.list(plotModel) else nil
	local text = if list
		then `⚠ Guests can't reach {list}. {if touchOnly() then "Tap" else "Click"} to show them.`
		else nil
	if text == warningShown then
		return
	end
	local cleared = warningShown ~= nil and text == nil and mode ~= "Off" and plotModel ~= nil
	warningShown = text
	if text then
		ToastController.stick(WARNING_ID, text, "warning", Warning.flash)
	else
		ToastController.unstick(WARNING_ID)
	end
	if cleared then
		-- Said out loud, so a fix (a doorway, a wall moved) feels like one (D-065).
		ToastController.show("Fixed! Guests can walk everywhere again.", "success")
	end
end

-- A new ghost starts in the middle of what you can see (5.5), never under
-- the finger or the card you tapped. A little above the screen's middle:
-- the catalog's tabs and the action bar take the bottom.
local function aimAtMiddle()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local size = camera.ViewportSize
	local x, z = cellOnFloor(camera:ViewportPointToRay(size.X / 2, size.Y * 0.45))
	if x and z then
		aimX, aimZ = BuildView.dragCell(x, z, 0, 0, 0, 0, params.cols, params.rows) -- on the grid
		hasAim = true
	end
end

-- Whether the mouse (UserInputService:GetMouseLocation) is over one of
-- build mode's buttons, the catalog or the action bar: then the ghost stays
-- where it is, so a click on PLACE places it there.
local function mouseOverButtons(at: Vector2): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	end
	local inset = GuiService:GetGuiInset()
	local x, y = at.X - inset.X, at.Y - inset.Y
	for _, object in playerGui:GetGuiObjectsAtPosition(x, y) do
		if object.Active and object:IsDescendantOf(gui) then
			return true
		end
	end
	-- The gaps between the action bar's buttons count too, or the ghost
	-- would jump to the bar's edge for a frame on the way from ROTATE to
	-- PLACE (re-check note).
	local actions = bar.bounds()
	return actions ~= nil
		and x >= actions.Min.X
		and x <= actions.Max.X
		and y >= actions.Min.Y
		and y <= actions.Max.Y
end

-- The ghost's cell now is where the player aims (the mouse rests there, or
-- placing just began).
function Rest.remember(now: number)
	if not hasAim then
		return
	end
	local rest = restAim
	if rest then
		rest.x, rest.z, rest.at = aimX, aimZ, now
	else
		restAim = { x = aimX, z = aimZ, at = now }
	end
end

-- The mouse is on the floor at `at`: once it stays within REST_PIXELS for
-- REST_SECONDS, the ghost under it is where the player aims.
function Rest.note(at: Vector2, now: number)
	local spot = restSpot
	if spot == nil or (at - spot).Magnitude > REST_PIXELS then
		restSpot = at
		restSince = now
	elseif now - restSince >= REST_SECONDS then
		Rest.remember(now)
	end
end

-- The mouse just reached build mode's buttons. On its way it dragged the
-- ghost across the floor to the bar's edge, so a click on ROTATE turned the
-- ghost there (placing test, note 1): put the ghost back where the mouse
-- last rested, if that was just now.
function Rest.back(now: number)
	local rest = restAim
	if rest and now - rest.at <= REST_KEEP_SECONDS then
		aimX, aimZ = rest.x, rest.z
		hasAim = true
	end
end

function Rest.forget()
	restSpot = nil
	restAim = nil
	wasOverButtons = false
end

-- Whether a finger at `position` (an InputObject's) is on the ghost: on its
-- box (a little bigger), or near its middle on screen.
local function touchOnGhost(position: Vector3): boolean
	local g = ghost
	local camera = Workspace.CurrentCamera
	if g == nil or camera == nil then
		return false
	end
	local body = g.body
	local middle, visible = camera:WorldToScreenPoint(body.Position)
	if visible and Vector2.new(middle.X - position.X, middle.Y - position.Y).Magnitude <= GRAB_PIXELS then
		return true
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local origin = body.CFrame:PointToObjectSpace(ray.Origin)
	local direction = body.CFrame:VectorToObjectSpace(ray.Direction)
	local half = body.Size / 2
	return BuildView.rayHitsBox(
		origin.X,
		origin.Y,
		origin.Z,
		direction.X,
		direction.Y,
		direction.Z,
		half.X + GRAB_STUDS,
		half.Y + GRAB_STUDS,
		half.Z + GRAB_STUDS
	)
end

-- BuildCamera asks this when a finger touches the screen: a finger on the
-- ghost drags the ghost (in whole cells, keeping its offset from the
-- finger) and never the camera.
local function claimTouch(input: InputObject): boolean
	local camera = Workspace.CurrentCamera
	if mode == "Floor" then
		return FloorTool.claim(input) -- a finger on the picked square drags a floor area (D-044)
	end
	if (mode ~= "Place" and mode ~= "Move") or pending ~= nil or ghostDrag ~= nil or camera == nil then
		return false
	end
	if not hasAim or not touchOnGhost(input.Position) then
		return false
	end
	local x, z = cellOnFloor(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
	if x == nil or z == nil then
		return false
	end
	-- LINE (or AREA) on, or the Room card: the finger draws from the ghost
	-- instead (D-031).
	local drawKind = if mode == "Place" then Drags.kindOf(pickedId) else nil
	if drawKind == "room" or (lineMode and drawKind ~= nil) then
		Drags.clear()
		if Drags.begin(input) then
			local fingerDrag = drag
			if fingerDrag then
				-- The finger may be off the ghost's middle: the line grows
				-- only as far as the finger moves.
				fingerDrag.offsetX, fingerDrag.offsetZ = aimX - x, aimZ - z
			end
			claimed[input] = true
			refreshActions()
			return true
		end
	end
	ghostDrag = { input = input, fromX = x, fromZ = z, aimX = aimX, aimZ = aimZ }
	claimed[input] = true
	return true
end

local function dragGhost(input: InputObject)
	local held = ghostDrag
	local camera = Workspace.CurrentCamera
	if held == nil or held.input ~= input or camera == nil or pending ~= nil then
		return
	end
	local x, z = cellOnFloor(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
	if x and z then
		aimX, aimZ =
			BuildView.dragCell(held.aimX, held.aimZ, held.fromX, held.fromZ, x, z, params.cols, params.rows)
		hasAim = true
	end
end

-- REQUESTS ---------------------------------------------------------------------

local function send(kind: RequestKind, itemId: string, target: Placement?, remoteName: string, ...: any)
	if pending then
		status("Waiting for the server...")
		return
	end
	nextRequestId += 1
	local id = nextRequestId
	pending = { id = id, kind = kind, itemId = itemId, target = target }
	local remote = remotes:FindFirstChild(remoteName)
	if remote == nil or not remote:IsA("RemoteEvent") then
		pending = nil
		return
	end
	remote:FireServer(id, ...)
	task.delay(REPLY_TIMEOUT_SECONDS, function()
		local waiting = pending
		if waiting and waiting.id == id then
			pending = nil -- the ghost comes back (5.5)
			ToastController.show("Could not reach the server, try again.", "error")
		end
	end)
end

-- PAINT (D-030, docs/09-BUILD-CATALOG.md section 4) -------------------------------

-- Whether the brush changes anything (a row with nothing picked keeps that
-- side of each item as it is).
local function brushSet(): boolean
	return brush.color ~= BuildPaint.KEEP or brush.finish ~= BuildPaint.KEEP
end

-- What the brush does, in words: "Cinema Red", "Brick", "Cinema Red +
-- Brick", "Original color + Brick", "Original look".
local function brushName(): string
	local color, finish = brush.color, brush.finish
	if color == BuildPaint.ORIGINAL and finish == BuildPaint.ORIGINAL then
		return "Original look"
	end
	local words: { string } = {}
	if color == BuildPaint.ORIGINAL then
		table.insert(words, "Original color")
	elseif color ~= BuildPaint.KEEP then
		local def = BuildCatalog.colorById[color]
		table.insert(words, if def then def.name else color)
	end
	if finish == BuildPaint.ORIGINAL then
		table.insert(words, "original material")
	elseif finish ~= BuildPaint.KEEP then
		local def = BuildCatalog.finishById[finish]
		table.insert(words, if def then def.name else finish)
	end
	return table.concat(words, " + ")
end

-- Shows `model` with the brush over its paint, on this screen only. The
-- server's look comes back with `unpreview`, or with its answer to APPLY.
local function preview(model: Model)
	local paint = BuildPaint.apply(paintOf(model), brush)
	PaintLook.apply(model, paint.color, paint.finish)
end

local function unpreview(model: Model)
	local paint = paintOf(model)
	PaintLook.apply(model, paint.color, paint.finish)
end

local function markCount(): number
	local count = FloorTool.paintCount() -- floors picked upstairs (D-044)
	for _ in marks do
		count += 1
	end
	return count
end

-- Leaves something out of the paint again; `restore` puts its look back.
local function unmark(placedId: number, restore: boolean)
	local mark = marks[placedId]
	if mark == nil then
		return
	end
	marks[placedId] = nil
	mark.box:Destroy()
	if restore and mark.model.Parent ~= nil then
		unpreview(mark.model)
	end
end

local function clearMarks(restore: boolean)
	for placedId in marks do
		unmark(placedId, restore)
	end
	FloorTool.clearPaint()
end

-- What to do now in the Paint tab.
local function paintHintText(): string
	local count = markCount()
	local verb = if touchOnly() then "tap" else "click"
	-- Upstairs, the floor you laid takes paint too (D-044).
	local what = if Floors.level >= 1 then "what to paint, or a floor" else "what to paint"
	if not brushSet() then
		return if count == 0
			then `Pick a color or a material, then {verb} {what}.`
			else "Pick a color or a material for what you picked."
	end
	if count == 0 then
		return `{brushName()}: now {verb} {what}.`
	end
	return `{brushName()}: {verb} more, or press APPLY.`
end

local function showPaintHint()
	status(paintHintText(), nil, true)
end

-- A tap or click on something you built while painting: pick it (it shows
-- the brush's look at once, outlined in gold), or leave it out again.
local function toggleMark(model: Model)
	local placedId, itemId = model:GetAttribute("PlacedId"), model:GetAttribute("ItemId")
	if type(placedId) ~= "number" or type(itemId) ~= "string" then
		return
	end
	if marks[placedId] then
		unmark(placedId, true)
	else
		local def = BuildCatalog.byId[itemId]
		if def == nil or not def.paintable then
			status(
				if def then `The {string.lower(def.name)} can't be painted.` else REASON_TEXT.NotPaintable,
				COLORS.bad
			)
			return
		end
		local box = Instance.new("SelectionBox")
		box.Color3 = Theme.Colors.gold
		box.LineThickness = 0.08
		box.Adornee = model
		box.Parent = Workspace
		marks[placedId] = { model = model, itemId = itemId, box = box }
		preview(model)
	end
	refreshActions()
	showPaintHint()
end

-- The brush changed: everything picked shows it at once.
local function afterBrush()
	paintPalette.set(brush)
	for _, mark in marks do
		if mark.model.Parent ~= nil then
			preview(mark.model)
		end
	end
	FloorTool.showPaint()
	refreshActions()
	showPaintHint()
end

-- A chip: picks that color (or Original). Tapping the picked one again
-- unpicks it, so that side of each item stays as it is.
local function pickColor(id: string)
	if pending ~= nil or mode ~= "Paint" then
		return -- taps wait while the server answers (5.5)
	end
	brush = { color = if brush.color == id then BuildPaint.KEEP else id, finish = brush.finish }
	afterBrush()
end

local function pickFinish(id: string)
	if pending ~= nil or mode ~= "Paint" then
		return
	end
	brush = { color = brush.color, finish = if brush.finish == id then BuildPaint.KEEP else id }
	afterBrush()
end

-- APPLY: the server paints what you picked (Systems/Build checks it all
-- again; paint is free).
local function applyPaint()
	if not brushSet() then
		status(REASON_TEXT.NoBrush, COLORS.bad)
		return
	end
	local ids: { number } = {}
	for placedId, mark in marks do
		if mark.model.Parent ~= nil then
			table.insert(ids, placedId)
		end
	end
	local floors = FloorTool.paintList() -- level, x0, z0, x1, z1 for each (D-044)
	if #ids == 0 and #floors == 0 then
		status(`{if touchOnly() then "Tap" else "Click"} what to paint first.`, COLORS.bad)
		return
	end
	if #floors > 5 * FloorAreas.PAINT_RECTS then
		status("That's a lot of floor at once: leave a room out, APPLY, then paint it.", COLORS.bad)
		return
	end
	table.sort(ids)
	send(
		"paint",
		"",
		nil,
		"RequestPaint",
		ids,
		brush.color,
		brush.finish,
		if #floors > 0 then floors else nil
	)
end

-- The server painted them: each kind of item remembers its new paint (the
-- next one comes in it), the outlines go and the items flash. Returns how
-- many were painted.
local function paintApplied(): number
	local ids: { number } = {}
	for placedId, mark in marks do
		if mark.model.Parent ~= nil then
			table.insert(ids, placedId)
		end
	end
	table.sort(ids) -- the newest of a kind is remembered
	for index, placedId in ids do
		local mark = marks[placedId]
		rememberedPaint[mark.itemId] = BuildPaint.apply(paintOf(mark.model), brush)
		if index <= PAINT_FLASHES then
			BuildFx.flash(mark.model)
		end
	end
	local floors = FloorTool.paintDone() -- the floors' new paint is drawn by the server
	clearMarks(false) -- they show the new look already, as the server does now
	return #ids + floors
end

-- DRAGS: A LINE OR A FLOOR AREA AT ONCE (D-031) ---------------------------------

-- How a drag lays `itemId`: "line", "area" (floors), "room" (the Room
-- card's walls), or nil (one at a time).
function Drags.kindOf(itemId: string?): ("line" | "area" | "room")?
	if itemId == nil then
		return nil
	end
	if Drags.room and itemId == tools.room then
		return "room"
	end
	return BuildGrid.dragKind(tools, itemId)
end

-- From `low`..`high` (the ghost's cells along one side) toward `to`: where a
-- drag starts and ends, so the ghost is always its first item.
function Drags.reach(to: number, low: number, high: number, forward: boolean): (number, number)
	if forward then
		return low, math.max(to, high)
	end
	return high, math.min(to, low)
end

-- What the drag lays now (BuildGrid.lineOf / areaOf), from the ghost it
-- began on toward the pointer.
function Drags.entries(current: View, d: Drag): { Placement }
	local def = BuildCatalog.byId[d.itemId]
	if def == nil then
		return {}
	end
	if d.kind == "room" then
		-- Walls all round, from the cell where the drag began to the pointer.
		return BuildGrid.roomOf(
			params,
			catalog,
			tools,
			current.grid,
			d.itemId,
			d.start.rotation,
			d.pressX,
			d.pressZ,
			d.toX,
			d.toZ
		)
	end
	local rect = BuildGrid.footprint(def, d.start)
	local towardX = d.toX >= d.pressX
	local towardZ = d.toZ >= d.pressZ
	if d.kind == "area" then
		local fromX, toX = Drags.reach(d.toX, rect.x0, rect.x1 - 1, towardX)
		local fromZ, toZ = Drags.reach(d.toZ, rect.z0, rect.z1 - 1, towardZ)
		return BuildGrid.areaOf(params, catalog, tools, current.grid, d.itemId, fromX, fromZ, toX, toZ)
	end
	local axis = BuildGrid.dragAxis(d.pressX, d.pressZ, d.toX, d.toZ)
	local turn = d.start.rotation
	if tools.line[d.itemId] == "copy" then
		-- Copies side by side from the ghost (it sits on the aimed cell).
		local toX = if axis == "x" then d.toX else d.pressX
		local toZ = if axis == "z" then d.toZ else d.pressZ
		return BuildGrid.lineOf(
			params,
			catalog,
			tools,
			current.grid,
			d.itemId,
			turn,
			d.pressX,
			d.pressZ,
			toX,
			toZ
		)
	end
	-- Wall pieces run on from the ghost's end; a line across it starts
	-- where the drag began.
	local alongX = turn % 2 == 0
	if axis == "x" then
		local z = if alongX then rect.z0 else d.pressZ
		local fromX, toX = d.pressX, d.toX
		if alongX then
			fromX, toX = Drags.reach(d.toX, rect.x0, rect.x1 - 1, towardX)
		end
		return BuildGrid.lineOf(params, catalog, tools, current.grid, d.itemId, turn, fromX, z, toX, z)
	end
	local x = if alongX then d.pressX else rect.x0
	local fromZ, toZ = d.pressZ, d.toZ
	if not alongX then
		fromZ, toZ = Drags.reach(d.toZ, rect.z0, rect.z1 - 1, towardZ)
	end
	return BuildGrid.lineOf(params, catalog, tools, current.grid, d.itemId, turn, x, fromZ, x, toZ)
end

-- Each item the drag lays, as the real item in the paint the drag builds
-- it in (slice 2): green where it can go, red where not.
function Drags.boxes(d: Drag): { DragPreview.Box }
	local boxes: { DragPreview.Box } = {}
	local basePart = base
	local current = getView()
	if basePart == nil or current == nil then
		return boxes
	end
	local paint = Copy.paintFor(d.itemId)
	for index, entry in d.entries do
		local def = BuildCatalog.byId[entry.itemId]
		if def then
			local cx, cz = BuildGrid.centreStuds(params, def, entry)
			local box: DragPreview.Box = {
				itemId = entry.itemId,
				color = paint.color,
				finish = paint.finish,
				cframe = basePart.CFrame * CFrame.new(
					cx,
					basePart.Size.Y / 2 + Floors.lift(entry.level) + BuildGrid.liftOf(entry),
					cz
				) * CFrame.Angles(0, entry.rotation * math.pi / 2, 0),
				tint = if d.fit.reasons[index] then "bad" else "ok",
				ceiling = ceilingOf(current, def, entry),
			}
			table.insert(boxes, box)
		end
	end
	return boxes
end

-- The first reason one of the drag's items can't go, if any.
function Drags.reason(d: Drag): string?
	for index = 1, #d.entries do
		local reason = d.fit.reasons[index]
		if reason then
			return reason
		end
	end
	return nil
end

-- "Wall x6: $90", over the last box.
function Drags.label(d: Drag): (string, Color3)
	local count = #d.fit.ok
	if count == 0 then
		return explain(Drags.reason(d), d.itemId), COLORS.bad
	end
	local def = BuildCatalog.byId[d.itemId]
	local text = if d.kind == "room"
		then `Room, {count} walls: {money(d.fit.total)}`
		else `{if def then def.name else "Item"} x{count}: {money(d.fit.total)}`
	local left = #d.entries - count
	if left > 0 then
		text ..= `, {left} can't go`
	end
	return text, COLORS.ok
end

-- Works the drag out again when the pointer reached another cell, the cash
-- changed or the plot was read again, and shows it.
function Drags.refresh()
	local d = drag
	local current = getView()
	if d == nil or current == nil or not d.moved or d.waiting then
		return
	end
	local funds = cash()
	local key = `{d.toX},{d.toZ},{funds},{current.madeAt},{Height.value}`
	if key == d.key then
		return
	end
	d.key = key
	d.entries = Drags.entries(current, d)
	Height.apply(d.entries) -- lights and decor go up as high as ▲ ▼ set (D-049)
	d.fit = BuildGrid.fitMany(
		params,
		catalog,
		current.grid,
		current.layout,
		d.entries,
		current.ownedTiles,
		settings.maxItems,
		funds
	)
	local text, color = Drags.label(d)
	DragPreview.show(Drags.boxes(d), text, color)
	if d.done then
		refreshActions() -- PLACE says how many it builds now
	end
end

function Drags.clear()
	if drag then
		drag = nil
		DragPreview.hide()
	end
end

-- Starts a drag from the ghost (the mouse went down, or a finger landed on
-- the ghost with LINE on). Returns whether it started.
function Drags.begin(input: InputObject?): boolean
	local current = getView()
	local itemId = pickedId
	local kind: ("line" | "area" | "room")? = Drags.kindOf(itemId)
	if mode ~= "Place" or current == nil or itemId == nil or kind == nil or not hasAim or pending ~= nil then
		return false
	end
	local def = BuildCatalog.byId[itemId]
	if def == nil then
		return false
	end
	-- Aimed at a wall piece (D-053): the press stacks on it or swaps into
	-- it, one piece. A line from there would run along the floor behind
	-- the wall (the pointer meets the floor there), not along the wall.
	if Height.wall ~= nil then
		return false
	end
	local x, z = BuildGrid.anchorAt(def, rotation, aimX, aimZ)
	local level = if Floors.level ~= 0 then Floors.level else nil
	local fresh: Drag = {
		itemId = itemId,
		kind = kind,
		start = { placedId = 0, itemId = itemId, x = x, z = z, rotation = rotation, level = level },
		pressX = aimX,
		pressZ = aimZ,
		toX = aimX,
		toZ = aimZ,
		offsetX = 0,
		offsetZ = 0,
		moved = false,
		input = input,
		done = false,
		waiting = false,
		entries = {},
		fit = { ok = {}, prices = {}, reasons = {}, total = 0 },
		key = "",
	}
	drag = fresh
	return true
end

-- The pointer (or finger) is over cell (x, z): the drag reaches there
-- (from where it began, as far as the pointer moved).
function Drags.moveTo(x: number, z: number)
	local d = drag
	if d == nil or d.done or d.waiting then
		return
	end
	local toX, toZ = x + d.offsetX, z + d.offsetZ
	if toX ~= d.toX or toZ ~= d.toZ then
		d.toX, d.toZ = toX, toZ
		if toX ~= d.pressX or toZ ~= d.pressZ then
			d.moved = true
		end
	end
	Drags.refresh()
end

-- R / ROTATE while dragging turns what the drag lays (seats face the new way).
function Drags.turn()
	local d = drag
	local def = if d then BuildCatalog.byId[d.itemId] else nil
	if d == nil or def == nil or d.waiting then
		return
	end
	local x, z = BuildGrid.anchorAt(def, rotation, d.pressX, d.pressZ)
	d.start = { placedId = 0, itemId = d.itemId, x = x, z = z, rotation = rotation, level = d.start.level }
	d.key = "" -- work it out again
	Drags.refresh()
end

-- Builds what the drag shows in green, in one request (all or none).
function Drags.send()
	local d = drag
	if d == nil or d.waiting then
		return
	end
	local count = #d.fit.ok
	if count == 0 then
		status(explain(Drags.reason(d), d.itemId), COLORS.bad)
		Drags.clear()
		refreshActions()
		return
	end
	local entries: { { itemId: string, x: number, z: number, rotation: number, level: number?, lift: number?, tall: number? } } =
		{}
	for _, entry in d.fit.ok do
		table.insert(entries, {
			itemId = entry.itemId,
			x = entry.x,
			z = entry.z,
			rotation = entry.rotation,
			level = entry.level,
			lift = entry.lift,
			tall = entry.tall, -- walls as tall as ▲ ▼ set (D-053)
		})
	end
	-- They come in the paint you last used on the picked kind (D-030), or
	-- the copied one's (COPY).
	local paint = Copy.paintFor(d.itemId)
	d.waiting = true
	send("many", d.itemId, nil, "RequestPlaceMany", entries, paint.color, paint.finish)
	local waiting = pending
	if waiting and waiting.kind == "many" then
		waiting.batch = table.clone(d.fit.ok)
	else
		Drags.clear() -- not sent (another request was still waiting)
	end
end

-- UNDO (D-031) --------------------------------------------------------------------

-- Until when the server can take something back (server time; 0: nothing).
function Undo.can(): boolean
	local untilTime = player:GetAttribute("UndoUntil")
	return type(untilTime) == "number" and Workspace:GetServerTimeNow() < untilTime
end

function Undo.refresh()
	local button = undoButton
	if button == nil then
		return
	end
	local on = Undo.can() and pending == nil
	Kit.styleButton(button, if on then "plain" else "disabled") -- grey: nothing to take back (D-035)
end

-- What an undo took back, in words: "Took back 6 things +$90".
function Undo.text(info: unknown): string
	if type(info) ~= "table" then
		return "Undone!"
	end
	local data = info :: { [any]: any }
	local kind, count, amount = data.kind, data.count, data.cash
	local many = type(count) == "number" and count > 1
	local what = "Undone"
	if kind == "place" then
		what = if many then `Took back {count} things` else "Took it back"
	elseif kind == "move" then
		what = "Moved it back"
	elseif kind == "sell" then
		-- A starter piece came back for nothing: it was never sold (D-056).
		what = if type(amount) == "number" and amount == 0 then "Put it back" else "Bought it back"
	elseif kind == "paint" then
		what = if many then `Paint taken back on {count} things` else "Paint taken back"
	elseif kind == "swap" then
		what = "Swapped it back"
	elseif kind == "floor" then
		what = "Floor back as it was" -- laid, taken up or painted (D-044)
	end
	if type(amount) == "number" and amount > 0 then
		what ..= ` +{money(amount)}`
	elseif type(amount) == "number" and amount < 0 then
		what ..= ` -{money(-amount)}`
	end
	return `{what}!`
end

-- UI ---------------------------------------------------------------------------

local function selectItem(placedId: number?)
	selectedId = placedId
	stopAsking()
	local model = if placedId then modelOf(placedId) else nil
	if model then
		local box = selectionBox or Instance.new("SelectionBox")
		box.Color3 = Theme.Colors.gold -- 5.5: a gold outline
		box.LineThickness = 0.08
		box.Adornee = model
		box.Parent = Workspace
		selectionBox = box
	elseif selectionBox then
		selectionBox.Adornee = nil
	end
end

-- Seats start facing the back of the plot, where the starter screen is;
-- everything else starts facing the street. R turns it.
local function defaultRotation(itemId: string): number
	local def = BuildCatalog.byId[itemId]
	return if def and def.seats then 2 else 0
end

-- What to do with the ghost, for this device; and how to raise it, for
-- lights and decor (D-049).
local function placeHint(): string
	local kind = if mode == "Place" then Drags.kindOf(pickedId) else nil
	local heightId = Height.itemId()
	local heightDef = if heightId then BuildCatalog.byId[heightId] else nil
	local wall = heightDef ~= nil and BuildGrid.canTall(heightDef)
	local height = if heightDef == nil
		then ""
		elseif
			wall
			and heightDef.stackable
			and touchOnly()
		then " ▲ ▼ make it taller or shorter. Tap a wall to stack on it."
		elseif
			wall and heightDef.stackable
		then " T and G make it taller or shorter. Point at a wall to stack on it."
		elseif wall and touchOnly() then " ▲ ▼ make it taller or shorter."
		elseif wall then " T and G make it taller or shorter."
		elseif touchOnly() then " ▲ ▼ raise or lower it."
		else " T and G raise or lower it."
	-- Full: nothing new goes in, but a wall piece can still swap into a wall
	-- (D-031). Said here too, so it stays after a swap (PR #31 Studio test).
	local current = getView()
	if mode == "Place" and current and #current.layout >= settings.maxItems then
		return explain("LimitReached", pickedId)
	end
	-- The Room card's walls stand as tall as ▲ ▼ set too (D-053).
	local roomTall = if not wall
		then ""
		elseif touchOnly() then " ▲ ▼ set how tall."
		else " T and G set how tall."
	if touchOnly() then
		if kind == "room" then
			return `Tap a corner, drag from the ghost to the far corner, then press PLACE.{roomTall}`
		elseif kind and lineMode then
			return if kind == "area"
				then "Drag from the ghost to cover an area, then press PLACE."
				else `Drag from the ghost to draw a line, then press PLACE.{height}`
		end
		return `Drag it, or tap where it goes, then press PLACE.{height}`
	end
	if kind == "room" then
		return `Click and drag from one corner to the other: walls go all round.{roomTall}`
	elseif kind == "area" then
		return "Click to place, or click and drag to cover an area. R turns it."
	elseif kind == "line" then
		return `Click to place, or click and drag for a whole line. R turns it.{height}`
	end
	return `Point where it goes and click. R turns it.{height}`
end

hintFor = function(): string?
	if mode == "Paint" then
		return paintHintText()
	elseif mode == "Floor" then
		return FloorTool.hint()
	end
	return if mode == "Place" or mode == "Move" then placeHint() else nil
end

local function pick(itemId: string)
	Drags.clear()
	Drags.room = false -- the Room card sets it again after picking its wall
	Copy.itemId, Copy.paint = nil, nil -- COPY sets them again after picking
	pickedId = itemId
	rotation = lastRotation[itemId] or defaultRotation(itemId)
	Height.start(itemId) -- as high as you last set it (D-049)
	hasAim = false
	selectItem(nil)
	aimAtMiddle()
	-- A screen that doesn't fit there goes where one does, turned to face its
	-- room, and the camera glides over to its front; with room nowhere, say
	-- what it needs (D-065: a screen is wider than a tile).
	local def = BuildCatalog.byId[itemId]
	local current = if def and def.audience and Floors.level == 0 and hasAim then getView() else nil
	if
		def
		and current
		and BuildGrid.canAdd(catalog, current.layout, itemId, current.ownedTiles, settings.maxItems)
	then
		local grid = current.grid
		local function fits(x: number, z: number, turn: number): boolean
			local placement: Placement = { placedId = 0, itemId = itemId, x = x, z = z, rotation = turn }
			return (BuildGrid.check(params, catalog, grid, placement, nil))
		end
		local x, z = BuildGrid.anchorAt(def, rotation, aimX, aimZ)
		if not fits(x, z, rotation) then
			local spot = BuildLand.screenSpot(grid, aimX, aimZ, function(found: BuildLand.ScreenSpot): boolean
				return fits(found.x, found.z, found.rotation)
			end)
			if spot then
				local w, d = BuildGrid.size(def, spot.rotation)
				rotation = spot.rotation
				aimX, aimZ = spot.x + w // 2, spot.z + d // 2
				local placement: Placement =
					{ placedId = 0, itemId = itemId, x = spot.x, z = spot.z, rotation = spot.rotation }
				-- Turned to see the screen's front: from the street, one facing
				-- a side room is a thin line (PR 65 test, step 4).
				local lookX, lookZ = BuildGrid.centreStuds(params, def, placement)
				BuildCamera.lookAt(lookX, lookZ, BuildView.sideFacing(spot.rotation))
			else
				ToastController.show(
					if BuildLand.hasSigns()
						then "No room for a screen yet. Buy a land tile marked FITS A SCREEN."
						else "No room for a screen yet: it needs 2 land tiles side by side, with space in front for seats.",
					"info"
				)
				if BuildLand.hasSigns() then
					BuildLand.frameTags() -- show the tags with the sign (round 3 playtest, finding 3)
				end
			end
		end
	end
	mouseAnchor = UserInputService:GetMouseLocation()
	Rest.forget()
	setMode("Place") -- shows what to do (placeHint)
end

local function rotate()
	if mode == "Selected" and selectedId then
		if sellAsking then
			stopAsking() -- R closes SELL's question
			refreshActions()
		end
		-- Turn the item where it stands: the next turn that fits, so a turn
		-- that would point a counter's line off the plot is skipped.
		local current = getView()
		local placed = if current then placementOf(current, selectedId) else nil
		local def = if placed then BuildCatalog.byId[placed.itemId] else nil
		if current and placed and def then
			local turned = BuildGrid.nextTurnThatFits(params, catalog, current.grid, def, placed)
			if turned and BuildGrid.holdsUp(params, catalog, current.grid.occupancy, placed, turned) then
				status(REASON_TEXT.HoldsUp, COLORS.bad) -- a wall piece on top of it (D-053)
			elseif turned and FloorTool.drops(current, placed.placedId, turned) then
				status(REASON_TEXT.HoldsFloor, COLORS.bad)
				FloorTool.showKeeps(placed.placedId, turned)
			elseif turned then
				send(
					"rotate",
					placed.itemId,
					turned,
					"RequestMove",
					placed.placedId,
					turned.x,
					turned.z,
					turned.rotation,
					turned.level -- where it stands (nil: the ground would move it down there)
				)
			else
				status(REASON_TEXT.NoRoomToTurn, COLORS.bad)
			end
		end
		return
	end
	rotation = (rotation + 1) % 4
	if mode == "Place" and pickedId then
		lastRotation[pickedId] = rotation
	end
	Drags.turn()
	drawGhost()
end

local function confirm()
	local current = getView()
	if current == nil then
		return
	end
	local dragging = drag
	if dragging and dragging.done then
		Drags.send() -- PLACE on a phone builds the line drawn (D-031)
		return
	end
	local placement, movingId = ghostPlacement(current)
	if placement == nil then
		status("Aim at the floor first.")
		return
	end
	-- Aimed at a wall piece it swaps with (D-031): swap them in place,
	-- unless it sits on top of that wall (▲, D-053).
	local shape = catalog[placement.itemId]
	local onTop = shape ~= nil and BuildGrid.isOnTop(shape, placement)
	local target = if movingId == nil and not onTop then Swaps.target(current) else nil
	if target then
		local swapOk, swapReason = Swaps.evaluate(current, target, placement.itemId)
		if not swapOk then
			status(explain(swapReason, placement.itemId), COLORS.bad)
			if swapReason == "HoldsFloor" then
				FloorTool.showKeeps(target.placedId, Swaps.placement(target, placement.itemId))
			end
			return
		end
		send(
			"swap",
			placement.itemId,
			Swaps.placement(target, placement.itemId),
			"RequestSwap",
			target.placedId,
			placement.itemId
		)
		return
	end
	local ok, reason = evaluate(current, placement, movingId)
	if not ok then
		status(explain(reason, placement.itemId), COLORS.bad) -- the server would say no too
		if reason == "HoldsFloor" and movingId then
			FloorTool.showKeeps(movingId, placement)
		end
		return
	end
	if movingId then
		send(
			"move",
			placement.itemId,
			placement,
			"RequestMove",
			movingId,
			placement.x,
			placement.z,
			placement.rotation,
			placement.level,
			placement.lift or 0, -- 0: where it stands (nil would keep its old height)
			placement.tall or 0 -- 0: its own height (D-053)
		)
	else
		-- It comes in the paint you last used on its kind (D-030), or the
		-- copied one's (COPY); the server drops ids it doesn't know.
		local paint = Copy.paintFor(placement.itemId)
		send(
			"place",
			placement.itemId,
			placement,
			"RequestPlace",
			placement.itemId,
			placement.x,
			placement.z,
			placement.rotation,
			paint.color,
			paint.finish,
			placement.level,
			placement.lift,
			placement.tall -- a wall piece as tall as ▲ ▼ set it (D-053)
		)
	end
end

-- Half back, as the server works it out (Build.luau).
local function refundFor(current: View, placed: Placement): number
	return BuildGrid.sellRefund(catalog, current.layout, placed, settings.sellRefund) -- $0 for a starter piece (D-056)
end

local function sell()
	local current = getView()
	local placed = if current and selectedId then placementOf(current, selectedId) else nil
	local def = if placed then BuildCatalog.byId[placed.itemId] else nil
	if placed == nil or def == nil or current == nil then
		return
	end
	local canSell, reason = BuildGrid.canSell(catalog, current.layout, def.id)
	if canSell and BuildGrid.holdsUp(params, catalog, current.grid.occupancy, placed) then
		canSell, reason = false, "HoldsUp" -- a wall piece on top of it (D-053)
	end
	if canSell and FloorTool.drops(current, placed.placedId, nil) then
		canSell, reason = false, "HoldsFloor"
	end
	if not canSell then
		status(explain(reason, def.id), COLORS.bad)
		if reason == "HoldsFloor" then
			FloorTool.showKeeps(placed.placedId, nil) -- which squares
		end
		return
	end
	if not sellAsking then
		-- 5.5: selling asks once, because it can't be undone. The question
		-- shows above the catalog and the bar turns into KEEP and SELL +$X.
		sellAsking = true
		local question = if placed.gift
			then `Remove your {string.lower(def.name)}? Starter pieces give no cash back.`
			elseif def.award then `Put {def.name} away? It stays yours: place it again any time.`
			else `Sell your {string.lower(def.name)} for {money(refundFor(current, placed))}?`
		local idle = BuildGrid.seatsWithoutFilmIfSold(catalog, current.layout, def.id)
		if idle > 0 then
			local seats = if idle == 1 then "seat has" else "seats have"
			status(
				`{question} Without it, {idle} {seats} no film to show and bring no guests.`,
				COLORS.bad,
				true
			)
		else
			status(question, nil, true)
		end
		refreshActions()
		return
	end
	stopAsking()
	send("sell", placed.itemId, nil, "RequestSell", placed.placedId)
	local asked = pending
	if asked and asked.kind == "sell" and (placed.gift or def.award) then
		asked.gift = true -- the answer says "removed": nothing was paid (D-056, D-093)
	end
end

-- KEEP on SELL's question.
local function keep()
	stopAsking()
	refreshActions()
end

-- LAND (5.6) --------------------------------------------------------------------

-- Closes the land question, if it is open, and its text with it.
local function stopLandAsk()
	if landAsk ~= nil then
		landAsk = nil
		landAfford = nil
		status("")
	end
end

-- A tap on a tile for sale or its price tag: asks first, like SELL. The
-- tile turns gold and the bar shows CANCEL and BUY $750 (on another floor,
-- UNLOCK $1,000 or DIG $1,500: D-037, D-044).
local function askLand(tile: BuildLand.Tile)
	local current = getView()
	if mode == "Off" or pending ~= nil or current == nil then
		return
	end
	selectItem(nil)
	landAsk = tile
	local price = Floors.price(current)
	local short = price - cash()
	landAfford = short <= 0
	setMode("Land")
	local level = Floors.level
	local what = if level == 0 then "This land" elseif level < 0 then "Digging here" else "This floor"
	if short > 0 then
		status(`{what} costs {money(price)}. You need {money(short)} more.`, COLORS.bad, true)
	elseif level == 0 then
		status(`Buy this land for {money(price)}?`, nil, true)
	elseif level < 0 then
		status(`Dig a basement here for {money(price)}?`, nil, true)
	else
		-- Unlocking lays no floor: the floor tool does, for free (D-044).
		status(
			`Unlock {Floors.name(level)} over this tile for {money(price)}? Then lay its floor.`,
			nil,
			true
		)
	end
end

-- BUY: the server checks it all again (Systems/Land, the same rules as the
-- FOR SALE signs) and answers with a note: "Land bought!" or why not. On
-- another floor it unlocks (or digs) that floor's tile (RequestBuyFloor).
local function buyLand()
	local tile = landAsk
	if tile == nil then
		return
	end
	local level = Floors.level
	local remote = remotes:FindFirstChild(if level == 0 then "RequestBuyLand" else "RequestBuyFloor")
	if remote == nil or not remote:IsA("RemoteEvent") then
		ToastController.show("Could not reach the server, try again.", "error")
		return
	end
	if level == 0 then
		remote:FireServer(tile.col, tile.row)
	else
		remote:FireServer(tile.col, tile.row, level)
	end
	setMode("Browse")
end

local function back()
	if drag then
		Drags.clear() -- one step back from a line or area: the ghost again
		refreshActions()
		return
	end
	if mode == "Floor" then
		if FloorTool.drag then
			FloorTool.drag = nil -- one step back from an area dragged: the room or square again
			refreshActions()
		else
			setMode("Browse")
		end
		return
	end
	if mode == "Place" then
		pickedId = nil
		setMode("Browse")
	elseif mode == "Move" then
		setMode("Selected")
	elseif mode == "Selected" then
		if sellAsking then
			keep() -- one step back from SELL's question: still selected
			return
		end
		selectItem(nil)
		setMode("Browse")
	elseif mode == "Land" or mode == "Paint" then
		setMode("Browse") -- from Paint, everything picked goes back to how it was
	elseif mode == "Browse" then
		setMode("Off")
	end
end

-- UNDO / Ctrl+Z (D-031): the server takes back your newest build action.
function Undo.run()
	if mode == "Off" then
		return
	end
	if pending then
		status("Waiting for the server...")
		return
	end
	if not Undo.can() then
		status(REASON_TEXT.NothingToUndo)
		return
	end
	Drags.clear()
	FloorTool.drag = nil
	if mode == "Paint" then
		clearMarks(true) -- the paint previews would cover what comes back
		refreshActions()
	elseif mode == "Move" then
		setMode("Selected") -- the item may move back or go
	end
	send("undo", "", nil, "RequestUndo")
	Undo.refresh()
end

-- MOVE on a selected item: the ghost starts exactly where it stands.
local function startMove()
	local model = if selectedId then modelOf(selectedId) else nil
	local itemId = model and model:GetAttribute("ItemId")
	local x = model and model:GetAttribute("GridX")
	local z = model and model:GetAttribute("GridZ")
	local turn = model and model:GetAttribute("Rotation")
	local def = if type(itemId) == "string" then BuildCatalog.byId[itemId] else nil
	if type(x) == "number" and type(z) == "number" and type(turn) == "number" and def then
		rotation = turn
		local raised = model and model:GetAttribute("Lift")
		local tall = model and model:GetAttribute("Tall")
		-- As high as it is (D-049); a wall piece as tall as it stands (D-053).
		local value = if BuildGrid.canTall(def)
			then (if type(tall) == "number" then tall else def.height)
			elseif type(raised) == "number" then raised
			else 0
		Height.start(def.id, value)
		local width, depth = BuildGrid.size(def, turn)
		aimX, aimZ = x + width // 2, z + depth // 2
		hasAim = true
		mouseAnchor = UserInputService:GetMouseLocation()
		Rest.forget()
		setMode("Move") -- shows what to do (placeHint)
	end
end

-- Taps on the bar wait while the server answers (5.5).
local function whenFree(action: () -> ()): () -> ()
	return function()
		if pending == nil then
			action()
		end
	end
end

local function keyHint(key: string): string
	return if UserInputService.KeyboardEnabled then ` ({key})` else ""
end

-- The action bar for the mode (5.5): the main action at the bottom.
refreshActions = function()
	if mode == "Place" or mode == "Move" then
		local cancel: ActionBar.Action =
			{ id = "cancel", text = "CANCEL", style = "plain", enabled = true, onPress = whenFree(back) }
		local actions: { ActionBar.Action } = { cancel }
		-- Phones: LINE (or AREA) makes a finger on the ghost draw (D-031).
		-- The Room card always draws: it has nothing else to do.
		local kind = if mode == "Place" then Drags.kindOf(pickedId) else nil
		if kind and kind ~= "room" and touchOnly() then
			local lineToggle: ActionBar.Action = {
				id = "line",
				text = `{if kind == "area" then "AREA" else "LINE"} {if lineMode then "ON" else "OFF"}`,
				style = if lineMode then "on" else "plain", -- gold while on (D-035)
				enabled = true,
				onPress = whenFree(function()
					lineMode = not lineMode
					Drags.clear()
					refreshActions()
					status(placeHint(), nil, true)
				end),
			}
			table.insert(actions, lineToggle)
		end
		local turn: ActionBar.Action = {
			id = "rotate",
			text = `ROTATE{keyHint("R")}`,
			style = "plain",
			enabled = true,
			onPress = whenFree(rotate),
		}
		table.insert(actions, turn)
		-- A line drawn on a phone: PLACE builds what it shows in green.
		local drawn = drag
		local count = if drawn and drawn.done then #drawn.fit.ok else nil
		local place: ActionBar.Action = {
			id = "place",
			text = if count then `PLACE {count}` else "PLACE",
			style = "go",
			enabled = if count then count > 0 else ghostOk == true, -- off while the ghost is red (5.5)
			onPress = whenFree(confirm),
			onBlocked = whenFree(confirm), -- says why
		}
		table.insert(actions, place)
		bar.set(actions)
	elseif mode == "Selected" then
		local current = getView()
		local placed = if current and selectedId then placementOf(current, selectedId) else nil
		local def = if placed then BuildCatalog.byId[placed.itemId] else nil
		local canSell, sellReason = false, nil
		local refund = 0
		if def and current and placed then
			canSell, sellReason = BuildGrid.canSell(catalog, current.layout, def.id)
			if canSell and FloorTool.drops(current, placed.placedId, nil) then
				canSell, sellReason = false, "HoldsFloor"
			end
			refund = refundFor(current, placed)
		end
		-- A starter piece (D-056) or an award (D-093) is removed, not sold: SELL +$0 would look broken.
		local free = (placed and placed.gift) or (def and def.award)
		local sellLabel = if free then "REMOVE" else `SELL +{money(refund)}`
		if sellAsking and canSell then
			-- SELL's question: KEEP and SELL +$X take the two bottom spots,
			-- so a quick second tap where SELL was can't sell by accident.
			bar.set({
				{ id = "keep", text = "KEEP", style = "plain", enabled = true, onPress = whenFree(keep) },
				{
					id = "sure",
					text = sellLabel,
					style = "danger",
					enabled = true,
					onPress = whenFree(sell),
				},
			})
			return
		end
		local sellText = if canSell then sellLabel else "SELL"
		local copyId = if def then def.id else ""
		-- A wall, doorway, window or pillar gets UP instead of ROTATE: the
		-- same piece on the floor above (D-044). R still turns it.
		local upward = if current and def and def.toCeiling then FloorTool.upPlacement(current) else nil
		local upOk = false
		if current and upward then
			upOk = evaluate(current, upward, nil)
		end
		local turnOrUp: ActionBar.Action = if upward
			then {
				id = "up",
				text = `UP{keyHint("U")}`,
				style = "plain",
				enabled = upOk,
				onPress = whenFree(FloorTool.up),
				onBlocked = whenFree(FloorTool.up), -- says why
			}
			else {
				id = "rotate",
				text = `ROTATE{keyHint("R")}`,
				style = "plain",
				enabled = true,
				onPress = whenFree(rotate),
			}
		bar.set({
			-- COPY where BACK was (slice 2): a tap on empty floor, or a right
			-- click, goes back; DONE (top right) leaves build mode.
			{
				id = "copy",
				text = `COPY{keyHint("C")}`,
				style = "plain",
				enabled = def ~= nil and Copy.can(copyId),
				onPress = whenFree(Copy.start),
				onBlocked = function()
					Copy.why(copyId)
				end,
			},
			{
				id = "sell",
				text = sellText,
				style = "danger",
				enabled = canSell,
				onPress = whenFree(sell),
				onBlocked = function()
					status(explain(sellReason, if def then def.id else nil), COLORS.bad)
					if sellReason == "HoldsFloor" and selectedId then
						FloorTool.showKeeps(selectedId, nil) -- which squares
					end
				end,
			},
			turnOrUp,
			{
				id = "move",
				text = "MOVE",
				style = "go",
				enabled = placed ~= nil,
				onPress = whenFree(startMove),
			},
		})
	elseif mode == "Land" then
		local current = getView()
		local price = if current then Floors.price(current) else 0
		local verb = if Floors.level == 0 then "BUY" elseif Floors.level < 0 then "DIG" else "UNLOCK"
		bar.set({
			{ id = "cancel", text = "CANCEL", style = "plain", enabled = true, onPress = whenFree(back) },
			{
				id = "buy",
				text = `{verb} {money(price)}`,
				style = "go",
				enabled = landAfford == true,
				onPress = whenFree(buyLand),
				onBlocked = function()
					local tile = landAsk
					local short = price - cash()
					if short <= 0 and tile then
						askLand(tile) -- the cash came in meanwhile: BUY lights up
						return
					end
					ToastController.show(
						`You need {money(short)} more for {if Floors.level == 0 then "this land" else "this"}.`,
						"error"
					)
					for _, listener in tooExpensiveListeners do
						task.spawn(listener)
					end
				end,
			},
		})
	elseif mode == "Floor" then
		bar.set(FloorTool.actions())
	elseif mode == "Paint" then
		-- Nothing changes the world without APPLY (docs/05-UI.md section 1).
		local count = markCount()
		bar.set({
			{ id = "back", text = "BACK", style = "plain", enabled = true, onPress = whenFree(back) },
			{
				id = "apply",
				text = if count > 0 then `APPLY ({count})` else "APPLY",
				style = "go",
				enabled = count > 0 and brushSet(),
				onPress = whenFree(applyPaint),
				onBlocked = whenFree(applyPaint), -- says why
			},
		})
	elseif Floors.level >= 1 then
		-- Browsing upstairs: the floor tool (D-044). DONE is top right.
		bar.set({
			{
				id = "floor",
				text = `FLOOR{keyHint("F")}`,
				style = "go",
				enabled = true,
				onPress = whenFree(FloorTool.start),
			},
		})
	else -- browsing: DONE is top right
		bar.set({})
	end
end

-- CATALOG (docs/05-UI.md 5.3, 5.4) ------------------------------------------------

-- A style (D-043) with no room for one more of its kind swaps in for one
-- instead: what that costs now (below 0: money back), against the first
-- one of its kind in another style. nil when there is none (they are all
-- this style) or `def` has no styles.
function Swaps.styleCost(layout: { Placement }, def: ItemDef): number?
	local kind = def.styleOf
	if kind == nil then
		return nil
	end
	for _, placement in layout do
		if placement.itemId ~= def.id and BuildGrid.kindOf(catalog, placement.itemId) == kind then
			return BuildGrid.swapPrice(catalog, layout, placement, def.id)
		end
	end
	return nil
end

-- What the card for `def` says now (Logic/CatalogCards), from the same rules
-- the server checks. At the cinema's cap a wall piece can still be swapped
-- into a wall (the server allows it: a swap keeps the count), unless the
-- card is the Room card's (`noSwap`), which only builds new walls. A style
-- of a counter always swaps in for the counter (D-043). `appeal`: what one
-- more adds to the cinema's stars (D-082), for a decoration.
local function cardFor(def: ItemDef, noSwap: boolean?, appeal: number?): CatalogCards.Card
	local current = getView()
	local layout: { Placement } = if current then current.layout else {}
	local ownedTiles = if current then current.ownedTiles else 0
	local count = BuildGrid.countKind(catalog, layout, def.id)
	local _, reason = BuildGrid.canAdd(catalog, layout, def.id, ownedTiles, settings.maxItems)
	local landNeeded = def.landNeeded
	local price = BuildGrid.priceFor(def, count)
	local styleSwap = if reason == "LimitReached" or reason == "NeedsMoreLand"
		then Swaps.styleCost(layout, def)
		else nil
	if styleSwap ~= nil and count > 0 then
		-- No room or no land for one more of its kind, so this style swaps
		-- in for one: its price at that one's spot on the ladder (the
		-- Curtain Screen at a 4th screen, or at a 2nd without its land,
		-- D-043). The ghost shows what the swap costs.
		price = BuildGrid.priceFor(def, count - 1)
	end
	local max = def.maxCount
	return CatalogCards.card({
		count = count,
		maxCount = max,
		addReason = reason,
		landNeeded = if landNeeded then landNeeded[count + 1] else nil,
		price = price,
		cash = cash(),
		swapOnly = noSwap ~= true
			and #layout >= settings.maxItems
			and tools.swap[def.id] == true
			and (max == nil or count < max)
			and price ~= nil,
		styleSwap = styleSwap,
		appeal = appeal,
		goal = if def.award then (BuildController.awardGoal(def.id)) else nil,
	})
end

-- Why a card at its limit can't be added ("1/1", "4/4", "FULL").
local function limitText(def: ItemDef): string
	local current = getView()
	local count = if current then BuildGrid.countKind(catalog, current.layout, def.id) else 0
	local max = def.maxCount
	if max and count >= max then
		if max == 1 and def.styleOf then
			return `You have the {def.name}. Tap another style to swap it in, or tap yours to move it.`
		end
		if def.award then
			return `{def.name} is on show already. Tap it to move it.`
		end
		if max == 1 then
			return `Your cinema has its {string.lower(def.name)}. Tap it to move it.`
		end
		return `{def.name}: {count} of {max}, the most a cinema can have.`
	end
	return explain("LimitReached", def.id)
end

local function refreshTabs()
	drawer.setTab(currentTab)
end

-- What each card in the open tab says. Updates the cards in place (never
-- rebuilds them), so a tap is never lost. A dot shows the color a new one
-- comes in (D-030).
refreshCatalog = function()
	if currentTab == PAINT_TAB then
		return -- the palette, no cards
	end
	local items = paintedItems()
	local roomWall = BuildCatalog.byId[tools.room]
	if roomWall and roomWall.category == currentTab then
		-- The Room card (slice 2): its walls' card, but no price, since
		-- that depends on the room's size (the drag's label says it).
		local card = cardFor(roomWall, true)
		drawer.update(ROOM_CARD, {
			kind = card.kind,
			price = nil,
			badge = card.badge,
			short = card.short,
		}, mode == "Place" and Drags.room)
		drawer.setDot(ROOM_CARD, PaintLook.color(paintForNew(roomWall.id, items).color))
	end
	-- Cinema stars (D-082): what one more of each decoration adds, from the
	-- cinema as this screen sees it (the server counts the stars that pay).
	-- Required here, not at the top: this file is at Luau's 200 locals.
	local Appeal = require(Logic:WaitForChild("Appeal"))
	local current = getView()
	local placed: { string } = {}
	if current then
		for _, placement in current.layout do
			table.insert(placed, placement.itemId)
		end
	end
	local score = Appeal.score(Config.Appeal, function(itemId: string): ItemDef?
		return BuildCatalog.byId[itemId]
	end, placed)
	for _, def in BuildCatalog.items do
		if def.category == currentTab then
			local adds = if Appeal.pointsOf(Config.Appeal, def) > 0
				then Appeal.adds(Config.Appeal, score, def)
				else nil
			drawer.update(def.id, cardFor(def, nil, adds), pickedId == def.id and not Drags.room)
			drawer.setDot(def.id, PaintLook.color(paintForNew(def.id, items).color))
		end
	end
end

-- The chips of a tab (D-043, docs/21 section 6): its groups, when it has
-- at least 8 cards in two groups or more; else none (all its cards show).
function Chips.of(category: string): { string }?
	local groups = BuildCatalog.groups[category]
	if groups == nil or #groups < 2 then
		return nil
	end
	local count = 0
	for _, def in BuildCatalog.items do
		if def.category == category then
			count += 1
		end
	end
	return if count >= 8 then groups else nil
end

-- The cards of the open tab, in catalog order: those of its picked chip
-- (all of them on ALL). The Walls tab starts with the Room card (slice 2).
buildItemButtons = function()
	local items: { CatalogDrawer.Item } = {}
	local groups = Chips.of(currentTab)
	local chip = if groups then Chips.byTab[currentTab] else nil
	local function shown(def: ItemDef): boolean
		return def.category == currentTab and (chip == nil or def.group == chip)
	end
	local roomWall = BuildCatalog.byId[tools.room]
	if roomWall and shown(roomWall) then
		table.insert(items, { id = ROOM_CARD, name = "Room", icon = "" }) -- its picture: IconAtlas "room"
	end
	for _, def in BuildCatalog.items do
		if shown(def) then
			table.insert(items, { id = def.id, name = def.name, icon = def.icon })
		end
	end
	drawer.setChips(groups, chip)
	drawer.setItems(items)
	refreshCatalog()
	Floors.refresh() -- the chip row moves the catalog's top edge: the switch stays above it
end

-- A chip (D-043): show that group's cards (nil: ALL). The tab remembers it.
function Chips.pick(group: string?)
	if currentTab == PAINT_TAB or Chips.of(currentTab) == nil then
		return
	end
	Chips.byTab[currentTab] = group
	buildItemButtons()
end

-- A tap on a card (5.4): start placing it, or say why not. The Room card
-- picks its wall with the room tool on.
local function onCard(cardId: string)
	local room = cardId == ROOM_CARD
	local itemId = if room then tools.room else cardId
	local def = BuildCatalog.byId[itemId]
	if def == nil or pending ~= nil then
		return -- taps wait while the server answers (5.5)
	end
	local card = cardFor(def, room)
	if card.kind == "buy" then
		pick(itemId)
		if room then
			Drags.room = true
			status(placeHint(), nil, true)
			refreshActions()
		elseif card.swapOnly then
			status(explain("LimitReached", itemId), nil, true) -- full: only a swap works
		end
		refreshCatalog()
	elseif card.kind == "expensive" then
		ToastController.show(`{def.name}: you need {Format.price(card.short or 0)} more.`, "error")
		for _, listener in tooExpensiveListeners do
			task.spawn(listener)
		end
	elseif card.kind == "land" then
		ToastController.show(explain("NeedsMoreLand", itemId), "info")
		if def.audience and BuildLand.hasSigns() then
			BuildLand.frameTags() -- it says to buy the tile marked FITS A SCREEN: show the sign
		end
	elseif card.kind == "goal" then
		ToastController.show(explain("NeedsGoal", itemId), "info") -- an award to win (D-093)
	else
		ToastController.show(limitText(def), "info")
	end
end

-- COPY (slice 2, RT3's Pick): place more of the selected item, turned the
-- same way and in the same paint, as from its card. C does it too.
function Copy.can(itemId: string): boolean
	local def = BuildCatalog.byId[itemId]
	return def ~= nil and cardFor(def).kind == "buy"
end

-- Why COPY can't now: the same note as a tap on its card.
function Copy.why(itemId: string)
	if BuildCatalog.byId[itemId] and not Copy.can(itemId) then
		onCard(itemId)
	end
end

function Copy.start()
	local current = getView()
	local placed = if current and selectedId then placementOf(current, selectedId) else nil
	local def = if placed then BuildCatalog.byId[placed.itemId] else nil
	if placed == nil or def == nil or pending ~= nil then
		return
	end
	if not Copy.can(def.id) then
		Copy.why(def.id)
		return
	end
	local model = modelOf(placed.placedId)
	pick(def.id)
	Copy.itemId = def.id
	Copy.paint = if model then paintOf(model) else nil
	rotation = placed.rotation
	-- As high as the one copied (D-049); a wall piece as tall (D-053).
	Height.start(def.id, if BuildGrid.canTall(def) then BuildGrid.tallOf(def, placed) else placed.lift or 0)
	status(`Copy of the {string.lower(def.name)}. {placeHint()}`, nil, true)
	refreshCatalog()
end

-- C, or COPY while it can't: copy, or say why not.
function Copy.press()
	if mode ~= "Selected" or pending ~= nil then
		return
	end
	Copy.start()
end

-- The Paint tab (D-030): the palette shows where the cards were. Something
-- selected starts picked (docs/09-BUILD-CATALOG.md section 4, step 5).
local function startPaint()
	local preselect = if mode == "Selected" then selectedId else nil
	selectItem(nil)
	if currentTab ~= PAINT_TAB then
		itemTab = currentTab
	end
	currentTab = PAINT_TAB
	refreshTabs()
	setMode("Paint")
	local model = if preselect then modelOf(preselect) else nil
	if model then
		toggleMark(model)
	end
end

-- A tab: show its cards. Placing, moving or a selection ends first, so the
-- drawer opens on the tab you tapped.
local function onTab(category: string)
	if category == PAINT_TAB then
		if mode ~= "Paint" then
			startPaint()
		end
		return
	end
	if mode == "Paint" then
		currentTab = category -- leaving the Paint tab opens this one
		setMode("Browse")
		return
	end
	if mode == "Place" or mode == "Move" or mode == "Selected" or mode == "Floor" then
		selectItem(nil)
		setMode("Browse")
	end
	if category ~= currentTab then
		currentTab = category
		refreshTabs()
		buildItemButtons()
	end
end

-- Fades `model` (the item being moved) where it stands, on this screen
-- only, and brings back the one faded before.
local function lift(model: Model?)
	local was = lifted
	if was == model then
		return
	end
	lifted = model
	if was then
		-- Hidden still if it is above the floor you build on (D-037).
		local restore = if Floors.hidden[was] then 1 else 0
		for _, part in was:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = restore
			end
		end
	end
	if model and not Floors.hidden[model] then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = LIFTED_FADE
			end
		end
	end
end

-- FLOORS (D-037, docs/16-FLOORS.md) ------------------------------------------------

-- Studs from the ground's floor up to `level`'s (nil: the ground).
function Floors.lift(level: number?): number
	return (level or 0) * settings.levelHeight
end

-- What players call a level: "Floor 2" is level 1.
function Floors.name(level: number): string
	if level == 0 then
		return "the ground floor"
	elseif level < 0 then
		return "the basement"
	end
	return `Floor {level + 1}`
end

-- The levels you can go to now: down to settings.bottomLevel (the basement), and
-- up to one floor over the highest one built, so its tiles can be bought.
function Floors.range(): (number, number)
	local highest = 0
	for key in Floors.bought do
		local _, _, level = LandGrid.parseFloorKey(key)
		if level and level > highest then
			highest = level
		end
	end
	return settings.bottomLevel, math.min(settings.topLevel, highest + 1)
end

-- What a tile costs on the floor you build on: the next land tile on the
-- ground, that floor's tile elsewhere.
function Floors.price(current: View): number
	if Floors.level == 0 then
		return BuildLand.nextPrice(current.ownedTiles)
	end
	return LandGrid.floorCost(settings.floorPrices, Floors.level) or 0
end

-- The switch shows the floor and where you can go; it sits on the left,
-- under the top bar and Roblox's chat, over the open catalog (it stays put
-- while the catalog slides down to its tabs and back).
function Floors.refresh()
	local switch = Floors.switch
	if switch == nil then
		return
	end
	local building = mode ~= "Off"
	switch.frame.Visible = building
	if not building then
		return
	end
	local low, high = Floors.range()
	local level = Floors.level
	local name = if level == 0 then "GROUND" else string.upper(Floors.name(level))
	switch.set(string.gsub(name, "^THE ", ""), level < high, level > low)
	local origin = gui.AbsolutePosition.Y
	switch.place(
		topBar.AbsolutePosition.Y + topBar.AbsoluteSize.Y - origin + Theme.PADDING,
		drawer.openTop() - Theme.PADDING
	)
end

-- FREE HEIGHT (D-049, docs/22-BUILDING-PASS.md) AND WALL HEIGHTS (D-053) -----

-- The item ▲ ▼ (and T, G) work on now: the one being placed or moved, if
-- it goes up and down (the lights and decor) or is a wall piece (D-053).
function Height.itemId(): string?
	local itemId: string? = nil
	if mode == "Place" then
		itemId = pickedId
	elseif mode == "Move" and selectedId then
		local current = getView()
		local placed = if current then placementOf(current, selectedId) else nil
		itemId = if placed then placed.itemId else nil
	end
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	return if def and (BuildGrid.canLift(def) or BuildGrid.canTall(def)) then def.id else nil
end

-- `value` as whole studs in the range `itemId` goes up and down, or, for a
-- wall piece, how tall it can stand (D-053); 0 for anything else.
function Height.clamp(itemId: string, value: number): number
	local def = BuildCatalog.byId[itemId]
	if def and BuildGrid.canTall(def) then
		return math.clamp(math.round(value), def.tallMin or def.height, def.tallMax or def.height)
	end
	local low = if def then def.liftMin else nil
	local high = if def then def.liftMax else nil
	if low == nil or high == nil then
		return 0
	end
	return math.clamp(math.round(value), low, high)
end

-- Placing `itemId`, as high (or a wall as tall) as you last set it, or
-- moving or copying one, as it is (`value`).
function Height.start(itemId: string, value: number?)
	local def = BuildCatalog.byId[itemId]
	local own = if def and BuildGrid.canTall(def) then def.height else 0
	Height.value = Height.clamp(itemId, value or Height.byItem[itemId] or own)
	Height.onTop = false
	Height.wall = nil
	Height.refresh()
end

-- ▲ (1) or ▼ (-1), or T and G: what you place or move goes a stud up or
-- down, a line you drag with it; a wall piece stands a stud taller or
-- shorter (D-053). Aimed at a wall it would swap with, ▲ puts it on top
-- of that wall instead and ▼ goes back to the swap.
function Height.step(delta: number)
	if mode ~= "Place" and mode ~= "Move" then
		return
	end
	local itemId = Height.itemId()
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	if itemId == nil or def == nil then
		status("Lights, decor and walls go up and down. This stays as it is.", COLORS.bad)
		return
	end
	if pending ~= nil then
		return
	end
	local current = getView()
	local placement: Placement?, movingId: number? = nil, nil
	if current then
		placement, movingId = ghostPlacement(current)
	end
	local dragging = drag
	if dragging and dragging.moved then
		Height.show("floor") -- a line stands on the floor (D-053)
	elseif current and placement then
		Height.show((Height.stateOf(current, placement, movingId))) -- as the ghost is now
	end
	local up = if touchOnly() then "▲" else "T"
	local down = if touchOnly() then "▼" else "G"
	if BuildGrid.canTall(def) then
		if Height.shown == "swap" and delta > 0 and def.stackable then
			Height.onTop = true
			status(`On top of that wall, up to the ceiling. {down} swaps it in instead.`)
			Height.refresh()
			drawGhost()
			return
		elseif Height.shown == "top" and delta < 0 and Height.onTop then
			Height.onTop = false
			status(`It swaps in for that wall. {up} puts it on top instead.`)
			Height.refresh()
			drawGhost()
			return
		elseif Height.shown == "top" then
			status(
				if delta > 0
					then "On top of a wall, it already goes up to the ceiling."
					else "Point at the floor to set how tall it stands.",
				COLORS.bad
			)
			return
		elseif Height.shown == "swap" then
			status("It takes the height of the wall it swaps in for.", COLORS.bad)
			return
		end
	end
	-- A light or decor item sitting on a wall (D-053) steps from there.
	local from = Height.value
	if placement and BuildGrid.canLift(def) and Height.shown == "top" then
		if delta < 0 then
			status("It sits on that wall. Point at the floor to put it lower.", COLORS.bad)
			return
		end
		from = BuildGrid.liftOf(placement)
	end
	local value = Height.clamp(itemId, from + delta)
	if value == Height.value or (from ~= Height.value and value == from) then
		local tall = BuildGrid.canTall(def)
		status(
			if delta > 0 and tall
				then "That's as tall as it goes: the top of the floor."
				elseif delta > 0 then "That's as high as it goes: the ceiling is above it."
				elseif tall then "That's as short as it goes."
				else "That's as low as it goes.",
			COLORS.bad
		)
		return
	end
	Height.value = value
	if mode == "Place" then
		Height.byItem[itemId] = value
	end
	if BuildGrid.canTall(def) then
		-- Andres thinks in walls (2026-12-10): "1.5 walls" is 15 studs.
		local walls = string.gsub(string.format("%.1f", value / def.height), "%.0$", "")
		status(`{value} studs tall: {walls} {if walls == "1" then "wall" else "walls"}.`)
	end
	Drags.refresh() -- a line goes up and down too (its key has the height)
	Height.refresh()
	drawGhost()
end

-- Raises (or lowers) each of `placements` that goes up and down to the
-- height set now: a line of lights or decor (D-049); a line of wall
-- pieces stands as tall as set (D-053).
function Height.apply(placements: { Placement })
	for _, placement in placements do
		local def = BuildCatalog.byId[placement.itemId]
		if def and BuildGrid.canLift(def) then
			local value = Height.clamp(def.id, Height.value)
			placement.lift = if value ~= 0 then value else nil
		elseif def and BuildGrid.canTall(def) then
			local value = Height.clamp(def.id, Height.value)
			placement.tall = if value ~= def.height then value else nil
		end
	end
end

-- What the ghost does now (drawGhost): stands on the floor, sits on top
-- of a wall, or swaps in for one. The switch shows it.
function Height.show(shown: string)
	if shown ~= Height.shown then
		Height.shown = shown
		Height.refresh()
	end
end

-- What the ghost at `placement` does (D-053): "top" (a wall piece on top
-- of a wall, or a light or decor item sitting on one), "swap" (into the
-- wall piece it aims at, D-031: returned too) or "floor".
function Height.stateOf(current: View, placement: Placement, movingId: number?): (string, Placement?)
	local shape = catalog[placement.itemId]
	if shape == nil then
		return "floor", nil
	end
	if BuildGrid.isOnTop(shape, placement) then
		return "top", nil
	end
	if
		BuildGrid.canLift(shape)
		and BuildGrid.liftOf(placement) > Height.clamp(placement.itemId, Height.value)
	then
		return "top", nil -- raised onto the wall it was pointed at
	end
	local target = if movingId == nil then Swaps.target(current) else nil
	if target then
		return "swap", target
	end
	return "floor", nil
end

-- Where the ghost goes when it aims at a wall piece (D-053), or nil where
-- `placement` has it. A wall piece that goes on top of walls sits on it,
-- turned along it and slid to fit, up to the ceiling, unless it swaps in
-- for it (D-031: a different piece of the same size) and ▲ didn't say on
-- top. A light or decor item pointed at a wall sits on its top, or hangs
-- higher if ▲ raised it higher.
function Height.stack(current: View, def: ItemDef, placement: Placement, movingId: number?): Placement?
	if mode == "Place" and Drags.room then
		return nil -- the Room card lays its walls on the floor
	end
	local level = BuildGrid.levelOf(placement)
	local under, top = BuildGrid.stackTargetAt(params, catalog, current.grid, aimX, aimZ, level, movingId)
	local underShape = if under then catalog[under.itemId] else nil
	if under == nil or top == nil or underShape == nil then
		return nil
	end
	if BuildGrid.canLift(def) then
		if Height.wall ~= under.placedId then
			return nil -- aimed at the wall's foot on the floor, not at the wall
		end
		local high = math.max(Height.clamp(def.id, Height.value), top)
		if high > (def.liftMax or 0) then
			return nil
		end
		local raised = table.clone(placement)
		raised.lift = if high ~= 0 then high else nil
		return raised
	end
	if not def.stackable then
		return nil
	end
	if movingId == nil and not Height.onTop and Swaps.target(current) ~= nil then
		return nil -- it swaps in (D-031); ▲ puts it on top instead
	end
	local x, z, turn = BuildGrid.stackSpot(def, BuildGrid.footprint(underShape, under), rotation, aimX, aimZ)
	return {
		placedId = placement.placedId,
		itemId = placement.itemId,
		x = x or placement.x,
		z = z or placement.z,
		rotation = turn or placement.rotation,
		level = placement.level,
		lift = top,
	}
end

-- Pointing at a wall piece on the floor you build on, with a wall piece
-- (or a light or decor item that fits on top of it) being placed or moved
-- (D-053): the square of that wall under the pointer, so the ghost goes
-- where you point. A ray to the floor would land behind the wall there.
function Height.wallAim(ray: Ray): (number?, number?)
	Height.wall = nil
	local current = getView()
	local basePart = base
	if
		(mode ~= "Place" and mode ~= "Move")
		or current == nil
		or basePart == nil
		or (mode == "Place" and Drags.room)
	then
		return nil, nil -- (the Room card draws from the floor)
	end
	local movingId = if mode == "Move" then selectedId else nil
	local moving = if movingId then placementOf(current, movingId) else nil
	local itemId = if mode == "Place" then pickedId elseif moving then moving.itemId else nil
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	if def == nil or not (def.holdsTop or BuildGrid.canLift(def)) then
		return nil, nil
	end
	local model, hit = itemUnder(ray, lifted)
	local placedId = if model then model:GetAttribute("PlacedId") else nil
	local wall = if type(placedId) == "number" and placedId ~= movingId
		then placementOf(current, placedId)
		else nil
	local shape = if wall then catalog[wall.itemId] else nil
	if wall == nil or shape == nil or hit == nil or not shape.holdsTop then
		return nil, nil
	end
	if BuildGrid.canLift(def) then
		-- Only onto a wall it fits on: standing on the floor, its top in the
		-- item's range. One under a floor keeps its own height under it.
		local _, top = BuildGrid.stackTargetAt(
			params,
			catalog,
			current.grid,
			wall.x,
			wall.z,
			BuildGrid.levelOf(wall),
			movingId
		)
		if
			top == nil
			or BuildGrid.liftOf(wall) ~= 0
			or top < (def.liftMin or 0)
			or top > (def.liftMax or 0)
		then
			return nil, nil
		end
	end
	-- A little into the wall, so a hit on its face counts as its square.
	local spot = basePart.CFrame:PointToObjectSpace(hit + ray.Direction.Unit * 0.05)
	local x, z = BuildGrid.cellAt(params, spot.X, spot.Z)
	local rect = BuildGrid.footprint(shape, wall)
	Height.wall = wall.placedId
	return math.clamp(x, rect.x0, rect.x1 - 1), math.clamp(z, rect.z0, rect.z1 - 1)
end

-- What the ghost's label adds where ▲ could put it on top of the wall it
-- swaps in for (D-053).
function Height.topHint(): string
	return if touchOnly() then " (▲ on top)" else " (T: on top)"
end

-- ▲ HEIGHT ▼ shows while you place or move something that goes up and
-- down or a wall piece, left of the action bar and level with it, near the
-- right thumb. On a wall it says ON TOP (D-053).
function Height.refresh()
	local switch = Height.switch
	if switch == nil then
		return
	end
	local itemId = Height.itemId()
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	switch.frame.Visible = def ~= nil
	if def == nil then
		return
	end
	local value = Height.value
	if BuildGrid.canTall(def) then
		if Height.shown == "top" then
			switch.set("ON TOP", false, Height.onTop) -- ▼: back to the swap
		elseif Height.shown == "swap" then
			switch.set("SWAP", def.stackable == true, false) -- ▲: on top instead
		else
			switch.set(`HEIGHT {value}`, value < (def.tallMax or 0), value > (def.tallMin or 0))
		end
	elseif Height.shown == "top" then
		switch.set("ON TOP", true, false) -- sits on a wall: ▲ hangs it higher
	else
		local low, high = def.liftMin or 0, def.liftMax or 0
		switch.set(if value > 0 then `HEIGHT +{value}` else `HEIGHT {value}`, value < high, value > low)
	end
	local origin = gui.AbsolutePosition
	local column = bar.frame -- the bar's column, as tall as its most buttons
	local top = column.AbsolutePosition.Y - origin.Y
	switch.place(top, top + column.AbsoluteSize.Y, column.AbsolutePosition.X - origin.X - Theme.PADDING)
end

-- Hides `instance` (an item, a slab, a land tile, a guest) on this screen,
-- or brings it back: its parts and decals fade out, and its lights, signs
-- and effects go off and come back on with it. The item being moved comes
-- back faded (lift).
function Floors.fade(instance: Instance, hidden: boolean)
	local parts = instance:GetDescendants()
	table.insert(parts, instance)
	local fadeTo = if hidden then 1 elseif instance == lifted then LIFTED_FADE else 0
	for _, part in parts do
		if part:IsA("BasePart") or part:IsA("Decal") then
			local surface = part :: any -- a part or a decal: both fade the same way
			surface.LocalTransparencyModifier = fadeTo
		elseif
			part:IsA("LayerCollector")
			or part:IsA("Light")
			or part:IsA("ParticleEmitter")
			or part:IsA("Beam")
			or part:IsA("Trail")
			or part:IsA("Fire")
			or part:IsA("Smoke")
			or part:IsA("Sparkles")
		then
			local effect = part :: any
			if hidden and effect.Enabled then
				effect.Enabled = false
				Floors.paused[part] = true
			elseif not hidden and Floors.paused[part] then
				effect.Enabled = true
				Floors.paused[part] = nil
			end
		end
	end
end

-- Hides what stands above the floor you build on, on this screen only, so
-- you see what you build: the items and floors up there, the guests, staff
-- and trash up there, and in the basement the ground over it. Brings back
-- what is no longer above. Runs on a floor change and twice a second.
function Floors.hide()
	local plotModel, basePart = plot, base
	local wanted: { [Instance]: boolean } = {}
	local people: { [Instance]: boolean } = {} -- guests, staff and trash: they change while hidden
	if mode ~= "Off" and plotModel and basePart then
		local level = Floors.level
		for _, name in { "Layout", "Floors" } do
			local folder = plotModel:FindFirstChild(name)
			for _, thing in (if folder then folder:GetChildren() else {}) :: { Instance } do
				local at = thing:GetAttribute("Level") -- nil on the ground
				if (if type(at) == "number" then at else 0) > level then
					wanted[thing] = true
				end
			end
		end
		if level < 0 then
			local land = plotModel:FindFirstChild("Land")
			for _, tile in (if land then land:GetChildren() else {}) :: { Instance } do
				wanted[tile] = true
			end
			wanted[basePart] = true
		end
		local floorTop = basePart.Size.Y / 2
		for _, name in { "Guests", "Staff", "Trash" } do
			local folder = plotModel:FindFirstChild(name)
			for _, person in (if folder then folder:GetChildren() else {}) :: { Instance } do
				if person:IsA("Model") then
					local height = basePart.CFrame:PointToObjectSpace(person:GetPivot().Position).Y - floorTop
					if (height - 1) // settings.levelHeight > level then
						wanted[person] = true
						people[person] = true
					end
				end
			end
		end
	end
	for thing in Floors.hidden do
		if not wanted[thing] or thing.Parent == nil then
			Floors.hidden[thing] = nil
			Floors.fade(thing, false)
		end
	end
	for thing in wanted do
		if not Floors.hidden[thing] then
			Floors.hidden[thing] = true
			Floors.fade(thing, true)
		elseif people[thing] then
			-- A guest picks up a snack or pulls a face after it was hidden:
			-- hide that too (fading twice changes nothing else).
			Floors.fade(thing, true)
		end
	end
end

-- Leaving build mode: everything shows again.
function Floors.showAll()
	for thing in Floors.hidden do
		Floors.fade(thing, false)
	end
	table.clear(Floors.hidden)
	table.clear(Floors.paused)
end

-- ▲ (1) or ▼ (-1), or Page Up / Page Down: build on the floor above or
-- below. A floor nobody built yet can be gone to (its tiles are for sale
-- there), but not the one over it.
function Floors.go(delta: number)
	if mode == "Off" then
		return
	end
	if pending then
		status("Waiting for the server...")
		return
	end
	local low, high = Floors.range()
	local level = Floors.level + delta
	if level > high then
		status(
			if Floors.level >= settings.topLevel
				then `{Floors.name(Floors.level)} is the top floor.`
				else `Unlock {Floors.name(Floors.level)} first: tap a price tag on it.`,
			COLORS.bad
		)
		return
	elseif level < low then
		status(
			if settings.bottomLevel < 0
				then "The basement is the lowest floor."
				else "Basements are coming soon.",
			COLORS.bad
		)
		return
	end
	Floors.level = level
	view = nil -- the rules read the level: drags build on it
	Drags.clear()
	FloorTool.drag = nil
	FloorTool.clearPaint() -- floors picked to paint were on the floor you left
	if mode == "Land" or mode == "Selected" or (mode == "Floor" and level < 1) then
		selectItem(nil) -- a question or a pick on the floor you left ends
		setMode("Browse")
	end
	BuildCamera.setLift(Floors.lift(level))
	Floors.hide()
	Floors.refresh()
	drawGhost()
	drawGuides()
	drawLand()
	refreshActions()
	if mode == "Paint" then
		-- The floor's pick was dropped, and only upstairs takes floor paint.
		showPaintHint()
	end
	if mode == "Browse" then
		local current = getView()
		local built = false
		for key in Floors.bought do
			local _, _, at = LandGrid.parseFloorKey(key)
			built = built or at == level
		end
		local name = Floors.name(level)
		local text = `Building on {name}.`
		if current and level ~= 0 and not built then
			text = if level < 0
				then `The basement: tap a price tag to dig it out ({money(Floors.price(current))} a tile).`
				else `{name}: tap a price tag to unlock it ({money(Floors.price(current))} a tile).`
		elseif current and level >= 1 and #FloorAreas.rectsOn(Floors.areas, level) == 0 then
			text = `{name} is unlocked: press FLOOR to lay its floor.` -- nothing laid up here yet (D-044)
		end
		status(string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2))
	end
end

-- FLOOR TOOL: FLOORS YOU LAY (D-044, docs/16-FLOORS.md) -------------------------------

-- FLOOR (or F) upstairs: the floor tool, aimed at the middle of what you
-- see. BACK, a right click or F again puts it away.
function FloorTool.start()
	if mode == "Off" or pending ~= nil then
		return
	end
	if Floors.level < 1 then
		status("Go up a floor (▲) to lay a floor there.", COLORS.bad)
		return
	end
	selectItem(nil)
	FloorTool.drag = nil
	setMode("Floor") -- shows what to do (FloorTool.hint)
	aimAtMiddle()
	mouseAnchor = UserInputService:GetMouseLocation()
	Rest.forget()
	FloorTool.refresh()
	refreshActions()
end

function FloorTool.toggle()
	if mode == "Off" or pending ~= nil then
		return
	elseif mode == "Floor" then
		setMode("Browse")
	else
		FloorTool.start()
	end
end

-- What holds up a floor on the floor you build on (FloorSupport over what
-- stands on the one below), worked out again when the plot is read again.
function FloorTool.support(current: View): ({ [number]: boolean }, { [number]: boolean })
	local level = Floors.level
	local key = `{level}|{current.madeAt}`
	local cached = FloorTool.held
	if cached and cached.key == key then
		return cached.cells, cached.holds
	end
	local holds = BuildGrid.holdingCells(params, catalog, current.layout, level - 1)
	local cells = FloorSupport.held(params.cols, params.rows, holds)
	FloorTool.held = { key = key, cells = cells, holds = holds }
	return cells, holds
end

-- Would selling item `goneId`, or putting `instead` in its place (a move, a
-- turn or a swap), leave floor laid upstairs with nothing to hold it
-- (D-044)? The server refuses that (HoldsFloor); a moving ghost asks every
-- frame, so the last answer is kept until the plot or the spot changes.
function FloorTool.drops(current: View, goneId: number, instead: Placement?): boolean
	local spot = if instead
		then `{instead.itemId},{instead.x},{instead.z},{instead.rotation},{instead.level or 0}`
		else "-"
	local key = `{current.madeAt}|{goneId}|{spot}`
	local cached = FloorTool.dropped
	if cached and cached.key == key then
		return cached.drops
	end
	local drops = BuildGrid.dropsFloor(
		params,
		catalog,
		current.grid.upper,
		current.layout,
		{ [goneId] = true },
		if instead then { instead } else nil,
		function(holds)
			return FloorSupport.held(params.cols, params.rows, holds)
		end
	)
	FloorTool.dropped = { key = key, drops = drops }
	return drops
end

-- What a refused sell, move, turn or swap keeps up (D-044): the squares of
-- the floor above that would have nothing left to hold them, in red, with
-- a label, for a few seconds or until the mode changes (setMode). The PR 43
-- Studio test: a grey SELL said why, not which floor.
function FloorTool.showKeeps(goneId: number, instead: Placement?)
	local current = getView()
	local basePart = base
	if current == nil or basePart == nil then
		return
	end
	local dropped = BuildGrid.droppedCells(
		params,
		catalog,
		current.grid.upper,
		current.layout,
		{ [goneId] = true },
		if instead then { instead } else nil,
		function(holds)
			return FloorSupport.held(params.cols, params.rows, holds)
		end
	)
	local level, cells = next(dropped)
	if level == nil or cells == nil then
		return
	end
	local count = 0
	for _ in cells do
		count += 1
	end
	local what = if count == 1 then "this square" else `these {count} squares`
	FloorPreview.show({
		base = basePart,
		cellSize = params.cellSize,
		cols = params.cols,
		rows = params.rows,
		lift = Floors.lift(level),
	}, {
		{
			rects = FloorAreas.rectsOf(params.cols, params.rows, cells),
			color = COLORS.bad,
			transparency = 0.45,
		},
	}, `It holds up {what} of {Floors.name(level)}`, COLORS.bad)
	FloorTool.flashes += 1
	local token = FloorTool.flashes
	FloorTool.keeps = token
	task.delay(4, function()
		if FloorTool.keeps == token then
			FloorTool.keeps = nil
			if mode ~= "Floor" then
				FloorPreview.hide()
			end
		end
	end)
end

-- PAINTING A LAID FLOOR (the Paint tab, D-044) ---------------------------------

-- What a tap on the floor picks to paint: on floor laid upstairs, the room
-- walled all round on that floor (with the floor under its walls), else
-- what was laid there in one go. Nil off laid floor.
function FloorTool.paintTarget(current: View, x: number, z: number): { BuildGrid.Rect }?
	local level = Floors.level
	if level < 1 or not Floors.laid[BuildGrid.cellIndex(params, x, z, level)] then
		return nil
	end
	local holds = BuildGrid.holdingCells(params, catalog, current.layout, level)
	local room = FloorSupport.roomAt(params.cols, params.rows, holds, x, z)
	if room then
		local cells: { [number]: boolean } = {}
		for cell in room do
			if Floors.laid[BuildGrid.cellIndex(params, cell % params.cols, cell // params.cols, level)] then
				cells[cell] = true
			end
		end
		return FloorAreas.rectsOf(params.cols, params.rows, cells)
	end
	local area = FloorAreas.find(Floors.areas, level, x, z)
	return if area then area.rects else nil
end

-- A tap in the Paint tab that hit no item: picks the floor there, or leaves
-- it out again. A pick that covers floor picked before replaces it.
function FloorTool.paintTap(ray: Ray)
	local current = getView()
	local x, z = cellOnFloor(ray)
	if current == nil or x == nil or z == nil then
		return
	end
	local rects = FloorTool.paintTarget(current, x, z)
	if rects == nil or #rects == 0 then
		return
	end
	local parts: { string } = {}
	for _, rect in rects do
		table.insert(parts, `{rect.x0},{rect.z0},{rect.x1},{rect.z1}`)
	end
	table.sort(parts)
	local key = `{Floors.level}:` .. table.concat(parts, ";")
	local picked = FloorTool.paints[key] == nil
	for other, mark in FloorTool.paints do
		local overlaps = other == key
		for _, a in mark.rects do
			for _, b in rects do
				overlaps = overlaps or FloorAreas.overlaps(a, b)
			end
		end
		if overlaps then
			for _, part in mark.parts do
				part:Destroy()
			end
			FloorTool.paints[other] = nil
		end
	end
	if picked then
		FloorTool.paints[key] = { level = Floors.level, rects = rects, parts = {} }
	end
	FloorTool.showPaint()
	refreshActions()
	showPaintHint()
end

-- Draws the floors picked to paint in the brush's look, each piece from its
-- own paint (a brush may change only the colour or only the material), on
-- this screen only: just over the floor's paint, under a carpet's top.
function FloorTool.showPaint()
	for _, mark in FloorTool.paints do
		for _, part in mark.parts do
			part:Destroy()
		end
		mark.parts = {}
	end
	local basePart = base
	if basePart == nil or next(FloorTool.paints) == nil then
		return
	end
	local folder = FloorTool.paintFolder
	if folder == nil or folder.Parent == nil then
		local made = Instance.new("Folder")
		made.Name = "BuildFloorPaint"
		made.Parent = Workspace -- made on the client, so only this player sees it
		folder = made
		FloorTool.paintFolder = made
	end
	local size = params.cellSize
	-- Stairwells have no floor, so no paint: the server lays paint on the
	-- slab's pieces (BuildGrid.slabPieces), round the stairs.
	local current = getView()
	local wells: { [number]: number } = if current then current.grid.occupancy.wells else {}
	for _, mark in FloorTool.paints do
		local top = basePart.Size.Y / 2 + Floors.lift(mark.level)
		for _, area in Floors.areas do
			if area.level ~= mark.level then
				continue
			end
			local look = BuildPaint.apply({ color = area.color, finish = area.finish }, brush)
			local cells: { [number]: boolean } = {} -- this area's squares picked
			for _, own in area.rects do
				for _, rect in mark.rects do
					for z = math.max(own.z0, rect.z0), math.min(own.z1, rect.z1) - 1 do
						for x = math.max(own.x0, rect.x0), math.min(own.x1, rect.x1) - 1 do
							if wells[BuildGrid.cellIndex(params, x, z, mark.level)] == nil then
								cells[z * params.cols + x] = true
							end
						end
					end
				end
			end
			for _, piece in FloorAreas.rectsOf(params.cols, params.rows, cells) do
				local x0, z0, x1, z1 = piece.x0, piece.z0, piece.x1, piece.z1
				local part = Instance.new("Part")
				part.Name = "PaintPreview"
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Size = Vector3.new((x1 - x0) * size, 0.07, (z1 - z0) * size)
				part.CFrame = basePart.CFrame
					* CFrame.new(
						((x0 + x1) / 2 - params.cols / 2) * size,
						top + 0.035,
						((z0 + z1) / 2 - params.rows / 2) * size
					)
				-- As the server paints the slab: its own colour (Build.luau's
				-- SLAB_COLOR) when it has none, and the finish's shine and lift.
				PaintLook.floor(part, look.color, look.finish, Color3.fromRGB(91, 93, 105))
				part.TopSurface = Enum.SurfaceType.Smooth
				local box = Instance.new("SelectionBox")
				box.Color3 = Theme.Colors.gold
				box.LineThickness = 0.08
				box.Adornee = part
				box.Parent = part
				part.Parent = folder
				table.insert(mark.parts, part)
			end
		end
	end
end

-- Leaves out every floor picked to paint.
function FloorTool.clearPaint()
	for _, mark in FloorTool.paints do
		for _, part in mark.parts do
			part:Destroy()
		end
	end
	FloorTool.paints = {}
end

function FloorTool.paintCount(): number
	local count = 0
	for _ in FloorTool.paints do
		count += 1
	end
	return count
end

-- The floors picked, as RequestPaint names them: level, x0, z0, x1, z1 for
-- each rectangle.
function FloorTool.paintList(): { number }
	local list: { number } = {}
	for _, mark in FloorTool.paints do
		for _, rect in mark.rects do
			for _, n in { mark.level, rect.x0, rect.z0, rect.x1, rect.z1 } do
				table.insert(list, n)
			end
		end
	end
	return list
end

-- The server painted the floors picked: the build effect plays over each
-- (clearMarks takes the marks away). Returns how many there were.
function FloorTool.paintDone(): number
	local basePart = base
	local size = params.cellSize
	local count = 0
	for _, mark in FloorTool.paints do
		count += 1
		local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
		for _, rect in mark.rects do
			x0 = math.min(x0, rect.x0)
			z0 = math.min(z0, rect.z0)
			x1 = math.max(x1, rect.x1)
			z1 = math.max(z1, rect.z1)
		end
		if basePart then
			BuildFx.spread(
				basePart.CFrame
					* CFrame.new(
						((x0 + x1) / 2 - params.cols / 2) * size,
						basePart.Size.Y / 2 + Floors.lift(mark.level),
						((z0 + z1) / 2 - params.rows / 2) * size
					),
				(x1 - x0) * size,
				(z1 - z0) * size
			)
		end
	end
	return count
end

-- The cells a drag covers now, from the cell it began on to the one it
-- reaches.
function FloorTool.rectOf(d: FloorDrag): BuildGrid.Rect
	return {
		x0 = math.min(d.fromX, d.toX),
		z0 = math.min(d.fromZ, d.toZ),
		x1 = math.max(d.fromX, d.toX) + 1,
		z1 = math.max(d.fromZ, d.toZ) + 1,
	}
end

-- The cells of `level` on tiles unlocked there where no floor is laid yet,
-- by number: where the floor tool may lay one (a faint wash, drawGuides).
function FloorTool.unlaid(current: View, level: number): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	local per = params.cellsPerTile
	for key in Floors.bought do
		local col, row, at = LandGrid.parseFloorKey(key)
		if col and row and at == level then
			for z = (row - 1) * per, row * per - 1 do
				for x = (col - 1) * per, col * per - 1 do
					if not BuildGrid.isFloorCell(params, current.grid.upper, x, z, level) then
						cells[z * params.cols + x] = true
					end
				end
			end
		end
	end
	return cells
end

-- + WALLS: the room's walls copied up onto the floor it lays, as the
-- server does it (BuildGrid.wallsUp), and which of them can go and what
-- they cost, with the floor laid as it would be then.
function FloorTool.wallsFit(
	current: View,
	room: { [number]: boolean },
	good: { [number]: boolean }
): BuildGrid.Fit
	local level = Floors.level
	local wanted = BuildGrid.wallsUp(params, catalog, current.layout, level, room, tools.batchMax)
	local grid = current.grid
	local upper = grid.upper
	local after: BuildGrid.Context = grid
	if upper then
		local laid: { [number]: boolean } = table.clone(upper.laid or {})
		for cell in good do
			laid[BuildGrid.cellIndex(params, cell % params.cols, cell // params.cols, level)] = true
		end
		local laidUpper: BuildGrid.Upper =
			{ land = upper.land, top = upper.top, bottom = upper.bottom, laid = laid }
		local withFloor: BuildGrid.Context = {
			owned = grid.owned,
			occupancy = grid.occupancy,
			reserved = grid.reserved,
			upper = laidUpper,
			level = grid.level,
		}
		after = withFloor
	end
	local fit = BuildGrid.fitMany(
		params,
		catalog,
		after,
		current.layout,
		wanted,
		current.ownedTiles,
		settings.maxItems,
		cash()
	)
	FloorTool.wanted = wanted
	return fit
end

-- What the tool would do now (the same rules as the server, BuildGrid):
-- the rectangle dragged, else the room under the aim (with its walls, when
-- the walls below close it all round) or that one square. Which cells it
-- lays (or takes up), which it can't and why; with + WALLS, the walls.
function FloorTool.work(current: View): FloorPick?
	local level = Floors.level
	if level < 1 or level > settings.topLevel then
		return nil
	end
	local held, holds = FloorTool.support(current)
	local d = FloorTool.drag
	local room: { [number]: boolean }? = nil
	local x, z = aimX, aimZ
	local rects: { BuildGrid.Rect }
	if d and d.moved then
		x, z = d.fromX, d.fromZ
		rects = { FloorTool.rectOf(d) }
	elseif hasAim then
		room = FloorSupport.roomAt(params.cols, params.rows, holds, x, z)
		rects = if room
			then FloorAreas.rectsOf(params.cols, params.rows, room)
			else { { x0 = x, z0 = z, x1 = x + 1, z1 = z + 1 } }
	else
		return nil
	end
	local erase = FloorTool.erase
	local grid = current.grid
	local ok, reason, bad
	if erase then
		ok, reason, bad = BuildGrid.checkErase(params, grid, level, rects)
	else
		ok, reason, bad = BuildGrid.checkLay(params, grid, level, rects, held)
	end
	-- What changes: the cells not at fault that are bare (to lay) or laid
	-- (to take up). A request at fault with no cell to blame (off the plot)
	-- changes nothing. The rest shows faint.
	local any = ok or next(bad) ~= nil
	local good: { [number]: boolean } = {}
	local same: { [number]: boolean } = {}
	local count = 0
	for cell in FloorAreas.cellsOf(params.cols, params.rows, rects) do
		if not bad[cell] then
			local laid =
				BuildGrid.isFloorCell(params, grid.upper, cell % params.cols, cell // params.cols, level)
			if any and laid == erase then
				good[cell] = true
				count += 1
			else
				same[cell] = true
			end
		end
	end
	FloorTool.wanted = nil
	local walls = if room
			and FloorTool.walls
			and not erase
		then FloorTool.wallsFit(current, room, good)
		else nil
	return {
		room = room ~= nil,
		x = x,
		z = z,
		rects = rects,
		good = good,
		count = count,
		bad = bad,
		reason = if ok then nil else reason,
		walls = walls,
		wanted = FloorTool.wanted,
		layers = {
			{
				rects = FloorAreas.rectsOf(params.cols, params.rows, good),
				color = if erase then COLORS.erase else COLORS.ok,
				transparency = 0.45,
			},
			{
				rects = FloorAreas.rectsOf(params.cols, params.rows, bad),
				color = COLORS.bad,
				transparency = 0.45,
			},
			{
				rects = FloorAreas.rectsOf(params.cols, params.rows, same),
				color = COLORS.front,
				transparency = 0.8,
			},
		},
		key = "",
	}
end

-- The preview's label: what a click (or LAY) does, or why it can't.
function FloorTool.label(shown: FloorPick): (string, Color3)
	local erase = FloorTool.erase
	local fit = shown.walls
	local walls = if fit then #fit.ok else 0
	if shown.count == 0 and walls == 0 then
		if shown.reason == "NeedsFloor" then
			-- The price tags hide while the floor tool is open (drawLand).
			return "Unlock this floor first: press BACK, then tap a price tag.", COLORS.bad
		end
		if shown.reason then
			return explain(shown.reason), COLORS.bad
		end
		return if erase
			then "No floor here to take up"
			elseif shown.room then "This room has its floor"
			else "Floor laid here",
			COLORS.front
	end
	local squares = if shown.count == 1 then "1 square" else `{shown.count} squares`
	local text = if erase
		then `Take up {squares}`
		elseif shown.room and shown.count > 0 then `Floor this room: {squares}`
		elseif shown.room then "This room"
		else `Floor: {squares}`
	if fit and walls > 0 then
		text ..= `, {walls} {if walls == 1 then "wall" else "walls"} up: {money(fit.total)}`
	end
	local left = 0
	for _ in shown.bad do
		left += 1
	end
	if left > 0 then
		-- Why, in a few words (PR 43 test, finding 2: "16 can't" alone
		-- left the player guessing).
		local reason = shown.reason
		local why = if reason == "NeedsSupport"
			then "no wall or pillar near"
			elseif reason == "NeedsFloor" then "not unlocked"
			elseif reason == "FloorInUse" then "something stands there"
			elseif reason == "BlocksStairs" then "the stairs need them"
			else nil
		text ..= if why then `, {left} can't: {why}` else `, {left} can't`
	end
	return text, if erase then COLORS.erase else COLORS.ok
end

-- Works out what the tool would do when the aim, the drag, a toggle, the
-- cash or the plot changed, and shows it: the squares (FloorPreview) and
-- the walls + WALLS copies up, as the real items (DragPreview).
function FloorTool.refresh()
	local current = getView()
	local basePart = base
	if mode ~= "Floor" or current == nil or basePart == nil then
		FloorTool.clear()
		return
	end
	if FloorTool.waiting then
		if pending ~= nil then
			return -- shown as sent ("...") until the server answers
		end
		FloorTool.waiting = false
	end
	local d = FloorTool.drag
	local spot = if d and d.moved
		then `{d.fromX},{d.fromZ}:{d.toX},{d.toZ}`
		elseif hasAim then `{aimX},{aimZ}`
		else "-"
	local key = `{Floors.level}|{spot}|{FloorTool.erase}|{FloorTool.walls}|{current.madeAt}|{cash()}`
	local old = FloorTool.pick
	if old and old.key == key then
		return
	end
	local shown = FloorTool.work(current)
	FloorTool.pick = shown
	if shown == nil then
		FloorPreview.hide()
		DragPreview.hide()
		if old then
			refreshActions()
		end
		return
	end
	shown.key = key
	local text, color = FloorTool.label(shown)
	FloorPreview.show({
		base = basePart,
		cellSize = params.cellSize,
		cols = params.cols,
		rows = params.rows,
		lift = Floors.lift(Floors.level),
	}, shown.layers, text, color)
	local fit, wanted = shown.walls, shown.wanted
	if fit and wanted and #wanted > 0 then
		local boxes: { DragPreview.Box } = {}
		for index, entry in wanted do
			local def = BuildCatalog.byId[entry.itemId]
			if def then
				local cx, cz = BuildGrid.centreStuds(params, def, entry)
				local box: DragPreview.Box = {
					itemId = entry.itemId,
					color = entry.color,
					finish = entry.finish,
					cframe = basePart.CFrame
						* CFrame.new(cx, basePart.Size.Y / 2 + Floors.lift(entry.level), cz)
						* CFrame.Angles(0, entry.rotation * math.pi / 2, 0),
					tint = if fit.reasons[index] then "bad" else "ok",
					ceiling = ceilingOf(current, def, entry),
				}
				table.insert(boxes, box)
			end
		end
		DragPreview.show(boxes, "", COLORS.ok) -- the squares' label says it all
	else
		DragPreview.hide()
	end
	local oldWalls = if old and old.walls then #old.walls.ok else 0
	local walls = if fit then #fit.ok else 0
	if old == nil or old.count ~= shown.count or oldWalls ~= walls then
		refreshActions() -- LAY lights up (or dims) and says how many
	end
end

-- The tool is put away (or build mode closed): nothing of it shows.
function FloorTool.clear()
	FloorTool.drag = nil
	FloorTool.waiting = false
	if FloorTool.pick then
		FloorTool.pick = nil
		FloorPreview.hide()
		DragPreview.hide()
	end
end

-- The mouse went down on the floor (or a finger on the picked square): a
-- drag begins on the cell aimed at. Let go there and it is a click.
function FloorTool.press(input: InputObject?)
	if mode ~= "Floor" or pending ~= nil or not hasAim then
		return
	end
	FloorTool.drag = {
		fromX = aimX,
		fromZ = aimZ,
		toX = aimX,
		toZ = aimZ,
		input = input,
		moved = false,
		done = false,
	}
end

-- BuildCamera asks this when a finger touches the screen: a finger on the
-- picked square (the one tapped) drags an area from it, never the camera.
-- A finger anywhere else moves the camera, as ever.
function FloorTool.claim(input: InputObject): boolean
	local camera = Workspace.CurrentCamera
	local basePart = base
	local d = FloorTool.drag
	if pending ~= nil or not hasAim or camera == nil or basePart == nil or (d ~= nil and not d.done) then
		return false
	end
	local x, z = cellOnFloor(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
	local near = x == aimX and z == aimZ
	if not near then
		-- Near its middle on screen counts too: a square is small from afar.
		local spot = basePart.CFrame
			* Vector3.new(
				(aimX + 0.5 - params.cols / 2) * params.cellSize,
				basePart.Size.Y / 2 + Floors.lift(Floors.level),
				(aimZ + 0.5 - params.rows / 2) * params.cellSize
			)
		local middle, visible = camera:WorldToScreenPoint(spot)
		near = visible
			and Vector2.new(middle.X - input.Position.X, middle.Y - input.Position.Y).Magnitude
				<= GRAB_PIXELS
	end
	if not near then
		return false
	end
	FloorTool.press(input)
	claimed[input] = true
	return true
end

-- The pointer (or the finger) is over cell (x, z): the drag reaches there,
-- inside the plot.
function FloorTool.moveTo(x: number, z: number)
	local d = FloorTool.drag
	if d == nil or d.done then
		return
	end
	local toX, toZ = math.clamp(x, 0, params.cols - 1), math.clamp(z, 0, params.rows - 1)
	if toX ~= d.toX or toZ ~= d.toZ then
		d.toX, d.toZ = toX, toZ
		if toX ~= d.fromX or toZ ~= d.fromZ then
			d.moved = true
		end
	end
end

-- The mouse let go: it lays (or takes up) what the preview shows, the area
-- dragged or the room or square clicked. A finger's area waits for LAY; a
-- finger that never left its square changes nothing.
function FloorTool.release(input: InputObject?)
	local d = FloorTool.drag
	if d == nil or d.input ~= input or d.done then
		return
	end
	if input == nil then
		FloorTool.refresh() -- worked out for where it let go
		FloorTool.send()
	elseif d.moved then
		d.done = true
	else
		FloorTool.drag = nil
	end
	refreshActions()
end

-- LAY (or TAKE UP), or a click: asks the server for what the preview shows,
-- a room's floor in one request (its walls too with + WALLS), or the area.
-- The server does the green part and leaves the red, as for a drag of
-- items (D-031).
function FloorTool.send()
	local shown = FloorTool.pick
	local level = Floors.level
	local basePart = base
	FloorTool.drag = nil
	if shown == nil or pending ~= nil or FloorTool.waiting then
		return
	end
	local walls = if shown.walls then #shown.walls.ok else 0
	if shown.count == 0 and walls == 0 then
		local text = FloorTool.label(shown)
		status(text, if shown.reason then COLORS.bad else nil)
		return
	end
	local erase = FloorTool.erase
	if shown.room then
		local action = if erase then "erase" elseif FloorTool.walls then "walls" else "lay"
		send("floor", "", nil, "RequestFloorRoom", level, shown.x, shown.z, action)
	else
		local rect = shown.rects[1]
		send(
			"floor",
			"",
			nil,
			"RequestFloor",
			if erase then "erase" else "lay",
			level,
			rect.x0,
			rect.z0,
			rect.x1,
			rect.z1
		)
	end
	local waiting = pending
	if waiting and waiting.kind == "floor" and basePart then
		FloorTool.waiting = true
		FloorTool.sent = { rects = shown.rects, erase = erase }
		FloorPreview.show({
			base = basePart,
			cellSize = params.cellSize,
			cols = params.cols,
			rows = params.rows,
			lift = Floors.lift(level),
		}, shown.layers, "...", COLORS.front)
	end
	refreshActions()
end

-- The server's answer: a gold square spreads over what changed and a note
-- says what ("Floor laid: 64 squares!"). A "no" was shown already (onResult).
function FloorTool.answered(ok: boolean, info: unknown)
	local sent = FloorTool.sent
	FloorTool.sent = nil
	FloorTool.waiting = false
	FloorTool.pick = nil -- worked out again for the plot as it is now
	if not ok or sent == nil then
		return
	end
	local data: { [any]: any } = if type(info) == "table" then info :: any else {}
	local room = data.kind == "room"
	local cells = if room then data.cells else data.count
	local walls = if room then data.count else 0
	local spent = data.cash
	cells = if type(cells) == "number" then cells else 0
	walls = if type(walls) == "number" then walls else 0
	if cells == 0 and walls == 0 then
		status("Nothing to change there.")
		return
	end
	local squares = if cells == 1 then "1 square" else `{cells} squares`
	local text = if sent.erase
		then `Floor taken up: {squares}.`
		elseif cells > 0 then `Floor laid: {squares}!`
		else ""
	if walls > 0 then
		local up = `{walls} {if walls == 1 then "wall" else "walls"} copied up`
		if type(spent) == "number" and spent < 0 then
			up ..= ` -{money(-spent)}`
		end
		text = if text == "" then `{up}!` else `{text} {up}.`
	end
	status(text, COLORS.ok)
	local basePart = base
	if basePart then
		local x0: number = math.huge
		local z0: number = math.huge
		local x1: number = -math.huge
		local z1: number = -math.huge
		for _, rect in sent.rects do
			x0 = math.min(x0, rect.x0)
			z0 = math.min(z0, rect.z0)
			x1 = math.max(x1, rect.x1)
			z1 = math.max(z1, rect.z1)
		end
		if x1 > x0 and z1 > z0 then
			BuildFx.spread(
				basePart.CFrame
					* CFrame.new(
						((x0 + x1) / 2 - params.cols / 2) * params.cellSize,
						basePart.Size.Y / 2 + Floors.lift(Floors.level),
						((z0 + z1) / 2 - params.rows / 2) * params.cellSize
					),
				(x1 - x0) * params.cellSize,
				(z1 - z0) * params.cellSize
			)
		end
	end
end

-- What to do with the tool, for this device.
function FloorTool.hint(): string
	if touchOnly() then
		return if FloorTool.erase
			then "Tap a room or a square, or drag from it, then press TAKE UP."
			else "Tap a room below to floor it, or tap a square and drag from it. Then press LAY."
	end
	return if FloorTool.erase
		then "Click a room to take its floor up, or drag over the floor to take it up."
		else "Click a room below to floor it, or drag any shape. It rests on walls or pillars. Free!"
end

-- The bar while the tool is out: BACK, ERASE, + WALLS, then LAY (TAKE UP)
-- at the bottom, lit while the preview has something to do.
function FloorTool.actions(): { ActionBar.Action }
	local shown = FloorTool.pick
	local count = if shown then shown.count else 0
	local walls = if shown and shown.walls then #shown.walls.ok else 0
	local erase = FloorTool.erase
	local function toggled(flip: () -> ()): () -> ()
		return whenFree(function()
			flip()
			FloorTool.drag = nil
			FloorTool.pick = nil -- worked out again
			refreshActions()
			status(FloorTool.hint(), nil, true)
		end)
	end
	local main = if erase then "TAKE UP" else "LAY"
	return {
		{ id = "back", text = "BACK", style = "plain", enabled = true, onPress = whenFree(back) },
		{
			id = "erase",
			text = if erase then "ERASE ON" else "ERASE OFF",
			style = if erase then "on" else "plain", -- gold while on (D-035)
			enabled = true,
			onPress = toggled(function()
				FloorTool.erase = not FloorTool.erase
			end),
		},
		{
			id = "walls",
			text = if FloorTool.walls then "+ WALLS ON" else "+ WALLS OFF",
			style = if FloorTool.walls then "on" else "plain",
			enabled = not erase,
			onPress = toggled(function()
				FloorTool.walls = not FloorTool.walls
			end),
			onBlocked = function()
				status("+ WALLS copies a room's walls up as you lay its floor.")
			end,
		},
		{
			id = "lay",
			text = if count > 0 then `{main} {count}` elseif walls > 0 then `WALLS UP {walls}` else main,
			style = if erase then "danger" else "go",
			enabled = count > 0 or walls > 0,
			onPress = whenFree(FloorTool.send),
			onBlocked = whenFree(FloorTool.send), -- says why
		},
	}
end

-- UP on a selected wall, doorway, window or pillar: the same piece right on
-- top of it, one floor up, in its paint (Andres's playtest: "i cant find
-- how to put a wall above another wall"). Paid like any item; it needs the
-- floor up there unlocked, not laid (D-049: a wall stands on the one below
-- it). Nil for other items and on the top floor.
function FloorTool.upPlacement(current: View): Placement?
	local placed = if selectedId then placementOf(current, selectedId) else nil
	local def = if placed then BuildCatalog.byId[placed.itemId] else nil
	if placed == nil or def == nil or not def.toCeiling then
		return nil
	end
	local level = BuildGrid.levelOf(placed) + 1
	if level > settings.topLevel then
		return nil
	end
	return {
		placedId = 0,
		itemId = def.id,
		x = placed.x,
		z = placed.z,
		rotation = placed.rotation,
		color = placed.color,
		finish = placed.finish,
		level = if level ~= 0 then level else nil,
		tall = placed.tall, -- as tall (D-053); one on top of a wall goes up as a whole wall
	}
end

-- UP, or U: copies the selected wall up, or says why not.
function FloorTool.up()
	local current = getView()
	if mode ~= "Selected" or current == nil or pending ~= nil then
		return
	end
	local placement = FloorTool.upPlacement(current)
	local def = if placement then BuildCatalog.byId[placement.itemId] else nil
	if placement == nil or def == nil then
		return
	end
	local ok, reason = evaluate(current, placement, nil)
	if not ok then
		local name = Floors.name(BuildGrid.levelOf(placement))
		status(
			if reason == "FloorNotLaid"
				then `Lay the floor on {name} over it first: ▲, then FLOOR.`
				elseif reason == "NeedsFloor" then `Unlock {name} over it first: ▲, then tap a price tag.`
				else explain(reason, def.id),
			COLORS.bad
		)
		return
	end
	send(
		"up",
		def.id,
		placement,
		"RequestPlace",
		def.id,
		placement.x,
		placement.z,
		placement.rotation,
		placement.color,
		placement.finish,
		placement.level,
		nil, -- on the floor up there (D-049)
		placement.tall -- as tall as the one under it (D-053)
	)
end

setMode = function(newMode: Mode)
	local previous = mode
	local wasBuilding = mode ~= "Off"
	mode = newMode
	local building = newMode ~= "Off"
	-- The Paint tab shows its palette where the cards are. Leaving it puts
	-- back the look of everything picked, and the item tab you came from.
	if newMode == "Paint" and previous ~= "Paint" then
		drawer.setContent("body")
		paintPalette.set(brush)
	elseif previous == "Paint" and newMode ~= "Paint" then
		clearMarks(true)
		drawer.setContent("cards")
		if currentTab == PAINT_TAB then
			currentTab = itemTab
		end
		refreshTabs()
		buildItemButtons()
	end
	-- Open while browsing or painting; down to its tabs while you place,
	-- move or look at something you built, so you can see the floor (5.3).
	drawer.setState(
		if newMode == "Off"
			then "hidden"
			elseif newMode == "Browse" or newMode == "Paint" then "open"
			else "tabs"
	)
	topBar.Visible = building
	if wasBuilding and not building then
		BuildCamera.leave()
	end
	if building ~= wasBuilding then
		-- Toasts go under the top bar while building, so none covers < > DONE.
		ToastController.setTopOffset(
			if building then Theme.tapSize(gui.AbsoluteSize.Y) + Theme.PADDING else 0
		)
		for _, listener in changedListeners do
			task.spawn(listener, building)
		end
	end
	if newMode ~= "Selected" then
		stopAsking()
	end
	if newMode ~= "Land" then
		stopLandAsk()
	end
	if
		newMode == "Off"
		or newMode == "Browse"
		or newMode == "Land"
		or newMode == "Paint"
		or newMode == "Floor"
	then
		pickedId = nil
		hasAim = false -- the floor tool aims again as it starts
	end
	if newMode ~= "Place" and newMode ~= "Move" then
		ghostDrag = nil
		mouseAnchor = nil
		Rest.forget()
	end
	if newMode ~= "Place" then
		Drags.clear()
	end
	if newMode ~= "Floor" then
		FloorTool.clear()
	end
	if FloorTool.keeps then
		FloorTool.keeps = nil -- what a refused sell kept up (showKeeps) goes
		if newMode ~= "Floor" then
			FloorPreview.hide()
		end
	end
	lift(if newMode == "Move" and selectedId then modelOf(selectedId) else nil)
	if newMode == "Off" then
		selectItem(nil)
		view = nil
		Floors.level = 0 -- build mode opens on the ground (D-037)
		Floors.showAll()
	end
	Floors.refresh()
	Height.refresh()
	refreshActions()
	if building then
		refreshCatalog()
	end
	drawGhost()
	drawGuides()
	drawLand()
	Warning.update()
	if newMode ~= previous then
		local hint = hintFor()
		if hint then
			status(hint, nil, true) -- stays while you place or move
		elseif statusHeld then
			status("") -- a held line belongs to the mode you left
		end
	end
end

-- Flies the build camera over the land you own (BuildView.frame).
local function enterCamera(plotModel: Model, basePart: BasePart)
	local owned = readOwned(plotModel:FindFirstChild("Land"))
	local centres: { { x: number, z: number } } = {}
	for key in owned do
		local col, row = LandGrid.parseKey(key)
		if col and row then
			local x, z = LandGrid.tileCenter(Config.Land, col, row)
			table.insert(centres, { x = x, z = z })
		end
	end
	local limits = BuildView.limits(basePart.Size.X / 2, basePart.Size.Z / 2)
	local x, z, distance = BuildView.frame(limits, centres, Config.Land.tileSize)
	BuildCamera.enter(basePart, x, z, distance)
end

-- Why build mode can't open now, or nil (section 4.2: only on your own
-- plot; a [Release] "Teleport home" button can come later).
local function closedReason(): string?
	local plotModel, basePart = findMyPlot()
	if plotModel == nil or basePart == nil then
		return "Your cinema is still loading. Try again in a moment."
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local spot = basePart.CFrame:PointToObjectSpace(root.Position)
		local awayX = math.abs(spot.X) - basePart.Size.X / 2
		local awayZ = math.abs(spot.Z) - basePart.Size.Z / 2
		if awayX > AWAY_STUDS or awayZ > AWAY_STUDS then
			return "Go back to your cinema to build."
		end
	end
	return nil
end

local function open()
	local reason = closedReason()
	local plotModel, basePart = findMyPlot()
	if reason or plotModel == nil or basePart == nil then
		-- B pressed away from your plot (the rail's Build button says it too).
		ToastController.show(reason or "Your cinema is still loading. Try again in a moment.", "info")
		return
	end
	plot, base = plotModel, basePart
	view = nil
	Floors.level = 0
	BuildCamera.setLift(0)
	clearGuides() -- a fresh plot (or a new one after a rejoin): draw them again
	-- Seating first: seats are what you build most, and the guide and the
	-- NEXT GOAL chip send you here for them (counters are only moved or
	-- restyled). Playtest 2026-12-09, finding 6.
	currentTab = "Seating"
	refreshTabs()
	buildItemButtons()
	setMode("Browse")
	enterCamera(plotModel, basePart)
	-- The floor switch's arrows are named too: floors are easy to miss.
	status(
		`Pick something to build or {if touchOnly() then "tap" else "click"} what you built. ▲ ▼ change floors.`
	)
end

local function toggle()
	if mode == "Off" then
		open()
	else
		selectItem(nil)
		setMode("Off")
	end
end

-- Click or tap in the world (not on a button).
local function pointAt(ray: Ray, isTap: boolean)
	if mode == "Floor" then
		-- A tap picks the room or square to lay (D-044): LAY lays it, and a
		-- finger on it drags an area. It drops an area drawn before.
		if pending == nil then
			aimWith(ray)
			FloorTool.drag = nil
			FloorTool.refresh()
			refreshActions()
		end
		return
	end
	if mode == "Paint" then
		-- Pick or unpick what to paint (D-030), or upstairs the floor under it
		-- (D-044); the world only changes on APPLY.
		local model = if pending == nil then itemUnder(ray) else nil
		if model then
			toggleMark(model)
		elseif pending == nil then
			FloorTool.paintTap(ray)
		end
		return
	end
	if mode == "Place" or mode == "Move" then
		if pending then
			return -- the ghost waits for the server's answer (5.5)
		end
		if drag then
			Drags.clear() -- a tap elsewhere drops the line drawn (D-031)
			refreshActions()
		end
		aimWith(ray)
		if isTap then
			drawGhost() -- on a phone: tap to aim, then press PLACE
		else
			confirm()
		end
		return
	end
	if mode == "Browse" or mode == "Selected" or mode == "Land" then
		local model = itemUnder(ray)
		local placedId = model and model:GetAttribute("PlacedId")
		local forSale = if type(placedId) == "number" then nil else tileForSale(ray)
		if type(placedId) == "number" then
			selectItem(placedId)
			setMode("Selected")
			local itemId = model and model:GetAttribute("ItemId")
			local def = if type(itemId) == "string" then BuildCatalog.byId[itemId] else nil
			status(if def then def.name else "")
		elseif forSale then
			askLand(forSale) -- land for sale: buy it from here (5.6)
		else
			selectItem(nil)
			setMode("Browse")
		end
	end
end

-- The model the server put at `target` (the one with its placedId, or for a
-- new item the one now standing there), once its change reached this screen.
local function landedModel(itemId: string, target: Placement): Model?
	local folder = plot and plot:FindFirstChild("Layout")
	if folder == nil then
		return nil
	end
	for _, child in folder:GetChildren() do
		if
			child:IsA("Model")
			and child:GetAttribute("ItemId") == itemId
			and child:GetAttribute("GridX") == target.x
			and child:GetAttribute("GridZ") == target.z
			and child:GetAttribute("Rotation") == target.rotation
			and child:GetAttribute("Level") == target.level -- nil on the ground (D-037)
			and (target.placedId == 0 or child:GetAttribute("PlacedId") == target.placedId)
		then
			return child
		end
	end
	return nil
end

-- 5.5, "ok -> pop": what you placed, moved or turned pops where it landed.
-- The floor pops at once (from the request, so it never waits for the
-- model); the model flashes as soon as it is here.
local function popLanded(itemId: string, target: Placement)
	local def = BuildCatalog.byId[itemId]
	local basePart = base
	if def == nil or basePart == nil then
		return
	end
	local cx, cz = BuildGrid.centreStuds(params, def, target)
	local floor = basePart.CFrame
		* CFrame.new(cx, basePart.Size.Y / 2 + Floors.lift(target.level), cz)
		* CFrame.Angles(0, target.rotation * math.pi / 2, 0)
	BuildFx.spread(floor, def.width * params.cellSize, def.depth * params.cellSize)
	task.spawn(function()
		for _ = 1, LANDED_LOOKS do
			local model = landedModel(itemId, target)
			if model then
				BuildFx.flash(model)
				return
			end
			task.wait(LANDED_LOOK_SECONDS)
		end
	end)
end

-- A drag's items landed (D-031): one gold square spreads from under all of them.
function Drags.pop(batch: { Placement }?)
	local basePart = base
	if batch == nil or basePart == nil or #batch == 0 then
		return
	end
	local x0: number = math.huge
	local z0: number = math.huge
	local x1: number = -math.huge
	local z1: number = -math.huge
	for _, entry in batch do
		local def = BuildCatalog.byId[entry.itemId]
		if def then
			local rect = BuildGrid.footprint(def, entry)
			x0 = math.min(x0, rect.x0)
			z0 = math.min(z0, rect.z0)
			x1 = math.max(x1, rect.x1)
			z1 = math.max(z1, rect.z1)
		end
	end
	if x1 <= x0 or z1 <= z0 then
		return
	end
	local cx = ((x0 + x1) / 2 - params.cols / 2) * params.cellSize
	local cz = ((z0 + z1) / 2 - params.rows / 2) * params.cellSize
	BuildFx.spread(
		basePart.CFrame * CFrame.new(cx, basePart.Size.Y / 2 + Floors.lift(batch[1].level), cz),
		(x1 - x0) * params.cellSize,
		(z1 - z0) * params.cellSize
	)
end

local function onResult(requestId: unknown, ok: unknown, reason: unknown, info: unknown)
	local waiting = pending
	if waiting == nil or requestId ~= waiting.id then
		return
	end
	pending = nil
	view = nil -- the plot changed (or we were wrong about it): read it again
	if waiting.kind == "many" then
		Drags.clear() -- built (or not): the models (or the ghost) show again
	end
	Undo.refresh()
	local def = BuildCatalog.byId[waiting.itemId]
	local name = if def then def.name else "Item"
	if ok ~= true then
		-- 5.5: the ghost shakes red, a note says why, and you stay placing.
		local code = if type(reason) == "string" then reason else nil
		local text = explain(code, waiting.itemId)
		if waiting.kind == "undo" and code == "TooExpensive" then
			text = "You need more cash to buy it back."
		end
		ToastController.show(text, "error")
		if waiting.kind == "place" or waiting.kind == "move" or waiting.kind == "swap" then
			shakeUntil = os.clock() + SHAKE_SECONDS
		elseif waiting.kind == "floor" then
			FloorTool.answered(false, info)
		end
		refreshActions()
		return
	end
	local target = waiting.target
	if target then
		popLanded(waiting.itemId, target)
	end
	-- Taking a floor up gives nothing back: it swishes like UNDO (D-063).
	local erased = waiting.kind == "floor" and FloorTool.sent ~= nil and FloorTool.sent.erase
	BuildFx.sound(if erased then "undo" else waiting.kind, waiting.gift)
	if waiting.kind == "many" then
		local batch = waiting.batch
		local count = if batch then #batch else 0
		Drags.pop(batch)
		status(if count == 1 then `{name} placed!` else `{count} things placed!`, COLORS.ok)
	elseif waiting.kind == "swap" then
		status(`{name} swapped in!`, COLORS.ok)
		-- A counter or screen style swapped in goes back to browsing, like
		-- placing one (5.5); a door or window stays picked for the next wall.
		if mode == "Place" and def and (def.counterTag ~= nil or def.audience ~= nil) then
			setMode("Browse")
		end
	elseif waiting.kind == "floor" then
		FloorTool.answered(true, info)
	elseif waiting.kind == "up" and target then
		status(`{name} copied up to {Floors.name(BuildGrid.levelOf(target))}!`, COLORS.ok)
	elseif waiting.kind == "undo" then
		status(Undo.text(info), COLORS.ok)
	elseif waiting.kind == "place" then
		status(`{name} placed!`, COLORS.ok)
		-- Seats, walls, floors and decor stay picked, turned the same way, so
		-- a row of seats is a few taps on PLACE; counters and screens go back
		-- to browsing (5.5).
		if mode == "Place" and def and (def.counterTag ~= nil or def.audience ~= nil) then
			setMode("Browse")
		end
	elseif waiting.kind == "move" then
		status(`{name} moved!`, COLORS.ok)
		setMode("Selected")
	elseif waiting.kind == "rotate" then
		status(`{name} turned!`, COLORS.ok)
	elseif waiting.kind == "sell" then
		status(if waiting.gift then `{name} removed!` else `{name} sold!`, COLORS.ok)
		selectItem(nil)
		setMode("Browse")
	elseif waiting.kind == "paint" then
		-- You stay in the Paint tab with the same brush, to paint more.
		local painted = paintApplied()
		status(if painted == 1 then "Painted!" else `{painted} things painted!`, COLORS.ok)
		refreshActions()
	end
	-- The new model may land a moment after the answer.
	task.delay(0.2, function()
		if mode ~= "Off" then
			if selectedId then
				selectItem(selectedId)
			end
			refreshActions()
			refreshCatalog()
		end
	end)
end

-- Top right (section 5.3): turn the camera left / right, and DONE. Sized
-- from the screen's height like the HUD rail (Theme: 44 to 80 px).
local function buildTopBar()
	topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.AnchorPoint = Vector2.new(1, 0)
	topBar.Position = UDim2.new(1, -Theme.PADDING, 0, Theme.PADDING)
	topBar.Size = UDim2.fromScale(1, Theme.BUTTON_HEIGHT)
	topBar.BackgroundTransparency = 1
	topBar.Visible = false
	topBar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Theme.PADDING)
	layout.Parent = topBar

	local function square(button: GuiObject, wide: number)
		button.SizeConstraint = Enum.SizeConstraint.RelativeYY
		button.Size = UDim2.fromScale(wide, 1)
		local limits = Instance.new("UISizeConstraint")
		limits.MinSize = Vector2.new(Theme.MIN_TAP * wide, Theme.MIN_TAP)
		limits.MaxSize = Vector2.new(Theme.MAX_TAP * wide, Theme.MAX_TAP)
		limits.Parent = button
	end
	-- UNDO (D-031): greyed out while there is nothing the server can take back.
	local undoNow = Kit.button(topBar, { name = "Undo", text = "UNDO", icon = "undo", order = 0 })
	square(undoNow, 2)
	undoNow.Activated:Connect(function()
		Undo.run()
	end)
	undoButton = undoNow
	local turnLeft = Kit.button(topBar, { name = "TurnLeft", icon = "turnLeft", order = 1 })
	square(turnLeft, 1)
	turnLeft.Activated:Connect(function()
		BuildCamera.turn(-1)
	end)
	local turnRight = Kit.button(topBar, { name = "TurnRight", icon = "turnRight", order = 2 })
	square(turnRight, 1)
	turnRight.Activated:Connect(function()
		BuildCamera.turn(1)
	end)
	local done =
		Kit.button(topBar, { name = "Done", text = "DONE", style = "gold", icon = "check", order = 3 })
	square(done, 2)
	done.Activated:Connect(function()
		if mode ~= "Off" then
			toggle()
		end
	end)
	-- Land price tags keep clear of these buttons, not of the bar's whole
	-- width (BuildLand.keepTagsClear).
	for _, child in topBar:GetChildren() do
		if child:IsA("GuiObject") then
			BuildLand.keepTagsClear(child)
		end
	end
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "BuildMode"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- Kit's candy buttons stack their parts by sibling order
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2 -- over the HUD, under panels and toasts (docs/05-UI.md section 3)
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	-- The catalog's tabs, then Paint (D-030).
	local tabs = table.clone(BuildCatalog.categories)
	table.insert(tabs, PAINT_TAB)
	drawer = CatalogDrawer.mount({
		gui = gui,
		categories = tabs,
		onTab = onTab,
		onCard = onCard,
		onChip = Chips.pick,
	})
	paintPalette = PaintPalette.mount(drawer.body, {
		onColor = pickColor,
		onFinish = pickFinish,
		onLocked = function(text: string)
			status(text) -- a Star Paint finish without the pass (D-059)
		end,
	})

	bar = ActionBar.mount(gui, drawer.frame)
	Floors.switch = FloorSwitch.mount(gui, Floors.go) -- ▲ the floor ▼ (D-037)
	Height.switch = FloorSwitch.mount(gui, Height.step, "HeightSwitch") -- ▲ HEIGHT ▼ (D-049)
	-- It stays beside the action bar while the catalog slides up and down.
	bar.frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
		Height.refresh()
	end)

	buildTopBar()
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Opens build mode, or closes it (the rail's Build button, like B).
function BuildController.toggle()
	if started then
		toggle()
	end
end

-- Opens build mode on catalog tab `tab` ("Seating", "Screens"), or turns
-- to it when build mode is open; nil opens it as the Build button does.
-- `hint` goes in the status line ("Tap a price tag ..."). The NEXT GOAL
-- chip's "take me there" (GoalController, D-054).
function BuildController.openOn(tab: string?, hint: string?)
	if not started then
		return
	end
	if mode == "Off" then
		open()
		if mode == "Off" then
			return -- away from your plot, or still loading: open said why
		end
	end
	if tab and table.find(BuildCatalog.categories, tab) then
		onTab(tab)
	end
	if hint then
		status(hint)
	end
end

-- Opens build mode for a land goal (the NEXT GOAL chip): as openOn with no
-- tab, then the camera moves out until the price tags on the land for sale
-- clear the HUD, the ones wearing FITS A SCREEN first (BuildLand.frameTags;
-- round 3 playtest, 2026-12-25, finding 3).
function BuildController.openOnLand(hint: string?)
	BuildController.openOn(nil, hint)
	if mode ~= "Off" then
		BuildLand.frameTags()
	end
end

-- Opens build mode on Floor 2, for the goal that asks for things there
-- (D-093): the floor switch's own line then says what is next (unlock a
-- tile, lay its floor, or build).
function BuildController.openUpstairs()
	BuildController.openOn(nil)
	if mode ~= "Off" and Floors.level ~= 1 then
		Floors.go(1 - Floors.level)
	end
end

-- Opens build mode with the award `itemId` in hand, ready to place (the
-- award banner's PLACE IT, D-093): the Decor tab on its Awards chip. One
-- that can't be placed now says why, as a tap on its card does.
function BuildController.openOnAward(itemId: string)
	local def = BuildCatalog.byId[itemId]
	if def == nil then
		return
	end
	BuildController.openOn(def.category)
	if mode == "Off" then
		return
	end
	Chips.pick(def.group)
	onCard(itemId)
end

-- The goal an award (D-093) is still to be won with: its number and its
-- words. nil once it is won (the server keeps the list on the player:
-- AwardsWon), and for anything that is no award.
function BuildController.awardGoal(itemId: string): (number?, string?)
	-- Required here, not at the top: this file is at Luau's 200 locals.
	local GoalChain = require(Logic:WaitForChild("GoalChain"))
	local goal = GoalChain.byAward[itemId]
	if goal == nil then
		return nil, nil
	end
	local won = player:GetAttribute("AwardsWon")
	if type(won) == "string" and table.find(string.split(won, ","), itemId) then
		return nil, nil
	end
	return GoalChain.number(goal.id), goal.text
end

-- Whether the player's cinema has an `itemId` standing in it now.
function BuildController.hasItem(itemId: string): boolean
	local current = getView()
	return current ~= nil and BuildGrid.count(current.layout, itemId) > 0
end

function BuildController.isOpen(): boolean
	return mode ~= "Off"
end

-- Why the Build button can't open build mode now (far from your plot, or
-- still loading), or nil. Closing always works.
function BuildController.blockedReason(): string?
	if mode ~= "Off" then
		return nil
	end
	return closedReason()
end

-- `listener(open)` runs whenever build mode opens or closes.
function BuildController.onChanged(listener: (open: boolean) -> ())
	table.insert(changedListeners, listener)
end

-- `listener()` runs when a tapped card costs more than your cash (the HUD
-- shakes the cash pill, as it does for the Upgrades panel).
function BuildController.onTooExpensive(listener: () -> ())
	table.insert(tooExpensiveListeners, listener)
end

-- Land price tags keep clear of `object` while it is drawn in build mode:
-- for other scripts' GUI in the screen's top row (the HUD's cash pill).
function BuildController.keepTagsClear(object: GuiObject)
	BuildLand.keepTagsClear(object)
end

function BuildController.init() end

function BuildController.start()
	remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	DragPreview.setColors({ ok = COLORS.ok, bad = COLORS.bad, swap = COLORS.swap, wait = COLORS.front })
	buildGui()
	started = true
	local result = remotes:WaitForChild("BuildResult") :: RemoteEvent
	result.OnClientEvent:Connect(onResult)
	-- An award won while its card shows opens at once (D-093).
	player:GetAttributeChangedSignal("AwardsWon"):Connect(function()
		if mode ~= "Off" then
			refreshCatalog()
		end
	end)
	BuildCamera.start()
	-- A right click (no drag) cancels or goes back one step; while browsing
	-- it does nothing, so a stray click never closes build mode.
	BuildCamera.onRightClick(function()
		if mode ~= "Off" and mode ~= "Browse" and pending == nil then
			back()
		end
	end)
	-- A finger that lands on the ghost drags the ghost, not the camera.
	BuildCamera.setTouchClaim(claimTouch)
	-- A tap on a land price tag asks to buy that tile (5.6).
	BuildLand.onTag(askLand)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return -- typing in chat, or pressing a button
		end
		if input.KeyCode == Enum.KeyCode.B then
			toggle()
		elseif mode == "Off" then
			return
		elseif
			input.KeyCode == Enum.KeyCode.Z
			and (
				UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
			)
		then
			Undo.run() -- Ctrl+Z (D-031)
		elseif input.KeyCode == Enum.KeyCode.R then
			if pending == nil then
				rotate()
			end
		elseif input.KeyCode == Enum.KeyCode.C then
			Copy.press() -- COPY a selected item (slice 2)
		elseif input.KeyCode == Enum.KeyCode.PageUp then
			Floors.go(1) -- the floor above (D-037)
		elseif input.KeyCode == Enum.KeyCode.PageDown then
			Floors.go(-1)
		elseif input.KeyCode == Enum.KeyCode.F then
			FloorTool.toggle() -- the floor tool, upstairs (D-044)
		elseif input.KeyCode == Enum.KeyCode.U then
			FloorTool.up() -- a selected wall, one floor up (D-044)
		elseif input.KeyCode == Enum.KeyCode.T then
			Height.step(1) -- a light or decor item a stud higher, while placing or moving it (D-049)
		elseif input.KeyCode == Enum.KeyCode.G then
			Height.step(-1)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			local ray = mouseRay()
			if ray == nil then
				return
			end
			if mode == "Floor" then
				-- The floor tool: a click lays the room or square under the
				-- mouse on release, a drag before that any rectangle (D-044).
				if pending == nil then
					aimWith(ray)
					FloorTool.press(nil)
				end
				return
			end
			-- A wall piece, seat, rope, decor or floor: the click places on
			-- release, and a drag before that lays a line or area (D-031).
			if mode == "Place" and pending == nil and drag == nil and Drags.kindOf(pickedId) ~= nil then
				aimWith(ray)
				if Drags.begin(nil) then
					return
				end
			end
			pointAt(ray, false)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			touches[input] = { position = input.Position, at = os.clock() }
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local drawing = drag
		local camera = Workspace.CurrentCamera
		local floorDrag = FloorTool.drag
		if drawing and drawing.input == input and camera then
			-- A finger drawing a line or area from the ghost (D-031).
			local x, z = cellOnFloor(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
			if x and z then
				Drags.moveTo(x, z)
			end
		elseif floorDrag and floorDrag.input == input and camera then
			-- A finger dragging a floor area from the picked square (D-044).
			local x, z = cellOnFloor(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
			if x and z then
				FloorTool.moveTo(x, z)
			end
		elseif ghostDrag ~= nil then
			dragGhost(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local floorDrag = FloorTool.drag
		if
			floorDrag
			and floorDrag.input == nil
			and input.UserInputType == Enum.UserInputType.MouseButton1
		then
			FloorTool.release(nil) -- the mouse let go: lay what the preview shows (D-044)
			return
		end
		local drawing = drag
		if
			drawing
			and drawing.input == nil
			and not drawing.waiting
			and input.UserInputType == Enum.UserInputType.MouseButton1
		then
			-- The mouse let go: a drag builds what it shows; a click places
			-- the ghost (or swaps it in) as before (D-031).
			if drawing.moved then
				Drags.send()
			else
				Drags.clear()
				confirm()
			end
			return
		end
		if claimed[input] then
			-- A finger that held the ghost: never a tap on the floor.
			claimed[input] = nil
			touches[input] = nil
			local held = ghostDrag
			if held and held.input == input then
				ghostDrag = nil
			end
			FloorTool.release(input) -- a finger that dragged a floor area: LAY lays it
			if drawing and drawing.input == input then
				if drawing.moved then
					drawing.done = true -- PLACE builds it (D-031)
				else
					Drags.clear()
				end
				refreshActions()
			end
			return
		end
		local touch = touches[input]
		if touch == nil then
			return
		end
		touches[input] = nil
		local moved = (input.Position - touch.position).Magnitude
		local camera = Workspace.CurrentCamera
		if
			mode ~= "Off"
			and camera
			and os.clock() - touch.at <= TAP_MAX_SECONDS
			and moved <= TAP_MAX_PIXELS
		then
			pointAt(camera:ScreenPointToRay(input.Position.X, input.Position.Y), true)
		end
	end)

	local sinceCatalog = 0
	RunService.RenderStepped:Connect(function(dt)
		if mode == "Off" then
			return
		end
		local drawing = drag
		if drawing and drawing.input == nil and not drawing.waiting then
			-- The mouse draws a line or area from the ghost (D-031): the
			-- ghost stays where the drag began.
			local ray = mouseRay()
			if ray then
				local x, z = cellOnFloor(ray)
				if x and z then
					Drags.moveTo(x, z)
				end
			end
		elseif drawing then
			Drags.refresh() -- a finger's line: the cash or the plot may change
			if drawing.waiting and pending == nil then
				Drags.clear() -- the answer never came (send's time-out)
			end
		elseif
			(mode == "Place" or mode == "Move" or mode == "Floor")
			and pending == nil
			and followsMouse()
		then
			-- The ghost follows the mouse once it moves from where placing
			-- began, and stays put while the mouse is over build mode's
			-- buttons (so a click on PLACE places it where it is). Reaching
			-- the buttons puts it back where the mouse last rested. The
			-- floor tool's room or square follows it the same way (D-044).
			local at = UserInputService:GetMouseLocation()
			local now = os.clock()
			local anchor = mouseAnchor
			if anchor and (at - anchor).Magnitude >= FOLLOW_PIXELS then
				mouseAnchor = nil
			end
			local over = mouseOverButtons(at)
			if mouseAnchor ~= nil then
				Rest.remember(now) -- where the ghost starts counts as aimed at
			elseif not over then
				local ray = mouseRay()
				if ray then
					aimWith(ray)
				end
				Rest.note(at, now)
			elseif not wasOverButtons then
				Rest.back(now)
			end
			wasOverButtons = over
		end
		local floorDrag = FloorTool.drag
		if mode == "Floor" and floorDrag and floorDrag.input == nil and pending == nil then
			-- The mouse drags a floor area (D-044).
			local ray = mouseRay()
			if ray then
				local x, z = cellOnFloor(ray)
				if x and z then
					FloorTool.moveTo(x, z)
				end
			end
		end
		FloorTool.refresh() -- cheap unless the room, square or area changed
		drawGhost()
		drawGuides() -- cheap unless a counter moved
		drawLand() -- cheap unless the land, the price or the question changed
		if mode == "Selected" and selectedId and modelOf(selectedId) == nil and pending == nil then
			selectItem(nil) -- sold or reset elsewhere
			setMode("Browse")
		end
		sinceCatalog += dt
		if sinceCatalog >= 0.5 then
			sinceCatalog = 0
			Undo.refresh() -- UNDO dims when the last action is 2 minutes old
			Floors.hide() -- new items, slabs and people above the floor you build on
			Floors.refresh() -- the switch follows the catalog and the chat
			Height.refresh() -- ...and the height switch the action bar
			refreshCatalog() -- prices turn green as cash comes in
			Warning.update() -- the server marks what guests can't reach after each change
			if mode == "Paint" then
				-- Something picked to paint was sold or rebuilt meanwhile.
				local gone = false
				for placedId, mark in marks do
					if mark.model.Parent == nil then
						unmark(placedId, false)
						gone = true
					end
				end
				if gone then
					refreshActions()
					showPaintHint()
				end
			end
			local tile = landAsk
			local current = getView()
			if mode == "Land" and tile and current then
				local afford = cash() >= Floors.price(current)
				if afford ~= landAfford then
					askLand(tile) -- BUY lights up (or dims) as the cash changes
				end
			end
		end
	end)
end

return BuildController
