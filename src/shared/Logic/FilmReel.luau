--!strict
-- FilmReel: the maths of the films that play on the screens during a show
-- and of the projectors that light them (Decision D-033;
-- docs/12-PROJECTOR-AND-FILMS.md). Pure: no Roblox APIs and no requires, so
-- the unit tests (tests/FilmReel.spec.luau) run it.
--   * the timeline: which part of a film is on `filmTime` seconds in (the
--     3-2-1 leader, the title card, scene N, THE END) and how far into it;
--   * keyframes: where a shape of a scene is at a moment of it;
--   * noise: the film's flicker, grain and scratches, the same numbers on
--     every client for the same frame;
--   * aim: which screen a projector throws its light on.
-- The films themselves are data (FilmReels); each client draws them
-- (Ui/FilmPlayer, ProjectorController) on the show clock.

local FilmReel = {}

export type PartKind = "leader" | "title" | "scene" | "ending"

-- A stretch of a film: `scene` is its scene's number (0 when not a scene).
export type Part = { kind: PartKind, scene: number, from: number, to: number }

-- Where a shape is at moment `t` of its scene (0 = the scene starts, 1 = it
-- ends): `x` across the picture (0 = left edge, 1 = right edge), `y` down it
-- (0 = top, 1 = bottom), `s` its size (1 = its own), `r` its turn in
-- degrees, `a` how see-through (0 = solid, 1 = gone). Unset: 1, 0, 0.
export type Key = { t: number, x: number, y: number, s: number?, r: number?, a: number? }

-- A screen or a projector on the floor (studs): where it is and the way it
-- faces, as a unit vector: a screen out of its picture, a projector out of
-- its lens. `level` is the floor it stands on (D-037: -1 the basement, 0
-- the ground, 1 to 3 the floors up; nil = the ground).
export type Spot = { id: number, x: number, z: number, dx: number, dz: number, level: number? }

-- Shares of a film for its fixed parts; the scenes share the rest equally.
FilmReel.LEADER_SHARE = 0.06 -- 2.4 s of a 40 s film
FilmReel.TITLE_SHARE = 0.09 -- 3.6 s
FilmReel.ENDING_SHARE = 0.1 -- 4 s

-- THE TIMELINE -------------------------------------------------------------

-- The parts of a `filmSeconds` film with `scenes` scenes, in order: they
-- cover the whole film without gaps.
function FilmReel.parts(filmSeconds: number, scenes: number): { Part }
	local leader = filmSeconds * FilmReel.LEADER_SHARE
	local title = filmSeconds * FilmReel.TITLE_SHARE
	local ending = filmSeconds * FilmReel.ENDING_SHARE
	local parts: { Part } = {
		{ kind = "leader", scene = 0, from = 0, to = leader },
		{ kind = "title", scene = 0, from = leader, to = leader + title },
	}
	local start = leader + title
	local count = math.max(1, scenes)
	local each = (filmSeconds - ending - start) / count
	for scene = 1, count do
		local part: Part = {
			kind = "scene",
			scene = scene,
			from = start + (scene - 1) * each,
			to = if scene == count then filmSeconds - ending else start + scene * each,
		}
		table.insert(parts, part)
	end
	local last: Part = { kind = "ending", scene = 0, from = filmSeconds - ending, to = filmSeconds }
	table.insert(parts, last)
	return parts
end

