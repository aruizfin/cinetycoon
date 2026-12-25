--!strict
-- The RUN button beside Roblox's jump button (D-049, docs/22-BUILDING-PASS.md
-- section 5).
local TestKit = require("./TestKit")
local TouchButtons = require("../src/shared/Logic/TouchButtons")

type Box = TouchButtons.Box

local MIN_TAP = 44 -- as Theme.MIN_TAP

local function area(width: number, height: number): Box
	return { x0 = 0, y0 = 0, x1 = width, y1 = height }
end

-- How far apart two boxes are; 0 or less when they touch or overlap.
local function apart(a: Box, b: Box): number
	return math.max(a.x0 - b.x1, b.x0 - a.x1, a.y0 - b.y1, b.y0 - a.y1)
end

-- The guide's card, as TutorialController places it: bottom centre, with a
-- 3 px outline.
local function guideCard(width: number, height: number): Box
	local across = math.clamp(width * 0.44, 300, 560)
	local tall = math.clamp(height * 0.15, 56, 104)
	return {
		x0 = width / 2 - across / 2 - 3,
		y0 = height - 6 - tall - 3,
		x1 = width / 2 + across / 2 + 3,
		y1 = height - 3,
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Roblox's jump button (TouchButtons.jump)", function()
		it("is 70 px on a phone and 120 px on a tablet, where the PlayerModule puts it", function()
			local phone = TouchButtons.jump(area(667, 317))
			expect(phone.x0).toBe(667 - 95)
			expect(phone.y0).toBe(317 - 90)
			expect(phone.x1 - phone.x0).toBe(70)
			local tablet = TouchButtons.jump(area(1080, 732))
			expect(tablet.x0).toBe(1080 - 170)
			expect(tablet.y0).toBe(732 - 210)
			expect(tablet.y1 - tablet.y0).toBe(120)
		end)
	end)

	describe("the RUN button (TouchButtons.run)", function()
		it("clears JUMP, the guide's card and the edges on every screen held sideways", function()
			for width = 640, 1400, 4 do
				for height = 280, 1000, 4 do
					if width >= height then
						local screen = area(width, height)
						local jump = TouchButtons.jump(screen)
						local run = TouchButtons.run(jump, screen)
						local size = run.x1 - run.x0
						local fine = size >= MIN_TAP
							and size == run.y1 - run.y0
							and apart(run, jump) >= 10
							and apart(run, jump) <= 20 -- the thumb still reaches it from JUMP
							and apart(run, guideCard(width, height)) >= 4
							and run.x0 >= 4
							and run.y0 >= 4
						if not fine then
							error(`RUN is off on {width} x {height}: {run.x0}, {run.y0}, {size} px`)
						end
					end
				end
			end
		end)

		it("is smaller than JUMP and starts left of it, a little higher", function()
			local screen = area(667, 317)
			local jump = TouchButtons.jump(screen)
			local run = TouchButtons.run(jump, screen)
			expect(run.x1 - run.x0).toBe(56)
			expect(run.x1 < jump.x0).toBe(true)
			expect(run.y0 < jump.y0).toBe(true)
			expect(run.y1 > jump.y0).toBe(true) -- side by side, not over it
			local large = area(1080, 732)
			local tablet = TouchButtons.run(TouchButtons.jump(large), large)
			expect(tablet.x1 - tablet.x0).toBe(96)
		end)

		it("goes where the jump button is, if Roblox moves it", function()
			local screen = { x0 = 47, y0 = 0, x1 = 797, y1 = 311 } -- a notch at the left
			local jump = { x0 = 600, y0 = 150, x1 = 680, y1 = 230 }
			local run = TouchButtons.run(jump, screen)
			expect(run.x1).toBe(588)
			expect(run.y1).toBe(174)
			expect(run.x1 - run.x0).toBe(64)
		end)

		it("stays on the screen beside a jump button at the left edge or the top", function()
			local screen = { x0 = 47, y0 = 0, x1 = 797, y1 = 311 }
			local run = TouchButtons.run({ x0 = 60, y0 = 0, x1 = 130, y1 = 70 }, screen)
			expect(run.x0).toBe(51)
			expect(run.y0).toBe(4)
		end)

		it("writes RUN larger on a larger button", function()
			expect(TouchButtons.titleSize(56)).toBe(20)
			expect(TouchButtons.titleSize(96)).toBe(34)
		end)
	end)
end
