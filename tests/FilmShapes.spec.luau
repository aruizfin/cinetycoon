--!strict
-- The films as the client draws them (Ui/FilmPlayer, D-033), run in Lune
-- through tools/film-render/host: every kind of shape the films use has a
-- way to be drawn, no kind draws more GUI shapes than FilmReels.kinds says
-- (the numbers tests/FilmReel.spec adds up against each scene's budget),
-- and every film plays from its leader to THE END without an error.
local TestKit = require("./TestKit")
local FilmReels = require("../src/shared/FilmReels")
local Host = require("../tools/film-render/host")

-- The shapes a scene may draw (docs/12-PROJECTOR-AND-FILMS.md section 4).
local MAX_SHAPES = 50

-- Moments of a one-scene film to look at: its scene runs from 6 s to 36 s.
local SCENE_TIMES = { 6.5, 12, 21, 30, 35.5 }

type Actor = FilmReels.Actor

-- One actor of `name`, with whatever that kind needs to draw all of itself.
local function base(name: string): Actor
	local actor: Actor = { kind = name, keys = { { t = 0, x = 0.5, y = 0.8 } } }
	if FilmReels.kinds[name].full then
		actor.keys = { { t = 0, x = 0, y = 0.7 } }
	end
	if name == "caption" or name == "bubble" or name == "building" or name == "banner" then
		actor.text = "TEST"
	elseif name == "rect" then
		actor.w, actor.h = 0.5, 0.3
	elseif name == "phone" or name == "trex" or name == "pelican" then
		actor.beats = { 0.2, 0.6 }
	end
	return actor
end

-- Every way to draw `name`: hats, a bib, a helmet, an empty bucket...
local function variants(name: string): { Actor }
	local list: { Actor } = { base(name) }
	local function with(field: string, value: any)
		local actor: any = base(name)
		actor[field] = value
		table.insert(list, actor)
	end
	if name == "person" then
		for _, hat in { "cap", "cowboy", "bow", "helmet", "fedora", "knight", "crown", "bun" } do
			with("hat", hat)
		end
	elseif name == "bucket" then
		with("count", 0)
	elseif name == "shark" then
		with("color3", "#D64045")
	elseif name == "pelican" then
		with("helmet", true)
	end
	for index = 1, #list do
		local mirrored = table.clone(list[index])
		mirrored.face = -1
		table.insert(list, mirrored)
	end
	return list
end

-- A film of one scene with just `actor` in it. The player redraws a scene
-- when the title or the part changes, so each test film has its own title.
local function oneActorFilm(actor: Actor, title: string): FilmReels.Film
	return {
		title = title,
		font = "Bangers",
		ink = "#FFFFFF",
		paper = { "#000000", "#333333" },
		tagline = "TEST",
		scenes = { { sky = { "#000000", "#111111" }, actors = { actor } } },
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("FilmPlayer", function()
		it("has a way to draw every kind the films use", function()
			local missing = Host.FilmPlayer.missingKinds()
			assert(#missing == 0, `no way to draw: {table.concat(missing, ", ")}`)
		end)

		it("draws no kind with more shapes than its budget", function()
			local player = Host.newPlayer()
			local checked = 0
			local over: { string } = {}
			for name, kind in FilmReels.kinds do
				for index, actor in variants(name) do
					local film = oneActorFilm(actor, `{name} {index}`)
					local budget = if name == "stars" then actor.count or 12 else kind.shapes
					local most = 0
					for _, at in SCENE_TIMES do
						player.show(film, at, true)
						most = math.max(most, Host.shapesOnStage(player.frame))
					end
					if most > budget then
						local what = actor.hat or actor.count or actor.color3 or "plain"
						table.insert(over, `{name} ({what}) draws {most} shapes, its budget is {budget}`)
					end
					checked += 1
				end
			end
			player.destroy()
			assert(#over == 0, table.concat(over, "; "))
			expect(checked > 60).toBe(true)
		end)

		it("plays every film from its leader to THE END inside the budget", function()
			local player = Host.newPlayer()
			for _, film in FilmReels.films do
				for second = 0, Host.FILM_SECONDS do
					player.show(film, second, true)
					local shapes = Host.shapesOnStage(player.frame)
					assert(shapes <= MAX_SHAPES, `{film.title} draws {shapes} shapes at {second} s`)
				end
			end
			player.destroy()
		end)
	end)
end
