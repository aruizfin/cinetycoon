--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local CinemaLight = require("../src/shared/Logic/CinemaLight")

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
	end)

	describe("when the lights go down", function()
		it("the film is on, the camera is in its room and the player isn't building", function()
			expect(CinemaLight.wantsDown(evening, true, true, false)).toBe(true)
		end)
		it("not between films, not outside the room, not in build mode", function()
			expect(CinemaLight.wantsDown(evening, false, true, false)).toBe(false)
			expect(CinemaLight.wantsDown(evening, true, false, false)).toBe(false)
			expect(CinemaLight.wantsDown(evening, true, true, true)).toBe(false)
		end)
		it("never with the classic look", function()
			expect(CinemaLight.wantsDown(classic, true, true, false)).toBe(false)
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
		it("the client starts the lights-down controller", function()
			local source = fs.readFile("src/client/Main.client.luau")
			expect(string.find(source, `WaitForChild("CinemaLightController")`, 1, true) ~= nil).toBe(true)
		end)
	end)
end
