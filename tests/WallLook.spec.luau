--!strict
-- How wall pieces are drawn where they stand (D-099): runs the REAL
-- shared/WallLook.luau and shared/BuildItems.luau. Every wall, window,
-- doorway and railing of the catalog reaches exactly as far as its
-- neighbours need, with nothing sticking out past its new end, and the
-- walls stay as tall as they were (D-049, D-053).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local WallJoints = require("../src/shared/Logic/WallJoints")

type Placement = BuildGrid.Placement

local CELL = BuildCatalog.settings.cellSize
local params = BuildGrid.paramsFor(4, 4, 32, CELL)
local catalog: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	catalog[def.id] = def
end

-- The two modules, with stand-ins for `game` and `require`.
local modules: { [string]: any } = {
	BuildCatalog = BuildCatalog,
	BuildGrid = BuildGrid,
	WallJoints = WallJoints,
	BuildPaint = require("../src/shared/Logic/BuildPaint"),
	CreatureSpec = require("../src/shared/Logic/CreatureSpec"),
	StarWallLayout = require("../src/shared/Logic/StarWallLayout"),
	CiakCiakPellicano = require("../src/shared/Creatures/CiakCiakPellicano"),
	MuahMuahStellina = require("../src/shared/Creatures/MuahMuahStellina"),
	GluGluTricheco = require("../src/shared/Creatures/GluGluTricheco"),
}

local function reference(name: string): any
	local ref: any = { name = name }
	function ref.WaitForChild(_, child: string): any
		return reference(child)
	end
	function ref.FindFirstChild(_, _child: string): any
		return nil -- no art: every model is built from parts
	end
	return ref
end

local function load(name: string): any
	local path = `src/shared/{name}.luau`
	-- The one line Lune can't run: its models can't lose their PrimaryPart.
	local source = string.gsub(fs.readFile(path), "\n\tmodel%.PrimaryPart = nil\n", "\n")
	local module = luau.load(source, {
		debugName = path,
		injectGlobals = true,
		environment = {
			game = {
				GetService = function(_, service: string): any
					if service == "CollectionService" then
						return { AddTag = function() end }
					end
					return reference(service)
				end,
			},
			require = function(ref: any): any
				return assert(modules[ref.name], `no fake module {ref.name}`)
			end,
			Instance = roblox.Instance,
			CFrame = roblox.CFrame,
			Vector2 = roblox.Vector2,
			Vector3 = roblox.Vector3,
			Color3 = roblox.Color3,
			UDim = roblox.UDim,
			UDim2 = roblox.UDim2,
			Enum = roblox.Enum,
			NumberRange = roblox.NumberRange,
			NumberSequence = roblox.NumberSequence,
			ColorSequence = roblox.ColorSequence,
			Font = roblox.Font,
			typeof = typeof,
		} :: any,
	})()
	modules[name] = module
	return module
end

-- Lune's models have no pivot of their own: ours is where the model is made.
roblox.implementMethod("Model", "GetPivot", function(model: any): any
	return model.WorldPivot
end)

load("PaintLook")
local BuildItems = load("BuildItems")
local WallLook = load("WallLook")

