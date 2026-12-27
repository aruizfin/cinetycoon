--!nocheck
-- layout-render/export: writes a whole cinema layout as one 3D scene (JSON)
-- so render.mjs can draw it from the owner's spawn, the street and above,
-- before anything goes into Studio. Like catalog-render/export, it runs the
-- game's own BuildItems builders in Lune, so every item is the model the
-- game builds (part-built, painted the way the layout says).
--
-- From the repo root:
--   lune run tools/layout-render/export [out.json] [layout.json]
--
-- Without a layout file it draws the starter cinema (BuildCatalog.starter).
-- A layout file is a JSON list of placements ({ itemId, x, z, rotation,
-- color?, finish?, lift?, tall? }), as a save keeps them.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local BuildCatalog = require("../../src/shared/BuildCatalog")
local BuildGrid = require("../../src/shared/Logic/BuildGrid")

local Instance = roblox.Instance
local CFrame = roblox.CFrame

local modules: { [string]: any } = {
	BuildCatalog = BuildCatalog,
	BuildPaint = require("../../src/shared/Logic/BuildPaint"), -- PaintLook's Hologram lift
	BuildGrid = BuildGrid,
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

local PaintLook = load("src/shared/PaintLook.luau")
modules.PaintLook = PaintLook
local BuildItems = load("src/shared/BuildItems.luau", "BuildItems._greybox = greybox\nBuildItems._fitEnds = fitEnds")
local WallLook = load("src/shared/WallLook.luau")

local settings = BuildCatalog.settings
local params = BuildGrid.paramsFor(4, 4, 32, settings.cellSize)
local catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end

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
					table.insert(out, { face = child.Face.Name, text = label.Text, color = rgb(label.TextColor3) })
				end
			end
		end
	end
	return out
end

local function lightOf(part): any
	for _, child in part:GetChildren() do
		if child.ClassName == "PointLight" or child.ClassName == "SpotLight" or child.ClassName == "SurfaceLight" then
			return { kind = child.ClassName, color = rgb(child.Color), range = child.Range, brightness = child.Brightness }
		end
	end
	return nil
end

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

-- No floors over it, so walls stand as tall as they were made (D-053), each
-- end up to the wall beside it (D-099).
local place = { params = params, upper = nil, occupancy = BuildGrid.occupancy(params, catalog, layout) }
local walls = WallLook.walls(place, layout)

local parts = {}
local items = {}
for _, placement in layout do
	local def = BuildCatalog.byId[placement.itemId]
	assert(def, `unknown item {placement.itemId}`)
	local look = WallLook.of(place, walls, def, placement)
	local model = BuildItems._greybox(def, look.ceiling or def.height)
	if look.ends then
		BuildItems._fitEnds(model, def, look.ends)
	end
	if def.paintable and (placement.color or placement.finish) then
		PaintLook.remember(model)
		PaintLook.apply(model, placement.color, placement.finish)
	end
	local x, z = BuildGrid.centreStuds(params, def, placement)
	local y = BuildGrid.levelOf(placement) * settings.levelHeight + BuildGrid.liftOf(placement)
	local at = CFrame.new(x, y, z) * CFrame.Angles(0, placement.rotation * math.pi / 2, 0)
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
			local world = at * descendant.CFrame
			table.insert(parts, {
				item = def.id,
				name = descendant.Name,
				shape = shape,
				size = { round(size.X), round(size.Y), round(size.Z) },
				cframe = { world:GetComponents() },
				color = rgb(descendant.Color),
				material = descendant.Material.Name,
				transparency = descendant.Transparency,
				unseen = descendant:GetAttribute("Walkable") == true or descendant:GetAttribute("Guard") == true,
				gui = guiOf(descendant),
				light = lightOf(descendant),
			})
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
