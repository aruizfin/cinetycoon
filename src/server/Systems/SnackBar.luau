--!strict
-- SnackBar: the machines on each player's snack bar show what it sells
-- (D-032, docs/11-SNACK-MENU.md section 7). The popcorn machine and the soda
-- fountain are there from the start (D-102), the fountain with a COMING SOON
-- card on its taps; hot dogs, nachos and wings join them as each is added to
-- the menu (Upgrades panel). Looks only: nothing here changes money or orders
-- (BoxOffice and Logic/SnackOrders do).
--
-- A snack bar made of meshes has every machine in it, named by menu id: this
-- shows and hides them. One drawn from parts gets its machines built here,
-- each at its Slot<Id> attachment on the "Counter" part (Shared/BoothModels).
-- They are in the snack bar's own model, so they move and go with it. They
-- don't collide, don't take paint (no Paint attribute) and don't catch
-- clicks or rays (CanQuery off). Placing machines yourself in build mode is
-- [Release] (docs/11-SNACK-MENU.md section 6).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoothModels = require(Shared:WaitForChild("BoothModels"))
local Config = require(Shared:WaitForChild("Config"))
local SnackOrders = require(Shared:WaitForChild("Logic"):WaitForChild("SnackOrders"))

local Systems = script.Parent
local Upgrades = require(Systems:WaitForChild("Upgrades"))
local Plots = require(Systems:WaitForChild("Plots"))
local Build = require(Systems:WaitForChild("Build"))

local SNACK_TAG = "SnackCounter"
local FOLDER_NAME = "SnackMachines"
local FROM_THE_START = "Soda" -- its machine stands there before it is on the menu

local STEEL = Color3.fromRGB(196, 198, 206)
local DARK = Color3.fromRGB(40, 40, 46)
local WHITE = Color3.fromRGB(245, 242, 232)

-- Builds a machine's parts under `parent`, from `base`: the middle of its
-- slot on the counter's top, facing the counter's front (-Z, the guests).
type MachineBuilder = (parent: Instance, base: CFrame) -> ()

