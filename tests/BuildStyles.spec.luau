--!strict
-- Styles (D-043, docs/21-CATALOG-EXPANSION.md section 4): the same item in
-- other looks. Every style of an item is one kind: one count, one limit,
-- one spot; any of them swaps in place for another (BuildGrid.kindOf,
-- countKind, canSwap, swapPrice), and the catalog card says SWAP.
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")
local CatalogCards = require("../src/shared/Logic/CatalogCards")

local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local TOOLS = BuildCatalog.tools
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end
local ALL_LAND: { [string]: boolean } = {}
for row = 1, 4 do
	for col = 1, 4 do
		ALL_LAND[`{col},{row}`] = true
	end
end
local MAX = BuildCatalog.settings.maxItems

local function placed(
	placedId: number,
	itemId: string,
	x: number,
	z: number,
	rotation: number
): BuildGrid.Placement
	return { placedId = placedId, itemId = itemId, x = x, z = z, rotation = rotation }
end

local function contextFor(layout: { BuildGrid.Placement }): BuildGrid.Context
	return {
		owned = ALL_LAND,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout),
		reserved = {},
	}
end

-- The two counters where the starter cinema has them, in the given styles.
local function counters(ticketId: string, snackId: string): { BuildGrid.Placement }
	return { placed(1, ticketId, 23, 5, 2), placed(2, snackId, 37, 5, 2) }
end