-- How far the model's parts reach along the wall: its own -X and +X, and
-- the clear way through it at guest height (a doorway's opening).
local function reachOf(model: any): (number, number, number)
	local low, high, opening = math.huge, -math.huge, math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Hitbox" then
			local size, at, look = part.Size, part.CFrame.Position, part.CFrame
			local across = math.abs(look.RightVector.X) * size.X
				+ math.abs(look.UpVector.X) * size.Y
				+ math.abs(look.LookVector.X) * size.Z
			local start, stop = at.X - across / 2, at.X + across / 2
			low, high = math.min(low, start), math.max(high, stop)
			if at.Y - size.Y / 2 < 3 then
				local near = if start <= 0 and stop >= 0 then 0 else math.min(math.abs(start), math.abs(stop))
				opening = math.min(opening, near)
			end
		end
	end
	return low, high, 2 * opening
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.01
end

local function run(kit: TestKit.Kit)
	local describe, it, expect = kit.describe, kit.it, kit.expect

	describe("WallLook", function()
		it("draws every wall piece exactly to its new ends", function()
			local tried = 0
			for _, def in BuildCatalog.items do
				if def.joins == nil or def.joins == "post" then
					continue
				end
				local half = def.width * CELL / 2
				local steps = if def.joins == "rail" then { 0.5, 0.85, -0.85 } else { 0.5, 1, 1.5, -0.5 }
				for _, left in steps do
					for _, right in steps do
						local model =
							BuildItems.create(def, nil, nil, true, { ends = roblox.Vector2.new(left, right) })
						local low, high = reachOf(model)
						if not (near(low, -half - left) and near(high, half + right)) then
							error(`{def.id} with ends {left}, {right} reaches {low} to {high}`)
						end
						tried += 1
					end
				end
			end
			expect(tried > 200).toBe(true)
		end)

		it("keeps a doorway's opening as wide as it was", function()
			for _, def in BuildCatalog.items do
				if def.walkway == nil then
					continue
				end
				local _, _, before = reachOf(BuildItems.create(def, nil, nil, true))
				for _, step in { 0.5, 1.5, -0.5 } do
					local ends = roblox.Vector2.new(step, step)
					local _, _, after = reachOf(BuildItems.create(def, nil, nil, true, { ends = ends }))
					if not near(before, after) then
						error(`{def.id}'s opening went from {before} to {after}`)
					end
				end
			end
		end)

		it("keeps a wall piece's hitbox on its own squares, and says how it was drawn", function()
			local def = BuildCatalog.byId.wall
			local ends = roblox.Vector2.new(0.5, -0.5)
			local model = BuildItems.create(def, nil, nil, false, { ceiling = 12, ends = ends })
			local hitbox = model:FindFirstChild("Hitbox")
			expect(hitbox.Size == roblox.Vector3.new(4 * CELL, 12, CELL)).toBe(true)
			expect(model:GetAttribute(BuildItems.CEILING)).toBe(12)
			expect(model:GetAttribute(BuildItems.ENDS) == ends).toBe(true)
			local plain = BuildItems.create(def)
			expect(plain:GetAttribute(BuildItems.CEILING)).toBeNil()
			expect(plain:GetAttribute(BuildItems.ENDS)).toBeNil()
		end)

		it("works out the ends of each wall in a cinema, turned with its model", function()
			local layout: { Placement } = {
				{ placedId = 1, itemId = "wall", x = 20, z = 10, rotation = 1 },
				{ placedId = 2, itemId = "wall", x = 16, z = 10, rotation = 0 }, -- its high end meets 1's side
				{ placedId = 3, itemId = "wall", x = 21, z = 13, rotation = 2, tall = 12 }, -- turned round: its low end does
				{ placedId = 4, itemId = "plant", x = 40, z = 10, rotation = 0 },
			}
			local place = { params = params, occupancy = BuildGrid.occupancy(params, catalog, layout) }
			local walls = WallLook.walls(place, layout)
			local function lookOf(index: number): any
				local placement = layout[index]
				return WallLook.of(place, walls, BuildCatalog.byId[placement.itemId], placement)
			end
			-- Wall 1's own low end: wall 2 comes up against its first square.
			-- Turned once, its low end is its model's +X.
			local one, two, three = lookOf(1).ends, lookOf(2).ends, lookOf(3).ends
			expect(one == roblox.Vector2.new(-0.5, -0.5)).toBe(true)
			expect(two == roblox.Vector2.new(0, 0.5)).toBe(true)
			expect(three == roblox.Vector2.new(0, 0.5)).toBe(true)
			expect(lookOf(3).ceiling).toBe(12)
			expect(lookOf(4).ends).toBeNil()
			-- Moving wall 2 away: wall 1's end stands free again.
			local without = WallLook.walls(place, layout, nil, 2)
			local alone = WallLook.of(place, without, BuildCatalog.byId.wall, layout[1], 2)
			expect(alone.ends == roblox.Vector2.new(-0.5, 0)).toBe(true)
		end)

		it("lets a drag's walls meet each other before they are built", function()
			local empty: { Placement } = {}
			local place = { params = params, occupancy = BuildGrid.occupancy(params, catalog, empty) }
			local drag: { Placement } = {
				{ placedId = 0, itemId = "wall", x = 10, z = 10, rotation = 0 },
				{ placedId = 0, itemId = "wall", x = 10, z = 11, rotation = 1 },
			}
			local walls = WallLook.walls(place, empty, drag)
			local corner = WallLook.of(place, walls, BuildCatalog.byId.wall, drag[1])
			expect(corner.ends == roblox.Vector2.new(-0.5, 0)).toBe(true)
			local down = WallLook.of(place, walls, BuildCatalog.byId.wall, drag[2])
			expect(down.ends == roblox.Vector2.new(0, 0.5)).toBe(true)
		end)
	end)
end

return run
