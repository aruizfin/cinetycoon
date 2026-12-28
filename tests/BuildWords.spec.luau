--!strict
-- What build mode says when something can't be done (Logic/BuildWords), from
-- the real catalog: a sentence for every reason code the server answers
-- with, and the details in the ones that have them.
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildWords = require("../src/shared/Logic/BuildWords")

local REASONS: { [string]: string } = BuildWords.REASONS :: any

-- The facts about `itemId` as BuildController gathers them, in a cinema of
-- `items` things on `ownedTiles` tiles that has `count` of its kind.
local function factsOf(itemId: string?, count: number, ownedTiles: number, items: number): BuildWords.Facts
	local def = if itemId then BuildCatalog.byId[itemId] else nil
	local base = if def and def.styleOf then BuildCatalog.byId[def.styleOf] else nil
	return {
		def = def,
		kindName = if base then base.name else nil,
		count = count,
		ownedTiles = ownedTiles,
		items = items,
		maxItems = BuildCatalog.settings.maxItems,
		swaps = itemId ~= nil and BuildCatalog.tools.swap[itemId] == true,
		perScreen = 24,
		fitsSign = false,
	}
end

-- A wall piece `width` cells wide that swaps in for others.
local function swapPiece(width: number): string
	for _, def in BuildCatalog.items do
		if BuildCatalog.tools.swap[def.id] and def.width == width and def.styleOf == nil then
			return def.id
		end
	end
	error(`no wall piece {width} wide`)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the sentences for the reason codes", function()
		it("there is one for every code the server can answer with", function()
			for code in BuildCatalog.Reasons do
				local text = REASONS[code]
				expect(type(text) == "string" and #text > 0).toBe(true)
			end
		end)

		it("each fits the status line: a sentence of 90 letters at most, never a code", function()
			for code, text in REASONS do
				expect(#text <= 90).toBe(true)
				expect(string.find(text, code, 1, true) == nil or code == "Invalid").toBe(true)
				expect(string.match(text, "[%.!]$") ~= nil).toBe(true)
			end
		end)

		it("a code nobody knows, or none, says to try again", function()
			local facts = factsOf("plant", 0, 4, 10)
			expect(BuildWords.explain("NoSuchCode", facts)).toBe(REASONS.Invalid)
			expect(BuildWords.explain(nil, facts)).toBe(REASONS.Invalid)
		end)

		it("a plain code says its own sentence, with an item or without", function()
			for _, code in { "Overlap", "TooExpensive", "BlocksLane", "NeedsPass", "HoldsUp", "FloorNotLaid" } do
				expect(BuildWords.explain(code, factsOf("plant", 0, 4, 10))).toBe(REASONS[code])
				expect(BuildWords.explain(code, factsOf(nil, 0, 4, 10))).toBe(REASONS[code])
			end
		end)
	end)

	describe("the details that help", function()
		it("a full cinema: says so, and what a wall piece can still take the place of", function()
			local most = BuildCatalog.settings.maxItems
			local full = `Your cinema holds at most {most} things.`
			expect(BuildWords.explain("LimitReached", factsOf("plant", 3, 4, most))).toBe(full)
			expect(BuildWords.explain("LimitReached", factsOf(nil, 0, 4, most))).toBe(full)
			expect(BuildWords.explain("LimitReached", factsOf(swapPiece(4), 3, 4, most))).toBe(
				`{full} Aim at a wall to swap this in.`
			)
			expect(BuildWords.explain("LimitReached", factsOf(swapPiece(2), 3, 4, most))).toBe(
				`{full} Aim at a short wall to swap this in.`
			)
		end)

		it("a counter's other style: aim at the counter you have", function()
			local style: string? = nil
			for _, def in BuildCatalog.items do
				if def.styleOf == "ticket_booth" and def.id ~= "ticket_booth" then
					style = def.id
				end
			end
			assert(style, "no other ticket booth")
			local name = BuildCatalog.byId[style].name
			expect(BuildWords.explain("LimitReached", factsOf(style, 1, 4, 10))).toBe(
				`Aim at your ticket booth to swap in the {name}.`
			)
			expect(BuildWords.limit(factsOf(style, 1, 4, 10))).toBe(
				`You have the {name}. Tap another style to swap it in, or tap yours to move it.`
			)
		end)

		it("another screen: how much land it needs, and the tile to buy once one is marked", function()
			expect(BuildWords.explain("NeedsMoreLand", factsOf("screen", 3, 10, 90))).toBe(
				"Own 14 land tiles to add Cinema Screen #4 (you own 10)."
			)
			local near = factsOf("screen", 1, 5, 40)
			expect(BuildWords.explain("NeedsMoreLand", near)).toBe(
				"Own 6 land tiles to add Cinema Screen #2 (you own 5)."
			)
			near.fitsSign = true
			expect(BuildWords.explain("NeedsMoreLand", near)).toBe(
				'Buy the land tile marked "Fits a screen" to add Cinema Screen #2.'
			)
		end)

		it("the last screen can't be sold, a counter never", function()
			expect(BuildWords.explain("NotSellable", factsOf("screen", 1, 4, 10))).toBe(
				"Your cinema needs at least one screen. You can move it, not sell it."
			)
			expect(BuildWords.explain("NotSellable", factsOf("ticket_booth", 1, 4, 10))).toBe(
				REASONS.NotSellable
			)
		end)

		it("seats past what the screens show to: add a screen", function()
			expect(BuildWords.limit(factsOf("seat_row", 6, 4, 30))).toBe(
				"Each screen seats 24. Add a screen for more seats."
			)
		end)

		it("an award still to be won names its goal (D-093), one on show says so", function()
			local facts = factsOf("award_pellicano", 0, 16, 90)
			facts.goalNumber, facts.goalText = 40, "Open a 4th screen"
			expect(BuildWords.explain("NeedsGoal", facts)).toBe(
				"Goal 40 wins The Pellicano: Open a 4th screen."
			)
			local won = factsOf("award_pellicano", 1, 16, 90)
			expect(BuildWords.explain("NeedsGoal", won)).toBe(REASONS.NeedsGoal)
			expect(BuildWords.limit(won)).toBe("The Pellicano is on show already. Tap it to move it.")
		end)

		it("the Star Wall before the first photo says how to win it (D-103)", function()
			expect(BuildWords.explain("NeedsGoal", factsOf("star_wall", 0, 4, 60))).toBe(
				"Take a photo of a star guest to win your Star Wall."
			)
			expect(BuildWords.limit(factsOf("star_wall", 1, 4, 60))).toBe(
				"Star Wall is on show already. Tap it to move it."
			)
		end)
	end)
end
