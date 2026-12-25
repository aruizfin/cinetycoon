--!strict
-- FilmPlayer: draws a film (FilmReels) in a frame on a screen's picture
-- (Decision D-033; docs/12-PROJECTOR-AND-FILMS.md). ShowController
-- makes one per screen and calls `show(film, filmTime, moving)`:
--   moving = true  -> the shapes move (at most FILM_ANIMATED_SCREENS screens,
--                     FILM_FPS times a second), with flicker, grain and the
--                     odd scratch, like an old film;
--   moving = false -> a still of the scene: drawn when the scene changes,
--                     then left alone (no work at all).
-- A scene's shapes are made when it starts and destroyed when it ends, so a
-- screen holds one scene's shapes at a time (at most 50, a unit test checks).
--
-- UNITS: an actor's container is sized in picture heights (FilmReels), so a
-- circle stays round on the wide picture: inside a container, a shape's
-- x, y, width and height are in the container's heights (`cw` = its width).
-- Everything here is local to this client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FilmReels = require(Shared:WaitForChild("FilmReels"))
local FilmReel = require(Shared:WaitForChild("Logic"):WaitForChild("FilmReel"))

type Film = FilmReels.Film
type Scene = FilmReels.Scene
type Actor = FilmReels.Actor
type Kind = FilmReels.Kind

export type Player = {
	frame: Frame,
	show: (film: Film, filmTime: number, moving: boolean) -> (),
	blank: () -> (),
	destroy: () -> (),
}

-- How a shape of an actor builds: the container, its width in its own
-- heights, which way it faces, and the next ZIndex.
type Ctx = { root: Frame, cw: number, face: number, z: number }

-- What an actor does on each frame besides moving: wheels, flames, wings.
type Tick = (into: number, seconds: number, frame: number, x: number, scale: number) -> ()

type Fade = { object: GuiObject, background: number, text: number? }

type Live = {
	actor: Actor,
	kind: Kind,
	root: Frame,
	baseW: number, -- size at s = 1, as a share of the picture's width and height
	baseH: number,
	tick: Tick?,
	fades: { Fade },
	strokes: { { stroke: UIStroke, base: number } },
	shown: boolean?,
	scale: number?,
	turn: number?,
	alpha: number?,
}

local HALF = Vector2.new(0.5, 0.5)
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local INK = Color3.fromRGB(34, 30, 38)
local CREAM = Color3.fromRGB(255, 244, 214)
local GLASS = Color3.fromRGB(143, 211, 255)
local USHER_RED = Color3.fromRGB(139, 30, 45) -- the ushers' uniform (FilmReels USHER)
local STUDIO_NAME = "PELLICANO PICTURES PRESENTS" -- the films' made-up studio, after our Legendary (D-024)

local FilmPlayer = {}

-- COLOURS AND LETTERING ----------------------------------------------------

local colorCache: { [string]: Color3 } = {}

local function hex(value: string?, fallback: Color3): Color3
	if value == nil then
		return fallback
	end
	local cached = colorCache[value]
	if cached then
		return cached
	end
	local ok, color = pcall(Color3.fromHex, value)
	local result = if ok then color else fallback
	colorCache[value] = result
	return result
end

local fontCache: { [string]: Enum.Font } = {}

local function fontOf(name: string): Enum.Font
	local cached = fontCache[name]
	if cached then
		return cached
	end
	local ok, font = pcall(function(): any
		return (Enum.Font :: any)[name]
	end)
	local result: Enum.Font = if ok and typeof(font) == "EnumItem"
		then font :: Enum.Font
		else Enum.Font.FredokaOne
	fontCache[name] = result
	return result
end

local function gradientOf(colors: { string }): ColorSequence
	if #colors < 2 then
		return ColorSequence.new(hex(colors[1], BLACK))
	end
	local points: { ColorSequenceKeypoint } = {}
	for index, value in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), hex(value, BLACK)))
	end
	return ColorSequence.new(points)
end

