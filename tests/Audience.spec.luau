--!strict
local TestKit = require("./TestKit")
local Audience = require("../src/shared/Logic/Audience")

-- Config.GuestOutfits (D-062): 5 skin tones, 9 shirts, 7 pants, 8 plain
-- clothing colours, 10 hairstyles, 9 guests in 10 with hair.
local SIZES: Audience.Sizes = {
	skins = 5,
	shirts = 9,
	pants = 7,
	colors = 8,
	hair = 10,
	hairShare = 0.9,
}

-- The same lists with a different share wearing hair.
local function withHair(share: number): Audience.Sizes
	local sizes = table.clone(SIZES)
	sizes.hairShare = share
	return sizes
end

local function look(height: number, width: number): Audience.Look
	return { skin = 1, shirt = 1, pants = 1, height = height, width = width, hair = 1 }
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

	describe("lookFor: a guest's outfit and size", function()
		it("is the same every time for the same guest", function()
			for _, id in { 1, 2, 77, 12345, -1, -40 } do
				expect(Audience.lookFor(id, SIZES)).toEqual(Audience.lookFor(id, SIZES))
			end
		end)
		it("picks from the lists and keeps the scales in the avatars' range", function()
			local function inList(index: number, count: number): boolean
				return index >= 1 and index <= count and index % 1 == 0
			end
			for id = -50, 400 do
				local l = Audience.lookFor(id, SIZES)
				expect(inList(l.skin, SIZES.skins)).toBe(true)
				expect(inList(l.shirt, SIZES.shirts)).toBe(true)
				expect(inList(l.pants, SIZES.pants)).toBe(true)
				expect(l.hair == 0 or inList(l.hair, SIZES.hair)).toBe(true)
				expect(l.height >= Audience.HEIGHT_MIN and l.height <= Audience.HEIGHT_MAX).toBe(true)
				expect(l.width >= Audience.WIDTH_MIN and l.width <= Audience.WIDTH_MAX).toBe(true)
			end
		end)
		it("gives guests one after another different looks, using every item", function()
			local counts =
				{ skin = {}, shirt = {}, pants = {}, hair = {} } :: { [string]: { [number]: number } }
			local sameAsNext = 0
			local tall, short = 0, 0
			for id = 1, 1000 do
				local l = Audience.lookFor(id, SIZES) :: any
				local nextLook = Audience.lookFor(id + 1, SIZES)
				for field, seen in counts do
					seen[l[field]] = (seen[l[field]] or 0) + 1
				end
				if l.shirt == nextLook.shirt and l.pants == nextLook.pants and l.hair == nextLook.hair then
					sameAsNext += 1
				end
				local middle = (Audience.HEIGHT_MIN + Audience.HEIGHT_MAX) / 2
				if l.height > middle then
					tall += 1
				else
					short += 1
				end
			end
			-- Each item at least half its share.
			local function everyItem(seen: { [number]: number }, count: number, share: number)
				for index = 1, count do
					expect((seen[index] or 0) > 1000 * share / count / 2).toBe(true)
				end
			end
			everyItem(counts.skin, SIZES.skins, 1)
			everyItem(counts.shirt, SIZES.shirts, 1)
			everyItem(counts.pants, SIZES.pants, 1)
			everyItem(counts.hair, SIZES.hair, SIZES.hairShare)
			expect(sameAsNext < 10).toBe(true) -- 1 in 630 by chance: about 2 of 1,000
			expect(tall > 300 and short > 300).toBe(true)
		end)
		it("leaves about hairShare of guests with hair, and the rest bald", function()
			local bald = 0
			for id = 1, 2000 do
				if Audience.lookFor(id, SIZES).hair == 0 then
					bald += 1
				end
			end
			expect(bald > 140 and bald < 260).toBe(true) -- 10% of 2,000 is 200
			for id = 1, 300 do
				expect(Audience.lookFor(id, withHair(1)).hair > 0).toBe(true)
				expect(Audience.lookFor(id, withHair(0)).hair).toBe(0)
			end
		end)
		it("keeps the rest of a guest's look whatever share wears hair", function()
			for id = 1, 50 do
				local a, b = Audience.lookFor(id, withHair(1)), Audience.lookFor(id, withHair(0))
				expect({ a.skin, a.shirt, a.pants, a.height, a.width }).toEqual({
					b.skin,
					b.shirt,
					b.pants,
					b.height,
					b.width,
				})
			end
		end)
		it("picks plain colours for the clothes when there are no shirts or pants", function()
			local sizes = table.clone(SIZES)
			sizes.shirts, sizes.pants = 0, 0
			local colors = {}
			for id = 1, 400 do
				local l = Audience.lookFor(id, sizes)
				expect(l.shirt >= 1 and l.shirt <= SIZES.colors).toBe(true)
				expect(l.pants >= 1 and l.pants <= SIZES.colors).toBe(true)
				colors[l.shirt] = true
			end
			for index = 1, SIZES.colors do
				expect(colors[index]).toBe(true)
			end
		end)
		it("gives index 0 when a list is empty (the caller's own default)", function()
			local l = Audience.lookFor(9, {
				skins = 0,
				shirts = 0,
				pants = 0,
				colors = 0,
				hair = 0,
				hairShare = 1,
			})
			expect(l.skin).toBe(0)
			expect(l.shirt).toBe(0)
			expect(l.pants).toBe(0)
			expect(l.hair).toBe(0)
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
			expect(named.Head.shape).toBe("Head") -- a round head, its face upright
			for _, part in parts do
				if part.name ~= "Head" then
					expect(part.shape).toBe("Block")
				end
			end
		end)
		it("wears the outfit's colours: shirt on the torso and upper arms, trousers on the legs", function()
			local named = byName(Audience.figureParts(look(1, 1)))
			expect(named.Head.paint).toBe("skin")
			expect(named.Torso.paint).toBe("shirt")
			expect(named.LeftUpperArm.paint).toBe("shirt")
			expect(named.RightUpperArm.paint).toBe("shirt")
			-- The forearms are the shirt's under long sleeves, else skin;
			-- the shins are skin under shorts; the feet are the shoes.
			expect(named.LeftForearm.paint).toBe("sleeves")
			expect(named.RightForearm.paint).toBe("sleeves")
			expect(named.Thighs.paint).toBe("pants")
			expect(named.Shins.paint).toBe("shins")
			expect(named.Feet.paint).toBe("shoes")
		end)
		it("only the head wears the face", function()
			for _, part in Audience.figureParts(look(1, 1), "long") do
				expect(part.face).toBe(part.name == "Head")
			end
		end)
		it("adds a shell of hair for a guest with hair, and a panel down the back for long hair", function()
			expect(#Audience.figureParts(look(1, 1), nil)).toBe(9)
			expect(#Audience.figureParts(look(1, 1), "short")).toBe(10)
			expect(#Audience.figureParts(look(1, 1), "long")).toBe(11)
			local short = byName(Audience.figureParts(look(1, 1), "short"))
			local long = byName(Audience.figureParts(look(1, 1), "long"))
			expect(short.Hair.shape).toBe("Cap") -- round, like the head
			expect(short.Hair.paint).toBe("hair")
			expect(short.HairBack).toBeNil()
			expect(long.HairBack.shape).toBe("Block")
			expect(long.HairBack.paint).toBe("hairBack")
			expect(long.Hair).toEqual(short.Hair)
		end)
		it(
			"puts the hair over the top and back of the head, the face showing, long hair down the back",
			function()
				for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 } } do
					local named = byName(Audience.figureParts(look(size[1], size[2]), "long"))
					local head, shell, back = named.Head, named.Hair, named.HairBack
					expect(shell.pitch).toBe(head.pitch) -- leaning back with the head
					expect(back.pitch).toBe(head.pitch)
					-- A part's middle in the head's own frame: up from its middle, and back.
					local function inHead(part: Audience.Part): (number, number)
						local dy, dz = part.y - head.y, part.z - head.z
						local a = head.pitch
						return dy * math.cos(a) + dz * math.sin(a), -dy * math.sin(a) + dz * math.cos(a)
					end
					local half = head.sy / 2
					local up, behind = inHead(shell)
					expect(shell.x).toBe(0)
					-- The head's round shape, a little bigger: ear to ear and across.
					expect(shell.sy).toBe(shell.sz)
					expect(shell.sx > head.sx and shell.sx - head.sx <= 0.2).toBe(true)
					expect(shell.sy > head.sy and shell.sy - head.sy <= 0.2).toBe(true)
					-- Set up and back: over the top of the head and behind its back.
					expect(up > 0 and behind > 0).toBe(true)
					expect(up + shell.sy / 2 > half).toBe(true)
					expect(behind + shell.sz / 2 > head.sz / 2).toBe(true)
					-- Seen from the side (round ends): is a point of the head's
					-- front, `y` up from its middle, under the hair?
					local radius = shell.sy / 2
					local function covered(y: number): boolean
						local z = -math.sqrt(half * half - y * y) -- the head's front, at that height
						return (y - up) ^ 2 + (z - behind) ^ 2 < radius * radius
					end
					-- The face shows from the eyebrows down; the hair covers the top of the forehead.
					for _, k in { -0.8, -0.5, 0, 0.3, 0.5 } do
						expect(covered(k * half)).toBe(false)
					end
					expect(covered(0.7 * half)).toBe(true)
					-- The panel: behind the head (never over the face), from under
					-- the shell down past the neck.
					local panelUp, panelBehind = inHead(back)
					expect(back.x).toBe(0)
					expect(panelBehind - back.sz / 2 > 0).toBe(true)
					expect(panelBehind + back.sz / 2 > head.sz / 2).toBe(true)
					expect(panelUp + back.sy / 2 < up + shell.sy / 2).toBe(true) -- never over the top
					expect(panelUp - back.sy / 2 < -half).toBe(true)
				end
			end
		)
		it("sits on the cushion at every size: thighs just over it, never in it", function()
			local cushion = -Audience.SIT_HEIGHT -- the cushion's top, from the root
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 }, { 0.92, 1 }, { 1.05, 0.9 } } do
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				local gap = bottom(named.Thighs) - cushion
				expect(gap >= 0 and gap <= 0.25).toBe(true)
			end
		end)
		it("lines up with the guests measured sitting in Studio", function()
			-- The PR 57 Studio test: 16 sitting guests' joints, in their root's
			-- frame, scaled to height and width 1 (y up, z forward negative).
			local measured = {
				elbow = { 1.54, 0.13, -0.03 },
				hand = { 1.52, -0.63, -0.57 },
				knee = { nil, -0.95, -0.91 },
				ankle = { nil, -1.88, -1.28 },
				foot = { nil, -1.98, -1.32 },
				head = { 0, 1.67, 0.19 },
			}
			local joints = Audience.joints(look(1, 1)) :: any
			for name, want in measured do
				local got = joints[name]
				if want[1] then
					expect(math.abs(got.x - want[1]) < 0.1).toBe(true)
				end
				expect(math.abs(got.y - want[2]) < 0.08).toBe(true)
				expect(math.abs(got.z - want[3]) < 0.08).toBe(true)
			end
		end)
		it("hangs every part on its joints, at every size", function()
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 } } do
				local l = look(size[1], size[2])
				local j = Audience.joints(l)
				local named = byName(Audience.figureParts(l))
				-- Whether a part's top or bottom end is on a joint (side view).
				local function on(
					part: Audience.Part,
					which: "top" | "bottom",
					point: Audience.Point
				): boolean
					local y, z
					if which == "top" then
						y, z = topEnd(part)
					else
						y, z = bottomEnd(part)
					end
					return math.abs(y - point.y) < 1e-9 and math.abs(z - point.z) < 1e-9
				end
				-- The torso stands on the hips, leaning back a little, up to the shoulders.
				expect(on(named.Torso, "bottom", j.hips)).toBe(true)
				expect(on(named.Torso, "top", { x = 0, y = j.shoulder.y, z = j.shoulder.z })).toBe(true)
				local topY = topEnd(named.Torso)
				expect(named.Torso.pitch > 0 and named.Torso.pitch < math.rad(10)).toBe(true)
				-- The head sits on the torso, leaning with it.
				expect(named.Head.y).toBe(j.head.y)
				expect(named.Head.y - named.Head.sy / 2 > topY).toBe(true)
				expect(named.Head.y - named.Head.sy / 2 - topY < 0.15).toBe(true)
				expect(named.Head.pitch).toBe(named.Torso.pitch)
				for _, side in { "Left", "Right" } do
					local sign = if side == "Right" then 1 else -1
					local upper, fore = named[side .. "UpperArm"], named[side .. "Forearm"]
					expect(upper.x).toBe(sign * j.shoulder.x)
					expect(fore.x).toBe(sign * j.elbow.x)
					expect(on(upper, "top", j.shoulder)).toBe(true)
					expect(on(upper, "bottom", j.elbow)).toBe(true)
					expect(on(fore, "top", j.elbow)).toBe(true)
					expect(offAxis(fore, j.hand.y, j.hand.z) < 1e-9).toBe(true) -- the hand on the forearm
					-- Reaching forward and down, more than the upper arm.
					expect(fore.pitch > upper.pitch and fore.pitch < math.pi / 2).toBe(true)
				end
				-- Thighs from the hips to the knees, shins from the knees to the ankles.
				expect(named.Thighs.y).toBe(j.hips.y)
				expect(
					named.Thighs.z + named.Thighs.sz / 2 > 0
						and named.Thighs.z - named.Thighs.sz / 2 < j.knee.z
				).toBe(true)
				expect(on(named.Shins, "top", j.knee)).toBe(true)
				expect(on(named.Shins, "bottom", j.ankle)).toBe(true)
				-- The feet under the ankles, joined to the shins.
				expect(named.Feet.y).toBe(j.foot.y)
				expect(named.Feet.z).toBe(j.foot.z)
				expect(math.abs(j.ankle.y - (named.Feet.y + named.Feet.sy / 2)) < 0.1).toBe(true)
				expect(named.Feet.sx).toBe(named.Shins.sx)
			end
		end)
		it("rests the hands beside the thighs, over the cushion, never in the thighs", function()
			for _, size in { { 0.92, 0.9 }, { 1, 1 }, { 1.05, 1 } } do
				local named = byName(Audience.figureParts(look(size[1], size[2])))
				for _, name in { "LeftForearm", "RightForearm" } do
					local fore = named[name]
					expect(math.abs(fore.x) - fore.sx / 2 >= named.Thighs.sx / 2 - 1e-9).toBe(true)
					local endY = bottomEnd(fore)
					expect(endY - fore.sz / 2 > -Audience.SIT_HEIGHT).toBe(true)
				end
			end
		end)
		it("fits a seat: no wider than the 4 studs between two seats' middles", function()
			for _, width in { 0.9, 1 } do
				for _, part in Audience.figureParts(look(1, width), "long") do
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
