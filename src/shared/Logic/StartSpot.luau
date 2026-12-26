--!strict
-- Where a new thing's ghost starts when you pick its card (round 4
-- playtest, 2026-12-25, run 3: all four golden statues started on seats or
-- in a counter's line with PLACE grey, and the row for the new room started
-- in the full one). Seats start in front of a screen that still has room, a
-- statue in the lobby, anything else on the free spot nearest to where you
-- look. Only a start: the ghost then goes wherever you point. `beside` is
-- where the next one goes after PLACE (round 5 playtest, finding 1).
--
-- Pure: no Roblox APIs and no requires. Squares and turns are BuildGrid's
-- (a placement's corner has its lowest x and z; turn 0 faces the street, -Z,
-- 1 faces -X, 2 the back, +Z, 3 +X). The build rules are passed in as
-- `fits`, so a start is always one the server takes. Controllers/StartAim
-- calls it; unit tested in tests/StartSpot.spec on the starter cinema.

local StartSpot = {}

-- Rows in front of a screen, as the starter cinema's: the nearest this many
-- squares from the screen (guests walk along in front of it)...
StartSpot.FIRST_ROW = 2
-- ...and none that starts further back than this.
StartSpot.LAST_ROW = 16
-- A row may reach this many squares past each end of the screen.
StartSpot.WIDER = 4
-- How far, in squares each way, `near` looks for a free spot.
StartSpot.REACH = 24

export type Rect = { x0: number, z0: number, x1: number, z1: number } -- x1 and z1 are not in it

-- Whether a thing fits with its corner at (x, z).
export type Fits = (x: number, z: number) -> boolean

-- A screen on the floor being built on.
export type Room = {
	free: number, -- how many more seats it can show its film to
	distance: number, -- from where you look, any measure
}

-- The spot nearest to (x, z) that fits, (x, z) itself first; nil when none
-- within REACH does.
function StartSpot.near(x: number, z: number, fits: Fits): (number?, number?)
	type Spot = { x: number, z: number, distance: number }
	local reach = StartSpot.REACH
	local spots: { Spot } = {}
	for dz = -reach, reach do
		for dx = -reach, reach do
			table.insert(spots, { x = x + dx, z = z + dz, distance = dx * dx + dz * dz })
		end
	end
	table.sort(spots, function(a: Spot, b: Spot): boolean
		if a.distance ~= b.distance then
			return a.distance < b.distance
		end
		if a.z ~= b.z then
			return a.z < b.z
		end
		return a.x < b.x
	end)
	for _, spot in spots do
		if fits(spot.x, spot.z) then
			return spot.x, spot.z
		end
	end
	return nil, nil
end

-- The order to try the screens in for a thing with `seats` seats: those
-- with room for all of them, the nearest first, then those with room for
-- some, the nearest first. Full ones are left out. Gives indexes of `rooms`.
function StartSpot.roomsFor(rooms: { Room }, seats: number): { number }
	local order: { number } = {}
	for index, room in rooms do
		if room.free > 0 then
			table.insert(order, index)
		end
	end
	table.sort(order, function(a: number, b: number): boolean
		local first, second = rooms[a], rooms[b]
		local firstTakes, secondTakes = first.free >= seats, second.free >= seats
		if firstTakes ~= secondTakes then
			return firstTakes
		end
		if first.distance ~= second.distance then
			return first.distance < second.distance
		end
		return a < b
	end)
	return order
end

-- The part of the floor in front of a screen standing on `screen` and turned
-- `rotation` where its rows go.
function StartSpot.stalls(screen: Rect, rotation: number): Rect
	local wider, deep = StartSpot.WIDER, StartSpot.LAST_ROW
	if rotation == 0 then
		return { x0 = screen.x0 - wider, z0 = screen.z0 - deep, x1 = screen.x1 + wider, z1 = screen.z0 }
	elseif rotation == 2 then
		return { x0 = screen.x0 - wider, z0 = screen.z1, x1 = screen.x1 + wider, z1 = screen.z1 + deep }
	elseif rotation == 1 then
		return { x0 = screen.x0 - deep, z0 = screen.z0 - wider, x1 = screen.x0, z1 = screen.z1 + wider }
	end
	return { x0 = screen.x1, z0 = screen.z0 - wider, x1 = screen.x1 + deep, z1 = screen.z1 + wider }
end

-- The next place in the row of a thing just placed with its corner at (x, z),
-- `wide` squares along the row (along x with `alongX`, else along z): the
-- nearest one that fits, no more than `reach` squares further than right
-- beside it. Of two as near, the one on side `first` (1 or -1) of it. Nil
-- when none fits.
function StartSpot.beside(
	x: number,
	z: number,
	alongX: boolean,
	wide: number,
	reach: number,
	first: number,
	fits: Fits
): (number?, number?)
	for far = wide, wide + reach do
		for _, step in { far * first, -far * first } do
			local nextX, nextZ = if alongX then x + step else x, if alongX then z else z + step
			if fits(nextX, nextZ) then
				return nextX, nextZ
			end
		end
	end
	return nil, nil
end

-- Where a row `w` by `d` squares (turned to face the screen already) goes in
-- front of a screen standing on `screen` and turned `rotation`: the nearest
-- row to the picture with a free place, its middle first, then to the sides.
-- `walk(rect)` says whether the squares of a strip can be walked: the row in
-- front of it and the one behind it stay open, unless that leaves no place
-- at all. Nil when none fits.
function StartSpot.row(
	screen: Rect,
	rotation: number,
	w: number,
	d: number,
	fits: Fits,
	walk: (rect: Rect) -> boolean
): (number?, number?)
	local area = StartSpot.stalls(screen, rotation)
	local alongX = rotation % 2 == 0 -- the rows run along x
	local wide, deep = if alongX then w else d, if alongX then d else w
	local from = if alongX then area.x0 else area.z0
	local to = (if alongX then area.x1 else area.z1) - wide
	local middle = math.floor((from + to) / 2)
	for _, open in { true, false } do
		for back = StartSpot.FIRST_ROW, StartSpot.LAST_ROW - deep do
			for step = 0, 2 * (to - from) + 1 do
				-- 0, 1, -1, 2, -2 ... from the middle.
				local side = middle + (if step % 2 == 1 then (step + 1) // 2 else -(step // 2))
				if side >= from and side <= to then
					local x, z
					if rotation == 0 then
						x, z = side, screen.z0 - back - deep
					elseif rotation == 2 then
						x, z = side, screen.z1 + back
					elseif rotation == 1 then
						x, z = screen.x0 - back - deep, side
					else
						x, z = screen.x1 + back, side
					end
					local clear = true
					if open then
						clear = if alongX
							then walk({ x0 = x, z0 = z - 1, x1 = x + w, z1 = z }) and walk({
								x0 = x,
								z0 = z + d,
								x1 = x + w,
								z1 = z + d + 1,
							})
							else walk({ x0 = x - 1, z0 = z, x1 = x, z1 = z + d }) and walk({
								x0 = x + w,
								z0 = z,
								x1 = x + w + 1,
								z1 = z + d,
							})
					end
					if clear and fits(x, z) then
						return x, z
					end
				end
			end
		end
	end
	return nil, nil
end

return StartSpot
