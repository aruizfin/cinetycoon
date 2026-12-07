--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local StarLook = require("../src/shared/Logic/StarLook")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local GoldenPellicano = require("../src/shared/Creatures/GoldenPellicano")

-- Hue (degrees) and saturation (0 to 1) of an "RRGGBB" colour, as in HSV.
local function hueSaturation(hex: string): (number, number)
	local r = (tonumber(string.sub(hex, 1, 2), 16) :: number) / 255
	local g = (tonumber(string.sub(hex, 3, 4), 16) :: number) / 255
	local b = (tonumber(string.sub(hex, 5, 6), 16) :: number) / 255
	local high, low = math.max(r, g, b), math.min(r, g, b)
	local spread = high - low
	local hue = 0
	if spread > 0 then
		if high == r then
			hue = 60 * (((g - b) / spread) % 6)
		elseif high == g then
			hue = 60 * ((b - r) / spread + 2)
		else
			hue = 60 * ((r - g) / spread + 4)
		end
	end
	return hue, if high > 0 then spread / high else 0
end

-- Gold is a strong yellow-orange; the projector's warm white is too pale.
local function isGold(hex: string): boolean
	local hue, saturation = hueSaturation(hex)
	return hue >= 30 and hue <= 60 and saturation >= 0.5
end

-- A number from BuildCatalog's settings (BuildCatalog uses Roblox types, so
-- read its text).
local function buildSetting(name: string): number
	local source = fs.readFile("src/shared/BuildCatalog.luau")
	local block = string.match(source, "local settings: Settings = (%b{})")
	assert(block, "settings not found in BuildCatalog.luau")
	local value = string.match(block, `\n%s*{name} = ([%d%.]+)`)
	assert(value, `{name} not found in BuildCatalog's settings`)
	return tonumber(value) :: number
end

-- The Legendary searchlights' colours in StarArrivalController, as hex.
local function searchlightColors(): { string }
	local source = fs.readFile("src/client/Controllers/StarArrivalController.luau")
	local legendary = string.match(source, "Legendary = (%b{})")
	assert(legendary, "the Legendary style not found in StarArrivalController.luau")
	local beams = string.match(legendary, "beamColors = (%b{})")
	assert(beams, "beamColors not found in the Legendary style")
	local colors: { string } = {}
	for r, g, b in string.gmatch(beams, "Color3%.fromRGB%((%d+),%s*(%d+),%s*(%d+)%)") do
		table.insert(
			colors,
			string.format("%02X%02X%02X", tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number)
		)
	end
	return colors
end

local function colorsOf(look: StarLook.Projector): { string }
	return {
		look.text,
		look.spot.color,
		look.rim.color,
		look.sparkles.from,
		look.sparkles.to,
		look.pillar.color,
	}
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local look = StarLook.PROJECTOR

	describe("who wears the projector light", function()
		it("the Legendary", function()
			expect(StarLook.projectorFor("Legendary")).toBe(look)
		end)
		it("nobody else: the Mythic is gold, the rest have no star look", function()
			for _, rarity in { "Common", "Rare", "Epic", "Mythic", "" } do
				expect(StarLook.projectorFor(rarity)).toBeNil()
			end
		end)
	end)

	describe("gold is the Mythic's alone (D-047)", function()
		it("the gold check knows gold", function()
			expect(isGold("FFC828")).toBe(true) -- the Mythic's gold, and the Legendary's outline
			expect(isGold("FFCD46")).toBe(true) -- the Mythic's searchlights
			expect(isGold(StarLook.WARM)).toBe(false)
		end)
		it("no light, sparkle, pillar or text of the projector light is gold", function()
			for _, hex in colorsOf(look) do
				expect(isGold(hex)).toBe(false)
			end
		end)
		it("it uses the Legendary searchlights' warm white and sky blue, and only them", function()
			local searchlights = searchlightColors()
			expect(searchlights).toEqual({ StarLook.WARM, StarLook.SKY })
			for _, hex in colorsOf(look) do
				expect(table.find(searchlights, hex) ~= nil).toBe(true)
			end
		end)
	end)

	describe("it fits in a room", function()
		local room = buildSetting("levelHeight") - buildSetting("slabThickness")
		it("a room is 14 studs tall", function()
			expect(room).toBe(14)
		end)
		it("the spotlight and the pillar stay under the ceiling", function()
			expect(look.spot.height < room).toBe(true)
			expect(look.pillar.height < room).toBe(true)
		end)
		it("the spotlight reaches the floor under it", function()
			expect(look.spot.range >= look.spot.height).toBe(true)
		end)
		for _, sheet in { Pellicano, CreatureSpec.variant(Pellicano, GoldenPellicano) } do
			if StarLook.projectorFor(sheet.rarity) then
				it(
					`the spotlight hangs over {sheet.displayName}'s head, the rim light under the ceiling`,
					function()
						local _, top = CreatureSpec.height(sheet)
						expect(look.spot.height >= top + 1).toBe(true)
						expect(top + look.rim.above < room).toBe(true)
					end
				)
			end
		end
	end)

	describe("Roblox takes every value", function()
		it("the lights", function()
			for _, light in { look.spot, look.rim } do
				expect(light.range > 0 and light.range <= 60).toBe(true) -- Light.Range stops at 60
				expect(light.brightness > 0).toBe(true)
			end
			expect(look.spot.angle > 0 and look.spot.angle <= 180).toBe(true)
		end)
		it("the sparkles", function()
			local stars = look.sparkles
			expect(stars.partial >= 0 and stars.partial <= 1).toBe(true)
			expect(stars.lifetime.min > 0 and stars.lifetime.min <= stars.lifetime.max).toBe(true)
			expect(stars.speed.min > 0 and stars.speed.min <= stars.speed.max).toBe(true)
			expect(stars.rate > 0 and stars.arrivalRate >= stars.rate).toBe(true)
			expect(stars.size > 0 and stars.ring > 0 and stars.spin >= 0).toBe(true)
		end)
		it("the pillar", function()
			local pillar = look.pillar
			for _, value in { pillar.transparency0, pillar.transparency1 } do
				expect(value >= 0 and value <= 1).toBe(true)
			end
			expect(pillar.width0 > 0 and pillar.width1 > 0 and pillar.brightness > 0).toBe(true)
			expect(pillar.openSeconds > 0 and pillar.seconds > pillar.openSeconds).toBe(true)
			expect(pillar.closeSeconds > 0).toBe(true)
		end)
		it("colours are six hex digits", function()
			for _, hex in colorsOf(look) do
				expect(string.match(hex, "^%x%x%x%x%x%x$") ~= nil).toBe(true)
			end
		end)
	end)

	describe("the sheet's budget", function()
		it("about 40 sparkles alive while the pillar is up, about 16 the rest of the visit", function()
			local stars = look.sparkles
			local life = (stars.lifetime.min + stars.lifetime.max) / 2
			expect(stars.arrivalRate * life <= 40).toBe(true)
			expect(stars.rate * life <= 16).toBe(true)
		end)
	end)
end
