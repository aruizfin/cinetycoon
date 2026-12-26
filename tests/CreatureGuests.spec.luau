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

	describe("who walks in for each rarity (D-094, D-096)", function()
		it("two Rares and two Epics, and the stars as they were", function()
			for _, line in
				{
					'Rare = { "OcchioOcchioTarsio", "BuBuOpossum" }',
					'Epic = { "MahMahVolpe", "HopHopScoiattolo" }',
					'Legendary = { "CiakCiakPellicano", "MuahMuahStellina", "GluGluTricheco" }',
					'Mythic = { "GoldenPellicano", "DiamondStellina" }',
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
			local distance = tonumber(string.match(tag, "MaxDistance = (%d+)"))
			assert(distance, "the tag has no MaxDistance")
			expect(distance <= 80).toBe(true)
			expect(at(tag, "species.displayName") < at(tag, "string.upper(rarity)")).toBe(true)
			expect(has(tag, "tag.Name = RARITY_TAG")).toBe(true)
			-- The order bubble moves over a tag of that name.
			expect(has(npcs, 'local RARITY_TAG = "RarityTag"')).toBe(true)
			expect(has(fs.readFile("src/client/Controllers/SnackBubbleController.luau"), '"RarityTag"')).toBe(
				true
			)
		end)

		it("takes the tag off when they sit, so a full room is no wall of names", function()
			local sit = functionIn(npcs, "local function sit(")
			expect(
				at(sit, "if not npc.star and Creatures.isCreature(npc.model) then") < at(sit, "removeNameTag")
			).toBe(true)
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
