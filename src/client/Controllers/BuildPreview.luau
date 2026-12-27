--!strict
-- BuildPreview: build mode's preview items (D-031 slice 2,
-- docs/10-EASIER-BUILDING.md). The ghost you are about to place and every
-- item a drag is about to lay are the real item (BuildItems, the same model
-- the server builds) in the paint it will come in, tinted: green where it
-- can go, red where it can't, gold for a swap, white while the server
-- answers. On your screen only: the server decides what is built.
--
-- The models stay solid. Roblox draws a Highlight only on parts that are
-- not see-through at all, so a see-through ghost showed no tint (Studio
-- test of PR #31). A strong fill with a solid outline says "preview" instead.
--
-- A set keeps its models and reuses them while the pointer moves: a model is
-- only built again when its item, paint or look (how tall, where its ends
-- reach) changes. Each tint is one
-- Highlight over all the set's models in that tint (Roblox draws at most 31
-- Highlights at once), so even a 64-item drag costs at most four, a tint
-- nothing uses is switched off, and a hidden set leaves the world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local BuildItems = require(Shared:WaitForChild("BuildItems"))

local FILL = 0.55 -- the tint's fill transparency: the item's own look shows under it
local OUTLINE = 0 -- the tint's outline transparency: a solid edge

export type Tint = "ok" | "bad" | "swap" | "wait"

export type Item = {
	itemId: string,
	color: string?, -- paint ids (BuildPaint); nil = the item's own look
	finish: string?,
	cframe: CFrame, -- its pivot: the middle of its footprint on the floor, turned
	tint: Tint,
	look: BuildItems.Look?, -- a wall piece as the server will draw it there (WallLook)
}

type Slot = {
	key: string, -- item, paint and look: the model is built again when it changes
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

local function keyOf(item: Item): string
	local look = item.look
	local ceiling = if look then look.ceiling else nil
	local ends = if look then look.ends else nil
	return `{item.itemId}|{item.color or ""}|{item.finish or ""}|{ceiling or ""}|{ends or ""}`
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
				local key = keyOf(item)
				local slot = slots[index]
				if slot == nil or slot.key ~= key then
					if slot then
						slot.model:Destroy()
					end
					local model = BuildItems.create(def, item.color, item.finish, true, item.look)
					model.Name = item.itemId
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
