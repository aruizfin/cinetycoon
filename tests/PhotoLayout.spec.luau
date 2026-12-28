--!strict
-- The photos' three screens (D-103) at the sizes people play at: everything
-- is on the screen, big enough for a finger, and nothing lies over the star.
local TestKit = require("./TestKit")
local PhotoLayout = require("../src/shared/Logic/PhotoLayout")
local TouchButtons = require("../src/shared/Logic/TouchButtons")

type Box = PhotoLayout.Box

-- What the game has of each screen (without Roblox's top bar, the notch and
-- the home bar), as tests/AwardCard.spec.luau.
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

local function overlap(a: Box, b: Box): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- What a thumb is on: our RUN, Roblox's JUMP, and the ring of its thumbstick
-- (PlayerModule, DynamicThumbstick: twice as big on a tablet).
local function touch(width: number, height: number): { [string]: Box }
	local area = { x0 = 0, y0 = 0, x1 = width, y1 = height }
	local jump = TouchButtons.jump(area)
	local run = TouchButtons.run(jump, area)
	local ring = if math.min(width, height) > 500 then 2 else 1
	return {
		JUMP = { x = jump.x0, y = jump.y0, w = jump.x1 - jump.x0, h = jump.y1 - jump.y0 },
		RUN = { x = run.x0, y = run.y0, w = run.x1 - run.x0, h = run.y1 - run.y0 },
		thumbstick = { x = 29 * ring, y = height - 93 * ring, w = 74 * ring, h = 74 * ring },
	}
end

