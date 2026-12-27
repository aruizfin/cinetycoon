--!strict
-- CardPictures: a picture of every build item for its catalog card (D-043,
-- docs/21-CATALOG-EXPANSION.md section 6). Drawn from the items' own models
-- (tools/catalog-render: Shared/BuildItems -> three.js -> post.py), with the
-- icon set's plum outline, and packed like the icons (Logic/IconAtlas) into
-- pictures ("pages") of 4 x 4 cells, 256 px each: art/cards/atlas/.
--
-- Until a page is uploaded to Roblox its id below is "", and the card shows
-- the item's IconAtlas icon instead, so nothing breaks before the pictures
-- are up.
--
-- Pure and unit tested (tests/CardPictures.spec.luau): every catalog item has
-- a picture, no two share a cell, and the cells and boxes match the art's index.

local CardPictures = {}

CardPictures.CELL = 256 -- px per cell
CardPictures.GRID = 4 -- cells per side of a page

-- The 8 pages, Image assets of the game's group ("rbxassetid://<id>"),
-- from art/cards/atlas/cinetycoon-cards-N.png, each recorded in
-- art/cards/atlas/uploaded.json. "" = not uploaded yet: the cards show their
-- icons. A changed page is a new upload with a new id here.
CardPictures.PAGES = table.freeze({
	"rbxassetid://74402625767104",
	"rbxassetid://79247574074359",
	"rbxassetid://76875575117598",
	"rbxassetid://71943700636817",
	"rbxassetid://139016569939603", -- drawn again for wave 2 (its cells 1 to 15), uploaded again
	"rbxassetid://107319373171044", -- wave 2 (D-043)
	"rbxassetid://71861161589018", -- the awards (D-093)
	"", -- the Star Wall (D-103)
} :: { string })

export type Cell = {
	page: number, -- 1 to 8, an index into PAGES
	col: number, -- 0 to 3, from the left
	row: number, -- 0 to 3, from the top
	-- The picture's box in its cell, in px from the cell's top-left corner.
	-- A card shows only the box, so a wide picture (a row of seats, a floor)
	-- fills the card's width instead of a square with empty bands.
	x: number,
	y: number,
	w: number,
	h: number,
}

local function cell(page: number, col: number, row: number, x: number, y: number, w: number, h: number): Cell
	return { page = page, col = col, row = row, x = x, y = y, w = w, h = h }
end

