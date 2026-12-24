--!strict
local TestKit = require("./TestKit")
local SettingsRules = require("../src/shared/Logic/SettingsRules")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("rules", function()
		it("has a rule with a default the server accepts for every row of the panel", function()
			for _, key in SettingsRules.ORDER do
				local rule = SettingsRules.RULES[key]
				expect(rule ~= nil).toBe(true)
				expect(SettingsRules.check(key, rule.default)).toBe(rule.default)
			end
		end)
		it(
			"defaults to the game as it is: full sound and music, full effects, other cinemas shown",
			function()
				expect(SettingsRules.value({}, "sounds")).toBe(10)
				expect(SettingsRules.value({}, "music")).toBe(10)
				expect(SettingsRules.value({}, "effects")).toBe("full")
				expect(SettingsRules.value({}, "otherCinemas")).toBe("show")
			end
		)
		it("shows MUSIC right under SOUNDS (D-063)", function()
			expect(SettingsRules.ORDER).toEqual({ "sounds", "music", "effects", "otherCinemas" })
		end)
		it("names the attribute the server mirrors a setting onto", function()
			expect(SettingsRules.attribute("sounds")).toBe("Setting_sounds")
		end)
	end)

	describe("check", function()
		it("takes a volume in whole steps from 0 to 10", function()
			for level = 0, 10 do
				expect(SettingsRules.check("sounds", level)).toBe(level)
				expect(SettingsRules.check("music", level)).toBe(level)
			end
		end)
		it("refuses volumes off the steps or out of range", function()
			for _, bad in { -1, 11, 2.5, 0 / 0, math.huge, -math.huge, 1e300 } do
				expect(SettingsRules.check("sounds", bad)).toBeNil()
				expect(SettingsRules.check("music", bad)).toBeNil()
			end
		end)
		it("saves -0 as 0", function()
			local value = SettingsRules.check("sounds", -0)
			expect(value).toBe(0)
			expect(1 / (value :: number)).toBe(math.huge)
		end)
		it("refuses a volume sent as text, and a choice sent as a number", function()
			expect(SettingsRules.check("sounds", "5")).toBeNil()
			expect(SettingsRules.check("music", "off")).toBeNil()
			expect(SettingsRules.check("effects", 1)).toBeNil()
			expect(SettingsRules.check("otherCinemas", true)).toBeNil()
		end)
		it("takes only a choice's own options, spelt exactly", function()
			expect(SettingsRules.check("effects", "low")).toBe("low")
			expect(SettingsRules.check("effects", "full")).toBe("full")
			expect(SettingsRules.check("otherCinemas", "hide")).toBe("hide")
			expect(SettingsRules.check("effects", "LOW")).toBeNil()
			expect(SettingsRules.check("effects", "hide")).toBeNil()
			expect(SettingsRules.check("otherCinemas", "")).toBeNil()
		end)
		it("refuses keys it does not know (and keys that are not text)", function()
			expect(SettingsRules.check("cash", 10)).toBeNil()
			expect(SettingsRules.check("voice", 5)).toBeNil()
			expect(SettingsRules.check("__index", "full")).toBeNil()
			expect(SettingsRules.check(1, "full")).toBeNil()
			expect(SettingsRules.check(nil, nil)).toBeNil()
		end)
	end)

	describe("clean", function()
		it("keeps every allowed setting", function()
			local saved = { sounds = 3, music = 0, effects = "low", otherCinemas = "hide" }
			expect(SettingsRules.clean(saved)).toEqual(saved)
		end)
		it("reads a save from before MUSIC with music at its default: no save version needed", function()
			local before = SettingsRules.clean({ sounds = 6, effects = "low", otherCinemas = "show" })
			expect(before.music).toBeNil()
			expect(SettingsRules.value(before, "music")).toBe(10)
			expect(SettingsRules.value(before, "sounds")).toBe(6)
		end)
		it("drops junk: unknown keys, wrong types and values out of range", function()
			local cleaned = SettingsRules.clean({
				sounds = 99,
				effects = "low",
				otherCinemas = 1,
				cash = 1000000,
				[1] = "full",
			})
			expect(cleaned).toEqual({ effects = "low" })
		end)
		it("gives an empty table for a missing or broken settings field", function()
			expect(SettingsRules.clean(nil)).toEqual({})
			expect(SettingsRules.clean("full")).toEqual({})
		end)
		it("returns a new table, so the save never shares one with the rules", function()
			local saved = { sounds = 4 }
			local cleaned = SettingsRules.clean(saved)
			cleaned.sounds = 9
			expect(saved.sounds).toBe(4)
		end)
	end)

	describe("value", function()
		it("reads a saved setting, and the default where the save has none or junk", function()
			local saved = { sounds = 0, effects = "medium" }
			expect(SettingsRules.value(saved, "sounds")).toBe(0)
			expect(SettingsRules.value(saved, "effects")).toBe("full")
			expect(SettingsRules.value(nil, "otherCinemas")).toBe("show")
		end)
		it("fails loudly for a key it does not know", function()
			local ok = pcall(SettingsRules.value, {}, "voice")
			expect(ok).toBe(false)
		end)
	end)

	describe("volume", function()
		it("turns a level into a loudness factor, 1 being the game's own mix", function()
			expect(SettingsRules.volume(10)).toBe(1)
			expect(SettingsRules.volume(0)).toBe(0)
			expect(SettingsRules.volume(5)).toBe(0.5)
		end)
		it("treats anything that is not a level as the game's own mix", function()
			expect(SettingsRules.volume(nil)).toBe(1)
			expect(SettingsRules.volume(12)).toBe(1)
			expect(SettingsRules.volume("loud")).toBe(1)
		end)
	end)
end
