--!strict
-- GhostTouch: whether a finger is on build mode's ghost (docs/05-UI.md 5.5).
-- Client only, and only while building; BuildController asks.
--
--   * A finger near the ghost grabs it: it drags the ghost, never the camera.
--   * A short tap there is still a tap: the ghost goes where you tapped. A
--     finger's circle is wider than three seats on a phone, so tapping where
--     the next seat goes did nothing at all (round 5 playtest, finding 1).
--   * Only a tap high up on a tall ghost (a screen's picture, a lamp under
--     the ceiling) leaves it: you touched the thing, not the floor behind it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local BuildView = require(Logic:WaitForChild("BuildView"))

local GhostTouch = {}

-- A finger this near the ghost's middle on screen grabs it...
GhostTouch.PIXELS = 48
-- ...as does one on the ghost's box, this much bigger all round.
local STUDS = 0.5
-- Higher than the back of any seat: a tap over a seat is meant for the floor.
local HIGH_STUDS = 5

-- How far along the ray from a finger at `position` (an InputObject's) the
-- ghost's box is, made `wider` studs bigger all round; nil when it misses.
local function into(camera: Camera, body: BasePart, position: Vector3, wider: number): (number?, Ray)
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local origin = body.CFrame:PointToObjectSpace(ray.Origin)
	local direction = body.CFrame:VectorToObjectSpace(ray.Direction)
	local half = body.Size / 2
	local far = BuildView.rayIntoBox(
		origin.X,
		origin.Y,
		origin.Z,
		direction.X,
		direction.Y,
		direction.Z,
		half.X + wider,
		half.Y + wider,
		half.Z + wider
	)
	return far, ray
end

-- Whether a finger at `position` grabs the ghost whose box is `body`.
function GhostTouch.grabs(body: BasePart, position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local middle, visible = camera:WorldToScreenPoint(body.Position)
	if
		visible
		and Vector2.new(middle.X - position.X, middle.Y - position.Y).Magnitude <= GhostTouch.PIXELS
	then
		return true
	end
	return (into(camera, body, position, STUDS)) ~= nil
end

-- Whether a tap at `position` is on the ghost itself, high over the floor
-- you build on (its top at `floorY`): then it stays where it is.
function GhostTouch.high(body: BasePart, position: Vector3, floorY: number): boolean
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local far, ray = into(camera, body, position, 0)
	return far ~= nil and ray.Origin.Y + ray.Direction.Y * far - floorY > HIGH_STUDS
end

return GhostTouch
