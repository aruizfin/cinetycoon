--!strict
-- The words of the photos (D-103): every line fits where it stands, and
-- every creature has its own.
local TestKit = require("./TestKit")
local PhotoWords = require("../src/shared/Logic/PhotoWords")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")

local GOALS: { PhotoWords.Goal } = { "first", "better", "sign", "fun" }
local OUTCOMES: { PhotoWords.Outcome } = { "new", "better", "signed", "same", "worse" }
local VERDICTS: { PhotoWords.Verdict } = { "perfect", "early", "late", "other", "still" }
local NAMES = {
	"Glu Glu Tricheco",
	"Muah Muah Stellina",
	"Ciak Ciak Pellicano",
	"Diamond Stellina",
	"Golden Pellicano",
	"Occhio Occhio Tarsio",
	"Bu Bu Opossum",
	"Mah Mah Volpe",
	"Hop Hop Scoiattolo",
}
local RULES = { silverVisits = 3, goldVisits = 10 }

-- A dash that breaks a line in two reads as an aside; these are for children.
local function plain(line: string): boolean
	return string.find(line, "—", 1, true) == nil and string.find(line, "  ", 1, true) == nil
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function check(ok: boolean, message: string)
		if not ok then
			error(message, 2)
		end
	end

	describe("the photos' words (D-103)", function()
		it("a name is short: its cry, or all of a Mythic's", function()
			expect(PhotoWords.short("Glu Glu Tricheco")).toBe("Glu Glu")
			expect(PhotoWords.short("Ciak Ciak Pellicano")).toBe("Ciak Ciak")
			expect(PhotoWords.short("Golden Pellicano")).toBe("Golden Pellicano")
			expect(PhotoWords.signature("Muah Muah Stellina")).toBe("Muah Muah!")
		end)

		it("the invitation fits its card on a phone", function()
			for _, name in NAMES do
				local line = PhotoWords.invite(name)
				check(#line <= 34, `"{line}" has {#line} letters`)
			end
			for _, goal in GOALS do
				local line = PhotoWords.inviteLine(goal)
				check(#line <= 40 and plain(line), `"{line}" has {#line} letters`)
			end
		end)

		it("while you build it is a small notice: what to do, and whose photo", function()
			expect(PhotoWords.notice("Glu Glu Tricheco")).toBe("Take Glu Glu's photo!")
			for _, name in NAMES do
				local line = PhotoWords.notice(name)
				check(#line <= 30 and plain(line), `"{line}" has {#line} letters`)
			end
		end)

		it("a star that just left is no reproach, and fits a notice on a phone", function()
			for _, name in NAMES do
				local line = PhotoWords.missed(name)
				check(#line <= 53, `"{line}" has {#line} letters`)
				check(plain(line), line)
			end
			expect(PhotoWords.missed("Glu Glu Tricheco")).toBe("Glu Glu had to go. Next time!")
		end)

		it("photos left: one is one", function()
			expect(PhotoWords.left(3)).toBe("3 photos left")
			expect(PhotoWords.left(1)).toBe("1 photo left")
			expect(PhotoWords.left(0)).toBe("No photos left")
		end)

		it("a verdict is short, and only the moment is perfect", function()
			local seen: { [string]: boolean } = {}
			for _, verdict in VERDICTS do
				local line = PhotoWords.verdict(verdict)
				check(#line <= 24, `"{line}" has {#line} letters`)
				check(not seen[line], `"{line}" is said twice`)
				seen[line] = true
			end
			expect(PhotoWords.verdict("perfect")).toBe("Perfect!")
		end)

		it("the card's lines fit, whatever the photo did", function()
			for _, outcome in OUTCOMES do
				for stars = 1, 3 do
					for _, first in { true, false } do
						local title = PhotoWords.title(outcome, stars, first)
						check(#title <= 22, `"{title}" has {#title} letters`)
					end
				end
				for _, stands in { true, false } do
					local line = PhotoWords.outcome(outcome, stands)
					check(#line <= 34 and plain(line), `"{line}" has {#line} letters`)
				end
			end
			expect(PhotoWords.title("new", 1, true)).toBe("Your first photo!")
			expect(PhotoWords.title("new", 2)).toBe("A new photo!")
			expect(PhotoWords.title("new", 3)).toBe("Perfect photo!")
			expect(PhotoWords.title("signed", 3)).toBe("It signed your photo!")
			expect(PhotoWords.outcome("worse", true)).toBe("Your best one stays on the wall.")
			expect(PhotoWords.outcome("new", false)).toBe("Hang it on your Star Wall!")
		end)

		it("the next visit always has something, until all is won", function()
			local function nextOf(stars: number, visits: number, signed: boolean?, rarity: string?): string?
				return PhotoWords.nextTime(
					{ stars = stars, visits = visits, signed = signed },
					rarity or "Legendary",
					RULES
				)
			end
			expect(nextOf(2, 1)).toBe("Next time: catch its big\nmoment for 3 stars!")
			expect(nextOf(3, 1)).toBe("Next time: one more photo\nand it signs.")
			expect(nextOf(3, 2, true)).toBe("3 visits turn its frame silver.")
			expect(nextOf(3, 3, true)).toBe("10 visits turn its frame gold.")
			expect(nextOf(3, 10, true)).toBeNil()
			expect(nextOf(3, 1, true, "Mythic")).toBeNil()
			expect(nextOf(1, 1, nil, "Rare")).toBeNil()
			expect(nextOf(1, 1, nil, "Epic")).toBeNil()
		end)

		it("a frame that turned", function()
			expect(PhotoWords.framed("Glu Glu Tricheco", "silver", 3)).toBe(
				"3 visits! Glu Glu's frame turned silver."
			)
			for _, name in NAMES do
				check(#PhotoWords.framed(name, "silver", 10) <= 53, `{name}'s notice is too long`)
			end
		end)

		it("an empty frame says how to fill it", function()
			expect(PhotoWords.empty(nil, 3)).toBe("Wants a 3-star cinema")
			expect(PhotoWords.empty(nil, nil, 4000)).toBe("1 guest in 4,000")
			expect(PhotoWords.empty(nil)).toBe("Not met yet")
			expect(PhotoWords.empty({ stars = 0, visits = 2 }, 3)).toBe("No photo yet")
		end)

		it("thousands", function()
			expect(PhotoWords.thousands(7)).toBe("7")
			expect(PhotoWords.thousands(400)).toBe("400")
			expect(PhotoWords.thousands(4000)).toBe("4,000")
			expect(PhotoWords.thousands(123456)).toBe("123,456")
			expect(PhotoWords.thousands(1234567)).toBe("1,234,567")
		end)

		it("the plate counts, and cheers at the end", function()
			expect(PhotoWords.plate(4, 9)).toBe("4 of 9 photos")
			expect(PhotoWords.plate(9, 9)).toBe("All 9 photos!")
		end)

		it("what to wait for is one short line", function()
			for species, moment in PhotoMoments.all() do
				check(#moment.wait <= 44, `{species}: "{moment.wait}" has {#moment.wait} letters`)
			end
		end)
	end)
end