-- The part on at `filmTime` seconds into the film and how far into it, from
-- 0 to 1. Before the film starts: the leader at 0; after it: the end at 1.
function FilmReel.partAt(parts: { Part }, filmTime: number): (Part, number)
	for _, part in parts do
		if filmTime < part.to then
			local length = part.to - part.from
			local into = if length > 0 then (filmTime - part.from) / length else 0
			return part, math.clamp(into, 0, 1)
		end
	end
	return parts[#parts], 1
end

-- The number the 3-2-1 leader shows, `into` (0 to 1) through it.
function FilmReel.leaderNumber(into: number): number
	return 3 - math.clamp(math.floor(into * 3), 0, 2)
end

-- KEYFRAMES ----------------------------------------------------------------

-- Slow at both ends, like a camera operator's hand.
function FilmReel.ease(u: number): number
	return u * u * (3 - 2 * u)
end

-- Where a shape is at moment `t` (0 to 1) of its scene: between the two keys
-- around `t` (eased unless `linear`), held at the first key before it and at
-- the last one after it. Returns x, y, size, turn, see-through (no table:
-- this runs for every shape on every frame).
function FilmReel.pose(keys: { Key }, t: number, linear: boolean?): (number, number, number, number, number)
	local first = keys[1]
	local from, to = first, first
	if t > first.t then
		from = keys[#keys]
		to = from
		for index = 2, #keys do
			local key = keys[index]
			if t <= key.t then
				from, to = keys[index - 1], key
				break
			end
		end
	end
	local span = to.t - from.t
	local k = if span > 0 then math.clamp((t - from.t) / span, 0, 1) else 1
	if not linear then
		k = FilmReel.ease(k)
	end
	local s0, s1 = from.s or 1, to.s or 1
	local r0, r1 = from.r or 0, to.r or 0
	local a0, a1 = from.a or 0, to.a or 0
	return from.x + (to.x - from.x) * k,
		from.y + (to.y - from.y) * k,
		s0 + (s1 - s0) * k,
		r0 + (r1 - r0) * k,
		a0 + (a1 - a0) * k
end

-- Whether moment `t` of a scene is inside a shape's window (nil = open).
function FilmReel.shows(from: number?, to: number?, t: number): boolean
	return t >= (from or 0) and t <= (to or 1)
end

-- NOISE --------------------------------------------------------------------

-- a * b modulo 2^32, exact in doubles (a plain product can pass 2^53).
local function mul32(a: number, b: number): number
	local high = bit32.rshift(a, 16)
	local low = bit32.band(a, 0xFFFF)
	return ((high * b) % 65536 * 65536 + low * b) % 4294967296
end

-- A number from 0 to 1 for film frame `frame`, the same on every client:
-- the flicker, the grain and the scratches. `salt` gives another sequence.
-- An integer hash (lowbias32), so frames next to each other look unrelated.
function FilmReel.noise(frame: number, salt: number?): number
	local x = (math.floor(frame) + (salt or 0) * 0x9E3779B9) % 4294967296
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7FEB352D)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846CA68B)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	return x / 4294967296
end

-- The film frame on `filmTime` seconds in, at `fps` frames a second.
function FilmReel.frameAt(filmTime: number, fps: number): number
	return math.floor(filmTime * fps)
end

-- A stop of a gradient: where it is (0 to 1) and whether it has the second
-- colour.
export type Stop = { t: number, second: boolean }

-- Hard-edged stripes as gradient stops (Ui/FilmPlayer): `count` stripes of
-- two colours in turn, the first colour first. They run from 0 to exactly 1
-- because a ColorSequence must (found in the Studio test), and there are at
-- most 10 stripes because it takes at most 20 stops.
function FilmReel.stripeStops(count: number): { Stop }
	local stripes = math.clamp(math.floor(count), 1, 10)
	local stops: { Stop } = {}
	for index = 0, stripes - 1 do
		local second = index % 2 == 1
		table.insert(stops, { t = index / stripes, second = second })
		local last = index == stripes - 1
		table.insert(stops, { t = if last then 1 else (index + 1) / stripes - 0.001, second = second })
	end
	return stops
end

-- PROJECTORS ---------------------------------------------------------------

-- The screen a projector throws its light on: the nearest one in front of
-- its lens (within `minCos`, the cosine of the widest angle off its aim)
-- with its picture facing the projector, no farther than `maxThrow`, on the
-- projector's own floor, else on a floor below it (a booth over a balcony);
-- never on a floor above, which the floor in between hides, nor down in the
-- basement from over it, where the ground hides it (D-037). Ties go to the
-- lower id. Nil: none.
function FilmReel.aim(projector: Spot, screens: { Spot }, maxThrow: number, minCos: number): number?
	local best: number? = nil
	local bestBelow = true -- whether the best so far is on a floor below
	local bestDistance = math.huge
	local level = projector.level or 0
	for _, screen in screens do
		local screenLevel = screen.level or 0
		local ox, oz = screen.x - projector.x, screen.z - projector.z
		local distance = math.sqrt(ox * ox + oz * oz)
		local seen = screenLevel == level or (screenLevel < level and screenLevel >= 0)
		if seen and distance > 0 and distance <= maxThrow then
			local below = screenLevel < level
			local towards = (ox * projector.dx + oz * projector.dz) / distance
			local facing = ox * screen.dx + oz * screen.dz < 0 -- the projector is on the picture side
			local better = best == nil
				or (bestBelow and not below)
				or (
					below == bestBelow
					and (
						distance < bestDistance
						or (distance == bestDistance and best ~= nil and screen.id < best)
					)
				)
			if towards >= minCos and facing and better then
				best = screen.id
				bestBelow = below
				bestDistance = distance
			end
		end
	end
	return best
end

return table.freeze(FilmReel)
