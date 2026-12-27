--!strict
-- Star guests wait outside until their owner can see them (D-103,
-- Logic/StarWait): out of build mode, one big banner at a time, and never
-- longer than two minutes, but for the headliner on his first visit.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local StarWait = require("../src/shared/Logic/StarWait")

-- The game's own Config, as the game loads it: it makes Color3 values, and may
-- ask for a module next to it.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = {
		Color3 = (roblox :: any).Color3,
		script = { Parent = setmetatable({}, {
			__index = function(_, name)
				return name
			end,
		}) },
		require = function(name: string): any
			return luau.load(fs.readFile(`src/shared/{name}.luau`))() -- a copy of its own
		end,
	},
})()
local RULES: StarWait.Rules = Config.StarWait

local LEGENDARY: StarWait.Star = { rarity = "Legendary" }
local MYTHIC: StarWait.Star = { rarity = "Mythic" }
local PATIENT: StarWait.Star = { rarity = "Legendary", species = "CiakCiakPellicano", patient = true }

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local add, nextStar, setFree, banner = StarWait.add, StarWait.next, StarWait.setFree, StarWait.banner

	-- An owner who has been watching the street for a while.
	local function watching(): StarWait.State
		local state = StarWait.new()
		setFree(state, true, 0)
		return state
	end

	describe("a star at the door (D-103)", function()
		it("comes in at once when its owner can see the street", function()
			local state = watching()
			add(state, LEGENDARY, 500)
			expect(StarWait.outside(state)).toBe("Legendary")
			expect(nextStar(state, RULES, 500)).toBe(LEGENDARY)
			expect(StarWait.outside(state)).toBeNil()
			expect(nextStar(state, RULES, 1000)).toBeNil()
		end)

		it("waits while they build, and comes in soon after they close it", function()
			local state = watching()
			setFree(state, false, 100)
			add(state, LEGENDARY, 110)
			expect(nextStar(state, RULES, 150)).toBeNil()
			setFree(state, true, 160)
			expect(nextStar(state, RULES, 160 + RULES.settleSeconds - 0.1)).toBeNil()
			expect(nextStar(state, RULES, 160 + RULES.settleSeconds)).toBe(LEGENDARY)
		end)

		it("starts that short wait over when they open it again, not when they say the same twice", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, LEGENDARY, 0)
			setFree(state, true, 10)
			setFree(state, true, 11) -- the same again
			setFree(state, false, 12)
			setFree(state, true, 20)
			setFree(state, true, 22)
			expect(nextStar(state, RULES, 20 + RULES.settleSeconds - 0.1)).toBeNil()
			expect(nextStar(state, RULES, 20 + RULES.settleSeconds)).toBe(LEGENDARY)
		end)

		it("waits no longer than the most, so who builds for an hour misses none", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, LEGENDARY, 10)
			expect(nextStar(state, RULES, 10 + RULES.maxSeconds - 0.1)).toBeNil()
			expect(nextStar(state, RULES, 10 + RULES.maxSeconds)).toBe(LEGENDARY)
		end)

		it("waits for a screen that is still loading", function()
			local state = StarWait.new()
			add(state, LEGENDARY, 0)
			expect(nextStar(state, RULES, 5)).toBeNil()
			setFree(state, true, 6)
			expect(nextStar(state, RULES, 6 + RULES.settleSeconds)).toBe(LEGENDARY)
			-- One that never says a word gets every star late, the patient one too.
			for _, star in { LEGENDARY, PATIENT } do
				local silent = StarWait.new()
				add(silent, star, 0)
				expect(nextStar(silent, RULES, RULES.maxSeconds - 0.1)).toBeNil()
				expect(nextStar(silent, RULES, RULES.maxSeconds)).toBe(star)
			end
		end)

		it("waits as long as it takes on the headliner's first visit", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, PATIENT, 0)
			expect(nextStar(state, RULES, 60 * 60)).toBeNil()
			expect(StarWait.outside(state)).toBeNil() -- his notice has words of its own
			setFree(state, true, 60 * 60)
			expect(nextStar(state, RULES, 60 * 60 + RULES.settleSeconds)).toBe(PATIENT)
		end)
	end)

	describe("one big banner at a time", function()
		it("leaves a cinema star's banner its time, from the moment it can be seen", function()
			-- Earned in build mode, where most are: the banner waits for DONE.
			local state = watching()
			setFree(state, false, 10)
			banner(state, 20)
			add(state, PATIENT, 20)
			setFree(state, true, 100)
			expect(nextStar(state, RULES, 100 + RULES.bannerSeconds - 0.1)).toBeNil()
			expect(nextStar(state, RULES, 100 + RULES.bannerSeconds)).toBe(PATIENT)
			-- Earned with build mode closed: it goes up at once.
			local other = watching()
			banner(other, 50)
			add(other, LEGENDARY, 55)
			expect(nextStar(other, RULES, 50 + RULES.bannerSeconds - 0.1)).toBeNil()
			expect(nextStar(other, RULES, 50 + RULES.bannerSeconds)).toBe(LEGENDARY)
		end)

		it("counts that time once, however often they build in between", function()
			local state = watching()
			setFree(state, false, 0)
			banner(state, 0)
			add(state, PATIENT, 0)
			setFree(state, true, 10) -- the banner goes up
			setFree(state, false, 12)
			setFree(state, true, 40)
			expect(nextStar(state, RULES, 40 + RULES.settleSeconds)).toBe(PATIENT)
		end)

		it("keeps two stars apart, the one that waits longest first", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, LEGENDARY, 1)
			add(state, MYTHIC, 2)
			expect(StarWait.outside(state)).toBe("Legendary")
			setFree(state, true, 10)
			local first = 10 + RULES.settleSeconds
			expect(nextStar(state, RULES, first)).toBe(LEGENDARY)
			expect(StarWait.outside(state)).toBe("Mythic")
			expect(nextStar(state, RULES, first + RULES.bannerSeconds - 0.1)).toBeNil()
			expect(nextStar(state, RULES, first + RULES.bannerSeconds)).toBe(MYTHIC)
		end)

		it("doesn't let a patient star hold up the one behind it", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, PATIENT, 0)
			add(state, LEGENDARY, 100)
			expect(StarWait.outside(state)).toBe("Legendary")
			expect(nextStar(state, RULES, 100 + RULES.maxSeconds)).toBe(LEGENDARY)
			setFree(state, true, 300)
			expect(nextStar(state, RULES, 300 + RULES.settleSeconds)).toBe(PATIENT)
		end)

		it("forgets who waited when a test starts over", function()
			local state = watching()
			setFree(state, false, 0)
			add(state, PATIENT, 0)
			add(state, LEGENDARY, 0)
			StarWait.clear(state)
			setFree(state, true, 10)
			expect(StarWait.outside(state)).toBeNil()
			expect(nextStar(state, RULES, 1000)).toBeNil()
		end)
	end)

	describe("Config.StarWait and the notice", function()
		it("gives each banner longer than it is up, and keeps the most to two minutes", function()
			local toasts = fs.readFile("src/client/Controllers/ToastController.luau")
			local seconds = tonumber(string.match(toasts, "local BANNER_SECONDS = ([%d%.]+)"))
			assert(seconds, "no BANNER_SECONDS")
			expect(RULES.bannerSeconds >= 2 * seconds).toBe(true)
			expect(RULES.settleSeconds > 0 and RULES.settleSeconds < RULES.bannerSeconds).toBe(true)
			expect(RULES.maxSeconds > RULES.bannerSeconds and RULES.maxSeconds <= 120).toBe(true)
		end)

		it("tells a builder which star waits, and names the button that lets it in", function()
			expect(StarWait.notice("Legendary")).toBe("LEGENDARY guest outside! Press DONE to let them in.")
			for _, tier in Config.RarityTiers do
				if tier.announce then
					expect(#StarWait.notice(tier.id) <= 53).toBe(true) -- one line on an iPhone 7
				end
			end
			-- Build mode's own button, by its name on the screen.
			local build = fs.readFile("src/client/Controllers/BuildController.luau")
			expect(string.find(build, 'text = "DONE"', 1, true) ~= nil).toBe(true)
		end)
	end)
end
