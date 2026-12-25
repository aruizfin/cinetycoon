--!strict
-- The cinema's light (D-085, docs/35-CINEMA-LIGHTING.md). Pure: no Roblox
-- APIs and no requires, so the unit tests (tests/CinemaLight.spec) run it.
-- Colours are { r, g, b } from 0 to 255: the server (IslandGreybox) and the
-- client (CinemaLightController) turn them into Color3.
--
-- Three parts:
-- * LOOKS: the light the server sets when it builds the island. ACTIVE picks
--   one. "evening" (D-085): a warm, low sun with long shadows and a pink
--   haze, bright enough to build and read from the zoomed-out camera.
--   "classic" is the sunny afternoon the game had before D-085: set
--   ACTIVE = "classic" to go back; it also turns off the two parts below.
-- * Lights down: while a screen's film plays, a player who is in that
--   screen's room sees the room go dark: a ceiling over it, the light around
--   them dimmed, and the picture lighting the seats. Rooms have no roofs, and
--   only a solid ceiling seen from under it makes a room dark (an invisible
--   one casts no shadow, and the sky still fills the room), so the ceiling
--   is there only while the camera is under it. It reaches past the room
--   (COVER): the camera hangs about 13 studs behind the player, outside the
--   room when they stand in its back row. All of it is on that player's
--   screen only: Lighting a client changes stays on that client, so cinemas
--   with films at other times, and other players, are not touched.
-- * Work light: build mode keeps the look's sun but lifts the light and
--   takes out the orange, so paint colours read true.

local CinemaLight = {}

export type RGB = { number }

-- The values the client mixes on the fly (lights down, work light).
export type Mix = {
	brightness: number, -- Lighting.Brightness: the sun
	ambient: RGB, -- Lighting.Ambient
	outdoorAmbient: RGB, -- Lighting.OutdoorAmbient: the sky's light
	colorShiftTop: RGB, -- Lighting.ColorShift_Top: the sun's colour
	exposure: number, -- Lighting.ExposureCompensation
	diffuseScale: number, -- Lighting.EnvironmentDiffuseScale: light from the sky box
	specularScale: number, -- Lighting.EnvironmentSpecularScale
	tint: RGB, -- the colour correction's TintColor
	saturation: number,
	contrast: number,
	atmosphereColor: RGB,
	haze: number,
	glare: number,
}

export type Look = {
	clockTime: number,
	latitude: number, -- Lighting.GeographicLatitude: with clockTime, where the sun stands
	mix: Mix,
	atmosphere: { density: number, offset: number, decay: RGB },
	bloom: { intensity: number, size: number, threshold: number },
	rays: { intensity: number, spread: number },
	clouds: { cover: number, density: number, color: RGB },
	lightsDown: boolean, -- screen rooms go dark during their films
	work: Mix?, -- build mode's light (nil: build mode keeps the look)
}

-- THE LOOKS ---------------------------------------------------------------------

