--!strict
-- The showcase cinema (Andres, 2026-12-06: "create better cinema to test the
-- construction mode"): a finished cinema on all 4 x 4 land tiles, to test
-- build mode, guests and lag on something that looks like a real cinema.
-- The dev command "/showcase" puts it on your plot (DevCommands); "/showcase
-- off" gives back what you had before (in the same session).
--
-- What it holds: a lobby with a glass front, both counters and a popcorn
-- corner; a corridor where guests come in and leave; four auditoriums, one
-- per screen (the most a cinema can have, D-022), each with 24 seats (a
-- screen's audience), so all 96 seats can fill (left and right as you face
-- the cinema from the street):
--   Red Room (back right): 2 rows of 6, and 2 more on its balcony
--   VIP Lounge (back left): 8 leather sofas, two to a row
--   Love Room (front right, turned): 12 love seats
--   Blue Room (front left, turned): 4 rows of 6
-- The Red Room's balcony is Floor 2 over the back half of the room (two
-- land tiles bought, D-037, and its floor laid there, D-044): stairs inside
-- the room's door climb to it, its two rows look over the edge at the
-- screen, five pillars hold up what its walls and the stairs can't reach,
-- and the walls under it reach its floor (docs/16-FLOORS.md, slice F3).
-- 166 things out of the 200 a cinema can hold, so there is room left to try
-- building on it.
--
-- Pure data: cells on the 64 x 64 cell plot (2 studs a cell; x across the
-- plot, 0 on your right as you face the cinema from the street; z from the
-- street side), each item at its lowest corner cell, in
-- quarter turns (0 faces the street, 1 faces -x, 2 faces the back, 3 faces
-- +x), on the ground unless it says a level (1 = Floor 2). tests/ShowcaseCinema.spec.luau checks that every item fits the same
-- rules the server uses and that guests can walk to every seat, both lines
-- and the exit.

export type Entry = {
	itemId: string,
	x: number,
	z: number,
	rotation: number,
	color: string?,
	finish: string?,
	level: number?, -- nil: the ground; 1: Floor 2 (docs/16-FLOORS.md)
}

local WALL = "purple"
local WALL_FINISH = "plaster"
local FRONT = "charcoal"
local FRONT_FINISH = "brick"
local TRIM = "gold"
local TRIM_FINISH = "marble"

local layout: { Entry } = {}

local function add(
	itemId: string,
	x: number,
	z: number,
	rotation: number,
	color: string?,
	finish: string?,
	level: number?
)
	table.insert(layout, {
		itemId = itemId,
		x = x,
		z = z,
		rotation = rotation,
		color = color,
		finish = finish,
		level = level,
	})
end

-- The balcony's floor: Floor 2, unlocked over land tiles 1,3 and 2,3
-- (cells x 0 to 31, z 32 to 47), laid over x 9 to 31, z 32 to 46: the back
-- half of the Red Room, from the room's front wall to over its second row.
local BALCONY = 1

-- COUNTERS: where the starter cinema has them, lines toward the back.
add("ticket_booth", 23, 5, 2, "wine", "wood")
add("snack_bar", 37, 5, 2, "wine", "wood")

-- SCREENS: one per auditorium, each facing its seats.
add("screen", 5, 62, 0) -- Red Room
add("screen", 39, 62, 0) -- VIP Lounge
add("screen", 0, 6, 3) -- Love Room
add("screen", 63, 6, 1) -- Blue Room

-- SEATS: 24 per room, rows facing the screen, a free row behind each row
-- for guests to get in (they sit down from behind, Build.SEAT_APPROACH_STUDS).
for _, z in { 50, 47, 44, 41 } do
	if z >= 47 then
		add("seat_row_6", 9, z, 2, "red", "leather") -- the Red Room's front rows
	end
	add("sofa", 43, z, 2, "wine", "leather")
	add("sofa", 49, z, 2, "wine", "leather")
end
-- The Red Room's balcony: its front row at the edge, over the ground's rows.
for _, z in { 45, 42 } do
	add("seat_row_6", 9, z, 2, "red", "leather", BALCONY)
end
for _, x in { 6, 9 } do
	for _, z in { 4, 8, 12, 17, 21, 25 } do
		add("loveseat", x, z, 1, "pink", "leather")
	end
end
for _, x in { 55, 52 } do
	for _, z in { 4, 17 } do
		add("seat_row_6", x, z, 3, "blue", "leather")
	end
end

-- STAIRS to the balcony, inside the Red Room's door: they climb toward the
-- street, from z 41 up to Floor 2 at z 34, where guests step off by the
-- room's front wall.
add("stairs", 26, 34, 0)
-- The balcony's pillars (D-044): a floor holds 3 cells round a wall, pillar
-- or stair, so these hold the middle of the balcony and its front edge.
for _, spot in { { 12, 39 }, { 19, 39 }, { 12, 44 }, { 19, 44 }, { 25, 44 } } do
	add("pillar", spot[1], spot[2], 0, TRIM, TRIM_FINISH)
end

-- PROJECTORS: one per room, looks only (D-033).
add("projector", 14, 34, 2) -- in line with the Red Room screen
add("projector", 48, 34, 2) -- in line with the VIP screen
add("projector", 13, 15, 1) -- in line with the Love Room screen
add("projector", 50, 30, 3) -- the Blue Room's back corner, clear of its seats

-- WALLS.
-- The back rooms' front wall, with a doorway into each.
for _, x in { 0, 4, 8, 12, 16 } do
	add("wall", x, 32, 0, WALL, WALL_FINISH)
