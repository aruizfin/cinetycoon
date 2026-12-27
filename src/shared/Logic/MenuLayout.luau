--!strict
-- MenuLayout: where the cards go in the Upgrades and Staff menus
-- (docs/19-MENUS.md, D-041), in pixels, from the room the menu's body has.
-- Pure and unit tested (tests/MenuLayout.spec.luau), so a phone and a
-- monitor both get cards that fit before anyone opens Studio.
--
-- Upgrades menu, three layouts:
--   * "hero" (wide bodies, a PC): the ticket booth is one tall card on the
--     left under TICKETS (every guest pays it), and the snack menu is a grid
--     of 3 columns on the right under SNACK MENU.
--   * "flat" (narrow bodies, a tablet or a big phone): one grid, the ticket
--     card first, under one header. Cards stay big enough to read and to
--     tap; the body scrolls.
--   * "rows" (short bodies, a phone held sideways): a card would not fit
--     under the header, so each upgrade is a row instead (icon, name, level
--     and numbers, the button on the right), two rows in view at once.
-- Staff menu: one row of cards (or a grid when the body is narrow), or rows
-- on a short body, like Upgrades. Everyone is in view at once where they can
-- be: the header goes before anyone does (D-101).
--
-- Every card is at least MIN_CARD_WIDTH x MIN_CARD_HEIGHT px, so its
-- 44 px button (Theme.MIN_TAP), icon and two lines of text always fit. A
-- row is at least ROW_MIN_HEIGHT px: its 44 px button and three short lines.

local MenuLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }

export type UpgradesMode = "hero" | "flat" | "rows"

export type UpgradesLayout = {
	mode: UpgradesMode,
	ticketsHeader: Rect?, -- "TICKETS" over the hero card (hero mode only)
	snacksHeader: Rect, -- "SNACK MENU", or the one header in flat mode
	ticket: Rect, -- the ticket booth's card
	snacks: { Rect }, -- the snack cards, in menu order
	height: number, -- the content's height (the body scrolls past its own)
}

export type StaffLayout = {
	mode: "cards" | "rows",
	header: Rect?, -- "YOUR TEAM"; nil where the rows need its room
	cards: { Rect },
	height: number,
}

MenuLayout.GAP = 10 -- px between cards
MenuLayout.MIN_CARD_WIDTH = 120
MenuLayout.MIN_CARD_HEIGHT = 168
MenuLayout.MIN_STAFF_HEIGHT = 236 -- a staff card also has a face, a job and what they say
MenuLayout.HERO_WIDTH = 1.2 -- the ticket card's width, in snack cards
MenuLayout.MAX_ASPECT = 1.45 -- a card is at most this many times as tall as wide
MenuLayout.MAX_STAFF_ASPECT = 1.75
MenuLayout.HERO_COLUMNS = 3 -- snack columns beside the hero card
MenuLayout.ROW_GAP = 8 -- px between rows
MenuLayout.ROW_MIN_HEIGHT = 56 -- a row's 44 px button with room round it
MenuLayout.ROW_MAX_HEIGHT = 76
MenuLayout.STAFF_ROW_MIN = 50 -- a staff row may be this low if that shows everyone at once
MenuLayout.STAFF_ROW_GOOD = 64 -- lower than this, the rows are worth more than the header over them

-- The header's height (a title and a line under it) for a body `height` px tall.
function MenuLayout.headerHeight(height: number): number
	return math.floor(math.clamp(height * 0.12, 38, 54))
end

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- A card's height: the rows share the room under the header, within limits.
local function cardHeight(room: number, rows: number, width: number, minimum: number, aspect: number): number
	local share = math.floor((room - (rows - 1) * MenuLayout.GAP) / rows)
	return math.max(minimum, math.min(share, math.floor(width * aspect)))
end

-- `count` rows, the body's full width, under a header `top` px tall with
-- `room` px of the body's height under it: as tall as two rows in view at
-- once allow, within ROW_MIN_HEIGHT and ROW_MAX_HEIGHT. One column even on a
-- wide body: two would leave each row's numbers too little room. Returns
-- the rows and the bottom of the last one.
local function rowRects(width: number, room: number, top: number, count: number): ({ Rect }, number)
	local gap = MenuLayout.ROW_GAP
	local h = math.clamp(math.floor((room - gap) / 2), MenuLayout.ROW_MIN_HEIGHT, MenuLayout.ROW_MAX_HEIGHT)
	local rects: { Rect } = {}
	for index = 1, count do
		table.insert(rects, rect(0, top + (index - 1) * (h + gap), width, h))
	end
	return rects, top + math.max(count, 1) * (h + gap) - gap
