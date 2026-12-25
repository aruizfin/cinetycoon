--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local FilmReel = require("../src/shared/Logic/FilmReel")
local FilmReels = require("../src/shared/FilmReels")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")

-- Config uses Roblox types (Color3), so read the film titles from its text.
local function filmTitles(): { string }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "local FILM_TITLES: { string } = (%b{})")
	assert(block, "FILM_TITLES not found in Config.luau")
	local titles: { string } = {}
	for title in string.gmatch(block, '"([^"]+)"') do
		table.insert(titles, title)
	end
	return titles
end

-- The shapes a scene may draw (docs/12-PROJECTOR-AND-FILMS.md section 4).
local MAX_SHAPES = 50

-- Enum.Font names the films may use (Roblox's fonts; see globalTypes).
local FONTS: { [string]: boolean } = {
	AmaticSC = true,
	Antique = true,
	Arcade = true,
	Bangers = true,
	Creepster = true,
	DenkOne = true,
	Fondamento = true,
	FredokaOne = true,
	GrenzeGotisch = true,
	IndieFlower = true,
	Kalam = true,
	LuckiestGuy = true,
	Michroma = true,
	Oswald = true,
	PatrickHand = true,
	PermanentMarker = true,
	SpecialElite = true,
}

local TEXT_KINDS: { [string]: boolean } = { caption = true, bubble = true, building = true, banner = true }

local function isColor(value: any): boolean
	return type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") ~= nil
end

-- What is wrong with `actor` (nil if nothing).
local function actorProblem(actor: FilmReels.Actor): string?
	local kind = FilmReels.kinds[actor.kind]
	if kind == nil then
		return `unknown kind "{actor.kind}"`
	end
	if #actor.keys == 0 then
		return "no keys"
	end
	local last = -1
	for _, key in actor.keys do
		if key.t < 0 or key.t > 1 or key.t < last then
			return `key times must run from 0 to 1 in order (got {key.t} after {last})`
		end
		last = key.t
		if key.y < -1 or key.y > 2 then
			return `y {key.y} is far off the picture`
		end
		if key.x < -1 or key.x > (if kind.full then 10 else 2) then
			return `x {key.x} is far off the picture`
		end
		if key.s and key.s <= 0 then
			return "size must be above 0"
		end
		if key.a and (key.a < 0 or key.a > 1) then
			return "see-through must be 0 to 1"
		end
	end
	local from, to = actor.from or 0, actor.to or 1
	if from < 0 or to > 1 or from >= to then
		return `window {from} to {to} is not inside the scene`
	end
	for _, field in { "color", "color2", "color3" } do
		local value = (actor :: any)[field]
		if value ~= nil and not isColor(value) then
			return `{field} "{value}" is not #RRGGBB`
		end
	end
	if kind.full and actor.kind ~= "road" then
		for _, key in actor.keys do
			if key.x ~= 0 then
				return "only the road slides sideways: keep x at 0"
			end
		end
	end
	if TEXT_KINDS[actor.kind] and actor.kind ~= "building" and (actor.text == nil or actor.text == "") then
		return "needs text"
	end
	if actor.kind == "rect" and (actor.w == nil or actor.h == nil) then
		return "a rect needs w and h"
	end
	if actor.face and actor.face ~= 1 and actor.face ~= -1 then
		return "face must be 1 or -1"
	end
	for _, beat in actor.beats or {} do
		if beat < 0 or beat > 1 then
			return "beats must be 0 to 1"
		end
	end
	return nil
end

local function shapesIn(scene: FilmReels.Scene): number
	local total = 0
	for _, actor in scene.actors do
		local kind = FilmReels.kinds[actor.kind]
		if kind then
			total += if actor.kind == "stars" then actor.count or 12 else kind.shapes
		end
	end
	return total
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the timeline", function()
		it("splits a 40 s film into a 2.4 s leader, 3.6 s title, three 10 s scenes and a 4 s end", function()
			local parts = FilmReel.parts(40, 3)
			expect(#parts).toBe(6)
			local kinds = {}
			for _, part in parts do
				table.insert(kinds, part.kind)
			end
			expect(kinds).toEqual({ "leader", "title", "scene", "scene", "scene", "ending" })
			expect(math.abs(parts[1].to - 2.4) < 1e-9).toBe(true)
			expect(math.abs(parts[2].to - 6) < 1e-9).toBe(true)
			for index = 3, 5 do
				expect(math.abs(parts[index].to - parts[index].from - 10) < 1e-9).toBe(true)
				expect(parts[index].scene).toBe(index - 2)
			end
			expect(parts[6].from).toBe(36)
			expect(parts[6].to).toBe(40)
		end)

		it("covers the whole film without gaps, whatever the length and scene count", function()
			for _, seconds in { 20, 40, 63 } do
				for scenes = 1, 5 do
					local parts = FilmReel.parts(seconds, scenes)
					expect(parts[1].from).toBe(0)
					expect(parts[#parts].to).toBe(seconds)
					for index = 2, #parts do
						expect(math.abs(parts[index].from - parts[index - 1].to) < 1e-9).toBe(true)
					end
				end
			end
		end)

		it("finds the part on at a time and how far into it", function()
			local parts = FilmReel.parts(40, 3)
			local part, into = FilmReel.partAt(parts, 0)
			expect(part.kind).toBe("leader")
			expect(into).toBe(0)
			part, into = FilmReel.partAt(parts, 3)
			expect(part.kind).toBe("title")
			expect(math.abs(into - 0.6 / 3.6) < 1e-9).toBe(true)
			part, into = FilmReel.partAt(parts, 21)
			expect(part.kind).toBe("scene")
			expect(part.scene).toBe(2)
			expect(math.abs(into - 0.5) < 1e-9).toBe(true)
			part, into = FilmReel.partAt(parts, 50)
			expect(part.kind).toBe("ending")
			expect(into).toBe(1)
			part, into = FilmReel.partAt(parts, -2)
			expect(part.kind).toBe("leader")
			expect(into).toBe(0)
		end)

		it("counts the leader down 3, 2, 1", function()
			expect(FilmReel.leaderNumber(0)).toBe(3)
			expect(FilmReel.leaderNumber(0.4)).toBe(2)
			expect(FilmReel.leaderNumber(0.9)).toBe(1)
			expect(FilmReel.leaderNumber(1)).toBe(1)
		end)
	end)

	describe("keyframes", function()
		it("holds a single key, and the first and last keys outside them", function()
			local x, y, s, r, a = FilmReel.pose({ { t = 0.3, x = 0.2, y = 0.7 } }, 0.9)
			expect(x).toBe(0.2)
			expect(y).toBe(0.7)
			expect(s).toBe(1)
			expect(r).toBe(0)
			expect(a).toBe(0)
			local keys = { { t = 0.2, x = 0, y = 0 }, { t = 0.6, x = 1, y = 0.5, s = 2, r = 90, a = 1 } }
			x = FilmReel.pose(keys, 0)
			expect(x).toBe(0)
			x, y, s, r, a = FilmReel.pose(keys, 1)
			expect(x).toBe(1)
			expect(y).toBe(0.5)
			expect(s).toBe(2)
			expect(r).toBe(90)
			expect(a).toBe(1)
		end)

		it("glides between keys: straight when linear, slow at the ends when eased", function()
			local keys = { { t = 0, x = 0, y = 0 }, { t = 1, x = 1, y = 2 } }
			local x, y = FilmReel.pose(keys, 0.25, true)
			expect(x).toBe(0.25)
			expect(y).toBe(0.5)
			local eased = FilmReel.pose(keys, 0.25)
			expect(eased < 0.25).toBe(true)
			expect(FilmReel.pose(keys, 0.5)).toBe(0.5)
		end)

		it("picks the right pair among many keys", function()
			local keys = {
				{ t = 0, x = 0, y = 0 },
				{ t = 0.5, x = 10, y = 0 },
				{ t = 0.75, x = 10, y = 0 },
				{ t = 1, x = 20, y = 0 },
			}
			expect(FilmReel.pose(keys, 0.25, true)).toBe(5)
			expect(FilmReel.pose(keys, 0.6, true)).toBe(10)
			expect(FilmReel.pose(keys, 0.875, true)).toBe(15)
		end)

		it("shows a shape only inside its window", function()
			expect(FilmReel.shows(nil, nil, 0)).toBe(true)
			expect(FilmReel.shows(0.5, nil, 0.4)).toBe(false)
			expect(FilmReel.shows(0.5, 0.8, 0.6)).toBe(true)
			expect(FilmReel.shows(0.5, 0.8, 0.9)).toBe(false)
		end)
	end)

	describe("noise", function()
		it("is the same for the same frame, between 0 and 1, and different with a salt", function()
			expect(FilmReel.noise(42)).toBe(FilmReel.noise(42))
			local differs = false
			local total = 0
			local jumps = 0
			local previous = FilmReel.noise(0)
			for frame = 0, 999 do
				local value = FilmReel.noise(frame)
				expect(value >= 0 and value < 1).toBe(true)
				total += value
				if FilmReel.noise(frame, 3) ~= value then
					differs = true
				end
				if math.abs(value - previous) > 0.2 then
					jumps += 1
				end
				previous = value
			end
			expect(differs).toBe(true)
			-- Frames next to each other look unrelated: no sawtooth, no drift.
			expect(math.abs(total / 1000 - 0.5) < 0.05).toBe(true)
			expect(jumps > 500).toBe(true)
		end)

		it("counts film frames at the film's frame rate", function()
			expect(FilmReel.frameAt(0, 15)).toBe(0)
			expect(FilmReel.frameAt(1.01, 15)).toBe(15)
		end)
	end)

	describe("stripes", function()
		-- Roblox refuses a ColorSequence that does not run from 0 to exactly 1
		-- or has more than 20 stops: the popcorn bucket and the pelican's beak
		-- failed to draw in the Studio test before this rule.
		it("runs from 0 to exactly 1 in at most 20 stops, colours in turn", function()
			for count = 0, 14 do
				local stops = FilmReel.stripeStops(count)
				local stripes = math.clamp(count, 1, 10)
				expect(#stops).toBe(stripes * 2)
				expect(#stops <= 20).toBe(true)
				expect(stops[1].t).toBe(0)
				expect(stops[#stops].t).toBe(1)
				for index = 2, #stops do
					expect(stops[index].t > stops[index - 1].t).toBe(true)
				end
				for index, stop in stops do
					local stripe = (index - 1) // 2
					expect(stop.second).toBe(stripe % 2 == 1)
				end
			end
		end)
	end)

	describe("projectors", function()
		-- A screen at the origin with its picture facing -Z (towards z < 0).
		local screen = { id = 7, x = 0, z = 0, dx = 0, dz = -1 }

		it("aims at the screen its lens faces, from the picture side", function()
			local projector = { id = 1, x = 0, z = -30, dx = 0, dz = 1 }
			expect(FilmReel.aim(projector, { screen }, 140, 0.5)).toBe(7)
		end)

		it(
			"aims at nothing when turned away, behind the screen, too far or too far off to the side",
			function()
				expect(FilmReel.aim({ id = 1, x = 0, z = -30, dx = 0, dz = -1 }, { screen }, 140, 0.5)).toBeNil()
				expect(FilmReel.aim({ id = 1, x = 0, z = 30, dx = 0, dz = -1 }, { screen }, 140, 0.5)).toBeNil()
				expect(FilmReel.aim({ id = 1, x = 0, z = -200, dx = 0, dz = 1 }, { screen }, 140, 0.5)).toBeNil()
				-- 40 studs to the side and 10 in front: 76 degrees off where it faces.
				expect(FilmReel.aim({ id = 1, x = 40, z = -10, dx = 0, dz = 1 }, { screen }, 140, 0.5)).toBeNil()
				-- 10 to the side and 30 in front: 18 degrees off, fine.
				expect(FilmReel.aim({ id = 1, x = 10, z = -30, dx = 0, dz = 1 }, { screen }, 140, 0.5)).toBe(
					7
				)
			end
		)

		it("picks the nearest screen it can light, and the lower id on a tie", function()
			local near = { id = 9, x = 0, z = -10, dx = 0, dz = -1 }
			local projector = { id = 1, x = 0, z = -40, dx = 0, dz = 1 }
			expect(FilmReel.aim(projector, { screen, near }, 140, 0.5)).toBe(9)
			local twinA = { id = 5, x = 10, z = 0, dx = 0, dz = -1 }
			local twinB = { id = 3, x = -10, z = 0, dx = 0, dz = -1 }
			expect(FilmReel.aim(projector, { twinA, twinB }, 140, 0.5)).toBe(3)
		end)

		it("lights a screen on its own floor first, one below next, never one above (D-037)", function()
			local projector = { id = 1, x = 0, z = -40, dx = 0, dz = 1, level = 1 }
			local below = { id = 4, x = 0, z = -10, dx = 0, dz = -1 } -- the ground, nearer
			local same = { id = 6, x = 0, z = 0, dx = 0, dz = -1, level = 1 }
			local above = { id = 8, x = 0, z = -20, dx = 0, dz = -1, level = 2 }
			expect(FilmReel.aim(projector, { below, same, above }, 140, 0.5)).toBe(6)
			expect(FilmReel.aim(projector, { above, below }, 140, 0.5)).toBe(4)
			expect(FilmReel.aim(projector, { above }, 140, 0.5)).toBeNil()
			local onGround = { id = 1, x = 0, z = -40, dx = 0, dz = 1 }
			expect(FilmReel.aim(onGround, { same, above }, 140, 0.5)).toBeNil()
			local basement = { id = 9, x = 0, z = -10, dx = 0, dz = -1, level = -1 }
			expect(FilmReel.aim(onGround, { basement }, 140, 0.5)).toBeNil()
			expect(
				FilmReel.aim({ id = 1, x = 0, z = -40, dx = 0, dz = 1, level = -1 }, { basement }, 140, 0.5)
			).toBe(9)
		end)

		it("in the starter cinema, the projector lights the screen (D-033)", function()
			-- Where each item faces, as ProjectorController and Shows read it: -Z
			-- at rotation 0, turned like CFrame.Angles(0, rotation * pi / 2, 0).
			local params = BuildGrid.paramsFor(4, 4, 32, 2)
			local spots: { [string]: FilmReel.Spot } = {}
			for index, placement in BuildGrid.fromStarter(BuildCatalog.starter, 1) do
				local def = BuildCatalog.byId[placement.itemId]
				local x, z = BuildGrid.centreStuds(params, def, placement)
				local dx, dz = BuildGrid.rotate(0, -1, placement.rotation)
				spots[placement.itemId] = { id = index, x = x, z = z, dx = dx, dz = dz }
			end
			local projector, screen = spots.projector, spots.screen
			expect(projector ~= nil and screen ~= nil).toBe(true)
			-- 140 studs and 60 degrees: Config.PROJECTOR_THROW and ProjectorController.
			expect(FilmReel.aim(projector, { screen }, 140, 0.5)).toBe(screen.id)
		end)

		it(
			"in the starter cinema, the projector stands beside the picture seen from the spawn (D-056)",
			function()
				-- The playtest found the old one in the middle of the view, its stand
				-- cutting through the screen. Roblox's camera starts 12.5 studs
				-- behind the player, who spawns at the OwnerSpawn marker (Greybox:
				-- plot-local 0, -58) facing the screen.
				local params = BuildGrid.paramsFor(4, 4, 32, 2)
				local camX, camZ = 0, -58 - 12.5
				local layout = BuildGrid.fromStarter(BuildCatalog.starter, 1)
				local function angle(x: number, z: number): number
					return math.deg(math.atan2(x - camX, z - camZ)) -- 0 = straight at the screen
				end
				local pictureLeft, pictureRight = math.huge, -math.huge
				local projectorNear = math.huge -- the projector's side nearest the middle
				for _, placement in layout do
					local def = BuildCatalog.byId[placement.itemId]
					local rect = BuildGrid.footprint(def, placement)
					local x0 = (rect.x0 - params.cols / 2) * params.cellSize
					local x1 = (rect.x1 - params.cols / 2) * params.cellSize
					local z0 = (rect.z0 - params.rows / 2) * params.cellSize
					local z1 = (rect.z1 - params.rows / 2) * params.cellSize
					if placement.itemId == "screen" then
						pictureLeft, pictureRight = angle(x0, z0), angle(x1, z0)
					elseif placement.itemId == "projector" then
						for _, corner in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } } do
							projectorNear = math.min(projectorNear, math.abs(angle(corner[1], corner[2])))
						end
					end
				end
				expect(pictureLeft < 0 and pictureRight > 0).toBe(true)
				-- Every corner of it outside the picture's edges, with a degree to spare.
				expect(projectorNear > math.max(-pictureLeft, pictureRight) + 1).toBe(true)
			end
		)
	end)

	describe("the films", function()
		it("has exactly one film for each title the shows use", function()
			local titles = filmTitles()
			expect(#titles >= 7).toBe(true)
			for _, title in titles do
				if FilmReels.byTitle[title] == nil then
					error(`no film for "{title}"`)
				end
			end
			expect(#FilmReels.films).toBe(#titles)
			local seen: { [string]: boolean } = {}
			for _, film in FilmReels.films do
				expect(seen[film.title]).toBeNil()
				seen[film.title] = true
			end
		end)

		it("gives every film real lettering, colours, a tagline and 1 to 5 scenes", function()
			for _, film in FilmReels.films do
				if not FONTS[film.font] then
					error(`{film.title}: unknown font {film.font}`)
				end
				expect(isColor(film.ink)).toBe(true)
				expect(#film.paper >= 2).toBe(true)
				for _, color in film.paper do
					expect(isColor(color)).toBe(true)
				end
				expect(#film.tagline > 0).toBe(true)
				expect(#film.scenes >= 1 and #film.scenes <= 5).toBe(true)
			end
		end)

		it("draws every scene from known shapes, inside the picture and the shape budget", function()
			for _, film in FilmReels.films do
				for index, scene in film.scenes do
					local where = `{film.title}, scene {index}`
					if #scene.sky < 2 or #scene.sky > 3 then
						error(`{where}: the sky needs 2 or 3 colours`)
					end
					for _, color in scene.sky do
						if not isColor(color) then
							error(`{where}: sky colour {color} is not #RRGGBB`)
						end
					end
					for number, actor in scene.actors do
						local problem = actorProblem(actor)
						if problem then
							error(`{where}, actor {number} ({actor.kind}): {problem}`)
						end
					end
					local shapes = shapesIn(scene)
					if shapes > MAX_SHAPES then
						error(`{where}: {shapes} shapes, more than {MAX_SHAPES}`)
					end
					for _, moment in scene.flashes or {} do
						expect(moment >= 0 and moment <= 1).toBe(true)
					end
					if scene.shake then
						expect(#scene.shake).toBe(3)
					end
				end
			end
		end)

		it("keeps the shape sizes sane", function()
			for name, kind in FilmReels.kinds do
				if kind.w <= 0 or kind.h <= 0 or kind.shapes < 0 then
					error(`kind {name} has a bad size`)
				end
				expect(kind.ax >= 0 and kind.ax <= 1 and kind.ay >= 0 and kind.ay <= 1).toBe(true)
			end
		end)
	end)
end
