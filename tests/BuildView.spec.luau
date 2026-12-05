--!strict
local TestKit = require("./TestKit")
local BuildView = require("../src/shared/Logic/BuildView")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local limits = BuildView.limits(64, 64) -- a 4 x 4 plot of 32-stud tiles

	describe("BuildView", function()
		it("starts over the plot, inside the zoom limits", function()
			local view = BuildView.new(limits, 10, -20, 70)
			expect(view.x).toBe(10)
			expect(view.z).toBe(-20)
			expect(view.distance).toBe(70)
			expect(BuildView.side(view)).toBe(0)
			local far = BuildView.new(limits, 500, -500, 1000)
			expect(far.x).toBe(64)
			expect(far.z).toBe(-64)
			expect(far.distance).toBe(BuildView.MAX_DISTANCE)
		end)

		it("pans along the screen from the street side", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.pan(limits, view, 0, 10) -- forward: into the cinema (+Z)
			expect(view.z).toBe(10)
			expect(view.x).toBe(0)
			BuildView.pan(limits, view, 5, 0) -- the screen's right is -X from the street
			expect(view.x).toBe(-5)
		end)

		it("pans along the screen after a turn", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.turn(view, 1) -- turned right: looking along -X
			BuildView.pan(limits, view, 0, 10)
			expect(view.x).toBe(-10)
			expect(view.z).toBe(0)
			BuildView.pan(limits, view, 4, 0) -- right is now -Z
			expect(view.z).toBe(-4)
		end)

		it("turns so that each side's right is the next side's forward", function()
			for side = 0, 3 do
				local _, _, rx, rz = BuildView.directions(side)
				local fx, fz = BuildView.directions(side + 1)
				expect(rx).toBe(fx)
				expect(rz).toBe(fz)
			end
		end)

		it("keeps the focus over the plot", function()
			local view = BuildView.new(limits, 60, 60, 70)
			BuildView.pan(limits, view, -100, 100) -- right is -X: -100 right goes +X
			expect(view.x).toBe(64)
			expect(view.z).toBe(64)
		end)

		it("zooms inside the limits", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.zoom(limits, view, 0.5)
			expect(view.distance).toBe(35)
			BuildView.zoom(limits, view, 0.5)
			expect(view.distance).toBe(BuildView.MIN_DISTANCE)
			BuildView.zoom(limits, view, 100)
			expect(view.distance).toBe(BuildView.MAX_DISTANCE)
		end)

		it("never lets a bad number reach the camera", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.zoom(limits, view, 0 / 0)
			expect(view.distance).toBe(BuildView.MIN_DISTANCE)
			BuildView.pan(limits, view, 0 / 0, 0)
			expect(view.x).toBe(-64)
		end)

		it("wraps the side both ways but keeps counting turns", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.turn(view, -1)
			expect(BuildView.side(view)).toBe(3)
			expect(view.turns).toBe(-1) -- so 3 -> 0 animates a quarter turn, not three
			BuildView.turn(view, 5)
			expect(BuildView.side(view)).toBe(0)
		end)

		it("grabs the floor when dragged", function()
			-- Finger right: the floor follows it, so the camera goes left.
			local right, forward = BuildView.dragPan(10, 0, 0.5)
			expect(right).toBe(-5)
			expect(forward).toBe(0)
			-- Finger down: the floor comes closer, so the camera goes forward,
			-- further than across because the floor is tilted.
			right, forward = BuildView.dragPan(0, 10, 0.5, 90)
			expect(near(right, 0)).toBe(true)
			expect(near(forward, 5)).toBe(true)
			local _, tilted = BuildView.dragPan(0, 10, 0.5)
			expect(tilted > 5).toBe(true)
		end)

		it("covers more studs per pixel when zoomed out", function()
			local near1 = BuildView.studsPerPixel(30, 70, 400)
			local far1 = BuildView.studsPerPixel(120, 70, 400)
			expect(near(far1, near1 * 4)).toBe(true)
			expect(BuildView.studsPerPixel(30, 70, 0)).toBe(0)
		end)

		it("puts the camera behind and above the focus", function()
			-- Side 0 looks along +Z, so the camera sits on the street side (-Z).
			local dx, dy, dz = BuildView.eyeOffset(BuildView.angle(0), 100, 55)
			expect(near(dx, 0)).toBe(true)
			expect(near(dy, 100 * math.sin(math.rad(55)))).toBe(true)
			expect(near(dz, -100 * math.cos(math.rad(55)))).toBe(true)
			-- One turn right looks along -X: the camera sits on the +X side.
			local tx, _, tz = BuildView.eyeOffset(BuildView.angle(1), 100, 55)
			expect(near(tx, 100 * math.cos(math.rad(55)))).toBe(true)
			expect(near(tz, 0)).toBe(true)
			local fx, _, _, _ = BuildView.directions(1)
			expect(fx).toBe(-1)
		end)

		it("frames the land you own", function()
			-- The four start tiles: x -16 and 16, z -48 and -16.
			local x, z, distance = BuildView.frame(limits, {
				{ x = -16, z = -48 },
				{ x = 16, z = -48 },
				{ x = -16, z = -16 },
				{ x = 16, z = -16 },
			}, 32)
			expect(x).toBe(0)
			expect(z).toBe(-32)
			expect(near(distance, 64 * BuildView.FIT)).toBe(true)
			local _, _, all = BuildView.frame(limits, { { x = -48, z = -48 }, { x = 48, z = 48 } }, 32)
			expect(all).toBe(BuildView.MAX_DISTANCE)
			local nx, nz, none = BuildView.frame(limits, {}, 32)
			expect(nx).toBe(0)
			expect(nz).toBe(0)
			expect(none).toBe(BuildView.MAX_DISTANCE)
		end)

		it("tells when a finger's ray hits the ghost's box", function()
			-- Straight down from above the middle: hit. Two studs to the side
			-- of a box 1 stud across: miss.
			expect(BuildView.rayHitsBox(0, 10, 0, 0, -1, 0, 1, 1, 1)).toBe(true)
			expect(BuildView.rayHitsBox(2, 10, 0, 0, -1, 0, 1, 1, 1)).toBe(false)
			-- Pointing away from the box: the box is behind the ray.
			expect(BuildView.rayHitsBox(0, 10, 0, 0, 1, 0, 1, 1, 1)).toBe(false)
			-- Along an axis: inside that slab hits, outside it misses.
			expect(BuildView.rayHitsBox(-10, 0.5, 0, 1, 0, 0, 1, 1, 1)).toBe(true)
			expect(BuildView.rayHitsBox(-10, 1.5, 0, 1, 0, 0, 1, 1, 1)).toBe(false)
			-- The build camera's 55 degree look at a wall 10 studs tall: a ray
			-- that would meet the floor 4 studs behind it hits the wall first.
			local pitch = math.rad(55)
			local dy, dz = -math.sin(pitch), math.cos(pitch)
			local height = 5 -- half of the wall, which stands from -5 to 5
			local t = (height + 5) / math.sin(pitch) -- from 5 studs over its top...
			local oz = 4 - dz * (t + 5 / math.sin(pitch)) -- ...down to the floor at z = 4
			expect(BuildView.rayHitsBox(0, 10, oz, 0, dy, dz, 2, height, 0.5)).toBe(true)
		end)

		it("drags the ghost by whole cells and keeps it on the grid", function()
			-- The finger moves 3 cells right and 1 back: so does the ghost,
			-- wherever on it the finger is.
			local x, z = BuildView.dragCell(10, 10, 4, 4, 7, 3, 64, 64)
			expect(x).toBe(13)
			expect(z).toBe(9)
			-- Past the grid's edge it stops at the last cell.
			local ex, ez = BuildView.dragCell(62, 1, 0, 0, 5, -5, 64, 64)
			expect(ex).toBe(63)
			expect(ez).toBe(0)
		end)
	end)
end
