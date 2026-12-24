--!strict
-- BuildView: the build camera's maths (docs/05-UI.md section 5.2), with no
-- Roblox in it so the tests can run it. BuildCamera (client) turns a view
-- into the camera's CFrame and feeds it the player's input.
--
-- Positions are LOCAL to the plot, like LandGrid and BuildGrid: (0, 0) is
-- the plot's middle and -Z is the front (the street). The camera looks at a
-- focus point on the floor from `distance` studs away, tilted down PITCH
-- degrees, from one of four sides. `turns` counts quarter turns to the right
-- (0 looks from the street into the cinema, along +Z). It turns in quarter
-- turns because the grid does: "rotate item" then always looks the same on
-- screen. Free orbit is [Release] if playtests ask for it.

local BuildView = {}

export type View = {
	x: number, -- focus point on the floor, plot-local studs
	z: number,
	-- Quarter turns to the right. Not wrapped (5 is side 1), so a turn from
	-- side 3 to side 0 animates the short way; BuildView.side wraps it.
	turns: number,
	distance: number, -- studs from the focus point to the camera
}

export type Limits = {
	halfWidth: number, -- the focus point stays over the plot
	halfDepth: number,
	minDistance: number,
	maxDistance: number,
}

BuildView.PITCH = 55 -- degrees down from level
BuildView.MIN_DISTANCE = 30
BuildView.MAX_DISTANCE = 140
BuildView.FIT = 1.1 -- framing distance per stud of land shown (BuildView.frame)

-- For each side: the floor direction the camera looks along, then the
-- screen's right on the floor. Exact numbers, so panning never drifts.
-- Turning right faces what was on the right: each side's right is the next
-- side's forward.
local DIRECTIONS: { { number } } = {
	{ 0, 1, -1, 0 }, -- side 0: from the street, looking along +Z
	{ -1, 0, 0, -1 },
	{ 0, -1, 1, 0 },
	{ 1, 0, 0, 1 },
}

local function clampNumber(value: number, low: number, high: number): number
	if value ~= value then
		return low -- NaN from bad input: never let it reach the camera
	end
	return math.clamp(value, low, high)
end

function BuildView.limits(halfWidth: number, halfDepth: number): Limits
	return {
		halfWidth = halfWidth,
		halfDepth = halfDepth,
		minDistance = BuildView.MIN_DISTANCE,
		maxDistance = BuildView.MAX_DISTANCE,
	}
end

-- Keeps the focus over the plot and the distance inside the zoom limits.
-- Changes `view`.
function BuildView.clamp(limits: Limits, view: View)
	view.x = clampNumber(view.x, -limits.halfWidth, limits.halfWidth)
	view.z = clampNumber(view.z, -limits.halfDepth, limits.halfDepth)
	view.distance = clampNumber(view.distance, limits.minDistance, limits.maxDistance)
end

function BuildView.new(limits: Limits, x: number, z: number, distance: number?): View
	local view: View = {
		x = x,
		z = z,
		turns = 0,
		distance = distance or (limits.minDistance + limits.maxDistance) / 2,
	}
	BuildView.clamp(limits, view)
	return view
end

-- The side the camera looks from, 0 to 3.
function BuildView.side(view: View): number
	return view.turns % 4
end

-- (forward x, forward z, right x, right z) on the floor for a side.
function BuildView.directions(side: number): (number, number, number, number)
	local row = DIRECTIONS[(side % 4) + 1]
	return row[1], row[2], row[3], row[4]
end

-- Moves the focus `right` studs along the screen's right and `forward` studs
-- along the floor away from the camera, then keeps it over the plot.
-- Changes `view`.
function BuildView.pan(limits: Limits, view: View, right: number, forward: number)
	local fx, fz, rx, rz = BuildView.directions(BuildView.side(view))
	view.x += right * rx + forward * fx
	view.z += right * rz + forward * fz
	BuildView.clamp(limits, view)
end

-- Multiplies the distance by `factor` (below 1 comes closer), inside the
-- limits. Changes `view`.
function BuildView.zoom(limits: Limits, view: View, factor: number)
	view.distance *= factor
	BuildView.clamp(limits, view)
end

-- `steps` quarter turns: 1 turns right, -1 turns left. Changes `view`.
function BuildView.turn(view: View, steps: number)
	view.turns += steps
