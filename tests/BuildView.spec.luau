--!strict
local TestKit = require("./TestKit")
local BuildHud = require("../src/shared/Logic/BuildHud")
local BuildView = require("../src/shared/Logic/BuildView")
local LandGrid = require("../src/shared/Logic/LandGrid")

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

		it("tells how far along the ray the box begins", function()
			expect(BuildView.rayIntoBox(0, 10, 0, 0, -1, 0, 1, 1, 1)).toBe(9)
			-- In lengths of the direction, which needn't be 1.
			expect(BuildView.rayIntoBox(0, 10, 0, 0, -2, 0, 1, 1, 1)).toBe(4.5)
			expect(BuildView.rayIntoBox(0, 0, 0, 0, -1, 0, 1, 1, 1)).toBe(0) -- from inside
			expect(BuildView.rayIntoBox(2, 10, 0, 0, -1, 0, 1, 1, 1)).toBe(nil)
			expect(BuildView.rayIntoBox(0, 10, 0, 0, 1, 0, 1, 1, 1)).toBe(nil)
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

	describe("framing the land's price tags (round 3 playtest, finding 3)", function()
		local lens: BuildView.Lens = { fieldOfView = 70, width = 1913, height = 745 }
		local land = { cols = 4, rows = 4, tileSize = 32, startTiles = {}, baseCost = 500, costGrowth = 1.5 }
		local TAG = 64 -- px: a tag's height on a 745-pixel window (BuildLand.tagHeight)
		local huge = math.huge
		-- The round 3 playtest's screen (picture 05): the cash pill and build
		-- mode's UNDO, turn and DONE buttons in the top row, the floor switch
		-- on the left and the catalog from y 460 down.
		local function hud(): { BuildView.ScreenBox }
			local keepOut = BuildView.topRow({
				{ x0 = 920, y0 = 5, x1 = 1240, y1 = 65 },
				{ x0 = 1345, y0 = 80, x1 = 1905, y1 = 170 },
			}, { x0 = 120, x1 = 1793 }, 58, 8)
			table.insert(keepOut, { x0 = 35, y0 = 265, x1 = 130, y1 = 455 })
			table.insert(keepOut, { x0 = -huge, y0 = 460, x1 = huge, y1 = huge, lift = true })
			return keepOut
		end
		-- The tags BuildLand draws for land `owned` ("col,row" keys): one over
		-- each tile for sale, 8 studs up; `signed` ones wear FITS A SCREEN.
		local function tagsFor(
			owned: { string },
			signed: { [string]: boolean }?
		): ({ BuildView.Tag }, { string })
			local set: { [string]: boolean } = {}
			for _, key in owned do
				set[key] = true
			end
			local tags: { BuildView.Tag } = {}
			local names: { string } = {}
			for _, tile in LandGrid.buyable(land :: any, set) do
				local x, z = LandGrid.tileCenter(land :: any, tile.col, tile.row)
				local key = LandGrid.key(tile.col, tile.row)
				local sign = signed ~= nil and signed[key] == true
				table.insert(tags, {
					x = x,
					y = 8,
					z = z,
					width = math.floor(TAG * (if sign then 2.8 else 2.2)),
					height = TAG + (if sign then math.floor(TAG * 0.55) else 0),
					first = sign,
				})
				table.insert(names, key)
			end
			return tags, names
		end
		-- Where build mode opens: framed on the land you own (BuildView.frame).
		local function opening(owned: { string }): BuildView.View
			local centres = {}
			for _, key in owned do
				local col, row = LandGrid.parseKey(key)
				local x, z = LandGrid.tileCenter(land :: any, col :: number, row :: number)
				table.insert(centres, { x = x, z = z })
			end
			local x, z, distance = BuildView.frame(limits, centres, 32)
			return BuildView.new(limits, x, z, distance)
		end
		local function shownCount(
			view: BuildView.View,
			tags: { BuildView.Tag },
			keepOut: { BuildView.ScreenBox }
		): (number, number)
			local _, shown = BuildView.tagSpots(view, lens, tags, keepOut, TAG * 2, 4)
			local all, first = 0, 0
			for index, show in shown do
				if show then
					all += 1
					first += if tags[index].first then 1 else 0
				end
			end
			return all, first
		end
		local function frame(
			view: BuildView.View,
			tags: { BuildView.Tag },
			keepOut: { BuildView.ScreenBox }
		): BuildView.View
			return BuildView.frameTags(
				limits,
				view,
				lens,
				tags,
				keepOut,
				BuildView.tagRoom(keepOut, lens),
				1.15,
				TAG * 2,
				4
			)
		end
		local START = { "2,1", "3,1", "2,2", "3,2" }

		it("projects as the build camera looks: its aim point in the middle of the screen", function()
			local view = BuildView.new(limits, 10, -20, 80)
			for turns = 0, 3 do
				view.turns = turns
				local angle = BuildView.angle(turns)
				local ax, az = BuildView.aimPoint(view.x, view.z, angle, view.distance)
				local x, y, depth = BuildView.project(view, lens, ax, 0, az)
				expect(near(x, lens.width / 2) and near(y, lens.height / 2)).toBe(true)
				expect(near(depth, 80)).toBe(true)
				-- The focus itself sits a little above the middle (LOOK_AHEAD).
				local _, fy = BuildView.project(view, lens, view.x, 0, view.z)
				expect(fy < lens.height / 2).toBe(true)
				-- 10 studs to the screen's right on the floor: right of the
				-- middle, on the same line, by 10 studs at depth 80.
				local _, _, rx, rz = BuildView.directions(turns)
				local px, py = BuildView.project(view, lens, ax + 10 * rx, 0, az + 10 * rz)
				local scale = (lens.height / 2) / math.tan(math.rad(35))
				expect(near(px, lens.width / 2 + 10 / 80 * scale)).toBe(true)
				expect(near(py, lens.height / 2)).toBe(true)
				-- Up is up on screen; behind the camera is behind.
				local _, uy = BuildView.project(view, lens, ax, 10, az)
				expect(uy < lens.height / 2).toBe(true)
				local eyeX, eyeY, eyeZ = BuildView.eyeOffset(angle, 80)
				local _, _, behind = BuildView.project(view, lens, ax + 2 * eyeX, 2 * eyeY, az + 2 * eyeZ)
				expect(behind < 0).toBe(true)
			end
		end)

		it("finds the room between the top row and the catalog", function()
			local room = BuildView.tagRoom(hud(), lens)
			expect(room.y0).toBe(178) -- under UNDO, the turns and DONE (8 px margin)
			expect(room.y1).toBe(460) -- over the catalog
			expect(room.x0).toBe(0)
			expect(room.x1).toBe(lens.width)
			-- A tall box from the top (an open chat window) counts down to a
			-- third of the screen at most.
			local small: BuildView.Lens = { fieldOfView = 70, width = 900, height = 450 }
			local chat = BuildView.tagRoom({
				{ x0 = 0, y0 = -huge, x1 = 100, y1 = 300 },
				{ x0 = -huge, y0 = 400, x1 = huge, y1 = huge, lift = true },
			}, small)
			expect(chat.y0).toBe(150)
			expect(chat.y1).toBe(400)
			-- No room left between them: the whole screen.
			local cramped = BuildView.tagRoom({
				{ x0 = 0, y0 = -huge, x1 = 100, y1 = 300 },
				{ x0 = -huge, y0 = 200, x1 = huge, y1 = huge, lift = true },
			}, small)
			expect(cramped.y0).toBe(0)
			expect(cramped.y1).toBe(450)
		end)

		it("shows every tag the opening view hid under the top row", function()
			local tags = tagsFor(START)
			local start = opening(START)
			local keepOut = hud()
			local before = shownCount(start, tags, keepOut)
			expect(before < #tags).toBe(true) -- the back row hid, as in the playtest
			local framed = frame(start, tags, keepOut)
			expect((shownCount(framed, tags, keepOut))).toBe(#tags)
			expect(framed.turns).toBe(start.turns)
		end)

		it("shows the tags wearing FITS A SCREEN first, even if others then hide", function()
			for _, case in
				{
					{ owned = { "2,1", "3,1", "2,2", "3,2", "4,2" }, signed = { "4,3" } },
					{ owned = { "2,1", "3,1", "2,2", "3,2", "1,2" }, signed = { "2,3" } },
					{ owned = { "2,1", "3,1", "2,2", "3,2", "2,3" }, signed = { "3,3", "2,4" } },
				}
			do
				local signed: { [string]: boolean } = {}
				for _, key in case.signed do
					signed[key] = true
				end
				local tags = tagsFor(case.owned, signed)
				local keepOut = hud()
				local framed = frame(opening(case.owned), tags, keepOut)
				local _, first = shownCount(framed, tags, keepOut)
				expect(first).toBe(#case.signed)
			end
		end)

		-- The land goals on phones (round 4 playtest, run 3): with the catalog
		-- open and the hint over it, one or two tags had room. Down to its
		-- tabs, with the hint just above them, most do.
		it("shows most of the tags on a phone with the catalog down, and few with it up", function()
			local phones = {
				{ width = 667, height = 317, window = 375 }, -- iPhone 7
				{ width = 750, height = 311, window = 390 }, -- iPhone 14
				{ width = 705, height = 280, window = 360 }, -- the shortest game area
				{ width = 832, height = 361, window = 440 }, -- iPhone 16 Pro Max
			}
			local owned = { "2,1", "3,1", "2,2", "3,2", "2,3", "3,3", "1,1", "4,1" }
			local tags = tagsFor(owned)
			for _, tag in tags do
				tag.width, tag.height = 97, 44 -- BuildLand.tagHeight on a phone
			end
			local function shownOn(
				phone: { width: number, height: number, window: number },
				down: boolean
			): number
				local view: BuildView.Lens = { fieldOfView = 70, width = phone.width, height = phone.window }
				local screen: BuildHud.Screen =
					{ width = phone.width, height = phone.height, tap = 44, pad = 8 }
				local drawer = BuildHud.drawer(screen, "chips", down)
				local tall = math.floor((BuildHud.drawerHeight(phone.height, "chips")) * 0.22)
				local hint = BuildHud.hint(screen, drawer, tall, {})
				local top = BuildHud.topBar(screen)
				-- The tags' pixels count from the window's top, 58 px higher.
				local keepOut = BuildView.topRow({
					{ x0 = phone.width * 0.33, y0 = 62, x1 = phone.width * 0.63, y1 = 106 }, -- the cash pill
					{ x0 = top.x0, y0 = top.y0 + 58, x1 = top.x1, y1 = top.y1 + 58 },
				}, { x0 = 208, x1 = phone.width }, 58, 8)
				table.insert(keepOut, { x0 = -huge, y0 = drawer.now + 58, x1 = huge, y1 = huge, lift = true })
				table.insert(
					keepOut,
					{ x0 = hint.x0, y0 = hint.y0 + 58, x1 = hint.x1, y1 = hint.y1 + 58, lift = true }
				)
				local room = BuildView.tagRoom(keepOut, view)
				local framed =
					BuildView.frameTags(limits, opening(owned), view, tags, keepOut, room, 1.15, 88, 4)
				local _, shown = BuildView.tagSpots(framed, view, tags, keepOut, 88, 4)
				local count = 0
				for _, show in shown do
					count += if show then 1 else 0
				end
				return count
			end
			for _, phone in phones do
				local up, down = shownOn(phone, false), shownOn(phone, true)
				expect(down > #tags / 2).toBe(true)
				expect(down > up).toBe(true)
			end
		end)

		it("leaves the camera alone when every tag already shows, and stays in the limits", function()
			local tags = tagsFor(START)
			local start = opening(START)
			local framed = frame(start, tags, {})
			expect(framed).toEqual(start)
			expect(frame(start, {}, hud())).toEqual(start)
			for _, owned in { START, { "1,1", "2,1", "1,2", "2,2", "3,1" } } do
				local moved = frame(opening(owned), tagsFor(owned), hud())
				expect(moved.distance >= limits.minDistance and moved.distance <= limits.maxDistance).toBe(
					true
				)
				expect(math.abs(moved.x) <= limits.halfWidth and math.abs(moved.z) <= limits.halfDepth).toBe(
					true
				)
			end
		end)
	end)
end
