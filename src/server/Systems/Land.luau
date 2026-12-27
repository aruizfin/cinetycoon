--!strict
-- Land: each cinema plot is a grid of land tiles you can expand
-- (Decisions D-016, D-017).
--   Everyone starts on the start tiles (Config.Land.startTiles).
--   The owner buys a tile next to their land at its "FOR SALE" sign, with
--   cash; each purchase costs more than the last. Purchases save
--   (profile.land, save format v2).
--
-- Rules live in shared/Logic/LandGrid (unit tested); this module draws the
-- tiles and handles the buy prompts. SERVER-AUTHORITATIVE: the prompt fires
-- on the server and we re-check owner, cooldown, distance, adjacency and cash.
-- Build mode only lets players place things on land they own.
--
-- Floors (docs/16-FLOORS.md, D-037): over a land tile you own you can buy a
-- floor tile on Floor 2, over that one on Floor 3, then Floor 4, and under
-- it a basement tile, from build mode (RequestBuyFloor). Each level has one
-- price. Purchases save (profile.floors, save format v6); Build draws them
-- as floors.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))
local PayoutText = require(Logic:WaitForChild("PayoutText"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Cash = require(Systems:WaitForChild("Cash"))
local Plots = require(Systems:WaitForChild("Plots"))
local Remotes = require(Systems:WaitForChild("Remotes"))

local FOLDER_NAME = "Land" -- reserved: the code owns this folder inside each plot
local FOR_SALE_TAG = "LandForSale" -- the client shows these prompts only on your own plot
local TILE_HEIGHT = BuildCatalog.settings.groundThickness
local BUY_HOLD_SECONDS = 0.5 -- a short hold, so nobody buys land by accident
local BUY_MAX_DISTANCE = 16

local COLORS = {
	owned = Color3.fromRGB(91, 93, 105), -- cinema floor
	forSale = Color3.fromRGB(120, 180, 95), -- grass you can buy now
	locked = Color3.fromRGB(72, 112, 62), -- grass further out
}

local Land = {}

-- Studs: the land tiles' thickness (BuildCatalog's groundThickness). They
-- lie on the island's grass, and the basement's pit (Build,
-- docs/16-FLOORS.md slice F4) reaches up under them: they are its ceiling.
Land.TILE_HEIGHT = TILE_HEIGHT

local params: LandGrid.Params = Config.Land
local TOP_LEVEL = BuildCatalog.settings.topLevel
local BOTTOM_LEVEL = BuildCatalog.settings.bottomLevel
local FLOOR_PRICES = BuildCatalog.settings.floorPrices
local limiter = RateLimiter.new(0.5)
local changedCallbacks: { (Player) -> () } = {}

-- The plot's reference part: its centre and rotation define local space.
local function baseOf(plot: Model): BasePart?
	if plot.PrimaryPart then
		return plot.PrimaryPart
	end
	local base = plot:FindFirstChild("Base")
	return if base and base:IsA("BasePart") then base else nil
end

local function tileName(col: number, row: number): string
	return `Tile_{col}_{row}`
end

-- A toast for one player; kind is "success" or "error" (docs/05-UI.md 4.3).
-- Topic "land" gives it the land fanfare on their screen (D-063).
local function notify(player: Player, text: string, kind: string, topic: string?)
	Remotes.get("Announce"):FireClient(player, text, kind, topic)
end

local function landFolder(plot: Model): Folder?
	local folder = plot:FindFirstChild(FOLDER_NAME)
	return if folder and folder:IsA("Folder") then folder else nil
end

-- Lays the 16 ground tiles on a plot (once).
local function ensureTiles(plot: Model): Folder?
	local existing = landFolder(plot)
	if existing then
		return existing
	end
	local base = baseOf(plot)
	if base == nil then
		warn(`[Land] {plot:GetFullName()} has no PrimaryPart or "Base" part; no land drawn`)
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for row = 1, params.rows do
		for col = 1, params.cols do
			local x, z = LandGrid.tileCenter(params, col, row)
			local tile = Instance.new("Part")
			tile.Name = tileName(col, row)
			tile.Anchored = true
			tile.Size = Vector3.new(params.tileSize, TILE_HEIGHT, params.tileSize)
			-- Tiles sit with their top flush with the top of the base.
			tile.CFrame = base.CFrame * CFrame.new(x, base.Size.Y / 2 - TILE_HEIGHT / 2, z)
			tile.Material = Enum.Material.Grass
			tile.Color = COLORS.locked
			tile.TopSurface = Enum.SurfaceType.Smooth
			tile.BottomSurface = Enum.SurfaceType.Smooth
			tile:SetAttribute("Col", col)
			tile:SetAttribute("Row", row)
			tile.Parent = folder
		end
	end
	folder.Parent = plot
	return folder
end

local function textFace(board: BasePart, face: Enum.NormalId, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Fonts.sign
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

local onBuy: (player: Player, board: BasePart) -> ()

-- A "FOR SALE $750" board standing on a tile you can buy next.
local function makeSign(tile: BasePart, col: number, row: number, cost: number): BasePart
	local price = `${PayoutText.withCommas(cost)}`
	local board = Instance.new("Part")
	board.Name = "ForSale"
	board.Anchored = true
	board.CanCollide = false
	board.Size = Vector3.new(7, 3.5, 0.4)
	-- Faces the front (-Z of the plot), standing on the tile's centre.
	board.CFrame = tile.CFrame * CFrame.new(0, 4.5, 0)
	board.Color = Color3.fromRGB(190, 40, 50)
	board.Material = Enum.Material.SmoothPlastic
	board:SetAttribute("Col", col)
	board:SetAttribute("Row", row)
	textFace(board, Enum.NormalId.Front, `FOR SALE\n{price}`)
	textFace(board, Enum.NormalId.Back, `FOR SALE\n{price}`)

	local post = Instance.new("Part")
	post.Name = "Post"
	post.Anchored = true
	post.CanCollide = false
	post.Size = Vector3.new(0.5, 3, 0.5)
	post.CFrame = tile.CFrame * CFrame.new(0, 1.6, 0)
	post.Color = Color3.fromRGB(110, 80, 50)
	post.Parent = board

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = "Buy land"
	prompt.ObjectText = price
	prompt.HoldDuration = BUY_HOLD_SECONDS
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		onBuy(player, board)
	end)
	prompt.Parent = board

	board:AddTag(FOR_SALE_TAG)
	board.Parent = tile
	return board
end

-- The floor tiles bought, cleaned (saves come from outside the code): only
-- tiles with land or a floor under them count.
local function floorsOf(profile: ProfileSchema.Profile): { string }
	local stored: any = profile.floors
	return LandGrid.sanitizeFloors(
		params,
		if type(stored) == "table" then stored else {},
		LandGrid.owned(params, profile.land),
		TOP_LEVEL,
		BOTTOM_LEVEL
	)
end

-- Colours every tile and puts signs on the ones you can buy.
-- `purchased` = nil draws a free plot: start tiles as floor, no signs.
-- `floors`: the floor tiles bought over and under them (build mode reads
-- each tile's "TopFloor", the highest level bought over it, and
-- "BottomFloor", the deepest under it; 0 for none).
local function paint(plot: Model, purchased: { string }?, floors: { string }?)
	local folder = ensureTiles(plot)
	if folder == nil then
		return
	end
	local owned = LandGrid.owned(params, purchased or {})
	local cost = LandGrid.nextCost(params, if purchased then #purchased else 0)
	local bought = LandGrid.floorSet(floors or {})
	for row = 1, params.rows do
		for col = 1, params.cols do
			local tile = folder:FindFirstChild(tileName(col, row))
			if tile == nil or not tile:IsA("BasePart") then
				continue
			end
			local oldSign = tile:FindFirstChild("ForSale")
			if oldSign then
				oldSign:Destroy()
			end
			-- Build mode reads this to show where you can build (cosmetic; the server re-checks).
			tile:SetAttribute("Owned", owned[LandGrid.key(col, row)] == true)
			local top, bottom = LandGrid.floorReach(bought, col, row, TOP_LEVEL, BOTTOM_LEVEL)
			tile:SetAttribute("TopFloor", top)
			tile:SetAttribute("BottomFloor", bottom)
			if owned[LandGrid.key(col, row)] then
				tile.Color = COLORS.owned
				tile.Material = Enum.Material.SmoothPlastic
			elseif purchased and (LandGrid.canBuy(params, owned, col, row)) then
				tile.Color = COLORS.forSale
				tile.Material = Enum.Material.Grass
				makeSign(tile, col, row, cost)
			else
				tile.Color = COLORS.locked
				tile.Material = Enum.Material.Grass
			end
		end
	end
end

local function isNear(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= BUY_MAX_DISTANCE
end

-- Buys tile (col, row) for the player if every rule allows it. The caller
-- has already checked how the request arrived (sign distance, cooldown).
local function tryBuy(player: Player, col: number, row: number)
	local profile = PlayerData.get(player)
	if profile == nil or Plots.getPlot(player) == nil then
		return
	end
	local owned = LandGrid.owned(params, profile.land)
	if not (LandGrid.canBuy(params, owned, col, row)) then
		return
	end
	local cost = LandGrid.nextCost(params, #profile.land)
	if not Cash.trySpend(player, cost, "land") then
		notify(player, `You need ${PayoutText.withCommas(cost)} to buy this land.`, "error")
		return
	end
	table.insert(profile.land, LandGrid.key(col, row))
	Land.refresh(player)
	notify(player, "Land bought! Your cinema can grow here.", "success", "land")
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- Buys the floor tile over (col, row) on `level` for the player if every
-- rule allows it (LandGrid.canBuyFloor): from build mode only.
local function tryBuyFloor(player: Player, col: number, row: number, level: number)
	local profile = PlayerData.get(player)
	if profile == nil or Plots.getPlot(player) == nil then
		return
	end
	local floors = floorsOf(profile)
	local owned = LandGrid.owned(params, profile.land)
	if
		not (
			LandGrid.canBuyFloor(
				params,
				owned,
				LandGrid.floorSet(floors),
				col,
				row,
				level,
				TOP_LEVEL,
				BOTTOM_LEVEL
			)
		)
	then
		return
	end
	local cost = LandGrid.floorCost(FLOOR_PRICES, level)
	if cost == nil then
		return
	end
	if not Cash.trySpend(player, cost, "floor") then
		local doing = if level < 0 then "dig down" else "build up"
		notify(player, `You need ${PayoutText.withCommas(cost)} to {doing} here.`, "error")
		return
	end
	table.insert(floors, LandGrid.floorKey(col, row, level))
	profile.floors = floors
	Land.refresh(player)
	notify(
		player,
		if level < 0
			then "Basement dug! Put stairs down to it so guests can come."
			else `Floor {level + 1} unlocked here! Press FLOOR to lay its floor.`, -- it lays none (D-044)
		"success",
		"land"
	)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

onBuy = function(player: Player, board: BasePart)
	if Plots.ownerOf(board) ~= player then
		return -- someone else's land
	end
	if not limiter:allow(player, os.clock()) or not isNear(player, board) then
		return
	end
	local col, row = board:GetAttribute("Col"), board:GetAttribute("Row")
	if type(col) == "number" and type(row) == "number" then
		tryBuy(player, col, row)
	end
end

-- Build mode buys land from above, without walking to the sign (docs/05-UI.md).
-- Same rules; the tile comes from the client, so check it is two whole numbers.
local function onRequestBuyLand(player: Player, col: unknown, row: unknown)
	if type(col) ~= "number" or type(row) ~= "number" or col % 1 ~= 0 or row % 1 ~= 0 then
		return
	end
	if not limiter:allow(player, os.clock()) then
		return
	end
	tryBuy(player, col, row)
end

-- Build mode builds up a floor (docs/16-FLOORS.md). The tile and level come
-- from the client: three whole numbers, checked again by the rules.
local function onRequestBuyFloor(player: Player, col: unknown, row: unknown, level: unknown)
	if
		type(col) ~= "number"
		or type(row) ~= "number"
		or type(level) ~= "number"
		or col % 1 ~= 0
		or row % 1 ~= 0
		or level % 1 ~= 0
	then
		return
	end
	if not limiter:allow(player, os.clock()) then
		return
	end
	tryBuyFloor(player, col, row, level)
end

-- PUBLIC API ---------------------------------------------------------------

-- Gives back what bought land and floor tiles cost when an update no longer
-- allows them (D-076): the plot's grid lost the tile, or a floor lost what
-- held it. `storedLand` and `storedFloors` are the save's lists before the
-- clean-up; the profile holds the clean ones. Runs as the save loads, so
-- each lost tile is paid once: the clean lists are what gets saved.
local function refundLost(
	player: Player,
	profile: ProfileSchema.Profile,
	storedLand: { any },
	storedFloors: any
)
	local tiles = LandGrid.lostTiles(params, storedLand)
	local floors, floorCash = LandGrid.lostFloors(
		if type(storedFloors) == "table" then storedFloors else {},
		profile.floors,
		FLOOR_PRICES
	)
	if tiles == 0 and floors == 0 then
		return
	end
	local cash = LandGrid.lostTilesRefund(params, #profile.land, tiles) + floorCash
	local parts: { string } = {}
	if tiles > 0 then
		table.insert(parts, `{tiles} land {if tiles == 1 then "tile" else "tiles"}`)
	end
	if floors > 0 then
		table.insert(parts, `{floors} floor {if floors == 1 then "tile" else "tiles"}`)
	end
	local what = table.concat(parts, " and ")
	warn(`[Land] {what} in {player.Name}'s save no longer fit; ${cash} given back (D-076)`)
	if cash > 0 then
		Cash.add(player, cash, "update refund")
	end
	notify(player, `{what} no longer fit after an update: ${PayoutText.withCommas(cash)} back.`, "success")
end

-- Redraws a player's land from their save (also after /resetdata).
function Land.refresh(player: Player)
	local plot = Plots.getPlot(player)
	if plot == nil then
		return
	end
	local profile = PlayerData.get(player)
	if profile == nil then
		paint(plot, nil) -- ground only; the signs appear once the save loads
		return
	end
	-- Saves come from outside the code: clean them before trusting them.
	local stored: any = profile.land
	local storedLand: { any } = if type(stored) == "table" then stored else {}
	local storedFloors: any = profile.floors
	profile.land = LandGrid.sanitize(params, storedLand)
	profile.floors = floorsOf(profile) -- after the land: a floor needs land under it
	refundLost(player, profile, storedLand, storedFloors)
	paint(plot, profile.land, profile.floors)
end

-- Every tile the player owns (start tiles included), keyed "col,row".
function Land.ownedTiles(player: Player): LandGrid.Owned
	local profile = PlayerData.get(player)
	return LandGrid.owned(params, if profile then profile.land else {})
end

-- Every floor tile the player bought above the ground, keyed
-- "col,row,level" (LandGrid.Floors; docs/16-FLOORS.md).
function Land.floorTiles(player: Player): LandGrid.Floors
	local profile = PlayerData.get(player)
	return LandGrid.floorSet(if profile then floorsOf(profile) else {})
end

-- Runs `callback(player)` after the player buys land or a floor tile.
function Land.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function Land.init() end

function Land.start()
	-- Free plots get plain ground. An owned plot is drawn by refresh below
	-- (painting it here could wipe its owner's signs).
	local function onPlot(instance: Instance)
		if instance:IsA("Model") and Plots.ownerOf(instance) == nil then
			paint(instance, nil)
		end
	end
	CollectionService:GetInstanceAddedSignal("Plot"):Connect(onPlot)
	for _, instance in CollectionService:GetTagged("Plot") do
		onPlot(instance)
	end

	Plots.onAssigned(function(player)
		Land.refresh(player)
	end)
	Plots.onReleased(function(_, plot)
		paint(plot, nil)
	end)
	PlayerData.onLoaded(function(player)
		Land.refresh(player)
	end)
	Remotes.get("RequestBuyLand").OnServerEvent:Connect(onRequestBuyLand)
	Remotes.get("RequestBuyFloor").OnServerEvent:Connect(onRequestBuyFloor)
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
end

return Land