end

-- Turns `view` the short way (at most a half turn) to look from `side`.
-- Changes `view`.
function BuildView.turnTo(view: View, side: number)
	local steps = (side - BuildView.side(view)) % 4
	view.turns += if steps == 3 then -1 else steps
end

-- The side to look from to see the front of an item turned `rotation`
-- (BuildGrid's turns: 0 faces the street, -Z; 1 faces -X; 2 the back, +Z;
-- 3 +X), as the street side sees the starter's screen. From any other side
-- a screen is a thin line: a ghost put on a side room's edge was easy to
-- miss (PR 65 test, step 4; D-065).
function BuildView.sideFacing(rotation: number): number
	return (4 - rotation % 4) % 4
end

-- The camera's turn in radians, for animating between sides.
function BuildView.angle(turns: number): number
	return turns * math.pi / 2
end

-- How many studs one pixel covers at the focus point, across the screen.
function BuildView.studsPerPixel(distance: number, fieldOfView: number, viewportHeight: number): number
	if viewportHeight <= 0 then
		return 0
	end
	return 2 * distance * math.tan(math.rad(fieldOfView) / 2) / viewportHeight
end

-- A finger (or the right mouse button) dragged `dx`, `dy` pixels grabs the
-- floor: the floor follows it, so the camera moves the other way. Returns
-- the pan (right, forward) in studs. Screen Y grows downwards, and the
-- tilted floor is longer on screen than across it (1 / sin(pitch)).
function BuildView.dragPan(dx: number, dy: number, studsPerPixel: number, pitch: number?): (number, number)
	local tilt = math.sin(math.rad(pitch or BuildView.PITCH))
	return -dx * studsPerPixel, dy * studsPerPixel / tilt
end

-- From the focus point to the camera, for a turn of `angle` radians:
-- (dx, dy, dz) in plot-local studs.
function BuildView.eyeOffset(angle: number, distance: number, pitch: number?): (number, number, number)
	local tilt = math.rad(pitch or BuildView.PITCH)
	local across = distance * math.cos(tilt)
	return math.sin(angle) * across, distance * math.sin(tilt), -math.cos(angle) * across
end

-- Where the camera starts: the middle of the land you own, far enough back
-- to show all of it. `centres` are the owned tiles' middles (LandGrid
-- tileCenter). Returns x, z and the distance.
function BuildView.frame(
	limits: Limits,
	centres: { { x: number, z: number } },
	tileSize: number
): (number, number, number)
	if #centres == 0 then
		return 0, 0, limits.maxDistance
	end
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, centre in centres do
		minX = math.min(minX, centre.x)
		maxX = math.max(maxX, centre.x)
		minZ = math.min(minZ, centre.z)
		maxZ = math.max(maxZ, centre.z)
	end
	local span = math.max(maxX - minX, maxZ - minZ) + tileSize
	local distance = clampNumber(span * BuildView.FIT, limits.minDistance, limits.maxDistance)
	return (minX + maxX) / 2, (minZ + maxZ) / 2, distance
end

-- One axis of a ray-box test: narrows the ray's [enter, leave] stretch to
-- where it is between -half and half on this axis.
local function slab(
	origin: number,
	direction: number,
	half: number,
	enter: number,
	leave: number
): (number, number)
	if math.abs(direction) < 1e-9 then
		if math.abs(origin) > half then
			return 1, 0 -- parallel to this axis and outside the box: no hit
		end
		return enter, leave
	end
	local near = (-half - origin) / direction
	local far = (half - origin) / direction
	if near > far then
		near, far = far, near
	end
	return math.max(enter, near), math.min(leave, far)
end

-- Whether a ray hits a box, both in the box's own space (its middle at
-- 0, 0, 0): the ray's origin and direction, then the box's half sizes. Only
-- ahead of the origin counts. A finger on the ghost grabs it (05-UI.md 5.5).
function BuildView.rayHitsBox(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	hx: number,
	hy: number,
	hz: number
): boolean
	local enter, leave = slab(ox, dx, hx, 0, math.huge)
	enter, leave = slab(oy, dy, hy, enter, leave)
	enter, leave = slab(oz, dz, hz, enter, leave)
	return enter <= leave
end

