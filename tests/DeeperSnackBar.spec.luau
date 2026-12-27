--!strict
-- Old saves and the deeper snack bar (D-102, docs/40-BOOTHS-AND-FIRST-CINEMA.md):
-- the snack bar is 3 cells deep since save version 22, 2 before. A saved
-- cinema loads through ProfileSchema.migrate and BuildGrid.sanitize, as
-- Build.refresh does it: whatever stands round the snack bar, nothing the
-- player built may disappear.
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildPaint = require("../src/shared/Logic/BuildPaint")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")

type Placement = BuildGrid.Placement

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local START_TILES = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }
local SETTINGS = BuildCatalog.settings

-- The catalog now, and as it was: only the snack bar and its styles differ.
local NOW: BuildGrid.Catalog = {}
local THEN: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	NOW[def.id] = def
	THEN[def.id] = def
	if BuildGrid.kindOf(BuildCatalog.byId, def.id) == "snack_bar" then
		local before = table.clone(def)
		before.depth = 2
		THEN[def.id] = before
	end
end

-- The starter cinema of D-056 (57 pieces): every save until 2026-12-27 grew
-- out of it.
local OLD_STARTER: { BuildGrid.StarterEntry } = {
	{ itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
	{ itemId = "snack_bar", x = 37, z = 5, rotation = 2 },
	{ itemId = "screen", x = 22, z = 30, rotation = 0 },
	{ itemId = "seat_row", x = 28, z = 20, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 23, rotation = 2 },
	{ itemId = "seat_row", x = 28, z = 26, rotation = 2 },
	{ itemId = "projector", x = 40, z = 17, rotation = 2 },
	{ itemId = "floor_tiles_big", x = 16, z = 0, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 24, z = 0, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 32, z = 0, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 40, z = 0, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 16, z = 8, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 24, z = 8, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 32, z = 8, rotation = 0, color = "charcoal" },
	{ itemId = "floor_tiles_big", x = 40, z = 8, rotation = 0, color = "charcoal" },
	{ itemId = "carpet_big", x = 16, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 24, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 32, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 40, z = 16, rotation = 0 },
	{ itemId = "carpet_big", x = 16, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 24, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 32, z = 24, rotation = 0 },
	{ itemId = "carpet_big", x = 40, z = 24, rotation = 0 },
	{ itemId = "window_wall", x = 16, z = 0, rotation = 3, color = "cream" },
	{ itemId = "doorway", x = 16, z = 4, rotation = 3, color = "cream" },
	{ itemId = "window_wall", x = 16, z = 8, rotation = 3, color = "cream" },
	{ itemId = "window_wall", x = 16, z = 12, rotation = 3, color = "cream" },
	{ itemId = "window_wall", x = 47, z = 0, rotation = 1, color = "cream" },
	{ itemId = "doorway", x = 47, z = 4, rotation = 1, color = "cream" },
	{ itemId = "window_wall", x = 47, z = 8, rotation = 1, color = "cream" },
	{ itemId = "window_wall", x = 47, z = 12, rotation = 1, color = "cream" },
	{ itemId = "wall_poster", x = 16, z = 16, rotation = 3, color = "wine" },
	{ itemId = "wall_film", x = 16, z = 20, rotation = 3, color = "wine" },
	{ itemId = "wall_poster", x = 16, z = 24, rotation = 3, color = "wine" },
	{ itemId = "wall_film", x = 16, z = 28, rotation = 3, color = "wine" },
	{ itemId = "wall_poster", x = 47, z = 16, rotation = 1, color = "wine" },
	{ itemId = "wall_film", x = 47, z = 20, rotation = 1, color = "wine" },
	{ itemId = "wall_poster", x = 47, z = 24, rotation = 1, color = "wine" },
	{ itemId = "wall_film", x = 47, z = 28, rotation = 1, color = "wine" },
	{ itemId = "wall_poster", x = 17, z = 0, rotation = 0, color = "cream" },
	{ itemId = "wall_short", x = 21, z = 0, rotation = 0, color = "cream" },
	{ itemId = "wall_short", x = 41, z = 0, rotation = 0, color = "cream" },
	{ itemId = "wall_poster", x = 43, z = 0, rotation = 0, color = "cream" },
	{ itemId = "wall", x = 17, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall_short", x = 21, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall_short", x = 41, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "wall", x = 43, z = 31, rotation = 0, color = "wine", tall = 14 },
	{ itemId = "speaker", x = 19, z = 30, rotation = 0 },
	{ itemId = "speaker", x = 43, z = 30, rotation = 0 },
	{ itemId = "marquee_post", x = 23, z = 0, rotation = 0 },
	{ itemId = "marquee_post", x = 40, z = 0, rotation = 0 },
	{ itemId = "marquee_post", x = 27, z = 17, rotation = 0 },
	{ itemId = "marquee_post", x = 36, z = 17, rotation = 0 },
	{ itemId = "now_showing", x = 17, z = 8, rotation = 3 },
	{ itemId = "now_showing", x = 46, z = 8, rotation = 1 },
	{ itemId = "plant", x = 17, z = 15, rotation = 0 },
	{ itemId = "plant", x = 46, z = 15, rotation = 0 },
}

local function reserved(): { [number]: boolean }
	local cells = {}
	local cx, cz = BuildGrid.cellAt(PARAMS, 0, -58)
	BuildGrid.reserveAround(PARAMS, cells, cx, cz, SETTINGS.keepClear)
	return cells
end

local palette = { colors = BuildCatalog.colorById, finishes = BuildCatalog.finishById }
local function cleanPaint(color: unknown, finish: unknown): (string?, string?)
	local paint = BuildPaint.clean(palette, color, finish)
	return paint.color, paint.finish
end

-- What the server does with a version 21 save's layout as it loads.
local function load(layout: { Placement }): ({ Placement }, { any }, number)
	local copy = {}
	for index, placement in layout do
		copy[index] = table.clone(placement)
	end
	local ok, result = ProfileSchema.migrate({ version = 21, layout = copy } :: any)
	assert(ok, "the save did not migrate")
	local clean, _, dropped, moved = BuildGrid.sanitize(
		PARAMS,
		NOW,
		(result :: any).layout,
		START_TILES,
		reserved(),
		SETTINGS.maxItems,
		cleanPaint
	)
	return clean, dropped, moved
end

local function find(layout: { Placement }, itemId: string): Placement
	for _, placement in layout do
		if BuildGrid.kindOf(BuildCatalog.byId, placement.itemId) == itemId then
			return placement
		end
	end
	error(`no {itemId}`)
end

-- Nothing lost, nothing else moved, and the snack bar on free ground.
local function check(saved: { Placement }, what: string): number
	local clean, dropped, moved = load(saved)
	assert(#dropped == 0, `{what}: {#dropped} dropped`)
	assert(#clean == #saved, `{what}: {#clean} of {#saved} left`)
	local others: { Placement } = {}
	for index, before in saved do
		local after = clean[index]
		assert(after.placedId == before.placedId, `{what}: the order changed at {index}`)
		if BuildGrid.kindOf(BuildCatalog.byId, before.itemId) ~= "snack_bar" then
			for _, key in { "itemId", "x", "z", "rotation", "color", "finish", "tall", "lift", "gift" } do
				local was, is = (before :: any)[key], (after :: any)[key]
				assert(was == is, `{what}: {before.itemId}'s {key} was {was}, is {is}`)
			end
			table.insert(others, after)
		end
	end
	local context: BuildGrid.Context = {
		owned = START_TILES,
		occupancy = BuildGrid.occupancy(PARAMS, NOW, others),
		reserved = reserved(),
	}
	local fits, reason = BuildGrid.check(PARAMS, NOW, context, find(clean, "snack_bar"), nil)
	assert(fits, `{what}: the snack bar stands in something: {reason}`)
	return moved
end

-- A small random number generator of its own, so a failure comes back.
local function dice(seed: number): (number) -> number
	local state = seed
	return function(sides: number): number
		state = (state * 1103515245 + 12345) % 2147483648
		return math.floor(state / 65536) % sides
	end
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("a save from before the deeper snack bar (D-102)", function()
		it("opens the old starter cinema as it was, its snack bar's front in the same place", function()
			local saved = (BuildGrid.fromStarter(OLD_STARTER, 1))
			expect(check(saved, "the old starter")).toBe(0)
			local clean = load(saved)
			local before, after = find(saved, "snack_bar"), find(clean, "snack_bar")
			expect(after.z + NOW.snack_bar.depth).toBe(before.z + THEN.snack_bar.depth)
			expect(BuildGrid.laneRect(NOW.snack_bar, after)).toEqual(
				BuildGrid.laneRect(THEN.snack_bar, before)
			)
		end)

		it("moves the snack bar over when something stands right behind it", function()
			for _, behind in { "poster", "plant", "wall", "giant_popcorn", "seat_row" } do
				local saved = (BuildGrid.fromStarter(OLD_STARTER, 1))
				local depth = NOW[behind].depth
				table.insert(saved, {
					placedId = 100,
					itemId = behind,
					x = 38,
					z = 5 - depth, -- against its back, on the street side
					rotation = 0,
				})
				expect(check(saved, behind)).toBe(1)
				local after = find((load(saved)), "snack_bar")
				local steps = math.abs(after.x - 37) + math.abs(after.z - 4)
				assert(steps <= 6, `{behind}: it went {steps} cells away`)
			end
		end)

		it("keeps everything in 60 cinemas filled at random", function()
			local turned = { [0] = 0, 0, 0, 0 }
			local movedOver = 0
			for seed = 1, 60 do
				local roll = dice(seed)
				local layout: { Placement } = {}
				local context: BuildGrid.Context = {
					owned = START_TILES,
					occupancy = BuildGrid.emptyOccupancy(),
					reserved = reserved(),
				}
				local function try(itemId: string, x: number, z: number, rotation: number): boolean
					local placement: Placement =
						{ placedId = #layout + 1, itemId = itemId, x = x, z = z, rotation = rotation }
					if
						not BuildGrid.canAdd(THEN, layout, itemId, 4, SETTINGS.maxItems)
						or not BuildGrid.check(PARAMS, THEN, context, placement, nil)
					then
						return false
					end
					BuildGrid.occupy(PARAMS, THEN, context.occupancy, placement)
					table.insert(layout, placement)
					return true
				end
				local styles = { "snack_bar", "snack_candy", "snack_diner", "snack_neon" }
				local style = styles[roll(#styles) + 1]
				local rotation = roll(4)
				repeat
				until try(style, 16 + roll(32), roll(32), rotation)
				turned[rotation] += 1
				repeat
				until try("ticket_booth", 16 + roll(32), roll(32), roll(4))
				-- Up to 120 more things, most of them close round the snack bar.
				local counter = layout[1]
				for _ = 1, 400 do
					if #layout >= 120 then
						break
					end
					local def = BuildCatalog.items[roll(#BuildCatalog.items) + 1]
					if def.lane == nil and def.category ~= "Floors" then
						local near = roll(3) > 0
						local x = if near then counter.x - 4 + roll(12) else 16 + roll(32)
						local z = if near then counter.z - 4 + roll(12) else roll(32)
						try(def.id, x, z, roll(4))
					end
				end
				movedOver += check(layout, `cinema {seed} ({#layout} things)`)
			end
			-- Every turn was tried, and many had something behind it.
			for rotation = 0, 3 do
				assert(turned[rotation] >= 5, `turn {rotation} tried {turned[rotation]} times`)
			end
			assert(movedOver >= 20, `only {movedOver} had to move`)
		end)
	end)
end