local function price(itemId: string): number
	return BuildCatalog.byId[itemId].price
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("kinds", function()
		it("puts every style of an item in its kind, and an item without styles in its own", function()
			expect(BuildGrid.kindOf(CATALOG, "ticket_booth")).toBe("ticket_booth")
			expect(BuildGrid.kindOf(CATALOG, "ticket_glass")).toBe("ticket_booth")
			expect(BuildGrid.kindOf(CATALOG, "ticket_retro")).toBe("ticket_booth")
			expect(BuildGrid.kindOf(CATALOG, "snack_diner")).toBe("snack_bar")
			expect(BuildGrid.kindOf(CATALOG, "seat")).toBe("seat")
			expect(BuildGrid.kindOf(CATALOG, "time_machine")).toBe("time_machine")
		end)
		it("counts a kind in any of its styles", function()
			local layout = counters("ticket_glass", "snack_bar")
			expect(BuildGrid.countKind(CATALOG, layout, "ticket_booth")).toBe(1)
			expect(BuildGrid.countKind(CATALOG, layout, "ticket_retro")).toBe(1)
			expect(BuildGrid.countKind(CATALOG, layout, "snack_candy")).toBe(1)
			expect(BuildGrid.count(layout, "ticket_booth")).toBe(0) -- the plain count stays per item
			table.insert(layout, placed(3, "plant", 10, 10, 0))
			expect(BuildGrid.countKind(CATALOG, layout, "plant")).toBe(1)
		end)
	end)

	describe("one counter of each kind (D-027)", function()
		it("has no room for a second ticket counter in another style", function()
			local layout = counters("ticket_booth", "snack_bar")
			local ok, reason = BuildGrid.canAdd(CATALOG, layout, "ticket_glass", 16, MAX)
			expect(ok).toBe(false)
			expect(reason).toBe("LimitReached")
			local fit = BuildGrid.fitMany(
				PARAMS,
				CATALOG,
				contextFor(layout),
				layout,
				{ placed(0, "snack_candy", 10, 40, 0) },
				16,
				MAX,
				100000
			)
			expect(#fit.ok).toBe(0)
			expect(fit.reasons[1]).toBe("LimitReached")
		end)
		it("never sells the one counter, whatever its style", function()
			local layout = counters("ticket_glass", "snack_diner")
			local ok, reason = BuildGrid.canSell(CATALOG, layout, "ticket_glass")
			expect(ok).toBe(false)
			expect(reason).toBe("NotSellable")
			expect(BuildCatalog.byId.ticket_glass.sellable).toBe(false)
		end)
		it("keeps the first counter of a kind in a save and drops another style of it", function()
			local saved = counters("ticket_glass", "snack_bar")
			table.insert(saved, placed(3, "ticket_booth", 10, 40, 0))
			local clean = BuildGrid.sanitize(PARAMS, CATALOG, saved, ALL_LAND, {}, MAX)
			expect(#clean).toBe(2)
			expect(clean[1].itemId).toBe("ticket_glass")
		end)
		it("doesn't bring back a counter that is there in another style", function()
			local layout = counters("ticket_retro", "snack_candy")
			local after = BuildGrid.ensureRequired(
				PARAMS,
				CATALOG,
				layout,
				{ "ticket_booth", "snack_bar", "screen" },
				BuildCatalog.starter,
				ALL_LAND,
				{},
				10
			)
			expect(BuildGrid.countKind(CATALOG, after, "ticket_booth")).toBe(1)
			expect(BuildGrid.countKind(CATALOG, after, "snack_bar")).toBe(1)
			expect(BuildGrid.count(after, "screen")).toBe(1) -- the missing screen still comes back
		end)
		it("brings a missing counter back in its plain style", function()
			local layout = { placed(2, "snack_diner", 37, 5, 2) }
			local after = BuildGrid.ensureRequired(
				PARAMS,
				CATALOG,
				layout,
				{ "ticket_booth", "snack_bar" },
				BuildCatalog.starter,
				ALL_LAND,
				{},
				10
			)
			expect(BuildGrid.count(after, "ticket_booth")).toBe(1)
			expect(BuildGrid.count(after, "snack_diner")).toBe(1)
		end)
	end)

	describe("swapping styles in place", function()
		local booth = placed(1, "ticket_booth", 23, 5, 2)
		it("swaps styles of one kind, never across kinds or into itself", function()
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "ticket_glass")).toBe(true)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "ticket_retro")).toBe(true)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, placed(1, "ticket_glass", 23, 5, 2), "ticket_booth")).toBe(
				true
			)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "ticket_booth")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "snack_bar")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "snack_candy")).toBe(false)
			expect(BuildGrid.canSwap(CATALOG, TOOLS, booth, "seat_pair")).toBe(false) -- same size, no style
		end)
		it("costs the difference both ways, so swapping back gives it all back", function()
			local layout = counters("ticket_booth", "snack_bar")
			expect(BuildGrid.swapPrice(CATALOG, layout, layout[1], "ticket_glass")).toBe(
				price("ticket_glass")
			)
			local glass = counters("ticket_glass", "snack_bar")
			expect(BuildGrid.swapPrice(CATALOG, glass, glass[1], "ticket_retro")).toBe(
				price("ticket_retro") - price("ticket_glass")
			)
			expect(BuildGrid.swapPrice(CATALOG, glass, glass[1], "ticket_booth")).toBe(-price("ticket_glass"))
		end)
		it("still prices wall swaps at both pieces' full prices (D-031)", function()
			local wall = placed(1, "wall", 10, 20, 0)
			expect(BuildGrid.swapPrice(CATALOG, { wall }, wall, "door_exit")).toBe(
				price("door_exit") - price("wall")
			)
			expect(BuildGrid.swapPrice(CATALOG, { wall }, wall, "wall_panel")).toBe(
				price("wall_panel") - price("wall")
			)
		end)
		it("finds the counter under any of its cells for a style", function()
			local layout = counters("ticket_booth", "snack_bar")
			local context = contextFor(layout)
			for _, cell in { { 23, 5 }, { 26, 6 } } do
				local target = BuildGrid.swapTargetAt(
					PARAMS,
					CATALOG,
					TOOLS,
					context,
					layout,
					"ticket_glass",
					cell[1],
					cell[2]
				)
				expect(target and target.placedId).toBe(1)
			end
			-- A snack style never takes the ticket booth's place.
			expect(BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, layout, "snack_candy", 24, 5)).toBeNil()
			-- An item with no styles and no wall swap finds nothing.
			expect(BuildGrid.swapTargetAt(PARAMS, CATALOG, TOOLS, context, layout, "plant", 24, 5)).toBeNil()
		end)
		it("fits a style where its counter stands, line and all", function()
			local layout = counters("ticket_booth", "snack_bar")
			local swapped = placed(9, "ticket_glass", 23, 5, 2)
			expect((BuildGrid.check(PARAMS, CATALOG, contextFor(layout), swapped, 1))).toBe(true)
		end)
		it("undoes a style swap with the money back", function()
			local layout = counters("ticket_glass", "snack_bar")
			layout[1].placedId = 5 -- the swap gave it a new id
			local step: BuildGrid.UndoStep = {
				kind = "swap",
				before = { placed(1, "ticket_booth", 23, 5, 2) },
				after = { layout[1] },
				paid = {},
				cash = price("ticket_glass"),
			}
			local plan = BuildGrid.undoPlan(PARAMS, CATALOG, contextFor(layout), layout, step, MAX)
			expect(plan ~= nil).toBe(true)
			if plan then
				expect(plan.cash).toBe(price("ticket_glass"))
				expect(plan.remove).toEqual({ 5 })
				expect(plan.add[1].itemId).toBe("ticket_booth")
			end
		end)
	end)

	describe("the catalog card of a style", function()
		-- What BuildController's cardFor gathers (16 land tiles unless given).
		local function cardFor(
			layout: { BuildGrid.Placement },
			itemId: string,
			cash: number,
			ownedTiles: number?
		): CatalogCards.Card
			local def = BuildCatalog.byId[itemId]
			local count = BuildGrid.countKind(CATALOG, layout, itemId)
			local _, reason = BuildGrid.canAdd(CATALOG, layout, itemId, ownedTiles or 16, MAX)
			local swapCost: number? = nil
			for _, placement in layout do
				if
					placement.itemId ~= itemId
					and BuildGrid.kindOf(CATALOG, placement.itemId) == def.styleOf
				then
					swapCost = BuildGrid.swapPrice(CATALOG, layout, placement, itemId)
				end
			end
			local styleSwap = if reason == "LimitReached" or reason == "NeedsMoreLand" then swapCost else nil
			local price = BuildGrid.priceFor(def, count)
			if styleSwap ~= nil and count > 0 then
				price = BuildGrid.priceFor(def, count - 1)
			end
			local landNeeded = def.landNeeded
			return CatalogCards.card({
				count = count,
				maxCount = def.maxCount,
				addReason = reason,
				landNeeded = if landNeeded then landNeeded[count + 1] else nil,
				price = price,
				cash = cash,
				styleSwap = styleSwap,
			})
		end
		it("says SWAP with its price when you can pay the difference", function()
			local card = cardFor(counters("ticket_booth", "snack_bar"), "ticket_glass", 5000)
			expect(card.kind).toBe("buy")
			expect(card.badge).toBe("SWAP")
			expect(card.price).toBe(price("ticket_glass"))
			expect(card.swapOnly).toBe(true)
		end)
		it("is red with the cash still missing for the difference", function()
			local card = cardFor(counters("ticket_retro", "snack_bar"), "ticket_glass", 1000)
			expect(card.kind).toBe("expensive")
			expect(card.badge).toBe("SWAP")
			expect(card.short).toBe(price("ticket_glass") - price("ticket_retro") - 1000)
		end)
		it("lets you swap back to the plain style for free (money back)", function()
			local card = cardFor(counters("ticket_glass", "snack_bar"), "ticket_booth", 0)
			expect(card.kind).toBe("buy")
			expect(card.badge).toBe("SWAP")
			expect(card.price).toBe(0)
		end)
		it("shows 1/1 on the style you have", function()
			local card = cardFor(counters("ticket_glass", "snack_bar"), "ticket_glass", 99999)
			expect(card.kind).toBe("limit")
			expect(card.badge).toBe("1/1")
		end)
		-- PR 48's Studio test, finding 1: on the 4 start tiles the Curtain
		-- Screen's card asked for the 6 tiles a 2nd screen needs, though a
		-- swap onto the one screen takes no land (the server allows it).
		it("swaps a Curtain Screen onto your only screen without a 2nd screen's land", function()
			local layout = counters("ticket_booth", "snack_bar")
			table.insert(layout, placed(3, "screen", 30, 50, 0))
			local card = cardFor(layout, "screen_curtain", 5000, 4)
			expect(card.kind).toBe("buy")
			expect(card.badge).toBe("SWAP")
			expect(card.swapOnly).toBe(true)
			-- Its price at the one screen's spot on the ladder: what the swap costs.
			local curtain = BuildCatalog.byId.screen_curtain
			expect(card.price).toBe(BuildGrid.priceFor(curtain, 0))
			expect(BuildGrid.swapPrice(CATALOG, layout, layout[3], "screen_curtain")).toBe(card.price)
		end)
		it("is red when the screen swap costs more than the cash", function()
			local layout = counters("ticket_booth", "snack_bar")
			table.insert(layout, placed(3, "screen", 30, 50, 0))
			local cost = BuildGrid.swapPrice(CATALOG, layout, layout[3], "screen_curtain")
			assert(cost, "the curtain swaps in")
			local card = cardFor(layout, "screen_curtain", cost - 100, 4)
			expect(card.kind).toBe("expensive")
			expect(card.badge).toBe("SWAP")
			expect(card.short).toBe(100)
		end)
		it("swaps the plain screen back for money back, still without the land", function()
			local layout = counters("ticket_booth", "snack_bar")
			table.insert(layout, placed(3, "screen_curtain", 30, 50, 0))
			local card = cardFor(layout, "screen", 0, 4)
			expect(card.kind).toBe("buy")
			expect(card.badge).toBe("SWAP")
			expect(card.price).toBe(0)
		end)
		it("still shows the land a 2nd screen needs on the style you have", function()
			local layout = counters("ticket_booth", "snack_bar")
			table.insert(layout, placed(3, "screen_curtain", 30, 50, 0))
			local needs = BuildCatalog.byId.screen_curtain.landNeeded
			assert(needs, "screens need land")
			local card = cardFor(layout, "screen_curtain", 1e9, 4)
			expect(card.kind).toBe("land")
			expect(card.badge).toBe(`{needs[2]} tiles`)
		end)
	end)
end
