--!strict
local TestKit = require("./TestKit")
local TopRow = require("../src/shared/Logic/TopRow")

-- The strip between Roblox's own buttons on real screens held sideways, in
-- px (measured in Studio on its phone sizes: 208 px of the screen's width
-- go to Roblox's buttons, and the strip is 58 px tall).
local STRIP = 58
local PHONES = {
	{ name = "iPhone 7", width = 458 },
	{ name = "Galaxy A16", width = 477 },
	{ name = "Galaxy A06", width = 497 },
	{ name = "iPhone 6 Plus", width = 527 },
	{ name = "iPhone 14", width = 541 },
	{ name = "iPhone XR", width = 593 },
}
local TABLET = 872 -- iPad 9
local PC = 1322 -- a 1530 px window

-- The gear's left edge, and how far the coin and the 2X tag reach.
local function gearLeft(width: number, height: number): number
	local gear = math.clamp(height * TopRow.GEAR, TopRow.GEAR_MIN, TopRow.GEAR_MAX)
	return width - TopRow.GEAR_MARGIN - gear
end

local function pillRight(row: TopRow.Row): number
	return row.pillLeft + row.pillWidth
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("place", function()
		it("keeps the pill in the middle on a PC, with five stars beside it", function()
			local row = TopRow.place(PC, STRIP)
			expect(row.pillWidth).toBe(242)
			expect(row.pillHeight).toBe(45)
			expect(row.pillLeft).toBe((PC - 242) / 2)
			local face, width = TopRow.chip(row, false)
			expect(face).toBe("full")
			expect(width).toBe(280)
		end)
		it("keeps the pill in the middle on a tablet, with one star, the count and the bonus", function()
			local row = TopRow.place(TABLET, STRIP)
			expect(row.pillLeft).toBe((TABLET - 242) / 2)
			expect((TopRow.chip(row, false))).toBe("compact")
		end)
		it("puts the pill in the middle of the screen, not of the strip", function()
			-- Roblox's buttons take the strip's left 208 px on every screen.
			for _, width in { TABLET, PC, 1800 } do
				local middle = (width + 208) / 2 - 208
				local row = TopRow.place(width, STRIP, middle)
				expect(math.abs(row.pillLeft + row.pillWidth / 2 - middle) <= 1).toBe(true)
				local _, chipWidth = TopRow.chip(row, false)
				expect(row.chipLeft + chipWidth < gearLeft(width, STRIP)).toBe(true)
			end
		end)
		it("has room for the five stars on a tablet that way", function()
			expect((TopRow.chip(TopRow.place(TABLET, STRIP, (TABLET - 208) / 2), false))).toBe("full")
		end)
		it("never puts the pill further right for it", function()
			for width = 300, 2000, 7 do
				local plain = TopRow.place(width, STRIP)
				for _, middle in { -50, 0, width / 4, width / 2, width, 3 * width } do
					local row = TopRow.place(width, STRIP, middle)
					expect(row.pillLeft <= plain.pillLeft).toBe(true)
					expect(row.pillLeft >= 0).toBe(true)
					expect(row.pillWidth <= plain.pillWidth).toBe(true)
				end
			end
		end)
		it("moves the pill left on a phone, only as far as the chip needs", function()
			local row = TopRow.place(541, STRIP) -- iPhone 14
			expect(row.pillWidth).toBe(242)
			expect(row.pillLeft < (541 - 242) / 2).toBe(true)
			expect((TopRow.chip(row, false))).toBe("compact")
			local _, width = TopRow.chip(row, false)
			expect(row.room - width < 1).toBe(true) -- the chip ends right before the gear's gap
		end)
		it("narrows the pill on a small phone, never too far for its longest amount", function()
			local row = TopRow.place(458, STRIP) -- iPhone 7
			expect(row.pillLeft).toBe(21) -- the coin just clear of Roblox's buttons
			expect(row.pillWidth < 242).toBe(true)
			expect(row.pillWidth >= 4 * row.pillHeight).toBe(true)
			expect((TopRow.chip(row, false))).toBe("compact")
		end)
		it("shows the bonus on every phone, and the meter in build mode", function()
			for _, phone in PHONES do
				local row = TopRow.place(phone.width, STRIP)
				local face = TopRow.chip(row, false)
				local building = TopRow.chip(row, true)
				if face ~= "compact" or building ~= "meter" then
					error(`{phone.name}: {face}, {building} in build mode`)
				end
			end
		end)
		it("drops the bonus before the pill gets too narrow for its amount", function()
			local row = TopRow.place(432, STRIP) -- a 640 px wide phone
			expect((TopRow.chip(row, false))).toBe("mini")
			expect(row.pillWidth >= 4 * row.pillHeight).toBe(true)
		end)
		it("covers nothing on any strip the row fits", function()
			for _, height in { 36, 44, 58, 64, 90 } do
				local narrowest: number? = nil
				for width = 200, 2400 do
					local row = TopRow.place(width, height)
					local _, chipWidth = TopRow.chip(row, false)
					local _, building = TopRow.chip(row, true)
					local gear = gearLeft(width, height)
					local fits = row.chipLeft + chipWidth <= gear - 8
					if fits and narrowest == nil then
						narrowest = width
					elseif not fits and narrowest ~= nil then
						error(
							`{width} x {height}: the chip ends {row.chipLeft + chipWidth}, the gear starts {gear}`
						)
					end
					if fits then
						local coin = row.pillLeft - 0.375 * row.pillHeight
						local tag = pillRight(row) + 0.3 * row.pillHeight
						if coin < 0 or tag + 8 > row.chipLeft then
							error(
								`{width} x {height}: coin from {coin}, tag to {tag}, chip from {row.chipLeft}`
							)
						end
						if row.chipLeft + building > width then
							error(`{width} x {height}: in build mode the chip sticks out of the strip`)
						end
						if row.pillLeft + row.pillWidth / 2 > width / 2 then
							error(`{width} x {height}: the pill is right of the middle`)
						end
					end
				end
				if narrowest == nil or narrowest > 420 then
					error(`{height} px tall: it only fits from {narrowest or 0} px`)
				end
			end
		end)
		it("never gives a size below nothing, however small the strip", function()
			for width = 1, 300 do
				local row = TopRow.place(width, STRIP)
				local _, chipWidth = TopRow.chip(row, false)
				if row.pillWidth < 130 or chipWidth <= 0 then
					error(`{width} px: pill {row.pillWidth}, chip {chipWidth}`)
				end
			end
		end)
		it("only grows the chip as the strip grows", function()
			local rank = { mini = 1, compact = 2, full = 3, meter = 4 }
			local last = 0
			for width = 330, 2000 do
				local face = TopRow.chip(TopRow.place(width, STRIP), false)
				if rank[face] < last then
					error(`{width} px: {face} after a wider face`)
				end
				last = rank[face]
			end
			expect(last).toBe(3)
		end)
	end)

	describe("chip", function()
		it("makes the build meter as long as the room allows, up to a limit", function()
			local phone = TopRow.place(458, STRIP)
			local face, width = TopRow.chip(phone, true)
			expect(face).toBe("meter")
			expect(width).toBe(phone.openRoom)
			local pc = TopRow.place(PC, STRIP)
			local _, most = TopRow.chip(pc, true)
			expect(most).toBe(TopRow.chipSizes(45).meterMost)
		end)
		it("falls back to the star and the count where a bar would say nothing", function()
			local row = TopRow.place(PC, STRIP)
			row.openRoom = TopRow.chipSizes(row.pillHeight).meterLeast - 1
			expect((TopRow.chip(row, true))).toBe("mini")
		end)
	end)
end
