--!strict
-- The YOU WON AN AWARD! banner (Logic/AwardCard, D-093) at real screens'
-- sizes: on the screen, under the goal chip, clear of the rail, and big
-- enough to read and tap.
local TestKit = require("./TestKit")
local AwardCard = require("../src/shared/Logic/AwardCard")

type Box = AwardCard.Box

local PAD = 8 -- Theme.PADDING

-- What Roblox leaves the game on each (its bars and the notch taken off).
local SCREENS = {
	{ name = "iPhone SE (2016)", width = 568, height = 262, phone = true },
	{ name = "a small phone with a home bar", width = 705, height = 281, phone = true },
	{ name = "Galaxy A06", width = 776, height = 302, phone = true },
	{ name = "iPhone 14", width = 750, height = 311, phone = true },
	{ name = "iPhone 7", width = 667, height = 317, phone = true },
	{ name = "Galaxy S25 Ultra", width = 861, height = 354, phone = true },
	{ name = "iPhone 16 Pro Max", width = 832, height = 361, phone = true },
	{ name = "a short PC window", width = 1530, height = 549, phone = false },
	{ name = "a PC", width = 1280, height = 662, phone = false },
	{ name = "a big PC", width = 1920, height = 1022, phone = false },
	{ name = "iPad", width = 1080, height = 732, phone = false },
}

-- Where the goal chip ends there (GoalController.layout).
local function chipEnds(height: number): number
	return PAD + math.floor(math.clamp(height * 0.115, 56, 72))
end

local function pieces(shape: AwardCard.Shape): { [string]: Box }
	return {
		view = shape.view,
		name = shape.name,
		line = shape.line,
		count = shape.count,
		later = shape.later,
		place = shape.place,
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("where the banner goes", function()
		for _, screen in SCREENS do
			it(`{screen.name}: on the screen, under the goal chip, clear of the rail`, function()
				local chip = chipEnds(screen.height)
				local placed = AwardCard.place(screen.width, screen.height, chip, PAD)
				expect(placed.top >= chip + PAD).toBe(true)
				expect(placed.top + placed.height <= screen.height).toBe(true)
				expect((screen.width - placed.width) / 2 >= 90).toBe(true)
			end)

			it(`{screen.name}: the award beside its words on a phone, over them elsewhere`, function()
				local placed = AwardCard.place(screen.width, screen.height, chipEnds(screen.height), PAD)
				expect(placed.shape == (if screen.phone then AwardCard.WIDE else AwardCard.TALL)).toBe(true)
				expect(math.abs(placed.height - placed.width * placed.shape.tall) <= 2).toBe(true)
			end)

			it(`{screen.name}: buttons to tap, letters to read, an award to see`, function()
				local placed = AwardCard.place(screen.width, screen.height, chipEnds(screen.height), PAD)
				local shape = placed.shape
				for _, button in { shape.later, shape.place } do
					expect(button.h * placed.height >= 40).toBe(true)
					expect(button.w * placed.width >= 80).toBe(true)
				end
				expect(shape.name.h * placed.height >= 24).toBe(true)
				expect(shape.line.h * placed.height >= 16).toBe(true)
				expect(shape.count.h * placed.height >= 14).toBe(true)
				expect(shape.view.h * placed.height >= 110).toBe(true)
			end)
		end

		it("in the middle of a tall screen, and with no chip", function()
			local placed = AwardCard.place(1080, 732, 0, PAD)
			expect(math.abs(placed.top * 2 + placed.height - 732) <= 2).toBe(true)
		end)

		it("a window too small for it still shows all of it that fits", function()
			local placed = AwardCard.place(300, 150, 64, PAD)
			expect(placed.width <= 300 - 2 * PAD).toBe(true)
			expect(placed.top >= 0).toBe(true)
		end)
	end)

	describe("its two shapes", function()
		for name, shape in { tall = AwardCard.TALL, wide = AwardCard.WIDE } do
			it(`{name}: every piece inside the card, under the ribbon`, function()
				for _, box in pieces(shape) do
					expect(box.x >= 0.02 and box.x + box.w <= 0.98).toBe(true)
					expect(box.y >= shape.ribbon.h and box.y + box.h <= 0.96).toBe(true)
				end
				expect(math.abs(shape.ribbon.x * 2 + shape.ribbon.w - 1) < 0.001).toBe(true)
			end)

			it(`{name}: no piece over another`, function()
				local all = pieces(shape)
				for one, a in all do
					for other, b in all do
						if one < other then
							local apart = a.x + a.w <= b.x + 1e-6
								or b.x + b.w <= a.x + 1e-6
								or a.y + a.h <= b.y + 1e-6
								or b.y + b.h <= a.y + 1e-6
							expect(apart).toBe(true)
						end
					end
				end
			end)
		end
	end)

	describe("an award's name in a sentence", function()
		it("takes a the, unless it has one: You won the Golden Nacho!", function()
			expect(AwardCard.inWords("Golden Nacho")).toBe("the Golden Nacho")
			expect(AwardCard.inWords("The Pellicano")).toBe("The Pellicano")
			expect(AwardCard.inWords("Theatre Mask")).toBe("the Theatre Mask")
		end)
	end)

	describe("how far the camera is", function()
		it("the whole award shows, by its height in a wide view, by its width in a narrow one", function()
			-- At 30 degrees a view 2 * tan(15) of its distance high.
			local seen = 2 * math.tan(math.rad(15))
			for _, ratio in { 0.6, 1, 2.1 } do
				local far = AwardCard.distance(7, 5.5, ratio, 30)
				expect(far * seen >= 7 - 1e-6).toBe(true)
				expect(far * seen * ratio >= 5.5 - 1e-6).toBe(true)
			end
			expect(math.abs(AwardCard.distance(7, 5.5, 2.1, 30) - 7 / seen) < 1e-6).toBe(true)
			expect(math.abs(AwardCard.distance(7, 5.5, 0.5, 30) - 11 / seen) < 1e-6).toBe(true)
		end)
	end)
end
