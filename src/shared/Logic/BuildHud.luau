--!strict
-- BuildHud: where build mode's buttons and its hint line go, in pixels of
-- the screen the game has (docs/05-UI.md section 5.3). Pure and unit tested
-- at phones', tablets' and PCs' sizes (tests/BuildHud.spec.luau), so none
-- of them covers another before anyone opens Studio.
--
-- A screen has, from the top: UNDO, the turn buttons and DONE in a row at
-- the right (`topBar`); the action bar above the catalog, at the right; the
-- hint line just above the catalog; and the catalog drawer, open or down to
-- its tabs. ▲ the floor ▼ (Ui/FloorSwitch) is at the left.
--
--   * A tall screen (a PC, a tablet): the action bar is one column, up to 4
--     buttons high.
--   * A short one (nearly every phone held sideways): 4 buttons don't fit
--     between DONE and the catalog, so they go in two columns, the main one
--     still at the bottom right. ▲ HEIGHT ▼ lies down in the row above them
--     and ▲ the floor ▼ in the top bar's row, at its left end.
--   * The hint line is in the middle, moved aside (and only then made
--     narrower) by whatever stands in its row.
--
-- Why: with one column everywhere, the top button (CANCEL, COPY, BACK) lay
-- partly under DONE on phones, and the floor switch hid the hint's first
-- word (the phone check of 2026-12-25).

local BuildHud = {}

export type Box = { x0: number, y0: number, x1: number, y1: number }

export type Screen = {
	width: number,
	height: number,
	tap: number, -- a button's height (Theme.tapSize)
	pad: number, -- between things (Theme.PADDING)
}

-- The catalog drawer's top edge, as pixel rows.
export type Drawer = {
	tabs: number, -- down to its tabs
	cards: number, -- open on a tab with chips: the tallest it gets with cards
	body: number, -- open on Paint
	now: number, -- where it is, or where it is sliding to
}

-- The action bar: its columns, and its bottom right corner.
export type Actions = {
	columns: number,
	right: number,
	bottom: number,
}

-- The catalog drawer.
local DRAWER_SHARE = 0.3 -- of the screen's height, open
local MIN_HEIGHT = 144 -- px: on a phone's 340 px of game, room for 44 px tabs and readable cards
local PAINT_MIN_HEIGHT = 168 -- px: the tab strip plus two rows of 44 px chips
local MAX_HEIGHT = 240 -- px: a big monitor does not get huge cards
local TABS_SHARE = 0.3 -- of the drawer's height: the tab strip...
local TABS_MIN, TABS_MAX = 56, 60 -- ...in px: 44 px buttons plus INSET above and below, at least
BuildHud.INSET = 6 -- px inside the drawer
BuildHud.CHIP_ROW = 56 -- px: a row of 44 px chips with INSET above and below, which it grows by

BuildHud.SLOTS = 4 -- the most buttons at once (Selected: COPY, SELL, ROTATE, MOVE)
BuildHud.BUTTON_WIDTH = 2.4 -- a button's width, per pixel of its height
BuildHud.LEAST = 4 -- px: the least between two things where the screen is short

local PAINT_SLOTS = 2 -- BACK and APPLY, with the drawer open on Paint
local TOP_TAPS, TOP_GAPS = 6, 3 -- UNDO (2 wide), turn, turn, DONE (2 wide)
local HINT_WIDTH = 0.6 -- the hint's share of the catalog's width, where it has it
local HINT_LEAST = 14 -- px: one line of small letters

-- The catalog drawer's height and its tab strip's on a screen `height` px
-- tall: with cards, with a row of chips over them, or open on Paint.
function BuildHud.drawerHeight(height: number, open: "cards" | "chips" | "paint"): (number, number)
	local least = if open == "paint" then PAINT_MIN_HEIGHT else MIN_HEIGHT
	local tall = math.clamp(height * DRAWER_SHARE, least, MAX_HEIGHT)
	local strip = math.floor(math.clamp(tall * TABS_SHARE, TABS_MIN, TABS_MAX))
	return tall + (if open == "chips" then BuildHud.CHIP_ROW else 0), strip
end

-- The drawer's top edges, while it shows `open`, or while it is `down` at
-- its tabs.
function BuildHud.drawer(screen: Screen, open: "cards" | "chips" | "paint", down: boolean): Drawer
	local floor = screen.height - screen.pad
	local tall, strip = BuildHud.drawerHeight(screen.height, open)
	local tabs = floor - tall + math.floor(tall - strip) -- whole pixels down from open
	return {
		tabs = tabs,
		cards = floor - (BuildHud.drawerHeight(screen.height, "chips")),
		body = floor - (BuildHud.drawerHeight(screen.height, "paint")),
		now = if down then tabs else floor - tall,
	}
end

