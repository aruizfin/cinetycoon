--!strict
-- PlotReader: a cinema as the server shows it to every client, read back
-- from its plot: the attributes on the placed items (Build.luau) and on the
-- land tiles (Land.luau), and the plot's markers. For build mode's preview
-- (BuildController), and the stars' photos (PhotoController). Nothing here is
-- trusted by anyone: the server checks every request against its own save.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildGrid = require(Logic:WaitForChild("BuildGrid"))
local BuildPaint = require(Logic:WaitForChild("BuildPaint"))
local LandGrid = require(Logic:WaitForChild("LandGrid"))

type Placement = BuildGrid.Placement

local settings = BuildCatalog.settings

local PlotReader = {}

-- An item's paint as the server last set it (the model's attributes; none
-- means its own look).
function PlotReader.paintOf(model: Instance): BuildPaint.Paint
	local color, finish = model:GetAttribute("Color"), model:GetAttribute("Finish")
	return {
		color = if type(color) == "string" then color else nil,
		finish = if type(finish) == "string" then finish else nil,
	}
end

-- The placed items, from the attributes the server puts on each model in
-- the plot's "Layout" folder.
function PlotReader.layout(folder: Instance?): { Placement }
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
			local paint = PlotReader.paintOf(child)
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

-- The guests drawn in the cinema of the player with this user id, as far as
-- they are loaded on this screen (GuestNpcs: the plot's Guests folder).
function PlotReader.guests(ownerUserId: number): { Model }
	local models: { Model } = {}
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:GetAttribute("OwnerUserId") == ownerUserId then
			local guests = plot:FindFirstChild("Guests")
			for _, model in if guests then guests:GetChildren() else {} do
				if model:IsA("Model") then
					table.insert(models, model)
				end
			end
		end
	end
	return models
end

-- The model of guest `guestId` there. Nil when they are not drawn, or not
-- loaded on this screen.
function PlotReader.guest(ownerUserId: number, guestId: number): Model?
	local name = string.format("Guest%d", guestId)
	for _, model in PlotReader.guests(ownerUserId) do
		if model.Name == name then
			return model
		end
	end
	return nil
end

-- Owned land and how many tiles, from the "Owned" attributes in the plot's
-- "Land" folder.
function PlotReader.owned(folder: Instance?): ({ [string]: boolean }, number)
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
-- and "BottomFloor" attributes: "col,row,level" keys (LandGrid.floorKey).
function PlotReader.floorTiles(folder: Instance?): { [string]: boolean }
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
function PlotReader.reserved(
	plotModel: Model,
	basePart: BasePart,
	params: BuildGrid.Params
): { [number]: boolean }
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

return PlotReader
