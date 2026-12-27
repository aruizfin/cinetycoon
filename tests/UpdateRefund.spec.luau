--!strict
-- D-076: what a save loses when an update no longer allows some of it, and
-- what the player gets back. Items (BuildGrid.sanitize + dropRefund), land
-- tiles (LandGrid.lostTiles + lostTilesRefund) and floor tiles
-- (LandGrid.lostFloors). Systems/Build and Systems/Land pay it as the save
-- loads.

local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local LandGrid = require("../src/shared/Logic/LandGrid")

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells; the
-- start tiles hold the cells x 16 to 47, z 0 to 31.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local START_TILES = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }

local CATALOG: BuildGrid.Catalog = {
	box = { width = 2, depth = 2, price = 10, floor = false },
	carpet = { width = 2, depth = 2, price = 5, floor = true },
	counter = { width = 4, depth = 2, price = 0, floor = false, maxCount = 1, required = true },
	row = {
		width = 4,
		depth = 2,
		price = 100,
		floor = false,
		seats = { { x = -2, z = 0 }, { x = 2, z = 0 } },
	},
	screen = {
		width = 6,
		depth = 1,
		price = 500,
		prices = { 0, 500, 900 },
		maxCount = 3,
		floor = false,
	},
}

local LAND: LandGrid.Params = {
	cols = 4,
	rows = 4,
	tileSize = 32,
	startTiles = {
		{ col = 2, row = 1 },
		{ col = 3, row = 1 },
		{ col = 2, row = 2 },
		{ col = 3, row = 2 },
	},
	baseCost = 500,
	costGrowth = 1.5,
}

local FLOOR_PRICES = { [-1] = 1500, [1] = 1000, [2] = 2000, [3] = 4000 }

-- Every build item id that has shipped, as of 2026-12-27 (105; none was ever
-- taken out). Saves hold these ids, so each must stay in the catalog or go
-- to BuildCatalog.retiredPrices with its price. Add new items here too.
local SHIPPED_ITEM_IDS = {
	"aisle_lights",
	"arcade",
	"award_broom",
	"award_diamond",
	"award_gold",
	"award_nacho",
	"award_pellicano",
	"award_silver",
	"award_stellina",
	"award_tricheco",
	"award_wing",
	"beanbag",
	"bench_row",
	"bin",
	"cafe_table",
	"carpet",
	"carpet_big",
	"cinema_bed",
	"clapperboard",
	"coffee_table",
	"column_round",
	"curtain_doorway",
	"door_arch",
	"door_exit",
	"door_sliding",
	"door_vip",
	"doorway",
	"doorway_wide",
	"exit_sign",
	"film_reel",
	"floor_grass",
	"floor_grass_big",
	"floor_marble",
	"floor_marble_big",
	"floor_stone",
	"floor_stone_big",
	"floor_tiles",
	"floor_tiles_big",
	"floor_wood",
	"floor_wood_big",
	"gamer_chair",
	"giant_popcorn",
	"glass_wall",
	"hedge",
	"lamp",
	"love_pod",
	"loveseat",
	"marquee_front",
	"marquee_post",
	"now_showing",
	"palm",
	"pillar",
	"plant",
	"popcorn_cart",
	"poster",
	"projector",
	"projector_retro",
	"queue_belt",
	"railing_brass",
	"railing_glass",
	"recliner",
	"recliner_row",
	"rope_barrier",
	"runner_red",
	"screen",
	"screen_curtain",
	"seat",
	"seat_classic",
	"seat_classic_row",
	"seat_pair",
	"seat_row",
	"seat_row_6",
	"seat_row_8",
	"seat_stadium",
	"seat_stadium_row",
	"side_table",
	"sign_snacks",
	"sign_tickets",
	"snack_bar",
	"snack_candy",
	"snack_diner",
	"snack_neon",
	"sofa",
	"speaker",
	"spotlight",
	"stairs",
	"star_trophy",
	"string_lights",
	"ticket_booth",
	"ticket_glass",
	"ticket_marquee",
	"ticket_neon",
	"ticket_retro",
	"topiary",
	"wall",
	"wall_film",
	"wall_half",
	"wall_panel",
	"wall_poster",
	"wall_poster_small",
	"wall_sconce",
	"wall_short",
	"wet_floor",
	"window_slim",
	"window_wall",
}

local function place(itemId: string, x: number, z: number, placedId: number): BuildGrid.Placement
	return { placedId = placedId, itemId = itemId, x = x, z = z, rotation = 0 }
end

