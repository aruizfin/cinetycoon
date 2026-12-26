--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local CinemaLight = require("../src/shared/Logic/CinemaLight")
local ShowcaseCinema = require("../src/shared/ShowcaseCinema")

local MIX_NUMBERS = {
	"brightness",
	"exposure",
	"diffuseScale",
	"specularScale",
	"saturation",
	"contrast",
	"haze",
	"glare",
}
local MIX_COLORS = { "ambient", "outdoorAmbient", "colorShiftTop", "tint", "atmosphereColor" }

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local function isColor(value: any): boolean
	if type(value) ~= "table" or #value ~= 3 then
		return false
	end
	for _, channel in value do
		if type(channel) ~= "number" or channel < 0 or channel > 255 then
			return false
		end
	end
	return true
end

local function isMix(mix: any): boolean
	if type(mix) ~= "table" then
		return false
	end
	for _, key in MIX_NUMBERS do
		if type(mix[key]) ~= "number" then
			return false
		end
	end
	for _, key in MIX_COLORS do
		if not isColor(mix[key]) then
			return false
		end
	end
	return true
end

local function sum(color: CinemaLight.RGB): number
	return color[1] + color[2] + color[3]
end

-- How orange a colour is: red over blue.
local function warmth(color: CinemaLight.RGB): number
	return color[1] - color[3]
end

