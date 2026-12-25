--!nocheck
-- film-render/export: plays the films (FilmReels) through the game's own
-- film drawing code (src/client/Ui/FilmPlayer.luau) in Lune, outside
-- Studio, and writes every frame asked for as a tree of the GUI shapes it
-- made (JSON). render.mjs draws those trees the way Roblox lays out a
-- SurfaceGui, so a film can be looked at, frame by frame, before anything
-- goes into Studio. Like layout-render/export, it runs the real game code
-- with stand-ins for the services it asks for.
--
-- From the repo root:
--   lune run tools/film-render/export <out.json> [title|*] [times]
--
-- `times` (default "sheet"):
--   sheet   the title card and 4 moments of each scene, plus every moment in
--           FilmMoments (what the audience reacts to)
--   all     every frame of the film at FILM_FPS (for a video)
--   a,b,c   these seconds into the film

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local FilmReels = require("../../src/shared/FilmReels")
local FilmReel = require("../../src/shared/Logic/FilmReel")
local FilmMoments = require("../../src/shared/FilmMoments")
local Host = require("./host")

local FILM_SECONDS = Host.FILM_SECONDS
local FILM_FPS = Host.FILM_FPS
local PICTURE_H = Host.PICTURE_H
local ASPECT = Host.ASPECT

local function r3(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

local function rgb(color): { number }
	return {
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
	}
end

local function udim2(value): { number }
	return { r3(value.X.Scale), value.X.Offset, r3(value.Y.Scale), value.Y.Offset }
end

-- One GUI object and what is under it, as render.mjs reads it. Hidden ones
-- (and so everything under them) are left out.
local function tree(object): any
	if not object.Visible then
		return nil
	end
	local node: any = {
		c = object.ClassName,
		p = udim2(object.Position),
		s = udim2(object.Size),
		a = { r3(object.AnchorPoint.X), r3(object.AnchorPoint.Y) },
		r = r3(object.Rotation),
		bg = rgb(object.BackgroundColor3),
		bt = r3(object.BackgroundTransparency),
		z = object.ZIndex,
	}
	if object.ClipsDescendants then
		node.clip = true
	end
	if object.ClassName == "TextLabel" then
		node.text = {
			t = object.Text,
			font = object.Font.Name,
			c = rgb(object.TextColor3),
			tt = r3(object.TextTransparency),
		}
	end
	local kids = {}
	for _, child in object:GetChildren() do
		local class = child.ClassName
		if class == "UICorner" then
			node.corner = { r3(child.CornerRadius.Scale), child.CornerRadius.Offset }
		elseif class == "UIStroke" then
			node.stroke = {
				c = rgb(child.Color),
				t = child.Thickness,
				tr = r3(child.Transparency),
				text = child.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Contextual
					and object.ClassName == "TextLabel",
			}
		elseif class == "UIGradient" then
			local colors, alphas = {}, {}
			for _, point in child.Color.Keypoints do
				table.insert(colors, { r3(point.Time), table.unpack(rgb(point.Value)) })
			end
			for _, point in child.Transparency.Keypoints do
				table.insert(alphas, { r3(point.Time), r3(point.Value) })
			end
			node.grad = { c = colors, tr = alphas, r = child.Rotation }
		else
			local branch = tree(child)
			if branch then
				table.insert(kids, branch)
			end
		end
	end
	if #kids > 0 then
		node.k = kids
	end
	return node
end

local function sheetTimes(film): { number }
	local parts = FilmReel.parts(FILM_SECONDS, #film.scenes)
	local times = { 4.2 } -- the title card
	for _, part in parts do
		if part.kind == "scene" then
			for _, share in { 0.12, 0.38, 0.62, 0.88 } do
				table.insert(times, part.from + (part.to - part.from) * share)
			end
		end
	end
	local moments = FilmMoments.forTitle(film.title)
	if moments then
		for _, moment in moments.moments do
			table.insert(times, moment.at + 0.25) -- just after: the caption is up
		end
	end
	table.sort(times)
	return times
end

local outPath = process.args[1] or "film-frames.json"
local which = process.args[2] or "*"
local timesArg = process.args[3] or "sheet"

local films = {}
for _, film in FilmReels.films do
	if which == "*" or which == film.title then
		table.insert(films, film)
	end
end
assert(#films > 0, `no film titled "{which}"`)

local out = { aspect = ASPECT, pictureH = PICTURE_H, fps = FILM_FPS, films = {} }
for _, film in films do
	local times: { number }
	if timesArg == "sheet" then
		times = sheetTimes(film)
	elseif timesArg == "all" then
		times = {}
		for frame = 0, FILM_SECONDS * FILM_FPS - 1 do
			table.insert(times, frame / FILM_FPS)
		end
	else
		times = {}
		for value in string.gmatch(timesArg, "[^,]+") do
			table.insert(times, (assert(tonumber(value), `bad time {value}`)))
		end
		table.sort(times)
	end
	local player = Host.newPlayer()
	local frames = {}
	local most = 0
	for _, t in times do
		player.show(film, t, true)
		local part = FilmReel.partAt(FilmReel.parts(FILM_SECONDS, #film.scenes), t)
		local shapes = Host.shapesOnStage(player.frame)
		most = math.max(most, shapes)
		table.insert(frames, {
			t = r3(t),
			part = if part.kind == "scene" then `scene {part.scene}` else part.kind,
			shapes = shapes,
			tree = tree(player.frame),
		})
	end
	player.destroy()
	table.insert(out.films, { title = film.title, font = film.font, frames = frames, mostShapes = most })
	print(`{film.title}: {#frames} frames, at most {most} shapes on the stage`)
end

fs.writeFile(outPath, serde.encode("json", out))
print(`wrote {outPath}`)
