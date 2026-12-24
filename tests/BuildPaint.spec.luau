--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local BuildPaint = require("../src/shared/Logic/BuildPaint")
local BuildCatalog = require("../src/shared/BuildCatalog")

local PALETTE: BuildPaint.Palette = { colors = BuildCatalog.colorById, finishes = BuildCatalog.finishById }
local KEEP, ORIGINAL = BuildPaint.KEEP, BuildPaint.ORIGINAL

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("brush", function()
		it("reads a colour, a finish, or both", function()
			expect(BuildPaint.brush(PALETTE, "blue", KEEP)).toEqual({ color = "blue", finish = KEEP })
			expect(BuildPaint.brush(PALETTE, KEEP, "brick")).toEqual({ color = KEEP, finish = "brick" })
			expect(BuildPaint.brush(PALETTE, "teal", "marble")).toEqual({ color = "teal", finish = "marble" })
			expect(BuildPaint.brush(PALETTE, ORIGINAL, ORIGINAL)).toEqual({
				color = ORIGINAL,
				finish = ORIGINAL,
			})
		end)
		it("refuses a brush that changes nothing", function()
			expect(BuildPaint.brush(PALETTE, KEEP, KEEP)).toBeNil()
		end)
		it("refuses junk from a client", function()
			expect(BuildPaint.brush(PALETTE, "neon_gold", KEEP)).toBeNil() -- no such colour
			expect(BuildPaint.brush(PALETTE, KEEP, "blue")).toBeNil() -- a colour is not a finish
			expect(BuildPaint.brush(PALETTE, "brick", KEEP)).toBeNil() -- a finish is not a colour
			expect(BuildPaint.brush(PALETTE, nil, "brick")).toBeNil()
			expect(BuildPaint.brush(PALETTE, 3, KEEP)).toBeNil()
			expect(BuildPaint.brush(PALETTE, { "blue" }, KEEP)).toBeNil()
		end)
	end)

	describe("apply", function()
		it("sets, keeps or resets each side", function()
			local painted = { color = "red", finish = "brick" }
			expect(BuildPaint.apply(painted, { color = "blue", finish = KEEP })).toEqual({
				color = "blue",
				finish = "brick",
			})
			expect(BuildPaint.apply(painted, { color = KEEP, finish = "wood" })).toEqual({
				color = "red",
				finish = "wood",
			})
			expect(BuildPaint.apply(painted, { color = ORIGINAL, finish = KEEP })).toEqual({
				finish = "brick",
			})
			expect(BuildPaint.apply(painted, { color = ORIGINAL, finish = ORIGINAL })).toEqual({})
			expect(BuildPaint.apply({}, { color = "gold", finish = KEEP })).toEqual({ color = "gold" })
		end)
		it("never changes the paint it was given", function()
			local painted = { color = "red", finish = "brick" }
			BuildPaint.apply(painted, { color = "blue", finish = "wood" })
			expect(painted).toEqual({ color = "red", finish = "brick" })
		end)
	end)

	describe("clean", function()
		it("keeps ids the palette knows and drops the rest", function()
			expect(BuildPaint.clean(PALETTE, "blue", "brick")).toEqual({ color = "blue", finish = "brick" })
			expect(BuildPaint.clean(PALETTE, "blue", "glitter")).toEqual({ color = "blue" })
			expect(BuildPaint.clean(PALETTE, 7, "wood")).toEqual({ finish = "wood" })
			expect(BuildPaint.clean(PALETTE, ORIGINAL, KEEP)).toEqual({}) -- brush words are not paint
			expect(BuildPaint.clean(PALETTE, nil, nil)).toEqual({})
		end)
		it("tells painted from unpainted, and same from different", function()
			expect(BuildPaint.isPainted({})).toBe(false)
			expect(BuildPaint.isPainted({ finish = "wood" })).toBe(true)
			expect(BuildPaint.same({ color = "red" }, { color = "red" })).toBe(true)
			expect(BuildPaint.same({ color = "red" }, { color = "red", finish = "wood" })).toBe(false)
		end)
	end)

	describe("idList", function()
		it("takes a plain list of whole numbers", function()
			expect(BuildPaint.idList({ 4, 9, 12 }, 200)).toEqual({ 4, 9, 12 })
		end)
		it("refuses an empty list, too many ids and repeats", function()
			expect(BuildPaint.idList({}, 200)).toBeNil()
			expect(BuildPaint.idList({ 1, 2, 3 }, 2)).toBeNil()
			expect(BuildPaint.idList({ 5, 5 }, 200)).toBeNil()
		end)
		it("refuses junk from a client", function()
			expect(BuildPaint.idList(5, 200)).toBeNil()
			expect(BuildPaint.idList("1,2", 200)).toBeNil()
			expect(BuildPaint.idList({ 1, "2" }, 200)).toBeNil()
			expect(BuildPaint.idList({ 1.5 }, 200)).toBeNil()
			expect(BuildPaint.idList({ 0 / 0 }, 200)).toBeNil()
			expect(BuildPaint.idList({ 1, 2, x = 3 }, 200)).toBeNil()
			expect(BuildPaint.idList({ [1] = 1, [3] = 3 }, 200)).toBeNil()
		end)
	end)

	describe("forNew", function()
		local layout: { BuildPaint.PaintedItem } = {
			{ placedId = 3, itemId = "wall", color = "red" },
			{ placedId = 8, itemId = "wall", color = "blue", finish = "brick" },
			{ placedId = 5, itemId = "wall" },
			{ placedId = 9, itemId = "seat", finish = "leather" },
		}
		it("uses what you last painted that kind with", function()
			local remembered = { wall = { color = "green" } }
			expect(BuildPaint.forNew("wall", remembered, layout)).toEqual({ color = "green" })
		end)
		it("else copies the newest one of that kind in the cinema", function()
			expect(BuildPaint.forNew("wall", {}, layout)).toEqual({ color = "blue", finish = "brick" })
			expect(BuildPaint.forNew("seat", {}, layout)).toEqual({ finish = "leather" })
		end)
		it("else gives the item its own look", function()
			expect(BuildPaint.forNew("pillar", {}, layout)).toEqual({})
		end)
	end)

	describe("the palette", function()
		it("has 16 colours and 13 finishes with unique ids, none a brush word (D-030, D-059)", function()
			expect(#BuildCatalog.colors).toBe(16)
			expect(#BuildCatalog.finishes).toBe(13)
			local seen: { [string]: boolean } = {}
			for _, color in BuildCatalog.colors do
				expect(seen[color.id]).toBeNil()
				seen[color.id] = true
				expect(BuildCatalog.colorById[color.id]).toBe(color)
				for _, channel in { color.r, color.g, color.b } do
					expect(channel >= 0 and channel <= 255 and channel % 1 == 0).toBe(true)
				end
			end
			for _, finish in BuildCatalog.finishes do
				expect(seen[finish.id]).toBeNil() -- no id is both a colour and a finish
				expect(BuildCatalog.finishById[finish.id]).toBe(finish)
			end
			expect(seen[KEEP]).toBeNil()
			expect(seen[ORIGINAL]).toBeNil()
			expect(BuildCatalog.finishById[ORIGINAL]).toBeNil()
		end)
		it("names Roblox materials that exist", function()
			local known = {
				SmoothPlastic = true,
				Plaster = true,
				Brick = true,
				WoodPlanks = true,
				Marble = true,
				Concrete = true,
				CeramicTiles = true,
				Carpet = true,
				Leather = true,
				Foil = true,
				Neon = true,
				Glass = true,
				ForceField = true,
			}
			for _, finish in BuildCatalog.finishes do
				expect(known[finish.material]).toBe(true)
			end
		end)
		it("keeps the first 9 finishes free and puts Star Paint's 4 after them", function()
			for index, finish in BuildCatalog.finishes do
				if index <= 9 then
					expect(finish.pass).toBeNil()
				else
					expect(finish.pass).toBe("StarPaint")
				end
			end
		end)
		it("names passes the game sells (Config.Passes)", function()
			local source = fs.readFile("src/shared/Config.luau")
			local block = string.match(source, "\nlocal Passes: [^\n]*= (%b{})")
			assert(block, "Config's Passes table not found")
			for _, finish in BuildCatalog.finishes do
				if finish.pass then
					expect(string.find(block, `key = "{finish.pass}"`, 1, true) ~= nil).toBe(true)
				end
			end
		end)
	end)

	describe("passes (Star Paint, D-059)", function()
		local function hasNone(_pass: string): boolean
			return false
		end
		local function hasStarPaint(pass: string): boolean
			return pass == "StarPaint"
		end

		it("says which pass a finish needs", function()
			expect(BuildPaint.passFor(PALETTE, "foil")).toBe("StarPaint")
			expect(BuildPaint.passFor(PALETTE, "hologram")).toBe("StarPaint")
			expect(BuildPaint.passFor(PALETTE, "brick")).toBeNil()
			expect(BuildPaint.passFor(PALETTE, "nope")).toBeNil()
			expect(BuildPaint.passFor(PALETTE, ORIGINAL)).toBeNil()
			expect(BuildPaint.passFor(PALETTE, 7)).toBeNil()
		end)
		it("leaves Star Paint out of the palette of a player without the pass", function()
			local mine = BuildPaint.unlocked(PALETTE, hasNone)
			expect(mine.finishes.foil).toBeNil()
			expect(mine.finishes.neon).toBeNil()
			expect(mine.finishes.brick ~= nil).toBe(true)
			expect(mine.colors).toBe(PALETTE.colors)
			-- so a brush with it is refused and new paint drops it
			expect(BuildPaint.brush(mine, KEEP, "neon")).toBeNil()
			expect(BuildPaint.brush(mine, "gold", "foil")).toBeNil()
			expect(BuildPaint.clean(mine, "gold", "foil")).toEqual({ color = "gold" })
			-- the whole palette still keeps it on items painted before
			expect(BuildPaint.clean(PALETTE, "gold", "foil")).toEqual({ color = "gold", finish = "foil" })
		end)
		it("gives a player with the pass the whole palette", function()
			expect(BuildPaint.unlocked(PALETTE, hasStarPaint)).toBe(PALETTE)
			expect(BuildPaint.brush(BuildPaint.unlocked(PALETTE, hasStarPaint), "gold", "foil")).toEqual({
				color = "gold",
				finish = "foil",
			})
		end)
	end)
	describe("how Star Paint shows (Studio test of PR 61)", function()
		local function luma(r: number, g: number, b: number): number
			return 0.2126 * r + 0.7152 * g + 0.0722 * b
		end
		local function close(a: number, b: number): boolean
			return math.abs(a - b) < 1e-9
		end

		it("draws a dark Hologram colour light enough to see, in its own hue", function()
			-- Wine: the marquee post that left only its bulbs in the air
			local r, g, b = BuildPaint.lift(105 / 255, 25 / 255, 45 / 255, 0.6)
			expect(luma(r, g, b) >= 0.6 - 1e-9).toBe(true)
			expect(close(r, 1)).toBe(true) -- still red at the top...
			expect(r > b and b > g).toBe(true) -- ...with more blue than green, as Wine has
		end)
		it("turns black and charcoal a pale glow, and no colour at all white", function()
			local r, g, b = BuildPaint.lift(28 / 255, 28 / 255, 32 / 255, 0.6)
			expect(math.min(r, g, b) > 0.85).toBe(true)
			expect(close(b, 1)).toBe(true)
			expect({ BuildPaint.lift(0, 0, 0, 0.6) }).toEqual({ 1, 1, 1 })
		end)
		it("keeps a light colour's mix: Sky Blue only goes to full brightness", function()
			local r, g, b = BuildPaint.lift(110 / 255, 175 / 255, 235 / 255, 0.6)
			expect(close(b, 1)).toBe(true)
			expect(close(r, 110 / 235)).toBe(true)
			expect(close(g, 175 / 235)).toBe(true)
		end)
		it("brings every colour on the palette up to Hologram's light", function()
			local light = BuildCatalog.finishById.hologram.light
			expect(type(light) == "number" and light > 0 and light < 1).toBe(true)
			for _, color in BuildCatalog.colorById do
				local r, g, b = BuildPaint.lift(color.r / 255, color.g / 255, color.b / 255, light :: number)
				for _, channel in { r, g, b } do
					expect(channel >= 0 and channel <= 1).toBe(true)
				end
				expect(luma(r, g, b) >= (light :: number) - 1e-9).toBe(true)
			end
		end)
		it("makes Glass see-through and glossy, and leaves the free finishes as they were", function()
			local glass = BuildCatalog.finishById.glass
			local seeThrough, shine = glass.seeThrough, glass.shine
			expect(type(seeThrough) == "number" and seeThrough > 0 and seeThrough < 1).toBe(true)
			expect(type(shine) == "number" and shine > 0 and shine < 1).toBe(true)
			expect(glass.light).toBeNil()
			for id, finish in BuildCatalog.finishById do
				if finish.pass == nil then
					-- free paint looks exactly as before Star Paint
					expect({ id, finish.seeThrough, finish.shine, finish.light }).toEqual({ id })
				end
			end
		end)
		it("draws Hologram as see-through Neon and keeps Neon solid (re-check R2)", function()
			-- ForceField hardly showed in daylight; see-through Neon glows
			local hologram, neon = BuildCatalog.finishById.hologram, BuildCatalog.finishById.neon
			expect(hologram.material).toBe("Neon")
			local seeThrough = hologram.seeThrough
			expect(type(seeThrough) == "number" and seeThrough > 0 and seeThrough < 1).toBe(true)
			expect(hologram.shine).toBeNil()
			-- the two stay apart: Neon is solid and keeps its colour as it is
			expect(neon.material).toBe("Neon")
			expect({ neon.seeThrough, neon.shine, neon.light }).toEqual({})
		end)
	end)
end
