--!strict
-- Skin: the pieces the interface is dressed in (D-104, docs/14-UI-STYLE.md):
-- keys, tags, cards, frames, the lit sign, the cash ticket. Each is a small
-- object modelled and rendered in Blender (art/hud), and all of them are on
-- one picture. The UI stretches them with Roblox's 9-slice: the ends keep
-- their shape and only a plain strip in the middle grows (Ui/Kit.plate).
--
-- Until the picture is uploaded to Roblox its id below is "", and the UI
-- draws the same shapes in plain colours instead (Ui/Theme.Plates), so
-- nothing breaks before the picture exists or if it fails to load.
--
-- Pure and unit tested (tests/Skin.spec.luau): the numbers match the art's
-- own list (art/hud/skin/index.json), and a piece always fits what it
-- dresses.

local Skin = {}

-- The page, an Image asset of the game's group ("rbxassetid://<id>"), from
-- art/hud/skin/skin.png. A changed page is a new upload with a new id here.
Skin.PAGE = ""
Skin.SIZE = 1024 -- px, each side of the page

export type Piece = {
	rect: { number }, -- x, y, width and height on the page, px
	pad: { number }, -- left, top, right, bottom: the soft shadow round it, px of the page
	slice: { number }?, -- left, top, right, bottom: the ends that never stretch (nil: a picture, never stretched)
}

local function piece(rect: { number }, pad: { number }, slice: { number }?): Piece
	return { rect = rect, pad = pad, slice = slice }
end

