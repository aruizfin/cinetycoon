--!strict
local TestKit = require("./TestKit")
local ShopCards = require("../src/shared/Logic/ShopCards")

type Layout = ShopCards.Layout
type Rect = ShopCards.Rect

local function bottom(rect: Rect): number
	return rect.y + rect.h
end

-- Cards never overlap each other or the small print, and all fit across.
local function checkNoOverlap(layout: Layout, width: number)
	local placed: { Rect } = table.clone(layout.cards)
	table.insert(placed, layout.footer)
	for index, a in placed do
		if a.x < 0 or a.x + a.w > width then
			error(`box {index} sticks out sideways`)
		end
		for other = index + 1, #placed do
			local b = placed[other]
			local apart = a.x + a.w <= b.x or b.x + b.w <= a.x or bottom(a) <= b.y or bottom(b) <= a.y
			if not apart then
				error(`boxes {index} and {other} overlap`)
			end
		end
	end
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("robux", function()
		it("writes a Robux price with commas", function()
			expect(ShopCards.robux(0)).toBe("R$ 0")
			expect(ShopCards.robux(99)).toBe("R$ 99")
			expect(ShopCards.robux(249)).toBe("R$ 249")
			expect(ShopCards.robux(1499)).toBe("R$ 1,499")
			expect(ShopCards.robux(1234567)).toBe("R$ 1,234,567")
		end)
		it("rounds, and never shows a negative price", function()
			expect(ShopCards.robux(99.6)).toBe("R$ 100")
			expect(ShopCards.robux(-5)).toBe("R$ 0")
		end)
	end)

	describe("look", function()
		local priced: ShopCards.Info = { price = 175, forSale = true }

		it("shows OWNED in gold for a pass the player has, whatever else is true", function()
			for _, placeholder in { true, false } do
				for _, buying in { true, false } do
					local look = ShopCards.look(placeholder, true, buying, priced)
					expect(look.state).toBe("owned")
					expect(look.text).toBe("OWNED")
					expect(look.style).toBe("gold")
				end
			end
		end)
		it("shows SOON, greyed, for a pass not on Roblox yet", function()
			local look = ShopCards.look(true, false, false, nil)
			expect(look.state).toBe("soon")
			expect(look.text).toBe("SOON")
			expect(look.style).toBe("disabled")
		end)
		it("shows Roblox's own price for this player (regional prices)", function()
			local look = ShopCards.look(false, false, false, priced)
			expect(look.state).toBe("buy")
			expect(look.text).toBe("R$ 175")
			expect(look.style).toBe("go")
		end)
		it("shows BUY when Roblox can't say the price", function()
			expect(ShopCards.look(false, false, false, nil).text).toBe("BUY")
			expect(ShopCards.look(false, false, false, { forSale = true }).text).toBe("BUY")
		end)
		it("greys the button while the purchase window is open", function()
			local look = ShopCards.look(false, false, true, priced)
			expect(look.state).toBe("buying")
			expect(look.style).toBe("disabled")
		end)
		it("says OFF SALE for a pass Roblox isn't selling", function()
			local look = ShopCards.look(false, false, false, { forSale = false })
			expect(look.state).toBe("offsale")
			expect(look.text).toBe("OFF SALE")
		end)
	end)

	describe("readInfo", function()
		it("reads the price and whether it is for sale", function()
			local info = ShopCards.readInfo({ IsForSale = true, PriceInRobux = 249, Name = "2x Cash" })
			expect(info).toEqual({ price = 249, forSale = true })
		end)
		it("has no price for a pass off sale or priced 0", function()
			expect(ShopCards.readInfo({ IsForSale = false })).toEqual({ forSale = false })
			expect(ShopCards.readInfo({ IsForSale = true, PriceInRobux = 0 })).toEqual({ forSale = true })
			expect(ShopCards.readInfo({ IsForSale = true, PriceInRobux = "249" })).toEqual({ forSale = true })
		end)
		it("refuses answers it can't read", function()
			expect(ShopCards.readInfo(nil)).toBeNil()
			expect(ShopCards.readInfo("249")).toBeNil()
			expect(ShopCards.readInfo({ PriceInRobux = 249 })).toBeNil()
		end)
	end)

	describe("layout", function()
		it("puts the cards side by side as tiles on a PC, centred", function()
			local width, height = 840, 400
			local layout = ShopCards.layout(width, height, 2)
			expect(layout.mode).toBe("tiles")
			expect(#layout.cards).toBe(2)
			local first, second = layout.cards[1], layout.cards[2]
			expect(first.w <= ShopCards.TILE_MAX_WIDTH).toBe(true)
			expect(first.h <= first.w * ShopCards.TILE_ASPECT).toBe(true)
			expect(second.x - (first.x + first.w)).toBe(ShopCards.GAP)
			local left, right = first.x, width - (second.x + second.w)
			expect(math.abs(left - right) <= 1).toBe(true)
			checkNoOverlap(layout, width)
			expect(layout.height <= height).toBe(true)
		end)
		it("keeps 3 tiles on a PC", function()
			local layout = ShopCards.layout(840, 400, 3)
			expect(layout.mode).toBe("tiles")
			checkNoOverlap(layout, 840)
		end)
		it("uses one row per pass on a phone held sideways", function()
			-- The Shop on a 531 x 279 phone: about 475 x 141 inside the padding.
			local width, height = 475, 141
			local layout = ShopCards.layout(width, height, 2)
			expect(layout.mode).toBe("rows")
			for _, card in layout.cards do
				expect(card.w).toBe(width)
				expect(card.h >= ShopCards.ROW_MIN_HEIGHT and card.h <= ShopCards.ROW_MAX_HEIGHT).toBe(true)
			end
			checkNoOverlap(layout, width)
			expect(layout.footer.y >= bottom(layout.cards[2])).toBe(true)
		end)
		it("uses rows when tiles would be too narrow", function()
			local layout = ShopCards.layout(300, 400, 3)
			expect(layout.mode).toBe("rows")
			checkNoOverlap(layout, 300)
		end)
		it("lets rows run past a short body (it scrolls) rather than squash them", function()
			local layout = ShopCards.layout(475, 100, 3)
			for _, card in layout.cards do
				expect(card.h).toBe(ShopCards.ROW_MIN_HEIGHT)
			end
			expect(layout.height > 100).toBe(true)
		end)
		it("still places the small print with no passes", function()
			local layout = ShopCards.layout(840, 400, 0)
			expect(#layout.cards).toBe(0)
			expect(layout.footer.h >= ShopCards.FOOTER_MIN).toBe(true)
		end)
	end)
end
