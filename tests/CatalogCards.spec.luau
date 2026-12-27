--!strict
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local CatalogCards = require("../src/shared/Logic/CatalogCards")

-- The facts BuildController gathers, from the real catalog and rules.
local function factsFor(layout: { BuildGrid.Placement }, itemId: string, ownedTiles: number, cash: number)
	local catalog: BuildGrid.Catalog = {}
	for _, def in BuildCatalog.items do
		catalog[def.id] = def
	end
	local def = BuildCatalog.byId[itemId]
	local count = BuildGrid.count(layout, itemId)
	local _, reason = BuildGrid.canAdd(catalog, layout, itemId, ownedTiles, BuildCatalog.settings.maxItems)
	local landNeeded = def.landNeeded
	return {
		count = count,
		maxCount = def.maxCount,
		addReason = reason,
		landNeeded = if landNeeded then landNeeded[count + 1] else nil,
		price = BuildGrid.priceFor(def, count),
		cash = cash,
	}
end

local function starter(): { BuildGrid.Placement }
	local layout: { BuildGrid.Placement } = {}
	for index, item in BuildCatalog.starter do
		table.insert(layout, {
			placedId = index,
			itemId = item.itemId,
			x = item.x,
			z = item.z,
			rotation = item.rotation,
		})
	end
	return layout
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("CatalogCards", function()
		it("lets you buy what you can afford", function()
			local card = CatalogCards.card(factsFor(starter(), "plant", 4, 1000))
			expect(card.kind).toBe("buy")
			expect(card.price).toBe(BuildCatalog.byId.plant.price)
			expect(card.badge).toBeNil()
		end)

		it("says how much cash is missing", function()
			local price = BuildCatalog.byId.lamp.price
			local card = CatalogCards.card(factsFor(starter(), "lamp", 4, price - 5))
			expect(card.kind).toBe("expensive")
			expect(card.price).toBe(price)
			expect(card.short).toBe(5)
		end)

		it("shows the land a 2nd screen needs", function()
			local screen = BuildCatalog.byId.screen
			local needs = screen.landNeeded
			assert(needs, "screens need land")
			local card = CatalogCards.card(factsFor(starter(), "screen", 4, 1e9))
			expect(card.kind).toBe("land")
			expect(card.badge).toBe(`{needs[2]} tiles`)
			expect(card.price).toBe(BuildGrid.priceFor(screen, 1))
		end)

		it("shows 1/1 for the ticket booth a cinema already has", function()
			local card = CatalogCards.card(factsFor(starter(), "ticket_booth", 4, 1e9))
			expect(card.kind).toBe("limit")
			expect(card.badge).toBe("1/1")
			expect(card.price).toBeNil()
		end)

		it("shows FULL when the screens have no seats left", function()
			-- The starter cinema's screen shows to 24 seats; fill them.
			local layout = starter()
			local seats = BuildGrid.seatCount(
				{ seat = BuildCatalog.byId.seat, seat_row = BuildCatalog.byId.seat_row },
				layout
			)
			for index = seats + 1, 24 do
				table.insert(layout, { placedId = 100 + index, itemId = "seat", x = 0, z = 0, rotation = 0 })
			end
			local card = CatalogCards.card(factsFor(layout, "seat", 4, 1e9))
			expect(card.kind).toBe("limit")
			expect(card.badge).toBe("FULL")
		end)

		it("puts what the rules refuse before what the cash refuses", function()
			-- No cash and no land: the card asks for land, not cash.
			local card = CatalogCards.card(factsFor(starter(), "screen", 4, 0))
			expect(card.kind).toBe("land")
			-- No price left at all is a limit too.
			local none = CatalogCards.card({ count = 3, addReason = nil, price = nil, cash = 0 })
			expect(none.kind).toBe("limit")
			expect(none.badge).toBe("FULL")
		end)

		it("locks an award until its goal is done, whatever else is true (D-093)", function()
			local facts: CatalogCards.Facts = factsFor(starter(), "award_pellicano", 4, 0)
			facts.goal = 40
			local locked = CatalogCards.card(facts)
			expect(locked.kind).toBe("goal")
			expect(locked.badge).toBe("GOAL 40")
			expect(locked.price).toBeNil()
			-- Won: free to place, even with no cash at all.
			facts.goal = nil
			local won = CatalogCards.card(facts)
			expect(won.kind).toBe("buy")
			expect(won.price).toBe(0)
			expect(won.badge).toBeNil()
			-- One to a cinema, like the ticket booth.
			local layout = starter()
			table.insert(layout, { placedId = 99, itemId = "award_pellicano", x = 0, z = 0, rotation = 0 })
			local placed = CatalogCards.card(factsFor(layout, "award_pellicano", 4, 0))
			expect(placed.kind).toBe("limit")
			expect(placed.badge).toBe("1/1")
		end)

		it("locks the Star Wall until the first photo (D-103)", function()
			local facts: CatalogCards.Facts = factsFor(starter(), "star_wall", 4, 0)
			facts.photo = true
			local locked = CatalogCards.card(facts)
			expect(locked.kind).toBe("goal")
			expect(locked.badge).toBe("PHOTO")
			facts.photo = false
			local won = CatalogCards.card(facts)
			expect(won.kind).toBe("buy")
			expect(won.price).toBe(0)
		end)

		it("keeps a wall piece pickable at the cinema's cap, to swap into a wall (D-031)", function()
			-- 200 things: a new wall can't go in, but a doorway can take a
			-- wall's place, so its card says SWAP instead of FULL.
			local layout = starter()
			for index = #layout + 1, BuildCatalog.settings.maxItems do
				table.insert(layout, { placedId = 100 + index, itemId = "plant", x = 0, z = 0, rotation = 0 })
			end
			local facts = factsFor(layout, "doorway", 4, 1e9)
			expect(facts.addReason).toBe("LimitReached")
			local full = CatalogCards.card(facts)
			expect(full.kind).toBe("limit")
			expect(full.badge).toBe("FULL")
			facts.swapOnly = true
			local swap = CatalogCards.card(facts)
			expect(swap.kind).toBe("buy")
			expect(swap.badge).toBe("SWAP")
			expect(swap.price).toBeNil()
			expect(swap.swapOnly).toBe(true)
		end)

		it("lets a style swap past land: a swap takes no new land (D-043)", function()
			local swap = CatalogCards.card({
				count = 1,
				addReason = "NeedsMoreLand",
				landNeeded = 6,
				price = 1500,
				cash = 2000,
				styleSwap = 1500,
			})
			expect(swap.kind).toBe("buy")
			expect(swap.badge).toBe("SWAP")
			expect(swap.price).toBe(1500)
			expect(swap.swapOnly).toBe(true)
			local short = CatalogCards.card({
				count = 1,
				addReason = "NeedsMoreLand",
				landNeeded = 6,
				price = 1500,
				cash = 1000,
				styleSwap = 1500,
			})
			expect(short.kind).toBe("expensive")
			expect(short.short).toBe(500)
			-- No other style placed to swap with: the land card as before.
			local land = CatalogCards.card({
				count = 1,
				addReason = "NeedsMoreLand",
				landNeeded = 6,
				price = 4000,
				cash = 1e9,
			})
			expect(land.kind).toBe("land")
			expect(land.badge).toBe("6 tiles")
		end)

		it("only lets a swap past the cap, not past land or cash", function()
			local land = CatalogCards.card({
				count = 0,
				addReason = "NeedsMoreLand",
				landNeeded = 6,
				price = 100,
				cash = 1e9,
				swapOnly = true,
			})
			expect(land.kind).toBe("land")
			local open =
				CatalogCards.card({ count = 0, addReason = nil, price = 100, cash = 1e9, swapOnly = true })
			expect(open.kind).toBe("buy")
			expect(open.price).toBe(100)
			expect(open.swapOnly).toBeNil()
		end)

		it("carries a decoration's appeal to its ribbon (D-082)", function()
			local facts = factsFor(starter(), "plant", 4, 1000)
			expect(CatalogCards.card(facts).appeal).toBeNil()
			facts.appeal = 10
			local card = CatalogCards.card(facts)
			expect(card.appeal).toBe(10)
			expect(card.kind).toBe("buy")
			facts.appeal = 0
			expect(CatalogCards.card(facts).appeal).toBe(0)
		end)

		it("writes the ribbon: what one more adds, or MAX once it adds nothing", function()
			expect(CatalogCards.appealText(nil)).toBeNil()
			expect(CatalogCards.appealText(15)).toBe("⭐ +15")
			expect(CatalogCards.appealText(0)).toBe("⭐ MAX")
		end)
	end)
end
