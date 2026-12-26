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
-- The camera aims this much of its distance nearer than the focus point, so
-- the focus sits above the middle of the screen, in the middle of what the
-- catalog at the bottom leaves visible (BuildCamera, aimPoint).
BuildView.LOOK_AHEAD = 0.2
BuildView.FRAME_TRIES = 4 -- centring passes at each distance (frameTags)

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

-- The floor point the camera aims at for focus (x, z), turned `angle`
-- radians, from `distance` studs: LOOK_AHEAD of the distance back towards
-- the camera. BuildCamera aims there, and project() works from it.
function BuildView.aimPoint(x: number, z: number, angle: number, distance: number): (number, number)
	local ahead = distance * BuildView.LOOK_AHEAD
	return x + math.sin(angle) * ahead, z - math.cos(angle) * ahead
end

-- The camera's lens: its vertical field of view in degrees and the window's
-- size in pixels (Camera.FieldOfView and ViewportSize).
export type Lens = { fieldOfView: number, width: number, height: number }

-- Where plot-local point (px, py, pz) shows on screen with the camera at
-- `view`, placed as BuildCamera places it (`py`: studs over the floor the
-- camera looks at): pixels from the window's top left, as
-- Camera:WorldToViewportPoint gives them, and how far in front of the
-- camera it is (0 or less: behind it).
function BuildView.project(
	view: View,
	lens: Lens,
	px: number,
	py: number,
	pz: number
): (number, number, number)
	local angle = BuildView.angle(view.turns)
	local distance = math.max(view.distance, 1e-6)
	local lookX, lookZ = BuildView.aimPoint(view.x, view.z, angle, distance)
	local dx, dy, dz = BuildView.eyeOffset(angle, distance)
	-- The camera's axes, as CFrame.lookAt builds them with the floor's up:
	-- forward (towards the aim point), right = forward x up, up = right x forward.
	local fx, fy, fz = -dx / distance, -dy / distance, -dz / distance
	local across = math.max(math.sqrt(fx * fx + fz * fz), 1e-9)
	local rx, rz = -fz / across, fx / across
	local ux, uy, uz = -fy * rz, fx * rz - fz * rx, fy * rx
	local vx, vy, vz = px - (lookX + dx), py - dy, pz - (lookZ + dz)
	local depth = vx * fx + vy * fy + vz * fz
	local right = vx * rx + vz * rz
	local up = vx * ux + vy * uy + vz * uz
	if depth <= 1e-6 then
		return lens.width / 2, lens.height / 2, depth
	end
	local scale = (lens.height / 2) / math.tan(math.rad(lens.fieldOfView) / 2)
	return lens.width / 2 + right / depth * scale, lens.height / 2 - up / depth * scale, depth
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

-- How far along a ray it enters a box, in lengths of its direction, both in
-- the box's own space (its middle at 0, 0, 0): the ray's origin and
-- direction, then the box's half sizes. 0 from inside it; nil when it
-- misses. Only ahead of the origin counts.
function BuildView.rayIntoBox(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	hx: number,
	hy: number,
	hz: number
): number?
	local enter, leave = slab(ox, dx, hx, 0, math.huge)
	enter, leave = slab(oy, dy, hy, enter, leave)
	enter, leave = slab(oz, dz, hz, enter, leave)
	return if enter <= leave then enter else nil
end

-- Whether a ray hits a box (rayIntoBox). A finger on the ghost grabs it
-- (05-UI.md 5.5).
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
	return BuildView.rayIntoBox(ox, oy, oz, dx, dy, dz, hx, hy, hz) ~= nil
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

-- A land price tag, for framing: where it floats (plot-local studs; `y`
-- over the floor the camera looks at), its size on screen in pixels, and
-- whether it comes first (it wears the FITS A SCREEN sign, D-065).
export type Tag = { x: number, y: number, z: number, width: number, height: number, first: boolean }

-- The tags as BuildLand would show them with the camera at `view`: their
-- spots, risen over the catalog's edge (tagLifts, with `most` and `gap` as
-- there), and which of them show (visibleTags).
function BuildView.tagSpots(
	view: View,
	lens: Lens,
	tags: { Tag },
	keepOut: { ScreenBox },
	most: number,
	gap: number
): ({ TagSpot }, { boolean })
	local spots: { TagSpot } = {}
	for _, tag in tags do
		local x, y, depth = BuildView.project(view, lens, tag.x, tag.y, tag.z)
		table.insert(spots, {
			x = x,
			y = y,
			depth = depth,
			onScreen = depth > 0 and x >= 0 and x <= lens.width and y >= 0 and y <= lens.height,
			width = tag.width,
			height = tag.height,
		})
	end
	local lifts = BuildView.tagLifts(spots, keepOut, most, gap)
	for index, spot in spots do
		spot.y -= lifts[index]
	end
	return spots, BuildView.visibleTags(spots, keepOut, gap)
end

