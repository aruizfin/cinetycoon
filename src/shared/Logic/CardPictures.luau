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
-- a picture, no two share a cell, and the cells match the art's index.

local CardPictures = {}

CardPictures.CELL = 256 -- px per cell
CardPictures.GRID = 4 -- cells per side of a page

-- The 6 pages, Image assets of the game's group ("rbxassetid://<id>"),
-- from art/cards/atlas/cinetycoon-cards-N.png, each recorded in
-- art/cards/atlas/uploaded.json. "" = not uploaded yet: the cards show their
-- icons. A changed page is a new upload with a new id here.
CardPictures.PAGES = table.freeze({
	"rbxassetid://74402625767104",
	"rbxassetid://79247574074359",
	"rbxassetid://76875575117598",
	"rbxassetid://71943700636817",
	"", -- drawn again for wave 2 (its cells 1 to 15): upload it again
	"", -- wave 2 (D-043)
} :: { string })

export type Cell = {
	page: number, -- 1 to 6, an index into PAGES
	col: number, -- 0 to 3, from the left
	row: number, -- 0 to 3, from the top
}

local function cell(page: number, col: number, row: number): Cell
	return { page = page, col = col, row = row }
end

-- Every picture, by BuildCatalog item id. art/cards/atlas/index.json says the
-- same. A cell is an item's for good; new items take the next free cells.
CardPictures.CELLS = table.freeze({
	-- Page 1: counters and seats.
	ticket_booth = cell(1, 0, 0),
	ticket_retro = cell(1, 1, 0),
	ticket_glass = cell(1, 2, 0),
	snack_bar = cell(1, 3, 0),
	snack_candy = cell(1, 0, 1),
	snack_diner = cell(1, 1, 1),
	seat = cell(1, 2, 1),
	seat_pair = cell(1, 3, 1),
	seat_row = cell(1, 0, 2),
	seat_row_6 = cell(1, 1, 2),
	seat_row_8 = cell(1, 2, 2),
	seat_classic = cell(1, 3, 2),
	seat_classic_row = cell(1, 0, 3),
	seat_stadium = cell(1, 1, 3),
	seat_stadium_row = cell(1, 2, 3),
	loveseat = cell(1, 3, 3),
	-- Page 2: comfy seats, screens, walls and doors.
	sofa = cell(2, 0, 0),
	recliner = cell(2, 1, 0),
	love_pod = cell(2, 2, 0),
	beanbag = cell(2, 3, 0),
	screen = cell(2, 0, 1),
	projector = cell(2, 1, 1),
	speaker = cell(2, 2, 1),
	wall = cell(2, 3, 1),
	wall_short = cell(2, 0, 2),
	wall_half = cell(2, 1, 2),
	wall_panel = cell(2, 2, 2),
	doorway = cell(2, 3, 2),
	doorway_wide = cell(2, 0, 3),
	curtain_doorway = cell(2, 1, 3),
	door_exit = cell(2, 2, 3),
	door_sliding = cell(2, 3, 3),
	-- Page 3: windows, railings, pillars, stairs and floors.
	window_wall = cell(3, 0, 0),
	glass_wall = cell(3, 1, 0),
	rope_barrier = cell(3, 2, 0),
	railing_glass = cell(3, 3, 0),
	railing_brass = cell(3, 0, 1),
	pillar = cell(3, 1, 1),
	column_round = cell(3, 2, 1),
	stairs = cell(3, 3, 1),
	carpet = cell(3, 0, 2),
	carpet_big = cell(3, 1, 2),
	runner_red = cell(3, 2, 2),
	floor_wood = cell(3, 3, 2),
	floor_wood_big = cell(3, 0, 3),
	floor_tiles = cell(3, 1, 3),
	floor_tiles_big = cell(3, 2, 3),
	floor_marble = cell(3, 3, 3),
	-- Page 4: the last floors, the lights and the decor.
	floor_marble_big = cell(4, 0, 0),
	lamp = cell(4, 1, 0),
	marquee_post = cell(4, 2, 0),
	spotlight = cell(4, 3, 0),
	string_lights = cell(4, 0, 1),
	wall_sconce = cell(4, 1, 1),
	poster = cell(4, 2, 1),
	now_showing = cell(4, 3, 1),
	plant = cell(4, 0, 2),
	palm = cell(4, 1, 2),
	cafe_table = cell(4, 2, 2),
	coffee_table = cell(4, 3, 2),
	side_table = cell(4, 0, 3),
	giant_popcorn = cell(4, 1, 3),
	film_reel = cell(4, 2, 3),
	bin = cell(4, 3, 3),
	-- Page 5: the last decor. Free cells: the next items start here.
	wet_floor = cell(5, 0, 0),
	-- Wave 2 (D-043)
	ticket_marquee = cell(5, 1, 0),
	ticket_neon = cell(5, 2, 0),
	snack_neon = cell(5, 3, 0),
	recliner_row = cell(5, 0, 1),
	cinema_bed = cell(5, 1, 1),
	bench_row = cell(5, 2, 1),
	gamer_chair = cell(5, 3, 1),
	screen_curtain = cell(5, 0, 2),
	projector_retro = cell(5, 1, 2),
	wall_film = cell(5, 2, 2),
	wall_poster = cell(5, 3, 2),
	door_arch = cell(5, 0, 3),
	door_vip = cell(5, 1, 3),
	window_slim = cell(5, 2, 3),
	queue_belt = cell(5, 3, 3),
	hedge = cell(6, 0, 0),
	aisle_lights = cell(6, 1, 0),
	floor_stone = cell(6, 2, 0),
	floor_stone_big = cell(6, 3, 0),
	floor_grass = cell(6, 0, 1),
	floor_grass_big = cell(6, 1, 1),
	exit_sign = cell(6, 2, 1),
	sign_tickets = cell(6, 3, 1),
	sign_snacks = cell(6, 0, 2),
	wall_poster_small = cell(6, 1, 2),
	topiary = cell(6, 2, 2),
	clapperboard = cell(6, 3, 2),
	star_trophy = cell(6, 0, 3),
	arcade = cell(6, 1, 3),
	popcorn_cart = cell(6, 2, 3),
} :: { [string]: Cell })

-- An item's picture: its page and the top-left corner of its cell in px, or
-- nil while that page is not uploaded (or the item has no picture).
function CardPictures.find(itemId: string): (string?, number, number)
	local spot = CardPictures.CELLS[itemId]
	local page = if spot then CardPictures.PAGES[spot.page] else nil
	if spot == nil or page == nil or page == "" then
		return nil, 0, 0
	end
	return page, spot.col * CardPictures.CELL, spot.row * CardPictures.CELL
end

return table.freeze(CardPictures)
