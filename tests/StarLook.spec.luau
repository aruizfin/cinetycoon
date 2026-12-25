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
		it("a room is 15 studs tall (a 1-stud floor since D-049)", function()
			expect(room).toBe(15)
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

	describe("it leaves the guests beside it their colours", function()
		-- Playtest 2026-12-24, finding 6: seated among guests, the guests next to
		-- it and its own white head glowed pure white under a spotlight of 16.
		it("its spotlight is half as bright as it was and reaches further", function()
			expect(look.spot.brightness <= 8).toBe(true)
			expect(look.spot.range >= 2 * look.spot.height).toBe(true)
		end)
		it("its spotlight dies out before the heads of guests on the floor below", function()
			-- No shadows: the light goes through the floor. A head on the floor below
			-- is about 11 studs under this floor (a level is 16, a guest about 5 tall).
			local below = buildSetting("levelHeight") - 5
			expect(look.spot.height + below >= look.spot.range).toBe(true)
		end)
		for _, sheet in { Pellicano } do
			it(`its rim light lights {sheet.displayName}'s head but not the next seat's guest`, function()
				local _, top = CreatureSpec.height(sheet)
				local rimY = top + look.rim.above
				-- The next seat is 4 studs over; a seated guest's head about 5 up.
				local toNeighbour = math.sqrt(4 ^ 2 + (rimY - 5) ^ 2 + look.rim.behind ^ 2)
				local toOwnHead = math.sqrt(look.rim.above ^ 2 + look.rim.behind ^ 2)
				expect(look.rim.range > 2 * toOwnHead).toBe(true)
				expect(look.rim.range <= toNeighbour + 0.5).toBe(true)
			end)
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
			expect(stars.burst >= 0 and stars.burst == math.floor(stars.burst)).toBe(true) -- Emit takes a count
		end)
		it("the pillar", function()
			local pillar = look.pillar
			expect(pillar.transparency > 0 and pillar.transparency < 1).toBe(true) -- seen, but see-through
			expect(pillar.diameter > 0 and pillar.height > 0).toBe(true)
			expect(pillar.openSeconds > 0 and pillar.seconds > pillar.openSeconds).toBe(true)
			expect(pillar.closeSeconds > 0).toBe(true)
		end)
		it("colours are six hex digits", function()
			for _, hex in colorsOf(look) do
				expect(string.match(hex, "^%x%x%x%x%x%x$") ~= nil).toBe(true)
			end
		end)
	end)

	describe("its budget", function()
		it("about 70 sparkles alive as it arrives, about 20 the rest of the visit", function()
			local stars = look.sparkles
			local life = (stars.lifetime.min + stars.lifetime.max) / 2
			expect(stars.burst + stars.arrivalRate * life <= 70).toBe(true)
			expect(stars.rate * life <= 20).toBe(true)
		end)
	end)

	describe("the sparkles rise where you can see them", function()
		-- How far a part reaches from the root's upright axis: its farthest
		-- corner, turned like CFrame.Angles (as CreatureSpec.verticalExtent).
		local function reach(part: CreatureSpec.PartSpec): number
			local rotation = part.rotation or { 0, 0, 0 }
			local rx, ry, rz = math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])
			local sx, cx = math.sin(rx), math.cos(rx)
			local sy, cy = math.sin(ry), math.cos(ry)
			local sz, cz = math.sin(rz), math.cos(rz)
			-- First and third rows of Rx * Ry * Rz: the sideways and forward axes.
			local rowX = { cy * cz, -cy * sz, sy }
			local rowZ = { -cx * sy * cz + sx * sz, cx * sy * sz + sx * cz, cx * cy }
			local farthest = 0
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					for _, c in { -1, 1 } do
						local corner = { a * part.size[1] / 2, b * part.size[2] / 2, c * part.size[3] / 2 }
						local x = part.position[1]
							+ rowX[1] * corner[1]
							+ rowX[2] * corner[2]
							+ rowX[3] * corner[3]
						local z = part.position[3]
							+ rowZ[1] * corner[1]
							+ rowZ[2] * corner[2]
							+ rowZ[3] * corner[3]
						farthest = math.max(farthest, math.sqrt(x * x + z * z))
					end
				end
			end
			return farthest
		end

		-- The body they rise past: its trunk and wings. The beak, slate and
		-- tail stick out in front and behind, so some sparkles pass them.
		local BODY = {
			"Hips",
			"Spine",
			"Belly",
			"Chest",
			"LeftArm",
			"RightArm",
			"LeftHand",
			"RightHand",
			"LeftWingtip",
			"RightWingtip",
		}

		it("from a ring wider than the Pellicano's body, not inside it", function()
			local body = 0
			for _, name in BODY do
				local part = CreatureSpec.findPart(Pellicano, name)
				assert(part, `{name} not found on the Pellicano's sheet`)
				body = math.max(body, reach(part))
			end
			local inner = look.sparkles.ring / 2 * look.sparkles.partial
			expect(body > 2).toBe(true) -- the sheet as measured in the Studio test (2.56)
			expect(inner >= body).toBe(true)
			expect(look.sparkles.ring / 2 <= body + 1).toBe(true) -- and still close round it
		end)
	end)

	describe("glow (how much of its tier's own lights a creature takes)", function()
		it("is a quarter for Diamond Stellina, whose ice-blue body they washed white", function()
			expect(StarLook.glowOf("DiamondStellina")).toBe(0.25)
		end)

		it("is all of it for every other creature, and for a person", function()
			for _, id in { "CiakCiakPellicano", "GoldenPellicano", "MuahMuahStellina" } do
				expect(StarLook.glowOf(id)).toBe(1)
			end
			expect(StarLook.glowOf(nil)).toBe(1)
		end)

		it("goes from 0 to 1, for creatures the game has", function()
			local creatures = fs.readFile("src/shared/Creatures/init.luau")
			for id, glow in StarLook.GLOW do
				expect(glow >= 0 and glow <= 1).toBe(true)
				expect(string.find(creatures, `\t{id} = `, 1, true) ~= nil).toBe(true)
			end
		end)

		it("dims both of a Mythic's lights: the server's pink one and the client's gold one", function()
			local server = fs.readFile("src/server/Systems/GuestNpcs.luau")
			local pink = 'light.Brightness = 2 * StarLook.glowOf(model:GetAttribute("Species"))'
			expect(string.find(server, pink, 1, true) ~= nil).toBe(true)
			local client = fs.readFile("src/client/Controllers/CreatureController.luau")
			local gold = "glow.Brightness = 1.5 * StarLook.glowOf(rig.species.id)"
			expect(string.find(client, gold, 1, true) ~= nil).toBe(true)
		end)
	end)
end
