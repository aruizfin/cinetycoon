--!strict
local TestKit = require("./TestKit")
local Audience = require("../src/shared/Logic/Audience")

local SKINS, COLORS = 5, 8 -- Config.GuestOutfits: 5 skin tones, 8 clothing colours

local function look(height: number, width: number): Audience.Look
	return { skin = 1, shirt = 1, pants = 1, height = height, width = width }
end

local function byName(parts: { Audience.Part }): { [string]: Audience.Part }
	local found: { [string]: Audience.Part } = {}
	for _, part in parts do
		found[part.name] = part
	end
	return found
end

local function bottom(part: Audience.Part): number
	return part.y - part.sy / 2
end

local function top(part: Audience.Part): number
	return part.y + part.sy / 2
end

-- The middle of a block's top or bottom end, turned with it (y, z).
local function topEnd(part: Audience.Part): (number, number)
	local half = part.sy / 2
	return part.y + half * math.cos(part.pitch), part.z + half * math.sin(part.pitch)
end

local function bottomEnd(part: Audience.Part): (number, number)
	local half = part.sy / 2
	return part.y - half * math.cos(part.pitch), part.z - half * math.sin(part.pitch)
end

-- How far the point (y, z) is from a block's middle line, end to end (side view).
local function offAxis(part: Audience.Part, y: number, z: number): number
	local y1, z1 = topEnd(part)
	local y2, z2 = bottomEnd(part)
	local dy, dz = y2 - y1, z2 - z1
	local along = math.clamp(((y - y1) * dy + (z - z1) * dz) / (dy * dy + dz * dz), 0, 1)
	return math.sqrt((y - (y1 + along * dy)) ^ 2 + (z - (z1 + along * dz)) ^ 2)
end

