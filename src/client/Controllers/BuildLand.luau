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
-- build flashes gold (BuildFx).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
	price: number, -- what the next tile costs
	canAfford: boolean,
	touch: boolean, -- "TAP TO BUY" instead of "CLICK TO BUY"
	asked: Tile?, -- the tile whose question is open
}

local LINE_STUDS = 0.08 -- grid line width
local LINE_LIFT = 0.05 -- over the floor (no flicker from far away), still under carpets (0.1)
local LINE_TRANSPARENCY = 0.75
local DASHES = 4 -- per edge of a tile for sale
local DASH_SHARE = 0.6 -- of each quarter of the edge
local DASH_STUDS = 0.3
local TAG_LIFT = 8.5 -- studs over the tile: above the FOR SALE board (its top is at 6.3)
local WASH_TRANSPARENCY = 0.6

local params = Config.Land
local cellStuds = BuildCatalog.settings.cellSize -- the grid you build on (2 studs)
local cellsPerTile = params.tileSize // cellStuds
local player = Players.LocalPlayer

local BuildLand = {}

local onTag: (tile: Tile) -> () = function(_tile: Tile) end
local floor: Folder? = nil -- the grid, the dashes and the wash (Workspace)
local tags: Folder? = nil -- the price tags (PlayerGui, so they can be tapped)
local drawnKey: string? = nil
local seenOwned: { [string]: boolean }? = nil -- what you owned when last drawn; nil when not building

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

local function drawGrid(folder: Folder, base: BasePart, owned: { [string]: boolean })
	local halfWidth = params.cols * params.tileSize / 2
	local halfDepth = params.rows * params.tileSize / 2
	local half = LINE_STUDS / 2
	local lines = BuildView.gridLines(function(col: number, row: number): boolean
		return owned[LandGrid.key(col, row)] == true
	end, params.cols, params.rows, cellsPerTile)
	for _, line in lines do
		local x0, z0 = -halfWidth + line.x0 * cellStuds, -halfDepth + line.z0 * cellStuds
		local x1, z1 = -halfWidth + line.x1 * cellStuds, -halfDepth + line.z1 * cellStuds
		local part = flatPart(folder, "GridLine", Theme.Colors.text, LINE_TRANSPARENCY)
		lay(part, base, x0 - half, z0 - half, x1 + half, z1 + half, LINE_LIFT)
	end
end

-- A dashed outline just inside a tile for sale: DASHES dashes on each
-- edge, each in the middle of its stretch, so the corners show as gaps.
local function drawDashes(folder: Folder, base: BasePart, tile: Tile)
	local x0, z0 = tileCorner(tile.col, tile.row)
	local size = params.tileSize
	local stretch = size / DASHES
	local length = stretch * DASH_SHARE
	local width = DASH_STUDS
	local function dash(xa: number, za: number, xb: number, zb: number)
		lay(flatPart(folder, "ForSaleEdge", Theme.Colors.gold, 0.15), base, xa, za, xb, zb, LINE_LIFT * 2)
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
	local billboard = Instance.new("BillboardGui")
	billboard.Name = `Tag_{tile.col}_{tile.row}`
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(math.floor(height * 2.2), height)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, TAG_LIFT, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	-- Without Active a click goes through the tag to the floor: it would
	-- place the ghost instead of asking about the land (placing test, C3).
	billboard.Active = true
	local button = Kit.button(billboard, { name = "Buy", color = Theme.Colors.panel })
	button.BackgroundTransparency = Theme.Colors.panelTransparency
	local asked = state.asked
	Kit.stroke(
		button,
		if asked
				and asked.col == tile.col
				and asked.row == tile.row
			then Theme.Colors.gold
			else Theme.Colors.text,
		2
	)
	local price = Instance.new("TextLabel")
	price.Name = "Price"
	price.BackgroundTransparency = 1
	price.Size = UDim2.fromScale(1, 0.62)
	price.Font = Theme.FONT
	price.TextScaled = true
	price.Text = `${PayoutText.withCommas(state.price)}`
	price.TextColor3 = if state.canAfford then Theme.Colors.gold else Theme.Colors.error
	price.Parent = button
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.BackgroundTransparency = 1
	hint.Position = UDim2.fromScale(0, 0.62)
	hint.Size = UDim2.fromScale(1, 0.38)
	hint.Font = Theme.FONT
	hint.TextScaled = true
	hint.Text = if state.touch then "TAP TO BUY" else "CLICK TO BUY"
	hint.TextColor3 = Theme.Colors.text
	hint.Parent = button
	button.Activated:Connect(function()
		onTag(tile)
	end)
	billboard.Parent = folder
end

-- Everything the drawing depends on, as one string.
local function keyOf(state: State): string
	local bits: { string } = {}
	for row = 1, params.rows do
		for col = 1, params.cols do
			table.insert(bits, if state.owned[LandGrid.key(col, row)] then "1" else "0")
		end
	end
	local asked = state.asked
	local askedKey = if asked then `{asked.col},{asked.row}` else "-"
	return `{table.concat(bits)}|{state.price}|{state.canAfford}|{state.touch}|{askedKey}|{tagHeight()}`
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
	drawnKey = nil
end

-- Takes the land off the screen (leaving build mode).
function BuildLand.clear()
	removeDrawn()
	seenOwned = nil
end

-- Tiles that became yours since the last drawing flash gold (5.6, "pop").
-- The first drawing after entering build mode flashes nothing.
local function flashNewTiles(state: State)
	local before = seenOwned
	seenOwned = table.clone(state.owned)
	if before == nil then
		return
	end
	local base = state.base
	local half = params.tileSize / 2
	for row = 1, params.rows do
		for col = 1, params.cols do
			local key = LandGrid.key(col, row)
			if state.owned[key] and not before[key] then
				local x0, z0 = tileCorner(col, row)
				local middle = base.CFrame * CFrame.new(x0 + half, base.Size.Y / 2, z0 + half)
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
		return
	end
	flashNewTiles(state)
	removeDrawn()
	local base = state.base
	local newFloor = Instance.new("Folder")
	newFloor.Name = "BuildLand"
	drawGrid(newFloor, base, state.owned)
	local newTags = Instance.new("Folder")
	newTags.Name = "BuildLandTags"
	local land = state.land
	for _, tile in LandGrid.buyable(params, state.owned) do
		drawDashes(newFloor, base, tile)
		local part = land and land:FindFirstChild(`Tile_{tile.col}_{tile.row}`)
		if part and part:IsA("BasePart") then
			makeTag(newTags, part, tile, state)
		end
	end
	local asked = state.asked
	if asked then
		local x0, z0 = tileCorner(asked.col, asked.row)
		local wash = flatPart(newFloor, "Asked", Theme.Colors.gold, WASH_TRANSPARENCY)
		lay(wash, base, x0, z0, x0 + params.tileSize, z0 + params.tileSize, LINE_LIFT)
	end
	newFloor.Parent = Workspace
	newTags.Parent = playerGui
	floor = newFloor
	tags = newTags
	drawnKey = key
end

-- The tile under local floor point (x, z) if it is for sale now, else nil.
function BuildLand.forSaleAt(owned: { [string]: boolean }, x: number, z: number): Tile?
	local col, row = LandGrid.tileAt(params, x, z)
	if col == nil or row == nil or not (LandGrid.canBuy(params, owned, col, row)) then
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