-- A screen at (x, z) facing (dx, dz), a picture 40 studs wide (the screen items').
local function screen(x: number, z: number, dx: number, dz: number, level: number?): CinemaLight.Screen
	return { x = x, z = z, dx = dx, dz = dz, halfWidth = 20, level = level or 0 }
end

local function seat(x: number, z: number, level: number?, dx: number?, dz: number?): CinemaLight.Seat
	return { x = x, z = z, level = level or 0, dx = dx, dz = dz }
end

-- A wall piece 8 studs long (a catalog wall), running along x or along z.
local function wall(x: number, z: number, along: "x" | "z", level: number?): CinemaLight.Wall
	local alongX = along == "x"
	return {
		x = x,
		z = z,
		dx = if alongX then 1 else 0,
		dz = if alongX then 0 else 1,
		half = 4,
		level = level or 0,
	}
end

-- A finished cinema (the starter, the showcase) as the controller reads it:
-- its screens, seats and walls in studs, 2 to a cell, x across the plot and
-- z from the street.
local CELL = BuildCatalog.settings.cellSize
local FACING = { [0] = { 0, -1 }, [1] = { -1, 0 }, [2] = { 0, 1 }, [3] = { 1, 0 } } -- quarter turns
type Entry = { itemId: string, x: number, z: number, rotation: number, level: number? }
type Plan = { screens: { CinemaLight.Screen }, seats: { CinemaLight.Seat }, walls: { CinemaLight.Wall } }

local function planOf(entries: { Entry }): Plan
	local plan: Plan = { screens = {}, seats = {}, walls = {} }
	for _, entry in entries do
		local def = BuildCatalog.byId[entry.itemId]
		local turned = entry.rotation % 2 == 1
		local x = (entry.x + (if turned then def.depth else def.width) / 2) * CELL
		local z = (entry.z + (if turned then def.width else def.depth) / 2) * CELL
		local facing = FACING[entry.rotation]
		local level = entry.level or 0
		if entry.itemId == "screen" then
			table.insert(plan.screens, {
				x = x,
				z = z,
				dx = facing[1],
				dz = facing[2],
				halfWidth = def.width * CELL / 2,
				level = level,
			})
		elseif def.category == "Seating" then
			table.insert(plan.seats, {
				x = x,
				z = z,
				level = level,
				dx = facing[1],
				dz = facing[2],
				half = def.width * CELL / 2,
			})
		elseif def.category == "Walls" then
			local wide = def.width >= def.depth
			table.insert(plan.walls, {
				x = x,
				z = z,
				dx = if wide then -facing[2] else facing[1],
				dz = if wide then facing[1] else facing[2],
				half = math.max(def.width, def.depth) * CELL / 2,
				level = level,
			})
		end
	end
	return plan
end

-- The screen whose room the middle of cell (x, z) is in, or 0.
local function roomOfCell(plan: Plan, boxes: { [number]: CinemaLight.Box }, x: number, z: number): number
	local found = 0
	for index, spot in plan.screens do
		local box = boxes[index]
		local s, a = CinemaLight.toScreen(spot, (x + 0.5) * CELL, (z + 0.5) * CELL)
		if box and CinemaLight.inside(box, s, a) then
			if found > 0 then
				error(`cell {x},{z} is in two rooms`)
			end
			found = index
		end
	end
	return found
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local LOOKS = CinemaLight.LOOKS
	local evening, classic = LOOKS.evening, LOOKS.classic

	describe("the looks (D-085)", function()
		it("the game uses the evening", function()
			expect(CinemaLight.ACTIVE).toBe("evening")
			expect(CinemaLight.active()).toBe(evening)
		end)
		it("every look and work light is complete, colours 0 to 255", function()
			for name, look in LOOKS do
				expect(isMix(look.mix)).toBe(true)
				if look.work then
					expect(isMix(look.work)).toBe(true)
				end
				expect(isColor(look.atmosphere.decay)).toBe(true)
				expect(isColor(look.clouds.color)).toBe(true)
				expect(look.clockTime >= 0 and look.clockTime < 24).toBe(true)
				expect(look.latitude >= -90 and look.latitude <= 90).toBe(true)
				expect(#name > 0).toBe(true)
			end
		end)
		it("classic is the sunny afternoon of before, value for value (PR 29)", function()
			expect(classic.clockTime).toBe(14.5)
			expect(classic.latitude).toBe(0)
			expect(classic.mix).toEqual({
				brightness = 2.2,
				ambient = { 78, 74, 92 },
				outdoorAmbient = { 146, 140, 160 },
				colorShiftTop = { 255, 236, 214 },
				exposure = 0,
				diffuseScale = 1,
				specularScale = 1,
				tint = { 255, 251, 244 },
				saturation = 0.12,
				contrast = 0.06,
				atmosphereColor = { 200, 216, 236 },
				haze = 1.2,
				glare = 0.1,
			})
			expect(classic.atmosphere).toEqual({ density = 0.22, offset = 0.25, decay = { 104, 118, 150 } })
			expect(classic.bloom).toEqual({ intensity = 0.7, size = 24, threshold = 1.5 })
			expect(classic.rays).toEqual({ intensity = 0.04, spread = 0.5 })
			expect(classic.clouds).toEqual({ cover = 0.55, density = 0.5, color = { 255, 255, 255 } })
		end)
		it("classic turns the rest off: no lights down, no work light", function()
			expect(classic.lightsDown).toBe(false)
			expect(classic.work).toBeNil()
		end)
		it("an unknown ACTIVE falls back to classic", function()
			local was = CinemaLight.ACTIVE
			CinemaLight.ACTIVE = "no such look"
			local fallback = CinemaLight.active()
			CinemaLight.ACTIVE = was
			expect(fallback).toBe(classic)
		end)
		it("the evening is warmer than the afternoon, with lights down", function()
			expect(warmth(evening.mix.colorShiftTop) > warmth(classic.mix.colorShiftTop)).toBe(true)
			expect(warmth(evening.mix.outdoorAmbient) > warmth(classic.mix.outdoorAmbient)).toBe(true)
			expect(evening.lightsDown).toBe(true)
		end)
		it(
			"build mode is always bright: the work light is brighter and less orange than the evening",
			function()
				local work = evening.work :: CinemaLight.Mix
				expect(work.brightness > evening.mix.brightness).toBe(true)
				expect(sum(work.outdoorAmbient) > sum(evening.mix.outdoorAmbient)).toBe(true)
				expect(sum(work.ambient) > sum(evening.mix.ambient)).toBe(true)
				expect(work.exposure >= evening.mix.exposure).toBe(true)
				expect(warmth(work.colorShiftTop) < warmth(evening.mix.colorShiftTop)).toBe(true)
				expect(warmth(work.tint) < warmth(evening.mix.tint)).toBe(true)
			end
		)
		it("the evening glows no more than the afternoon: white walls don't, lamps do", function()
			expect(evening.bloom.threshold > classic.bloom.threshold).toBe(true)
			expect(evening.bloom.intensity <= classic.bloom.intensity).toBe(true)
		end)
		it("the work light's sun and tint are the afternoon's: paint reads as it did", function()
			local work = evening.work :: CinemaLight.Mix
			expect(work.colorShiftTop).toEqual(classic.mix.colorShiftTop)
			expect(work.tint).toEqual(classic.mix.tint)
			expect(work.saturation).toBe(classic.mix.saturation)
			expect(work.contrast).toBe(classic.mix.contrast)
		end)
	end)

	describe("mixing the light", function()
		local base = evening.mix
		local work = evening.work :: CinemaLight.Mix
		it("nothing on: the base as it is", function()
			expect(CinemaLight.mix(base, work, 0, 0)).toEqual(base)
			expect(CinemaLight.mix(base, nil, 1, 0)).toEqual(base)
		end)
		it("all the way to the work light: the work light", function()
			expect(CinemaLight.mix(base, work, 1, 0)).toEqual(work)
		end)
		it("halfway: every number halfway", function()
			local half = CinemaLight.mix(base, work, 0.5, 0)
			for _, key in MIX_NUMBERS do
				expect(near((half :: any)[key], ((base :: any)[key] + (work :: any)[key]) / 2)).toBe(true)
			end
			for _, key in MIX_COLORS do
				for channel = 1, 3 do
					local want = ((base :: any)[key][channel] + (work :: any)[key][channel]) / 2
					expect(near((half :: any)[key][channel], want)).toBe(true)
				end
			end
		end)
		it("lights all the way down: the numbers of DOWN", function()
			local dark = CinemaLight.mix(base, nil, 0, 1)
			local down = CinemaLight.DOWN
			expect(near(dark.exposure, base.exposure + down.exposure)).toBe(true)
			expect(near(dark.brightness, base.brightness * down.brightness)).toBe(true)
			expect(near(dark.diffuseScale, base.diffuseScale * down.diffuseScale)).toBe(true)
			expect(near(dark.specularScale, base.specularScale * down.specularScale)).toBe(true)
			for channel = 1, 3 do
				local sky = base.outdoorAmbient[channel] * (1 - down.outdoorAmbient)
				expect(near(dark.outdoorAmbient[channel], sky)).toBe(true)
				expect(near(dark.ambient[channel], base.ambient[channel] * (1 - down.ambient))).toBe(true)
			end
			-- the colours of the air and the tint stay: the room is dark, not grey
			expect(dark.tint).toEqual(base.tint)
			expect(dark.colorShiftTop).toEqual(base.colorShiftTop)
		end)
		it("darker the further down", function()
			local a = CinemaLight.mix(base, nil, 0, 0.3)
			local b = CinemaLight.mix(base, nil, 0, 0.7)
			expect(b.exposure < a.exposure).toBe(true)
			expect(b.brightness < a.brightness).toBe(true)
			expect(sum(b.outdoorAmbient) < sum(a.outdoorAmbient)).toBe(true)
		end)
		it("lights down from the work light is darker than the work light", function()
			local both = CinemaLight.mix(base, work, 1, 1)
			expect(both.exposure < work.exposure).toBe(true)
			expect(both.brightness < work.brightness).toBe(true)
		end)
		it("amounts past 0 and 1 are held to them", function()
			expect(CinemaLight.mix(base, work, 2, 3)).toEqual(CinemaLight.mix(base, work, 1, 1))
			expect(CinemaLight.mix(base, work, -1, -1)).toEqual(base)
		end)
		it("a projector's beam goes down with them, but not out", function()
			local least = CinemaLight.BEAM
			expect(least > 0.2 and least < 0.5).toBe(true)
			expect(CinemaLight.beam(0)).toBe(1)
			expect(near(CinemaLight.beam(0.5), (1 + least) / 2)).toBe(true)
			expect(near(CinemaLight.beam(1), least)).toBe(true)
			expect(CinemaLight.beam(-1)).toBe(1)
			expect(near(CinemaLight.beam(2), least)).toBe(true)
		end)
		it("the base is not changed", function()
			local copy = table.clone(base)
			local before = { base.ambient[1], base.outdoorAmbient[2], base.brightness }
			CinemaLight.mix(base, work, 0.4, 0.6)
			expect(base).toEqual(copy)
			expect({ base.ambient[1], base.outdoorAmbient[2], base.brightness }).toEqual(before)
		end)
		it("the seats stay visible: the light goes down, not out", function()
			local down = CinemaLight.DOWN
			expect(down.brightness > 0).toBe(true)
			expect(down.outdoorAmbient < 1 and down.ambient < 1).toBe(true)
			expect(down.exposure > -2).toBe(true)
			expect(CinemaLight.SCREEN_LIGHT.brightness > 0).toBe(true)
		end)
	end)

	describe("fading", function()
		it("goes the whole way in its seconds", function()
			local value = 0
			for _ = 1, 15 do
				value = CinemaLight.approach(value, 1, 0.1, 1.5)
			end
			expect(near(value, 1)).toBe(true)
			expect(near(CinemaLight.approach(0, 1, 0.75, 1.5), 0.5)).toBe(true)
			expect(near(CinemaLight.approach(1, 0, 0.4, 0.8), 0.5)).toBe(true)
		end)
		it("never overshoots", function()
			expect(CinemaLight.approach(0.9, 1, 1, 1.5)).toBe(1)
			expect(CinemaLight.approach(0.1, 0, 1, 0.8)).toBe(0)
			expect(CinemaLight.approach(1, 1, 0.1, 1.5)).toBe(1)
		end)
		it("no seconds: straight there", function()
			expect(CinemaLight.approach(0, 1, 0.01, 0)).toBe(1)
		end)
		it("the lights go down slower than they come up", function()
			local seconds = CinemaLight.SECONDS
			expect(seconds.down > seconds.up).toBe(true)
			expect(seconds.work > 0 and seconds.work <= 1).toBe(true)
		end)
	end)

	describe("where a point is in a screen's frame", function()
		it("ahead is out of the picture's front", function()
			local s, a = CinemaLight.toScreen(screen(10, 20, 0, 1), 10, 30)
			expect(near(s, 0)).toBe(true)
			expect(near(a, 10)).toBe(true)
		end)
		it("across is along the picture's RightVector", function()
			-- facing +Z, a part's RightVector is -X
			local s, a = CinemaLight.toScreen(screen(10, 20, 0, 1), 5, 20)
			expect(near(s, 5)).toBe(true)
			expect(near(a, 0)).toBe(true)
		end)
		it("turns with the screen", function()
			local s, a = CinemaLight.toScreen(screen(0, 0, 1, 0), 12, 3)
			expect(near(a, 12)).toBe(true)
			expect(near(s, 3)).toBe(true)
		end)
	end)

	describe("a screen's room", function()
		-- a picture at the origin facing +Z, rows of seats facing it
		local function rows(x0: number, z0: number, facing: number, level: number?): { CinemaLight.Seat }
			local list = {}
			for row = 1, 3 do
				for col = -2, 2 do
					table.insert(list, seat(x0 + col * 4, z0 + facing * (6 + row * 6), level, 0, -facing))
				end
			end
			return list
		end

		it("the picture's width and its seats, padded", function()
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1) }, rows(0, 0, 1))
			local pad = CinemaLight.PAD
			expect(boxes[1]).toEqual({
				left = -20 - pad.side,
				right = 20 + pad.side,
				back = -pad.back,
				front = 24 + pad.front,
				top = 0,
			})
		end)
		it("seats wider than the picture widen it", function()
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1) }, { seat(-30, 10, 0, 0, -1) })
			expect(boxes[1].left).toBe(-20 - CinemaLight.PAD.side)
			expect(boxes[1].right).toBe(30 + CinemaLight.PAD.side)
		end)
		it("a row reaches to its ends, not its middle", function()
			local row = seat(-10, 10, 0, 0, -1)
			row.half = 16 -- 8 seats
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1) }, { row })
			expect(boxes[1].right).toBe(26 + CinemaLight.PAD.side)
			expect(boxes[1].left).toBe(-20 - CinemaLight.PAD.side)
		end)
		it("no seats, no room", function()
			expect(CinemaLight.rooms({ screen(0, 0, 0, 1) }, {})[1]).toBeNil()
		end)
		it("seats behind the picture, far to the side or too far ahead are not in it", function()
			local reach = 20 + CinemaLight.REACH
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1) }, {
				seat(0, -10, 0, 0, -1),
				seat(reach + 1, 10, 0, 0, -1),
				seat(0, CinemaLight.MAX_AHEAD + 1, 0, 0, -1),
			})
			expect(boxes[1]).toBeNil()
		end)
		it("a seat facing away from the picture is not in it; one with no facing is", function()
			expect(CinemaLight.rooms({ screen(0, 0, 0, 1) }, { seat(0, 20, 0, 0, 1) })[1]).toBeNil()
			expect(CinemaLight.rooms({ screen(0, 0, 0, 1) }, { seat(0, 20, 0) })[1] ~= nil).toBe(true)
		end)
		it("two rooms side by side keep their own seats", function()
			local seats = rows(0, 0, 1)
			for _, s in rows(60, 0, 1) do
				table.insert(seats, s)
			end
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1), screen(60, 0, 0, 1) }, seats)
			expect(boxes[1].right).toBe(20 + CinemaLight.PAD.side)
			expect(boxes[1].left).toBe(-20 - CinemaLight.PAD.side)
			expect(boxes[2].right).toBe(20 + CinemaLight.PAD.side)
			expect(boxes[2].left).toBe(-20 - CinemaLight.PAD.side)
		end)
		it("back to back rooms keep their own seats", function()
			local seats = rows(0, 2, 1)
			for _, s in rows(0, -2, -1) do
				table.insert(seats, s)
			end
			local boxes = CinemaLight.rooms({ screen(0, 2, 0, 1), screen(0, -2, 0, -1) }, seats)
			expect(boxes[1].front).toBe(24 + CinemaLight.PAD.front)
			expect(boxes[2].front).toBe(24 + CinemaLight.PAD.front)
		end)
		it("a balcony over the screen's floor is in its room, and raises its top", function()
			local seats = rows(0, 0, 1)
			for _, s in rows(0, 12, 1, 1) do
				table.insert(seats, s)
			end
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1) }, seats)
			expect(boxes[1].top).toBe(1)
			expect(boxes[1].front).toBe(36 + CinemaLight.PAD.front)
		end)
		it("seats on a floor under the screen, or over a basement screen, are not", function()
			expect(CinemaLight.rooms({ screen(0, 0, 0, 1, 1) }, rows(0, 0, 1, 0))[1]).toBeNil()
			expect(CinemaLight.rooms({ screen(0, 0, 0, 1, -1) }, rows(0, 0, 1, 0))[1]).toBeNil()
		end)
		it("a basement screen has its basement seats", function()
			local boxes = CinemaLight.rooms({ screen(0, 0, 0, 1, -1) }, rows(0, 0, 1, -1))
			expect(boxes[1].top).toBe(-1)
		end)
		it("a seat goes to the nearest screen it faces", function()
			-- two screens face the same way, one behind the other: the seat between them
			-- is in the near one's room only
			local boxes = CinemaLight.rooms(
				{ screen(0, 0, 0, 1), screen(0, 40, 0, 1) },
				{ seat(0, 50, 0, 0, -1), seat(0, 30, 0, 0, -1) }
			)
			expect(boxes[1].front).toBe(30 + CinemaLight.PAD.front)
			expect(boxes[2].front).toBe(10 + CinemaLight.PAD.front)
		end)
	end)

	describe("a room ends at its walls", function()
		-- a picture at the origin facing +Z, rows of seats 7, 13 and 19 ahead
		-- (the starter's); a wall at x is on the picture's side -x
		local near = { screen(0, 0, 0, 1) }
		local seats = { seat(0, 7, 0, 0, -1), seat(0, 13, 0, 0, -1), seat(0, 19, 0, 0, -1) }
		local pad = CinemaLight.PAD
		local function boxWith(walls: { CinemaLight.Wall }): CinemaLight.Box
			return CinemaLight.rooms(near, seats, walls)[1]
		end

		it("a side wall closes it, further out or nearer than the padding", function()
			local far = boxWith({ wall(-34, 4, "z"), wall(-34, 12, "z"), wall(-34, 20, "z") })
			expect(far.right).toBe(34)
			expect(far.left).toBe(-20 - pad.side)
			local close = boxWith({ wall(22, 4, "z"), wall(22, 12, "z") })
			expect(close.left).toBe(-22)
			expect(close.right).toBe(20 + pad.side)
		end)
		it("a wall behind the last row closes it, a doorway in it too", function()
			local row = { wall(-12, 40, "x"), wall(-4, 40, "x"), wall(4, 40, "x"), wall(12, 40, "x") }
			expect(boxWith(row).front).toBe(40)
			table.remove(row, 2) -- an opening
			expect(boxWith(row).front).toBe(40)
		end)
		it("a short piece in the aisle doesn't, the wall behind it does", function()
			expect(boxWith({ wall(24, 12, "z") }).left).toBe(-20 - pad.side)
			local both = { wall(24, 12, "z"), wall(30, 4, "z"), wall(30, 12, "z"), wall(30, 20, "z") }
			expect(boxWith(both).left).toBe(-30)
		end)
		it("a wall that jogs closes it at its outer part", function()
			local jog = { wall(24, 4, "z"), wall(26, 12, "z") }
			expect(boxWith(jog).left).toBe(-26)
		end)
		it("walls too far, across the way, past the last row or on another floor don't", function()
			local reach = CinemaLight.WALL_REACH
			local open = boxWith({})
			local far = 20 + reach.side + 1
			expect(boxWith({ wall(far, 4, "z"), wall(far, 12, "z"), wall(far, 20, "z") })).toEqual(open)
			expect(boxWith({ wall(30, 4, "x"), wall(30, 12, "x") })).toEqual(open)
			expect(boxWith({ wall(30, 30, "z"), wall(30, 38, "z") })).toEqual(open)
			expect(boxWith({ wall(30, 4, "z", 1), wall(30, 12, "z", 1) })).toEqual(open)
			local behind = 19 + reach.front + 1
			expect(boxWith({ wall(-8, behind, "x"), wall(0, behind, "x"), wall(8, behind, "x") })).toEqual(
				open
			)
		end)
		it("no walls: the same as before walls counted", function()
			expect(boxWith({})).toEqual(CinemaLight.rooms(near, seats)[1])
		end)
		it("turns with the screen", function()
			-- facing +X: its side walls run along x
			local side = { screen(0, 0, 1, 0) }
			local box = CinemaLight.rooms(side, { seat(12, 0, 0, -1, 0) }, {
				wall(4, 30, "x"),
				wall(12, 30, "x"),
			})[1]
			expect(box.right).toBe(30)
			expect(box.left).toBe(-20 - pad.side)
		end)
	end)

	describe("the cinemas we ship", function()
		it("the starter: the whole auditorium is the room, the lobby and both lines are not", function()
			local plan = planOf(BuildCatalog.starter)
			local boxes = CinemaLight.rooms(plan.screens, plan.seats, plan.walls)
			expect(#plan.screens).toBe(1)
			for x = 17, 46 do -- between the wine walls (cells 16 and 47)
				for z = 18, 29 do -- up to the screen
					expect(roomOfCell(plan, boxes, x, z)).toBe(1)
				end
				for z = 0, 16 do -- the lobby, its lines end in row 16
					expect(roomOfCell(plan, boxes, x, z)).toBe(0)
				end
			end
			for z = 18, 29 do -- the land outside its walls
				expect(roomOfCell(plan, boxes, 15, z)).toBe(0)
				expect(roomOfCell(plan, boxes, 48, z)).toBe(0)
			end
		end)
		it("the showcase: four rooms wall to wall, none in the lobby or the corridor", function()
			local plan = planOf(ShowcaseCinema.layout)
			local boxes = CinemaLight.rooms(plan.screens, plan.seats, plan.walls)
			expect(#plan.screens).toBe(4)
			local function whole(room: number, x0: number, x1: number, z0: number, z1: number)
				for x = x0, x1 do
					for z = z0, z1 do
						if roomOfCell(plan, boxes, x, z) ~= room then
							error(`cell {x},{z}: room {roomOfCell(plan, boxes, x, z)}, not {room}`)
						end
					end
				end
			end
			whole(1, 0, 30, 33, 61) -- the Red Room, stairs and all
			whole(2, 32, 63, 33, 61) -- the VIP Lounge
			whole(3, 1, 14, 1, 31) -- the Love Room
			whole(4, 50, 62, 1, 31) -- the Blue Room
			whole(0, 16, 48, 0, 31) -- the lobby and the corridor
			expect(boxes[1].top).toBe(1) -- its balcony
		end)
		it("the film's light reaches the last row, and the balcony, of every room", function()
			local least = math.huge
			for _, entries in { BuildCatalog.starter :: { Entry }, ShowcaseCinema.layout :: { Entry } } do
				local plan = planOf(entries)
				local boxes = CinemaLight.rooms(plan.screens, plan.seats, plan.walls)
				for index, box in boxes do
					local range = CinemaLight.filmRange(box)
					least = math.min(least, range)
					for _, seat in plan.seats do
						local s, a = CinemaLight.toScreen(plan.screens[index], seat.x, seat.z)
						if CinemaLight.inside(box, s, a) then
							local up = (seat.level - plan.screens[index].level)
								* BuildCatalog.settings.levelHeight
							expect(math.sqrt(a * a + up * up) < range * 0.8).toBe(true)
						end
					end
				end
			end
			expect(near(least, 34)).toBe(true) -- the starter, as tuned in Studio
		end)
		it("no light past what Roblox allows, none shorter than the starter's", function()
			local light = CinemaLight.SCREEN_LIGHT
			local function rangeOf(front: number): number
				return CinemaLight.filmRange({ left = -32, right = 32, back = -3, front = front, top = 0 })
			end
			expect(light.most).toBe(60)
			expect(rangeOf(114)).toBe(60)
			expect(rangeOf(13)).toBe(34)
			expect(rangeOf(30) > rangeOf(25)).toBe(true)
		end)
		it("in both, the ceiling is over a camera 13 studs behind you, wherever you stand", function()
			for _, entries in { BuildCatalog.starter :: { Entry }, ShowcaseCinema.layout :: { Entry } } do
				local plan = planOf(entries)
				for _, box in CinemaLight.rooms(plan.screens, plan.seats, plan.walls) do
					local cover = CinemaLight.cover(box)
					for _, s in { box.left, 0, box.right } do
						for _, a in { 0, box.front } do
							for turn = 0, 7 do
								local angle = turn * math.pi / 4
								local cs, ca = s + 13 * math.cos(angle), a + 13 * math.sin(angle)
								expect(CinemaLight.under(cover, cs, ca, 5, false)).toBe(true)
							end
						end
					end
				end
			end
		end)
	end)

	describe("in the room or not", function()
		local box = { left = -24, right = 24, back = -3, front = 30, top = 0 }
		it("inside, edges included", function()
			expect(CinemaLight.inside(box, 0, 10)).toBe(true)
			expect(CinemaLight.inside(box, -24, -3)).toBe(true)
			expect(CinemaLight.inside(box, 24, 30)).toBe(true)
		end)
		it("outside", function()
			expect(CinemaLight.inside(box, 25, 10)).toBe(false)
			expect(CinemaLight.inside(box, 0, -4)).toBe(false)
			expect(CinemaLight.inside(box, 0, 31)).toBe(false)
		end)
		it("a few studs past it, or short of it", function()
			expect(CinemaLight.inside(box, 25, 10, 1)).toBe(true)
			expect(CinemaLight.inside(box, 25.5, 10, 1)).toBe(false)
			expect(CinemaLight.inside(box, 23, 10, -2)).toBe(false)
			expect(CinemaLight.inside(box, 22, 10, -2)).toBe(true)
		end)
	end)

	describe("the camera under the ceiling", function()
		local box = { left = -24, right = 24, back = -3, front = 30, top = 0 }
		local cover = CinemaLight.cover(box)
		it("the ceiling covers the room and COVER studs round it", function()
			local past = CinemaLight.COVER
			expect(cover).toEqual({
				left = -24 - past,
				right = 24 + past,
				back = -3 - past,
				front = 30 + past,
				top = 0,
			})
		end)
		it("in the room, or just outside it behind a player in the back row", function()
			expect(CinemaLight.under(cover, 0, 10, 5, false)).toBe(true)
			expect(CinemaLight.under(cover, 0, 30 + 13, 5, false)).toBe(true)
			expect(CinemaLight.under(cover, 24 + 13, 10, 5, false)).toBe(true)
		end)
		it("not over it, nor far outside it", function()
			expect(CinemaLight.under(cover, 0, 10, -1, false)).toBe(false)
			expect(CinemaLight.under(cover, 0, 10, 0, true)).toBe(false)
			expect(CinemaLight.under(cover, 0, 30 + CinemaLight.COVER + 1, 5, true)).toBe(false)
			expect(CinemaLight.under(cover, -24 - CinemaLight.COVER - 1, 10, 5, true)).toBe(false)
		end)
		it("near an edge the lights stay down, but don't start to", function()
			local between = (CinemaLight.UNDER.start + CinemaLight.UNDER.stay) / 2
			expect(CinemaLight.under(cover, 0, 10, between, true)).toBe(true)
			expect(CinemaLight.under(cover, 0, 10, between, false)).toBe(false)
			local edge = 30 + CinemaLight.COVER - between
			expect(CinemaLight.under(cover, 0, edge, 5, true)).toBe(true)
			expect(CinemaLight.under(cover, 0, edge, 5, false)).toBe(false)
		end)
	end)

	describe("when the lights go down", function()
		it("the film is on, you're in its room under its ceiling, and not building", function()
			expect(CinemaLight.wantsDown(evening, true, true, true, false)).toBe(true)
		end)
		it("not between films, outside the room, looking from over it, or in build mode", function()
			expect(CinemaLight.wantsDown(evening, false, true, true, false)).toBe(false)
			expect(CinemaLight.wantsDown(evening, true, false, true, false)).toBe(false)
			expect(CinemaLight.wantsDown(evening, true, true, false, false)).toBe(false)
			expect(CinemaLight.wantsDown(evening, true, true, true, true)).toBe(false)
		end)
		it("never with the classic look", function()
			expect(CinemaLight.wantsDown(classic, true, true, true, false)).toBe(false)
		end)
	end)

	describe("the ceiling fits the building rules", function()
		it("its skirts hang over everyone's heads", function()
			expect(CinemaLight.CEILING.skirtDownTo > BuildGrid.HEAD_ROOM).toBe(true)
		end)
		it("it is dark", function()
			expect(sum(CinemaLight.CEILING.color) < 120).toBe(true)
		end)
	end)

	describe("wired in", function()
		it("the island takes its light from the active look", function()
			local source = fs.readFile("src/server/Systems/IslandGreybox.luau")
			expect(string.find(source, "CinemaLight.active()", 1, true) ~= nil).toBe(true)
			expect(string.find(source, "ClockTime = 14.5", 1, true)).toBeNil()
		end)
		it("the island turns the place's DepthOfField off, for phones (docs/17)", function()
			local source = fs.readFile("src/server/Systems/IslandGreybox.luau")
			local found = string.find(source, 'IsA%("DepthOfFieldEffect"%) then%s+effect%.Enabled = false')
			expect(found ~= nil).toBe(true)
		end)
		it("the client starts the lights-down controller", function()
			local source = fs.readFile("src/client/Main.client.luau")
			expect(string.find(source, `WaitForChild("CinemaLightController")`, 1, true) ~= nil).toBe(true)
		end)
		it("the projectors' beams go down with the lights", function()
			local source = fs.readFile("src/client/Controllers/ProjectorController.luau")
			local call = "CinemaLight.beam(CinemaLightController.lightsDown())"
			expect(string.find(source, call, 1, true) ~= nil).toBe(true)
		end)
	end)
end