-- Where a dragged ghost's middle cell goes: it keeps its offset from the
-- finger, in whole cells (so it never jumps to the finger), and stays on a
-- grid of `cols` x `rows` cells. The finger went from cell (fromX, fromZ) to
-- (toX, toZ); the ghost's middle was on (aimX, aimZ).
function BuildView.dragCell(
	aimX: number,
	aimZ: number,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	cols: number,
	rows: number
): (number, number)
	return clampNumber(aimX + toX - fromX, 0, cols - 1), clampNumber(aimZ + toZ - fromZ, 0, rows - 1)
end

-- A straight line on the floor, in grid cells: x0 == x1 runs along z,
-- z0 == z1 runs along x.
-- A land price tag on screen (BuildLand): its middle and size in screen
-- pixels, how far it is from the camera, and whether it is on screen.
export type TagSpot = {
	x: number,
	y: number,
	depth: number,
	onScreen: boolean,
	width: number,
	height: number,
}

-- A box on screen, in pixels; math.huge for an edge that runs off screen.
-- `lift`: a tag it would cover from below its top edge moves up over that
-- edge instead of hiding (BuildView.tagLifts: the catalog drawer).
export type ScreenBox = { x0: number, y0: number, x1: number, y1: number, lift: boolean? }

local function overlaps(a: ScreenBox, b: ScreenBox, gap: number): boolean
	return a.x0 < b.x1 + gap and b.x0 < a.x1 + gap and a.y0 < b.y1 + gap and b.y0 < a.y1 + gap
end

-- How far up, in pixels, each land price tag moves to stay over the boxes
-- marked `lift` (the catalog drawer at the bottom): a tag whose bottom edge
-- reaches into one by no more than `most` px rises until it sits `gap` px
-- over its top edge, so it can still be read and tapped; one further down
-- stays put (and visibleTags hides it). Before this, every tag the drawer
-- touched hid, and the playtest tapped the tile's floor instead (playtest
-- 2026-12-24, finding 6). One number per spot in the spots' order, 0 for
-- most; visibleTags then judges the tags where they moved to.
function BuildView.tagLifts(spots: { TagSpot }, keepOut: { ScreenBox }, most: number, gap: number): { number }
	local lifts: { number } = {}
	for index, spot in spots do
		local lift = 0
		if spot.onScreen then
			local left, right = spot.x - spot.width / 2, spot.x + spot.width / 2
			local bottom = spot.y + spot.height / 2
			for _, box in keepOut do
				if
					box.lift
					and left < box.x1
					and box.x0 < right
					and bottom + gap > box.y0
					and spot.y < box.y1
				then
					lift = math.max(lift, bottom + gap - box.y0)
				end
			end
			if lift > most then
				lift = 0
			end
		end
		lifts[index] = lift
	end
	return lifts
end

