--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local HoldToBuy = require("../src/shared/Logic/HoldToBuy")

-- The server's limit on RequestUpgrade (Systems/Upgrades: RateLimiter.new(x)).
local function serverLimit(): number
	local source = fs.readFile("src/server/Systems/Upgrades.luau")
	local value = string.match(source, "local limiter = RateLimiter%.new%(([%d%.]+)%)")
	assert(value, "the RequestUpgrade limiter was not found in Upgrades.luau")
	return assert(tonumber(value), value)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("gap", function()
		it("starts slow, then holds a steady pace", function()
			expect(HoldToBuy.gap(1)).toBe(0.4)
			expect(HoldToBuy.gap(2)).toBe(0.35)
			expect(HoldToBuy.gap(3)).toBe(0.3)
			expect(HoldToBuy.gap(4)).toBe(HoldToBuy.MIN_GAP)
			expect(HoldToBuy.gap(40)).toBe(HoldToBuy.MIN_GAP)
		end)

		it("never asks faster than the server allows", function()
			local limit = serverLimit()
			for count = 1, 20 do
				expect(HoldToBuy.gap(count) >= limit).toBe(true)
			end
		end)

		it("never speeds back up", function()
			for count = 1, 10 do
				expect(HoldToBuy.gap(count + 1) <= HoldToBuy.gap(count)).toBe(true)
			end
		end)
	end)

	describe("first delay", function()
		it("leaves a tap as one buy", function()
			-- A quick tap lasts about 0.1 s, a slow one 0.25 s.
			expect(HoldToBuy.FIRST_DELAY >= 0.35).toBe(true)
			expect(HoldToBuy.FIRST_DELAY <= 0.6).toBe(true)
		end)
	end)

	describe("slop", function()
		it("lets a finger wobble but not scroll", function()
			-- Roblox starts scrolling a list after a few px of drag.
			expect(HoldToBuy.SLOP >= 6).toBe(true)
			expect(HoldToBuy.SLOP <= 20).toBe(true)
		end)
	end)

	describe("canRepeat", function()
		it("buys again while you can afford a next level and the menu is open", function()
			expect(HoldToBuy.canRepeat(true, false, true)).toBe(true)
		end)
		it("stops when the next level costs more than your cash", function()
			expect(HoldToBuy.canRepeat(false, false, true)).toBe(false)
		end)
		it("stops at MAX", function()
			expect(HoldToBuy.canRepeat(true, true, true)).toBe(false)
		end)
		it("stops when the menu closes", function()
			expect(HoldToBuy.canRepeat(true, false, false)).toBe(false)
		end)
	end)

	describe("inside", function()
		-- A BUY button 156 x 44 px with its top left corner at (434, 469).
		local left, top, width, height = 434, 469, 156, 44

		it("keeps buying while the mouse is on the button, edges included", function()
			expect(HoldToBuy.inside(512, 491, left, top, width, height)).toBe(true)
			expect(HoldToBuy.inside(left, top, left, top, width, height)).toBe(true)
			expect(HoldToBuy.inside(left + width, top + height, left, top, width, height)).toBe(true)
		end)

		it("stops once the mouse slides off it, any side", function()
			expect(HoldToBuy.inside(640, 360, left, top, width, height)).toBe(false) -- PR 47's test: 180 px away
			expect(HoldToBuy.inside(left - 1, 491, left, top, width, height)).toBe(false)
			expect(HoldToBuy.inside(left + width + 1, 491, left, top, width, height)).toBe(false)
			expect(HoldToBuy.inside(512, top - 1, left, top, width, height)).toBe(false)
			expect(HoldToBuy.inside(512, top + height + 1, left, top, width, height)).toBe(false)
		end)
	end)
end