-- Every piece, by name. art/hud/skin/index.json says the same.
Skin.PIECES = table.freeze({
	-- Keys: what you press. "_down" is the same key pushed in.
	key_go = piece({ 136, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_go_down = piece({ 264, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_gold = piece({ 392, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_gold_down = piece({ 520, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_stop = piece({ 8, 390, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_stop_down = piece({ 136, 390, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_cream = piece({ 558, 8, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_cream_down = piece({ 686, 8, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_dark = piece({ 814, 8, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_dark_down = piece({ 8, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_off = piece({ 648, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	key_off_down = piece({ 776, 210, 120, 172 }, { 11, 11, 11, 15 }, { 52, 42, 52, 58 }),
	-- Enamel tags: a price, "2x", a short word.
	chip_go = piece({ 772, 570, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	chip_gold = piece({ 876, 570, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	chip_stop = piece({ 112, 686, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	chip_cream = piece({ 564, 570, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	chip_dark = piece({ 668, 570, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	chip_off = piece({ 8, 686, 96, 94 }, { 11, 11, 11, 15 }, { 42, 37, 42, 49 }),
	-- The cash counter, a reward.
	ticket = piece({ 388, 8, 162, 174 }, { 11, 11, 11, 15 }, { 73, 83, 73, 87 }),
	-- A dark plate in a brass rim: the stars, the goal.
	plaque = piece({ 264, 390, 146, 164 }, { 11, 11, 11, 15 }, { 65, 68, 65, 72 }),
	-- Card stock: a menu's rows and cards, notices, the guide.
	card = piece({ 8, 570, 104, 108 }, { 11, 11, 11, 15 }, { 43, 39, 43, 53 }),
	card_gold = piece({ 232, 570, 104, 108 }, { 11, 11, 11, 15 }, { 43, 39, 43, 53 }),
	card_dim = piece({ 120, 570, 104, 108 }, { 11, 11, 11, 15 }, { 43, 39, 43, 53 }),
	-- A menu's red lacquered frame and dark back; the build drawer.
	frame = piece({ 202, 8, 178, 180 }, { 11, 11, 11, 15 }, { 81, 80, 81, 84 }),
	-- The lit letter board over a menu: its title.
	sign = piece({ 8, 8, 186, 194 }, { 11, 11, 11, 15 }, { 85, 93, 85, 97 }),
	-- A measure and what fills it.
	bar = piece({ 216, 686, 92, 74 }, { 0, 0, 0, 0 }, { 38, 36, 38, 36 }),
	fill_go = piece({ 594, 686, 66, 50 }, { 0, 0, 0, 0 }, { 29, 24, 29, 24 }),
	fill_gold = piece({ 668, 686, 66, 50 }, { 0, 0, 0, 0 }, { 29, 24, 29, 24 }),
	-- What a guest asks for, and the bubble's tail ("_no": you don't sell it).
	bubble = piece({ 418, 390, 140, 142 }, { 11, 11, 11, 15 }, { 64, 62, 64, 68 }),
	bubble_no = piece({ 566, 390, 140, 142 }, { 11, 11, 11, 15 }, { 64, 62, 64, 68 }),
	tail = piece({ 316, 686, 65, 62 }, { 0, 0, 0, 0 }),
	tail_no = piece({ 389, 686, 65, 62 }, { 0, 0, 0, 0 }),
	-- Never stretched: the "!" on a rail button, a slider's handle, a dab of
	-- paint (white: tint it), marquee bulbs, a soft light.
	badge = piece({ 344, 570, 105, 106 }, { 7, 7, 7, 9 }),
	knob = piece({ 457, 570, 99, 101 }, { 10, 10, 10, 14 }),
	dab = piece({ 714, 390, 130, 128 }, { 9, 9, 9, 12 }),
	bulb_on = piece({ 528, 686, 58, 58 }, { 0, 0, 0, 0 }),
	bulb_off = piece({ 462, 686, 58, 58 }, { 0, 0, 0, 0 }),
	glow = piece({ 852, 390, 128, 128 }, { 0, 0, 0, 0 }),
} :: { [string]: Piece })

-- How big a piece is drawn, in screen px per px of the page. A key is drawn
-- as tall as its button, so it keeps the shape it was modelled in; a frame
-- has about the same thickness on any menu.
export type Fit = {
	by: "height" | "side", -- counts from the height of what it dresses, or from its shorter side
	size: number, -- that height or side at scale 1
	min: number,
	max: number,
}

-- By the first word of a piece's name ("key_go" is a "key").
Skin.FITS = table.freeze({
	key = { by = "height", size = 146, min = 0, max = 0.62 },
	chip = { by = "height", size = 68, min = 0, max = 0.7 },
	ticket = { by = "height", size = 148, min = 0, max = 0.7 },
	plaque = { by = "height", size = 138, min = 0, max = 0.42 },
	card = { by = "side", size = 700, min = 0.22, max = 0.42 },
	frame = { by = "side", size = 1700, min = 0.2, max = 0.34 },
	sign = { by = "height", size = 168, min = 0, max = 0.6 },
	bar = { by = "height", size = 74, min = 0, max = 1 },
	fill = { by = "height", size = 50, min = 0, max = 1 },
	bubble = { by = "height", size = 116, min = 0, max = 4 },
} :: { [string]: Fit })

-- How far the frame's red edge and gold line reach in, px of the page: what
-- is in a menu starts inside them.
Skin.FRAME_EDGE = 30

-- Where the flat face of a key and of a tag is, as shares of its height at
-- most as big as FITS draws it: words and icons go on the face, above the
-- front edge. A key you push in sinks by `sink`.
local FACES: { [string]: { top: number, bottom: number, sink: number } } = {
	key = { top = 0.05, bottom = 0.735, sink = 0.1 },
	chip = { top = 0.06, bottom = 0.77, sink = 0 },
}

local function family(name: string): string
	return string.match(name, "^%a+") or name
end

export type Placed = {
	scale: number, -- screen px per page px (an ImageLabel's SliceScale)
	left: number, -- how far the piece reaches past each side of what it dresses, px: its shadow
	top: number,
	right: number,
	bottom: number,
}

-- How piece `name` lies on something `width` x `height` px: its solid part
-- covers it exactly and its shadow falls outside. Never so big that its two
-- ends meet. `thick`: its edges are as thick as on something this tall (a
-- note of three lines has the rim of one line). nil for a name that is no
-- piece.
function Skin.place(name: string, width: number, height: number, thick: number?): Placed?
	local found = Skin.PIECES[name]
	if found == nil then
		return nil
	end
	local rect, pad, slice = found.rect, found.pad, found.slice
	local bodyWidth = rect[3] - pad[1] - pad[3]
	local bodyHeight = rect[4] - pad[2] - pad[4]
	local across, down: number
	if slice == nil then
		-- A picture: it covers the thing, whatever its shape.
		across, down = width / bodyWidth, height / bodyHeight
	else
		local fit = Skin.FITS[family(name)]
		local size = thick or if fit.by == "side" then math.min(width, height) else height
		local scale = math.clamp(size / fit.size, fit.min, fit.max)
		-- Both ends have to fit, side by side and one over the other.
		local endsAcross = slice[1] - pad[1] + slice[3] - pad[3]
		local endsDown = slice[2] - pad[2] + slice[4] - pad[4]
		scale = math.min(scale, width / endsAcross, height / endsDown)
		across, down = scale, scale
	end
	across, down = math.max(across, 0), math.max(down, 0)
	return {
		scale = across,
		left = pad[1] * across,
		top = pad[2] * down,
		right = pad[3] * across,
		bottom = pad[4] * down,
	}
end

-- The face of a key or a tag (or anything else, with no front edge) that
-- dresses something `height` px tall: its top, its bottom and how far it
-- sinks, as shares of `height`. A key taller than FITS draws it keeps the
-- same front edge in px.
function Skin.face(name: string, height: number): (number, number, number)
	local kind = family(name)
	local face = FACES[kind]
	if face == nil then
		return 0, 1, 0
	end
	local fit = Skin.FITS[kind]
	local drawn = if height > 0 then math.min(fit.size * fit.max / height, 1) else 1
	return face.top * drawn, 1 - (1 - face.bottom) * drawn, face.sink * drawn
end

return table.freeze(Skin)