end

-- The Upgrades menu for a body `width` x `height` px with `snackCount` snack cards.
function MenuLayout.upgrades(width: number, height: number, snackCount: number): UpgradesLayout
	local gap = MenuLayout.GAP
	local header = MenuLayout.headerHeight(height)
	local room = height - header
	if room < MenuLayout.MIN_CARD_HEIGHT then
		-- Rows: the ticket first, then the snacks.
		local rects, bottom = rowRects(width, room, header, snackCount + 1)
		local ticket = table.remove(rects, 1) :: Rect
		return {
			mode = "rows",
			ticketsHeader = nil,
			snacksHeader = rect(0, 0, width, header),
			ticket = ticket,
			snacks = rects,
			height = bottom,
		}
	end
	local columns = MenuLayout.HERO_COLUMNS
	local heroCard = math.floor((width - columns * gap) / (MenuLayout.HERO_WIDTH + columns))
	if heroCard >= MenuLayout.MIN_CARD_WIDTH then
		local rows = math.max(1, math.ceil(snackCount / columns))
		local h = cardHeight(room, rows, heroCard, MenuLayout.MIN_CARD_HEIGHT, MenuLayout.MAX_ASPECT)
		local heroWidth = width - columns * (heroCard + gap) -- the hero takes what is left
		local snacks: { Rect } = {}
		for index = 1, snackCount do
			local column = (index - 1) % columns
			local row = (index - 1) // columns
			table.insert(
				snacks,
				rect(heroWidth + gap + column * (heroCard + gap), header + row * (h + gap), heroCard, h)
			)
		end
		local gridHeight = rows * h + (rows - 1) * gap
		return {
			mode = "hero",
			ticketsHeader = rect(0, 0, heroWidth, header),
			snacksHeader = rect(heroWidth + gap, 0, width - heroWidth - gap, header),
			ticket = rect(0, header, heroWidth, gridHeight),
			snacks = snacks,
			height = header + gridHeight,
		}
	end
	-- Flat: the ticket card first, then the snacks, as many columns as fit (at most 3).
	local total = snackCount + 1
	local flatColumns = 1
	for tryColumns = 3, 1, -1 do
		if (width - (tryColumns - 1) * gap) / tryColumns >= MenuLayout.MIN_CARD_WIDTH then
			flatColumns = tryColumns
			break
		end
	end
	local w = math.floor((width - (flatColumns - 1) * gap) / flatColumns)
	local rows = math.ceil(total / flatColumns)
	local h = cardHeight(room, rows, w, MenuLayout.MIN_CARD_HEIGHT, MenuLayout.MAX_ASPECT)
	local cells: { Rect } = {}
	for index = 1, total do
		local column = (index - 1) % flatColumns
		local row = (index - 1) // flatColumns
		table.insert(cells, rect(column * (w + gap), header + row * (h + gap), w, h))
	end
	local ticket = table.remove(cells, 1) :: Rect
	return {
		mode = "flat",
		ticketsHeader = nil,
		snacksHeader = rect(0, 0, width, header),
		ticket = ticket,
		snacks = cells,
		height = header + rows * h + (rows - 1) * gap,
	}
end

-- The smallest body height at which the Upgrades menu at `width` shows
-- every card whole, so nothing scrolls; nil when its layout at `height` (the
-- body's height now) is rows (a phone held sideways: rows scroll by design,
-- two whole rows in view). Otherwise it doesn't depend on `height`, so a
-- board grown to it asks for the same again. Kit's panel grows to it where
-- the screen has room (playtest 2026-12-09, finding 9: on a 1530 x 607
-- window two rows of cards at their smallest were 40 px taller than the
-- board, which cut off the ticket card's BUY and the bottom row's ADD).
function MenuLayout.upgradesFit(width: number, height: number, snackCount: number): number?
	if MenuLayout.upgrades(width, height, snackCount).mode == "rows" then
		return nil
	end
	-- From the shortest body a card fits in, under the smallest header. A
	-- taller body only grows the header (a few px), so this settles in a
	-- few steps; the cap is a guard.
	local h = MenuLayout.headerHeight(0) + MenuLayout.MIN_CARD_HEIGHT
	for _ = 1, 32 do
		local need = MenuLayout.upgrades(width, h, snackCount).height
		if need <= h then
			return h
		end
		h = need
	end
	return h