local function ids(entries: { any }): { number }
	local list = {}
	for _, entry in entries do
		table.insert(list, entry.placedId)
	end
	return list
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Saved items an update no longer allows (D-076)", function()
		it("are listed by sanitize, and only they: junk is not", function()
			local saved: { any } = {
				place("box", 20, 4, 1),
				"junk",
				place("box", 4, 4, 2), -- on land the player doesn't own
				place("ghost", 30, 4, 3), -- an item the catalog no longer has
				place("counter", 30, 20, 4),
				place("counter", 40, 20, 5), -- only 1 allowed
			}
			local clean, _, dropped = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
			expect(ids(clean)).toEqual({ 1, 4 })
			expect(ids(dropped)).toEqual({ 2, 3, 5 })
		end)

		it("past the cinema's item cap are listed too", function()
			local saved = { place("box", 20, 4, 1), place("box", 24, 4, 2), place("box", 28, 4, 3) }
			local clean, _, dropped = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 2)
			expect(#clean).toBe(2)
			expect(ids(dropped)).toEqual({ 3 })
		end)

		it(
			"are none for a new save, a missing layout or junk only, so the starter cinema still comes",
			function()
				for _, saved: any in { {}, nil, { "junk", 5, { x = 1 } } } do
					local clean, _, dropped = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
					expect(#clean).toBe(0)
					expect(#dropped).toBe(0)
				end
			end
		)

		it("give back what each cost", function()
			local dropped = { place("box", 4, 4, 1), place("row", 4, 8, 2), place("carpet", 4, 12, 3) }
			expect(BuildGrid.dropRefund(CATALOG, {}, dropped)).toBe(10 + 100 + 5)
		end)

		it("give back nothing for a starter piece or an item the catalog no longer has", function()
			local gift: any = place("row", 4, 8, 1)
			gift.gift = true
			expect(BuildGrid.dropRefund(CATALOG, {}, { gift, place("ghost", 4, 4, 2) })).toBe(0)
		end)

		it("give back an item taken out of the catalog at the price kept for it", function()
			local retired = { ghost = 750, junkPrice = -5 }
			local dropped = { place("ghost", 4, 4, 1), place("ghost", 4, 8, 2), place("junkPrice", 4, 12, 3) }
			expect(BuildGrid.dropRefund(CATALOG, {}, dropped, retired)).toBe(750 + 750)
			local gift: any = place("ghost", 4, 4, 4)
			gift.gift = true
			expect(BuildGrid.dropRefund(CATALOG, {}, { gift }, retired)).toBe(0)
		end)

		it("give back the dearest of an item whose price rises with each one", function()
			-- Screens cost 0, 500, then 900. One is kept, two are left out:
			-- they were the 2nd and the 3rd bought.
			local kept = { place("screen", 20, 4, 1) }
			local dropped = { place("screen", 4, 4, 2), place("screen", 4, 12, 3) }
			expect(BuildGrid.dropRefund(CATALOG, kept, dropped)).toBe(500 + 900)
			-- None kept: the first one was free.
			expect(BuildGrid.dropRefund(CATALOG, {}, { place("screen", 4, 4, 2) })).toBe(0)
		end)

		it("pay out the same as a sale at full price would, for a single item", function()
			local kept = { place("screen", 20, 4, 1), place("screen", 20, 12, 2) }
			local gone = place("screen", 4, 4, 3)
			local layout = table.clone(kept)
			table.insert(layout, gone)
			expect(BuildGrid.dropRefund(CATALOG, kept, { gone })).toBe(
				BuildGrid.sellRefund(CATALOG, layout, gone, 1)
			)
		end)
	end)

	describe("Build items taken out of the catalog (D-076)", function()
		it("every item id shipped so far still has a price", function()
			local missing = {}
			for _, id in SHIPPED_ITEM_IDS do
				if BuildCatalog.byId[id] == nil and BuildCatalog.retiredPrices[id] == nil then
					table.insert(missing, id)
				end
			end
			-- An id listed here was deleted or renamed: saves still hold it.
			-- Put it in BuildCatalog.retiredPrices with what it cost.
			expect(missing).toEqual({})
		end)

		it("keeps no retired price for an item still in the catalog, and none below $1", function()
			for id, price in BuildCatalog.retiredPrices do
				expect(BuildCatalog.byId[id]).toBeNil()
				expect(price >= 1).toBe(true)
			end
		end)

		it("lists every item the catalog has now", function()
			local listed = {}
			for _, id in SHIPPED_ITEM_IDS do
				listed[id] = true
			end
			local unlisted = {}
			for id in BuildCatalog.byId do
				if not listed[id] then
					table.insert(unlisted, id)
				end
			end
			table.sort(unlisted)
			-- A new item: add its id to SHIPPED_ITEM_IDS at the top of this file.
			expect(unlisted).toEqual({})
		end)
	end)

	describe("Land an update no longer allows (D-076)", function()
		it("counts the bought tiles outside the grid, and nothing else", function()
			local purchased: { any } = {
				"1,1", -- still on the grid
				"5,1", -- off the grid now
				"5,1", -- the same tile again
				"2,1", -- a start tile: owned anyway
				"0,3", -- off the grid now
				"junk",
				7,
			}
			expect(LandGrid.lostTiles(LAND, purchased)).toBe(2)
			expect(LandGrid.sanitize(LAND, purchased)).toEqual({ "1,1" })
		end)

		it("gives back the dearest tiles: each tile costs more than the one before", function()
			-- 1 tile kept, 2 lost: they were the 2nd and the 3rd bought.
			expect(LandGrid.lostTilesRefund(LAND, 1, 2)).toBe(
				LandGrid.nextCost(LAND, 1) + LandGrid.nextCost(LAND, 2)
			)
			expect(LandGrid.lostTilesRefund(LAND, 1, 2)).toBe(750 + 1125)
			expect(LandGrid.lostTilesRefund(LAND, 3, 0)).toBe(0)
		end)

		it("counts floor tiles left out and gives back each one's price", function()
			local saved: { any } = {
				"2,1,1", -- kept
				"4,4,1", -- left out: $1,000
				"9,9,2", -- left out: $2,000
				"9,9,2", -- the same tile again
				"2,1,7", -- left out, but no level 7 to price it by
				"2,1,0", -- the ground is not a floor tile
				"junk",
			}
			local count, cash = LandGrid.lostFloors(saved, { "2,1,1" }, FLOOR_PRICES)
			expect(count).toBe(3)
			expect(cash).toBe(1000 + 2000)
		end)

		it("loses nothing when the save is already clean", function()
			expect(LandGrid.lostTiles(LAND, { "1,1", "4,4" })).toBe(0)
			local count, cash = LandGrid.lostFloors({ "2,1,1" }, { "2,1,1" }, FLOOR_PRICES)
			expect(count).toBe(0)
			expect(cash).toBe(0)
		end)
	end)
end