local function piece(
	parent: Instance,
	base: CFrame,
	name: string,
	size: Vector3,
	offset: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = base * CFrame.new(offset)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = parent
	return part
end

local function glass(part: Part, color: Color3): Part
	part.Color = color
	part.Material = Enum.Material.Glass
	part.Transparency = 0.5
	part.CastShadow = false
	return part
end

local BUILDERS: { [string]: MachineBuilder } = {
	-- A red fountain with three taps over a drip tray.
	Soda = function(parent, base)
		piece(
			parent,
			base,
			"Body",
			Vector3.new(1.1, 1.5, 0.8),
			Vector3.new(0, 0.75, 0.05),
			Color3.fromRGB(200, 35, 45)
		)
		piece(parent, base, "Panel", Vector3.new(0.9, 0.5, 0.05), Vector3.new(0, 1.15, -0.37), WHITE)
		for _, x in { -0.3, 0, 0.3 } do
			piece(parent, base, "Tap", Vector3.new(0.14, 0.25, 0.14), Vector3.new(x, 0.62, -0.42), DARK)
		end
		local tray =
			piece(parent, base, "Tray", Vector3.new(1, 0.08, 0.35), Vector3.new(0, 0.04, -0.5), STEEL)
		tray.Material = Enum.Material.DiamondPlate
	end,
	-- A steel roller with four sausages turning on it.
	HotDog = function(parent, base)
		local grill =
			piece(parent, base, "Grill", Vector3.new(1.2, 0.35, 0.9), Vector3.new(0, 0.175, 0), STEEL)
		grill.Material = Enum.Material.Metal
		piece(parent, base, "Back", Vector3.new(1.2, 0.55, 0.08), Vector3.new(0, 0.62, 0.41), STEEL)
		for _, z in { -0.3, -0.1, 0.1, 0.3 } do
			local sausage = piece(
				parent,
				base,
				"Sausage",
				Vector3.new(1, 0.18, 0.18),
				Vector3.new(0, 0.44, z),
				Color3.fromRGB(170, 60, 40)
			)
			sausage.Shape = Enum.PartType.Cylinder -- along X, like the rollers
		end
	end,
	-- A warm glass cabinet of chips with the cheese pump on top.
	Nachos = function(parent, base)
		piece(parent, base, "Base", Vector3.new(1.15, 0.12, 0.95), Vector3.new(0, 0.06, 0), DARK)
		local chips = piece(
			parent,
			base,
			"Chips",
			Vector3.new(0.85, 0.45, 0.7),
			Vector3.new(0, 0.32, 0),
			Color3.fromRGB(245, 200, 70)
		)
		chips.Shape = Enum.PartType.Ball
		glass(
			piece(parent, base, "Cabinet", Vector3.new(1.1, 0.85, 0.9), Vector3.new(0, 0.545, 0), STEEL),
			Color3.fromRGB(225, 240, 255)
		)
		local pump = piece(
			parent,
			base,
			"CheesePump",
			Vector3.new(0.45, 0.32, 0.32),
			Vector3.new(0.2, 1.2, 0.1),
			Color3.fromRGB(255, 140, 20)
		)
		pump.Shape = Enum.PartType.Cylinder
		pump.CFrame = base * CFrame.new(0.2, 1.2, 0.1) * CFrame.Angles(0, 0, math.rad(90)) -- stands up
		piece(parent, base, "Nozzle", Vector3.new(0.08, 0.08, 0.3), Vector3.new(0.2, 1.38, -0.12), DARK)
	end,
	-- A heated case with a glowing top and drumsticks inside.
	Wings = function(parent, base)
		piece(parent, base, "Base", Vector3.new(1.1, 0.15, 0.9), Vector3.new(0, 0.075, 0), DARK)
		for _, x in { -0.3, 0, 0.3 } do
			local meat = piece(
				parent,
				base,
				"Wing",
				Vector3.new(0.3, 0.3, 0.3),
				Vector3.new(x, 0.3, 0),
				Color3.fromRGB(150, 80, 30)
			)
			meat.Shape = Enum.PartType.Ball
			piece(parent, base, "Bone", Vector3.new(0.07, 0.07, 0.28), Vector3.new(x, 0.32, -0.25), WHITE)
		end
		glass(
			piece(parent, base, "Case", Vector3.new(1.1, 0.8, 0.9), Vector3.new(0, 0.55, 0), STEEL),
			Color3.fromRGB(255, 190, 120)
		)
		local lamp = piece(
			parent,
			base,
			"Lamp",
			Vector3.new(1, 0.06, 0.8),
			Vector3.new(0, 0.98, 0),
			Color3.fromRGB(255, 120, 30)
		)
		lamp.Material = Enum.Material.Neon
	end,
}

local SnackBar = {}

local function counterOf(player: Player): BasePart?
	for _, instance in CollectionService:GetTagged(SNACK_TAG) do
		if instance:IsA("BasePart") and Plots.ownerOf(instance) == player then
			return instance
		end
	end
	return nil
end

local function levelsOf(player: Player): SnackOrders.Levels
	local levels: SnackOrders.Levels = {}
	for _, item in Config.SnackMenu.items do
		levels[item.upgrade] = Upgrades.level(player, item.upgrade)
	end
	return levels
end

-- The COMING SOON card on the soda fountain's taps.
local function setCard(model: Model, shown: boolean)
	local card = model:FindFirstChild(BoothModels.SODA_SOON)
	if card and card:IsA("BasePart") then
		card.Transparency = if shown then 0 else 1
		local gui = card:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = shown
		end
	end
end

-- Makes the player's snack bar show one machine for each item on the menu.
local function sync(player: Player)
	local counter = counterOf(player)
	local model = if counter then counter:FindFirstAncestorOfClass("Model") else nil
	if counter == nil or model == nil then
		return -- no snack bar drawn yet (it comes with Build.refresh)
	end
	local folder = model:FindFirstChild(FOLDER_NAME)
	if folder == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = model
		folder = newFolder
	end
	local machines = folder :: Instance
	local levels = levelsOf(player)
	for _, item in Config.SnackMenu.items do
		local onMenu = SnackOrders.onMenu(item, levels)
		if item.id == FROM_THE_START then
			setCard(model, not onMenu)
		end
		local wanted = onMenu or item.id == FROM_THE_START
		local mesh = model:FindFirstChild(item.id)
		if mesh and mesh:IsA("MeshPart") then
			mesh.Transparency = if wanted then 0 else 1
			continue
		end
		local build = BUILDERS[item.id]
		local slot = counter:FindFirstChild(`Slot{item.id}`)
		if build == nil or slot == nil or not slot:IsA("Attachment") then
			continue -- popcorn: its machine comes with the snack bar
		end
		local machine = machines:FindFirstChild(item.id)
		if wanted and machine == nil then
			local newMachine = Instance.new("Model")
			newMachine.Name = item.id
			build(newMachine, slot.WorldCFrame)
			newMachine.Parent = machines
		elseif machine and not wanted then
			machine:Destroy() -- /menu 0, or a reset
		end
	end
end

function SnackBar.init() end

function SnackBar.start()
	local attributes: { [string]: true } = {}
	for _, item in Config.SnackMenu.items do
		attributes[`Upgrade_{item.upgrade}`] = true
	end
	local function watch(player: Player)
		player.AttributeChanged:Connect(function(name)
			if attributes[name] then
				sync(player)
			end
		end)
		sync(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- Built, moved (a moved snack bar is a new model), or the cinema redrawn.
	Build.onChanged(sync)
end

return SnackBar