local LOOKS: { [string]: Look } = {
	-- The sunny afternoon of PR 29 (2026-12-06 to D-085), value for value,
	-- with the place's own exposure, latitude and sky light written down.
	classic = {
		clockTime = 14.5,
		latitude = 0,
		mix = {
			brightness = 2.2,
			ambient = { 78, 74, 92 },
			outdoorAmbient = { 146, 140, 160 },
			colorShiftTop = { 255, 236, 214 },
			exposure = 0,
			diffuseScale = 1,
			specularScale = 1,
			tint = { 255, 251, 244 },
			saturation = 0.12,
			contrast = 0.06,
			atmosphereColor = { 200, 216, 236 },
			haze = 1.2,
			glare = 0.1,
		},
		atmosphere = { density = 0.22, offset = 0.25, decay = { 104, 118, 150 } },
		bloom = { intensity = 0.7, size = 24, threshold = 1.5 },
		rays = { intensity = 0.04, spread = 0.5 },
		clouds = { cover = 0.55, density = 0.5, color = { 255, 255, 255 } },
		lightsDown = false,
		work = nil,
	},
	-- D-085, tuned in Studio on 2026-12-25 against today, dusk and night
	-- (/mnt/project-files/lighting/pictures). The sun stands about 11 degrees
	-- up: at 6 the zoomed-out camera, which looks down at floors, went too
	-- dark. Clock 6.75 at latitude 41.73 puts that low sun on the side the
	-- first plot's front faces (the plots face the plaza, so a low sun
	-- lights half of the fronts and backlights the rest whatever we pick).
	-- Nobody sees the clock: it only places the sun.
	evening = {
		clockTime = 6.75,
		latitude = 41.73,
		mix = {
			brightness = 2.3,
			ambient = { 84, 70, 98 },
			outdoorAmbient = { 146, 122, 150 },
			colorShiftTop = { 255, 168, 108 },
			exposure = 0,
			diffuseScale = 1,
			specularScale = 1,
			tint = { 255, 234, 216 },
			saturation = 0.16,
			contrast = 0.1,
			atmosphereColor = { 255, 184, 150 },
			haze = 2,
			glare = 0.45,
		},
		atmosphere = { density = 0.3, offset = 0.12, decay = { 140, 86, 124 } },
		-- A threshold over what a white wall in this sun reaches: at 1.35 the
		-- cream walls glowed, at 1.8 only lamps, neon and stars do.
		bloom = { intensity = 0.7, size = 24, threshold = 1.8 },
		rays = { intensity = 0.08, spread = 0.7 },
		clouds = { cover = 0.5, density = 0.45, color = { 255, 200, 180 } },
		lightsDown = true,
		-- The same sun, the sky's light lifted, the orange taken out.
		work = {
			brightness = 2.6,
			ambient = { 92, 88, 102 },
			outdoorAmbient = { 156, 152, 164 },
			colorShiftTop = { 255, 236, 214 },
			exposure = 0.15,
			diffuseScale = 1,
			specularScale = 1,
			tint = { 255, 251, 244 },
			saturation = 0.12,
			contrast = 0.06,
			atmosphereColor = { 214, 206, 214 },
			haze = 1.3,
			glare = 0.2,
		},
	},
}
CinemaLight.LOOKS = LOOKS

-- The look the game uses. "classic" brings back the sunny afternoon.
CinemaLight.ACTIVE = "evening"

function CinemaLight.active(): Look
	return LOOKS[CinemaLight.ACTIVE] or LOOKS.classic
end

-- LIGHTS DOWN ------------------------------------------------------------------

-- How far the light around the camera goes down in a dark room (tuned in
-- Studio: the film glows, the ceiling is black, the seats and guests stay
-- easy to see in deep red).
CinemaLight.DOWN = {
	exposure = -0.96, -- added to ExposureCompensation
	brightness = 0.52, -- times the sun's Brightness
	outdoorAmbient = 0.72, -- of the way to black
	ambient = 0.6, -- of the way to black
	diffuseScale = 0.16, -- times EnvironmentDiffuseScale: the sky's light in the room
	specularScale = 0.4, -- times EnvironmentSpecularScale
}

-- The film lights its audience: a SurfaceLight on the picture, at this
-- brightness when the lights are all the way down. It reaches `reach` times
-- as far as its room is deep, `least` to `most` studs (the most a Roblox
-- light reaches): at the starter's 34 studs, the back of a deep room and the
-- seats on its balcony were black.
CinemaLight.SCREEN_LIGHT = {
	brightness = 1.4,
	reach = 1.36,
	least = 34,
	most = 60,
	angle = 85,
	color = { 210, 200, 255 },
}

-- A projector's beam keeps this share of its light with the lights all the
-- way down. It was made for rooms in daylight; in the dark, seen from close
-- by, it washed out the film and the wall behind it. At half it still did.
CinemaLight.BEAM = 0.3

-- The ceiling: a dark slab just over the walls, and a skirt down each side
-- to this many studs over the floor, so a low sun can't slip in over a wall.
CinemaLight.CEILING = { color = { 26, 20, 36 }, thickness = 0.8, skirtDownTo = 8, overWalls = 0.7 }

