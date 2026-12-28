--!nocheck
-- island-render/export: builds the greybox island with the game's own code
-- (Greybox.buildIsland, so IslandGreybox and Logic/IslandLayout) in Lune and
-- writes every part as one 3D scene (JSON), so render.mjs can draw the town
-- from where players stand before anything goes into Studio (D-074,
-- docs/13-CITY-ISLAND-MAP.md section 11).
--
-- From the repo root:
--   lune run tools/island-render/export [out.json]
--
-- Lune has no Random, terrain, CSG or creature meshes, so:
--   * Random is a stand-in with other dice than Roblox's: the town has the
--     same buildings in the same spots, but their colours, storeys and shop
--     names are shuffled differently from the game.
--   * Terrain fills are recorded, and the page draws the sand and the sea.
--   * The basements' cut and the Pellicano statue's figure are skipped (the
--     page stands a figure on the plinth).
-- It also prints the scenery's part count per group: the island's budget is
-- 1,500 parts (docs/15-PERFORMANCE.md).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance = roblox.Instance

-- Terrain: the calls the island makes, recorded for the page.
local fills = {}
roblox.implementMethod("Terrain", "CountCells", function()
	return 0
end)
roblox.implementMethod("Terrain", "FillCylinder", function(_, cframe, height, radius, material)
	table.insert(fills, {
		kind = "cylinder",
		top = cframe.Position.Y + height / 2,
		radius = radius,
		material = material.Name,
	})
end)
roblox.implementMethod("Terrain", "FillBlock", function(_, cframe, size, material)
	table.insert(fills, {
		kind = "block",
		cframe = { cframe:GetComponents() },
		size = { size.X, size.Y, size.Z },
		material = material.Name,
	})
end)
roblox.implementMethod("Terrain", "SetMaterialColor", function() end)

-- Deterministic dice (a 32-bit LCG), not Roblox's PCG: see the header.
-- ISLAND_DICE=<n> throws other dice (for the spread of part counts).
local salt = tonumber(process.env.ISLAND_DICE) or 0
local Random = {}
Random.__index = Random
function Random.new(seed)
	local start = math.floor(seed or 0) + salt * 7919
	return setmetatable({ state = (start * 2654435761 + 12345) % 4294967296 }, Random)
end
function Random:NextNumber(low, high)
	self.state = (1664525 * self.state + 1013904223) % 4294967296
	local unit = self.state / 4294967296
	if low == nil then
		return unit
	end
	return low + (high - low) * unit
end
function Random:NextInteger(low, high)
	return low + math.floor(self:NextNumber() * (high - low + 1))
end

local modules: { [string]: any } = {
	IslandLayout = require("../../src/shared/Logic/IslandLayout"),
	BasementPit = require("../../src/shared/Logic/BasementPit"),
	CinemaLight = require("../../src/shared/Logic/CinemaLight"), -- the island's light (D-085)
	Balance = require("../../src/shared/Balance"), -- Config's prices and rates (D-100)
	LandGrid = require("../../src/shared/Logic/LandGrid"),
	FilmReels = require("../../src/shared/FilmReels"),
	BuildCatalog = require("../../src/shared/BuildCatalog"),
	HeadlinerWords = require("../../src/shared/Logic/HeadlinerWords"), -- the statue's plaque (D-103)
	-- No creature meshes in Lune: the statue's figure is skipped. Its plaque
	-- has its name.
	Creatures = {
		TAG = "Creature",
		build = function()
			return nil
		end,
		getSpecies = function(id: string)
			return require(`../../src/shared/Creatures/{id}`)
		end,
	},
}

local function moduleRef(name: string)
	local ref = { __module = name }
	function ref.WaitForChild(_, child: string)
		return moduleRef(child)
	end
	ref.FindFirstChild = ref.WaitForChild
	return ref
end

local dataModel = Instance.new("DataModel")
local workspaceInstance = dataModel:GetService("Workspace")
local terrain = Instance.new("Terrain")
terrain.Parent = workspaceInstance
local services = {
	ReplicatedStorage = {
		WaitForChild = function(_, name)
			assert(name == "Shared", `unexpected ReplicatedStorage child {name}`)
			return moduleRef("Shared")
		end,
	},
	CollectionService = {
		AddTag = function() end,
		RemoveTag = function() end,
		HasTag = function()
			return false
		end,
		GetTagged = function()
			return {}
		end,
	},
	GeometryService = {
		SubtractAsync = function()
			error("no CSG in Lune")
		end,
	},
	Lighting = dataModel:GetService("Lighting"),
}
local fakeGame = {
	GetService = function(_, name)
		local service = services[name]
		assert(service, `export: no stand-in for service {name}`)
		return service
	end,
}

