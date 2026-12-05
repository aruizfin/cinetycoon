--!strict
-- PaintLook: what paint looks like on a model (D-030). The server paints the
-- placed items with it (BuildItems); build mode's Paint tab uses the same
-- function to show a look on your screen before you press APPLY.
--
-- Parts that take paint carry the attribute `Paint = true` (the greybox
-- models mark theirs; artists mark theirs: docs/06-BUILD-ITEMS.md). When a
-- model is built, `remember` keeps each one's own colour and material in
-- the attributes BaseColor and BaseMaterial, so "Original" always goes back
-- to the art.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BuildCatalog"))

local PaintLook = {}

PaintLook.ATTRIBUTE = "Paint" -- true on a part that takes paint
local BASE_COLOR = "BaseColor"
local BASE_MATERIAL = "BaseMaterial"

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
	end
end

-- Paints the model's paint parts: `color` and `finish` are ids, nil for the
-- part's own look. Parts without a remembered look keep what they have.
function PaintLook.apply(model: Instance, color: string?, finish: string?)
	local newColor = PaintLook.color(color)
	local newMaterial = PaintLook.material(finish)
	for _, part in paintParts(model) do
		local ownColor = part:GetAttribute(BASE_COLOR)
		local ownMaterial = part:GetAttribute(BASE_MATERIAL)
		if newColor then
			part.Color = newColor
		elseif typeof(ownColor) == "Color3" then
			part.Color = ownColor
		end
		if newMaterial then
			part.Material = newMaterial
		elseif type(ownMaterial) == "string" and materialByName[ownMaterial] then
			part.Material = materialByName[ownMaterial]
		end
	end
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
