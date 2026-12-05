--!strict
-- BuildFx: build mode's small celebrations, on your screen only
-- (docs/05-UI.md 5.5, "ok -> pop", and 5.6). When the server says an item
-- landed (placed, moved or turned), it flashes white with a gold edge and a
-- gold square spreads out across the floor from under it. Land you just
-- bought flashes gold.
--
-- Nothing here changes a model: the server owns them, and with
-- StreamingEnabled part of a model can still be on its way, so scaling one
-- could leave it the wrong size. A pop is a Highlight and a flat part that
-- fade away. Sounds come later, picked by ear with the toast sounds.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Theme = require(Ui:WaitForChild("Theme"))

local FLASH_SECONDS = 0.35 -- the item's white flash fades this fast
local FLASH_FILL = 0.4 -- ...starting this see-through
local SPREAD_SECONDS = 0.45 -- the gold square under it spreads and fades
local SPREAD_STUDS = 2 -- ...this far past the item's edges
local SPREAD_FROM = 0.3 -- ...starting this see-through
local LAND_SECONDS = 0.7 -- bought land's gold flash
local LAND_FROM = 0.35
local LIFT = 0.12 -- over the floor: above carpets (0.1) and the grid

local BuildFx = {}

local folder: Folder? = nil

local function fxFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "BuildFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- Tweens `instance` to `goal`, then destroys it.
local function fadeAway(instance: Instance, seconds: number, goal: { [string]: any })
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	tween.Completed:Once(function()
		instance:Destroy()
	end)
	tween:Play()
end

local function floorPart(
	name: string,
	floor: CFrame,
	width: number,
	depth: number,
	transparency: number
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Theme.Colors.gold
	part.Transparency = transparency
	part.Size = Vector3.new(width, 0.05, depth)
	part.CFrame = floor * CFrame.new(0, LIFT, 0)
	part.Parent = fxFolder()
	return part
end

-- An item landed: a gold square spreads out from under it. `floor` is the
-- middle of its footprint on the floor, turned like the item; `width` and
-- `depth` are its footprint in studs.
function BuildFx.spread(floor: CFrame, width: number, depth: number)
	fadeAway(floorPart("Landed", floor, width, depth, SPREAD_FROM), SPREAD_SECONDS, {
		Size = Vector3.new(width + 2 * SPREAD_STUDS, 0.05, depth + 2 * SPREAD_STUDS),
		Transparency = 1,
	})
end

-- ...and the item itself flashes white with a gold edge.
function BuildFx.flash(model: Model)
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = FLASH_FILL
	highlight.OutlineColor = Theme.Colors.gold
	highlight.OutlineTransparency = 0
	highlight.Parent = fxFolder()
	fadeAway(highlight, FLASH_SECONDS, { FillTransparency = 1, OutlineTransparency = 1 })
end

-- Land you just bought flashes gold. `floor` is the middle of the tile on
-- the floor; `size` its side in studs.
function BuildFx.landBought(floor: CFrame, size: number)
	fadeAway(floorPart("Bought", floor, size, size, LAND_FROM), LAND_SECONDS, { Transparency = 1 })
end

return BuildFx
