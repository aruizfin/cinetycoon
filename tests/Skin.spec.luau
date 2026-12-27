--!strict
-- The rendered pieces the UI is dressed in (Shared/Logic/Skin): that the
-- numbers in the code are the art's, and that a piece fits what it dresses.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local TestKit = require("./TestKit")
local Skin = require("../src/shared/Logic/Skin")

type Spot = { rect: { number }, pad: { number }, slice: { number }? }

local function art(): { [string]: Spot }
	return serde.decode("json", fs.readFile("art/hud/skin/index.json")) :: any
end

local function family(name: string): string
	return string.match(name, "^%a+") or name
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the pieces", function()
		it("are the ones on the picture (art/hud/skin/index.json)", function()
			local index = art()
			local count = 0
			for name, spot in index do
				count += 1
				local piece = Skin.PIECES[name]
				if piece == nil then
					error(`{name} is in the art but not in Skin`)
				end
				for corner = 1, 4 do
					expect(piece.rect[corner]).toBe(spot.rect[corner])
					expect(piece.pad[corner]).toBe(spot.pad[corner])
					local slice = spot.slice
					if slice then
						expect((piece.slice :: { number })[corner]).toBe(slice[corner])
					end
				end
				expect(piece.slice == nil).toBe(spot.slice == nil)
			end
			for name in Skin.PIECES do
				if index[name] == nil then
					error(`{name} is in Skin but not in the art`)
				end
			end
			expect(count).toBe(38)
		end)

		it("lie on the page, clear of each other", function()
			local list: { { name: string, rect: { number } } } = {}
			for name, piece in Skin.PIECES do
				local rect = piece.rect
				if
					rect[1] < 0
					or rect[2] < 0
					or rect[1] + rect[3] > Skin.SIZE
					or rect[2] + rect[4] > Skin.SIZE
				then
					error(`{name} reaches off the page`)
				end
				table.insert(list, { name = name, rect = rect })
			end
			-- Drawn small, pixels mix with their neighbours': 8 px apart keeps
			-- one piece's edge out of the next one.
			for index, one in list do
				for other = index + 1, #list do
					local two = list[other]
					local a, b = one.rect, two.rect
					local apart = a[1] + a[3] + 8 <= b[1]
						or b[1] + b[3] + 8 <= a[1]
						or a[2] + a[4] + 8 <= b[2]
						or b[2] + b[4] + 8 <= a[2]
					if not apart then
						error(`{one.name} and {two.name} are too close`)
					end
				end
			end
		end)

		it("have a plain strip in the middle to stretch, and a size", function()
			for name, piece in Skin.PIECES do
				local slice = piece.slice
				if slice then
					local rect = piece.rect
					if slice[1] + slice[3] >= rect[3] or slice[2] + slice[4] >= rect[4] then
						error(`{name} has nothing to stretch`)
					end
					if Skin.FITS[family(name)] == nil then
						error(`{name} has no size (FITS)`)
					end
				end
			end
		end)

		it("have a pushed-in twin for every key", function()
			local source = fs.readFile("src/client/Ui/Theme.luau")
			local found = 0
			for name in string.gmatch(source, 'piece = "(key_[%w_]+)"') do
				found += 1
				if Skin.PIECES[name] == nil or Skin.PIECES[`{name}_down`] == nil then
					error(`Theme's {name} is not in Skin, or has no _down`)
				end
			end
			expect(found).toBe(7) -- Theme.Buttons' styles
		end)

		it("have plain colours to wait in (Theme.Plates)", function()
			local source = fs.readFile("src/client/Ui/Theme.luau")
			local block = string.match(source, "\nTheme%.Plates = table%.freeze(%b())")
			assert(block, "Theme.Plates not found")
			for name in string.gmatch(block, "\n\t([%l_]+) = ") do
				if Skin.PIECES[name] == nil then
					error(`Theme.Plates has {name}, which is no piece`)
				end
			end
		end)
	end)

	describe("place", function()
		it("lays the solid part on the thing and the shadow outside it", function()
			local placed = Skin.place("key_go", 160, 50)
			assert(placed, "no such piece")
			-- As tall as the key was modelled: 50 of 146 px.
			expect(math.abs(placed.scale - 50 / 146) < 1e-9).toBe(true)
			expect(math.abs(placed.left - 11 * placed.scale) < 1e-9).toBe(true)
			expect(math.abs(placed.bottom - 15 * placed.scale) < 1e-9).toBe(true)
		end)

		it("never lets a piece's ends meet, however small the thing", function()
			for name, piece in Skin.PIECES do
				local slice, pad = piece.slice, piece.pad
				if slice == nil then
					continue
				end
				for _, size in { { 8, 8 }, { 24, 44 }, { 44, 44 }, { 300, 12 }, { 720, 520 }, { 2000, 1200 } } do
					local placed = Skin.place(name, size[1], size[2])
					assert(placed, name)
					local across = (slice[1] - pad[1] + slice[3] - pad[3]) * placed.scale
					local down = (slice[2] - pad[2] + slice[4] - pad[4]) * placed.scale
					if across > size[1] + 1e-6 or down > size[2] + 1e-6 or placed.scale <= 0 then
						error(`{name} doesn't fit {size[1]} x {size[2]}`)
					end
				end
			end
		end)

		it("keeps a menu's frame thin on a phone and on a monitor", function()
			local phone = Skin.place("frame", 466, 237)
			local monitor = Skin.place("frame", 720, 520)
			assert(phone and monitor, "no frame")
			expect(phone.scale).toBe(0.2)
			expect(phone.scale * Skin.FRAME_EDGE).toBe(6)
			expect(monitor.scale * Skin.FRAME_EDGE < 11).toBe(true)
		end)

		it("draws a note of three lines with the rim of one", function()
			local one = Skin.place("plaque", 260, 28)
			local three = Skin.place("plaque", 260, 70, 28)
			local thick = Skin.place("plaque", 260, 70)
			assert(one and three and thick, "no plaque")
			expect(three.scale).toBe(one.scale)
			expect(thick.scale > 2 * one.scale).toBe(true)
		end)

		it("covers the whole thing with a picture that never stretches", function()
			local placed = Skin.place("badge", 30, 30)
			assert(placed, "no badge")
			local piece = Skin.PIECES.badge
			local wide = piece.rect[3] * placed.scale
			expect(math.abs(wide - placed.left - placed.right - 30) < 1e-9).toBe(true)
		end)

		it("knows no piece by a wrong name", function()
			expect(Skin.place("no_such_piece", 10, 10)).toBeNil()
		end)
	end)

	describe("face", function()
		it("is above a key's front edge, and sinks when it is pushed", function()
			local top, bottom, sink = Skin.face("key_go", 50)
			expect(top > 0 and top < 0.1).toBe(true)
			expect(bottom > 0.7 and bottom < 0.8).toBe(true)
			expect(sink > 0 and bottom + sink < 0.9).toBe(true)
		end)

		it("keeps the front edge's px on a taller key", function()
			local fit = Skin.FITS.key
			local tallest = fit.size * fit.max
			local _, bottom = Skin.face("key_go", tallest)
			local _, taller = Skin.face("key_go", tallest * 2)
			expect(math.abs((1 - bottom) * tallest - (1 - taller) * tallest * 2) < 1e-9).toBe(true)
		end)

		it("is all of a thing with no front edge", function()
			local top, bottom, sink = Skin.face("card", 100)
			expect(top).toBe(0)
			expect(bottom).toBe(1)
			expect(sink).toBe(0)
		end)
	end)
end