-- Every picture, by BuildCatalog item id: its cell, then its box (post.py
-- prints these lines). art/cards/atlas/index.json says the same. A cell is an
-- item's for good; new items take the next free cells.
CardPictures.CELLS = table.freeze({
	-- Page 1: counters and seats.
	ticket_booth = cell(1, 0, 0, 19, 10, 218, 236),
	ticket_retro = cell(1, 1, 0, 25, 10, 206, 236),
	ticket_glass = cell(1, 2, 0, 24, 10, 207, 236),
	snack_bar = cell(1, 3, 0, 19, 10, 218, 236),
	snack_candy = cell(1, 0, 1, 21, 10, 213, 236),
	snack_diner = cell(1, 1, 1, 21, 10, 214, 236),
	seat = cell(1, 2, 1, 19, 10, 218, 236),
	seat_pair = cell(1, 3, 1, 10, 36, 236, 183),
	seat_row = cell(1, 0, 2, 10, 58, 236, 139),
	seat_row_6 = cell(1, 1, 2, 10, 66, 236, 123),
	seat_row_8 = cell(1, 2, 2, 10, 70, 236, 115),
	seat_classic = cell(1, 3, 2, 18, 10, 219, 236),
	seat_classic_row = cell(1, 0, 3, 10, 57, 236, 142),
	seat_stadium = cell(1, 1, 3, 31, 10, 193, 236),
	seat_stadium_row = cell(1, 2, 3, 10, 50, 236, 155),
	loveseat = cell(1, 3, 3, 10, 41, 236, 174),
	-- Page 2: comfy seats, screens, walls and doors.
	sofa = cell(2, 0, 0, 10, 50, 236, 155),
	recliner = cell(2, 1, 0, 13, 10, 229, 236),
	love_pod = cell(2, 2, 0, 10, 10, 236, 235),
	beanbag = cell(2, 3, 0, 11, 10, 233, 236),
	screen = cell(2, 0, 1, 10, 40, 236, 176),
	projector = cell(2, 1, 1, 74, 10, 107, 236),
	speaker = cell(2, 2, 1, 69, 10, 117, 236),
	wall = cell(2, 3, 1, 54, 10, 147, 236),
	wall_short = cell(2, 0, 2, 81, 10, 93, 236),
	wall_half = cell(2, 1, 2, 10, 23, 236, 209),
	wall_panel = cell(2, 2, 2, 53, 10, 150, 236),
	doorway = cell(2, 3, 2, 54, 10, 147, 236),
	doorway_wide = cell(2, 0, 3, 32, 10, 192, 236),
	curtain_doorway = cell(2, 1, 3, 32, 10, 191, 236),
	door_exit = cell(2, 2, 3, 54, 10, 147, 236),
	door_sliding = cell(2, 3, 3, 31, 10, 194, 236),
	-- Page 3: windows, railings, pillars, stairs and floors.
	window_wall = cell(3, 0, 0, 54, 10, 147, 236),
	glass_wall = cell(3, 1, 0, 54, 10, 147, 236),
	rope_barrier = cell(3, 2, 0, 10, 35, 236, 185),
	railing_glass = cell(3, 3, 0, 10, 28, 236, 199),
	railing_brass = cell(3, 0, 1, 10, 28, 236, 200),
	pillar = cell(3, 1, 1, 91, 10, 74, 236),
	column_round = cell(3, 2, 1, 99, 10, 57, 236),
	stairs = cell(3, 3, 1, 30, 10, 195, 236),
	carpet = cell(3, 0, 2, 10, 38, 236, 180),
	carpet_big = cell(3, 1, 2, 10, 39, 236, 178),
	runner_red = cell(3, 2, 2, 10, 20, 236, 216),
	floor_wood = cell(3, 3, 2, 10, 38, 236, 180),
	floor_wood_big = cell(3, 0, 3, 10, 39, 236, 178),
	floor_tiles = cell(3, 1, 3, 10, 38, 236, 180),
	floor_tiles_big = cell(3, 2, 3, 10, 39, 236, 178),
	floor_marble = cell(3, 3, 3, 10, 38, 236, 180),
	-- Page 4: the last floors, the lights and the decor.
	floor_marble_big = cell(4, 0, 0, 10, 39, 236, 178),
	lamp = cell(4, 1, 0, 96, 10, 64, 236),
	marquee_post = cell(4, 2, 0, 85, 10, 86, 236),
	spotlight = cell(4, 3, 0, 30, 10, 196, 236),
	string_lights = cell(4, 0, 1, 37, 10, 181, 236),
	wall_sconce = cell(4, 1, 1, 25, 10, 206, 236),
	poster = cell(4, 2, 1, 83, 10, 89, 236),
	now_showing = cell(4, 3, 1, 63, 10, 130, 236),
	plant = cell(4, 0, 2, 55, 10, 145, 236),
	palm = cell(4, 1, 2, 67, 10, 122, 236),
	cafe_table = cell(4, 2, 2, 20, 10, 215, 236),
	coffee_table = cell(4, 3, 2, 10, 51, 236, 154),
	side_table = cell(4, 0, 3, 58, 10, 139, 236),
	giant_popcorn = cell(4, 1, 3, 60, 10, 136, 236),
	film_reel = cell(4, 2, 3, 43, 10, 169, 236),
	bin = cell(4, 3, 3, 52, 10, 152, 236),
	-- Page 5: the last decor. Free cells: the next items start here.
	wet_floor = cell(5, 0, 0, 52, 10, 152, 236),
	-- Wave 2 (D-043)
	ticket_marquee = cell(5, 1, 0, 28, 10, 200, 236),
	ticket_neon = cell(5, 2, 0, 28, 10, 199, 236),
	snack_neon = cell(5, 3, 0, 28, 10, 199, 236),
	recliner_row = cell(5, 0, 1, 10, 46, 236, 163),
	cinema_bed = cell(5, 1, 1, 10, 39, 236, 178),
	bench_row = cell(5, 2, 1, 10, 72, 236, 112),
	gamer_chair = cell(5, 3, 1, 36, 10, 184, 236),
	screen_curtain = cell(5, 0, 2, 10, 40, 236, 175),
	projector_retro = cell(5, 1, 2, 79, 10, 97, 236),
	wall_film = cell(5, 2, 2, 54, 10, 148, 236),
	wall_poster = cell(5, 3, 2, 54, 10, 147, 236),
	door_arch = cell(5, 0, 3, 32, 10, 191, 236),
	door_vip = cell(5, 1, 3, 32, 10, 192, 236),
	window_slim = cell(5, 2, 3, 79, 10, 98, 236),
	queue_belt = cell(5, 3, 3, 10, 38, 236, 180),
	hedge = cell(6, 0, 0, 10, 36, 236, 184),
	aisle_lights = cell(6, 1, 0, 16, 10, 223, 236),
	floor_stone = cell(6, 2, 0, 10, 38, 236, 180),
	floor_stone_big = cell(6, 3, 0, 10, 39, 236, 178),
	floor_grass = cell(6, 0, 1, 10, 38, 236, 180),
	floor_grass_big = cell(6, 1, 1, 10, 39, 236, 178),
	exit_sign = cell(6, 2, 1, 10, 31, 236, 194),
	sign_tickets = cell(6, 3, 1, 10, 25, 236, 205),
	sign_snacks = cell(6, 0, 2, 10, 25, 236, 205),
	wall_poster_small = cell(6, 1, 2, 62, 10, 132, 236),
	topiary = cell(6, 2, 2, 81, 10, 94, 236),
	clapperboard = cell(6, 3, 2, 48, 10, 159, 236),
	star_trophy = cell(6, 0, 3, 57, 10, 141, 236),
	arcade = cell(6, 1, 3, 40, 10, 175, 236),
	popcorn_cart = cell(6, 2, 3, 54, 10, 147, 236),
	-- Page 7: the awards (D-093).
	award_broom = cell(7, 0, 0, 46, 10, 164, 236),
	award_nacho = cell(7, 1, 0, 34, 10, 188, 236),
	award_pellicano = cell(7, 2, 0, 44, 10, 167, 236),
	award_wing = cell(7, 3, 0, 37, 10, 181, 236),
	award_stellina = cell(7, 0, 1, 46, 10, 164, 236),
	award_tricheco = cell(7, 1, 1, 42, 10, 172, 236),
	award_silver = cell(7, 2, 1, 25, 10, 205, 236),
	award_gold = cell(7, 3, 1, 25, 10, 205, 236),
	award_diamond = cell(7, 0, 2, 25, 10, 205, 236),
	-- Page 8: the Star Wall (D-103).
	star_wall = cell(8, 0, 0, 10, 17, 236, 222),
} :: { [string]: Cell })

-- An item's picture: its page, then the box to show in px on that page (its
-- top-left corner, width and height; ImageRectOffset and ImageRectSize). nil
-- while that page is not uploaded (or the item has no picture).
function CardPictures.find(itemId: string): (string?, number, number, number, number)
	local spot = CardPictures.CELLS[itemId]
	local page = if spot then CardPictures.PAGES[spot.page] else nil
	if spot == nil or page == nil or page == "" then
		return nil, 0, 0, 0, 0
	end
	return page, spot.col * CardPictures.CELL + spot.x, spot.row * CardPictures.CELL + spot.y, spot.w, spot.h
end

return table.freeze(CardPictures)