local function darker(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

-- SHAPES -----------------------------------------------------------------------

-- A rectangle centred on (x, y) of a container, in its heights. `corner`
-- rounds it (0.5 = round ends), `turn` is in degrees (mirrored with the face).
local function box(
	ctx: Ctx,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	corner: number?,
	turn: number?,
	see: number?
): Frame
	local shape = Instance.new("Frame")
	shape.AnchorPoint = HALF
	local px = if ctx.face < 0 then ctx.cw - x else x
	shape.Position = UDim2.fromScale(px / ctx.cw, y)
	shape.Size = UDim2.fromScale(w / ctx.cw, h)
	shape.Rotation = (turn or 0) * ctx.face
	shape.BackgroundColor3 = color
	shape.BackgroundTransparency = see or 0
	shape.BorderSizePixel = 0
	if corner then
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(corner, 0)
		round.Parent = shape
	end
	ctx.z += 1
	shape.ZIndex = ctx.z
	shape.Parent = ctx.root
	return shape
end

local function disc(ctx: Ctx, x: number, y: number, d: number, color: Color3, see: number?): Frame
	return box(ctx, x, y, d, d, color, 0.5, 0, see)
end

local function outline(target: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = target
end

local function words(
	ctx: Ctx,
	x: number,
	y: number,
	w: number,
	h: number,
	text: string,
	font: Enum.Font,
	color: Color3,
	stroke: Color3?
): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = HALF
	local px = if ctx.face < 0 then ctx.cw - x else x
	label.Position = UDim2.fromScale(px / ctx.cw, y)
	label.Size = UDim2.fromScale(w / ctx.cw, h)
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	if stroke then
		local line = Instance.new("UIStroke")
		line.Color = stroke
		line.Thickness = 3
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		line.Parent = label
	end
	ctx.z += 1
	label.ZIndex = ctx.z
	label.Parent = ctx.root
	return label
end

-- Hard-edged stripes along a shape (a clapperboard, a popcorn bucket).
local function stripes(target: GuiObject, a: Color3, b: Color3, count: number, turn: number)
	local points: { ColorSequenceKeypoint } = {}
	for _, stop in FilmReel.stripeStops(count) do
		table.insert(points, ColorSequenceKeypoint.new(stop.t, if stop.second then b else a))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(points)
	gradient.Rotation = turn
	gradient.Parent = target
end

-- BACKDROPS (full width) ---------------------------------------------------------

-- A shape in a full-width backdrop: x is a share of the picture's width
-- (0 to 1, past 1 for what scrolls in), y, w and h are in picture heights.
local function strip(
	root: Frame,
	aspect: number,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	z: number,
	corner: number?,
	see: number?
): Frame
	local shape = Instance.new("Frame")
	shape.AnchorPoint = HALF
	shape.Position = UDim2.fromScale(x, y)
	shape.Size = UDim2.fromScale(w / aspect, h)
	shape.BackgroundColor3 = color
	shape.BackgroundTransparency = see or 0
	shape.BorderSizePixel = 0
	shape.ZIndex = z
	if corner then
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(corner, 0)
		round.Parent = shape
	end
	shape.Parent = root
	return shape
end

-- A band from height `top` down past the bottom edge, two pictures wide (from
-- -0.1 to 2.1 of the width), so it still fills the picture when a road
-- slides up to one width to the left.
local function band(root: Frame, aspect: number, top: number, color: Color3): Frame
	local depth = 1.05 - top
	return strip(root, aspect, 1, top + depth / 2, 2.2 * aspect, depth, color, 1)
end

type FullBuilder = (root: Frame, actor: Actor, top: number, aspect: number) -> Tick?

local FULL: { [string]: FullBuilder } = {
	stars = function(root, actor, _top, aspect)
		local dots: { Frame } = {}
		local seed = actor.seed or 1
		local color = hex(actor.color, WHITE)
		for index = 1, actor.count or 12 do
			local x = FilmReel.noise(index, seed)
			local y = 0.04 + FilmReel.noise(index, seed + 50) * 0.66
			local d = 0.012 + FilmReel.noise(index, seed + 99) * 0.016
			table.insert(dots, strip(root, aspect, x, y, d, d, color, index, 0.5))
		end
		return function(_into: number, _seconds: number, frame: number)
			for index, dot in dots do
				dot.BackgroundTransparency = if FilmReel.noise(frame // 3, seed * 31 + index) > 0.8
					then 0.65
					else 0
			end
		end
	end,
	skyline = function(root, actor, street, aspect)
		local seed = actor.seed or 1
		local color = hex(actor.color, Color3.fromRGB(20, 26, 50))
		local lit = hex(actor.color2, Color3.fromRGB(255, 212, 90))
		local x = 0
		local tops: { { x: number, w: number, top: number } } = {}
		for index = 1, 7 do
			local w = 0.11 + FilmReel.noise(index, seed) * 0.07 -- share of the width
			local tall = 0.2 + FilmReel.noise(index, seed + 7) * 0.22
			strip(root, aspect, x + w / 2, street - tall / 2, w * aspect, tall, color, index)
			table.insert(tops, { x = x + w / 2, w = w, top = street - tall })
			x += w + 0.01 + FilmReel.noise(index, seed + 3) * 0.02
			if x > 1.05 then
				break
			end
		end
		for index = 1, 7 do
			local building = tops[(index - 1) % #tops + 1]
			local wx = building.x + (FilmReel.noise(index, seed + 11) - 0.5) * building.w * 0.6
			local wy = building.top + 0.05 + FilmReel.noise(index, seed + 13) * (street - building.top - 0.12)
			strip(root, aspect, wx, wy, 0.035, 0.045, lit, 10 + index)
		end
		return nil
	end,
	hills = function(root, actor, top, aspect)
		local color = hex(actor.color, Color3.fromRGB(30, 20, 40))
		for index, spot in { { 0.12, 1.6 }, { 0.5, 2.2 }, { 0.88, 1.8 } } do
			local d = spot[2]
			strip(root, aspect, spot[1], top + d / 2 + (index - 2) ^ 2 * 0.03, d, d, color, index, 0.5)
		end
		return nil
	end,
	mesas = function(root, actor, horizon, aspect)
		local color = hex(actor.color, Color3.fromRGB(90, 42, 46))
		for index, spot in { { 0.12, 0.9, 0.2 }, { 0.47, 0.6, 0.13 }, { 0.82, 1.1, 0.24 } } do
			strip(
				root,
				aspect,
				spot[1],
				horizon - spot[3] / 2 + 0.03,
				spot[2],
				spot[3] + 0.06,
				color,
				index,
				0.15
			)
		end
		return nil
	end,
	ground = function(root, actor, top, aspect)
		band(root, aspect, top, hex(actor.color, Color3.fromRGB(60, 60, 60)))
		if actor.color2 then
			local patch = hex(actor.color2, BLACK)
			for index, spot in { { 0.18, 0.06, 0.5 }, { 0.55, 0.12, 0.7 }, { 0.86, 0.07, 0.45 } } do
				strip(root, aspect, spot[1], top + spot[2], spot[3], 0.045, patch, 1 + index, 0.5)
			end
		end
		return nil
	end,
	sea = function(root, actor, top, aspect)
		band(root, aspect, top, hex(actor.color, Color3.fromRGB(30, 50, 110)))
		local glints: { Frame } = {}
		local light = hex(actor.color2, WHITE)
		for index, spot in { { 0.3, 0.05 }, { 0.52, 0.1 }, { 0.72, 0.04 } } do
			table.insert(
				glints,
				strip(root, aspect, spot[1], top + spot[2], 0.34, 0.02, light, 1 + index, 0.5, 0.2)
			)
		end
		return function(_into: number, seconds: number)
			for index, glint in glints do
				local spot = 0.3 + (index - 1) * 0.21
				glint.Position =
					UDim2.fromScale(spot + math.sin(seconds * 1.3 + index) * 0.01, glint.Position.Y.Scale)
			end
		end
	end,
	road = function(root, actor, top, aspect)
		band(root, aspect, top, hex(actor.color, Color3.fromRGB(28, 28, 34)))
		local line = hex(actor.color2, WHITE)
		local y = top + (1 - top) * 0.45
		for index = 0, 7 do
			strip(root, aspect, (index + 0.5) / 4, y, 0.34, 0.025, line, 2 + index)
		end
		return nil
	end,
	seatrow = function(root, actor, top, aspect)
		local color = hex(actor.color, Color3.fromRGB(110, 20, 35))
		for index = 0, 6 do
			strip(root, aspect, (index + 0.5) / 7, top + 0.22, 0.5, 0.48, color, 1 + index, 0.25)
		end
		return nil
	end,
	rain = function(root, actor, _top, aspect)
		local color = hex(actor.color, Color3.fromRGB(196, 206, 224))
		local seed = actor.seed or 1
		local drops: { { shape: Frame, x: number, start: number } } = {}
		for index = 1, 12 do
			local x = FilmReel.noise(index, seed)
			local shape = strip(root, aspect, x, 0.5, 0.012, 0.16, color, index, 0.5, 0.45)
			shape.Rotation = 10
			table.insert(drops, { shape = shape, x = x, start = FilmReel.noise(index, seed + 40) })
		end
		return function(_into: number, seconds: number)
			for _, drop in drops do
				local y = (drop.start + seconds * 1.7) % 1.3 - 0.15
				drop.shape.Position = UDim2.fromScale(drop.x - y * 0.04, y)
			end
		end
	end,
}

-- ACTORS ---------------------------------------------------------------------------

type Builder = (ctx: Ctx, actor: Actor, aspect: number, font: Enum.Font) -> Tick?

local BUILDERS: { [string]: Builder } = {
	sun = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(255, 220, 120))
		disc(ctx, 0.5, 0.5, 1, hex(actor.color2, color), 0.55)
		disc(ctx, 0.5, 0.5, 0.7, color)
		return nil
	end,
	moon = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(240, 240, 215))
		disc(ctx, 0.5, 0.5, 1, color)
		disc(ctx, 0.36, 0.4, 0.22, darker(color, 0.12))
		disc(ctx, 0.62, 0.66, 0.14, darker(color, 0.12))
		return nil
	end,
	planet = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(240, 200, 80))
		local mid = ctx.cw / 2
		if actor.color3 then
			box(ctx, mid, 0.52, ctx.cw * 0.98, 0.12, hex(actor.color3, WHITE), 0.5, -12)
		end
		disc(ctx, mid, 0.5, 0.9, color)
		if actor.color2 then
			local land = hex(actor.color2, WHITE)
			disc(ctx, mid - 0.14, 0.38, 0.25, land)
			disc(ctx, mid + 0.14, 0.62, 0.18, land)
		end
		disc(ctx, mid - 0.18, 0.28, 0.16, WHITE, 0.7)
		return nil
	end,
	comet = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(190, 240, 255))
		local tail = box(ctx, 0.5 + 2.4, 0.5, 4.8, 0.55, color, 0.5)
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new(0.1, 1)
		fade.Rotation = if ctx.face < 0 then 180 else 0
		fade.Parent = tail
		disc(ctx, 0.5, 0.5, 1, WHITE)
		return nil
	end,
	bat = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(5, 2, 8))
		local left = box(ctx, 0.7, 0.45, 1, 0.26, color, 0.5, 20)
		local right = box(ctx, 1.7, 0.45, 1, 0.26, color, 0.5, -20)
		disc(ctx, 1.2, 0.5, 0.6, color)
		return function(_into: number, _seconds: number, frame: number)
			local up = if frame % 4 < 2 then 1 else -1
			left.Rotation = 25 * up
			right.Rotation = -25 * up
		end
	end,
	burst = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(255, 230, 140))
		for index = 0, 5 do
			local angle = math.rad(index * 60)
			box(
				ctx,
				0.5 + math.sin(angle) * 0.33,
				0.5 - math.cos(angle) * 0.33,
				0.09,
				0.3,
				color,
				0.5,
				index * 60
			)
		end
		disc(ctx, 0.5, 0.5, 0.32, color:Lerp(WHITE, 0.5))
		return nil
	end,
	plane = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(200, 210, 220))
		box(ctx, 0.4, 0.32, 0.42, 0.42, darker(color, 0.15), 0.2, -25) -- tail fin
		box(ctx, 1.31, 0.58, 2.3, 0.42, color, 0.5)
		box(ctx, 1.2, 0.66, 0.9, 0.18, darker(color, 0.2), 0.5, 12) -- wing
		disc(ctx, 2.05, 0.52, 0.2, GLASS)
		return nil
	end,
	rocket = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(236, 238, 246))
		local trim = hex(actor.color2, Color3.fromRGB(224, 72, 72))
		local outer = disc(ctx, 0.3, 0.5, 0.7, Color3.fromRGB(255, 138, 61))
		local inner = disc(ctx, 0.36, 0.5, 0.42, Color3.fromRGB(255, 225, 77))
		box(ctx, 0.75, 0.14, 0.55, 0.3, trim, 0.3, -30)
		box(ctx, 0.75, 0.86, 0.55, 0.3, trim, 0.3, 30)
		box(ctx, 1.45, 0.5, 2.0, 0.7, color, 0.5)
		disc(ctx, 2.42, 0.5, 0.62, trim)
		local window = disc(ctx, 1.85, 0.5, 0.34, GLASS)
		outline(window, trim, 2)
		local stop = if actor.beats and actor.beats[1] then actor.beats[1] else math.huge
		return function(into: number, _seconds: number, frame: number)
			local on = into < stop
			outer.Visible = on
			inner.Visible = on
			if on then
				local flick = 0.8 + FilmReel.noise(frame, 5) * 0.4
				outer.Size = UDim2.fromScale(0.7 * flick / ctx.cw, 0.7 * flick)
			end
		end
	end,
	person = function(ctx, actor)
		local body = hex(actor.color, Color3.fromRGB(60, 90, 160))
		local skin = hex(actor.color2, Color3.fromRGB(242, 201, 160))
		local hat = hex(actor.color3, body)
		box(ctx, 0.2, 0.68, 0.36, 0.62, body, 0.45)
		if actor.hat == "knight" then
			-- The helmet hides the head: its visor slit and plume make the 4 shapes.
			box(ctx, 0.2, 0.24, 0.32, 0.32, hat, 0.3)
			box(ctx, 0.25, 0.23, 0.2, 0.045, INK, 0.5)
			box(ctx, 0.17, 0.05, 0.07, 0.17, Color3.fromRGB(214, 48, 49), 0.5, -15)
			return nil
		end
		disc(ctx, 0.2, 0.24, 0.3, skin)
		if actor.hat == "cap" then
			box(ctx, 0.2, 0.12, 0.3, 0.1, hat, 0.4)
			box(ctx, 0.33, 0.155, 0.14, 0.045, hat, 0.4)
		elseif actor.hat == "cowboy" then
			box(ctx, 0.2, 0.06, 0.22, 0.14, hat, 0.3)
			box(ctx, 0.2, 0.135, 0.46, 0.055, hat, 0.5)
		elseif actor.hat == "bow" then
			disc(ctx, 0.29, 0.1, 0.09, hat)
			disc(ctx, 0.36, 0.13, 0.08, hat)
		elseif actor.hat == "helmet" then
			local glass = disc(ctx, 0.2, 0.24, 0.42, hat, 0.6)
			outline(glass, WHITE, 2)
		elseif actor.hat == "fedora" then
			box(ctx, 0.2, 0.085, 0.24, 0.1, hat, 0.25)
			box(ctx, 0.2, 0.135, 0.42, 0.045, hat, 0.5)
		elseif actor.hat == "crown" then
			-- Long hair down the back, a gold crown on top.
			box(ctx, 0.11, 0.33, 0.14, 0.34, hat, 0.45)
			box(ctx, 0.2, 0.09, 0.2, 0.08, Color3.fromRGB(255, 205, 60), 0.15)
		elseif actor.hat == "bun" then
			-- A grey bun and reading glasses: a granny.
			disc(ctx, 0.1, 0.12, 0.15, hat)
			box(ctx, 0.28, 0.23, 0.13, 0.04, INK, 0.5)
		end
		return nil
	end,
	-- An usher in a cape and a mask (Captain Shush): an arm up when standing,
	-- out ahead when the actor is turned to fly. The cape flutters.
	hero = function(ctx, actor)
		local suit = hex(actor.color, USHER_RED)
		local skin = hex(actor.color2, Color3.fromRGB(242, 201, 160))
		local cape = hex(actor.color3, Color3.fromRGB(255, 196, 50))
		local mid = ctx.cw / 2
		local cloak = box(ctx, mid - 0.07, 0.62, 0.3, 0.62, cape, 0.3, 8)
		box(ctx, mid + 0.11, 0.2, 0.08, 0.42, suit, 0.5) -- the arm up
		disc(ctx, mid + 0.11, -0.01, 0.11, skin) -- the fist
		box(ctx, mid, 0.68, 0.32, 0.6, suit, 0.45)
		box(ctx, mid + 0.03, 0.58, 0.14, 0.09, Color3.fromRGB(255, 216, 74), 0.25) -- a gold ticket on the chest
		disc(ctx, mid, 0.26, 0.3, skin)
		box(ctx, mid + 0.03, 0.24, 0.27, 0.07, INK, 0.5) -- the mask
		box(ctx, mid, 0.13, 0.3, 0.1, suit, 0.4) -- the usher's cap
		box(ctx, mid + 0.13, 0.165, 0.14, 0.045, suit, 0.4)
		return function(_into: number, seconds: number)
			cloak.Rotation = (10 + math.sin(seconds * 16) * 8) * ctx.face
		end
	end,
	-- A phone in the dark: it lights up, buzzes and wiggles from beats[1]
	-- (nil: from the start) until beats[2], when it is silenced and goes dark.
	phone = function(ctx, actor)
		local mid = ctx.cw / 2
		local light = hex(actor.color2, Color3.fromRGB(143, 227, 255))
		local dim = darker(light, 0.75)
		local glow = disc(ctx, mid, 0.5, 1.6, light, 0.8)
		local shell = box(ctx, mid, 0.5, 0.5, 0.92, hex(actor.color, Color3.fromRGB(34, 32, 42)), 0.18)
		local screen = box(ctx, mid, 0.47, 0.4, 0.7, light, 0.12)
		local buzz: { Frame } = {}
		for _, side in { -1, 1 } do
			for row = 0, 1 do
				table.insert(
					buzz,
					box(ctx, mid + side * (0.42 + row * 0.13), 0.5, 0.05, 0.4 - row * 0.14, light, 0.5)
				)
			end
		end
		local beats: { number } = actor.beats or {}
		local from, upTo = beats[1] or 0, beats[2] or math.huge
		return function(into: number, _seconds: number, frame: number)
			local lit = into < upTo
			local ringing = lit and into >= from
			local on = ringing and frame % 4 < 2
			for _, mark in buzz do
				mark.Visible = on
			end
			local wiggle = if ringing then (if frame % 2 == 0 then 9 else -9) else 0
			shell.Rotation = wiggle
			screen.Rotation = wiggle
			glow.Visible = ringing
			screen.BackgroundColor3 = if lit then light else dim
		end
	end,
	-- A very tall grown-up in a trench coat: a hat, dark glasses, a
	-- moustache, and three shoes under the coat (one too many).
	coat = function(ctx, actor)
		local cloth = hex(actor.color, Color3.fromRGB(176, 136, 80))
		local skin = hex(actor.color2, Color3.fromRGB(242, 201, 160))
		local hat = hex(actor.color3, Color3.fromRGB(58, 46, 40))
		local mid = ctx.cw / 2
		for _, x in { -0.085, 0, 0.085 } do
			box(ctx, mid + x + 0.015, 0.97, 0.08, 0.05, INK, 0.4)
		end
		box(ctx, mid, 0.58, 0.3, 0.72, cloth, 0.12)
		box(ctx, mid, 0.62, 0.3, 0.035, darker(cloth, 0.3))
		box(ctx, mid, 0.26, 0.2, 0.08, darker(cloth, 0.15), 0.4)
		disc(ctx, mid, 0.16, 0.15, skin)
		box(ctx, mid + 0.03, 0.15, 0.13, 0.035, INK, 0.3) -- dark glasses
		box(ctx, mid + 0.035, 0.195, 0.085, 0.024, Color3.fromRGB(70, 45, 30), 0.5) -- moustache
		box(ctx, mid, 0.075, 0.12, 0.075, hat, 0.25)
		box(ctx, mid, 0.105, 0.23, 0.026, hat, 0.5)
		return nil
	end,
	-- A tyrannosaur: it faces right, snaps its jaw open at each beat (for
	-- 0.08 of the scene) and never stops waving its tiny arms.
	trex = function(ctx, actor)
		local skin = hex(actor.color, Color3.fromRGB(92, 158, 82))
		local belly = hex(actor.color2, skin:Lerp(Color3.fromRGB(240, 230, 170), 0.45))
		box(ctx, 0.27, 0.52, 0.56, 0.15, skin, 0.5, -14) -- tail
		box(ctx, 0.48, 0.84, 0.12, 0.32, darker(skin, 0.15), 0.35) -- far leg
		box(ctx, 0.58, 0.52, 0.5, 0.38, skin, 0.5, -22)
		box(ctx, 0.64, 0.58, 0.28, 0.2, belly, 0.5, -22)
		box(ctx, 0.66, 0.85, 0.13, 0.3, skin, 0.35) -- near leg
		local armA = box(ctx, 0.81, 0.45, 0.13, 0.045, darker(skin, 0.2), 0.5)
		local armB = box(ctx, 0.79, 0.5, 0.12, 0.045, darker(skin, 0.3), 0.5)
		local jaw = box(ctx, 0.9, 0.31, 0.3, 0.075, darker(skin, 0.08), 0.35)
		box(ctx, 0.9, 0.22, 0.36, 0.17, skin, 0.3) -- head
		box(ctx, 0.93, 0.303, 0.26, 0.028, WHITE, 0.2) -- teeth
		disc(ctx, 0.88, 0.17, 0.075, WHITE)
		disc(ctx, 0.893, 0.17, 0.038, INK)
		local beats: { number } = actor.beats or {}
		local jawX = (if ctx.face < 0 then ctx.cw - 0.9 else 0.9) / ctx.cw
		return function(into: number, seconds: number)
			local open = false
			for _, beat in beats do
				if into >= beat and into < beat + 0.08 then
					open = true
				end
			end
			jaw.Rotation = (if open then 24 else 0) * ctx.face
			jaw.Position = UDim2.fromScale(jawX, if open then 0.37 else 0.31)
			local flap = math.sin(seconds * 18) * 35
			armA.Rotation = flap * ctx.face
			armB.Rotation = -flap * ctx.face
		end
	end,
	-- A volcano: a mountain on its corner (stand it on the ground and list
	-- the ground after it to hide its bottom half), lava at the top and
	-- smoke rising.
	volcano = function(ctx, actor)
		local rock = hex(actor.color, Color3.fromRGB(92, 64, 58))
		local lava = hex(actor.color2, Color3.fromRGB(255, 122, 40))
		local mid = ctx.cw / 2
		box(ctx, mid, 1.05, 1, 1, rock, 0.05, 45)
		box(ctx, mid, 0.4, 0.17, 0.1, lava, 0.5)
		local puffs: { Frame } = {}
		for index = 1, 3 do
			table.insert(puffs, disc(ctx, mid, 0.2, 0.14 + index * 0.04, Color3.fromRGB(128, 122, 128), 0.3))
		end
		return function(_into: number, seconds: number)
			for index, puff in puffs do
				local life = (seconds * 0.3 + index / 3) % 1
				puff.Position =
					UDim2.fromScale((mid + math.sin(life * 4 + index) * 0.07) / ctx.cw, 0.3 - life * 0.45)
				puff.BackgroundTransparency = 0.3 + life * 0.65
			end
		end
	end,
	palm = function(ctx, actor)
		local leaf = hex(actor.color, Color3.fromRGB(46, 139, 87))
		local trunk = hex(actor.color2, Color3.fromRGB(140, 98, 57))
		local mid = ctx.cw / 2
		box(ctx, mid, 0.62, 0.06, 0.76, trunk, 0.4, 5)
		local crownX, crownY = mid + 0.03, 0.24
		for index, turn in { 160, 215, -35, 20 } do
			local angle = math.rad(turn)
			box(
				ctx,
				crownX + math.cos(angle) * 0.16,
				crownY + math.sin(angle) * 0.16,
				0.36,
				0.09,
				if index % 2 == 0 then darker(leaf, 0.12) else leaf,
				0.5,
				turn
			)
		end
		disc(ctx, crownX, crownY + 0.04, 0.08, Color3.fromRGB(110, 72, 40))
		return nil
	end,
	-- A street lamp: a glow round the bulb and a pool of light on the
	-- ground under it.
	lamp = function(ctx, actor)
		local post = hex(actor.color, Color3.fromRGB(40, 40, 46))
		local light = hex(actor.color2, Color3.fromRGB(255, 236, 170))
		local mid = ctx.cw / 2
		box(ctx, mid + 0.04, 0.97, 0.56, 0.08, light, 0.5, 0, 0.6) -- the pool
		box(ctx, mid - 0.07, 0.55, 0.035, 0.9, post)
		box(ctx, mid, 0.1, 0.2, 0.05, post, 0.4)
		disc(ctx, mid + 0.05, 0.15, 0.3, light, 0.75) -- the glow
		disc(ctx, mid + 0.05, 0.14, 0.08, light)
		return nil
	end,
	magnifier = function(ctx, actor)
		local rim = hex(actor.color, Color3.fromRGB(60, 44, 30))
		box(ctx, 0.74, 0.74, 0.12, 0.42, rim, 0.4, -45)
		local glass = disc(ctx, 0.42, 0.42, 0.6, Color3.fromRGB(191, 227, 255), 0.55)
		outline(glass, rim, 4)
		box(ctx, 0.34, 0.32, 0.15, 0.05, WHITE, 0.5, -45) -- a glint
		return nil
	end,
	-- A dragon on its feet, facing right, its wings always flapping.
	dragon = function(ctx, actor)
		local scales = hex(actor.color, Color3.fromRGB(70, 160, 90))
		local belly = hex(actor.color2, Color3.fromRGB(240, 214, 120))
		local wing = darker(scales, 0.25)
		box(ctx, 0.32, 0.64, 0.6, 0.14, scales, 0.5, 18) -- tail
		local far = box(ctx, 0.68, 0.3, 0.5, 0.22, wing, 0.3, -30)
		box(ctx, 0.62, 0.86, 0.12, 0.26, darker(scales, 0.12), 0.35) -- far leg
		box(ctx, 0.76, 0.6, 0.56, 0.4, scales, 0.5)
		box(ctx, 0.83, 0.66, 0.34, 0.22, belly, 0.5)
		box(ctx, 0.9, 0.86, 0.13, 0.28, scales, 0.35) -- near leg
		box(ctx, 1.05, 0.38, 0.14, 0.42, scales, 0.5, 25) -- neck
		box(ctx, 1.2, 0.2, 0.34, 0.18, scales, 0.4) -- head
		disc(ctx, 1.19, 0.15, 0.065, INK)
		local near = box(ctx, 0.72, 0.32, 0.46, 0.2, wing:Lerp(scales, 0.4), 0.3, -40)
		return function(_into: number, _seconds: number, frame: number)
			local up = frame % 6 < 3
			far.Rotation = (if up then -50 else -15) * ctx.face
			near.Rotation = (if up then -60 else -20) * ctx.face
		end
	end,
	-- A castle tower: battlements, ivy up one side and a window lit by
	-- whatever is on the screen inside.
	tower = function(ctx, actor)
		local stone = hex(actor.color, Color3.fromRGB(176, 170, 160))
		local glow = hex(actor.color2, Color3.fromRGB(143, 211, 255))
		local mid = ctx.cw / 2
		box(ctx, mid, 0.58, 0.34, 0.84, stone, 0.04)
		for _, x in { -0.12, 0, 0.12 } do
			box(ctx, mid + x, 0.135, 0.075, 0.08, stone, 0.1)
		end
		box(ctx, mid, 0.34, 0.11, 0.15, glow, 0.3)
		box(ctx, mid, 0.9, 0.12, 0.17, darker(stone, 0.5), 0.35)
		box(ctx, mid + 0.155, 0.6, 0.025, 0.74, Color3.fromRGB(60, 140, 70), 0.5) -- ivy
		return nil
	end,
	-- A shield with a gold chevron.
	shield = function(ctx, actor)
		local mid = ctx.cw / 2
		local trim = hex(actor.color2, Color3.fromRGB(255, 216, 74))
		local face =
			box(ctx, mid, 0.5, ctx.cw * 0.9, 0.92, hex(actor.color, Color3.fromRGB(52, 101, 196)), 0.35)
		outline(face, Color3.fromRGB(220, 220, 225), 2)
		box(ctx, mid - 0.13, 0.5, 0.42, 0.12, trim, 0, -40)
		box(ctx, mid + 0.13, 0.5, 0.42, 0.12, trim, 0, 40)
		return nil
	end,
	-- A shark, facing right. List the sea after it to show just its fin
	-- above the water. color3 gives it a bib: it came for a snack.
	shark = function(ctx, actor)
		local skin = hex(actor.color, Color3.fromRGB(122, 140, 160))
		local belly = hex(actor.color2, Color3.fromRGB(235, 240, 245))
		box(ctx, 0.25, 0.44, 0.34, 0.18, skin, 0.4, -35)
		box(ctx, 0.25, 0.66, 0.3, 0.16, skin, 0.4, 35)
		box(ctx, 1.05, 0.4, 0.56, 0.56, skin, 0.12, 45) -- the fin, tip up
		box(ctx, 1.05, 0.62, 1.5, 0.5, skin, 0.5)
		box(ctx, 1.15, 0.74, 1.1, 0.22, belly, 0.5)
		disc(ctx, 1.55, 0.52, 0.09, INK)
		box(ctx, 1.6, 0.74, 0.32, 0.05, WHITE, 0.4) -- a grin
		if actor.color3 then
			local bib = box(ctx, 1.42, 0.9, 0.28, 0.28, WHITE, 0.1, 45)
			stripes(bib, hex(actor.color3, Color3.fromRGB(214, 48, 49)), WHITE, 6, 45)
		end
		return nil
	end,
	-- A banner over a road (START, FINISH): two poles, a chequered band and
	-- its word.
	banner = function(ctx, actor, _aspect, font)
		local cloth = hex(actor.color, WHITE)
		local ink = hex(actor.color2, INK)
		local mid = ctx.cw / 2
		for _, side in { -1, 1 } do
			box(ctx, mid + side * ctx.cw * 0.45, 0.6, 0.05, 0.8, Color3.fromRGB(200, 200, 205))
		end
		local chequers = box(ctx, mid, 0.24, ctx.cw * 0.92, 0.3, WHITE, 0.05)
		stripes(chequers, ink, cloth, 10, 0)
		box(ctx, mid, 0.24, ctx.cw * 0.46, 0.26, cloth, 0.1)
		words(ctx, mid, 0.24, ctx.cw * 0.42, 0.22, actor.text or "", font, ink)
		return nil
	end,
	puddle = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(122, 62, 30))
		box(ctx, ctx.cw / 2, 0.55, ctx.cw, 0.8, color, 0.5)
		box(ctx, ctx.cw * 0.4, 0.4, ctx.cw * 0.3, 0.25, color:Lerp(WHITE, 0.35), 0.5)
		return nil
	end,
	-- A soda cup with a lid and a straw.
	cup = function(ctx, actor)
		local mid = ctx.cw / 2
		box(ctx, mid + 0.08, 0.12, 0.05, 0.42, hex(actor.color2, WHITE), 0.3, 12)
		local body = box(ctx, mid, 0.6, 0.42, 0.74, WHITE, 0.1)
		stripes(body, hex(actor.color, Color3.fromRGB(214, 64, 69)), WHITE, 3, 0)
		box(ctx, mid, 0.24, 0.48, 0.07, Color3.fromRGB(230, 230, 235), 0.4)
		return nil
	end,
	pelican = function(ctx, actor)
		local white = Color3.fromRGB(247, 247, 242)
		box(ctx, 0.36, 0.91, 0.14, 0.16, Color3.fromRGB(242, 163, 58), 0.3) -- legs
		box(ctx, 0.4, 0.62, 0.62, 0.42, white, 0.5) -- body
		box(ctx, 0.36, 0.6, 0.4, 0.22, Color3.fromRGB(217, 221, 227), 0.5, -12) -- wing
		disc(ctx, 0.66, 0.3, 0.3, white) -- head
		disc(ctx, 0.71, 0.26, 0.06, INK) -- eye
		box(ctx, 0.92, 0.4, 0.38, 0.1, Color3.fromRGB(34, 34, 38), 0.2) -- the slate (lower beak)
		local stick = box(ctx, 0.91, 0.32, 0.4, 0.075, WHITE, 0.2) -- the striped stick (upper beak)
		stripes(stick, Color3.fromRGB(30, 30, 34), WHITE, 6, 0)
		box(ctx, 0.63, 0.15, 0.22, 0.07, Color3.fromRGB(192, 57, 43), 0.4, -10) -- red beret
		if actor.helmet then
			local glass = disc(ctx, 0.7, 0.3, 0.52, Color3.fromRGB(191, 227, 255), 0.7)
			outline(glass, WHITE, 2)
		end
		local beats: { number } = actor.beats or {}
		return function(into: number)
			local open = false
			for _, beat in beats do
				if into >= beat and into < beat + 0.05 then
					open = true
				end
			end
			stick.Rotation = (if open then -22 else 0) * ctx.face
			stick.Position = UDim2.fromScale(
				(if ctx.face < 0 then ctx.cw - 0.91 else 0.91) / ctx.cw,
				if open then 0.27 else 0.32
			)
		end
	end,
	alien = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(123, 211, 137))
		local mid = ctx.cw / 2
		box(ctx, mid, 0.27, 0.035, 0.2, color)
		disc(ctx, mid, 0.16, 0.09, color)
		box(ctx, mid, 0.66, 0.5, 0.62, color, 0.5)
		disc(ctx, mid, 0.52, 0.22, WHITE)
		local pupil = disc(ctx, mid, 0.53, 0.1, INK)
		return function(_into: number, seconds: number)
			pupil.Position = UDim2.fromScale((mid + math.sin(seconds * 2) * 0.04) / ctx.cw, 0.53)
		end
	end,
	car = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(214, 64, 69))
		box(ctx, 1.05, 0.32, 1.2, 0.42, color, 0.35)
		box(ctx, 1.1, 0.33, 0.85, 0.24, Color3.fromRGB(159, 214, 255), 0.3)
		box(ctx, 1.19, 0.6, 2.3, 0.42, color, 0.3)
		box(ctx, 2.3, 0.55, 0.1, 0.08, Color3.fromRGB(255, 232, 138), 0.3)
		local spokes: { Frame } = {}
		for _, x in { 0.55, 1.85 } do
			disc(ctx, x, 0.82, 0.36, Color3.fromRGB(27, 27, 31))
			table.insert(spokes, box(ctx, x, 0.82, 0.3, 0.06, Color3.fromRGB(200, 200, 200)))
		end
		local roll = actor.roll or 0
		return function(_into: number, seconds: number, _frame: number, x: number, scale: number)
			-- Wheels turn with how far the car has gone, plus `roll` on a moving road.
			local turned = math.deg(x * 2 / math.max(scale, 0.1)) * 20 + roll * 360 * seconds
			for _, spoke in spokes do
				spoke.Rotation = turned
			end
		end
	end,
	police = function(ctx, actor)
		local body = hex(actor.color, Color3.fromRGB(242, 244, 248))
		local lights = {
			box(ctx, 0.95, 0.06, 0.2, 0.1, Color3.fromRGB(230, 40, 50), 0.3),
			box(ctx, 1.17, 0.06, 0.2, 0.1, Color3.fromRGB(40, 90, 230), 0.3),
		}
		box(ctx, 1.05, 0.32, 1.2, 0.42, body, 0.35)
		box(ctx, 1.1, 0.33, 0.85, 0.24, Color3.fromRGB(159, 214, 255), 0.3)
		box(ctx, 1.19, 0.6, 2.3, 0.42, body, 0.3)
		box(ctx, 1.19, 0.6, 2.3, 0.1, Color3.fromRGB(40, 70, 160))
		local spokes: { Frame } = {}
		for _, x in { 0.55, 1.85 } do
			disc(ctx, x, 0.82, 0.36, Color3.fromRGB(27, 27, 31))
			table.insert(spokes, box(ctx, x, 0.82, 0.3, 0.06, Color3.fromRGB(200, 200, 200)))
		end
		local roll = actor.roll or 0
		return function(_into: number, seconds: number, frame: number, x: number, scale: number)
			local red = frame % 6 < 3
			lights[1].BackgroundTransparency = if red then 0 else 0.8
			lights[2].BackgroundTransparency = if red then 0.8 else 0
			local turned = math.deg(x * 2 / math.max(scale, 0.1)) * 20 + roll * 360 * seconds
			for _, spoke in spokes do
				spoke.Rotation = turned
			end
		end
	end,
	building = function(ctx, actor, _aspect, font)
		local color = hex(actor.color, Color3.fromRGB(26, 34, 70))
		local sign = hex(actor.color2, Color3.fromRGB(255, 212, 90))
		local mid = ctx.cw / 2
		box(ctx, mid, 0.55, ctx.cw * 0.95, 0.9, color, 0.04)
		box(ctx, mid, 0.22, ctx.cw * 0.78, 0.16, sign, 0.2)
		words(ctx, mid, 0.22, ctx.cw * 0.7, 0.13, actor.text or "", font, color)
		box(ctx, mid - 0.25, 0.62, 0.18, 0.2, sign, 0.1, 0, 0.35)
		box(ctx, mid + 0.25, 0.62, 0.18, 0.2, sign, 0.1, 0, 0.35)
		return nil
	end,
	bucket = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(214, 64, 69))
		local trim = hex(actor.color2, WHITE)
		local mid = ctx.cw / 2
		-- `count` puffs of popcorn on top (nil: 3; 0: someone ate it all).
		for index, spot in { { -0.14, 0.27 }, { 0, 0.2 }, { 0.15, 0.27 } } do
			if index <= (actor.count or 3) then
				disc(ctx, mid + spot[1], spot[2], 0.28, CREAM)
			end
		end
		local body = box(ctx, mid, 0.68, 0.62, 0.6, WHITE, 0.08)
		stripes(body, color, trim, 5, 0)
		box(ctx, mid, 0.38, 0.7, 0.07, trim, 0.3)
		return nil
	end,
	cactus = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(47, 74, 42))
		box(ctx, 0.3, 0.55, 0.16, 0.9, color, 0.5)
		box(ctx, 0.17, 0.56, 0.18, 0.08, color, 0.5)
		box(ctx, 0.11, 0.45, 0.08, 0.26, color, 0.5)
		box(ctx, 0.43, 0.42, 0.16, 0.08, color, 0.5)
		box(ctx, 0.49, 0.32, 0.08, 0.22, color, 0.5)
		return nil
	end,
	flag = function(ctx, actor)
		box(ctx, 0.1, 0.5, 0.04, 1, Color3.fromRGB(220, 220, 220))
		box(ctx, 0.34, 0.18, 0.45, 0.3, hex(actor.color, WHITE), 0.05)
		disc(ctx, 0.34, 0.18, 0.16, hex(actor.color2, Color3.fromRGB(224, 72, 72)))
		return nil
	end,
	jar = function(ctx, actor)
		local mid = ctx.cw / 2
		box(ctx, mid, 0.58, 0.7, 0.72, hex(actor.color, Color3.fromRGB(192, 57, 43)), 0.2)
		box(ctx, mid, 0.16, 0.6, 0.16, hex(actor.color2, Color3.fromRGB(46, 125, 50)), 0.2)
		box(ctx, mid, 0.58, 0.5, 0.24, CREAM, 0.1)
		return nil
	end,
	vault = function(ctx, actor)
		local trim = hex(actor.color2, Color3.fromRGB(95, 104, 117))
		local door = disc(ctx, 0.5, 0.5, 1, hex(actor.color, Color3.fromRGB(154, 163, 175)))
		outline(door, trim, 6)
		box(ctx, 0.5, 0.5, 0.78, 0.08, trim, 0.5)
		box(ctx, 0.5, 0.5, 0.08, 0.78, trim, 0.5)
		disc(ctx, 0.5, 0.5, 0.24, trim)
		return nil
	end,
	nacho = function(ctx, actor)
		local chip = box(ctx, 0.5, 0.5, 0.64, 0.64, hex(actor.color, Color3.fromRGB(242, 178, 51)), 0.06, 45)
		outline(chip, hex(actor.color2, Color3.fromRGB(217, 134, 28)), 4)
		for _, side in { -1, 1 } do
			disc(ctx, 0.5 + side * 0.1, 0.4, 0.13, WHITE)
			disc(ctx, 0.5 + side * 0.085, 0.42, 0.06, INK)
			box(ctx, 0.5 + side * 0.1, 0.31, 0.16, 0.04, INK, 0.5, -20 * side)
		end
		return nil
	end,
	ghost = function(ctx, actor)
		local mid = ctx.cw / 2
		box(ctx, mid, 0.48, 0.66, 0.85, hex(actor.color, Color3.fromRGB(244, 244, 255)), 0.5, 0, 0.1)
		disc(ctx, mid - 0.1, 0.38, 0.12, Color3.fromRGB(27, 16, 48))
		disc(ctx, mid + 0.1, 0.38, 0.12, Color3.fromRGB(27, 16, 48))
		disc(ctx, mid, 0.58, 0.14, Color3.fromRGB(27, 16, 48))
		return nil
	end,
	heart = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(255, 77, 122))
		local mid = ctx.cw / 2
		box(ctx, mid, 0.6, 0.6, 0.6, color, 0.1, 45)
		disc(ctx, mid - 0.2, 0.36, 0.5, color)
		disc(ctx, mid + 0.2, 0.36, 0.5, color)
		return nil
	end,
	kernel = function(ctx, actor)
		local color = hex(actor.color, CREAM)
		disc(ctx, 0.45, 0.56, 0.8, color)
		disc(ctx, 0.72, 0.4, 0.62, color:Lerp(Color3.fromRGB(255, 220, 120), 0.35))
		return nil
	end,
	tumbleweed = function(ctx, actor)
		local color = hex(actor.color, Color3.fromRGB(138, 106, 58))
		local ring = disc(ctx, 0.5, 0.5, 0.9, color, 1)
		outline(ring, color, 3)
		box(ctx, 0.5, 0.5, 0.85, 0.06, color, 0.5, 30)
		box(ctx, 0.5, 0.5, 0.85, 0.06, color, 0.5, -40)
		return nil
	end,
	drip = function(ctx, actor)
		box(ctx, ctx.cw / 2, 0.5, ctx.cw * 0.9, 0.9, hex(actor.color, Color3.fromRGB(255, 210, 63)), 0.5)
		return nil
	end,
	ticket = function(ctx, actor)
		box(ctx, ctx.cw / 2, 0.5, ctx.cw * 0.97, 0.9, hex(actor.color, CREAM), 0.15)
		box(ctx, ctx.cw * 0.7, 0.5, 0.05, 0.8, hex(actor.color2, Color3.fromRGB(192, 57, 43)))
		return nil
	end,
	torch = function(ctx, actor)
		local light =
			box(ctx, ctx.cw * 0.75, 0.5, ctx.cw / 2, 1, hex(actor.color, Color3.fromRGB(255, 242, 168)), 0.5)
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Rotation = if ctx.face < 0 then 180 else 0
		fade.Parent = light
		return nil
	end,
	rect = function(ctx, actor)
		box(ctx, ctx.cw / 2, 0.5, ctx.cw, 1, hex(actor.color, WHITE))
		return nil
	end,
	caption = function(ctx, actor, _aspect, font)
		words(
			ctx,
			ctx.cw / 2,
			0.5,
			ctx.cw,
			1,
			actor.text or "",
			font,
			hex(actor.color, WHITE),
			hex(actor.color2, INK)
		)
		return nil
	end,
	bubble = function(ctx, actor, _aspect, font)
		box(ctx, 0.8, 0.86, 0.22, 0.22, WHITE, 0.1, 45) -- the tail, under the box
		local cloud = box(ctx, ctx.cw / 2, 0.42, ctx.cw * 0.97, 0.78, WHITE, 0.35)
		outline(cloud, INK, 2)
		words(ctx, ctx.cw / 2, 0.42, ctx.cw * 0.88, 0.56, actor.text or "", font, INK)
		return nil
	end,
}

