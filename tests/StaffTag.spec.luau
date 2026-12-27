--!strict
local TestKit = require("./TestKit")
local StaffTag = require("../src/shared/Logic/StaffTag")
local TagCover = require("../src/shared/Logic/TagCover")

-- How many px one stud covers one stud away, in a window `height` px tall at
-- Roblox's default 70 degree field of view.
local function atOneStud(height: number): number
	return height / (2 * math.tan(math.rad(70) / 2))
end
local PHONE = atOneStud(375) -- an iPhone 7 on its side
local LAPTOP = atOneStud(745) -- the window of Andres's playtests

local PARTS: { StaffTag.Part } = { "bar", "pill", "talk", "arrow" }

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("slot", function()
		it("stacks the parts from the bottom up, none over another", function()
			local below = 1
			for _, part in PARTS do
				local slot = StaffTag.slot(part, "over")
				expect(slot.y + slot.h <= below + 1e-9).toBe(true)
				expect(slot.y > 0).toBe(true)
				below = slot.y
			end
			local bar = StaffTag.slot("bar", "over")
			expect(math.abs(bar.y + bar.h - 1) < 1e-9).toBe(true) -- the bar is the bottom edge
		end)
		it("measures them in pills", function()
			expect(math.abs(StaffTag.slot("pill", "over").h * StaffTag.TALL - 1) < 1e-9).toBe(true)
		end)
		it("leaves the gold arrow room to bob", function()
			local arrow = StaffTag.slot("arrow", "over")
			expect(arrow.y - arrow.h * 0.16 >= 0).toBe(true)
		end)
		it("hangs under the chin with the name first, then the bar, then what they say", function()
			local above = 0
			for _, part in { "pill", "bar", "talk" } :: { StaffTag.Part } do
				local slot = StaffTag.slot(part, "under")
				expect(slot.y >= above).toBe(true)
				expect(slot.h).toBe(StaffTag.slot(part, "over").h) -- as big as over the head
				above = slot.y + slot.h
			end
			expect(StaffTag.slot("pill", "under").y).toBe(0)
			expect(above <= 1).toBe(true)
		end)
	end)

	describe("span", function()
		it("is what you can tap: from the name to the words", function()
			local over, under = StaffTag.slot("talk", "over"), StaffTag.slot("talk", "under")
			local pillOver, pillUnder = StaffTag.slot("pill", "over"), StaffTag.slot("pill", "under")
			local y0, y1 = StaffTag.span("over", "talk", false)
			expect(y0).toBe(over.y)
			expect(y1).toBe(pillOver.y + pillOver.h)
			y0, y1 = StaffTag.span("under", "talk", false)
			expect(y0).toBe(pillUnder.y)
			expect(y1).toBe(under.y + under.h)
			y0, y1 = StaffTag.span("under", "pill", false)
			expect(y1 - y0).toBe(pillUnder.h)
		end)
		it("is the pin while it is folded, on the edge the name stands on", function()
			local pill = StaffTag.slot("pill", "over")
			local y0, y1 = StaffTag.span("over", "talk", true)
			expect(math.abs((y1 - y0) / pill.h - StaffTag.PIN) < 1e-9).toBe(true)
			expect(math.abs(y1 - (pill.y + pill.h)) < 1e-9).toBe(true)
			y0, y1 = StaffTag.span("under", "talk", true)
			expect(y0).toBe(0)
			expect(math.abs(y1 / pill.h - StaffTag.PIN) < 1e-9).toBe(true)
		end)
	end)

	describe("the NEXT GOAL box", function()
		-- Where the box and the Cashier's name were in Studio, you beside them
		-- with the usual camera (PR 114's test), in viewport px.
		local HEAD_ABOVE = StaffTag.OVER_HEAD + StaffTag.UNDER_HEAD
		it("covers the name on an iPhone 7, and not under the chin", function()
			local goal: { TagCover.Box } = { { x0 = 280, y0 = 66, x1 = 593, y1 = 122 } }
			local at = { x = 333, y = 126, z = 18.5 }
			local name = StaffTag.box(at, PHONE, "pill", true)
			assert(name, "no box")
			expect(TagCover.hidden(name, goal, false, TagCover.HUD_CLEAR)).toBe(true)
			local top = at.y + HEAD_ABOVE * PHONE / at.z + StaffTag.PAD / 2
			expect(top > 122 + TagCover.MARGIN).toBe(true)
		end)
		it("leaves it alone on a laptop", function()
			local goal: { TagCover.Box } = { { x0 = 592, y0 = 66, x1 = 938, y1 = 128 } }
			local name = StaffTag.box({ x = 765, y = 201, z = 18.5 }, atOneStud(596), "pill", true)
			assert(name, "no box")
			expect(TagCover.hidden(name, goal, false, TagCover.HUD_CLEAR)).toBe(false)
			expect(TagCover.hidden(name, goal, true, TagCover.HUD_CLEAR)).toBe(false) -- and it goes back up
		end)
	end)

	describe("pill", function()
		it("is easy to read on a phone at arm's length", function()
			-- The camera stands about 13 studs behind you; a worker is a few more away.
			local pill = StaffTag.pill(PHONE / 18)
			expect(pill.h >= 22).toBe(true)
			expect(pill.w >= 100).toBe(true)
			expect(pill.h + StaffTag.PAD >= 40).toBe(true) -- with the clear room round it, a finger's size
		end)
		it("shrinks with distance", function()
			local near, far = StaffTag.pill(LAPTOP / 20), StaffTag.pill(LAPTOP / 40)
			expect(far.w < near.w).toBe(true)
			expect(far.h < near.h).toBe(true)
		end)
		it("stops growing up close", function()
			expect(StaffTag.pill(LAPTOP / 3)).toEqual({ w = StaffTag.MAX.w, h = StaffTag.MAX.h })
		end)
		it("keeps its shape at any distance", function()
			for distance = 3, 40 do
				local pill = StaffTag.pill(PHONE / distance)
				local shape = pill.w / pill.h
				expect(shape > 4.1 and shape < 4.6).toBe(true)
			end
		end)
	end)

	describe("box", function()
		it("stands on its point, as wide as what shows", function()
			local at = { x = 400, y = 200, z = 5 }
			local pill = StaffTag.box(at, PHONE, "pill", false)
			local talk = StaffTag.box(at, PHONE, "talk", true)
			assert(pill and talk, "no box")
			expect(math.abs((pill.y1 - pill.y0) - StaffTag.MAX.h) < 1e-9).toBe(true) -- the pill alone...
			local bar = 200 - StaffTag.PAD / 2 - pill.y1
			expect(bar > 0 and bar < StaffTag.MAX.h / 2).toBe(true) -- ...over its thin bar
			expect(talk.y1).toBe(pill.y1)
			expect(pill.x0 + pill.x1).toBe(800) -- centred
			expect(math.abs((pill.x1 - pill.x0) - StaffTag.MAX.w) < 1e-9).toBe(true)
			expect(math.abs((talk.x1 - talk.x0) - StaffTag.MAX.w * StaffTag.WIDE) < 1e-9).toBe(true)
			expect(talk.y0 < pill.y0).toBe(true)
			local arrow = StaffTag.box(at, PHONE, "arrow", true)
			expect(arrow ~= nil and arrow.y0 < talk.y0).toBe(true)
		end)
		it("has none behind the camera", function()
			expect(StaffTag.box({ x = 0, y = 0, z = 0 }, PHONE, "pill", false)).toBeNil()
			expect(StaffTag.box({ x = 0, y = 0, z = -4 }, PHONE, "pill", false)).toBeNil()
		end)
	end)

	describe("the key of their counter", function()
		local KEY = 72 -- px: Roblox's own
		it("knows where a hanging name ends, and what they say under it", function()
			local pixels = PHONE / 16
			local pill = StaffTag.pill(pixels).h
			local name = StaffTag.hangs(pixels, "pill", false)
			expect(math.abs(name - StaffTag.PAD / 2 - pill) < 1e-6).toBe(true)
			expect(StaffTag.hangs(pixels, "talk", false) > name + pill).toBe(true)
			local pin = StaffTag.hangs(pixels, "talk", true)
			expect(math.abs(pin - StaffTag.PAD / 2 - pill * StaffTag.PIN) < 1e-6).toBe(true)
		end)
		it("stays on the counter while no name hangs before it", function()
			expect(StaffTag.keyDown(-math.huge, KEY, 0)).toBe(0)
			expect(StaffTag.keyDown(-60, KEY, 0)).toBe(0)
		end)
		it("goes down until the name is free, and no more than a step too far", function()
			for low = -70, 90 do
				local down = StaffTag.keyDown(low, KEY, 0)
				local free = down - KEY / 2 - low
				expect(free >= StaffTag.KEY_GAP).toBe(true)
				expect(down == 0 or free < StaffTag.KEY_GAP + StaffTag.KEY_STEP).toBe(true)
			end
		end)
		it("goes further down for what they say, and stays there once it is said", function()
			local name = StaffTag.hangs(LAPTOP / 20, "pill", false) - 40
			local words = StaffTag.hangs(LAPTOP / 20, "talk", false) - 40
			local first = StaffTag.keyDown(name, KEY, 0)
			local down = StaffTag.keyDown(words, KEY, first)
			expect(down > first).toBe(true)
			expect(StaffTag.keyDown(name, KEY, down)).toBe(down)
			expect(StaffTag.keyDown(name - 8, KEY, down)).toBe(down) -- you took a step
		end)
		it("comes back up once the name is over their hat, or you stand right before them", function()
			expect(StaffTag.keyDown(-math.huge, KEY, 104)).toBe(0)
			expect(StaffTag.keyDown(-30, KEY, 104)).toBe(24)
		end)
	end)

	describe("shape", function()
		it("is the whole tag with nothing behind it", function()
			for _, watching in { false, true } do
				for _, wanted in { false, true } do
					expect(StaffTag.shape(false, watching, wanted, false)).toBe("whole")
				end
			end
		end)
		it("folds to its pin over a film, so you still see where they are", function()
			expect(StaffTag.shape(true, false, false, false)).toBe("pin")
		end)
		it("stays whole close to you, or with something to say", function()
			expect(StaffTag.shape(true, false, true, false)).toBe("whole")
		end)
		it("leaves the screen to the film you are watching", function()
			expect(StaffTag.shape(true, true, false, false)).toBe("gone")
			expect(StaffTag.shape(true, true, true, false)).toBe("gone")
		end)
		it("never hides a hello", function()
			expect(StaffTag.shape(true, false, false, true)).toBe("whole")
			expect(StaffTag.shape(true, true, false, true)).toBe("whole")
		end)
		it("has a pin you can see and tap from the booth, 50 studs away, on a phone", function()
			local pin = StaffTag.pill(PHONE / 50).h * StaffTag.PIN
			expect(StaffTag.OWN_DISTANCE >= 50).toBe(true)
			expect(pin >= 24).toBe(true)
			expect(pin + StaffTag.PAD >= 44).toBe(true) -- a finger's size
		end)
	end)

	describe("lift", function()
		it("clears a hat, or a counter's roof", function()
			expect(StaffTag.lift(nil)).toBe(StaffTag.OVER_HEAD)
			expect(StaffTag.lift(0.3)).toBe(StaffTag.OVER_HEAD)
			expect(StaffTag.lift(3.9)).toBe(3.9)
		end)
	end)

	describe("badge", function()
		it("shows while you can afford the next level", function()
			expect(StaffTag.badge(300, 300, false)).toBe("train")
			expect(StaffTag.badge(300, 299, false)).toBeNil()
		end)
		it("is urgent when they can't keep up as well", function()
			expect(StaffTag.badge(300, 5000, true)).toBe("urgent")
			expect(StaffTag.badge(300, 100, true)).toBeNil() -- never asks for what you can't pay
		end)
		it("is gone at the top level", function()
			expect(StaffTag.badge(nil, 1e9, true)).toBeNil()
		end)
	end)

	describe("trouble and speaks", function()
		-- Runs `urgent` (one value per quarter second, as StaffController
		-- reads it) and returns whether they speak at each.
		local function run(seconds: number, urgentAt: (number) -> boolean): { boolean }
			local trouble: StaffTag.Trouble? = nil
			local out: { boolean } = {}
			for index = 1, seconds * 4 do
				local now = 100 + index / 4
				trouble = StaffTag.trouble(trouble, urgentAt(index / 4), now)
				table.insert(out, StaffTag.speaks(trouble, now))
			end
			return out
		end
		-- How often they start to speak, and how many seconds in all.
		local function starts(list: { boolean }): (number, number)
			local count, spoken = 0, 0
			for index, value in list do
				if value then
					spoken += 1 / 4
					count += if list[index - 1] then 0 else 1
				end
			end
			return count, spoken
		end
		local function always(): boolean
			return true
		end

		it("waits until it has gone on for a moment", function()
			local out = run(5, always)
			expect(out[1]).toBe(false)
			expect(out[StaffTag.SPEAK_AFTER * 4]).toBe(false)
			expect(out[StaffTag.SPEAK_AFTER * 4 + 1]).toBe(true)
		end)
		it("says nothing about a line that is too long for a second", function()
			local count = starts(run(60, function(at: number): boolean
				return at % 20 < 1
			end))
			expect(count).toBe(0)
		end)
		it("asks now and then while it goes on, not all the time", function()
			local count, spoken = starts(run(StaffTag.SPEAK_EVERY * 4, always))
			expect(count).toBe(4)
			expect(math.abs(spoken - 4 * StaffTag.SPEAK_SECONDS) <= 1).toBe(true)
		end)
		it("doesn't blink while the line goes up and down by one", function()
			local count = starts(run(StaffTag.SPEAK_EVERY, function(at: number): boolean
				return at % 2 < 1 -- a second yes, a second no
			end))
			expect(count).toBe(1)
		end)
		it("stops a few seconds after they keep up again, and asks anew the next time", function()
			local out = run(40, function(at: number): boolean
				return at < 4 or at > 15
			end)
			expect(out[4 * 4 + 4]).toBe(true) -- a second later
			expect(out[4 * 4 + StaffTag.QUIET_AFTER * 4]).toBe(false)
			expect((starts(out))).toBe(2)
		end)
	end)

	describe("working", function()
		it("shows the bar from one job to the next", function()
			expect(StaffTag.working(nil, 15, 5)).toBe(false) -- nothing done yet
			expect(StaffTag.working(0, 15, 5)).toBe(true)
			expect(StaffTag.working(4, 15, 5)).toBe(true) -- the next is due
			expect(StaffTag.working(4 + StaffTag.BAR_LATE + 0.1, 15, 5)).toBe(false) -- it didn't come: SOLD OUT
		end)
		it("is gone with nothing to do, or nobody hired", function()
			expect(StaffTag.working(1, 15, 0)).toBe(false)
			expect(StaffTag.working(1, 0, 5)).toBe(false)
		end)
	end)
end
