--!strict
local TestKit = require("./TestKit")
local StaffTag = require("../src/shared/Logic/StaffTag")
local TagCover = require("../src/shared/Logic/TagCover")

type Box = TagCover.Box
type Point = TagCover.Point

-- The playtest's window (1913 x 745 px, screen 16b) at Roblox's default 70
-- degree field of view: one stud one stud away covers about 532 px.
local WIDTH, HEIGHT = 1913, 745
local AT_ONE_STUD = HEIGHT / (2 * math.tan(math.rad(70) / 2))

-- A worker's name with its bottom edge at `at` (its size: tests/StaffTag.spec).
local function tagAt(at: Point): Box?
	return StaffTag.box(at, AT_ONE_STUD, "pill", false)
end

local function corners(x0: number, y0: number, x1: number, y1: number, z: number): { Point }
	return {
		{ x = x0, y = y0, z = z },
		{ x = x1, y = y0, z = z },
		{ x = x0, y = y1, z = z },
		{ x = x1, y = y1, z = z },
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("pictureBox", function()
		it("boxes the corners of a picture in front of the camera", function()
			-- Screen 16b: the picture spans about x 500 to 1410, y 190 to 460.
			local box = TagCover.pictureBox(corners(500, 190, 1410, 460, 30), WIDTH, HEIGHT)
			expect(box).toEqual({ x0 = 500, y0 = 190, x1 = 1410, y1 = 460 })
		end)
		it("has no box when the picture is behind the camera", function()
			expect(TagCover.pictureBox(corners(500, 190, 1410, 460, -5), WIDTH, HEIGHT)).toBeNil()
		end)
		it("fills the view when the picture reaches past the camera's side", function()
			local points = corners(500, 190, 1410, 460, 30)
			points[2].z = -2
			expect(TagCover.pictureBox(points, WIDTH, HEIGHT)).toEqual({
				x0 = 0,
				y0 = 0,
				x1 = WIDTH,
				y1 = HEIGHT,
			})
		end)
	end)

	describe("hidden", function()
		local picture: Box = { x0 = 500, y0 = 190, x1 = 1410, y1 = 460 }

		it("hides the tag on the film title in screen 16b", function()
			local tag = tagAt({ x = 1140, y = 306, z = 8 })
			assert(tag, "no box")
			expect(TagCover.hidden(tag, { picture }, false)).toBe(true)
		end)
		it("shows a tag with no picture near it", function()
			local tag: Box = { x0 = 100, y0 = 600, x1 = 230, y1 = 626 }
			expect(TagCover.hidden(tag, { picture }, false)).toBe(false)
			expect(TagCover.hidden(tag, {}, false)).toBe(false)
		end)
		it("hides a tag just outside the picture, within the margin", function()
			local m = TagCover.MARGIN
			local tag: Box = { x0 = 1410 + m - 1, y0 = 300, x1 = 1540, y1 = 326 }
			expect(TagCover.hidden(tag, { picture }, false)).toBe(true)
			tag = { x0 = 1410 + m, y0 = 300, x1 = 1540, y1 = 326 }
			expect(TagCover.hidden(tag, { picture }, false)).toBe(false)
		end)
		it("keeps a hidden tag hidden until it is clear, so it never flickers", function()
			local gap = math.floor((TagCover.MARGIN + TagCover.CLEAR) / 2)
			local tag: Box = { x0 = 1410 + gap, y0 = 300, x1 = 1540 + gap, y1 = 326 }
			expect(TagCover.hidden(tag, { picture }, false)).toBe(false) -- shown stays shown
			expect(TagCover.hidden(tag, { picture }, true)).toBe(true) -- hidden stays hidden
			tag = { x0 = 1410 + TagCover.CLEAR, y0 = 300, x1 = 1540 + TagCover.CLEAR, y1 = 326 }
			expect(TagCover.hidden(tag, { picture }, true)).toBe(false)
		end)
		it("checks every picture", function()
			local other: Box = { x0 = 1600, y0 = 200, x1 = 1900, y1 = 400 }
			local tag: Box = { x0 = 1700, y0 = 300, x1 = 1830, y1 = 326 }
			expect(TagCover.hidden(tag, { picture, other }, false)).toBe(true)
		end)
	end)

	describe("looks", function()
		local tag: Box = { x0 = 100, y0 = 200, x1 = 250, y1 = 234 }

		it("looks past the tag at its corners, its edges and its middle", function()
			local looks = TagCover.looks(tag, 0)
			expect(#looks).toBe(TagCover.GRID * TagCover.GRID)
			expect(looks[1]).toEqual({ x = 100, y = 200 })
			expect(looks[5]).toEqual({ x = 175, y = 217 })
			expect(looks[9]).toEqual({ x = 250, y = 234 })
		end)
		it("looks as far round it as a picture may be to count", function()
			local shown = TagCover.looks(tag, TagCover.MARGIN)
			expect(shown[1]).toEqual({ x = 100 - TagCover.MARGIN, y = 200 - TagCover.MARGIN })
			local hidden = TagCover.looks(tag, TagCover.CLEAR)
			expect(hidden[9]).toEqual({ x = 250 + TagCover.CLEAR, y = 234 + TagCover.CLEAR })
		end)
		it("leaves no gap a cinema screen fits through", function()
			-- 40 studs wide, 100 studs away: the farthest a four-screen cinema
			-- puts one. Between two looks round a full-size, folded name:
			local wide = StaffTag.MAX.w + 2 * TagCover.CLEAR
			local tall = StaffTag.MAX.h + 2 * TagCover.CLEAR
			local px = AT_ONE_STUD / 100
			expect(wide / (TagCover.GRID - 1) < 40 * px).toBe(true)
			expect(tall / (TagCover.GRID - 1) < 12 * px).toBe(true)
		end)
	end)

	-- Points in the camera's own space: x right, y up, z its depth in front.
	local function project(point: Point): Point
		return {
			x = WIDTH / 2 + point.x / point.z * AT_ONE_STUD,
			y = HEIGHT / 2 - point.y / point.z * AT_ONE_STUD,
			z = point.z,
		}
	end
	local function depths(points: { Point }): { number }
		local out = {}
		for _, point in points do
			table.insert(out, point.z)
		end
		return out
	end

	describe("settle", function()
		it("hides a covered tag at once, whatever it was", function()
			expect(TagCover.settle(false, true, nil, 10)).toBe(true)
			local hidden, since = TagCover.settle(true, true, 9.5, 10)
			expect(hidden).toBe(true)
			expect(since).toBeNil()
		end)
		it("keeps a shown tag shown while it is clear", function()
			local hidden, since = TagCover.settle(false, false, nil, 10)
			expect(hidden).toBe(false)
			expect(since).toBeNil()
		end)
		it("shows a hidden tag only after SHOW_AFTER seconds clear in a row", function()
			local hidden, since = TagCover.settle(true, false, nil, 10)
			expect(hidden).toBe(true)
			expect(since).toBe(10)
			hidden, since = TagCover.settle(true, false, since, 10 + TagCover.SHOW_AFTER / 2)
			expect(hidden).toBe(true)
			expect(since).toBe(10)
			hidden, since = TagCover.settle(true, false, since, 10 + TagCover.SHOW_AFTER)
			expect(hidden).toBe(false)
			expect(since).toBeNil()
		end)
		it("doesn't blink a tag that is clear for one check (PR 66 Studio test)", function()
			-- Checks every 0.1 s, as StaffController does: covered,
			-- clear for one check (the walk took it past the picture's edge),
			-- covered again. Before, it showed at the clear check and hid 0.1 s
			-- later.
			local hidden, since = true, nil :: number?
			local seen: { boolean } = {}
			for i, covered in { true, false, true, false, false, false, false, false, false } do
				hidden, since = TagCover.settle(hidden, covered, since, 79 + i / 10)
				table.insert(seen, hidden)
			end
			-- Clear again from the 4th check: it shows at the 9th, 0.5 s later.
			expect(seen).toEqual({ true, true, true, true, true, true, true, true, false })
		end)
		it("keeps a tag hidden while it swings across a picture's edge (PR 71 Studio test)", function()
			-- A 130-pixel tag whose middle is 76 +- 20 px beside the picture's
			-- right edge, once and twice a second, checked every 0.1 s: the
			-- Studio test held the camera so. With a 16 px CLEAR and 0.3 s the
			-- once-a-second swing brought the tag back for 0.1 to 0.25 s each time.
			local picture: Box = { x0 = 500, y0 = 190, x1 = 1410, y1 = 460 }
			for _, perSecond in { 1, 2 } do
				local hidden, since = false, nil :: number?
				local hides, shows = 0, 0
				for check = 0, 200 do
					local now = check / 10
					local d = 76 + 20 * math.sin(2 * math.pi * perSecond * now)
					local tag: Box = { x0 = 1410 + d - 65, y0 = 300, x1 = 1410 + d + 65, y1 = 326 }
					local was = hidden
					hidden, since =
						TagCover.settle(hidden, TagCover.hidden(tag, { picture }, hidden), since, now)
					if hidden and not was then
						hides += 1
					elseif was and not hidden then
						shows += 1
					end
				end
				expect(hides).toBe(1)
				expect(shows).toBe(0)
			end
			-- Swung further out, past CLEAR for longer than SHOW_AFTER, it comes back.
			local hidden, since = true, nil :: number?
			for check = 0, 10 do
				local tag: Box =
					{ x0 = 1410 + TagCover.CLEAR, y0 = 300, x1 = 1540 + TagCover.CLEAR, y1 = 326 }
				hidden, since =
					TagCover.settle(hidden, TagCover.hidden(tag, { picture }, hidden), since, check / 10)
			end
			expect(hidden).toBe(false)
		end)
	end)

	describe("folds", function()
		-- The name's checks, 0.1 s apart: when it opened, nil if it never did.
		local function opens(checks: number, on: (number) -> boolean, by: (number) -> boolean): number?
			local hidden = true
			local clocks: TagCover.Clocks = {}
			for check = 0, checks do
				local now = check / 10
				hidden = TagCover.folds(hidden, on(now), by(now), clocks, now)
				if not hidden then
					return now
				end
			end
			return nil
		end
		local function never(_now: number): boolean
			return false
		end
		local function always(_now: number): boolean
			return true
		end

		it("folds a name at once when a film is behind it", function()
			expect(TagCover.folds(false, true, false, {}, 10)).toBe(true)
			expect(TagCover.folds(false, false, false, {}, 10)).toBe(false)
		end)
		it("opens it soon once every film is well away", function()
			expect(opens(50, never, never)).toBe(TagCover.SHOW_AFTER)
		end)
		it("opens it beside a film after a calm moment", function()
			expect(opens(50, never, always)).toBe(TagCover.CLOSE_AFTER)
			expect(opens(50, always, always)).toBeNil()
		end)
		it("keeps it folded while it swings across a film's edge", function()
			-- As in the test over this one: 76 +- 20 px beside the edge.
			local picture: Box = { x0 = 500, y0 = 190, x1 = 1410, y1 = 460 }
			for _, perSecond in { 0.5, 1, 2 } do
				local function within(margin: number): (number) -> boolean
					return function(now: number): boolean
						local d = 76 + 20 * math.sin(2 * math.pi * perSecond * now)
						local tag: Box = { x0 = 1410 + d - 65, y0 = 300, x1 = 1410 + d + 65, y1 = 326 }
						return TagCover.near(tag, picture, margin)
					end
				end
				expect(opens(200, within(TagCover.MARGIN), within(TagCover.CLEAR))).toBeNil()
			end
		end)
	end)

	describe("inFront", function()
		it("keeps a shape wholly in front as it is", function()
			local square: { Point } = {
				{ x = -1, y = -1, z = 5 },
				{ x = 1, y = -1, z = 5 },
				{ x = 1, y = 1, z = 6 },
				{ x = -1, y = 1, z = 6 },
			}
			expect(TagCover.inFront(square, depths(square), TagCover.NEAR)).toEqual(square)
		end)
		it("cuts a shape where it passes the camera", function()
			local square: { Point } = {
				{ x = -1, y = -1, z = 5 },
				{ x = 1, y = -1, z = -1 },
				{ x = 1, y = 1, z = -1 },
				{ x = -1, y = 1, z = 5 },
			}
			local cut = TagCover.inFront(square, depths(square), TagCover.NEAR)
			expect(#cut).toBe(4)
			expect(cut[1]).toEqual(square[1])
			expect(cut[4]).toEqual(square[4])
			for _, i in { 2, 3 } do
				expect(math.abs(cut[i].z - TagCover.NEAR) < 1e-9).toBe(true)
				expect(math.abs(cut[i].x - (-1 + 2 * 4.9 / 6)) < 1e-9).toBe(true)
			end
			expect(cut[2].y).toBe(-1)
			expect(cut[3].y).toBe(1)
		end)
		it("adds a corner where only one point is behind", function()
			local square: { Point } = {
				{ x = -1, y = -1, z = 5 },
				{ x = 1, y = -1, z = -1 },
				{ x = 1, y = 1, z = 5 },
				{ x = -1, y = 1, z = 5 },
			}
			expect(#TagCover.inFront(square, depths(square), TagCover.NEAR)).toBe(5)
		end)
		it("is empty when every point is behind", function()
			local square: { Point } = {
				{ x = -1, y = -1, z = -5 },
				{ x = 1, y = -1, z = -5 },
				{ x = 1, y = 1, z = -5 },
				{ x = -1, y = 1, z = -5 },
			}
			expect(#TagCover.inFront(square, depths(square), TagCover.NEAR)).toBe(0)
			expect(TagCover.pictureBox({}, WIDTH, HEIGHT)).toBeNil()
		end)
		it("lets a picture half behind the camera hide only the tags over it (PR 66 Studio test)", function()
			-- From beside a 40 x 12 stud screen, looking across its room: two of
			-- its corners 3.5 studs behind the camera, the other two 35 in front.
			local front: { Point } = {
				{ x = 5, y = -3, z = 35 },
				{ x = 5, y = -3, z = -3.5 },
				{ x = 5, y = 9, z = -3.5 },
				{ x = 5, y = 9, z = 35 },
			}
			-- The Cleaner's tag across the room, on the left of the view.
			local tag = tagAt(project({ x = -4, y = 2, z = 11 }))
			assert(tag, "no tag box")
			local whole = {}
			for _, point in front do
				table.insert(whole, if point.z > 0 then project(point) else point)
			end
			local counted = TagCover.pictureBox(whole, WIDTH, HEIGHT)
			assert(counted, "no box")
			expect(TagCover.hidden(tag, { counted }, false)).toBe(true) -- before: the whole view
			local cut = {}
			for _, point in TagCover.inFront(front, depths(front), TagCover.NEAR) do
				table.insert(cut, project(point))
			end
			local shows = TagCover.pictureBox(cut, WIDTH, HEIGHT)
			assert(shows, "no box")
			expect(math.floor(shows.x0)).toBe(math.floor(project(front[1]).x))
			expect(TagCover.hidden(tag, { shows }, false)).toBe(false)
			-- A tag in front of that part of the picture still hides.
			local over = tagAt(project({ x = 3, y = 2, z = 11 }))
			assert(over, "no tag box")
			expect(TagCover.hidden(over, { shows }, false)).toBe(true)
		end)
	end)
end
