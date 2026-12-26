--!strict
-- AwardCard: where the YOU WON AN AWARD! banner and its pieces go
-- (Controllers/AwardController, D-093), in pixels of the screen the game
-- has. Pure and unit tested at phones', tablets' and PCs' sizes
-- (tests/AwardCard.spec.luau), so it covers nothing before anyone opens
-- Studio.
--
-- Two shapes:
--   * TALL, a PC or a tablet: the award over its words, in the middle.
--   * WIDE, a phone held sideways: the award beside its words. The tall one
--     would reach from the goal chip to the bottom edge there, and on a
--     short phone lie over the chip.
--
-- Always below the goal chip, whose cheer (GOAL DONE!) may still be on.

local AwardCard = {}

-- A piece's place, in shares of the banner's width (x, w) and height (y, h),
-- from its top left corner.
export type Box = { x: number, y: number, w: number, h: number }

export type Shape = {
	tall: number, -- the banner's height, in its widths
	cardTop: number, -- the ribbon hangs over the card's top edge
	ribbon: Box,
	view: Box, -- the award in 3D
	glow: number, -- the soft light behind it, across, in the banner's widths
	name: Box,
	line: Box, -- what it is for
	count: Box, -- "3 of 9 awards"
	later: Box,
	place: Box,
}

export type Placed = {
	shape: Shape,
	width: number,
	height: number,
	top: number,
}

AwardCard.TALL = {
	tall = 0.98,
	cardTop = 0.061,
	ribbon = { x = 0.1, y = 0, w = 0.8, h = 0.122 },
	view = { x = 0.06, y = 0.133, w = 0.88, h = 0.418 },
	glow = 0.5,
	name = { x = 0.06, y = 0.561, w = 0.88, h = 0.092 },
	line = { x = 0.06, y = 0.655, w = 0.88, h = 0.061 },
	count = { x = 0.06, y = 0.72, w = 0.88, h = 0.051 },
	later = { x = 0.06, y = 0.798, w = 0.425, h = 0.153 },
	place = { x = 0.515, y = 0.798, w = 0.425, h = 0.153 },
} :: Shape

AwardCard.WIDE = {
	tall = 0.53,
	cardTop = 0.07,
	ribbon = { x = 0.2, y = 0, w = 0.6, h = 0.15 },
	view = { x = 0.03, y = 0.18, w = 0.4, h = 0.76 },
	glow = 0.36,
	name = { x = 0.44, y = 0.19, w = 0.53, h = 0.17 },
	line = { x = 0.44, y = 0.37, w = 0.53, h = 0.11 },
	count = { x = 0.44, y = 0.49, w = 0.53, h = 0.09 },
	later = { x = 0.44, y = 0.66, w = 0.255, h = 0.25 },
	place = { x = 0.715, y = 0.66, w = 0.255, h = 0.25 },
} :: Shape

-- The tall one.
local WIDTH_SHARE = 0.36 -- of the screen's width
local HEIGHT_SHARE = 0.76 -- the most of the screen's height it takes
local TALL_LEAST, TALL_MOST = 300, 420 -- px wide: smaller than this (a phone), the wide one reads better
-- The wide one.
local WIDE_SHARE = 0.68 -- of the screen's height
local WIDE_LEAST, WIDE_MOST = 160, 210 -- px high

-- Where the banner goes on a screen `width` x `height` px whose goal chip
-- ends at `chipEnds` (0: no chip), with `pad` px between things.
function AwardCard.place(width: number, height: number, chipEnds: number, pad: number): Placed
	local free = height - chipEnds - 2 * pad -- from under the chip to the bottom edge
	local shape = AwardCard.TALL
	local wide = math.min(width * WIDTH_SHARE, height * HEIGHT_SHARE / shape.tall, TALL_MOST)
	local tall = wide * shape.tall
	if wide < TALL_LEAST or tall > free then
		shape = AwardCard.WIDE
		tall = math.max(math.min(height * WIDE_SHARE, free, WIDE_MOST), WIDE_LEAST)
		wide = math.min(tall / shape.tall, width - 2 * pad)
		tall = wide * shape.tall
	end
	wide, tall = math.floor(wide), math.floor(tall)
	-- In the middle, unless the chip ends below its top there.
	local top = math.max((height - tall) / 2, chipEnds + pad)
	return {
		shape = shape,
		width = wide,
		height = tall,
		top = math.floor(math.max(math.min(top, height - tall), 0)),
	}
end

-- How far the camera must be from an award `tall` studs high and `across`
-- studs from corner to corner (it turns), for all of it to show in a view
-- `ratio` as wide as it is high, through a lens of `degrees`.
function AwardCard.distance(tall: number, across: number, ratio: number, degrees: number): number
	local most = math.max(tall, across / math.max(ratio, 0.01))
	return most / 2 / math.tan(math.rad(degrees / 2))
end

-- An award's name inside a sentence: "the Golden Nacho", "The Pellicano".
function AwardCard.inWords(name: string): string
	return if string.sub(name, 1, 4) == "The " then name else `the {name}`
end

return AwardCard