end
add("doorway", 20, 32, 0, TRIM, TRIM_FINISH)
for _, x in { 24, 28, 32, 36 } do
	add("wall", x, 32, 0, WALL, WALL_FINISH)
end
add("doorway", 40, 32, 0, TRIM, TRIM_FINISH)
for _, x in { 44, 48, 52, 56, 60 } do
	add("wall", x, 32, 0, WALL, WALL_FINISH)
end
-- Between the Red Room and the VIP Lounge.
for _, z in { 33, 37, 41, 45, 49, 53, 57 } do
	add("wall", 31, z, 1, WALL, WALL_FINISH)
end
add("wall_short", 31, 61, 1, WALL, WALL_FINISH)
add("pillar", 31, 63, 0, TRIM, TRIM_FINISH) -- no way between the rooms behind the screens
-- The front rooms' inner walls, each with a doorway from the corridor.
for _, side in { { x = 15, turn = 1 }, { x = 49, turn = 3 } } do
	for _, z in { 0, 4, 8, 12, 16, 20 } do
		add("wall", side.x, z, side.turn, WALL, WALL_FINISH)
	end
	add("doorway", side.x, 24, side.turn, TRIM, TRIM_FINISH)
	add("wall", side.x, 28, side.turn, WALL, WALL_FINISH)
end
-- The street front: brick for the front rooms, glass for the lobby, a wide
-- doorway in the middle where the owner comes out, and an opening at each
-- end of the lobby (over the plot's GuestEntrance and GuestExit squares:
-- docs/20-GUEST-ARRIVALS.md). Guests use whichever is the shortest walk to
-- the ticket line, and from the seats (Build.doors, D-049).
for _, x in { 0, 4, 8 } do
	add("wall", x, 0, 0, FRONT, FRONT_FINISH)
end
add("wall_short", 12, 0, 0, FRONT, FRONT_FINISH)
add("pillar", 14, 0, 0, TRIM, TRIM_FINISH)
add("pillar", 19, 0, 0, TRIM, TRIM_FINISH) -- the way in: cells 16 to 18
for _, x in { 20, 24 } do
	add("glass_wall", x, 0, 0)
end
add("pillar", 28, 0, 0, TRIM, TRIM_FINISH)
add("doorway_wide", 29, 0, 0, TRIM, TRIM_FINISH)
add("pillar", 35, 0, 0, TRIM, TRIM_FINISH)
for _, x in { 36, 40 } do
	add("glass_wall", x, 0, 0)
end
add("pillar", 44, 0, 0, TRIM, TRIM_FINISH) -- the way out: cells 45 to 48
for _, x in { 50, 54, 58 } do
	add("wall", x, 0, 0, FRONT, FRONT_FINISH)
end
add("wall_short", 62, 0, 0, FRONT, FRONT_FINISH)

-- FLOORS: big tiles (8 x 8 cells).
for _, x in { 16, 24, 32, 40 } do
	for _, z in { 0, 8 } do
		add("carpet_big", x, z, 0, "wine") -- lobby
	end
	for _, z in { 16, 24 } do
		add("floor_wood_big", x, z, 0) -- corridor
	end
end
for _, x in { 3, 11, 19, 37, 45, 53 } do
	for _, z in { 40, 48, 56 } do
		add("carpet_big", x, z, 0, if x < 31 then "red" else "wine") -- back rooms
	end
end
for _, z in { 0, 8, 16, 24 } do
	add("carpet_big", 4, z, 0, "purple") -- Love Room
	add("carpet_big", 51, z, 0, "blue") -- Blue Room
end

-- DECOR.
add("plant", 19, 1, 0) -- behind the pillars by the ways in and out
add("plant", 44, 1, 0)
add("giant_popcorn", 42, 4, 2)
add("now_showing", 18, 31, 0) -- by the Red Room door
add("now_showing", 44, 31, 0) -- by the VIP door
add("now_showing", 16, 29, 3) -- by the Love Room door
add("now_showing", 48, 29, 1) -- by the Blue Room door
for _, z in { 8, 12 } do
	add("poster", 16, z, 3)
	add("poster", 48, z, 1)
end
add("lamp", 16, 17, 0)
add("lamp", 48, 17, 0)
add("lamp", 1, 34, 0)
add("lamp", 61, 34, 0)
add("bin", 21, 17, 0)
add("bin", 43, 17, 0)
for _, x in { 1, 61 } do
	add("plant", x, 60, 0)
end
-- Lamps at the back of the balcony.
add("lamp", 10, 33, 0, nil, nil, BALCONY)
add("lamp", 24, 33, 0, nil, nil, BALCONY)

table.freeze(layout)

return {
	layout = layout,
	-- Floor tiles bought ("col,row,level", LandGrid.floorKey): the balcony's.
	floors = table.freeze({ `1,3,{BALCONY}`, `2,3,{BALCONY}` }),
	-- The floor laid on them (D-044), as a save keeps it (FloorAreas.Saved).
	floorAreas = table.freeze({
		table.freeze({ level = BALCONY, cells = table.freeze({ 9, 32, 32, 47 }) }),
	}),
	-- Every land tile ("col,row", 1-based, row 1 on the street side).
	land = (function(): { string }
		local keys: { string } = {}
		for row = 1, 4 do
			for col = 1, 4 do
				table.insert(keys, `{col},{row}`)
			end
		end
		return keys
	end)(),
}