-- THE PLAYER -----------------------------------------------------------------------

-- Every shape in `root` and how see-through it is by itself, for fading.
local function collectFades(root: Instance): ({ Fade }, { { stroke: UIStroke, base: number } })
	local fades: { Fade } = {}
	local strokes: { { stroke: UIStroke, base: number } } = {}
	for _, item in root:GetDescendants() do
		if item:IsA("TextLabel") then
			local label: TextLabel = item
			table.insert(fades, {
				object = label :: GuiObject,
				background = label.BackgroundTransparency,
				text = label.TextTransparency,
			})
		elseif item:IsA("GuiObject") then
			table.insert(fades, { object = item, background = item.BackgroundTransparency })
		elseif item:IsA("UIStroke") then
			table.insert(strokes, { stroke = item, base = item.Transparency })
		end
	end
	return fades, strokes
end

local function setAlpha(live: Live, alpha: number)
	if live.alpha == alpha then
		return
	end
	live.alpha = alpha
	local keep = 1 - alpha
	for _, fade in live.fades do
		fade.object.BackgroundTransparency = 1 - (1 - fade.background) * keep
		local text = fade.text
		if text then
			(fade.object :: TextLabel).TextTransparency = 1 - (1 - text) * keep
		end
	end
	for _, entry in live.strokes do
		entry.stroke.Transparency = 1 - (1 - entry.base) * keep
	end
