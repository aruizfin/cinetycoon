--!strict
-- The moment to catch of each creature (D-103, Logic/PhotoMoments): the times
-- are those of the moves (Logic/CreaturePose), the moves those of the species
-- sheets, and every species has one.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")

local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")
-- As Creatures/init.luau has them.
local SHEETS: { CreatureSpec.Species } = {
	require("../src/shared/Creatures/BuBuOpossum"),
	Pellicano,
	CreatureSpec.variant(Stellina, require("../src/shared/Creatures/DiamondStellina")),
	require("../src/shared/Creatures/GluGluTricheco"),
	CreatureSpec.variant(Pellicano, require("../src/shared/Creatures/GoldenPellicano")),
	require("../src/shared/Creatures/HopHopScoiattolo"),
	require("../src/shared/Creatures/MahMahVolpe"),
	Stellina,
	require("../src/shared/Creatures/OcchioOcchioTarsio"),
}
local STARS = { Legendary = true, Mythic = true }
local LONGEST = 53 -- letters that fit one line on an iPhone 7

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the moment to catch (D-103)", function()
		local sheets: { [string]: CreatureSpec.Species } = {}
		for _, species in SHEETS do
			sheets[species.id] = species
		end

		it("is there for every species, and for nothing else", function()
			local count = 0
			for _, name in fs.readDir("src/shared/Creatures") do
				if name ~= "init.luau" then
					count += 1
					expect(PhotoMoments.of((string.gsub(name, "%.luau$", ""))) ~= nil).toBe(true)
				end
			end
			expect(count).toBe(#SHEETS)
			for id in PhotoMoments.all() do
				count -= 1
				expect(sheets[id] ~= nil).toBe(true)
			end
			expect(count).toBe(0)
			expect(PhotoMoments.of(nil)).toBeNil()
			expect(PhotoMoments.of("Nobody")).toBeNil()
		end)

		it("is in one of its own moves, for as long as the move takes", function()
			for id, moment in PhotoMoments.all() do
				local gags = CreatureSpec.gagsOf(sheets[id])
				expect(moment.action).toBe(
					if STARS[sheets[id].rarity] and moment.action == gags.arrival.action
						then gags.arrival.action
						else gags.served.action
				)
				expect(moment.seconds).toBe(CreaturePose.actionSeconds(moment.action))
				expect(moment.from >= 0 and moment.from < moment.best).toBe(true)
				expect(moment.best < moment.to and moment.to <= moment.seconds).toBe(true)
			end
		end)

		it("gives a star another move for in between, and a sentence that fits a phone", function()
			for id, moment in PhotoMoments.all() do
				if STARS[sheets[id].rarity] then
					local gags = CreatureSpec.gagsOf(sheets[id])
					local other = moment.other
					expect(other == gags.arrival.action or other == gags.served.action).toBe(true)
					expect(other ~= moment.action).toBe(true)
					expect(moment.otherSeconds).toBe(CreaturePose.actionSeconds(other))
					expect(#moment.wait > 10 and #moment.wait <= LONGEST).toBe(true)
				else
					expect(moment.other).toBeNil()
				end
			end
		end)

		it("gets harder in the order a new cinema meets its stars", function()
			local function window(id: string): number
				local moment = PhotoMoments.of(id)
				return if moment then moment.to - moment.from else 0
			end
			expect(window("GluGluTricheco") > window("MuahMuahStellina")).toBe(true)
			expect(window("MuahMuahStellina") > window("CiakCiakPellicano")).toBe(true)
			-- Never less than a third of a second: a finger can do that.
			expect(window("CiakCiakPellicano") >= 0.33).toBe(true)
		end)

		it("shows the brain freeze while the ice cap is on", function()
			local moment = PhotoMoments.of("GluGluTricheco") :: PhotoMoments.Moment
			local sheet = sheets.GluGluTricheco
			local gag = CreatureSpec.gagsOf(sheet).served
			local cap = CreatureSpec.propParts(sheet, "Freeze")
			expect(#cap > 0).toBe(true)
			local function capOn(at: number): boolean
				return not CreatureSpec.hiddenAt(sheet, gag, at)[cap[1]]
			end
			for _, at in { moment.from, moment.best, moment.to - 0.01 } do
				expect(capOn(at)).toBe(true)
			end
			expect(capOn(moment.from - 0.05)).toBe(false)
			expect(capOn(moment.to + 0.05)).toBe(false)
		end)

		it("shows the wink while the shades are down", function()
			local moment = PhotoMoments.of("MuahMuahStellina") :: PhotoMoments.Moment
			for _, at in { moment.from, moment.best, moment.to - 0.01 } do
				local _, peek = CreaturePose.starPoseCurve(at)
				expect(peek).toBe(1)
			end
		end)

		it("shows the clap from the open beak to the wings out", function()
			local moment = PhotoMoments.of("CiakCiakPellicano") :: PhotoMoments.Moment
			expect(CreaturePose.snapCurve(moment.from)).toBe(1)
			expect(moment.from < CreaturePose.SNAP_SLAM_TIME and moment.to > CreaturePose.SNAP_SLAM_TIME).toBe(
				true
			)
			-- A perfect photo shows him with his beak open, on its way down.
			local open = CreaturePose.snapCurve(moment.best)
			expect(open > 0.2 and open < 0.8).toBe(true)
			expect(moment.inARow > 1 and moment.gap > 0).toBe(true)
		end)
	end)
end
