--!nocheck
-- layout-render/export: writes a whole cinema layout as one 3D scene (JSON)
-- so render.mjs can draw it from the owner's spawn, the street and above,
-- before anything goes into Studio. Like catalog-render/export, it runs the
-- game's own builders in Lune (catalog-render/models), so every item is the
-- model the game builds, painted the way the layout says.
--
-- From the repo root:
--   lune run tools/layout-render/export [out.json] [layout.json]
--
-- Without a layout file it draws the starter cinema (BuildCatalog.starter).
-- A layout file is a JSON list of placements ({ itemId, x, z, rotation,
-- color?, finish?, lift?, tall? }), as a save keeps them.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local BuildCatalog = require("../../src/shared/BuildCatalog")
local BuildGrid = require("../../src/shared/Logic/BuildGrid")
local Models = require("../catalog-render/models")

local CFrame = roblox.CFrame
local PaintLook = Models.PaintLook

local settings = BuildCatalog.settings
local params = BuildGrid.paramsFor(4, 4, 32, settings.cellSize)

local layoutPath = process.args[2]
local layout
if layoutPath then
	layout = serde.decode("json", fs.readFile(layoutPath))
	for index, entry in layout do
		entry.placedId = entry.placedId or index
	end
else
	layout = BuildGrid.fromStarter(BuildCatalog.starter, 1)
end

local parts = {}
local items = {}
for _, placement in layout do
	local def = BuildCatalog.byId[placement.itemId]
	assert(def, `unknown item {placement.itemId}`)
	local height = def.height
	if def.toCeiling then
		-- In the open (no floor over it, nothing stacked): as tall as it was made (D-053).
		height = BuildCatalog.wallHeight(BuildGrid.levelOf(placement), nil, placement.lift, placement.tall, def.tallMin)
			or def.height
	end
	local model = Models.of(def, height, placement.placedId)
	if def.paintable and (placement.color or placement.finish) then
		PaintLook.remember(model)
		PaintLook.apply(model, placement.color, placement.finish)
	end
	local x, z = BuildGrid.centreStuds(params, def, placement)
	local y = BuildGrid.levelOf(placement) * settings.levelHeight + BuildGrid.liftOf(placement)
	local at = CFrame.new(x, y, z) * CFrame.Angles(0, placement.rotation * math.pi / 2, 0)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local part = Models.part(def, descendant, at)
			part.item = def.id
			table.insert(parts, part)
		end
	end
	table.insert(items, { id = def.id, x = x, z = z, rotation = placement.rotation })
end

-- Where guests stand in each line and sit, for the plan view.
local spots = {}
for _, placement in layout do
	local def = BuildCatalog.byId[placement.itemId]
	if def.lane then
		for index, spot in BuildGrid.lineSpots(params, def, placement, settings.lineSpots, settings.lineSpacing, settings.lineGap, settings.lineFold) do
			table.insert(spots, { kind = "line", x = spot.x, z = spot.z, n = index })
		end
	end
	if def.seats then
		for _, seat in BuildGrid.seatSpots(params, def, placement) do
			table.insert(spots, { kind = "seat", x = seat.x, z = seat.z, rotation = seat.rotation })
		end
	end
end

local outPath = process.args[1] or "scene.json"
fs.writeFile(
	outPath,
	serde.encode("json", {
		parts = parts,
		items = items,
		spots = spots,
		spawn = { x = 0, z = -58 },
		cellSize = settings.cellSize,
	}, false)
)
print(`exported {#layout} items, {#parts} parts to {outPath}`)