end

-- `parent` gets the film's frame (the caller sizes and places it); `aspect`
-- is that frame's width in its heights; `zIndex` its ZIndex among siblings.
function FilmPlayer.new(
	parent: Instance,
	aspect: number,
	filmSeconds: number,
	fps: number,
	zIndex: number
): Player
	local frame = Instance.new("Frame")
	frame.Name = "Film"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = BLACK
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.ZIndex = zIndex
	frame.Visible = false
	frame.Parent = parent

	local sky = Instance.new("Frame")
	sky.Name = "Sky"
	sky.Size = UDim2.fromScale(1, 1)
	sky.BackgroundColor3 = WHITE
	sky.BorderSizePixel = 0
	sky.ZIndex = 1
	sky.Parent = frame
	local skyGradient = Instance.new("UIGradient")
	skyGradient.Rotation = 90
	skyGradient.Parent = sky

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.ZIndex = 2
	stage.Parent = frame

	-- The old-film look over everything: a flash, a flicker, grain, a scratch
	-- and darker edges.
	local function overlay(name: string, color: Color3, z: number): Frame
		local layer = Instance.new("Frame")
		layer.Name = name
		layer.Size = UDim2.fromScale(1, 1)
		layer.BackgroundColor3 = color
		layer.BackgroundTransparency = 1
		layer.BorderSizePixel = 0
		layer.ZIndex = z
		layer.Parent = frame
		return layer
	end
	local flash = overlay("Flash", WHITE, 10)
	local flicker = overlay("Flicker", BLACK, 11)
	for index, rotation in { 0, 90 } do
		local edge = overlay(`Edge{index}`, BLACK, 12)
		edge.BackgroundTransparency = 0
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = rotation
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.12, 1),
			NumberSequenceKeypoint.new(0.88, 1),
			NumberSequenceKeypoint.new(1, 0.45),
		})
		gradient.Parent = edge
	end
	local grain: { Frame } = {}
	for index = 1, 3 do
		local speck = overlay(`Grain{index}`, Color3.fromRGB(20, 16, 12), 13)
		speck.AnchorPoint = HALF
		speck.Size = UDim2.fromScale(0.006, 0.006 * aspect * 1.4)
		table.insert(grain, speck)
	end
	local scratch = overlay("Scratch", Color3.fromRGB(237, 230, 214), 13)
	scratch.AnchorPoint = Vector2.new(0.5, 0)
	scratch.Size = UDim2.fromScale(0.0015, 1)

	local partsByScenes: { [number]: { FilmReel.Part } } = {}
	local lives: { Live } = {}
	local current = "" -- the film and part on the stage now
	local scene: Scene? = nil
	local font = Enum.Font.FredokaOne
	-- The leader's and title's own shapes.
	local leaderNumber: TextLabel? = nil
	local leaderHand: Frame? = nil
	local titleGroup: Frame? = nil
	local endWords: TextLabel? = nil

	local function clearStage()
		for _, child in stage:GetChildren() do
			child:Destroy()
		end
		table.clear(lives)
		scene = nil
		leaderNumber, leaderHand, titleGroup, endWords = nil, nil, nil, nil
		stage.Position = UDim2.fromScale(0, 0)
		flash.BackgroundTransparency = 1
	end

	local function container(name: string, w: number, h: number, ax: number, ay: number, z: number): Frame
		local root = Instance.new("Frame")
		root.Name = name
		root.AnchorPoint = Vector2.new(ax, ay)
		root.Size = UDim2.fromScale(w / aspect, h)
		root.BackgroundTransparency = 1
		root.ZIndex = z
		root.Parent = stage
		return root
	end

	local function buildLeader()
		skyGradient.Color = ColorSequence.new(Color3.fromRGB(150, 146, 138), Color3.fromRGB(96, 92, 86))
		local root = container("Leader", aspect, 1, 0, 0, 1)
		local ctx: Ctx = { root = root, cw = aspect, face = 1, z = 0 }
		local mid = aspect / 2
		box(ctx, mid, 0.5, aspect, 0.012, Color3.fromRGB(60, 58, 54))
		box(ctx, mid, 0.5, 0.012, 1, Color3.fromRGB(60, 58, 54))
		for _, d in { 0.86, 0.66 } do
			local ring = disc(ctx, mid, 0.5, d, WHITE, 1)
			outline(ring, Color3.fromRGB(240, 236, 228), 3)
		end
		-- The sweeping hand: a bar whose top half shows, turning about its middle.
		local hand = box(ctx, mid, 0.5, 0.02, 0.86, WHITE, nil, 0, 1)
		local half = Instance.new("Frame")
		half.Size = UDim2.fromScale(1, 0.5)
		half.BackgroundColor3 = Color3.fromRGB(60, 58, 54)
		half.BorderSizePixel = 0
		half.Parent = hand
		leaderHand = hand
		leaderNumber = words(ctx, mid, 0.5, 0.5, 0.5, "3", Enum.Font.GothamBlack, Color3.fromRGB(40, 38, 34))
	end

	local function buildTitle(film: Film)
		skyGradient.Color = gradientOf(film.paper)
		local root = container("Title", aspect, 1, 0, 0, 1)
		titleGroup = root
		local ctx: Ctx = { root = root, cw = aspect, face = 1, z = 0 }
		local ink = hex(film.ink, WHITE)
		local shade = if (ink.R + ink.G + ink.B) > 1.5
			then Color3.fromRGB(20, 14, 26)
			else Color3.fromRGB(255, 240, 214)
		words(ctx, aspect / 2, 0.15, aspect * 0.5, 0.1, STUDIO_NAME, Enum.Font.Oswald, ink:Lerp(shade, 0.25))
		words(ctx, aspect / 2, 0.47, aspect * 0.9, 0.42, film.title, font, ink, shade)
		words(ctx, aspect / 2, 0.8, aspect * 0.7, 0.12, film.tagline, Enum.Font.Oswald, ink:Lerp(shade, 0.15))
	end

	local function buildEnding(film: Film)
		skyGradient.Color = ColorSequence.new(Color3.fromRGB(8, 8, 10), Color3.fromRGB(16, 14, 18))
		local root = container("Ending", aspect, 1, 0, 0, 1)
		local ctx: Ctx = { root = root, cw = aspect, face = 1, z = 0 }
		endWords = words(ctx, aspect / 2, 0.5, aspect * 0.6, 0.4, "THE END", font, hex(film.ink, WHITE))
	end

	local function buildScene(film: Film, number: number)
		local this = film.scenes[number]
		scene = this
		skyGradient.Color = gradientOf(this.sky)
		for index, actor in this.actors do
			local kind = FilmReels.kinds[actor.kind]
			if kind == nil then
				continue
			end
			local root: Frame
			local tick: Tick? = nil
			local baseW: number, baseH: number
			if kind.full then
				root = container(actor.kind, aspect, 1, 0, 0, index)
				baseW, baseH = 1, 1
				local builder = FULL[actor.kind]
				if builder then
					tick = builder(root, actor, actor.keys[1].y, aspect)
				end
			else
				local w = if actor.kind == "rect" then actor.w or 1 else kind.w
				local h = if actor.kind == "rect" then actor.h or 1 else kind.h
				root = container(actor.kind, w, h, kind.ax, kind.ay, index)
				baseW, baseH = w / aspect, h
				local builder = BUILDERS[actor.kind]
				if builder then
					local ctx: Ctx = { root = root, cw = w / h, face = actor.face or 1, z = 0 }
					tick = builder(ctx, actor, aspect, font)
				end
			end
			local fades, strokes = collectFades(root)
			table.insert(lives, {
				actor = actor,
				kind = kind,
				root = root,
				baseW = baseW,
				baseH = baseH,
				tick = tick,
				fades = fades,
				strokes = strokes,
			})
		end
	end

	local function applyScene(into: number, seconds: number, frameNumber: number, moving: boolean)
		local this = scene
		if this == nil then
			return
		end
		for _, live in lives do
			local actor = live.actor
			local shown = FilmReel.shows(actor.from, actor.to, into)
			if live.shown ~= shown then
				live.shown = shown
				live.root.Visible = shown
			end
			if not shown then
				continue
			end
			local x, y, s, r, a = FilmReel.pose(actor.keys, into, actor.linear)
			if actor.bob then
				y -= math.abs(math.sin(seconds * math.pi * 2)) * actor.bob
			end
			if actor.spin then
				r += actor.spin * seconds
			end
			if live.kind.full then
				live.root.Position = UDim2.fromScale(-(x % 1), 0)
			else
				live.root.Position = UDim2.fromScale(x, y)
				if live.scale ~= s then
					live.scale = s
					live.root.Size = UDim2.fromScale(live.baseW * s, live.baseH * s)
				end
				if live.turn ~= r then
					live.turn = r
					live.root.Rotation = r
				end
			end
			setAlpha(live, a)
			local tick = live.tick
			if tick then
				tick(into, seconds, frameNumber, x, s)
			end
		end
		-- Shakes and flashes only while the film moves.
		local shake = this.shake
		if moving and shake and into >= shake[1] and into <= shake[2] then
			local amount = shake[3]
			stage.Position = UDim2.fromScale(
				(FilmReel.noise(frameNumber, 1) - 0.5) * amount * 2 / aspect,
				(FilmReel.noise(frameNumber, 2) - 0.5) * amount * 2
			)
		else
			stage.Position = UDim2.fromScale(0, 0)
		end
		local lit = false
		if moving then
			local flashes: { number } = this.flashes or {}
			for _, moment in flashes do
				if into >= moment and into < moment + 0.015 then
					lit = true
				end
			end
		end
		flash.BackgroundTransparency = if lit then 0.2 else 1
	end

	local function applyFilmLook(frameNumber: number, moving: boolean)
		if not moving then
			flicker.BackgroundTransparency = 1
			scratch.Visible = false
			for _, speck in grain do
				speck.Visible = false
			end
			return
		end
		flicker.BackgroundTransparency = 0.9 + FilmReel.noise(frameNumber, 3) * 0.1
		scratch.Visible = FilmReel.noise(frameNumber, 4) > 0.88
		if scratch.Visible then
			scratch.Position = UDim2.fromScale(0.05 + FilmReel.noise(frameNumber, 6) * 0.9, 0)
		end
		for index, speck in grain do
			local on = FilmReel.noise(frameNumber, 10 + index) > 0.55
			speck.Visible = on
			if on then
				speck.Position = UDim2.fromScale(
					FilmReel.noise(frameNumber, 20 + index),
					FilmReel.noise(frameNumber, 30 + index)
				)
			end
		end
	end

	local player: Player
	local wasMoving = false

	local function show(film: Film, filmTime: number, moving: boolean)
		local count = #film.scenes
		local parts = partsByScenes[count]
		if parts == nil then
			parts = FilmReel.parts(filmSeconds, count)
			partsByScenes[count] = parts
		end
		local part, into = FilmReel.partAt(parts, filmTime)
		local key = `{film.title}|{part.kind}|{part.scene}`
		local fresh = key ~= current
		if fresh then
			clearStage()
			current = key
			font = fontOf(film.font)
			if part.kind == "leader" then
				buildLeader()
			elseif part.kind == "title" then
				buildTitle(film)
			elseif part.kind == "scene" then
				buildScene(film, part.scene)
			else
				buildEnding(film)
			end
			frame.Visible = true
		end
		if not (fresh or moving) then
			if wasMoving then
				-- It just stopped moving: no grain, flicker, shake or flash on a still.
				wasMoving = false
				applyFilmLook(0, false)
				stage.Position = UDim2.fromScale(0, 0)
				flash.BackgroundTransparency = 1
			end
			return -- a still: drawn once per part
		end
		wasMoving = moving
		local seconds = filmTime - part.from
		local frameNumber = FilmReel.frameAt(filmTime, fps)
		if part.kind == "leader" then
			local number = leaderNumber
			if number then
				number.Text = tostring(FilmReel.leaderNumber(into))
			end
			local hand = leaderHand
			if hand then
				hand.Rotation = (into * 3 % 1) * 360
			end
		elseif part.kind == "title" then
			local group = titleGroup
			if group then
				local grow = 0.94 + 0.06 * into
				group.Size = UDim2.fromScale(grow, grow)
				group.Position = UDim2.fromScale((1 - grow) / 2, (1 - grow) / 2)
			end
		elseif part.kind == "scene" then
			applyScene(into, seconds, frameNumber, moving)
		else
			local closing = endWords
			if closing then
				closing.TextTransparency = if into < 0.15 then 1 - into / 0.15 else 0
			end
		end
		applyFilmLook(frameNumber, moving)
	end

	local function blank()
		if current ~= "" then
			clearStage()
			current = ""
		end
		frame.Visible = false
	end

	player = {
		frame = frame,
		show = show,
		blank = blank,
		destroy = function()
			clearStage()
			frame:Destroy()
		end,
	}
	return player
end

-- Every kind the films use has a way to draw it (a missing one is skipped).
function FilmPlayer.missingKinds(): { string }
	local missing: { string } = {}
	for name, kind in FilmReels.kinds do
		if (kind.full and FULL[name] == nil) or (not kind.full and BUILDERS[name] == nil) then
			table.insert(missing, name)
		end
	end
	return missing
end

return FilmPlayer
