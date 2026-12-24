--!strict
-- PaintLook: what paint looks like on a model (D-030). The server paints the
-- placed items with it (BuildItems); build mode's Paint tab uses the same
-- function to show a look on your screen before you press APPLY.
--
-- Parts that take paint carry the attribute `Paint = true` (the greybox
-- models mark theirs; artists mark theirs: docs/06-BUILD-ITEMS.md). When a
-- model is built, `remember` keeps each one's own colour and material in
-- the attributes BaseColor and BaseMaterial (and its own Transparency and
-- Reflectance in BaseTransparency and BaseReflectance, when not 0), so
-- "Original" always goes back to the art.
--
-- Star Paint (D-059) shows more than a material (BuildCatalog.FinishDef):
-- Glass makes a placed item's painted parts see-through and glossy, and
-- Hologram lifts a dark colour so its glow shows (Studio test of PR 61).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildPaint = require(Shared:WaitForChild("Logic"):WaitForChild("BuildPaint"))

local PaintLook = {}

PaintLook.ATTRIBUTE = "Paint" -- true on a part that takes paint
local BASE_COLOR = "BaseColor"
local BASE_MATERIAL = "BaseMaterial"
local BASE_TRANSPARENCY = "BaseTransparency" -- only when not 0
local BASE_REFLECTANCE = "BaseReflectance" -- only when not 0

-- Every material a part can have, by name (finishes name theirs; a part's
-- own material is saved by name).
local materialByName: { [string]: Enum.Material } = {}
for _, material in Enum.Material:GetEnumItems() do
	materialByName[material.Name] = material :: any
end

-- The Color3 of a colour id, or nil (no such colour: the part's own).
function PaintLook.color(id: string?): Color3?
	local def = if id then BuildCatalog.colorById[id] else nil
	return if def then Color3.fromRGB(def.r, def.g, def.b) else nil
end

-- The material of a finish id, or nil (no such finish: the part's own).
function PaintLook.material(id: string?): Enum.Material?
	local def = if id then BuildCatalog.finishById[id] else nil
	return if def then materialByName[def.material] else nil
end

-- `color` as the finish draws it: Hologram's colour lifted to its `light`
-- (BuildPaint.lift); any other finish leaves it as it is.
function PaintLook.tint(color: Color3, finish: string?): Color3
	local def = if finish then BuildCatalog.finishById[finish] else nil
	local light = if def then def.light else nil
	if light == nil then
		return color
	end
	local r, g, b = BuildPaint.lift(color.R, color.G, color.B, light)
	return Color3.new(r, g, b)
end

local function ownNumber(part: BasePart, attribute: string): number
	local value = part:GetAttribute(attribute)
	return if type(value) == "number" then value else 0
end

local function paintParts(model: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute(PaintLook.ATTRIBUTE) == true then
			table.insert(parts, descendant)
		end
	end
	return parts
end

-- Keeps each paint part's own colour and material (once: a model is
-- remembered when it is built, before any paint goes on).
function PaintLook.remember(model: Instance)
	for _, part in paintParts(model) do
		if part:GetAttribute(BASE_COLOR) == nil then
			part:SetAttribute(BASE_COLOR, part.Color)
		end
		if part:GetAttribute(BASE_MATERIAL) == nil then
			part:SetAttribute(BASE_MATERIAL, part.Material.Name)
		end
		-- Most parts are solid and dull: a missing value means 0, which
		-- spares an attribute on each of them.
		if part.Transparency ~= 0 and part:GetAttribute(BASE_TRANSPARENCY) == nil then
			part:SetAttribute(BASE_TRANSPARENCY, part.Transparency)
		end
		if part.Reflectance ~= 0 and part:GetAttribute(BASE_REFLECTANCE) == nil then
			part:SetAttribute(BASE_REFLECTANCE, part.Reflectance)
		end
	end
end

-- Paints the model's paint parts: `color` and `finish` are ids, nil for the
-- part's own look. Parts without a remembered look keep what they have.
-- `solid`: a preview (BuildPreview tints it with a Highlight, which Roblox
-- draws only on solid parts), so a finish doesn't make it see-through.
function PaintLook.apply(model: Instance, color: string?, finish: string?, solid: boolean?)
	local newColor = PaintLook.color(color)
	local def = if finish then BuildCatalog.finishById[finish] else nil
	local newMaterial = if def then materialByName[def.material] else nil
	local seeThrough = if def and not solid then def.seeThrough else nil
	local shine = if def then def.shine else nil
	for _, part in paintParts(model) do
		local ownColor = part:GetAttribute(BASE_COLOR)
		local ownMaterial = part:GetAttribute(BASE_MATERIAL)
		local paintColor = newColor or (if typeof(ownColor) == "Color3" then ownColor else nil)
		if paintColor then
			part.Color = PaintLook.tint(paintColor, finish)
		end
		if newMaterial then
			part.Material = newMaterial
		elseif type(ownMaterial) == "string" and materialByName[ownMaterial] then
			part.Material = materialByName[ownMaterial]
		end
		local ownTransparency = ownNumber(part, BASE_TRANSPARENCY)
		local ownReflectance = ownNumber(part, BASE_REFLECTANCE)
		part.Transparency = if seeThrough then math.max(ownTransparency, seeThrough) else ownTransparency
		part.Reflectance = if shine then math.max(ownReflectance, shine) else ownReflectance
	end
end

-- A laid floor's paint layer (D-044), or build mode's preview of one: `base`
-- is the bare slab's colour. A floor is never see-through (under its paint
-- is only the bare slab), but it shines and lifts as the finish says.
function PaintLook.floor(part: BasePart, color: string?, finish: string?, base: Color3)
	local def = if finish then BuildCatalog.finishById[finish] else nil
	part.Material = (if def then materialByName[def.material] else nil) or Enum.Material.SmoothPlastic
	part.Color = PaintLook.tint(PaintLook.color(color) or base, finish)
	part.Reflectance = if def and def.shine then def.shine else 0
end

-- Whether the model has anything paint goes on.
function PaintLook.hasPaintParts(model: Instance): boolean
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute(PaintLook.ATTRIBUTE) == true then
			return true
		end
	end
	return false
end

return PaintLook
