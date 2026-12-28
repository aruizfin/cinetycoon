--!strict
-- TopRow: where the cash pill, the stars chip and the settings gear go in
-- the strip of Roblox's top bar between Roblox's own buttons, in pixels
-- (docs/05-UI.md section 4.1, docs/33-CINEMA-STARS.md section 6). Pure and
-- unit tested at real phones' strips (tests/TopRow.spec.luau), so nothing
-- in the row covers anything else before anyone opens Studio.
--
--   * A wide strip (a PC, a tablet): the pill in the middle of the screen,
--     right over the goal and everything else that sits there, the chip right
--     of it, the gear at the right end. (Not in the middle of the strip:
--     Roblox's own buttons take 208 px at the left, so that is 104 px off.)
--   * A narrower one (a phone held sideways): the pill moves left, as far
--     as the chip needs to keep its bonus ("⭐3 +15%") clear of the gear.
--   * With the pill at the left end, the pill gives up spare width next, and
--     then the chip gives up its bonus ("⭐3").
--
-- Why: with the pill always in the middle, the chip covered the gear on
-- phones up to 705 px wide (PR 86's Studio test, on Studio's phone sizes).

local TopRow = {}

-- How the chip draws: five stars and the bonus; one star, the count and
-- the bonus; one star and the count (no room for more); or, in build mode,
-- one star, the count and the bar to the next star.
export type Face = "full" | "compact" | "mini" | "meter"

export type Row = {
	pillLeft: number, -- the pill's left edge (its coin sticks out of it)
	pillWidth: number, -- even, so the pill sits on whole pixels from its middle
	pillHeight: number, -- the chip is as tall
	chipLeft: number,
	room: number, -- the chip's, up to the gear
	openRoom: number, -- and in build mode, where the gear hides: up to the strip's end
}

-- The chip's parts and how wide each face is.
export type ChipSizes = {
	pad: number, -- at both ends
	star: number,
	starGap: number,
	count: number,
	inner: number, -- from the stars or the count to the bonus or the bar
	bonus: number,
	full: number,
	compact: number,
	mini: number,
	meterLeast: number, -- a shorter bar says nothing
	meterMost: number,
}

-- Shares of the strip's height, with their limits in px.
local PILL_WIDTH, PILL_WIDTH_MIN, PILL_WIDTH_MAX = 4.2, 130, 320
local PILL_HEIGHT, PILL_HEIGHT_MIN, PILL_HEIGHT_MAX = 0.78, 30, 64
TopRow.GEAR = 0.86
TopRow.GEAR_MIN = 32
TopRow.GEAR_MAX = 80
TopRow.GEAR_MARGIN = 6 -- px from the gear to the strip's right end

-- Per pixel of the pill's height.
local PILL_LEAST = 4 -- the narrowest it goes for the chip's bonus: its longest amounts ("99,999", "999.9K") still fit at full size
local COIN = 0.375 -- how far the coin sticks out of the pill's left end
local TAG = 0.3 -- how far the 2x tag, turned a little, sticks out of its right end

local EDGE = 4 -- px from Roblox's own buttons to the coin
local CHIP_GAP = 10 -- px from the 2x tag to the chip, both outlines in it
local GEAR_GAP = 10 -- px from the chip to the gear, both outlines in it

function TopRow.chipSizes(height: number): ChipSizes
	local pad = math.floor(height * 0.28)
	local star = math.floor(height * 0.74)
	local starGap = math.max(1, math.floor(height * 0.04))
	local count = math.floor(height * 0.5)
	local inner = math.floor(height * 0.14)
	local bonus = math.floor(height * 1.8)
	local mini = pad + star + count + pad
	return {
		pad = pad,
		star = star,
		starGap = starGap,
		count = count,
		inner = inner,
		bonus = bonus,
		full = pad + 5 * star + 4 * starGap + inner + bonus + pad,
		compact = mini + inner + bonus,
		mini = mini,
		meterLeast = mini + math.floor(height * 1.8),
		meterMost = mini + inner + math.floor(height * 3.4),
	}
end

local function even(width: number): number
	return math.floor(width / 2) * 2
end

-- The row on a strip `width` x `height` px. `middle`: where the middle of the
-- screen is, from the strip's left end (the strip's own middle if not given,
-- and never right of that).
function TopRow.place(width: number, height: number, middle: number?): Row
	local pillHeight = math.floor(math.clamp(height * PILL_HEIGHT, PILL_HEIGHT_MIN, PILL_HEIGHT_MAX))
	local pillWidth = even(math.clamp(height * PILL_WIDTH, PILL_WIDTH_MIN, PILL_WIDTH_MAX))
	local sizes = TopRow.chipSizes(pillHeight)
	local gap = math.floor(pillHeight * TAG) + CHIP_GAP
	local gear = math.floor(math.clamp(height * TopRow.GEAR, TopRow.GEAR_MIN, TopRow.GEAR_MAX))
	local free = width - TopRow.GEAR_MARGIN - gear - GEAR_GAP - gap -- the pill's and the chip's
	local leftEnd = math.ceil(pillHeight * COIN) + EDGE

	local centre = math.min(middle or math.huge, width / 2)
	local left = math.floor(math.min(centre - pillWidth / 2, free - sizes.compact - pillWidth))
	if left < leftEnd then
		left = leftEnd
		local forBonus = free - left - sizes.compact -- the pill's width beside a chip with its bonus
		if forBonus >= pillHeight * PILL_LEAST then
			pillWidth = even(math.min(pillWidth, forBonus))
		else
			pillWidth = even(math.clamp(free - left - sizes.mini, PILL_WIDTH_MIN, pillWidth))
		end
	end
	local chipLeft = left + pillWidth + gap
	return {
		pillLeft = left,
		pillWidth = pillWidth,
		pillHeight = pillHeight,
		chipLeft = chipLeft,
		room = free + gap - chipLeft,
		openRoom = width - TopRow.GEAR_MARGIN - chipLeft,
	}
end

-- How the chip draws in `row`, and how wide it is. `building`: build mode
-- is open, where it is the meter if a useful bar fits.
function TopRow.chip(row: Row, building: boolean): (Face, number)
	local sizes = TopRow.chipSizes(row.pillHeight)
	if building then
		if row.openRoom >= sizes.meterLeast then
			return "meter", math.min(row.openRoom, sizes.meterMost)
		end
		return "mini", sizes.mini
	end
	if row.room >= sizes.full then
		return "full", sizes.full
	elseif row.room >= sizes.compact then
		return "compact", sizes.compact
	end
	return "mini", sizes.mini
end

return TopRow
