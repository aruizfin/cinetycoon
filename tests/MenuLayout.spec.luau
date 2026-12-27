--!strict
local TestKit = require("./TestKit")
local MenuLayout = require("../src/shared/Logic/MenuLayout")

type Rect = MenuLayout.Rect

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- Every card (or row) fits the body's width, keeps the smallest size, and no two touch.
local function checkCards(cards: { Rect }, width: number, minWidth: number, minHeight: number)
	for index, card in cards do
		if card.x < 0 or card.x + card.w > width then
			error(`card {index} sticks out: x {card.x} w {card.w} in {width}`)
		end
		if card.w < math.min(minWidth, width) or card.h < minHeight then
			error(`card {index} is too small: {card.w} x {card.h}`)
		end
		for other = index + 1, #cards do
			if overlaps(card, cards[other]) then
				error(`cards {index} and {other} overlap`)
			end
		end
	end
end

local function upgradeCards(layout: MenuLayout.UpgradesLayout): { Rect }
	local cards = table.clone(layout.snacks)
	table.insert(cards, layout.ticket)
	return cards
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("upgrades", function()
		it("puts the ticket card beside a 3-column snack grid on a PC", function()
			-- A 1080p screen: the panel's body is 692 x 452 px.
			local layout = MenuLayout.upgrades(692, 452, 5)
			expect(layout.mode).toBe("hero")
			expect(layout.ticket.x).toBe(0)
			expect(layout.ticket.w).toBe(191)
			expect(layout.ticket.h).toBe(398) -- as tall as both rows of snacks
			expect(layout.snacks[1].x).toBe(201)
			expect(layout.snacks[1].w).toBe(157)
			expect(layout.snacks[3].x + layout.snacks[3].w).toBe(692)
			expect(layout.snacks[4].y).toBe(54 + 194 + 10) -- the second row
			expect(layout.height).toBe(452) -- fits without scrolling
			local tickets = layout.ticketsHeader
			expect(tickets and tickets.w).toBe(191)
			expect(layout.snacksHeader.x).toBe(201)
		end)
		it("makes the ticket card a little wider than a snack card", function()
			local layout = MenuLayout.upgrades(692, 452, 5)
			expect(layout.ticket.w > layout.snacks[1].w).toBe(true)
		end)
		it("stays hero in a short PC window (Studio's 607 px tall one)", function()
			local layout = MenuLayout.upgrades(692, 347, 5)
			expect(layout.mode).toBe("hero")
		end)
		it(
			"goes flat on a narrow, tall enough body: the ticket card first, then the snacks, 3 across",
			function()
				local layout = MenuLayout.upgrades(439, 260, 5)
				expect(layout.mode).toBe("flat")
				expect(layout.ticketsHeader).toBe(nil)
				expect(layout.ticket.x).toBe(0)
				expect(layout.ticket.y).toBe(38)
				expect(layout.ticket.w).toBe(139)
				expect(layout.snacks[1].x).toBe(149)
				expect(layout.snacks[3].y).toBe(38 + 168 + 10) -- the 4th card starts row 2
				expect(layout.height).toBe(38 + 168 * 2 + 10) -- scrolls a little
			end
		)
		it("turns into rows on a phone held sideways, two whole rows in view", function()
			-- iPhone SE sideways: the body is 439 x 173 to 202 px (PR 41's
			-- Studio test measured 173), too short for a 168 px card under
			-- the header.
			for _, height in { 173, 202 } do
				local layout = MenuLayout.upgrades(439, height, 5)
				expect(layout.mode).toBe("rows")
				expect(layout.ticketsHeader).toBe(nil)
				local h = layout.ticket.h
				expect(layout.ticket.x).toBe(0)
				expect(layout.ticket.y).toBe(38)
				expect(layout.ticket.w).toBe(439)
				expect(layout.snacks[1].y).toBe(38 + h + MenuLayout.ROW_GAP)
				expect(38 + 2 * h + MenuLayout.ROW_GAP <= height).toBe(true) -- 2 whole rows show
				expect(layout.height).toBe(38 + 6 * h + 5 * MenuLayout.ROW_GAP)
			end
			expect(MenuLayout.upgrades(439, 173, 5).ticket.h).toBe(63)
			expect(MenuLayout.upgrades(439, 202, 5).ticket.h).toBe(MenuLayout.ROW_MAX_HEIGHT)
		end)
		it("keeps one column of rows on a wide, short body (a short PC window)", function()
			local layout = MenuLayout.upgrades(692, 190, 5)
			expect(layout.mode).toBe("rows")
			expect(layout.ticket.w).toBe(692)
			expect(layout.snacks[1].x).toBe(0)
			expect(layout.snacks[1].y).toBe(38 + 72 + MenuLayout.ROW_GAP)
		end)
		it("uses cards as soon as one fits under the header", function()
			expect(MenuLayout.upgrades(439, 206, 5).mode).toBe("flat") -- 206 - 38 = 168
			expect(MenuLayout.upgrades(439, 205, 5).mode).toBe("rows")
		end)
		it("drops to 2 columns, then 1, before a card gets too narrow to read", function()
			local two = MenuLayout.upgrades(250, 300, 5)
			expect(two.mode).toBe("flat")
			expect(two.ticket.w).toBe(120)
			expect(two.snacks[1].x).toBe(130)
			local one = MenuLayout.upgrades(200, 300, 5)
			expect(one.ticket.w).toBe(200)
			expect(one.snacks[1].x).toBe(0)
			expect(one.snacks[1].y > one.ticket.y).toBe(true)
		end)
		it("never overlaps or squeezes a card, whatever the size", function()
			for width = 160, 1000, 37 do
				for height = 140, 640, 53 do
					for snacks = 1, 8 do
						local layout = MenuLayout.upgrades(width, height, snacks)
						expect(#layout.snacks).toBe(snacks)
						checkCards(
							upgradeCards(layout),
							width,
							MenuLayout.MIN_CARD_WIDTH,
							if layout.mode == "rows"
								then MenuLayout.ROW_MIN_HEIGHT
								else MenuLayout.MIN_CARD_HEIGHT
						)
						local bottom = 0
						for _, card in upgradeCards(layout) do
							bottom = math.max(bottom, card.y + card.h)
						end
						expect(layout.height).toBe(bottom)
					end
				end
			end
		end)
		it("keeps cards from getting much taller than wide", function()
			local layout = MenuLayout.upgrades(692, 2000, 5)
			expect(layout.snacks[1].h).toBe(math.floor(157 * MenuLayout.MAX_ASPECT))
		end)
	end)

	describe("upgradesFit", function()
		it("asks for 46 px more in Studio's 607 px tall window, where the buttons were cut off", function()
			-- Playtest 2026-12-09, finding 9: two rows of 168 px cards and the
			-- header are 387 px in a 347 px body.
			expect(MenuLayout.upgrades(692, 347, 5).height).toBe(387)
			local fit = MenuLayout.upgradesFit(692, 347, 5)
			expect(fit).toBe(393)
			local layout = MenuLayout.upgrades(692, 393, 5)
			expect(layout.mode).toBe("hero")
			expect(layout.height <= 393).toBe(true) -- every card whole: nothing scrolls
			expect(layout.ticket.y + layout.ticket.h <= 393).toBe(true)
		end)
		it("asks for no more than a 1080p screen's body already has", function()
			local fit = MenuLayout.upgradesFit(692, 452, 5)
			expect(fit).toBe(393)
			expect((fit or 0) <= 452).toBe(true)
		end)
		it("leaves rows alone: they scroll by design on a phone held sideways", function()
			expect(MenuLayout.upgradesFit(439, 173, 5)).toBe(nil)
			expect(MenuLayout.upgradesFit(692, 190, 5)).toBe(nil)
		end)
		it("fits a flat grid too", function()
			local fit = MenuLayout.upgradesFit(439, 260, 5)
			expect(fit).toBe(47 + 168 * 2 + 10) -- two rows; the header grows with the body (38 -> 47)
			local height = fit or 0
			local layout = MenuLayout.upgrades(439, height, 5)
			expect(layout.mode).toBe("flat")
			expect(layout.height <= height).toBe(true)
		end)
		it("is settled: the same answer at any card height, and at its own", function()
			-- So a board grown to it (plus a pixel) never asks for more.
			for width = 200, 1000, 61 do
				for snacks = 1, 8 do
					local first = MenuLayout.upgradesFit(width, 206, snacks)
					expect(first ~= nil).toBe(true)
					local fit = first or 0
					expect(MenuLayout.upgrades(width, fit, snacks).height <= fit).toBe(true)
					-- A pixel shorter, cards are cut off (or become rows).
					local shorter = MenuLayout.upgrades(width, fit - 1, snacks)
					expect(shorter.mode == "rows" or shorter.height > fit - 1).toBe(true)
					for height = 206, 640, 47 do
						expect(MenuLayout.upgradesFit(width, height, snacks)).toBe(fit)
					end
					expect(MenuLayout.upgradesFit(width, fit + 1, snacks)).toBe(fit)
				end
			end
		end)
	end)

	describe("staff", function()
		it("puts the 3 staff side by side on a PC", function()
			local layout = MenuLayout.staff(692, 452, 3)
			expect(#layout.cards).toBe(3)
			expect(layout.cards[1].w).toBe(224)
			expect(layout.cards[3].x + layout.cards[3].w).toBe(692)
			expect(layout.cards[1].h).toBe(math.floor(224 * MenuLayout.MAX_STAFF_ASPECT))
			expect(layout.header and layout.header.h).toBe(54)
			expect(layout.height <= 452).toBe(true) -- whole, nothing to scroll
		end)
		it("keeps 3 across on a narrow body with room for a staff card", function()
			local layout = MenuLayout.staff(439, 274, 3)
			expect(layout.mode).toBe("cards")
			expect(layout.cards[1].w).toBe(139)
			expect(layout.cards[1].h).toBe(MenuLayout.MIN_STAFF_HEIGHT)
			expect(layout.height).toBe(38 + MenuLayout.MIN_STAFF_HEIGHT)
		end)
		it("shows all 3 at once as rows on a phone held sideways", function()
			for _, height in { 173, 202, 236 } do -- a small phone's body, a usual one's, a big one's
				local layout = MenuLayout.staff(439, height, 3)
				expect(layout.mode).toBe("rows")
				expect(layout.header).toBeNil() -- its room goes to the people
				expect(layout.cards[1].w).toBe(439)
				expect(layout.cards[1].h >= MenuLayout.STAFF_ROW_MIN).toBe(true)
				expect(layout.height <= height).toBe(true)
			end
		end)
		it("keeps the header over the rows where everyone still fits", function()
			local layout = MenuLayout.staff(439, 250, 3)
			expect(layout.mode).toBe("rows")
			expect(layout.header and layout.header.h).toBe(38)
			expect(layout.cards[1].y).toBe(38)
			expect(layout.cards[1].h >= MenuLayout.STAFF_ROW_GOOD).toBe(true)
			expect(layout.height <= 250).toBe(true)
		end)
		it("shows two rows at once when there are too many people for one screen", function()
			local layout = MenuLayout.staff(439, 202, 7)
			expect(layout.mode).toBe("rows")
			expect(layout.cards[1].h).toBe(MenuLayout.ROW_MAX_HEIGHT)
			expect(38 + 2 * layout.cards[1].h + MenuLayout.ROW_GAP <= 202).toBe(true)
			expect(layout.height).toBe(38 + 7 * 76 + 6 * MenuLayout.ROW_GAP)
		end)
		it("keeps cards in a short PC window", function()
			expect(MenuLayout.staff(692, 347, 3).mode).toBe("cards")
		end)
		it("wraps to a second row when 3 don't fit", function()
			local layout = MenuLayout.staff(250, 300, 3)
			expect(layout.cards[1].w).toBe(120)
			expect(layout.cards[3].x).toBe(0)
			expect(layout.cards[3].y > layout.cards[1].y).toBe(true)
		end)
		it("never overlaps or squeezes a card, whatever the size", function()
			for width = 160, 1000, 41 do
				for height = 140, 640, 59 do
					local layout = MenuLayout.staff(width, height, 3)
					local minHeight = if layout.mode == "rows"
						then MenuLayout.STAFF_ROW_MIN
						else MenuLayout.MIN_STAFF_HEIGHT
					checkCards(layout.cards, width, MenuLayout.MIN_CARD_WIDTH, minHeight)
					local bottom = 0
					for _, card in layout.cards do
						bottom = math.max(bottom, card.y + card.h)
					end
					expect(layout.height).toBe(bottom)
				end
			end
		end)
	end)

	describe("headerHeight", function()
		it("grows with the body, within limits", function()
			expect(MenuLayout.headerHeight(100)).toBe(38)
			expect(MenuLayout.headerHeight(400)).toBe(48)
			expect(MenuLayout.headerHeight(2000)).toBe(54)
		end)
	end)

	describe("railButton", function()
		it("keeps the wanted size when 4 buttons fit", function()
			expect(MenuLayout.railButton(800, 4, 80, 44, 80)).toBe(80)
			expect(MenuLayout.railButton(300, 4, 49, 44, 80)).toBe(49) -- iPhone SE
		end)
		it("shrinks the buttons under an open chat, never below a tap target", function()
			-- A 607 px PC window with the chat open leaves about 316 px.
			expect(MenuLayout.railButton(316, 4, 71, 44, 80)).toBe(55)
			expect(MenuLayout.railButton(150, 4, 71, 44, 80)).toBe(44)
		end)
		it("fits the buttons and their captions in the room it was given", function()
			for room = 260, 900, 17 do
				local size = MenuLayout.railButton(room, 4, 80, 44, 80)
				local used = 4 * size + 3 * size * MenuLayout.RAIL_GAP_SHARE + size * 0.3
				if size > 44 and used > room then
					error(`{size} px buttons need {used} px of {room}`)
				end
			end
		end)
	end)

	describe("volumeTrack", function()
		local OUTLINE = 2.5
		-- The knob's reach past the track's end.
		local function reach(height: number): number
			return height * MenuLayout.TRACK_HEIGHT * MenuLayout.KNOB / 2 + OUTLINE
		end
		it("keeps the knob clear of the number at 100% and of the edge at 0%", function()
			-- The control on an iPhone 7, an iPad and a PC, and in between.
			for _, size in { { 196, 44 }, { 230, 44 }, { 320, 68 }, { 330, 64 }, { 420, 72 } } do
				local width, height = size[1], size[2]
				local left, track = MenuLayout.volumeTrack(width, height, OUTLINE)
				expect(left - reach(height) >= 0).toBe(true)
				local number = width * (1 - MenuLayout.VALUE_SHARE)
				expect(left + track + reach(height) <= number - 4).toBe(true)
			end
		end)
		it("stays long enough to drag in steps of 10% on the smallest phone", function()
			local _, track = MenuLayout.volumeTrack(196, 44, OUTLINE)
			expect(track >= 90).toBe(true)
		end)
		it("never gets a length below 1 while the screen has no size yet", function()
			local _, track = MenuLayout.volumeTrack(0, 0, OUTLINE)
			expect(track).toBe(1)
		end)
	end)
end