-- Where the drawer rests in build mode's mode `mode` (BuildController's
-- Mode). Open while you browse or paint; down to its tabs while you place,
-- move or look at something you built, and all the time a land goal leads
-- you to the price tags (`forLand`): open, it covers them on a phone.
function BuildHud.drawerState(mode: string, forLand: boolean): "open" | "tabs" | "hidden"
	if mode == "Off" then
		return "hidden"
	end
	return if mode == "Paint" or (mode == "Browse" and not forLand) then "open" else "tabs"
end

-- How tall `rows` buttons are, one above the other.
local function stack(screen: Screen, rows: number): number
	return rows * screen.tap + (rows - 1) * screen.pad
end

local function buttonWidth(screen: Screen): number
	return math.floor(screen.tap * BuildHud.BUTTON_WIDTH)
end

-- UNDO, the two turn buttons and DONE, at the top right.
function BuildHud.topBar(screen: Screen): Box
	local right = screen.width - screen.pad
	return {
		x0 = right - TOP_TAPS * screen.tap - TOP_GAPS * screen.pad,
		y0 = screen.pad,
		x1 = right,
		y1 = screen.pad + screen.tap,
	}
end

-- The action bar's columns: one, or two where one doesn't fit between DONE
-- and the catalog with the most buttons it can have there. The same in
-- every state, so a button never changes sides on a screen.
function BuildHud.columns(screen: Screen, drawer: Drawer): number
	local top = BuildHud.topBar(screen).y1 + BuildHud.LEAST
	local function fits(edge: number, rows: number): boolean
		return edge - screen.pad - stack(screen, rows) >= top
	end
	return if fits(drawer.tabs, BuildHud.SLOTS) and fits(drawer.body, PAINT_SLOTS) then 1 else 2
end

-- Where button `index` of `count` goes, in columns from the right and rows
-- from the bottom, both from 0. The last one (the main action) is always at
-- the bottom right, where the thumb is; two columns fill row by row.
function BuildHud.spot(index: number, count: number, columns: number): (number, number)
	local fromLast = count - index
	return fromLast % columns, fromLast // columns
end

-- Where the action bar sits with `count` buttons: just above the catalog,
-- closer to it where the screen is short. One button that still doesn't fit
-- under DONE (FLOOR, with the catalog open on a very short phone) goes in
-- the top bar's row instead, left of UNDO.
function BuildHud.actions(screen: Screen, drawer: Drawer, count: number): Actions
	local columns = BuildHud.columns(screen, drawer)
	local bar = BuildHud.topBar(screen)
	local tall = stack(screen, math.max(1, math.ceil(count / columns)))
	local room = drawer.now - tall - bar.y1 - BuildHud.LEAST -- under it, once it clears the top bar
	if count == 1 and room < BuildHud.LEAST then
		return { columns = columns, right = bar.x0 - screen.pad, bottom = bar.y1 }
	end
	return {
		columns = columns,
		right = screen.width - screen.pad,
		bottom = drawer.now - math.clamp(room, BuildHud.LEAST, screen.pad),
	}
end

-- The box round the action bar's `count` buttons; nil with none.
function BuildHud.actionsBox(screen: Screen, drawer: Drawer, count: number): Box?
	if count < 1 then
		return nil
	end
	local actions = BuildHud.actions(screen, drawer, count)
	local wide = math.min(count, actions.columns)
	return {
		x0 = actions.right - wide * buttonWidth(screen) - (wide - 1) * screen.pad,
		y0 = actions.bottom - stack(screen, math.ceil(count / actions.columns)),
		x1 = actions.right,
		y1 = actions.bottom,
	}
end

-- The rows ▲ HEIGHT ▼ has above the two-column action bar (where the bar is
-- one column, it stands beside it instead): under the top bar, over PLACE's
-- two rows.
function BuildHud.heightBand(screen: Screen, drawer: Drawer): (number, number)
	local bar = BuildHud.topBar(screen)
	return bar.y1 + screen.pad, drawer.now - 2 * screen.pad - stack(screen, 2)
end

-- The hint line's box, `tall` px high where that fits under the top bar:
-- just above the catalog, clear of every box in `boxes` that stands in its
-- rows. In the middle if it can be, else as near to it as they let it.
function BuildHud.hint(screen: Screen, drawer: Drawer, tall: number, boxes: { Box }): Box
	local least = BuildHud.LEAST
	local bottom = drawer.now - least
	local under = BuildHud.topBar(screen).y1 + least
	local top = bottom - math.max(HINT_LEAST, math.min(tall, bottom - under))
	local middle = screen.width / 2
	local low, high = screen.pad, screen.width - screen.pad
	for _, box in boxes do
		if box.y0 < bottom and box.y1 > top then
			if (box.x0 + box.x1) / 2 < middle then
				low = math.max(low, box.x1 + screen.pad)
			else
				high = math.min(high, box.x0 - screen.pad)
			end
		end
	end
	local width = math.floor(math.min((screen.width - 2 * screen.pad) * HINT_WIDTH, high - low))
	local left = math.floor(math.clamp(middle - width / 2, low, math.max(low, high - width)))
	return { x0 = left, y0 = top, x1 = left + width, y1 = bottom }
end

return BuildHud
