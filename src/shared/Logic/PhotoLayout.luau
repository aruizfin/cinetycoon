--!strict
-- PhotoLayout: where everything of the star photos goes on a screen (D-103,
-- "Catch it on camera"; docs/38-STAR-PHOTOS.md), in pixels of the screen the
-- game has. [Release]
-- Pure: no Roblox APIs and no requires. Unit tested at phones', tablets' and
-- PCs' sizes (tests/PhotoLayout.spec.luau). Controllers/PhotoController
-- draws it.
--
-- Three screens:
--   * the INVITATION, a card at the bottom while a star waits on its carpet:
--     clear of the thumbstick on the left, and of RUN and JUMP on the right
--   * the CAMERA: the star in the middle and nothing over it; what to wait
--     for and the photos so far on the left, the button under the right
--     thumb
--   * the CARD afterwards: the photo beside its words

local PhotoLayout = {}

export type Box = { x: number, y: number, w: number, h: number }

export type Invite = {
	card: Box,
	-- The rest is measured from the card's top left corner.
	picture: Box,
	title: Box,
	line: Box,
	go: Box,
	close: Box, -- as big as a finger; the X drawn in it is smaller
	time: Box,
	worth: Box, -- a sticker on the picture's corner: what the photo adds
}

export type Camera = {
	shade: Box, -- a dark top edge, for the words on it
	title: Box,
	tip: Box,
	time: Box,
	close: Box,
	frame: Box, -- the viewfinder: the star fits in it
	target: Box, -- "Wait for this"
	left: Box, -- "2 photos left"
	slots: { Box }, -- the photos so far
	snap: Box,
	stars: Box, -- over the picture, right after a photo...
	verdict: Box, -- ...and what it caught
}

export type Card = {
	card: Box,
	-- The rest is measured from the card's top left corner.
	photo: Box, -- it sticks out over the card's edges, at an angle
	title: Box,
	line: Box, -- where the photo goes
	more: Box, -- what the next visit can bring
	first: Box, -- the left button of two
	second: Box, -- the right one
	only: Box, -- one button alone
	worth: Box, -- a sticker on the photo's corner: what it adds
}

PhotoLayout.TAP = 44 -- px: the least a finger needs
PhotoLayout.PAPER = 1.2 -- a photo's paper: its height per pixel of its width

local SHOTS = 3
local PHONE = 500 -- px: a shorter side up to this is a phone's (as in TouchButtons)

local function box(x: number, y: number, w: number, h: number): Box
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

local function between(value: number, least: number, most: number): number
	return math.clamp(value, least, most)
end

-- The space kept to the screen's edges.
local function edge(height: number): number
	return between(height * 0.028, 8, 22)
end

-- A sticker `high` px high over a picture's top left corner, which is at
-- `x`, `y`: `out` of its height sticks out of it.
local function sticker(x: number, y: number, high: number, out: number): Box
	return box(x - high * (out + 0.1), y - high * out, high * 2.6, high)
end

-- `button`: with its button, else just the picture and its words.
function PhotoLayout.invite(width: number, height: number, button: boolean): Invite
	local tap = PhotoLayout.TAP
	local high = between(height * 0.135, 62, 92)
	local pad = high * 0.1
	local inside = high - 2 * pad
	local goHigh = math.max(inside * 0.84, tap)
	local goWide = goHigh * 2.7
	local words = between(width * 0.24, 150, 300)
	local wide = pad + inside + pad * 1.4 + words + pad * 1.6 + (if button then goWide + pad * 2 else 0)
	local invite: Invite = {
		card = box((width - wide) / 2, height - edge(height) - high, wide, high),
		picture = box(pad, pad, inside, inside),
		title = box(pad * 2.4 + inside, pad * 1.1, words, inside * 0.48),
		line = box(pad * 2.4 + inside, pad * 1.1 + inside * 0.5, words, inside * 0.44),
		go = box(wide - pad * 1.6 - goWide, (high - goHigh) / 2, goWide, goHigh),
		-- On the card's corner, past the button: nobody hits it for the other.
		close = box(wide - pad * 1.6 + 1, -tap * 0.55, tap, tap),
		-- The time it still waits: a thin line along the card's bottom.
		time = box(pad * 2.4 + inside, high - pad * 1.05, words, between(high * 0.055, 4, 6)),
		worth = sticker(pad, pad, between(high * 0.29, 19, 27), 0.62),
	}
	-- On a phone that corner is right under RUN, which ends 69 px over the
	-- screen's bottom (Logic/TouchButtons): a thumb on RUN hit the X and sent
	-- the star away. So there the card stays under RUN, and its X is on the
	-- other corner, over the picture.
	if math.min(width, height) <= PHONE then
		invite.card.y = math.floor(height - 6 - high)
		invite.close = box(0, -tap * 0.68, tap, tap)
	end
	return invite
end