end

-- `count` rows that all fit in a body `height` px tall under `top` px of
-- header, as tall as they can be; nil when they would be too low.
local function allRows(width: number, height: number, top: number, count: number, least: number): StaffLayout?
	local gap = MenuLayout.ROW_GAP
	local h = math.min((height - top - (count - 1) * gap) // count, MenuLayout.ROW_MAX_HEIGHT)
	if h < least then
		return nil
	end
	local rows: { Rect } = {}
	for index = 1, count do
		table.insert(rows, rect(0, top + (index - 1) * (h + gap), width, h))
	end
	return {
		mode = "rows",
		header = if top > 0 then rect(0, 0, width, top) else nil,
		cards = rows,
		height = top + count * (h + gap) - gap,
	}
end

-- The Staff menu for a body `width` x `height` px with `count` staff cards.
-- On a short body (a phone held sideways) they are rows: all in view under
-- the header, or without it, or else two at once and the rest a scroll away.
function MenuLayout.staff(width: number, height: number, count: number): StaffLayout
	local gap = MenuLayout.GAP
	local header = MenuLayout.headerHeight(height)
	if height - header < MenuLayout.MIN_STAFF_HEIGHT then
		local all = allRows(width, height, header, count, MenuLayout.STAFF_ROW_GOOD)
			or allRows(width, height, 0, count, MenuLayout.STAFF_ROW_MIN)
		if all then
			return all
		end
		local rects, bottom = rowRects(width, height - header, header, count)
		return { mode = "rows", header = rect(0, 0, width, header), cards = rects, height = bottom }
	end
	local columns = math.max(1, math.min(count, (width + gap) // (MenuLayout.MIN_CARD_WIDTH + gap)))
	local w = math.floor((width - (columns - 1) * gap) / columns)
	local rows = math.max(1, math.ceil(count / columns))
	local h = cardHeight(height - header, rows, w, MenuLayout.MIN_STAFF_HEIGHT, MenuLayout.MAX_STAFF_ASPECT)
	local cards: { Rect } = {}
	for index = 1, count do
		local column = (index - 1) % columns
		local row = (index - 1) // columns
		table.insert(cards, rect(column * (w + gap), header + row * (h + gap), w, h))
	end
	return {
		mode = "cards",
		header = rect(0, 0, width, header),
		cards = cards,
		height = header + rows * h + (rows - 1) * gap,
	}
end

-- The left rail's button size (px) so `count` buttons and their captions fit
-- in `room` px of height: Theme's 13% of the screen when it fits, smaller
-- when it doesn't (a short PC window with the chat open), never under
-- `minimum` (44 px, the smallest tap) nor over `maximum`. Each button takes
-- its height plus GAP_SHARE of it for the caption and the gap under it.
MenuLayout.RAIL_GAP_SHARE = 0.45

function MenuLayout.railButton(
	room: number,
	count: number,
	wanted: number,
	minimum: number,
	maximum: number
): number
	local perButton = count * (1 + MenuLayout.RAIL_GAP_SHARE) - 0.15 -- the last caption is shorter than a gap
	local fits = math.floor(room / perButton)
	return math.clamp(math.min(wanted, fits), minimum, maximum)
end

-- The volume bar's parts: per pixel of its control's height, the track, and
-- per pixel of the track's, the knob; "100%"'s share of the control's width;
-- and px from the knob to that number's box.
MenuLayout.TRACK_HEIGHT = 0.34
MenuLayout.KNOB = 1.7
MenuLayout.VALUE_SHARE = 0.28
MenuLayout.VALUE_GAP = 6

-- A volume bar in the Settings menu (docs/05-UI.md section 8), in a control
-- `width` x `height` px whose right VALUE_SHARE holds "100%": where its
-- track starts, and how long it is. The knob sits on the track's end at 0%
-- and at 100%, half of it past the end, so the track stops short of both
-- the control's edge and the number by that half (its `outline` too).
function MenuLayout.volumeTrack(width: number, height: number, outline: number): (number, number)
	local half = math.ceil(height * MenuLayout.TRACK_HEIGHT * MenuLayout.KNOB / 2 + outline)
	local number = math.floor(width * (1 - MenuLayout.VALUE_SHARE))
	return half, math.max(1, number - MenuLayout.VALUE_GAP - 2 * half)
end

return MenuLayout
