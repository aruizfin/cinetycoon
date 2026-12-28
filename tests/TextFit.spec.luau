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

	describe("cover", function()
		-- The sign of a menu on an iPhone 7: its letters from 109 to 129 px.
		it("leaves a card alone that touches no words", function()
			expect(TextFit.cover(69, 32, 109, 129)).toBe(69)
			expect(TextFit.cover(69, 40, 109, 129)).toBe(69)
			expect(TextFit.cover(129, 40, 109, 129)).toBe(129)
		end)
		it("puts one that would cut them right over their middle", function()
			expect(TextFit.cover(69, 46, 109, 129)).toBe(96)
			expect(TextFit.cover(100, 30, 109, 129)).toBe(104)
		end)
		it("then hides all of them", function()
			for usual = 40, 128 do
				for _, tall in { 24, 32, 46, 60 } do
					local top = TextFit.cover(usual, tall, 109, 129)
					local clear = top + tall <= 109 or top >= 129
					local whole = top <= 109 and top + tall >= 129
					-- Lower than their middle allows it only goes down, never up.
					expect(clear or whole or top == usual).toBe(true)
					if usual <= (109 + 129 - tall) / 2 then
						expect(clear or whole).toBe(true)
					end
				end
			end
		end)
		it("never puts a card over what is above its usual place", function()
			expect(TextFit.cover(69, 90, 109, 129)).toBe(74)
			expect(TextFit.cover(69, 120, 109, 129)).toBe(69)
		end)
	end)
	describe("lines", function()
		local full = "Your ticket line is full: guests are walking away! Hire a Cashier in the Staff menu."

		it("puts each sentence on its own line where that takes no more of them", function()
			expect(TextFit.lines(full, TextFit.width(full) * 0.8)).toBe(
				"Your ticket line is full: guests are walking away!\nHire a Cashier in the Staff menu."
			)
			expect(TextFit.lines(full, TextFit.width(full) + 0.01)).toBe(full) -- on one
		end)
		it("never takes more lines than Roblox would", function()
			for _, text in
				{ full, "Tickets and snacks pay double, offline too.", "One. Two. Three is a longer one." }
			do
				for room = TextFit.width("guests are"), TextFit.width(text) + 1, 0.5 do
					local lines = string.split(TextFit.lines(text, room), "\n")
					-- The most lines a box of that height has room for at that size.
					expect(TextFit.size(text, room * 100, #lines * 100, 1, 100)).toBe(100)
					if #lines > 1 then
						expect(TextFit.size(text, room * 100, (#lines - 1) * 100, 1, 100) < 100).toBe(true)
					end
					for _, line in lines do
						expect(TextFit.width(line) <= room + 1e-6).toBe(true)
					end
				end
			end
		end)
		it("leaves no word alone", function()
			local pitch = "Tickets and snacks pay double, offline too."
			expect(TextFit.lines(pitch, TextFit.width(pitch) * 0.93)).toBe(
				"Tickets and snacks pay\ndouble, offline too."
			)
		end)
		it("comes to an end with no room at all, as before a screen is laid out", function()
			expect(TextFit.lines("Hire a Cashier", 0)).toBe("Hire\na\nCashier")
			expect(TextFit.block("Hire a Cashier", 0, 0, 9, 26).size).toBe(9)
			expect(TextFit.block("Hire a Cashier", 8, 8, 9, 26, 0.6, 0.2).size).toBe(9)
		end)
		it("keeps a line break that is written, and what is written twice as wide", function()
			expect(TextFit.lines("Next time: catch its big\nmoment for 3 stars!", 40)).toBe(
				"Next time: catch its big\nmoment for 3 stars!"
			)
			expect(TextFit.lines("Land bought!  x2", 40)).toBe("Land bought!  x2")
			expect(TextFit.lines("", 40)).toBe("")
		end)
	end)

	describe("carry", function()
		it("puts the line breaks into the words, never into a tag", function()
			local rich = 'Sells 16 » <font color="#3A7A2C">21 or 22</font> tickets a minute'
			local plain = TextFit.plain(rich)
			expect(TextFit.carry(rich, plain)).toBe(rich)
			local broken = string.gsub(plain, "21 or 22 ", "21 or\n22\n")
			expect(TextFit.carry(rich, broken)).toBe(
				'Sells 16 » <font color="#3A7A2C">21 or\n22</font>\ntickets a minute'
			)
		end)
		it("leaves words without tags to their lines, and other words alone", function()
			expect(TextFit.carry("a b c", "a\nb c")).toBe("a\nb c")
			expect(TextFit.carry("a <b>b</b> c", "something else")).toBe("a <b>b</b> c")
		end)
	end)

	describe("block", function()
		local opening = "Pick something to build, or tap what you built. Slide two fingers to look around."

		-- What a block promises: its words, in order, in lines that fit.
		local function check(text: string, wide: number, tall: number, least: number, most: number)
			local block = TextFit.block(text, wide, tall, least, most, 0.6, 0.2)
			local lines = string.split(block.text, "\n")
			expect((string.gsub(block.text, "\n", " "))).toBe((string.gsub(text, "\n", " ")))
			expect(block.size >= least and block.size <= most).toBe(true)
			expect(block.tall).toBe(#lines * block.size)
			local widest = 0
			for _, line in lines do
				widest = math.max(widest, TextFit.width(line) * block.size)
			end
			expect(math.abs(widest - block.wide) < 1e-6).toBe(true)
			local fits = block.wide + 1.2 * block.size <= wide + 1e-6
				and block.tall + 0.4 * block.size <= tall + 1e-6
			expect(block.fits).toBe(fits)
			expect(fits or block.size == least).toBe(true)
			return block, lines
		end

		it("writes a short line as big as it may be", function()
			local block, lines = check("Buy this land for $750?", 700, 60, 9, 26)
			expect(block.size).toBe(26)
			expect(#lines).toBe(1)
		end)
		it("ends a line where a sentence does", function()
			local _, lines = check(opening, 390, 44, 9, 26)
			expect(#lines).toBe(2)
			expect(lines[1]).toBe("Pick something to build, or tap what you built.")
			expect(lines[2]).toBe("Slide two fingers to look around.")
		end)
		it("keeps sentences on one line where they fit on it", function()
			local _, lines = check("Keep the walls clear. Try again.", 700, 60, 9, 26)
			expect(#lines).toBe(1)
			local _, three = check("Yes. No. Something longer than those two.", 330, 60, 9, 26)
			expect(three[1]).toBe("Yes. No.")
		end)
		it("leaves no word alone on the last line", function()
			local _, lines = check("Drag it, or tap where it goes, then press Place.", 330, 48, 9, 26)
			expect(#lines).toBe(2)
			expect(TextFit.width(lines[2]) > TextFit.width(lines[1]) / 2).toBe(true)
		end)
		it("writes sentences a little smaller to end a line at one, never on one more line", function()
			local hint = "A guest is waiting! Press Sell ticket at your booth."
			for wide = 240, 300, 5 do -- two lines at 24 px, the guide's card on an iPad
				local block = TextFit.block(hint, wide, 76, 12, 24)
				expect(block.size > 0.8 * 24).toBe(true)
				expect(block.text).toBe("A guest is waiting!\nPress Sell ticket at your booth.")
			end
			-- And in any box it is nearly as big as Roblox would write it.
			for wide = 90, 400, 7 do
				for tall = 20, 100, 10 do
					local block = TextFit.block(hint, wide, tall, 9, 26)
					local biggest = TextFit.size(hint, wide, tall, 9, 26)
					expect(block.size <= biggest).toBe(true)
					expect(block.size >= 0.8 * biggest - 1).toBe(true)
				end
			end
		end)
		it("never takes whole sentences that have no room, however near the size", function()
			for wide = 100, 400, 3 do
				for tall = 14, 60, 2 do
					local fitting =
						TextFit.size("Yes. A guest is waiting at your booth.", wide / 1.3, tall / 1.5, 12, 26)
					local block = check("Yes. A guest is waiting at your booth.", wide, tall, 12, 26)
					if fitting > 12 then
						expect(block.fits).toBe(true)
					end
				end
			end
		end)
		it("breaks a sentence rather than write it tiny", function()
			local long =
				"Yes. Seats have to stand where whoever sits in them can see a whole screen, from every one."
			local block = check(long, 330, 44, 9, 26)
			local whole = TextFit.size("Yes.\n" .. string.sub(long, 6), 330 / 1.2, 44, 1, 26)
			expect(block.size >= whole).toBe(true)
		end)
		it("keeps the line breaks that are written", function()
			local _, lines =
				check("Wood Floor, 12 squares: $240\nThe old floor gives $60 back", 700, 90, 9, 26)
			expect(#lines).toBe(2)
			expect(lines[2]).toBe("The old floor gives $60 back")
		end)
		it("stops at the smallest size, whatever that covers, and says that it has no room", function()
			local block = check(opening, 60, 10, 9, 26)
			expect(block.size).toBe(9)
			expect(block.fits).toBe(false)
			-- Build mode's hint over a full catalog, on a phone 360 px high.
			expect(check("Pick something to build.", 413, 10, 12, 16).fits).toBe(false)
			expect(check("Pick something to build.", 413, 39, 12, 16).fits).toBe(true)
			expect(TextFit.block("Buy", 0, 0, 9, 26).size).toBe(9)
		end)
		it("is empty for no words", function()
			local block = TextFit.block("", 300, 40, 9, 26)
			expect(block.text).toBe("")
			expect(block.wide).toBe(0)
		end)
		it("never breaks inside a number or after a letter with a dot", function()
			local _, lines = check("It is 1.5 studs too high for that wall.", 160, 80, 9, 20)
			for _, line in lines do
				expect(string.find(line, "1%.$") == nil).toBe(true)
			end
		end)
	end)
end
