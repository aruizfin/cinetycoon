--!nocheck
-- catalog-render/models: the game's own item models, built outside Roblox,
-- for the tools that draw them (export.luau here and
-- tools/layout-render/export.luau).
--
-- Lune has no game to run in: this loads BuildItems.luau, PaintLook.luau and
-- the booths' modules from their source with a small stand-in for `game` and
-- `require`, and asks BuildItems for its greybox (the part-built model) of an
-- item. The items with Blender meshes (Shared/BoothMeshes, D-102) come out in
-- those: a part then names its mesh and its picture, which render.mjs reads
-- from the files of tools/booth-models.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local BuildCatalog = require("../../src/shared/BuildCatalog")

local Instance = roblox.Instance

-- What `game:GetService("ReplicatedStorage")` hands BuildItems: a Shared
-- folder whose modules are the Lune-loaded ones, and no art folder (so every
-- item is its part-built model).
local modules: { [string]: any } = {
	BuildCatalog = BuildCatalog,
	BuildPaint = require("../../src/shared/Logic/BuildPaint"), -- PaintLook's Hologram lift
	-- The golden statues (D-093) are made of the creatures' part sheets.
	CreatureSpec = require("../../src/shared/Logic/CreatureSpec"),
	CiakCiakPellicano = require("../../src/shared/Creatures/CiakCiakPellicano"),
	MuahMuahStellina = require("../../src/shared/Creatures/MuahMuahStellina"),
	GluGluTricheco = require("../../src/shared/Creatures/GluGluTricheco"),
	BoothMeshes = require("../../src/shared/BoothMeshes"),
	FilmReels = require("../../src/shared/FilmReels"), -- the films on the posters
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
		error(`models: no stand-in for service {name}`)
	end,
}

-- Lune's ColorSequence.new(from, to) makes both ends `from`: two keypoints
-- come out right.
local colorSequence = {
	new = function(from, to)
		local key = roblox.ColorSequenceKeypoint
		return roblox.ColorSequence.new({ key.new(0, from), key.new(1, to or from) })
	end,
}

local function load(path: string, extraTail: string?): any
	local source = fs.readFile(path)
	if extraTail then
		-- Expose a local just before the module's last `return`.
		local before, returned = string.match(source, "^(.*)\n(return [%w_]+%s*)$")
		assert(before, `models: no final return in {path}`)
		source = before .. "\n" .. extraTail .. "\n" .. returned
	end
	local env = {
		game = fakeGame,
		require = function(ref)
			local name = type(ref) == "table" and ref.__module
			local found = name and modules[name]
			assert(found, `models: can't require {tostring(name)}`)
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
		ColorSequence = colorSequence,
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
modules.FilmPoster = load("src/shared/FilmPoster.luau")
modules.BoothModels = load("src/shared/BoothModels.luau")
local BoothMeshes, BoothModels = modules.BoothMeshes, modules.BoothModels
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

-- What a board shows (an unseen part that only carries a SurfaceGui, or one
-- with a poster on it): its frames and words, from the back to the front, each
-- with its box as shares of the face (from its top left corner).
local function boardOf(part): { any }?
	local out = {}
	local function walk(parent, face: string, x: number, y: number, w: number, h: number)
		for _, child in parent:GetChildren() do
			if not child:IsA("GuiObject") then
				continue
			end
			local size, at, anchor = child.Size, child.Position, child.AnchorPoint
			local cw, ch = size.X.Scale * w, size.Y.Scale * h
			local cx = x + at.X.Scale * w - anchor.X * cw
			local cy = y + at.Y.Scale * h - anchor.Y * ch
			local entry: any = { face = face, box = { round(cx), round(cy), round(cw), round(ch) } }
			if child.ClassName == "TextLabel" then
				entry.text = child.Text
				entry.color = rgb(child.TextColor3)
				entry.font = child.Font.Name
				entry.wrap = child.TextWrapped
				table.insert(out, entry)
			elseif child.BackgroundTransparency < 1 then
				local gradient = child:FindFirstChildOfClass("UIGradient")
				entry.fill = rgb(child.BackgroundColor3)
				if gradient then
					local keys = gradient.Color.Keypoints
					entry.fill, entry.fillTo = rgb(keys[1].Value), rgb(keys[#keys].Value)
				end
				table.insert(out, entry)
			end
			walk(child, face, cx, cy, cw, ch)
		end
	end
	for _, gui in part:GetChildren() do
		if gui.ClassName == "SurfaceGui" then
			walk(gui, gui.Face.Name, 0, 0, 1, 1)
		end
	end
	return if #out > 0 then out else nil
end

local function hasPoster(part): boolean
	for _, gui in part:GetChildren() do
		if gui.ClassName == "SurfaceGui" and gui:FindFirstChild("Paper") then
			return true
		end
	end
	return false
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

-- The item in its Blender meshes, or nil for one made of parts.
local function meshModel(itemId: string): any
	local wear = BoothMeshes.items[itemId]
	if wear == nil then
		return nil
	end
	local model = Instance.new("Model")
	local meshes = {}
	for name in BoothMeshes.sheets[wear.sheet].pieces do
		meshes[name] = Instance.new("MeshPart")
		meshes[name].TextureID = "" -- Lune knows no default for it
	end
	BoothModels.draw(model, itemId, meshes)
	local soon = model:FindFirstChild(BoothModels.SODA_SOON)
	if soon then
		soon:Destroy() -- a picture shows the bar with its taps open
	end
	-- What the game writes on the front as you play.
	local board = model:FindFirstChild("NameBoard")
	if board then
		local face = board:FindFirstChild("WordsFront")
		face:FindFirstChild("Name").Text = "YOUR CINEMA"
		face:FindFirstChild("Film").Text = "NOW SHOWING"
	end
	return model
end

local Models = { PaintLook = modules.PaintLook }

-- An item's model, `height` studs tall when it takes heights. `number`: its
-- placed item's, for the film on its poster.
function Models.of(def, height: number, number: number?): any
	local model = meshModel(def.id) or BuildItems._greybox(def, height)
	if number then
		modules.FilmPoster.number(model, number)
	end
	return model
end

-- One part of the item's model as plain data, moved by `at` when given.
function Models.part(def, part, at): any
	local shape = "Block"
	local mesh, picture = nil, nil
	if part.ClassName == "Part" then
		shape = part.Shape.Name
	elseif part.ClassName == "WedgePart" then
		shape = "Wedge"
	elseif part.ClassName == "CornerWedgePart" then
		shape = "CornerWedge"
	elseif part.ClassName == "MeshPart" then
		shape = "Mesh"
		mesh = `{BoothMeshes.items[def.id].sheet}/{part.Name}`
		picture = if part.TextureID ~= "" then def.id else nil
	end
	local size = part.Size
	return {
		name = part.Name,
		shape = shape,
		size = { round(size.X), round(size.Y), round(size.Z) },
		cframe = { (if at then at * part.CFrame else part.CFrame):GetComponents() },
		color = rgb(part.Color),
		material = part.Material.Name,
		transparency = part.Transparency,
		paint = part:GetAttribute("Paint") == true,
		unseen = part:GetAttribute("Walkable") == true or part:GetAttribute("Guard") == true,
		gui = guiOf(part),
		board = if part.Transparency >= 1 or hasPoster(part) then boardOf(part) else nil,
		mesh = mesh,
		picture = picture,
		light = lightOf(part),
	}
end

return Models