-- Studs the ceiling reaches past its room on every side: further than the
-- camera hangs behind a player (about 13), so it is over the camera, and
-- its skirt behind it, wherever in the room the player stands.
CinemaLight.COVER = 18

-- How far inside the ceiling's edges, and under it, the camera has to be:
-- `start` for the lights to go down, `stay` for them to stay down, so a
-- camera moving along an edge doesn't blink.
CinemaLight.UNDER = { start = 2, stay = 0.3 }

-- Seconds for the lights to go all the way down, back up, and for the
-- work light to come on or go.
CinemaLight.SECONDS = { down = 1.5, up = 0.8, work = 0.5 }

-- Mixes `base` (the light as the server set it) toward the work light by
-- `work` (0 to 1), then takes the lights down by `down` (0 to 1).
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function lerpRGB(a: RGB, b: RGB, t: number): RGB
	return { lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t) }
end

function CinemaLight.mix(base: Mix, work: Mix?, workAmount: number, down: number): Mix
	local w = math.clamp(workAmount, 0, 1)
	local d = math.clamp(down, 0, 1)
	local m: Mix = table.clone(base)
	if work and w > 0 then
		m.brightness = lerp(base.brightness, work.brightness, w)
		m.ambient = lerpRGB(base.ambient, work.ambient, w)
		m.outdoorAmbient = lerpRGB(base.outdoorAmbient, work.outdoorAmbient, w)
		m.colorShiftTop = lerpRGB(base.colorShiftTop, work.colorShiftTop, w)
		m.exposure = lerp(base.exposure, work.exposure, w)
		m.diffuseScale = lerp(base.diffuseScale, work.diffuseScale, w)
		m.specularScale = lerp(base.specularScale, work.specularScale, w)
		m.tint = lerpRGB(base.tint, work.tint, w)
		m.saturation = lerp(base.saturation, work.saturation, w)
		m.contrast = lerp(base.contrast, work.contrast, w)
		m.atmosphereColor = lerpRGB(base.atmosphereColor, work.atmosphereColor, w)
		m.haze = lerp(base.haze, work.haze, w)
		m.glare = lerp(base.glare, work.glare, w)
	end
	if d > 0 then
		local dim = CinemaLight.DOWN
		local black = { 0, 0, 0 }
		m.exposure += dim.exposure * d
		m.brightness *= lerp(1, dim.brightness, d)
		m.outdoorAmbient = lerpRGB(m.outdoorAmbient, black, dim.outdoorAmbient * d)
		m.ambient = lerpRGB(m.ambient, black, dim.ambient * d)
		m.diffuseScale *= lerp(1, dim.diffuseScale, d)
		m.specularScale *= lerp(1, dim.specularScale, d)
	end
	return m
end

-- What a projector's beam keeps of its brightness with the lights down by
-- `down` (0 to 1).
function CinemaLight.beam(down: number): number
	return lerp(1, CinemaLight.BEAM, math.clamp(down, 0, 1))
end

-- Moves `current` toward `target` (0 or 1) over `seconds` for the whole way.
function CinemaLight.approach(current: number, target: number, dt: number, seconds: number): number
	if seconds <= 0 then
		return target
	end
	local step = dt / seconds
	if current < target then
		return math.min(target, current + step)
	end
	return math.max(target, current - step)
end

-- THE ROOMS ---------------------------------------------------------------------

-- A screen's room is the box over its picture and the seats in front of it,
-- in the screen's own frame: `s` across (along the picture's RightVector)
-- and `a` ahead of the picture, out of its front, where its audience sits.
-- Units are studs; `x`, `z` are the world's.
export type Screen = {
	x: number, -- the picture's middle
	z: number,
	dx: number, -- the way the picture faces (its LookVector), flat
	dz: number,
	halfWidth: number, -- half the picture's width
	level: number, -- its floor (D-037: -1 the basement, 0 the ground, 1 to 3 up)
}
-- A seating item: where its middle is, its floor, the way it faces (nil:
-- any way) and how far it reaches to each side of its middle (nil: 0).
export type Seat = { x: number, z: number, level: number, dx: number?, dz: number?, half: number? }
-- A wall piece: where its middle is, the way it runs (either way along it),
-- how far it reaches from its middle, and its floor.
export type Wall = { x: number, z: number, dx: number, dz: number, half: number, level: number }
export type Box = { left: number, right: number, back: number, front: number, top: number }