local deferred = {}
local function load(path: string, scriptParent: any): any
	local env = {
		game = fakeGame,
		workspace = workspaceInstance,
		script = { Parent = scriptParent },
		require = function(ref)
			local name = type(ref) == "table" and ref.__module
			local found = name and modules[name]
			assert(found, `export: can't require {tostring(name)}`)
			return found
		end,
		task = {
			defer = function(callback, ...)
				table.insert(deferred, table.pack(callback, ...))
			end,
			spawn = function() end, -- the basements' CSG cut
		},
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
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		Font = roblox.Font,
		Random = Random,
		typeof = typeof,
		warn = function(...)
			print("[warn]", ...)
		end,
	}
	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = env, injectGlobals = true })
	return chunk()
end

modules.Config = load("src/shared/Config.luau", { Balance = moduleRef("Balance") }) -- it makes Color3s
modules.Fonts = load("src/shared/Fonts.luau", nil)
modules.IslandGreybox = load("src/server/Systems/IslandGreybox.luau", nil)
local Greybox = load("src/server/Systems/Greybox.luau", moduleRef("Systems"))

local map = Greybox.buildIsland(workspaceInstance, false)
for _, call in deferred do
	pcall(call[1], table.unpack(call, 2, call.n))
end

local function round(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

local function rgb(color): { number }
	return { round(color.R), round(color.G), round(color.B) }
end

-- Where a label's text goes on its face, down from the top (shares of the
-- face's height), and how big it can get: scaled text tops out at 100 pixels.
local function lineOf(label, pixelsPerStud: number): any
	local tall = label.Size.Y.Scale
	return {
		text = label.Text,
		y = label.Position.Y.Scale - label.AnchorPoint.Y * tall,
		h = tall,
		most = 100 / pixelsPerStud, -- studs
		font = string.match(label.FontFace.Family, "([^/]+)%.json$"),
		color = rgb(label.TextColor3),
	}
end

-- A gui with several pieces, each where it stands on the face (0 to 1): the
-- statue's plaque (its lines, and a strip with words and stars on it).
local function piecesOf(
	parent,
	pixelsPerStud: number,
	x: number,
	y: number,
	w: number,
	h: number,
	into: { any }
): { any }
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			local at = (if child.ClassName == "TextLabel" then lineOf(child, pixelsPerStud) else {}) :: any
			at.x = x + child.Position.X.Scale * w
			at.y = y + child.Position.Y.Scale * h
			at.w = child.Size.X.Scale * w
			at.h = child.Size.Y.Scale * h
			if child.ClassName == "TextLabel" then
				at.alpha = round(1 - child.TextTransparency)
			else
				at.fill = rgb(child.BackgroundColor3)
				local corner = child:FindFirstChildOfClass("UICorner")
				at.round = if corner then corner.CornerRadius.Scale else 0
			end
			table.insert(into, at)
			piecesOf(child, pixelsPerStud, at.x, at.y, at.w, at.h, into)
		end
	end
	return into
end

-- Text on a part: signs (a shop's, a street's, the tower's letters one by
-- one), the films' billboards (a gradient sheet with three lines) and the
-- statue's plaque (the one with a "Strip").
local function guiOf(part): { any }
	local out = {}
	for _, gui in part:GetChildren() do
		if gui.ClassName == "SurfaceGui" and gui:FindFirstChild("Strip") then
			table.insert(out, {
				face = gui.Face.Name,
				kind = "pieces",
				pieces = piecesOf(gui, gui.PixelsPerStud, 0, 0, 1, 1, {}),
			})
		elseif gui.ClassName == "SurfaceGui" then
			local sign = { face = gui.Face.Name, kind = "sign", lines = {} }
			for _, child in gui:GetChildren() do
				if child.ClassName == "TextLabel" then
					table.insert(sign.lines, lineOf(child, gui.PixelsPerStud))
				elseif child.ClassName == "Frame" then
					local board = {
						face = gui.Face.Name,
						kind = "board",
						lines = {},
						top = { 0, 0, 0 },
						bottom = { 0, 0, 0 },
					}
					for _, piece in child:GetChildren() do
						if piece.ClassName == "UIGradient" then
							local keys = piece.Color.Keypoints
							board.top = rgb(keys[1].Value)
							board.bottom = rgb(keys[#keys].Value)
						elseif piece.ClassName == "TextLabel" then
							table.insert(board.lines, lineOf(piece, gui.PixelsPerStud))
						end
					end
					table.insert(out, board)
				end
			end
			if #sign.lines > 0 then
				table.insert(out, sign)
			end
		end
	end
	return out
end

local function shapeOf(part): string
	if part.ClassName == "Part" then
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == roblox.Enum.MeshType.Sphere then
			return "Sphere"
		end
		return part.Shape.Name
	elseif part.ClassName == "WedgePart" then
		return "Wedge"
	elseif part.ClassName == "CornerWedgePart" then
		return "CornerWedge"
	end
	return "Block"
end

-- Rough triangle counts per shape, for the budget table (Roblox's own
-- meshes: a block is 12, its cylinder and ball far more).
local TRIANGLES = { Block = 12, Wedge = 8, CornerWedge = 6, Cylinder = 96, Ball = 320, Sphere = 320 }

local parts = {}
local counts = {}
local triangles = {}
local batches = {}
local total, scenery = 0, 0
for _, descendant in map:GetDescendants() do
	if descendant:IsA("BasePart") then
		total += 1
		local group = descendant.Parent and descendant.Parent.Name or "?"
		local inPlots = descendant:FindFirstAncestor("Plots") ~= nil
		if inPlots then
			group = "Plots"
		else
			scenery += 1
		end
		counts[group] = (counts[group] or 0) + 1
		local shape = shapeOf(descendant)
		if descendant.Transparency < 1 then
			triangles[group] = (triangles[group] or 0) + (TRIANGLES[shape] or 12)
			batches[`{shape}/{descendant.Material.Name}`] = true
		end
		local size = descendant.Size
		table.insert(parts, {
			group = group,
			name = descendant.Name,
			shape = shape,
			size = { round(size.X), round(size.Y), round(size.Z) },
			cframe = { descendant.CFrame:GetComponents() },
			color = rgb(descendant.Color),
			material = descendant.Material.Name,
			transparency = descendant.Transparency,
			reflectance = descendant.Reflectance,
			shadow = descendant.CastShadow,
			gui = guiOf(descendant),
		})
	end
end

-- Where players stand: every plot's base and owner spawn, and the plaza's
-- spawn spot by the statue (lot 1's side).
local plots = {}
for _, plot in map.Plots:GetChildren() do
	local base = plot:FindFirstChild("Base")
	local markers = plot:FindFirstChild("Markers")
	local spawnMarker = markers and markers:FindFirstChild("OwnerSpawn")
	table.insert(plots, {
		index = plot:GetAttribute("PlotIndex"),
		base = { base.CFrame:GetComponents() },
		size = { base.Size.X, base.Size.Y, base.Size.Z },
		spawn = spawnMarker and { spawnMarker.CFrame:GetComponents() } or nil,
	})
end
table.sort(plots, function(a, b)
	return a.index < b.index
end)

local IslandLayout = modules.IslandLayout
local params = Greybox.islandParams()
local lots = {}
for _, lot in IslandLayout.lots(params) do
	table.insert(
		lots,
		{ index = lot.index, yaw = lot.yaw, front = lot.front, out = lot.out, right = lot.right }
	)
end
local wedges = {}
for wedge = 1, params.plotCount do
	table.insert(wedges, IslandLayout.wedgeAngle(params, wedge))
end

local batchCount = 0
for _ in batches do
	batchCount += 1
end
local groups = {}
for name, count in counts do
	table.insert(groups, { name = name, parts = count, triangles = triangles[name] or 0 })
end
table.sort(groups, function(a, b)
	return a.parts > b.parts
end)
print(
	`island: {total} parts ({scenery} scenery, {total - scenery} in plots), {batchCount} shape/material pairs`
)
for _, group in groups do
	print(string.format("  %-12s %5d parts  ~%6d triangles", group.name, group.parts, group.triangles))
end

local outPath = process.args[1] or "island.json"
fs.writeFile(
	outPath,
	serde.encode("json", {
		parts = parts,
		plots = plots,
		lots = lots,
		wedges = wedges,
		fills = fills,
		islandRadius = IslandLayout.islandRadius(params),
		beachRadius = IslandLayout.beachRadius(params),
		plazaRadius = IslandLayout.plazaRadius(params),
		apothem = IslandLayout.apothem(params),
		counts = { total = total, scenery = scenery, groups = groups, batches = batchCount },
	}, false)
)
print(`wrote {outPath}`)