-- Where the screen's top row keeps land price tags out, in window pixels:
-- each thing drawn there (`drawn`: build mode's UNDO, turn and DONE buttons,
-- the cash pill) grown by `margin` and reaching up to the window's top
-- edge, and the two ends of Roblox's top bar outside its free stretch `free`
-- (where Roblox's own buttons sit), down to the bar's bottom edge `barBottom`,
-- and the window's top edge: a tag reaching past it showed cut in half, its
-- price above the window (PR 71 Studio test). Nil `free` (not measured yet):
-- all of Roblox's bar. Nothing else in the row: a band the window's whole
-- width hid 4 of 6 tags on a 416-pixel window, about as short as a phone held
-- sideways (PR 66 Studio test).
function BuildView.topRow(
	drawn: { ScreenBox },
	free: { x0: number, x1: number }?,
	barBottom: number,
	margin: number
): { ScreenBox }
	local huge = math.huge
	local out: { ScreenBox } = {}
	for _, box in drawn do
		table.insert(out, { x0 = box.x0 - margin, y0 = -huge, x1 = box.x1 + margin, y1 = box.y1 + margin })
	end
	if free and free.x1 > free.x0 then
		table.insert(out, { x0 = -huge, y0 = -huge, x1 = free.x0 + margin, y1 = barBottom + margin })
		table.insert(out, { x0 = free.x1 - margin, y0 = -huge, x1 = huge, y1 = barBottom + margin })
		table.insert(out, { x0 = -huge, y0 = -huge, x1 = huge, y1 = 0 })
	else
		table.insert(out, { x0 = -huge, y0 = -huge, x1 = huge, y1 = barBottom + margin })
	end
	return out
end

-- Which land price tags to show, one boolean per spot in the spots' order
-- (placing test, finding 2: far tags piled up and ran under the HUD). From
-- the nearest tag out, a tag hides when it is off screen, overlaps one of
-- the `keepOut` boxes (the top bars, the chat window, the catalog drawer,
-- the action bar: what would hide it or take its tap), or comes within
-- `gap` pixels of a nearer tag that shows.
function BuildView.visibleTags(spots: { TagSpot }, keepOut: { ScreenBox }, gap: number): { boolean }
	local order: { number } = {}
	local shown: { boolean } = {}
	for index in spots do
		table.insert(order, index)
		table.insert(shown, false)
	end
	table.sort(order, function(a: number, b: number): boolean
		local depthA, depthB = spots[a].depth, spots[b].depth
		if depthA ~= depthB then
			return depthA < depthB
		end
		return a < b
	end)
	local kept: { ScreenBox } = {}
	for _, index in order do
		local spot = spots[index]
		local box: ScreenBox = {
			x0 = spot.x - spot.width / 2,
			y0 = spot.y - spot.height / 2,
			x1 = spot.x + spot.width / 2,
			y1 = spot.y + spot.height / 2,
		}
		local show = spot.onScreen
		if show then
			for _, out in keepOut do
				if overlaps(box, out, 0) then
					show = false
					break
				end
			end
		end
		if show then
			for _, other in kept do
				if overlaps(box, other, gap) then
					show = false
					break
				end
			end
		end
		if show then
			table.insert(kept, box)
		end
		shown[index] = show
	end
	return shown
end

export type Line = { x0: number, z0: number, x1: number, z1: number }

-- Pieces [from, to] of a row of steps `size` cells long, where `drawn[i]`
-- says whether step i is drawn; steps that touch join into one piece.
local function runs(drawn: { boolean }, size: number): { { number } }
	local pieces: { { number } } = {}
	local start: number? = nil
	for i = 1, #drawn + 1 do
		local on = drawn[i] == true
		if on and start == nil then
			start = (i - 1) * size
		elseif not on and start ~= nil then
			table.insert(pieces, { start, (i - 1) * size })
			start = nil
		end
	end
	return pieces
end

-- The grid build mode draws on the land you own (05-UI.md 5.1 step 3): a
-- line along every cell edge that touches a tile you own, joined into as few
-- straight lines as draw it. `isOwned(col, row)` says whether land tile
-- (col, row) is yours (1-based, as LandGrid counts them); the plot is
-- `tileCols` x `tileRows` tiles of `cellsPerTile` x `cellsPerTile` cells.
function BuildView.gridLines(
	isOwned: (col: number, row: number) -> boolean,
	tileCols: number,
	tileRows: number,
	cellsPerTile: number
): { Line }
	local lines: { Line } = {}
	local function owned(col: number, row: number): boolean
		return col >= 1 and col <= tileCols and row >= 1 and row <= tileRows and isOwned(col, row)
	end
	-- Lines along z, one at each cell edge x = k: drawn beside a tile you own,
	-- on either side of the line.
	for k = 0, tileCols * cellsPerTile do
		local left, right = (k - 1) // cellsPerTile + 1, k // cellsPerTile + 1
		local drawn: { boolean } = {}
		for row = 1, tileRows do
			table.insert(drawn, owned(left, row) or owned(right, row))
		end
		for _, piece in runs(drawn, cellsPerTile) do
			table.insert(lines, { x0 = k, z0 = piece[1], x1 = k, z1 = piece[2] })
		end
	end
	-- Lines along x, one at each cell edge z = k.
	for k = 0, tileRows * cellsPerTile do
		local above, below = (k - 1) // cellsPerTile + 1, k // cellsPerTile + 1
		local drawn: { boolean } = {}
		for col = 1, tileCols do
			table.insert(drawn, owned(col, above) or owned(col, below))
		end
		for _, piece in runs(drawn, cellsPerTile) do
			table.insert(lines, { x0 = piece[1], z0 = k, x1 = piece[2], z1 = k })
		end
	end
	return lines
end

return table.freeze(BuildView)