-- Studs a room reaches where no wall closes it: past the picture's sides
-- and its seats (a screen fills 40 studs of the two land tiles, 64, its room
-- takes: 12 each side), and past the last row's middle, towards the way in.
-- `back` is behind the picture.
local PAD = { side = 12, back = 3, front = 6 }
-- A wall up to this far past the seats closes the room there (behind the
-- last row there is room for stairs or a projector), once the pieces up to
-- it cover WALL_SHARE of that side.
local WALL_REACH = { side = 16, front = 24 }
local WALL_SHARE = 0.5
local MAX_AHEAD = 90 -- a seat further ahead than this is in another room
local REACH = 16 -- a seat this far past the picture's side still watches it
CinemaLight.PAD = PAD
CinemaLight.WALL_REACH = WALL_REACH
CinemaLight.MAX_AHEAD = MAX_AHEAD
CinemaLight.REACH = REACH

-- Where (x, z) is in `screen`'s frame: across, ahead.
function CinemaLight.toScreen(screen: Screen, x: number, z: number): (number, number)
	local ox, oz = x - screen.x, z - screen.z
	return ox * -screen.dz + oz * screen.dx, ox * screen.dx + oz * screen.dz
end

-- A piece of wall on one side of a room: how far out it stands and how much
-- of that side it covers.
type Piece = { at: number, covers: number }

-- How far out the wall that closes one side of a room stands, or nil: from
-- the nearest piece out, until the pieces cover WALL_SHARE of the side's
-- `length`. So a wall with a door in it counts, and a short piece by the
-- aisle doesn't.
local function wallAt(pieces: { Piece }, length: number): number?
	table.sort(pieces, function(p: Piece, q: Piece): boolean
		return p.at < q.at
	end)
	local covered = 0
	for _, piece in pieces do
		covered += piece.covers
		if covered >= length * WALL_SHARE then
			return piece.at
		end
	end
	return nil
end

-- How much of [from, to] a piece reaching `half` each way from `middle` covers.
local function covers(middle: number, half: number, from: number, to: number): number
	return math.max(0, math.min(middle + half, to) - math.max(middle - half, from))
end

-- The box of `screen`'s room: its picture's width and the seats it got, out
-- to the walls round them on the screen's floor (WALL_REACH), or padded
-- where no wall is near.
local function boxOf(screen: Screen, seats: { Seat }, walls: { Wall }): Box
	local left: number = -screen.halfWidth
	local right: number = screen.halfWidth
	local front: number = 0
	local top: number = screen.level
	for _, seat in seats do
		local s: number, a: number = CinemaLight.toScreen(screen, seat.x, seat.z)
		local half: number = seat.half or 0
		left = math.min(left, s - half)
		right = math.max(right, s + half)
		front = math.max(front, a)
		top = math.max(top, seat.level)
	end
	local onLeft: { Piece } = {}
	local onRight: { Piece } = {}
	local atFront: { Piece } = {}
	for _, wall in walls do
		if wall.level == screen.level then
			local s: number, a: number = CinemaLight.toScreen(screen, wall.x, wall.z)
			if math.abs(wall.dx * screen.dx + wall.dz * screen.dz) > 0.7 then
				-- It runs away from the picture: a side wall.
				local share = covers(a, wall.half, 0, front)
				if share > 0 and s >= right and s <= right + WALL_REACH.side then
					table.insert(onRight, { at = s, covers = share })
				elseif share > 0 and s <= left and s >= left - WALL_REACH.side then
					table.insert(onLeft, { at = -s, covers = share })
				end
			elseif a > front and a <= front + WALL_REACH.front then
				-- It runs along the picture, behind the last row.
				local share = covers(s, wall.half, -screen.halfWidth, screen.halfWidth)
				if share > 0 then
					table.insert(atFront, { at = a, covers = share })
				end
			end
		end
	end
	return {
		left = -(wallAt(onLeft, front) or PAD.side - left),
		right = wallAt(onRight, front) or right + PAD.side,
		back = -PAD.back,
		front = wallAt(atFront, 2 * screen.halfWidth) or front + PAD.front,
		top = top,
	}
