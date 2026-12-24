--!strict
-- BuildLand: what build mode shows on the land (docs/05-UI.md 5.1 step 3
-- and 5.6). On land you own, the 2-stud grid you build on. On each tile you
-- can buy next, a dashed outline and a price tag you can tap ("$750, TAP TO
-- BUY"). The tile being asked about gets a gold wash. Client only, and only
-- while building.
--
-- It only draws. BuildController owns the state (which tile is asked about,
-- what you can afford), asks the server to buy (RequestBuyLand, the same
-- rules as the FOR SALE signs) and calls `update` every frame: it redraws
-- only when something it shows changes. A tile that becomes yours while you
-- build flashes gold (BuildFx). Every frame it hides the tags that can't be
-- read or clicked: under the top bars, Roblox's chat window, the catalog or
-- the action bar, or behind a nearer tag (placing test, finding 2).
--
-- Floors (docs/16-FLOORS.md, D-037): building on Floor 2, 3 or 4 (or in
-- the basement), the same things show on that floor: the grid on the floor
-- tiles bought there, and a price tag on each tile you can unlock up there
-- (or dig) next ("$1,000, TAP TO UNLOCK"; "$1,500, TAP TO DIG"). Up there,
-- unlocking lays no floor: the floor tool does (D-044).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildView = require(Logic:WaitForChild("BuildView"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))
local PayoutText = require(Logic:WaitForChild("PayoutText"))

local BuildFx = require(script.Parent:WaitForChild("BuildFx"))
local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

export type Tile = { col: number, row: number }

export type State = {
	base: BasePart, -- the plot's base part: its top is the floor
	land: Instance?, -- the plot's Land folder (Tile_col_row parts, from Systems/Land)
	owned: { [string]: boolean }, -- LandGrid keys of the tiles you own
	level: number, -- the floor being built on: 0 the ground, 1 to 3 Floor 2 to 4, -1 the basement (docs/16-FLOORS.md)
	floors: { [string]: boolean }, -- floor tiles bought, "col,row,level" (LandGrid.floorKey)
	price: number, -- what the next tile costs (on a floor up: a floor tile there)
	canAfford: boolean,
	touch: boolean, -- "TAP TO BUY" instead of "CLICK TO BUY"
	asked: Tile?, -- the tile whose question is open
	keepOut: { BuildView.ScreenBox }, -- screen pixels where build mode's UI would hide a tag or take its tap
}

local LINE_STUDS = 0.08 -- grid line width
local LINE_LIFT = 0.05 -- over the floor (no flicker from far away), still under carpets (0.1)
local LINE_TRANSPARENCY = 0.75
local DASHES = 4 -- per edge of a tile for sale
local DASH_SHARE = 0.6 -- of each quarter of the edge
local DASH_STUDS = 0.3
local TAG_LIFT = 8.5 -- studs over the tile: above the FOR SALE board (its top is at 6.3)
local WASH_TRANSPARENCY = 0.6
local TAG_GAP = 4 -- px: a tag closer than this to a nearer tag hides
local TAG_RISE_MOST = 2 -- tag heights: a tag this far under the catalog drawer still rises over it (BuildView.tagLifts)
local CHAT_CHECK_SECONDS = 0.5

local params = Config.Land
local cellStuds = BuildCatalog.settings.cellSize -- the grid you build on (2 studs)
local levelHeight = BuildCatalog.settings.levelHeight
local topLevel = BuildCatalog.settings.topLevel
local bottomLevel = BuildCatalog.settings.bottomLevel
local cellsPerTile = params.tileSize // cellStuds
local player = Players.LocalPlayer

local BuildLand = {}

local onTag: (tile: Tile) -> () = function(_tile: Tile) end
local floor: Folder? = nil -- the grid, the dashes and the wash (Workspace)
local tags: Folder? = nil -- the price tags (PlayerGui, so they can be tapped)
local drawnKey: string? = nil
-- What you had on the floor shown when it was last drawn; nil when not building.
local seen: { level: number, built: { [string]: boolean } }? = nil

-- The tags on screen now: where each floats (world) and its size (px).
type ShownTag = { gui: BillboardGui, anchor: Vector3, width: number, height: number }
local shownTags: { ShownTag } = {}
local chatCheckedAt = -math.huge
local chatBottom: number? = nil -- Roblox's chat window, in screen pixels; nil when closed
local chatRight = 0

local function flatPart(parent: Instance, name: string, color: Color3, transparency: number): Part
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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A flat piece of floor from local (x0, z0) to (x1, z1), in studs.
local function lay(part: Part, base: BasePart, x0: number, z0: number, x1: number, z1: number, lift: number)
	part.Size = Vector3.new(math.max(x1 - x0, 0.05), 0.05, math.max(z1 - z0, 0.05))
	part.CFrame = base.CFrame * CFrame.new((x0 + x1) / 2, base.Size.Y / 2 + lift, (z0 + z1) / 2)
end

-- Local studs of a tile's corner with the smallest x and z.
local function tileCorner(col: number, row: number): (number, number)
	local x, z = LandGrid.tileCenter(params, col, row)
	return x - params.tileSize / 2, z - params.tileSize / 2
end

-- The tiles you can build on, on the floor shown: land you own on the
-- ground, the floor tiles bought on any other floor. LandGrid keys.
local function builtOn(state: State): { [string]: boolean }
	if state.level == 0 then
		return state.owned
	end
	local built: { [string]: boolean } = {}
	for row = 1, params.rows do
		for col = 1, params.cols do
			if state.floors[LandGrid.floorKey(col, row, state.level)] then
				built[LandGrid.key(col, row)] = true
			end
		end
	end
	return built
end

local function drawGrid(folder: Folder, base: BasePart, built: { [string]: boolean }, up: number)
	local halfWidth = params.cols * params.tileSize / 2
	local halfDepth = params.rows * params.tileSize / 2
	local half = LINE_STUDS / 2
	local lines = BuildView.gridLines(function(col: number, row: number): boolean
		return built[LandGrid.key(col, row)] == true
	end, params.cols, params.rows, cellsPerTile)
	for _, line in lines do
		local x0, z0 = -halfWidth + line.x0 * cellStuds, -halfDepth + line.z0 * cellStuds
		local x1, z1 = -halfWidth + line.x1 * cellStuds, -halfDepth + line.z1 * cellStuds
		local part = flatPart(folder, "GridLine", Theme.Colors.text, LINE_TRANSPARENCY)
		lay(part, base, x0 - half, z0 - half, x1 + half, z1 + half, up + LINE_LIFT)
	end
end

-- The tiles you can buy next on the floor shown.
local function forSale(state: State): { Tile }
	if state.level == 0 then
		return LandGrid.buyable(params, state.owned)
	end
	return LandGrid.buyableFloors(params, state.owned, state.floors, state.level, topLevel, bottomLevel)
end

-- A dashed outline just inside a tile for sale: DASHES dashes on each
-- edge, each in the middle of its stretch, so the corners show as gaps.
local function drawDashes(folder: Folder, base: BasePart, tile: Tile, up: number)
	local x0, z0 = tileCorner(tile.col, tile.row)
	local size = params.tileSize
	local stretch = size / DASHES
	local length = stretch * DASH_SHARE
	local width = DASH_STUDS
	local function dash(xa: number, za: number, xb: number, zb: number)
		lay(
			flatPart(folder, "ForSaleEdge", Theme.Colors.gold, 0.15),
			base,
			xa,
			za,
			xb,
			zb,
			up + LINE_LIFT * 2
		)
	end
	for i = 0, DASHES - 1 do
		local from = i * stretch + (stretch - length) / 2
		local to = from + length
		dash(x0 + from, z0, x0 + to, z0 + width) -- the near and far edges
		dash(x0 + from, z0 + size - width, x0 + to, z0 + size)
		dash(x0, z0 + from, x0 + width, z0 + to) -- the left and right edges
		dash(x0 + size - width, z0 + from, x0 + size, z0 + to)
	end
end

local function tagHeight(): number
	local camera = Workspace.CurrentCamera
	local screen = if camera then camera.ViewportSize.Y else 600
	return math.max(Theme.MIN_TAP, math.floor(Theme.tapSize(screen) * 0.8))
end

-- "$750" over "TAP TO BUY", floating over the tile; a tap on it calls onTag.
local function makeTag(folder: Folder, adornee: BasePart, tile: Tile, state: State)
	local height = tagHeight()
	local width = math.floor(height * 2.2)
	local up = state.level * levelHeight -- on another floor, the tag floats over that floor
	local billboard = Instance.new("BillboardGui")
	billboard.Name = `Tag_{tile.col}_{tile.row}`
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(width, height)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, up + TAG_LIFT, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	-- Without Active a click goes through the tag to the floor: it would
	-- place the ghost instead of asking about the land (placing test, C3).
	billboard.Active = true
	billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- A dark candy tag (D-035), gold while its tile is the one asked about.
	local asked = state.asked
	local isAsked = asked ~= nil and asked.col == tile.col and asked.row == tile.row
	local button = Kit.button(billboard, { name = "Buy", style = if isAsked then "gold" else "dark" })
	local price = Kit.label(button, {
		name = "Price",
		text = `${PayoutText.withCommas(state.price)}`,
		position = UDim2.fromScale(0.5, 0.06),
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.9, 0.46),
		color = if isAsked
			then Theme.Colors.text
			elseif state.canAfford then Theme.Colors.heading
			else Theme.Colors.error,
		maxText = 40,
		stroke = true,
	})
	price.ZIndex = 4
	-- Up there a tile is unlocked: you lay its floor yourself (D-044).
	local verb = if state.level == 0 then "BUY" elseif state.level < 0 then "DIG" else "UNLOCK"
	local hint = Kit.label(button, {
		name = "Hint",
		text = if state.touch then `TAP TO {verb}` else `CLICK TO {verb}`,
		position = UDim2.fromScale(0.5, 0.52),
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.9, 0.3),
		minText = 8,
		maxText = 24,
		stroke = true,
		font = "title",
	})
	hint.ZIndex = 4
	button.Activated:Connect(function()
		onTag(tile)
	end)
	billboard.Parent = folder
	table.insert(shownTags, {
		gui = billboard,
		anchor = adornee.Position + Vector3.new(0, up + TAG_LIFT, 0),
		width = width,
		height = height,
	})
