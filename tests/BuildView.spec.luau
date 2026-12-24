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

		it("turns the short way to a side", function()
			local view = BuildView.new(limits, 0, 0, 70)
			BuildView.turnTo(view, 1)
			expect(view.turns).toBe(1)
			BuildView.turnTo(view, 1)
			expect(view.turns).toBe(1) -- already there: no turn
			BuildView.turnTo(view, 0)
			expect(view.turns).toBe(0)
			BuildView.turnTo(view, 3)
			expect(view.turns).toBe(-1) -- one turn left, not three right
			BuildView.turnTo(view, 1)
			expect(view.turns).toBe(1) -- a half turn
			expect(BuildView.side(view)).toBe(1)
		end)

		it("looks at the front of a turned item from the side it faces", function()
			-- PR 65 test, step 4: from the street, a screen facing a side room
			-- was a thin line. Each turn's camera sits in front of the item.
			local fronts = { { 0, -1 }, { -1, 0 }, { 0, 1 }, { 1, 0 } } -- rotation 0 to 3 (BuildGrid)
			for rotation = 0, 3 do
				local side = BuildView.sideFacing(rotation)
				local dx, _, dz = BuildView.eyeOffset(BuildView.angle(side), 100, 55)
				local front = fronts[rotation + 1]
				expect(near(dx * front[1] + dz * front[2], 100 * math.cos(math.rad(55)))).toBe(true)
			end
			expect(BuildView.sideFacing(0)).toBe(0) -- the starter's screen: from the street
			expect(BuildView.sideFacing(3)).toBe(1) -- a screen on the ticket booth's side room
			expect(BuildView.sideFacing(7)).toBe(1) -- turns wrap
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

		it("draws the grid on the land you own with as few lines as it takes", function()
			local function key(line: BuildView.Line): string
				return `{line.x0},{line.z0}-{line.x1},{line.z1}`
			end
			local function keys(lines: { BuildView.Line }): { [string]: boolean }
				local set: { [string]: boolean } = {}
				for _, line in lines do
					set[key(line)] = true
				end
				return set
			end
			-- One tile of 2 x 2 cells in the corner: 3 lines each way.
			local one = BuildView.gridLines(function(col: number, row: number): boolean
				return col == 1 and row == 1
			end, 2, 2, 2)
			expect(#one).toBe(6)
			local set = keys(one)
			expect(set["0,0-0,2"]).toBe(true)
			expect(set["2,0-2,2"]).toBe(true)
			expect(set["0,2-2,2"]).toBe(true)
			-- Two tiles side by side: the lines along x run straight across both.
			local two = BuildView.gridLines(function(_col: number, row: number): boolean
				return row == 1
			end, 2, 2, 2)
			expect(#two).toBe(8)
			expect(keys(two)["0,1-4,1"]).toBe(true)
			-- An L of three 1-cell tiles: the edge shared by two of them is one
			-- line, and nothing is drawn beside the corner you don't own.
			local ell = keys(BuildView.gridLines(function(col: number, row: number): boolean
				return not (col == 2 and row == 1)
			end, 2, 2, 1))
			expect(ell["0,0-0,2"]).toBe(true)
			expect(ell["1,0-1,2"]).toBe(true)
			expect(ell["2,1-2,2"]).toBe(true)
			expect(ell["0,0-1,0"]).toBe(true)
			expect(ell["0,1-2,1"]).toBe(true)
			expect(ell["0,2-2,2"]).toBe(true)
			expect(ell["2,0-2,1"]).toBe(nil)
			-- No land, no lines.
			expect(#BuildView.gridLines(function(): boolean
				return false
			end, 4, 4, 16)).toBe(0)
		end)

		it("shows the land price tags that can be read and clicked", function()
			local function spot(x: number, y: number, depth: number, onScreen: boolean?): BuildView.TagSpot
				return { x = x, y = y, depth = depth, onScreen = onScreen ~= false, width = 100, height = 40 }
			end
			local huge = math.huge
			-- The top bars' row ends at y 100.
			local topRow: BuildView.ScreenBox = { x0 = -huge, y0 = -huge, x1 = huge, y1 = 100 }
			local keepOut = { topRow }
			-- Apart, on screen and below the top bars: all show.
			local apart = BuildView.visibleTags({ spot(200, 300, 50), spot(400, 300, 60) }, keepOut, 4)
			expect(apart[1]).toBe(true)
			expect(apart[2]).toBe(true)
			-- Overlapping: the nearer one shows, whatever the order given.
			local pile = BuildView.visibleTags({ spot(250, 300, 90), spot(200, 300, 50) }, keepOut, 4)
			expect(pile[1]).toBe(false)
			expect(pile[2]).toBe(true)
			-- Closer than the gap counts as touching; just past it doesn't.
			local touching = BuildView.visibleTags({ spot(200, 300, 50), spot(302, 300, 60) }, keepOut, 4)
			expect(touching[2]).toBe(false)
			local clear = BuildView.visibleTags({ spot(200, 300, 50), spot(305, 300, 60) }, keepOut, 4)
			expect(clear[2]).toBe(true)
			-- A hidden tag doesn't hide the ones behind it.
			local chain = BuildView.visibleTags(
				{ spot(200, 300, 50), spot(280, 300, 60), spot(360, 300, 70) },
				keepOut,
				4
			)
			expect(chain[1]).toBe(true)
			expect(chain[2]).toBe(false)
			expect(chain[3]).toBe(true)
			-- Reaching above the top bars (its top edge at 90 < 100), or off screen: hidden.
			local high = BuildView.visibleTags({ spot(200, 110, 50), spot(600, 300, 60, false) }, keepOut, 4)
			expect(high[1]).toBe(false)
			expect(high[2]).toBe(false)
			-- Over the open chat window's corner: hidden; with the chat closed: shown.
			local chat: BuildView.ScreenBox = { x0 = -huge, y0 = -huge, x1 = 480, y1 = 200 }
			local withChat = BuildView.visibleTags(
				{ spot(200, 160, 50), spot(700, 160, 60) },
				{ topRow, chat },
				4
			)
			expect(withChat[1]).toBe(false)
			expect(withChat[2]).toBe(true)
			expect(BuildView.visibleTags({ spot(200, 160, 50) }, keepOut, 4)[1]).toBe(true)
			-- Reaching the catalog drawer (its top edge at y 450) or the action
			-- bar: hidden.
			local drawer: BuildView.ScreenBox = { x0 = -huge, y0 = 450, x1 = huge, y1 = huge }
			local actions: BuildView.ScreenBox = { x0 = 900, y0 = 250, x1 = 1000, y1 = 440 }
			local low = BuildView.visibleTags(
				{ spot(200, 440, 50), spot(400, 420, 60), spot(930, 300, 70) },
				{ topRow, drawer, actions },
				4
			)
			expect(low[1]).toBe(false) -- its bottom edge at 460 reaches the drawer
			expect(low[2]).toBe(true) -- its bottom edge at 440 stays above it
			expect(low[3]).toBe(false) -- on the action bar
		end)

		it("lifts land price tags over the catalog drawer instead of hiding them", function()
			-- Playtest 2026-12-24, finding 6: tags hid under the drawer.
			local function spot(x: number, y: number, depth: number, onScreen: boolean?): BuildView.TagSpot
				return { x = x, y = y, depth = depth, onScreen = onScreen ~= false, width = 100, height = 40 }
			end
			local huge = math.huge
			local topRow: BuildView.ScreenBox = { x0 = -huge, y0 = -huge, x1 = huge, y1 = 100 }
			local drawer: BuildView.ScreenBox = { x0 = -huge, y0 = 450, x1 = huge, y1 = huge, lift = true }
			local actions: BuildView.ScreenBox = { x0 = 900, y0 = 250, x1 = 1000, y1 = 440 }
			local keepOut = { topRow, drawer, actions }
			local spots = {
				spot(200, 300, 50), -- well above the drawer: stays
				spot(400, 440, 60), -- its bottom edge at 460, 10 into the drawer
				spot(600, 490, 70), -- its bottom edge at 510, 60 in
				spot(800, 560, 80), -- 130 in: too far down to follow
				spot(950, 470, 90), -- would rise onto the action bar
				spot(1100, 500, 95, false), -- off screen
			}
			local lifts = BuildView.tagLifts(spots, keepOut, 80, 4)
			-- Each lifted one sits 4 px over the drawer's top edge.
			expect(lifts).toEqual({ 0, 14, 64, 0, 44, 0 })
			-- Moved, they show unless something else is in the way: the fourth
			-- stays under the drawer, the fifth rose onto the action bar.
			for index, lift in lifts do
				spots[index].y -= lift
			end
			local shown = BuildView.visibleTags(spots, keepOut, 4)
			expect(shown).toEqual({ true, true, true, false, false, false })
		end)
		it("lifts only over boxes marked to lift", function()
			local tag: BuildView.TagSpot =
				{ x = 200, y = 440, depth = 50, onScreen = true, width = 100, height = 40 }
			local plain: BuildView.ScreenBox = { x0 = -math.huge, y0 = 450, x1 = math.huge, y1 = math.huge }
			expect(BuildView.tagLifts({ tag }, { plain }, 80, 4)).toEqual({ 0 })
			-- A box beside the tag doesn't lift it either.
			local aside: BuildView.ScreenBox = { x0 = 400, y0 = 450, x1 = 600, y1 = math.huge, lift = true }
			expect(BuildView.tagLifts({ tag }, { aside }, 80, 4)).toEqual({ 0 })
		end)

		it("keeps the top row's boxes to what is drawn there", function()
			local huge = math.huge
			local buttons: BuildView.ScreenBox = { x0 = 1219, y0 = 70, x1 = 1522, y1 = 100 }
			local boxes = BuildView.topRow({ buttons }, { x0 = 150, x1 = 1470 }, 58, 8)
			expect(#boxes).toBe(4)
			-- A drawn thing grows by the margin and reaches the window's top edge.
			expect(boxes[1]).toEqual({ x0 = 1211, y0 = -huge, x1 = 1530, y1 = 108 })
			-- Roblox's own buttons at the two ends of its bar.
			expect(boxes[2]).toEqual({ x0 = -huge, y0 = -huge, x1 = 158, y1 = 66 })
			expect(boxes[3]).toEqual({ x0 = 1462, y0 = -huge, x1 = huge, y1 = 66 })
			-- Above the window's top edge, where a tag would be cut in half.
			expect(boxes[4]).toEqual({ x0 = -huge, y0 = -huge, x1 = huge, y1 = 0 })
			-- Roblox's bar not measured yet: all of it, and no lower than that.
			local early = BuildView.topRow({}, nil, 58, 8)
			expect(early).toEqual({ { x0 = -huge, y0 = -huge, x1 = huge, y1 = 66 } })
			expect(BuildView.topRow({}, { x0 = 0, x1 = 0 }, 58, 8)).toEqual(early)
		end)
		it("shows the tags between the top row's buttons on a short window (PR 66 Studio test)", function()
			-- Studio's 416-pixel window: build mode's buttons at the top right,
			-- the cash pill in Roblox's bar, the catalog over the bottom half.
			-- The old full-width band down to y 108 hid the tags up there.
			local function spot(x: number, y: number, depth: number): BuildView.TagSpot
				return { x = x, y = y, depth = depth, onScreen = true, width = 120, height = 40 }
			end
			local buttons: BuildView.ScreenBox = { x0 = 1219, y0 = 70, x1 = 1522, y1 = 100 }
			local pill: BuildView.ScreenBox = { x0 = 736, y0 = 4, x1 = 992, y1 = 54 }
			local keepOut = BuildView.topRow({ buttons, pill }, { x0 = 150, x1 = 1470 }, 58, 8)
			table.insert(keepOut, { x0 = -math.huge, y0 = 208, x1 = math.huge, y1 = math.huge, lift = true })
			local shown = BuildView.visibleTags({
				spot(596, 99, 40), -- a side tile, under no button: shows (hid before)
				spot(500, 41, 60), -- a back tile, in Roblox's bar between its buttons: shows (hid before)
				spot(860, 41, 62), -- under the cash pill: hides
				spot(1300, 120, 45), -- under build mode's buttons: hides
				spot(70, 30, 80), -- under Roblox's menu button at the left end: hides
				spot(300, 180, 50), -- its bottom edge 8 px over the catalog: shows
				spot(1100, 15, 64), -- its top edge 5 px above the window (PR 71 Studio test): hides
				spot(1100, 90, 44), -- lower down, all of it in the window: shows
			}, keepOut, 4)
			expect(shown).toEqual({ true, true, false, false, false, true, false, true })
		end)
	end)
end
