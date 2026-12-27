--!strict
-- ItemArt: loads the Blender meshes of the two booths and the Grand Entrance
-- as the server starts (D-102, docs/40-BOOTHS-AND-FIRST-CINEMA.md). [MVP]
--
-- It loads every piece of Shared/BoothMeshes by its asset id
-- (AssetService:CreateMeshPartAsync, as for the creatures). Once all the
-- pieces of a booth are in, it puts the booth and each of its styles
-- together (Shared/BoothModels) and leaves the models in ReplicatedStorage >
-- BuildItems under their item ids: where BuildItems looks for art
-- (docs/06-BUILD-ITEMS.md), here for the placed items and on the clients for
-- build mode's ghosts. What already stands is drawn again (Build.redraw).
--
-- Until then, and when a piece isn't uploaded yet or Roblox can't load it,
-- BuildItems draws the item from parts: the game never waits for a mesh.
-- Looks only: nothing here touches money, saves or rules.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoothMeshes = require(Shared:WaitForChild("BoothMeshes"))
local BoothModels = require(Shared:WaitForChild("BoothModels"))

local Build = require(script.Parent:WaitForChild("Build"))

local FOLDER_NAME = "BuildItems" -- where BuildItems looks for art
local RETRY_SECONDS = { 3, 15 } -- pauses before a mesh is tried again

local ItemArt = {}

-- One piece's mesh, or nil if Roblox can't load it.
local function loadMesh(name: string, id: number): MeshPart?
	for try = 1, #RETRY_SECONDS + 1 do
		local ok, result = pcall(function(): MeshPart
			return AssetService:CreateMeshPartAsync(Content.fromAssetId(id), {
				-- Players bump into the unseen blocks round it (BoothModels), never into it.
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		if ok then
			return result
		end
		warn(`[ItemArt] could not load {name} (try {try}): {result}`)
		local pause = RETRY_SECONDS[try]
		if pause then
			task.wait(pause)
		end
	end
	return nil
end

-- Every piece of a sheet, or nil if one of them won't load.
local function loadSheet(sheetId: string): BoothModels.Meshes?
	local pieces = BoothMeshes.sheets[sheetId].pieces
	local meshes: BoothModels.Meshes = {}
	local waiting, failed = 0, 0
	for name, piece in pieces do
		waiting += 1
		task.spawn(function()
			local mesh = loadMesh(`{sheetId} {name}`, piece.mesh)
			if mesh then
				meshes[name] = mesh
			else
				failed += 1
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait(0.1)
	end
	return if failed == 0 then meshes else nil
end

-- Makes `itemId`'s model from (copies of) the meshes and hands it to
-- BuildItems. Art the team put there by hand stays.
local function addArt(folder: Instance, itemId: string, meshes: BoothModels.Meshes)
	if folder:FindFirstChild(itemId) then
		return
	end
	local copies: BoothModels.Meshes = {}
	for name, mesh in meshes do
		copies[name] = mesh:Clone()
	end
	local model = Instance.new("Model")
	model.Name = itemId
	BoothModels.draw(model, itemId, copies)
	model.WorldPivot = CFrame.new() -- the middle of the footprint, on the floor
	model.Parent = folder
	Build.redraw(itemId)
end

local function artFolder(): Instance
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = FOLDER_NAME
		made.Parent = ReplicatedStorage
		return made
	end
	return folder
end

function ItemArt.init() end

function ItemArt.start()
	for sheetId in BoothMeshes.sheets do
		if not BoothMeshes.uploaded(sheetId) then
			continue -- drawn from parts until its meshes are on Roblox
		end
		task.spawn(function()
			local meshes = loadSheet(sheetId)
			if meshes == nil then
				warn(`[ItemArt] {sheetId} stays drawn from parts`)
				return
			end
			local folder = artFolder()
			for itemId, wear in BoothMeshes.items do
				if wear.sheet == sheetId and wear.picture ~= 0 then
					addArt(folder, itemId, meshes)
				end
			end
			for _, mesh in meshes do
				mesh:Destroy()
			end
		end)
	end
end

return ItemArt