end

-- Roblox's chat window (top left), checked twice a second the same way the
-- HUD's rail is (HudController): the screen from its right and bottom edges
-- up and left, or nil while it is closed. GUI positions are counted from
-- under the top bar, so the inset is added; if it were already in, this
-- would only hide a tag too many, never show one the chat takes the tap of.
local function chatBox(now: number): BuildView.ScreenBox?
	if now - chatCheckedAt >= CHAT_CHECK_SECONDS then
		chatCheckedAt = now
		chatBottom = nil
		local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		local ok, active = pcall(function()
			return StarterGui:GetCore("ChatActive")
		end)
		local open = if ok and type(active) == "boolean" then active else true
		if config and config.Enabled and open then
			local inset = GuiService:GetGuiInset()
			chatBottom = config.AbsolutePosition.Y + config.AbsoluteSize.Y + inset.Y
			chatRight = config.AbsolutePosition.X + config.AbsoluteSize.X + inset.X
		end
	end
	local bottom = chatBottom
	if bottom == nil then
		return nil
	end
	return { x0 = -math.huge, y0 = -math.huge, x1 = chatRight, y1 = bottom }
end

-- Shows only the tags that can be read and clicked (placing test, finding
-- 2; the rule is BuildView.visibleTags). A hidden tag's tile keeps its gold
-- dashes, and a tap on its floor still asks about it. A tag just under the
-- catalog drawer first rises over its top edge (BuildView.tagLifts; playtest
-- 2026-12-24, finding 6), moved up on screen by its StudsOffset, which is
-- turned with the camera.
local function placeTags(keepOut: { BuildView.ScreenBox })
	local camera = Workspace.CurrentCamera
	if camera == nil or #shownTags == 0 then
		return
	end
	local boxes = table.clone(keepOut)
	local chat = chatBox(os.clock())
	if chat then
		table.insert(boxes, chat)
	end
	local spots: { BuildView.TagSpot } = {}
	for _, tag in shownTags do
		local point: Vector3, onScreen: boolean = camera:WorldToViewportPoint(tag.anchor)
		table.insert(spots, {
			x = point.X,
			y = point.Y,
			depth = point.Z,
			onScreen = onScreen,
			width = tag.width,
			height = tag.height,
		})
	end
	local lifts = BuildView.tagLifts(spots, boxes, tagHeight() * TAG_RISE_MOST, TAG_GAP)
	for index, spot in spots do
		spot.y -= lifts[index]
	end
	local shown = BuildView.visibleTags(spots, boxes, TAG_GAP)
	-- Studs one pixel covers one stud in front of the camera.
	local perPixel = 2 * math.tan(math.rad(camera.FieldOfView) / 2) / math.max(camera.ViewportSize.Y, 1)
	for index, tag in shownTags do
		local show = shown[index] == true
		if tag.gui.Enabled ~= show then
			tag.gui.Enabled = show
		end
		local rise = if show then lifts[index] * perPixel * spots[index].depth else 0
		if math.abs(tag.gui.StudsOffset.Y - rise) > 0.01 then
			tag.gui.StudsOffset = Vector3.new(0, rise, 0)
		end
	end
