--!strict
-- The Rares and the Epics in the game (D-094, D-096): creatures that are no stars.
-- How the server walks them in, tags them and seats them (GuestNpcs), what
-- each client makes of them (CreatureController, AudienceController,
-- ServiceFxController), and that a star still gets everything it got. These
-- scripts need Roblox, so this reads their text; the rules they lean on have
-- tests of their own (Logic/CreatureSpec, CreaturePose, Audience, PayoutText).
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local Tarsio = require("../src/shared/Creatures/OcchioOcchioTarsio")
local Opossum = require("../src/shared/Creatures/BuBuOpossum")
local Volpe = require("../src/shared/Creatures/MahMahVolpe")
local Scoiattolo = require("../src/shared/Creatures/HopHopScoiattolo")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")
local Tricheco = require("../src/shared/Creatures/GluGluTricheco")
local Golden = require("../src/shared/Creatures/GoldenPellicano")
local Diamond = require("../src/shared/Creatures/DiamondStellina")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local npcs = fs.readFile("src/server/Systems/GuestNpcs.luau")
	local creatures = fs.readFile("src/shared/Creatures/init.luau")
	local controller = fs.readFile("src/client/Controllers/CreatureController.luau")

	-- The text of a function, from its first line to its `end`.
	local function functionIn(source: string, first: string): string
		local start = string.find(source, first, 1, true)
		assert(start, `no "{first}"`)
		local finish = string.find(source, "\nend\n", start, true)
		assert(finish, `"{first}" never ends`)
		return string.sub(source, start, finish)
	end
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	-- Where `text` starts in `source`; an error if it isn't there.
	local function at(source: string, text: string): number
		local found = string.find(source, text, 1, true)
		assert(found, `no "{text}"`)
		return found
	end

	-- GuestNpcs' own numbers: `local NAME = 40` and `local NAME = Vector2.new(6, 1.3)`.
	local function number(name: string): number
		return assert(tonumber(string.match(npcs, `local {name} = ([%d%.]+)`)), name)
	end
	local function pair(name: string): (number, number)
		local x, y = string.match(npcs, `local {name} = Vector2%.new%(([%d%.]+), ([%d%.]+)%)`)
		return assert(tonumber(x), name), assert(tonumber(y), name)
	end

	describe("who walks in for each rarity (D-094, D-096)", function()
		it("two Rares and two Epics, and the stars in the order a new save meets them (D-103)", function()
			for _, line in
				{
					'Rare = { "OcchioOcchioTarsio", "BuBuOpossum" }',
					'Epic = { "MahMahVolpe", "HopHopScoiattolo" }',
					'Legendary = { "GluGluTricheco", "MuahMuahStellina", "CiakCiakPellicano" }',
					'Mythic = { "DiamondStellina", "GoldenPellicano" }',
				}
			do
				expect(has(creatures, line)).toBe(true)
			end
		end)

		it("each one's sheet says the rarity it comes at", function()
			for _, sheet in { Tarsio, Opossum } do
				expect(sheet.rarity).toBe("Rare")
			end
			for _, sheet in { Volpe, Scoiattolo } do
				expect(sheet.rarity).toBe("Epic")
			end
		end)

		it("grow with their rarity: a Rare is smaller than an Epic, an Epic than a Legendary", function()
			local function tall(sheet: any): number
				local low, high = CreatureSpec.height(sheet)
				return high - low
			end
			for _, epic in { Volpe, Scoiattolo } :: { any } do
				for _, rare in { Tarsio, Opossum } do
					expect(tall(rare) < tall(epic)).toBe(true)
				end
				for _, star in { Pellicano, Stellina, Tricheco } do
					expect(tall(epic) < tall(star)).toBe(true)
				end
			end
		end)
	end)

	describe("no star treatment (GuestNpcs)", function()
		local decorate = functionIn(npcs, "local function decorate(")
		local tag = functionIn(npcs, "local function addNameTag(")

		it("gives them a small name tag instead of the outline, the light and the big label", function()
			local out = at(decorate, "if creature and not isStar(rarity) then")
			expect(out < at(decorate, 'Instance.new("Highlight")')).toBe(true)
			expect(out < at(decorate, 'Instance.new("PointLight")')).toBe(true)
			local branch = string.sub(decorate, out, at(decorate, 'Instance.new("Highlight")'))
			expect(at(branch, "addNameTag(model, rarity, color)") < at(branch, "return")).toBe(true)
		end)

		it("shows the tag from near, never through walls, with their name over their rarity", function()
			expect(has(tag, "AlwaysOnTop")).toBe(false)
			expect(number("NAME_TAG_MAX_DISTANCE") <= 40).toBe(true)
			expect(at(tag, "species.displayName") < at(tag, "string.upper(rarity)")).toBe(true)
			expect(has(tag, "overHead(RARITY_TAG, NAME_TAG_STUDS, NAME_TAG_MAX_PIXELS,")).toBe(true)
			-- The order bubble moves over a tag of that name.
			expect(has(npcs, 'local RARITY_TAG = "RarityTag"')).toBe(true)
			expect(has(fs.readFile("src/client/Controllers/SnackBubbleController.luau"), '"RarityTag"')).toBe(
				true
			)
		end)

		it("sizes the tag and the angry face in studs, so they shrink with distance", function()
			-- Round 5 playtest, finding 3: 170 x 36 px at any distance lay over
			-- each other in the line, and over build mode.
			local overHead = functionIn(npcs, "local function overHead(")
			expect(has(overHead, "billboard.Size = UDim2.fromScale(studs.X, studs.Y)")).toBe(true)
			expect(has(overHead, "limit.MaxSize = pixels")).toBe(true)
			local grumpy = functionIn(npcs, "local function showGrumpy(")
			expect(has(grumpy, 'overHead("Grumpy",')).toBe(true)
			-- Over a creature's name, not on it (PR #109).
			expect(has(grumpy, "NAME_TAG_UP + (NAME_TAG_STUDS.Y + GRUMPY_STUDS) / 2")).toBe(true)
			-- As wide a letter as on the staff's tags ("SNACK WORKER Lv 10").
			local wide, high = pair("NAME_TAG_STUDS")
			expect(wide <= 6 and high <= 1.5).toBe(true)
			-- Up close it is never bigger than it was.
			wide, high = pair("NAME_TAG_MAX_PIXELS")
			expect(wide <= 170 and high <= 36).toBe(true)
		end)

		it("keeps the order bubble right over that tag, by studs, and over a star's by pixels", function()
			local place = functionIn(
				fs.readFile("src/client/Controllers/SnackBubbleController.luau"),
				"local function place("
			)
			local studs = at(place, "tag.Size.Y.Scale > 0")
			expect(studs < at(place, "tag.StudsOffset.Y + tag.Size.Y.Scale / 2")).toBe(true)
			-- A star's: half the label and a gap, twice (the gui is centred).
			-- Read off the label, so the two can't drift apart.
			local pixels = at(place, 'elseif tag and tag:IsA("BillboardGui") then')
			expect(studs < pixels).toBe(true)
			expect(pixels < at(place, "local clear = tag.Size.Y.Offset + 2 * STAR_TAG_GAP")).toBe(true)
			expect(has(place, "UDim2.new(width, 0, ICON_STUDS, clear)")).toBe(true)
			expect(has(place, "tag.StudsOffset.Y + ICON_STUDS / 2")).toBe(true)
		end)

		it("takes the tag off when they sit, so a full room is no wall of names", function()
			local sit = functionIn(npcs, "local function sit(")
			expect(
				at(sit, "if not npc.star and Creatures.isCreature(npc.model) then") < at(sit, "removeNameTag")
			).toBe(true)
		end)
	end)

	-- The gold line of a star that sat behind the Star Wall ran over its photos
	-- (Studio, 2026-12-28).
	describe("a star's outline (GuestNpcs)", function()
		it("ends at whatever stands in front of the star, for every one of them", function()
			local decorate = functionIn(npcs, "local function decorate(")
			local made = at(decorate, 'local highlight = Instance.new("Highlight")')
			local behind = at(decorate, "\n\thighlight.DepthMode = Enum.HighlightDepthMode.Occluded\n")
			-- Not only for the one that is washed in gold.
			expect(made < behind).toBe(true)
			expect(behind < at(decorate, "if creature and typeof(tint)")).toBe(true)
		end)
	end)

	-- Andres's playtest, 2026-12-27: "I don't know why I can't see his name,
	-- but he seems like una foca." A star's label only said LEGENDARY.
	describe("a star's label (GuestNpcs)", function()
		local label = functionIn(npcs, "local function addStarLabel(")

		it("says who it is over how rare it is", function()
			local decorate = functionIn(npcs, "local function decorate(")
			expect(has(decorate, "addStarLabel(model, head, rarity, color)")).toBe(true)
			local name = at(
				label,
				"\t\ttagLine(billboard, species.displayName, Color3.new(1, 1, 1), 0, STAR_TAG_NAME)"
			)
			-- A placeholder avatar has no species: LEGENDARY alone, no error.
			expect(at(label, "\tif species then\n") < name).toBe(true)
			local tier = at(
				label,
				"\n\tlocal tier = tagLine(billboard, string.upper(rarity), color, STAR_TAG_NAME, STAR_TAG_RARITY)"
			)
			expect(name < tier).toBe(true)
			expect(tier < at(label, 'if rarity == "Mythic" then')).toBe(true)
			expect(has(label, "gradient.Color = RAINBOW")).toBe(true)
		end)

		it("reads from the street: in front of everything, as big at any distance", function()
			expect(has(label, "billboard.AlwaysOnTop = true")).toBe(true)
			expect(has(label, "UDim2.fromOffset(STAR_TAG_PIXELS.X, STAR_TAG_PIXELS.Y)")).toBe(true)
			expect(number("STAR_TAG_MAX_DISTANCE") >= 150).toBe(true)
			-- A third of the smallest phone's width (667 px) at most, and
			-- wider than a Rare's tag ever gets.
			local wide, high = pair("STAR_TAG_PIXELS")
			local rare = pair("NAME_TAG_MAX_PIXELS")
			expect(wide <= 222 and wide > rare).toBe(true)
			-- LEGENDARY still ends 20 px under the label's middle: the name
			-- went on top of it, not down over the star's face.
			local bottom = (7 / 9 - 0.5) * high
			expect(has(npcs, "local STAR_TAG_RARITY = 7 / 9")).toBe(true)
			expect(math.abs(bottom - 20) < 0.01).toBe(true)
		end)

		it("fits every star's name", function()
			-- "Muah Muah Stellina", the widest, is 218 of the label's 220 px at
			-- full height in Studio. A longer name would come out smaller.
			for _, sheet in { Pellicano, Stellina, Tricheco, Golden, Diamond } :: { any } do
				expect(#sheet.displayName > 0 and #sheet.displayName <= 19).toBe(true)
			end
		end)

		it("keeps an angry star's face over it, by pixels", function()
			local grumpy = functionIn(npcs, "local function showGrumpy(")
			local star = at(grumpy, "if npc.star then")
			expect(at(grumpy, 'overHead("Grumpy",') < star).toBe(true)
			expect(star < at(grumpy, "UDim2.new(GRUMPY_STUDS, 0, GRUMPY_STUDS, clear)")).toBe(true)
			expect(has(grumpy, "local clear = STAR_TAG_PIXELS.Y")).toBe(true)
			-- By its bottom edge: up close the face is smaller than its room.
			expect(has(grumpy, "frame.AnchorPoint = Vector2.new(0.5, 1)")).toBe(true)
			expect(has(grumpy, "frame.Position = UDim2.new(0.5, 0, 1, -clear)")).toBe(true)
		end)
	end)

	describe("their moments (GuestNpcs)", function()
		it("play their arrival in the door and walk on; a star's plays on the street", function()
			local spawnNpc = functionIn(npcs, "local function spawnNpc(")
			local gag = at(spawnNpc, "Creatures.playArrival(model)")
			expect(at(spawnNpc, "walkStreet(npc, street, 2, function()") < gag).toBe(true)
			expect(at(spawnNpc, "if not avatar and not npc.star then") < gag).toBe(true)
			-- They don't stop for it: the next thing is their place in the line.
			local rest = string.sub(spawnNpc, gag)
			expect(at(rest, "refresh(entry.owner)") < 200).toBe(true)
			expect(has(string.sub(rest, 1, at(rest, "refresh(entry.owner)")), "task.wait")).toBe(false)
		end)

		it("play the served one at the counter with their paws empty, like a star", function()
			-- tests/Stellina.spec.luau checks its order: gag, wait, snacks, seat.
			local play = functionIn(creatures, "function Creatures.playArrival(")
			expect(has(play, ".arrival")).toBe(true)
			local moment = functionIn(npcs, "local function starMoment(")
			expect(has(moment, "Creatures.playServed(npc.model)")).toBe(true)
			expect(has(moment, "isStar(")).toBe(false) -- for every creature
		end)
	end)

	describe("their seat (D-055, D-094)", function()
		it("stay themselves when they make room: no figure in plain clothes takes their place", function()
			local seatAs = functionIn(npcs, "seatAsFigure = function(")
			local creature = at(seatAs, "if Creatures.isCreature(model) then")
			expect(creature < at(seatAs, "buildFigure(")).toBe(true)
			local branch = string.sub(seatAs, creature, at(seatAs, "buildFigure("))
			expect(at(branch, "settle(model, npc.guestId)") < at(branch, "return")).toBe(true)
			expect(at(branch, "entry.npcs[npc.guestId] = nil") < at(branch, "return")).toBe(true) -- out of the cap
			expect(has(branch, "destroyNpc")).toBe(false) -- and the model stays
		end)

		it("sit as themselves when they were never drawn on the way", function()
			local sync = functionIn(npcs, "syncSeated = function(")
			expect(
				at(sync, "buildSeatedCreature(species, show.guest, seat, items)") < at(sync, "buildFigure(")
			).toBe(true)
			local sale = functionIn(npcs, "local function onSale(")
			expect(
				at(sale, "if isStar(sale.guest.rarity) then")
					< at(sale, "entry.creatures[sale.guest.id] = species")
			).toBe(true)
			-- Forgotten with their ticket, so the list never grows.
			expect(has(sync, "entry.creatures[guestId] = nil")).toBe(true)
		end)

		it("cost no Humanoid once they sit for good", function()
			local settle = functionIn(npcs, "local function settle(")
			expect(has(settle, "Audience.figureName(guestId)")).toBe(true)
			expect(has(settle, "humanoid:Destroy()")).toBe(true)
			local build = functionIn(npcs, "local function buildSeatedCreature(")
			expect(at(build, "root.Anchored = true") < at(build, "settle(model, guestId)")).toBe(true) -- it never falls
			-- Each client reads "seated" off the anchored root.
			expect(has(controller, "root.Anchored")).toBe(true)
		end)

		it("sit at their own height, drawn or not, and move with their seat", function()
			local seatedRoot = functionIn(npcs, "local function seatedRoot(")
			expect(has(seatedRoot, 'model:GetAttribute("SitHeight")')).toBe(true)
			expect(has(npcs, "model:PivotTo(seatedRoot(seat, model))")).toBe(true)
			expect(has(npcs, "figure.model:PivotTo(seatedRoot(seat, figure.model))")).toBe(true)
		end)

		it("are left out of the crowd's gestures, which need a person's body", function()
			local audience = fs.readFile("src/client/Controllers/AudienceController.luau")
			expect(has(audience, 'local CREATURE_TAG = "Creature"')).toBe(true)
			expect(has(audience, "not CollectionService:HasTag(child, CREATURE_TAG)")).toBe(true)
			expect(has(creatures, 'Creatures.TAG = "Creature"')).toBe(true)
		end)

		it("never swap places in a line with a guest who looks different", function()
			local look = functionIn(npcs, "local function lookOf(")
			expect(has(look, "guest.rarity")).toBe(true)
			expect(has(look, "guest.species")).toBe(true)
		end)
	end)

	describe("their snacks (GuestNpcs and each client)", function()
		it("tells each client how many they carry, and leans each one for the arm to straighten", function()
			local hold = functionIn(npcs, "local function holdSnacks(")
			expect(has(hold, "CreatureSpec.carried(habits, items)")).toBe(true)
			expect(has(hold, "model:SetAttribute(CARRYING, #carried)")).toBe(true)
			expect(has(hold, "raised:Inverse()")).toBe(true)
			expect(has(npcs, 'local CARRYING = "Carrying"')).toBe(true)
			expect(has(controller, 'GetAttribute("Carrying")')).toBe(true)
			expect(has(controller, 'GetAttributeChangedSignal("Carrying")')).toBe(true)
			-- Gone with the snacks when they leave.
			expect(has(functionIn(npcs, "local function leave("), "npc.model:SetAttribute(CARRYING, nil)")).toBe(
				true
			)
		end)
	end)

	describe("their sales and their volume (each client)", function()
		it("keeps the fanfare for a star; they get the gold text and a few coins", function()
			local fx = fs.readFile("src/client/Controllers/ServiceFxController.luau")
			local onFx = functionIn(fx, "local function onServiceFx(")
			local star = at(onFx, "if star then")
			expect(star < at(onFx, "Config.ServiceSounds.legendary")).toBe(true)
			expect(has(onFx, "event.multiplier >= STAR_MULTIPLIER")).toBe(true)
			expect(has(onFx, "PayoutText.coins(event.multiplier)")).toBe(true)
			expect(has(fx, "if tier.announce then")).toBe(true) -- what a star is comes from the tiers
		end)

		it("are quieter than a star, and heard and read from less far", function()
			local tiers = string.match(controller, "local PRESENCE[^=]*= (%b{})")
			local star = string.match(controller, "local STAR_PRESENCE[^=]*= (%b{})")
			assert(tiers and star, "no presence")
			local function number(block: string, field: string): number
				local value = tonumber(string.match(block, `{field} = ([%d%.]+)`))
				assert(value, `no {field}`)
				return value
			end
			local rare, epic = string.match(tiers, "Rare = (%b{})"), string.match(tiers, "Epic = (%b{})")
			assert(rare and epic, "no Rare or Epic")
			for _, field in { "volume", "heard", "word" } do
				expect(number(rare, field) < number(epic, field)).toBe(true)
				expect(number(epic, field) < number(star, field)).toBe(true)
			end
		end)
	end)
end
