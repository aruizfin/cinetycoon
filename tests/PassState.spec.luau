--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")
local IconAtlas = require("../src/shared/Logic/IconAtlas")
local PassState = require("../src/shared/Logic/PassState")

type Def = PassState.Def

local function pass(key: string, id: number, cashMultiplier: number?): Def
	return {
		key = key,
		id = id,
		name = key,
		pitch = "A test pass.",
		icon = "coin",
		price = 99,
		cashMultiplier = cashMultiplier,
	}
end

-- Config uses Roblox types (Color3), so load only its Passes table from
-- its text: plain strings and numbers.
local function configPasses(): { Def }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "\nlocal Passes: [^\n]*= (%b{})")
	assert(block, "Config's Passes table not found")
	local load = luau.load(`return {block}`)
	return load() :: { Def }
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("has", function()
		it("starts with no passes", function()
			local state = PassState.new()
			expect(PassState.has(state, "DoubleCash")).toBe(false)
		end)
		it("counts a pass Roblox says the player owns", function()
			local state = PassState.new()
			PassState.check(state, "DoubleCash", true, true)
			expect(PassState.has(state, "DoubleCash")).toBe(true)
			expect(PassState.has(state, "StarPaint")).toBe(false)
		end)
		it("counts a purchase this session even before Roblox's check sees it", function()
			local state = PassState.new()
			PassState.check(state, "DoubleCash", true, false)
			PassState.bought(state, "DoubleCash")
			expect(PassState.has(state, "DoubleCash")).toBe(true)
			-- A lagging check that still says no keeps the purchase.
			PassState.check(state, "DoubleCash", true, false)
			expect(PassState.has(state, "DoubleCash")).toBe(true)
		end)
	end)

	describe("check", function()
		it("reports a change only when the answer changes what the player has", function()
			local state = PassState.new()
			expect(PassState.check(state, "DoubleCash", true, true)).toBe(true)
			expect(PassState.check(state, "DoubleCash", true, true)).toBe(false)
			expect(PassState.check(state, "DoubleCash", true, false)).toBe(true)
			expect(PassState.has(state, "DoubleCash")).toBe(false)
		end)
		it("takes a pass away when Roblox stops saying owned (a free trial ended)", function()
			local state = PassState.new()
			PassState.check(state, "DoubleCash", true, true)
			PassState.check(state, "DoubleCash", true, false)
			expect(PassState.has(state, "DoubleCash")).toBe(false)
		end)
		it("never grants or takes a pass on a failed check", function()
			local state = PassState.new()
			expect(PassState.check(state, "DoubleCash", false, "HTTP 500")).toBe(false)
			expect(PassState.has(state, "DoubleCash")).toBe(false)
			PassState.check(state, "DoubleCash", true, true)
			expect(PassState.check(state, "DoubleCash", false, "timeout")).toBe(false)
			expect(PassState.has(state, "DoubleCash")).toBe(true)
		end)
		it("ignores an answer that is not true or false", function()
			local state = PassState.new()
			for _, junk in { 1, "true", {}, nil :: any } do
				expect(PassState.check(state, "DoubleCash", true, junk)).toBe(false)
			end
			expect(PassState.has(state, "DoubleCash")).toBe(false)
		end)
	end)

	describe("bought", function()
		it("reports a change only the first time", function()
			local state = PassState.new()
			expect(PassState.bought(state, "DoubleCash")).toBe(true)
			expect(PassState.bought(state, "DoubleCash")).toBe(false)
		end)
		it("changes nothing for a pass the player already owned", function()
			local state = PassState.new()
			PassState.check(state, "DoubleCash", true, true)
			expect(PassState.bought(state, "DoubleCash")).toBe(false)
		end)
	end)

	describe("force", function()
		it("switches a pass on or off over what Roblox says, then back", function()
			local state = PassState.new()
			PassState.check(state, "DoubleCash", true, true)
			expect(PassState.force(state, "DoubleCash", false)).toBe(true)
			expect(PassState.has(state, "DoubleCash")).toBe(false)
			expect(PassState.force(state, "DoubleCash", true)).toBe(true)
			expect(PassState.has(state, "DoubleCash")).toBe(true)
			expect(PassState.force(state, "DoubleCash", nil)).toBe(false)
			expect(PassState.has(state, "DoubleCash")).toBe(true)
			PassState.check(state, "DoubleCash", true, false)
			expect(PassState.has(state, "DoubleCash")).toBe(false)
		end)
		it("works on a placeholder pass, so Studio can test one before it exists", function()
			local state = PassState.new()
			expect(PassState.force(state, "StarPaint", true)).toBe(true)
			expect(PassState.has(state, "StarPaint")).toBe(true)
		end)
	end)

	describe("cashMultiplier", function()
		local defs = { pass("DoubleCash", 0, 2), pass("StarPaint", 0) }

		it("is 1 without passes", function()
			expect(PassState.cashMultiplier(defs, PassState.new())).toBe(1)
		end)
		it("is the pass's multiplier while the player has it", function()
			local state = PassState.new()
			PassState.force(state, "DoubleCash", true)
			expect(PassState.cashMultiplier(defs, state)).toBe(2)
		end)
		it("ignores passes that pay nothing extra", function()
			local state = PassState.new()
			PassState.force(state, "StarPaint", true)
			expect(PassState.cashMultiplier(defs, state)).toBe(1)
		end)
		it("multiplies passes together", function()
			local both = { pass("DoubleCash", 0, 2), pass("TripleTest", 0, 3) }
			local state = PassState.new()
			PassState.force(state, "DoubleCash", true)
			PassState.force(state, "TripleTest", true)
			expect(PassState.cashMultiplier(both, state)).toBe(6)
		end)
	end)

	describe("cashKnown (offline earnings wait for it, D-078)", function()
		it("is known at once while the cash passes are placeholders", function()
			local defs = { pass("DoubleCash", 0, 2), pass("StarPaint", 0) }
			expect(PassState.cashKnown(defs, PassState.new())).toBe(true)
		end)
		it("waits for Roblox's answer on a cash pass that is on Roblox, yes or no", function()
			local defs = { pass("DoubleCash", 1234, 2), pass("StarPaint", 5678) }
			local state = PassState.new()
			expect(PassState.cashKnown(defs, state)).toBe(false)
			PassState.check(state, "DoubleCash", false, "timeout") -- a failed check answers nothing
			expect(PassState.cashKnown(defs, state)).toBe(false)
			PassState.check(state, "DoubleCash", true, false) -- "doesn't own it" is an answer
			expect(PassState.cashKnown(defs, state)).toBe(true) -- Star Paint pays no cash: not waited for
		end)
		it("takes a purchase or a test's switch as the answer", function()
			local defs = { pass("DoubleCash", 1234, 2) }
			local bought = PassState.new()
			PassState.bought(bought, "DoubleCash")
			expect(PassState.cashKnown(defs, bought)).toBe(true)
			local forced = PassState.new()
			PassState.force(forced, "DoubleCash", false)
			expect(PassState.cashKnown(defs, forced)).toBe(true)
		end)
	end)

	describe("lookups", function()
		local defs = { pass("DoubleCash", 1234, 2), pass("StarPaint", 0) }

		it("treats id 0 as a placeholder", function()
			expect(PassState.isPlaceholder(defs[1])).toBe(false)
			expect(PassState.isPlaceholder(defs[2])).toBe(true)
		end)
		it("finds a pass by its Roblox id, never a placeholder or junk", function()
			expect((PassState.byId(defs, 1234) :: Def).key).toBe("DoubleCash")
			expect(PassState.byId(defs, 0)).toBeNil()
			expect(PassState.byId(defs, 99)).toBeNil()
			expect(PassState.byId(defs, "1234")).toBeNil()
			expect(PassState.byId(defs, -1234)).toBeNil()
		end)
		it("finds a pass by its key, whatever the capitals", function()
			expect((PassState.byKey(defs, "doublecash") :: Def).key).toBe("DoubleCash")
			expect((PassState.byKey(defs, "STARPAINT") :: Def).key).toBe("StarPaint")
			expect(PassState.byKey(defs, "Sandbox")).toBeNil()
		end)
		it("names the Player attribute for a pass", function()
			expect(PassState.attribute("DoubleCash")).toBe("Pass_DoubleCash")
		end)
	end)

	describe("problem", function()
		it("accepts a good list, placeholders sharing id 0", function()
			expect(PassState.problem({ pass("DoubleCash", 0, 2), pass("StarPaint", 0) })).toBeNil()
			expect(PassState.problem({ pass("DoubleCash", 11, 2), pass("StarPaint", 12) })).toBeNil()
		end)
		it("refuses keys that are not letters", function()
			expect(PassState.problem({ pass("Double Cash", 0) })).toBeTruthy()
			expect(PassState.problem({ pass("", 0) })).toBeTruthy()
			expect(PassState.problem({ pass("Pass2", 0) })).toBeTruthy()
		end)
		it("refuses a key used twice", function()
			expect(PassState.problem({ pass("DoubleCash", 0), pass("DoubleCash", 0) })).toBeTruthy()
		end)
		it("refuses a real id used twice", function()
			expect(PassState.problem({ pass("DoubleCash", 7), pass("StarPaint", 7) })).toBeTruthy()
		end)
		it("refuses ids that are not whole numbers of 0 or more", function()
			expect(PassState.problem({ pass("DoubleCash", -1) })).toBeTruthy()
			expect(PassState.problem({ pass("DoubleCash", 1.5) })).toBeTruthy()
			expect(PassState.problem({ pass("DoubleCash", 0 / 0) })).toBeTruthy()
		end)
		it("refuses a cash multiplier of 1 or less", function()
			expect(PassState.problem({ pass("DoubleCash", 0, 1) })).toBeTruthy()
			expect(PassState.problem({ pass("DoubleCash", 0, 0.5) })).toBeTruthy()
			expect(PassState.problem({ pass("DoubleCash", 0, 0 / 0) })).toBeTruthy()
		end)
	end)

	describe("the game's passes (Config.Passes)", function()
		local defs = configPasses()

		it("pass the server's start-up check", function()
			expect(PassState.problem(defs)).toBeNil()
		end)
		it("sell 2x Cash, doubling every sale", function()
			local double = PassState.byKey(defs, "DoubleCash") :: Def
			expect(double ~= nil).toBe(true)
			expect(double.cashMultiplier).toBe(2)
		end)
		it("draw their cards from icons the atlas has", function()
			for _, def in defs do
				expect(IconAtlas.CELLS[def.icon] ~= nil).toBe(true)
				if def.badge then
					expect(IconAtlas.CELLS[def.badge] ~= nil).toBe(true)
				end
			end
		end)
		it("have a whole Robux price and short card words", function()
			for _, def in defs do
				expect(def.price >= 1 and def.price % 1 == 0).toBe(true)
				expect(#def.name > 0 and #def.name <= 14).toBe(true)
				expect(#def.pitch > 0 and #def.pitch <= 60).toBe(true)
				if def.mark then
					expect(#def.mark <= 3).toBe(true)
				end
			end
		end)
	end)
end