local ARMS = { "LeftUpperArm", "RightUpperArm", "LeftForearm", "RightForearm" }

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("lookFor: a guest's colours and size", function()
		it("is the same every time for the same guest", function()
			for _, id in { 1, 2, 77, 12345, -1, -40 } do
				expect(Audience.lookFor(id, SKINS, COLORS)).toEqual(Audience.lookFor(id, SKINS, COLORS))
			end
		end)
		it("picks from the lists and keeps the scales in the avatars' range", function()
			for id = -50, 400 do
				local l = Audience.lookFor(id, SKINS, COLORS)
				expect(l.skin >= 1 and l.skin <= SKINS and l.skin % 1 == 0).toBe(true)
				expect(l.shirt >= 1 and l.shirt <= COLORS and l.shirt % 1 == 0).toBe(true)
				expect(l.pants >= 1 and l.pants <= COLORS and l.pants % 1 == 0).toBe(true)
				expect(l.height >= Audience.HEIGHT_MIN and l.height <= Audience.HEIGHT_MAX).toBe(true)
				expect(l.width >= Audience.WIDTH_MIN and l.width <= Audience.WIDTH_MAX).toBe(true)
			end
		end)
		it("gives guests one after another different looks, using every colour", function()
			local skins, shirts, pants = {}, {}, {}
			local sameAsNext = 0
			local tall, short = 0, 0
			for id = 1, 400 do
				local l = Audience.lookFor(id, SKINS, COLORS)
				local nextLook = Audience.lookFor(id + 1, SKINS, COLORS)
				skins[l.skin] = (skins[l.skin] or 0) + 1
				shirts[l.shirt] = (shirts[l.shirt] or 0) + 1
				pants[l.pants] = (pants[l.pants] or 0) + 1
				if l.skin == nextLook.skin and l.shirt == nextLook.shirt and l.pants == nextLook.pants then
					sameAsNext += 1
				end
				local middle = (Audience.HEIGHT_MIN + Audience.HEIGHT_MAX) / 2
				if l.height > middle then
					tall += 1
				else
					short += 1
				end
			end
			for index = 1, SKINS do
				expect((skins[index] or 0) > 400 / SKINS / 2).toBe(true) -- each tone at least half its share
			end
			for index = 1, COLORS do
				expect((shirts[index] or 0) > 400 / COLORS / 2).toBe(true)
				expect((pants[index] or 0) > 400 / COLORS / 2).toBe(true)
			end
			expect(sameAsNext < 10).toBe(true) -- 1 in 320 by chance: about 1 of 400
			expect(tall > 120 and short > 120).toBe(true)
		end)
		it("gives index 0 when a list is empty (the caller's own default)", function()
			local l = Audience.lookFor(9, 0, 0)
			expect(l.skin).toBe(0)
			expect(l.shirt).toBe(0)
			expect(l.pants).toBe(0)
		end)
	end)

	describe("figureParts: a seated figure", function()
		it("is 9 plain parts: head, torso, upper arms, forearms, thighs, shins and feet", function()
			local parts = Audience.figureParts(look(1, 1))
			expect(#parts).toBe(9)
			local named = byName(parts)
			for _, name in { "Head", "Torso", "Thighs", "Shins", "Feet", table.unpack(ARMS) } do
				expect(named[name] ~= nil).toBe(true)
			end
			expect(named.Head.shape).toBe("Cylinder")
			for _, part in parts do
				if part.name ~= "Head" then
					expect(part.shape).toBe("Block")
				end
			end
		end)
		it(
			"wears the guest's colours: skin on the head and arms, shirt on the torso, trousers on the legs",
			function()
				local named = byName(Audience.figureParts(look(1, 1)))
				expect(named.Head.paint).toBe("skin")
				for _, name in ARMS do
					expect(named[name].paint).toBe("skin")
				end
				expect(named.Torso.paint).toBe("shirt")
				expect(named.Thighs.paint).toBe("pants")
				expect(named.Shins.paint).toBe("pants")
				expect(named.Feet.paint).toBe("pants")
			end
		)
		it("only the head wears the face", function()
			for _, part in Audience.figureParts(look(1, 1)) do
				expect(part.face).toBe(part.name == "Head")
			end
		end)
		it("sits on the cushion at every size: thighs just over it, never in it", function()
			local cushion = -Audience.SIT_HEIGHT -- the cushion's top, from the root
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 }, { 0.92, 1 }, { 1.05, 0.9 } } do
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				local gap = bottom(named.Thighs) - cushion
				expect(gap >= 0 and gap <= 0.25).toBe(true)
			end
		end)
		it(
			"stacks like a person: head on the torso, arms from the shoulders, thighs from the hips",
			function()
				local named = byName(Audience.figureParts(look(1, 1)))
				expect(math.abs(bottom(named.Head) - top(named.Torso)) < 1e-9).toBe(true)
				expect(math.abs(named.Thighs.y - bottom(named.Torso)) < 1e-9).toBe(true) -- the hips
				expect(named.Thighs.z < 0 and named.Shins.z < named.Thighs.z).toBe(true) -- forward, toward the screen
				expect(bottom(named.Shins) < bottom(named.Thighs)).toBe(true) -- hanging down
				-- Standing up, that's a 5.2-stud guest: hips to knees and knees to
				-- soles 1 each, torso 2, head 1.2.
				local hipToKnee = -named.Shins.z
				local kneeToSole = named.Thighs.y - bottom(named.Shins)
				local standing = hipToKnee + kneeToSole + named.Torso.sy + named.Head.sy
				expect(math.abs(standing - 5.2) < 1e-9).toBe(true)
			end
		)
		it("hangs the upper arms from the shoulders and the forearms from the elbows", function()
			for _, size in { { 0.92, 0.9 }, { 1.05, 1 } } do
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				for _, side in { "Left", "Right" } do
					local upper, fore = named[side .. "UpperArm"], named[side .. "Forearm"]
					expect(upper.pitch).toBe(0) -- straight down
					expect(math.abs(top(upper) - top(named.Torso)) < 1e-9).toBe(true) -- level with the shoulders
					local elbowY, elbowZ = bottomEnd(upper)
					local jointY, jointZ = topEnd(fore)
					expect(math.abs(jointY - elbowY) < 1e-9 and math.abs(jointZ - elbowZ) < 1e-9).toBe(true)
					expect(fore.x).toBe(upper.x)
					-- Reaching forward and down, not up, not flat.
					expect(fore.pitch > 0 and fore.pitch < math.pi / 2).toBe(true)
					local endY, endZ = bottomEnd(fore)
					expect(endY < elbowY and endZ < elbowZ).toBe(true)
				end
			end
		end)
		it("rests the hands where a sitting guest's are, beside the thighs, never in them", function()
			-- The PR 57 Studio test: a sitting guest's hand is 0.57 in front of
			-- their root and 0.63 below it.
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 } } do
				local h = size[1]
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				for _, name in { "LeftForearm", "RightForearm" } do
					local fore = named[name]
					expect(offAxis(fore, -0.63 * h, -0.57 * h) < 0.15).toBe(true)
					expect(math.abs(fore.x) - fore.sx / 2 >= named.Thighs.sx / 2 - 1e-9).toBe(true)
					local endY = bottomEnd(fore)
					expect(endY - fore.sz / 2 > -Audience.SIT_HEIGHT).toBe(true) -- over the cushion
				end
			end
		end)
		it("puts the feet in front of the shins, soles level with theirs", function()
			for _, size in { { 0.92, 0.9 }, { 1.05, 1 } } do
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				expect(math.abs(bottom(named.Feet) - bottom(named.Shins)) < 1e-9).toBe(true)
				expect(named.Feet.z < named.Shins.z).toBe(true)
				expect(named.Feet.z + named.Feet.sz / 2 > named.Shins.z - named.Shins.sz / 2).toBe(true) -- joined
				expect(named.Feet.sx).toBe(named.Shins.sx)
			end
		end)
		it("fits a seat: no wider than the 4 studs between two seats' middles", function()
			for _, width in { 0.9, 1 } do
				for _, part in Audience.figureParts(look(1, width)) do
					expect(math.abs(part.x) + part.sx / 2 <= 2 + 1e-9).toBe(true)
				end
			end
		end)
		it("grows with height and width, but keeps the head's size", function()
			local small = byName(Audience.figureParts(look(0.92, 0.9)))
			local big = byName(Audience.figureParts(look(1.05, 1)))
			expect(small.Torso.sy < big.Torso.sy and small.Torso.sx < big.Torso.sx).toBe(true)
			expect(small.Shins.sy < big.Shins.sy).toBe(true)
			expect(small.RightForearm.sy < big.RightForearm.sy).toBe(true)
			expect(small.Head.sy).toBe(big.Head.sy)
			expect(small.Head.sx).toBe(big.Head.sx)
		end)
	end)

	describe("snackSpots: what a figure holds", function()
		it("the first item in the right hand, the second in the left, in front of the hands", function()
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 } } do
				local l = look(size[1], size[2])
				local spots = Audience.snackSpots(l)
				expect(#spots).toBe(2)
				expect(spots[1].x > 0).toBe(true) -- x is the guest's right
				expect(spots[2].x).toBe(-spots[1].x)
				expect(spots[2].y).toBe(spots[1].y)
				expect(spots[2].z).toBe(spots[1].z)
				local fore = byName(Audience.figureParts(l)).RightForearm
				expect(spots[1].x).toBe(fore.x)
				expect(spots[1].pitch).toBe(fore.pitch) -- turned with the hand
				-- In the forearm's own frame (as GuestNpcs' attachSnacks holds it
				-- from the hand): 0.45 out in front, past the hand's middle.
				local elbowY, elbowZ = topEnd(fore)
				local dy, dz = spots[1].y - elbowY, spots[1].z - elbowZ
				local a = fore.pitch
				local along = -dy * math.cos(a) - dz * math.sin(a)
				local ahead = dy * math.sin(a) - dz * math.cos(a)
				expect(math.abs(ahead - 0.45) < 1e-9).toBe(true)
				expect(along > 0.3 + fore.sy / 2 and along <= 0.3 + fore.sy).toBe(true)
			end
		end)
	end)

	describe("plan: who shows as a figure", function()
		local function drawnOf(ids: { number }): (number) -> boolean
			local set: { [number]: boolean } = {}
			for _, id in ids do
				set[id] = true
			end
			return function(guest: number): boolean
				return set[guest] == true
			end
		end
		it("gives every sitting guest with no person drawn a figure on their seat", function()
			local plan = Audience.plan({ ["5:1"] = 10, ["5:2"] = 11, ["7:1"] = 12 }, drawnOf({ 11 }), {})
			expect(plan.show).toEqual({ { seat = "5:1", guest = 10 }, { seat = "7:1", guest = 12 } })
			expect(plan.hide).toEqual({})
		end)
		it("changes nothing while the same guests sit there", function()
			local plan = Audience.plan(
				{ ["5:1"] = 10, ["7:1"] = 12 },
				drawnOf({}),
				{ ["5:1"] = 10, ["7:1"] = 12 }
			)
			expect(plan).toEqual({ show = {}, hide = {} })
		end)
		it("takes a figure away when its film ends or its seat goes", function()
			local plan = Audience.plan(
				{ ["7:1"] = 12 },
				drawnOf({}),
				{ ["5:1"] = 10, ["7:1"] = 12, ["9:3"] = 4 }
			)
			expect(plan.hide).toEqual({ "5:1", "9:3" })
			expect(plan.show).toEqual({})
		end)
		it("swaps the figure when someone else sits on that seat", function()
			local plan = Audience.plan({ ["5:1"] = 20 }, drawnOf({}), { ["5:1"] = 10 })
			expect(plan.hide).toEqual({ "5:1" })
			expect(plan.show).toEqual({ { seat = "5:1", guest = 20 } })
		end)
		it("never doubles a guest whose own person is drawn: theirs shows", function()
			local plan = Audience.plan({ ["5:1"] = 10 }, drawnOf({ 10 }), { ["5:1"] = 10 })
			expect(plan.hide).toEqual({ "5:1" })
			expect(plan.show).toEqual({})
		end)
		it("shows nobody in an empty cinema", function()
			expect(Audience.plan({}, drawnOf({}), {})).toEqual({ show = {}, hide = {} })
		end)
	end)

	describe("figureName and personOf: which person a figure stands for", function()
		it("names a figure Seated<id> and finds its person Guest<id>", function()
			for _, id in { 1, 42, 9999, -3 } do
				local name = Audience.figureName(id)
				expect(name).toBe(`Seated{id}`)
				expect(Audience.personOf(name)).toBe(`Guest{id}`)
			end
		end)
		it("finds no person for anything that is not a figure", function()
			for _, name in { "Guest12", "Seated", "Seated12x", "seated12", "Trash_3:1", "" } do
				expect(Audience.personOf(name)).toBeNil()
			end
		end)
	end)
end