function PhotoLayout.camera(width: number, height: number): Camera
	local pad = edge(height)
	local cross = between(height * 0.1, PhotoLayout.TAP, 60)
	local titleHigh = between(height * 0.088, 25, 64)
	local tipHigh = between(height * 0.066, 19, 42)
	local timeHigh = between(height * 0.016, 5, 11)
	local middle = width / 2
	-- The words over the picture keep clear of the X on both sides, so they
	-- sit in the middle of the screen.
	local wide = width - 2 * (pad + cross + pad)
	local tipTop = pad * 0.6 + titleHigh + 1
	local timeTop = tipTop + tipHigh + pad * 0.4
	local timeWide = between(height * 0.55, 140, 380)

	local top = timeTop + timeHigh + pad
	local bottom = height - pad * 1.4
	local tall = bottom - top

	-- The left side: what to wait for on top, the photos so far below it.
	local side = pad * 1.5
	local gap = between(height * 0.012, 5, 10)
	local slotWide = between(math.min(height * 0.15, width * 0.075), 40, 112)
	local slotHigh = slotWide * PhotoLayout.PAPER
	local slotTop = bottom - slotHigh
	local slots: { Box } = {}
	for index = 1, SHOTS do
		table.insert(slots, box(side + (index - 1) * (slotWide + gap), slotTop, slotWide, slotHigh))
	end
	local row = SHOTS * slotWide + (SHOTS - 1) * gap
	local leftHigh = between(height * 0.052, 15, 30)
	local leftTop = slotTop - leftHigh - gap * 0.6
	local room = leftTop - gap - top
	local targetHigh = math.min(between(height * 0.33, 86, 250), room)

	-- The right side: the button, where a thumb already is.
	local snap = between(height * 0.27, 76, 170)
	local snapLeft = width - pad * 2 - snap

	-- The viewfinder: as wide as what the two sides leave, never a strip.
	local reach = math.min(middle - (side + row), snapLeft - middle) - pad
	local frameWide = math.min(2 * reach, tall * 1.45)

	local starsHigh = between(tall * 0.17, 30, 104)
	local verdictHigh = between(tall * 0.15, 27, 86)
	local starsTop = top + tall * 0.6
	return {
		shade = box(0, 0, width, top + pad),
		title = box(middle - wide / 2, pad * 0.6, wide, titleHigh),
		tip = box(middle - wide / 2, tipTop, wide, tipHigh),
		time = box(middle - timeWide / 2, timeTop, timeWide, timeHigh),
		close = box(width - pad - cross, pad, cross, cross),
		frame = box(middle - frameWide / 2, top, frameWide, tall),
		target = box(side, top, targetHigh / PhotoLayout.PAPER, targetHigh),
		left = box(side, leftTop, row, leftHigh),
		slots = slots,
		snap = box(snapLeft, height - pad * 2 - snap, snap, snap),
		stars = box(middle - frameWide / 2, starsTop, frameWide, starsHigh),
		verdict = box(middle - frameWide / 2, starsTop + starsHigh + 1, frameWide, verdictHigh),
	}
end

function PhotoLayout.card(width: number, height: number): Card
	local pad = edge(height)
	local high = between(height * 0.6, 196, 350)
	local wide = math.min(high * 1.95, width - 4 * pad)
	local photoHigh = high * 1.04
	local photoWide = photoHigh / PhotoLayout.PAPER
	local inner = high * 0.07
	local left = photoWide + inner * 1.1
	local words = wide - left - inner * 1.2
	local buttonHigh = math.max(high * 0.21, PhotoLayout.TAP)
	local buttonTop = high - inner - buttonHigh
	local gap = high * 0.035
	local half = (words - gap) / 2
	return {
		card = box((width - wide) / 2, (height - high) / 2, wide, high),
		photo = box(inner * 0.15, -high * 0.02, photoWide, photoHigh),
		title = box(left, inner * 1.1, words, high * 0.17),
		line = box(left, inner * 1.1 + high * 0.185, words, high * 0.17),
		more = box(left, inner * 1.1 + high * 0.375, words, high * 0.17),
		first = box(left, buttonTop, half, buttonHigh),
		second = box(left + half + gap, buttonTop, half, buttonHigh),
		only = box(left, buttonTop, words, buttonHigh),
		worth = sticker(inner * 0.15, high * 0.03, between(high * 0.135, 27, 46), 0.3),
	}
end

-- THE LENS -------------------------------------------------------------------

export type Lens = {
	fov: number, -- degrees, up and down
	pitch: number, -- radians: how far the camera looks over the star's middle
}

local FILL = 0.84 -- how much of the viewfinder's height the star takes
local MOST_FOV = 70

-- The lens for a star `tall` studs high, `far` studs away, that has to stand
-- in the middle of `frame` on a screen `height` px high.
function PhotoLayout.lens(tall: number, far: number, frame: Box, height: number): Lens
	local share = frame.h * FILL / math.max(height, 1) -- of the screen's height
	local half = tall / 2 / math.max(share, 0.1) / math.max(far, 1)
	local fov = math.min(2 * math.deg(math.atan(half)), MOST_FOV)
	-- The viewfinder's middle is under the screen's: look a little higher.
	local under = (frame.y + frame.h / 2) / math.max(height, 1) - 0.5
	return {
		fov = fov,
		pitch = math.atan(2 * under * math.tan(math.rad(fov / 2))),
	}
end

return PhotoLayout
