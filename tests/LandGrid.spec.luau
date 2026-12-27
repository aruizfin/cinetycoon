--!strict
local TestKit = require("./TestKit")
local LandGrid = require("../src/shared/Logic/LandGrid")

local PARAMS: LandGrid.Params = {
	cols = 4,
	rows = 4,
	tileSize = 32,
	startTiles = {
		{ col = 2, row = 1 },
		{ col = 3, row = 1 },
		{ col = 2, row = 2 },
		{ col = 3, row = 2 },
	},
	prices = { 1000, 1500, 2000 },
}

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("keys", function()
		it("round-trips a tile", function()
			local col, row = LandGrid.parseKey(LandGrid.key(3, 4))
			expect(col).toBe(3)
			expect(row).toBe(4)
		end)
		it("rejects junk", function()
			expect((LandGrid.parseKey("3;4"))).toBeNil()
			expect((LandGrid.parseKey("-1,2"))).toBeNil()
			expect((LandGrid.parseKey("1.5,2"))).toBeNil()
			expect((LandGrid.parseKey(""))).toBeNil()
		end)
	end)

	describe("owned", function()
		it("always includes the start tiles", function()
			local owned = LandGrid.owned(PARAMS, {})
			expect(owned["2,1"]).toBe(true)
			expect(owned["3,2"]).toBe(true)
			expect(owned["1,1"]).toBeNil()
		end)
		it("adds purchased tiles", function()
			expect(LandGrid.owned(PARAMS, { "1,1" })["1,1"]).toBe(true)
		end)
	end)

	describe("sanitize", function()
		it("keeps valid purchases in order", function()
			expect(LandGrid.sanitize(PARAMS, { "1,1", "4,2" })).toEqual({ "1,1", "4,2" })
		end)
		it("drops junk, duplicates, start tiles and tiles off the grid", function()
			local dirty: { any } = { "1,1", "1,1", 42, "2,1", "9,9", "abc", "4,4" }
			expect(LandGrid.sanitize(PARAMS, dirty)).toEqual({ "1,1", "4,4" })
		end)
	end)

	describe("canBuy", function()
		local owned = LandGrid.owned(PARAMS, {})
		it("allows a tile next to your land", function()
			expect((LandGrid.canBuy(PARAMS, owned, 1, 1))).toBe(true)
			expect((LandGrid.canBuy(PARAMS, owned, 2, 3))).toBe(true)
		end)
		it("refuses land you already own", function()
			local ok, reason = LandGrid.canBuy(PARAMS, owned, 2, 1)
			expect(ok).toBe(false)
			expect(reason).toBe("owned")
		end)
		it("refuses a tile that does not touch your land (diagonals do not count)", function()
			expect((LandGrid.canBuy(PARAMS, owned, 1, 3))).toBe(false)
			expect((LandGrid.canBuy(PARAMS, owned, 2, 4))).toBe(false)
		end)
		it("refuses tiles off the grid", function()
			local ok, reason = LandGrid.canBuy(PARAMS, owned, 5, 1)
			expect(ok).toBe(false)
			expect(reason).toBe("outside")
		end)
	end)

	describe("buyable", function()
		it("lists the 6 tiles around the starting square", function()
			local tiles = LandGrid.buyable(PARAMS, LandGrid.owned(PARAMS, {}))
			expect(#tiles).toBe(6)
			expect(tiles[1]).toEqual({ col = 1, row = 1 })
		end)
		it("grows as you buy", function()
			local tiles = LandGrid.buyable(PARAMS, LandGrid.owned(PARAMS, { "2,3" }))
			expect(#tiles).toBe(7) -- 2,3 is now owned; 1,3 and 2,4 became buyable
		end)
		it("is empty when you own everything", function()
			local all: { string } = {}
			for row = 1, 4 do
				for col = 1, 4 do
					table.insert(all, LandGrid.key(col, row))
				end
			end
			expect(#LandGrid.buyable(PARAMS, LandGrid.owned(PARAMS, all))).toBe(0)
		end)
	end)

	describe("nextCost", function()
		it("goes up the price list, one price for each tile bought", function()
			expect(LandGrid.nextCost(PARAMS, 0)).toBe(1000)
			expect(LandGrid.nextCost(PARAMS, 1)).toBe(1500)
			expect(LandGrid.nextCost(PARAMS, 2)).toBe(2000)
		end)
		it("stays at the last price past the end of the list", function()
			expect(LandGrid.nextCost(PARAMS, 9)).toBe(2000)
		end)
	end)

	describe("positions", function()
		it("puts tile centres on a 32-stud grid around the plot centre", function()
			local x, z = LandGrid.tileCenter(PARAMS, 1, 1)
			expect(x).toBe(-48)
			expect(z).toBe(-48)
			x, z = LandGrid.tileCenter(PARAMS, 4, 4)
			expect(x).toBe(48)
			expect(z).toBe(48)
		end)
		it("finds the tile under a position", function()
			local col, row = LandGrid.tileAt(PARAMS, -10, -40)
			expect(col).toBe(2)
			expect(row).toBe(1)
		end)
		it("returns nil off the plot", function()
			expect((LandGrid.tileAt(PARAMS, 70, 0))).toBeNil()
		end)
	end)
end
