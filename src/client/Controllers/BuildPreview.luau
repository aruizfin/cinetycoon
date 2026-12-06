--!strict
-- BuildPreview: build mode's see-through items (D-031 slice 2,
-- docs/10-EASIER-BUILDING.md). The ghost you are about to place and every
-- item a drag is about to lay are the real item (BuildItems, the same model
-- the server builds) in the paint it will come in, see-through and tinted:
-- green where it can go, red where it can't, gold for a swap, white while
-- the server answers. On your screen only: the server decides what is built.
--
-- A set keeps its models and reuses them while the pointer moves: a model is
-- only built again when its item or paint changes. Each tint is one
-- Highlight over all the set's models in that tint (Roblox draws at most 31
-- Highlights at once), so even a 64-item drag costs at most four, a tint
-- nothing uses is switched off, and a hidden set leaves the world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildItems = require(Shared:WaitForChild("BuildItems"))

local SEE_THROUGH = 0.5 -- how much of a solid part still shows (0 = gone, 1 = solid)
local FILL = 0.7 -- the tint's fill transparency
local OUTLINE = 0.15 -- the tint's outline transparency

export type Tint = "ok" | "bad" | "swap" | "wait"

export type Item = {
	itemId: string,
	color: string?, -- paint ids (BuildPaint); nil = the item's own look
	finish: string?,
	cframe: CFrame, -- its pivot: the middle of its footprint on the floor, turned
	tint: Tint,
}

type Slot = {
	key: string, -- item and paint: the model is built again when it changes
	model: Model,
}

type Group = {
	model: Model, -- holds the set's models in one tint
	highlight: Highlight,
}

export type Set = {
	-- Shows `items` (and hides what is left from a longer drag).
	show: (items: { Item }) -> (),
	-- Hides everything but keeps the models for next time.
	hide: () -> (),
	-- Gone for good (build mode closed).
	destroy: () -> (),
}

local TINTS: { Tint } = { "ok", "bad", "swap", "wait" }

local BuildPreview = {}

-- Makes a built model see-through. Parts already invisible stay invisible.
local function seeThrough(model: Model)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			local seen = descendant :: any -- both have Transparency
			seen.Transparency = 1 - (1 - seen.Transparency) * SEE_THROUGH
		end
	end
end

-- A new set of previews named `name`, tinted with `colors`.
function BuildPreview.new(name: string, colors: { [Tint]: Color3 }): Set
	-- The set's models live under one Model per tint, each with its
	-- Highlight, on this client only. The root is in the world only while
	-- something shows.
	local root = Instance.new("Model")
	root.Name = name
	local groups = {} :: { [Tint]: Group }
	for _, tint: Tint in TINTS do
		local group = Instance.new("Model")
		group.Name = tint
		local highlight = Instance.new("Highlight")
		highlight.FillColor = colors[tint]
		highlight.OutlineColor = colors[tint]
		highlight.FillTransparency = FILL
		highlight.OutlineTransparency = OUTLINE
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Enabled = false
		highlight.Parent = group
		group.Parent = root
		groups[tint] = { model = group, highlight = highlight }
	end
	local slots: { Slot } = {}
	local shown = 0

	local function unparent(index: number)
		local slot = slots[index]
		if slot then
			slot.model.Parent = nil -- kept for a drag that grows again
		end
	end

	local set = {} :: Set

	function set.show(items: { Item })
		local used: { [Tint]: boolean } = {}
		for index, item in items do
			local def = BuildCatalog.byId[item.itemId]
			if def then
				local key = `{item.itemId}|{item.color or ""}|{item.finish or ""}`
				local slot = slots[index]
				if slot == nil or slot.key ~= key then
					if slot then
						slot.model:Destroy()
					end
					local model = BuildItems.create(def, item.color, item.finish, true)
					model.Name = item.itemId
					seeThrough(model)
					slot = { key = key, model = model }
					slots[index] = slot
				end
				local model = slot.model
				model:PivotTo(item.cframe)
				local group = groups[item.tint].model
				if model.Parent ~= group then
					model.Parent = group
				end
				used[item.tint] = true
			else
				unparent(index)
			end
		end
		for index = #items + 1, shown do
			unparent(index)
		end
		shown = #items
		for _, tint: Tint in TINTS do
			groups[tint].highlight.Enabled = used[tint] == true
		end
		if root.Parent ~= Workspace then
			root.Parent = Workspace
		end
	end

	function set.hide()
		for index = 1, shown do
			unparent(index)
		end
		shown = 0
		root.Parent = nil -- off-world, so its Highlights count for nothing
	end

	function set.destroy()
		for _, slot in slots do
			slot.model:Destroy()
		end
		slots = {}
		shown = 0
		root:Destroy()
	end

	return set
end

return BuildPreview
