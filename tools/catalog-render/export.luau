--!nocheck
-- catalog-render/export: writes every build item's part-built model as JSON,
-- for the card pictures (docs/21-CATALOG-EXPANSION.md section 6). It runs
-- the game's own BuildItems builders in Lune, so the pictures show exactly
-- the model the game builds; render.mjs draws them.
--
-- From the repo root:
--   lune run tools/catalog-render/export [out.json] [id,id,...]
--
-- Lune has no game to run in: this loads BuildItems.luau and PaintLook.luau
-- from their source with a small stand-in for `game` and `require`, and
-- asks BuildItems for its greybox (the part-built model) of each item.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local BuildCatalog = require("../../src/shared/BuildCatalog")

local Instance = roblox.Instance

-- What `game:GetService("ReplicatedStorage")` hands BuildItems: a Shared
-- folder whose modules are the Lune-loaded ones, and no art folder (so every
-- item is its part-built model).
local modules: { [string]: any } = {
	BuildCatalog = BuildCatalog,
	BuildPaint = require("../../src/shared/Logic/BuildPaint"), -- PaintLook's Hologram lift
	WallJoints = require("../../src/shared/Logic/WallJoints"),
	-- The golden statues (D-093) are made of the creatures' part sheets.
	CreatureSpec = require("../../src/shared/Logic/CreatureSpec"),
	CiakCiakPellicano = require("../../src/shared/Creatures/CiakCiakPellicano"),
	MuahMuahStellina = require("../../src/shared/Creatures/MuahMuahStellina"),
	GluGluTricheco = require("../../src/shared/Creatures/GluGluTricheco"),
	StarWallLayout = require("../../src/shared/Logic/StarWallLayout"), -- D-103
}
local function moduleRef(name: string)
	-- A folder too: Shared:WaitForChild("Logic"):WaitForChild("BuildPaint").
	local ref = { __module = name }
	function ref.WaitForChild(_, child: string)
		return moduleRef(child)
	end
	ref.FindFirstChild = ref.WaitForChild
	return ref
end
local sharedFolder = {
	WaitForChild = function(_, name)
		return moduleRef(name)
	end,
	FindFirstChild = function(_, name)
		return moduleRef(name)
	end,
}
local replicatedStorage = {
	WaitForChild = function(_, name)
		assert(name == "Shared", `unexpected ReplicatedStorage child {name}`)
		return sharedFolder
	end,
	FindFirstChild = function(_, _name)
		return nil -- no ReplicatedStorage > BuildItems art: greyboxes only
	end,
}
local collectionService = {
	AddTag = function() end,
	HasTag = function()
		return false
	end,
}
local fakeGame = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return replicatedStorage
		elseif name == "CollectionService" then
			return collectionService
		end
		error(`export: no stand-in for service {name}`)
	end,
}

local function load(path: string, extraTail: string?): any
	local source = fs.readFile(path)
	if extraTail then
		-- Expose a local just before the module's last `return`.
		local before, returned = string.match(source, "^(.*)\n(return [%w_]+%s*)$")
		assert(before, `export: no final return in {path}`)
		source = before .. "\n" .. extraTail .. "\n" .. returned
	end
	local env = {
		game = fakeGame,
		require = function(ref)
			local name = type(ref) == "table" and ref.__module
			local found = name and modules[name]
			assert(found, `export: can't require {tostring(name)}`)
			return found
		end,
		Instance = Instance,
		CFrame = roblox.CFrame,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		Color3 = roblox.Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence,
		ColorSequence = roblox.ColorSequence,
		Font = roblox.Font,
		typeof = typeof,
		warn = function(...)
			print("[warn]", ...)
		end,
	}
	local chunk = luau.load(source, { debugName = path, environment = env, injectGlobals = true })
	return chunk()
end

modules.PaintLook = load("src/shared/PaintLook.luau")
local BuildItems = load("src/shared/BuildItems.luau", "BuildItems._greybox = greybox")

local function round(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

local function rgb(color): { number }
	return { round(color.R), round(color.G), round(color.B) }
end

local function guiOf(part): { any }
	local out = {}
	for _, child in part:GetChildren() do
		if child.ClassName == "SurfaceGui" then
			for _, label in child:GetChildren() do
				if label.ClassName == "TextLabel" then
					table.insert(out, {
						face = child.Face.Name,
						text = label.Text,
						color = rgb(label.TextColor3),
					})
				end
			end
		end
	end
	return out
end

local function lightOf(part): any
	for _, child in part:GetChildren() do
		if
			child.ClassName == "PointLight"
			or child.ClassName == "SpotLight"
			or child.ClassName == "SurfaceLight"
		then
			return {
				kind = child.ClassName,
				color = rgb(child.Color),
				range = child.Range,
				brightness = child.Brightness,
			}
		end
	end
	return nil
end

local function exportItem(def): any
	local model = BuildItems._greybox(def, def.height)
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local shape = "Block"
			if descendant.ClassName == "Part" then
				shape = descendant.Shape.Name
			elseif descendant.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif descendant.ClassName == "CornerWedgePart" then
				shape = "CornerWedge"
			end
			local size = descendant.Size
			table.insert(parts, {
				name = descendant.Name,
				shape = shape,
				size = { round(size.X), round(size.Y), round(size.Z) },
				cframe = { descendant.CFrame:GetComponents() },
				color = rgb(descendant.Color),
				material = descendant.Material.Name,
				transparency = descendant.Transparency,
				paint = descendant:GetAttribute("Paint") == true,
				unseen = descendant:GetAttribute("Walkable") == true
					or descendant:GetAttribute("Guard") == true,
				gui = guiOf(descendant),
				light = lightOf(descendant),
			})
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