-- The part of the screen the tags are centred in when framing: under the
-- lowest box hanging from the top (the top row's buttons, the cash pill,
-- Roblox's bar, the chat window), at most a third of the way down, and over
-- the highest box that tags rise over (the catalog's top edge).
function BuildView.tagRoom(keepOut: { ScreenBox }, lens: Lens): ScreenBox
	local top, bottom = 0, lens.height
	for _, box in keepOut do
		if box.lift then
			bottom = math.min(bottom, box.y0)
		elseif box.y0 == -math.huge and box.y1 < lens.height then
			top = math.max(top, math.min(box.y1, lens.height / 3))
		end
	end
	if bottom - top < lens.height / 4 then
		top, bottom = 0, lens.height
	end
	return { x0 = 0, y0 = top, x1 = lens.width, y1 = bottom }
end

-- Where the build camera looks so the land price tags can be read and
-- tapped, the ones wearing FITS A SCREEN first (round 3 playtest,
-- 2026-12-25, finding 3: at the opening zoom the back row's tags, one with
-- the sign, sat under the top row's buttons and hid). Tries `view` as it
-- is, then zoomed out and in by `notch` (over 1) at a time, up to the
-- limits, with the tags centred in `room` (tagRoom): out clears the HUD,
-- in pulls apart tags that cover each other. Of the tries that show the
-- most signed tags, then the most tags, the one nearest `view`'s zoom wins,
-- `view` itself on a tie: the camera moves only as much as it must. `most`
-- and `gap` as in tagSpots. Returns a new view, turned as `view` is.
function BuildView.frameTags(
	limits: Limits,
	view: View,
	lens: Lens,
	tags: { Tag },
	keepOut: { ScreenBox },
	room: ScreenBox,
	notch: number,
	most: number,
	gap: number
): View
	local wantFirst = 0
	for _, tag in tags do
		if tag.first then
			wantFirst += 1
		end
	end
	local function score(candidate: View): (number, number)
		local _, shown = BuildView.tagSpots(candidate, lens, tags, keepOut, most, gap)
		local first, all = 0, 0
		for index, show in shown do
			if show then
				all += 1
				if tags[index].first then
					first += 1
				end
			end
		end
		return first, all
	end
	-- Pans so the tags' boxes (with `onlyFirst`, the signed ones'), together,
	-- sit in the middle of `room`.
	local function centre(candidate: View, onlyFirst: boolean)
		for _ = 1, BuildView.FRAME_TRIES do
			local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
			for _, tag in tags do
				local x, y, depth = BuildView.project(candidate, lens, tag.x, tag.y, tag.z)
				if depth > 0 and (tag.first or not onlyFirst) then
					x0 = math.min(x0, x - tag.width / 2)
					x1 = math.max(x1, x + tag.width / 2)
					y0 = math.min(y0, y - tag.height / 2)
					y1 = math.max(y1, y + tag.height / 2)
				end
			end
			if x0 > x1 then
				return
			end
			local dx = (room.x0 + room.x1) / 2 - (x0 + x1) / 2
			local dy = (room.y0 + room.y1) / 2 - (y0 + y1) / 2
			if math.abs(dx) < 1 and math.abs(dy) < 1 then
				return
			end
			local perPixel = BuildView.studsPerPixel(candidate.distance, lens.fieldOfView, lens.height)
			local right, forward = BuildView.dragPan(dx, dy, perPixel)
			BuildView.pan(limits, candidate, right, forward)
		end
	end

	local start = table.clone(view)
	BuildView.clamp(limits, start)
	if #tags == 0 or not (notch > 1) then
		return start
	end
	local best = start
	local bestFirst, bestAll = score(start)
	local bestChange = 0
	if bestFirst == wantFirst and bestAll == #tags then
		return best
	end
	-- The distances to try: the start's, then out to the far limit and in
	-- to the near one, a notch at a time.
	local distances: { number } = { start.distance }
	for _, factor in { notch, 1 / notch } do
		local distance = start.distance
		for _ = 1, 64 do
			local nextDistance = math.clamp(distance * factor, limits.minDistance, limits.maxDistance)
			if math.abs(nextDistance - distance) < 1e-6 then
				break
			end
			distance = nextDistance
			table.insert(distances, distance)
		end
	end
	-- Centred on every tag; when only some wear the sign, also on those.
	local ways: { boolean } = if wantFirst > 0 and wantFirst < #tags then { false, true } else { false }
	for _, distance in distances do
		for _, onlyFirst in ways do
			local candidate = table.clone(start)
			candidate.distance = distance
			centre(candidate, onlyFirst)
			local first, all = score(candidate)
			local change = math.abs(math.log(distance / start.distance))
			if
				first > bestFirst
				or (first == bestFirst and all > bestAll)
				or (first == bestFirst and all == bestAll and change < bestChange - 1e-9)
			then
				best, bestFirst, bestAll, bestChange = candidate, first, all, change
			end
		end
	end
	return best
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