end

-- Everything the drawing depends on, as one string.
local function keyOf(state: State): string
	local bits: { string } = {}
	for row = 1, params.rows do
		for col = 1, params.cols do
			local up, down = LandGrid.floorReach(state.floors, col, row, topLevel, bottomLevel)
			table.insert(bits, if state.owned[LandGrid.key(col, row)] then `{up}{down}` else "-")
		end
	end
	local asked = state.asked
	local askedKey = if asked then `{asked.col},{asked.row}` else "-"
	return `{state.level}|{table.concat(bits)}|{state.price}|{state.canAfford}|{state.touch}|{askedKey}|{tagHeight()}`
end

local function removeDrawn()
	if floor then
		floor:Destroy()
		floor = nil
	end
	if tags then
		tags:Destroy()
		tags = nil
	end
	shownTags = {}
	drawnKey = nil
end

-- Takes the land off the screen (leaving build mode).
function BuildLand.clear()
	removeDrawn()
	seen = nil
end

-- Tiles that became yours since the last drawing flash gold (5.6, "pop"),
-- a floor tile too. The first drawing after entering build mode, or after
-- going to another floor, flashes nothing.
local function flashNewTiles(state: State, built: { [string]: boolean })
	local before = seen
	seen = { level = state.level, built = table.clone(built) }
	if before == nil or before.level ~= state.level then
		return
	end
	local base = state.base
	local half = params.tileSize / 2
	local up = state.level * levelHeight
	for row = 1, params.rows do
		for col = 1, params.cols do
			local key = LandGrid.key(col, row)
			if built[key] and not before.built[key] then
				local x0, z0 = tileCorner(col, row)
				local middle = base.CFrame * CFrame.new(x0 + half, base.Size.Y / 2 + up, z0 + half)
				BuildFx.landBought(middle, params.tileSize)
			end
		end
	end