local function within(inner: Box, x: number, y: number, w: number, h: number): boolean
	return inner.x >= x and inner.y >= y and inner.x + inner.w <= x + w and inner.y + inner.h <= y + h
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function check(ok: boolean, message: string)
		if not ok then
			error(message, 2)
		end
	end

	describe("PhotoLayout: the invitation", function()
		for _, screen in SCREENS do
			it(`{screen.name}: at the bottom, clear of both thumbs`, function()
				local invite = PhotoLayout.invite(screen.width, screen.height, true)
				local card = invite.card
				check(within(card, 0, 0, screen.width, screen.height), "the card is on the screen")
				check(card.y > screen.height * 0.6, "the middle of the screen stays free")
				if screen.phone then
					-- Roblox's JUMP is 70 px on a small phone, 25 px in from the
					-- edge; the thumb rests on the left.
					check(card.x >= 70, `the thumbstick's side: {card.x}`)
					check(screen.width - card.x - card.w >= 70, "JUMP's side")
				end
			end)

			-- Playtest of 2026-12-28 on the iPhone 7: the X lay on the lower half
			-- of RUN, and the X sends the star on without its photo.
			it(`{screen.name}: a thumb on RUN, JUMP or the thumbstick hits nothing of it`, function()
				local invite = PhotoLayout.invite(screen.width, screen.height, true)
				local card, close = invite.card, invite.close
				local cross = { x = card.x + close.x, y = card.y + close.y, w = close.w, h = close.h }
				for name, thumb in touch(screen.width, screen.height) do
					check(not overlap(card, thumb), `the card is under {name}`)
					check(not overlap(cross, thumb), `the X is under {name}`)
				end
			end)

			it(`{screen.name}: its parts are inside it and side by side`, function()
				local invite = PhotoLayout.invite(screen.width, screen.height, true)
				local w, h = invite.card.w, invite.card.h
				local parts = { invite.picture, invite.title, invite.line, invite.go, invite.time }
				for index, part in parts do
					check(within(part, 0, 0, w, h), `part {index} is in the card`)
				end
				check(not overlap(invite.picture, invite.title), "picture and title")
				check(not overlap(invite.title, invite.line), "title and line")
				check(not overlap(invite.title, invite.go), "title and button")
				check(not overlap(invite.line, invite.go), "line and button")
				check(not overlap(invite.go, invite.close), "button and X")
				check(not overlap(invite.title, invite.close), "title and X")
				check(invite.go.h >= PhotoLayout.TAP and invite.go.w >= 100, "a thumb hits it")
				expect(invite.close.w).toBe(PhotoLayout.TAP)
				local left = invite.card.x + invite.close.x
				check(left >= 0 and left + invite.close.w <= screen.width, "the X is on the screen")
			end)

			it(`{screen.name}: without its button it is just as short`, function()
				local with = PhotoLayout.invite(screen.width, screen.height, true)
				local without = PhotoLayout.invite(screen.width, screen.height, false)
				check(without.card.w < with.card.w - 100, "narrower")
				expect(without.title).toEqual(with.title)
				check(without.title.x + without.title.w <= without.card.w, "its words fit")
				-- The sticker with what the photo adds: over the picture's corner.
				local worth = without.worth
				check(overlap(worth, without.picture), "it sticks to the picture")
				check(not overlap(worth, without.title), "and covers no words")
				check(without.card.x + worth.x >= 0 and worth.h >= 18, "on the screen, and readable")
			end)
		end
	end)

	describe("PhotoLayout: the camera", function()
		for _, screen in SCREENS do
			local camera = PhotoLayout.camera(screen.width, screen.height)
			local all: { [string]: Box } = {
				title = camera.title,
				tip = camera.tip,
				time = camera.time,
				close = camera.close,
				frame = camera.frame,
				target = camera.target,
				left = camera.left,
				snap = camera.snap,
			}
			for index, slot in camera.slots do
				all[`slot{index}`] = slot
			end

			it(`{screen.name}: everything is on the screen and nothing lies over another`, function()
				for name, one in all do
					check(within(one, 0, 0, screen.width, screen.height), `{name} is on the screen`)
					for other, two in all do
						if name < other then
							check(not overlap(one, two), `{name} lies over {other}`)
						end
					end
				end
			end)

			it(`{screen.name}: the picture is big, the button too`, function()
				check(camera.frame.h >= screen.height * 0.6, "the viewfinder's height")
				check(camera.frame.w >= camera.frame.h * 0.8, "it is no strip")
				check(camera.snap.w >= 76, "the button")
				check(camera.close.w >= PhotoLayout.TAP, "the X")
				check(camera.target.w >= 60, `what to wait for: {camera.target.w}`)
				check(#camera.slots == 3, "three photos")
			end)

			it(`{screen.name}: what a photo caught shows under the star's face`, function()
				local frame = camera.frame
				check(within(camera.stars, frame.x, frame.y, frame.w, frame.h), "the stars")
				check(within(camera.verdict, frame.x, frame.y, frame.w, frame.h), "the words")
				check(camera.stars.y >= frame.y + frame.h * 0.55, "the face stays free")
				check(not overlap(camera.stars, camera.verdict), "stars over words")
			end)
		end
	end)

	describe("PhotoLayout: the card", function()
		for _, screen in SCREENS do
			it(`{screen.name}: the photo beside its words, two buttons for a thumb`, function()
				local card = PhotoLayout.card(screen.width, screen.height)
				local w, h = card.card.w, card.card.h
				check(within(card.card, 0, 0, screen.width, screen.height), "on the screen")
				check(card.card.y + card.photo.y >= 0, "the photo is on the screen")
				check(card.card.y + card.photo.y + card.photo.h <= screen.height, "all of it")
				for index, part in { card.title, card.line, card.more, card.first, card.second, card.only } do
					check(within(part, 0, 0, w, h), `part {index} is in the card`)
					check(not overlap(part, card.photo), `part {index} is beside the photo`)
				end
				check(not overlap(card.title, card.line), "title and line")
				check(not overlap(card.line, card.more), "line and more")
				check(not overlap(card.more, card.only), "more and button")
				check(not overlap(card.first, card.second), "two buttons")
				check(card.first.h >= PhotoLayout.TAP and card.first.w >= 60, "a thumb hits them")
				check(card.title.w >= 120, `room for words: {card.title.w}`)
				local worth = card.worth
				check(overlap(worth, card.photo), "the sticker is on the photo")
				check(worth.y + worth.h < card.photo.y + card.photo.h * 0.2, "in its top corner")
				check(worth.x + worth.w < card.photo.x + card.photo.w * 0.6, "off the star's face")
				check(card.card.x + worth.x >= 0 and card.card.y + worth.y >= 0, "all of it on the screen")
			end)
		end
	end)

	describe("PhotoLayout: the lens", function()
		it("a star fills the viewfinder, feet to head", function()
			for _, screen in SCREENS do
				local frame = PhotoLayout.camera(screen.width, screen.height).frame
				local lens = PhotoLayout.lens(7.6, 19, frame, screen.height)
				-- Its height on the screen, in px, seen from straight ahead.
				local studs = 2 * 19 * math.tan(math.rad(lens.fov / 2)) -- the screen's height out there
				local px = 7.6 / studs * screen.height
				check(math.abs(px - frame.h * 0.84) <= 1, `{screen.name}: {px} of {frame.h}`)
				-- Its middle is the viewfinder's.
				local up = math.tan(lens.pitch) * 19 / studs * screen.height
				local middle = screen.height / 2 + up
				check(math.abs(middle - (frame.y + frame.h / 2)) <= 1, `{screen.name}: {middle}`)
			end
		end)

		it("a giant close by never bends the picture", function()
			local frame = PhotoLayout.camera(1280, 662).frame
			expect(PhotoLayout.lens(60, 10, frame, 662).fov).toBe(70)
		end)
	end)
end
