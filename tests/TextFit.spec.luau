--!strict
-- How big words can be in a box (Shared/Logic/TextFit, D-104).
local TestKit = require("./TestKit")
local TextFit = require("../src/shared/Logic/TextFit")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("width", function()
		it("is nothing for nothing", function()
			expect(TextFit.width("")).toBe(0)
		end)
		it("adds up the letters", function()
			local both = TextFit.width("Buy") + TextFit.width(" $40")
			expect(math.abs(TextFit.width("Buy $40") - both) < 1e-6).toBe(true)
		end)
		it("knows a wide letter from a narrow one", function()
			expect(TextFit.width("W") > 3 * TextFit.width("i")).toBe(true)
		end)
		it("gives every digit the same room, so a price that changes stays put", function()
			for digit = 1, 9 do
				expect(TextFit.width(tostring(digit))).toBe(TextFit.width("0"))
			end
		end)
		it("counts a letter it doesn't know as a wide one", function()
			expect(TextFit.width("…") >= TextFit.width("O")).toBe(true)
			expect(TextFit.width("é")).toBe(TextFit.width("…")) -- one letter, two bytes
		end)
	end)

	describe("plain", function()
		it("takes the colours' tags out of rich text", function()
			expect(TextFit.plain('$3 » <font color="#249128">$4</font> each')).toBe("$3 » $4 each")
			expect(TextFit.plain("Buy $40")).toBe("Buy $40")
		end)
	end)

	describe("size", function()
		it("is the box's height for short words", function()
			expect(TextFit.size("Buy", 200, 30, 8, 100)).toBe(30)
		end)
		it("never leaves its limits", function()
			expect(TextFit.size("Buy", 200, 30, 8, 24)).toBe(24)
			expect(TextFit.size("A line that has no room at all here", 20, 30, 10, 24)).toBe(10)
			expect(TextFit.size("Buy", 0, 0, 8, 24)).toBe(8)
		end)
		it("fills the width with one line", function()
			local text = "Add $25,000"
			local size = TextFit.size(text, 111, 49, 8, 41)
			expect(size * TextFit.width(text) <= 111).toBe(true)
			expect((size + 1) * TextFit.width(text) > 111).toBe(true)
		end)
		it("breaks into lines where that makes the words bigger", function()
			local text = "Tickets and snacks pay double, offline too."
			local size = TextFit.size(text, 200, 44, 8, 40)
			expect(size).toBe(22) -- two lines in 44 px
			expect(size * TextFit.width(text) > 200).toBe(true) -- which don't fit on one
		end)
		it("never breaks a word to do it", function()
			local size = TextFit.size("Upgrades", 60, 200, 1, 100)
			expect(size * TextFit.width("Upgrades") <= 60).toBe(true)
		end)
		it("keeps the line breaks that are written", function()
			expect(TextFit.size("a\nb", 200, 40, 8, 100)).toBe(20)
		end)
		it("only shrinks as the words get longer", function()
			local last = math.huge
			local price = "Buy $4"
			for _ = 1, 8 do
				local size = TextFit.size(price, 120, 40, 8, 100)
				expect(size <= last).toBe(true)
				last = size
				price ..= "0"
			end
		end)
	end)
end
