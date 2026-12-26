--!strict
-- Runs the REAL client/Controllers/GhostTouch.luau with a small camera of our
-- own: which fingers grab build mode's ghost, and which taps leave it where
-- it is (05-UI.md 5.5, round 5 playtest, finding 1).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local BuildView = require("../src/shared/Logic/BuildView")
local TestKit = require("./TestKit")

local CFrame, Vector2, Vector3 = roblox.CFrame, roblox.Vector2, roblox.Vector3

-- The build camera's 55 degree look, from 90 studs, on a phone 844 x 390
-- (below Roblox's top bar), 50 degrees of view.
local WIDE, HIGH = 844, 390
-- (Not CFrame.lookAt: Lune's looks the other way.)
local LOOK = math.rad(55)
local EYE = CFrame.new(0, 90 * math.sin(LOOK), 90 * math.cos(LOOK)) * CFrame.Angles(-LOOK, 0, 0)
local SCALE = HIGH / 2 / math.tan(math.rad(25))
local camera = {}
function camera.WorldToScreenPoint(_, point: any): (any, boolean)
	local at = EYE:PointToObjectSpace(point)
	return Vector3.new(WIDE / 2 - at.X / at.Z * SCALE, HIGH / 2 + at.Y / at.Z * SCALE, -at.Z), at.Z < 0
end
function camera.ScreenPointToRay(_, x: number, y: number): any
	local way = Vector3.new((x - WIDE / 2) / SCALE, (HIGH / 2 - y) / SCALE, -1).Unit
	return { Origin = EYE.Position, Direction = EYE:VectorToWorldSpace(way) }
end

local folder: any = {}
function folder.WaitForChild(_, name: string): any
	return if name == "BuildView" then name else folder
end
local services = { ReplicatedStorage = folder, Workspace = { CurrentCamera = camera } }
local GhostTouch = luau.load(fs.readFile("src/client/Controllers/GhostTouch.luau"), {
	debugName = "GhostTouch",
	environment = {
		Vector2 = Vector2,
		game = {
			GetService = function(_, service: string): any
				return services[service]
			end,
		},
		require = function(wanted: string): any
			assert(wanted == "BuildView", wanted)
			return BuildView
		end,
	},
})()

-- A ghost standing on the floor (y = 0) with its middle over (x, z).
local function standing(x: number, z: number, size: any): any
	return {
		Position = Vector3.new(x, size.Y / 2, z),
		CFrame = CFrame.new(x, size.Y / 2, z),
		Size = size,
	}
end
-- Where the point (x, y, z) shows on screen, as an InputObject's Position.
local function finger(x: number, y: number, z: number): any
	local at = camera:WorldToScreenPoint(Vector3.new(x, y, z))
	return Vector3.new(at.X, at.Y, 0)
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local seat = standing(0, 0, Vector3.new(4, 3, 4))
	local screen = standing(0, 0, Vector3.new(40, 14, 2))

	describe("GhostTouch", function()
		it("grabs a ghost under the finger or within 48 pixels of its middle", function()
			local middle = camera:WorldToScreenPoint(seat.Position)
			expect(GhostTouch.grabs(seat, Vector3.new(middle.X, middle.Y, 0))).toBe(true)
			expect(GhostTouch.grabs(seat, Vector3.new(middle.X + 47, middle.Y, 0))).toBe(true)
			expect(GhostTouch.grabs(seat, Vector3.new(middle.X + 49, middle.Y, 0))).toBe(false)
			-- A long one is grabbed at its end too.
			local endOfScreen = finger(19, 7, 1)
			expect(math.abs(endOfScreen.X - WIDE / 2) > 48).toBe(true)
			expect(GhostTouch.grabs(screen, endOfScreen)).toBe(true)
		end)

		it("the next seat's place is under the same finger: only a tap can tell them apart", function()
			-- Why a tap must move the ghost (the finding): the seat beside it,
			-- and the one after that, are inside the circle that grabs it.
			for _, x in { 4, 8 } do
				local at = finger(x, 0, 0)
				expect(GhostTouch.grabs(seat, at)).toBe(true)
				expect(GhostTouch.high(seat, at, 0)).toBe(false)
			end
		end)

		it("a tap on a seat, or on the floor by a tall ghost, moves it", function()
			expect(GhostTouch.high(seat, finger(0, 3, 0), 0)).toBe(false)
			expect(GhostTouch.high(screen, finger(0, 0, 3), 0)).toBe(false)
			expect(GhostTouch.high(screen, finger(0, 2, 1), 0)).toBe(false)
		end)

		it("a tap high on a screen's picture leaves it", function()
			-- The floor behind that point is far back: the screen would jump.
			expect(GhostTouch.high(screen, finger(0, 10, 1), 0)).toBe(true)
			-- Upstairs the floor is higher, and so is the screen.
			local upstairs = {
				Position = screen.Position + Vector3.new(0, 15, 0),
				CFrame = screen.CFrame + Vector3.new(0, 15, 0),
				Size = screen.Size,
			}
			expect(GhostTouch.high(upstairs, finger(0, 25, 1), 15)).toBe(true)
			expect(GhostTouch.high(upstairs, finger(0, 17, 1), 15)).toBe(false)
		end)
	end)
end
