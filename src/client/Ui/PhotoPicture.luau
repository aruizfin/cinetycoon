--!strict
-- PhotoPicture: an instant photo of a creature (D-103, "Catch it on
-- camera"; docs/38-STAR-PHOTOS.md). [Release]
--
-- A cream paper with the creature on a burst of rays, in the very second the
-- player caught, its name and its stars underneath, and its signature
-- across the corner once it signed. A creature with no photo yet is a dark
-- shape with a question mark. It hangs on the Star Wall (StarWallController)
-- and shows in the camera and on its card (PhotoController).
--
-- Drawn from the game's own models (CreatureStill) in a ViewportFrame, so no
-- picture is ever uploaded. Nothing in it moves, and a ViewportFrame that
-- stands still is drawn once.
--
-- Looks only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Creatures = require(Shared:WaitForChild("Creatures"))
local PhotoMoments = require(Logic:WaitForChild("PhotoMoments"))
local PhotoViews = require(Logic:WaitForChild("PhotoViews"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))

local Ui = script.Parent
local CreatureStill = require(Ui.Parent:WaitForChild("CreatureStill"))
local Kit = require(Ui:WaitForChild("Kit"))
local PhotoStars = require(Ui:WaitForChild("PhotoStars"))
local Theme = require(Ui:WaitForChild("Theme"))

local PhotoPicture = {}

local HAND = Font.fromEnum(Enum.Font.PermanentMarker) -- what a star signs with
local FIELD_OF_VIEW = 30
-- The picture on its paper, as shares of the paper; the strip under it
-- holds the name and the stars.
local WINDOW = { x = 0.05, y = 0.045, w = 0.9, h = 0.7 }
local STRIP = { x = 0.05, y = 0.765, w = 0.9, h = 0.2 }
local TITLE = { x = 0.08, w = 0.84 } -- in the strip: the longest name keeps off the paper's edges
local PLAIN = Color3.fromRGB(150, 146, 156) -- the light from everywhere...
local LAMP = Color3.fromRGB(255, 250, 240) -- ...and from over the photographer's shoulder
-- The burst of rays behind the creature: every second 15 degrees is lit.
local RAYS = 12
local RAY_SPREAD = math.rad(15)
local RAY_LENGTH = 17 -- studs: past the picture's corners
local RAYS_BEHIND = 7 -- studs behind what the picture is centred on
local RAYS_UP = -0.06 -- their middle: a little under the picture's, per stud of its height

export type Photo = {
	stars: number, -- 1 to 3; 0: no photo yet
	action: string?,
	at: number?,
	signed: boolean?,
}

export type Props = {
	species: string,
	photo: Photo?, -- nil, or with no stars: its dark shape
	title: string?, -- its name under the picture
	note: string?, -- a line under the name, instead of the stars
	visits: string?, -- beside the stars: "4 visits"
	rated: boolean?, -- its stars show (a Rare's or an Epic's photo has none)
	bare: boolean?, -- the picture alone: no paper round it
	outlined: boolean?, -- on the menus' card stock: on a screen, not on a wall
	maxText: number?, -- px: the biggest its letters get (a wall's canvas is big)
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	rotation: number?,
	order: number?,
}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

-- The rays, in the picture's own axes: `middle` on the picture's plane,
-- `right` and `up` along it, `look` away from the camera.
local function burst(
	parent: Instance,
	middle: Vector3,
	right: Vector3,
	up: Vector3,
	look: Vector3,
	color: Color3
)
	local high = RAY_LENGTH * math.tan(RAY_SPREAD)
	for index = 0, RAYS - 1 do
		local angle = index * 2 * RAY_SPREAD
		-- A wedge's thin end is on `middle`: it runs out along `out` and
		-- opens toward `side`.
		local out = right * math.cos(angle) + up * math.sin(angle)
		local side = up * math.cos(angle) - right * math.sin(angle)
		local ray = Instance.new("WedgePart")
		ray.Name = "Ray"
		ray.Anchored = true
		ray.Size = Vector3.new(0.1, high, RAY_LENGTH)
		ray.CFrame = CFrame.fromMatrix(middle + side * high / 2 + out * RAY_LENGTH / 2, look, side, out)
		ray.Color = color
		ray.Material = Enum.Material.Neon -- one flat colour, whatever the light
		ray.Parent = parent
	end
end

-- A ViewportFrame that looks at a creature the way `view` says, whatever
-- shape its box has: a narrow one steps back until all of it fits.
local function viewport(parent: Instance, name: string, view: PhotoViews.View): (ViewportFrame, CFrame)
	local frame = Instance.new("ViewportFrame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Ambient = PLAIN
	frame.LightColor = LAMP
	local at = Vector3.new(view.x, view.up, view.z)
	local turn, tip = math.rad(view.turn), math.rad(view.tip)
	local toCamera =
		Vector3.new(math.sin(turn) * math.cos(tip), math.sin(tip), -math.cos(turn) * math.cos(tip))
	-- The camera's turn, at the middle of the picture: `fit` steps back from it.
	local aim = CFrame.lookAt(at, at - toCamera) * CFrame.Angles(0, 0, math.rad(view.roll))
	frame.LightDirection = aim:VectorToWorldSpace(Vector3.new(0.45, -0.8, -1))
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = frame
	local function fit()
		local size = frame.AbsoluteSize
		local ratio = if size.Y > 0 then math.min(size.X / size.Y, 1) else 1
		local far = view.height / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2)) / math.max(ratio, 0.2)
		camera.CFrame = aim * CFrame.new(0, 0, far)
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	frame.Parent = parent
	frame.CurrentCamera = camera
	return frame, aim
end

-- The picture itself: rays, the creature (or its dark shape) and what it
-- signed.
local function picture(parent: Instance, props: Props): Frame
	local window = Instance.new("Frame")
	window.Name = "Picture"
	window.BorderSizePixel = 0
	local view = PhotoViews.of(props.species)
	local moment = PhotoMoments.of(props.species)
	if view == nil or moment == nil then
		window.BackgroundColor3 = hex(PhotoViews.NIGHT.dark)
		window.Parent = parent
		return window
	end
	local photo = props.photo
	local taken = photo ~= nil and photo.stars > 0
	window.BackgroundColor3 = hex(if taken then view.dark else PhotoViews.NIGHT.dark)
	local scene, aim = viewport(window, "Scene", view)
	burst(
		scene,
		aim * Vector3.new(0, RAYS_UP * view.height, -RAYS_BEHIND),
		aim.RightVector,
		aim.UpVector,
		aim.LookVector,
		hex(if taken then view.light else PhotoViews.NIGHT.light)
	)

	-- The creature comes when its model is there: the server loads them.
	local stop = CreatureStill.whenReady(props.species, function()
		local model = if taken and photo
			then CreatureStill.make(props.species, photo.action, photo.at)
			else CreatureStill.make(props.species, moment.action, moment.best)
		if model == nil then
			return
		end
		local tint = model:GetAttribute("TintColor")
		if not taken then
			CreatureStill.darken(model, hex(PhotoViews.NIGHT.shape))
			model.Parent = scene
		elseif typeof(tint) == "Color3" then
			-- All in gold: a picture of its own, tinted as one.
			local gold = viewport(window, "Tinted", view)
			gold.ImageColor3 = tint
			gold.ZIndex = 2
			model.Parent = gold
		else
			model.Parent = scene
		end
	end)
	window.Destroying:Once(stop)

	if not taken then
		local mark = Kit.label(window, {
			name = "Unknown",
			text = "?",
			size = UDim2.fromScale(0.5, 0.5),
			position = UDim2.fromScale(0.5, 0.52),
			anchor = Vector2.new(0.5, 0.5),
			color = Theme.Colors.heading,
			font = "title",
			maxText = 400,
			stroke = true,
		})
		mark.ZIndex = 3
	elseif photo and photo.signed then
		local info = Creatures.getSpecies(props.species)
		local signature = Kit.label(window, {
			name = "Signature",
			text = PhotoWords.signature(if info then info.displayName else props.species),
			size = UDim2.fromScale(0.72, 0.2),
			position = UDim2.fromScale(0.97, 0.98),
			anchor = Vector2.new(1, 1),
			align = Enum.TextXAlignment.Right,
			minText = 6,
			maxText = 200,
			stroke = true,
		})
		signature.FontFace = HAND
		signature.Rotation = -7
		signature.ZIndex = 3
	end
	window.Parent = parent
	return window
end

-- The stars it got, and how often it came.
local function rating(parent: Instance, count: number, visits: string?, top: number, high: number)
	PhotoStars.new(parent, count, {
		size = UDim2.fromScale(if visits then STRIP.w * 0.52 else STRIP.w, high * 0.92),
		position = UDim2.fromScale(STRIP.x, top),
	})
	if visits then
		Kit.label(parent, {
			name = "Visits",
			text = visits,
			size = UDim2.fromScale(STRIP.w * 0.44, high * 0.84),
			position = UDim2.fromScale(STRIP.x + STRIP.w, top + high * 0.46),
			anchor = Vector2.new(1, 0.5),
			align = Enum.TextXAlignment.Right,
			color = Theme.Cards.dim,
			minText = 6,
			maxText = 200,
		})
	end
end

-- A photo still to be taken: its paper, with nothing on it yet.
function PhotoPicture.blank(parent: Instance, name: string): Frame
	local paper = Instance.new("Frame")
	paper.Name = name
	paper.BorderSizePixel = 0
	Kit.plate(paper, "card_dim")
	local window = Instance.new("Frame")
	window.Name = "Picture"
	window.BackgroundColor3 = hex(PhotoViews.NIGHT.dark)
	window.BorderSizePixel = 0
	window.Position = UDim2.fromScale(WINDOW.x, WINDOW.y)
	window.Size = UDim2.fromScale(WINDOW.w, WINDOW.h)
	window.Parent = paper
	paper.Parent = parent
	return paper
end

-- A photo, as `props` say. Destroy it like any other GUI object; to change
-- it, make another.
function PhotoPicture.new(parent: Instance, props: Props): Frame
	local paper: Frame
	if props.bare then
		paper = picture(parent, props)
	else
		paper = Instance.new("Frame")
		paper.BorderSizePixel = 0
		if props.outlined then
			Kit.plate(paper, "card")
		else
			Kit.gradient(paper, Theme.Colors.creamTop, Theme.Colors.creamBottom)
		end
		local window = picture(paper, props)
		window.Position = UDim2.fromScale(WINDOW.x, WINDOW.y)
		window.Size = UDim2.fromScale(WINDOW.w, WINDOW.h)
		local title, note = props.title, props.note
		local photo = props.photo
		local stars = if props.rated and photo and photo.stars > 0 and note == nil then photo.stars else nil
		local alone = note == nil and stars == nil -- nothing under the name
		local maxText = props.maxText or Theme.TEXT_MAX
		if title then
			Kit.label(paper, {
				name = "Title",
				text = title,
				size = UDim2.fromScale(TITLE.w, if alone then STRIP.h * 0.72 else STRIP.h * 0.54),
				position = UDim2.fromScale(TITLE.x, STRIP.y + (if alone then STRIP.h * 0.14 else 0)),
				color = Theme.Colors.ink,
				minText = 6,
				maxText = maxText,
			})
		end
		local top = STRIP.y + (if title then STRIP.h * 0.54 else STRIP.h * 0.1)
		local high = if title then STRIP.h * 0.46 else STRIP.h * 0.8
		if stars then
			rating(paper, stars, props.visits, top, high)
		elseif note then
			Kit.label(paper, {
				name = "Note",
				text = note,
				size = UDim2.fromScale(STRIP.w, high),
				position = UDim2.fromScale(STRIP.x, top),
				color = Theme.Cards.dim,
				minText = 6,
				maxText = maxText,
			})
		end
	end
	paper.Name = props.name or "Photo"
	paper.Size = props.size or UDim2.fromScale(1, 1)
	paper.Position = props.position or UDim2.new()
	paper.AnchorPoint = props.anchor or Vector2.zero
	paper.Rotation = props.rotation or 0
	paper.LayoutOrder = props.order or 0
	paper.Parent = parent
	return paper
end

return PhotoPicture