end

-- Gives each seat the nearest screen it watches (in front of the picture,
-- not too far to the side, on the screen's floor or on a balcony above it,
-- as Showtimes.assignScreens sees a floor below, and with the picture ahead
-- of the seat, so a bench facing away is not in it), then makes each screen's
-- box. It ends at the room's walls, so an aisle along a wall is in the room
-- and the corridor behind the wall is not. `top` is the highest floor a seat
-- of it stands on (the screen's own when none is up). A screen with no seats
-- has no room (nil): nobody watches there.
function CinemaLight.rooms(screens: { Screen }, seats: { Seat }, walls: { Wall }?): { [number]: Box }
	local got: { { Seat } } = {}
	for index = 1, #screens do
		got[index] = {}
	end
	for _, seat in seats do
		local best, bestDistance = 0, math.huge
		for index, screen in screens do
			local s: number, a: number = CinemaLight.toScreen(screen, seat.x, seat.z)
			local floorOk = seat.level == screen.level or (seat.level > screen.level and screen.level >= 0)
			local dx, dz = seat.dx, seat.dz
			local facesIt = dx == nil or dz == nil or (screen.x - seat.x) * dx + (screen.z - seat.z) * dz > 0
			local near = a > 0 and a <= MAX_AHEAD and math.abs(s) <= screen.halfWidth + REACH
			if floorOk and facesIt and near then
				local distance = s * s + a * a
				if distance < bestDistance then
					best, bestDistance = index, distance
				end
			end
		end
		if best > 0 then
			table.insert(got[best], seat)
		end
	end
	local boxes: { [number]: Box } = {}
	for index, screen in screens do
		if #got[index] > 0 then
			boxes[index] = boxOf(screen, got[index], walls or {})
		end
	end
	return boxes
end

-- Whether a point at (s, a) in a screen's frame is over its room's box, or
-- at most `past` studs outside it.
function CinemaLight.inside(box: Box, s: number, a: number, past: number?): boolean
	local p = past or 0
	return s >= box.left - p and s <= box.right + p and a >= box.back - p and a <= box.front + p
end

-- What a room's ceiling covers: the room and COVER studs round it.
function CinemaLight.cover(box: Box): Box
	local past = CinemaLight.COVER
	return {
		left = box.left - past,
		right = box.right + past,
		back = box.back - past,
		front = box.front + past,
		top = box.top,
	}
end

-- Studs the film's light reaches in a room (SCREEN_LIGHT).
function CinemaLight.filmRange(box: Box): number
	local light = CinemaLight.SCREEN_LIGHT
	return math.clamp(box.front * light.reach, light.least, light.most)
end

-- Whether a camera at (s, a) in the screen's frame, `below` studs under the
-- ceiling, is under it (`cover`: CinemaLight.cover). `dark`: the lights are
-- down already, or on their way, so the camera may be nearer the edges.
function CinemaLight.under(cover: Box, s: number, a: number, below: number, dark: boolean): boolean
	local margin = if dark then CinemaLight.UNDER.stay else CinemaLight.UNDER.start
	return below >= margin and CinemaLight.inside(cover, s, a, -margin)
end

-- Whether the lights go down: the film is on, the player is in the room, the
-- camera is under its ceiling, the look has lights down, and the player isn't
-- building.
function CinemaLight.wantsDown(
	look: Look,
	filmOn: boolean,
	inRoom: boolean,
	under: boolean,
	building: boolean
): boolean
	return look.lightsDown and filmOn and inRoom and under and not building
end

return CinemaLight
