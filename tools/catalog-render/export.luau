--!nocheck
-- catalog-render/export: writes every build item's model as JSON, for the
-- card pictures (docs/21-CATALOG-EXPANSION.md section 6). It runs the game's
-- own builders in Lune (models.luau), so the pictures show exactly the model
-- the game builds; render.mjs draws them.
--
-- From the repo root:
--   lune run tools/catalog-render/export [out.json] [id,id,...]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BuildCatalog = require("../../src/shared/BuildCatalog")
local Models = require("./models")

local function exportItem(def): any
	local model = Models.of(def, def.height)
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, Models.part(def, descendant))
		end
	end
	return {
		id = def.id,
		name = def.name,
		category = def.category,
		width = def.width * BuildCatalog.settings.cellSize,
		depth = def.depth * BuildCatalog.settings.cellSize,
		height = def.height,
		floor = def.floor,
		parts = parts,
	}
end

local outPath = process.args[1] or "/tmp/catalog-render/items.json"
local only: { [string]: boolean }? = nil
if process.args[2] then
	only = {}
	for id in string.gmatch(process.args[2], "[^,]+") do
		only[id] = true
	end
end

local items = {}
for _, def in BuildCatalog.items do
	if only == nil or only[def.id] then
		table.insert(items, exportItem(def))
	end
end
fs.writeFile(outPath, serde.encode("json", items, true))
print(`exported {#items} items to {outPath}`)