end

-- Shows `state`, redrawing only when it changed since the last call.
function BuildLand.update(state: State)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return -- not yet: never wait inside a frame
	end
	local key = keyOf(state)
	local floorFolder, tagFolder = floor, tags
	if key == drawnKey and floorFolder and tagFolder and floorFolder.Parent and tagFolder.Parent then
		placeTags(state.keepOut)
		return
	end
	local built = builtOn(state)
	local up = state.level * levelHeight
	flashNewTiles(state, built)
	removeDrawn()
	local base = state.base
	local newFloor = Instance.new("Folder")
	newFloor.Name = "BuildLand"
	drawGrid(newFloor, base, built, up)
	local newTags = Instance.new("Folder")
	newTags.Name = "BuildLandTags"
	local land = state.land
	for _, tile in forSale(state) do
		drawDashes(newFloor, base, tile, up)
		local part = land and land:FindFirstChild(`Tile_{tile.col}_{tile.row}`)
		if part and part:IsA("BasePart") then
			makeTag(newTags, part, tile, state)
		end
	end
	local asked = state.asked
	if asked then
		local x0, z0 = tileCorner(asked.col, asked.row)
		local wash = flatPart(newFloor, "Asked", Theme.Colors.gold, WASH_TRANSPARENCY)
		lay(wash, base, x0, z0, x0 + params.tileSize, z0 + params.tileSize, up + LINE_LIFT)
	end
	newFloor.Parent = Workspace
	newTags.Parent = playerGui
	floor = newFloor
	tags = newTags
	drawnKey = key
	placeTags(state.keepOut)
end

-- The tile under local floor point (x, z) if it is for sale now, else nil.
function BuildLand.forSaleAt(owned: { [string]: boolean }, x: number, z: number): Tile?
	local col, row = LandGrid.tileAt(params, x, z)
	if col == nil or row == nil or not (LandGrid.canBuy(params, owned, col, row)) then
		return nil
	end
	return { col = col, row = row }
end

-- The same on another `level`: a floor tile you can build up (or dig down)
-- next under local point (x, z), else nil (docs/16-FLOORS.md).
function BuildLand.floorForSaleAt(
	owned: { [string]: boolean },
	floors: { [string]: boolean },
	level: number,
	x: number,
	z: number
): Tile?
	local col, row = LandGrid.tileAt(params, x, z)
	if col == nil or row == nil then
		return nil
	end
	if not (LandGrid.canBuyFloor(params, owned, floors, col, row, level, topLevel, bottomLevel)) then
		return nil
	end
	return { col = col, row = row }
end

-- What the next tile costs, given the tiles you own (start tiles are free).
function BuildLand.nextPrice(ownedCount: number): number
	return LandGrid.nextCost(params, math.max(ownedCount - #params.startTiles, 0))
end

-- `callback(tile)` runs when a price tag is tapped.
function BuildLand.onTag(callback: (tile: Tile) -> ())
	onTag = callback
end

return BuildLand
