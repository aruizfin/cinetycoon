--!strict
-- Crowd: a new cinema fills up with the tickets it sells (D-100).

local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local Crowd = require("../src/shared/Logic/Crowd")
local Rarity = require("../src/shared/Logic/Rarity")

local RULES: Crowd.Rules = {
	from = 0.4,
	fullAt = 200,
	lineFrom = 3,
	lineEach = 10,
	ordersFrom = 3,
	sureOrders = 2,
	patience = 90,
	tiersFrom = { Rare = 15, Legendary = 45 },
	hello = { guest = 3, tier = "Rare" },
}

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function near(actual: number, expected: number)
		assert(math.abs(actual - expected) < 1e-9, `expected {expected}, got {actual}`)
	end

	describe("Crowd.share", function()
		it("starts at `from` and reaches every seat at `fullAt`", function()
			near(Crowd.share(RULES, 0), 0.4)
			near(Crowd.share(RULES, 100), 0.7)
			near(Crowd.share(RULES, 200), 1)
		end)
		it("stays whole after that, whatever a save has sold", function()
			near(Crowd.share(RULES, 201), 1)
			near(Crowd.share(RULES, 5_000_000), 1)
			near(Crowd.share(RULES, math.huge), 1)
		end)
		it("never shrinks as tickets are sold", function()
			local before = 0
			for sold = 0, 250 do
				local share = Crowd.share(RULES, sold)
				expect(share >= before).toBe(true)
				before = share
			end
		end)
		it("is whole from the start with the rule switched off", function()
			local off = table.clone(RULES)
			off.fullAt = 0
			near(Crowd.share(off, 0), 1)
		end)
		it("copes with a save that counts below 0", function()
			near(Crowd.share(RULES, -5), 0.4)
		end)
	end)

	describe("Crowd.lineMax", function()
		it("grows by a place every few tickets, up to the lobby's own room", function()
			expect(Crowd.lineMax(RULES, 0, 12)).toBe(3)
			expect(Crowd.lineMax(RULES, 9, 12)).toBe(3)
			expect(Crowd.lineMax(RULES, 10, 12)).toBe(4)
			expect(Crowd.lineMax(RULES, 89, 12)).toBe(11)
			expect(Crowd.lineMax(RULES, 90, 12)).toBe(12)
			expect(Crowd.lineMax(RULES, 100_000, 12)).toBe(12)
		end)
		it("never makes a small lobby's line longer than its room", function()
			expect(Crowd.lineMax(RULES, 0, 2)).toBe(2)
			expect(Crowd.lineMax(RULES, 0, 0)).toBe(0)
		end)
	end)

	describe("Crowd.orders and surelyOrders", function()
		it("nobody orders a snack before the guide's ticket step is learned", function()
			expect(Crowd.orders(RULES, 0)).toBe(false)
			expect(Crowd.orders(RULES, 2)).toBe(false)
			expect(Crowd.orders(RULES, 3)).toBe(true)
			expect(Crowd.orders(RULES, 4000)).toBe(true)
		end)
		it("then everyone does, until the first few orders were served", function()
			expect(Crowd.surelyOrders(RULES, 0)).toBe(true)
			expect(Crowd.surelyOrders(RULES, 1)).toBe(true)
			expect(Crowd.surelyOrders(RULES, 2)).toBe(false)
		end)
	end)

	describe("Crowd.patience", function()
		it("starts at `patience` and comes down to the usual wait with a full crowd", function()
			near(Crowd.patience(RULES, 0, 30), 90)
			near(Crowd.patience(RULES, 100, 30), 60)
			near(Crowd.patience(RULES, 200, 30), 30)
			near(Crowd.patience(RULES, 100_000, 30), 30)
			near(Crowd.patience(RULES, -5, 30), 90)
		end)
		it("never makes a new cinema's guests less patient than the usual ones", function()
			near(Crowd.patience(RULES, 0, 120), 120)
		end)
		it("is the usual wait with the rule switched off", function()
			local off = table.clone(RULES)
			off.fullAt = 0
			near(Crowd.patience(off, 0, 30), 30)
		end)
	end)

	describe("Crowd.comes", function()
		it("lets a tier in from its own ticket on", function()
			expect(Crowd.comes(RULES, 14, "Rare")).toBe(false)
			expect(Crowd.comes(RULES, 15, "Rare")).toBe(true)
			expect(Crowd.comes(RULES, 15, "Legendary")).toBe(false)
			expect(Crowd.comes(RULES, 45, "Legendary")).toBe(true)
		end)
		it("lets a tier without a number in from the start", function()
			expect(Crowd.comes(RULES, 0, "Common")).toBe(true)
			expect(Crowd.comes(RULES, 0, "Epic")).toBe(true)
		end)
	end)

	describe("Crowd.sureTier", function()
		it("makes the third guest of a new cinema a small creature, and only that one", function()
			for guest = 1, 60 do
				expect(Crowd.sureTier(RULES, 0, guest)).toBe(if guest == 3 then "Rare" else nil)
			end
		end)
		it("lets it come until its ticket is sold", function()
			expect(Crowd.sureTier(RULES, 2, 3)).toBe("Rare")
			-- A session's first star starts the count again (Rarity.nextGuest):
			-- by then this cinema's third guest is long gone.
			expect(Crowd.sureTier(RULES, 3, 3)).toBe(nil)
			expect(Crowd.sureTier(RULES, 58, 3)).toBe(nil)
			expect(Crowd.sureTier(RULES, math.huge, math.huge)).toBe(nil)
		end)
	end)

	-- The rolls as the server makes them (Systems/BoxOffice, rollRarity),
	-- with the game's own tiers and luck: `sold` is the save's count at each.
	local function roll(streak: Rarity.Streak, sold: number, rng: () -> number): string
		local crowd: Crowd.Rules = GameConfig.Crowd
		local sure = Crowd.sureTier(crowd, sold, Rarity.nextGuest(streak, sold))
		local tiers = Rarity.among(GameConfig.RarityTiers :: any, function(id)
			return if sure then id == sure else Crowd.comes(crowd, sold, id)
		end)
		return Rarity.rollWithLuck(tiers, rng, GameConfig.LegendaryLuck :: any, streak, sold)
	end

	describe("A new cinema's first guests", function()
		it("are people, people, a small creature, then people again, whatever the luck", function()
			for _, luck in { 0, 0.3, 0.94, 0.999999 } do
				local streak = Rarity.newStreak()
				for guest = 1, 12 do
					-- One is always walking in while the ticket before is sold.
					local id = roll(streak, math.max(guest - 2, 0), function()
						return luck
					end)
					expect(id).toBe(if guest == 3 then "Rare" else "Common")
				end
			end
		end)
		it("bring it again to a player who left before selling to it", function()
			local streak = Rarity.newStreak()
			local function never(): number
				return 0
			end
			expect(roll(streak, 2, never)).toBe("Rare") -- two tickets sold last time: this is guest 3
			expect(roll(streak, 2, never)).toBe("Common")
			local later = Rarity.newStreak()
			expect(roll(later, 3, never)).toBe("Common") -- it bought its ticket last time
			expect(roll(later, 3, never)).toBe("Common")
		end)
		it("never bring it after the first star, when the count starts again", function()
			local streak = Rarity.newStreak()
			local rares = 0
			for sold = 0, 14 do
				rares += if roll(streak, sold, function()
						return 0
					end) == "Rare"
					then 1
					else 0
			end
			expect(rares).toBe(1)
			local met = false
			for sold = 45, 75 do
				local id = roll(streak, sold, function()
					return 0
				end)
				met = met or id == "Legendary"
				expect(id == "Rare").toBe(false) -- rolls of 0 are people unless a rule says otherwise
			end
			expect(met).toBe(true)
		end)
	end)

	-- As the server rolls who comes in a star's place while it waits outside
	-- (Systems/BoxOffice, rollOrdinary; D-103).
	describe("Whoever comes in a waiting star's place", function()
		local crowd: Crowd.Rules = GameConfig.Crowd
		local tiers: { Rarity.Tier } = GameConfig.RarityTiers :: any
		local function kinds(sold: number): { [string]: number }
			local open = Rarity.among(tiers, function(id)
				local tier = assert(Rarity.find(tiers, id))
				return not tier.announce and Crowd.comes(crowd, sold, id)
			end)
			local seen: { [string]: number } = {}
			for step = 0, 3999 do -- every place of the die
				local id = Rarity.roll(open, function()
					return step / 4000
				end)
				seen[id] = (seen[id] or 0) + 1
			end
			return seen
		end

		it("is no Epic while the first star is still to come, and never another star", function()
			for _, sold in { 45, 60, 79 } do
				local seen = kinds(sold)
				expect((seen.Common or 0) > 3000 and (seen.Rare or 0) > 0).toBe(true)
				expect(seen.Epic).toBeNil()
				expect(seen.Legendary).toBeNil()
				expect(seen.Mythic).toBeNil()
			end
			local later = kinds(5000)
			expect((later.Epic or 0) > 0).toBe(true)
			expect(later.Legendary).toBeNil()
			expect(later.Mythic).toBeNil()
		end)
	end)

	describe("The game's own crowd", function()
		local crowd: Crowd.Rules = GameConfig.Crowd
		local function guestsAMinute(seats: number, sold: number): number
			return seats * Crowd.share(crowd, sold) * 60 / GameConfig.SHOW_CYCLE_SECONDS
		end

		it("sends a new 12-seat cinema 4 to 5 guests a minute, half of what it was", function()
			local first = guestsAMinute(12, 0)
			expect(first > 4 and first < 5).toBe(true)
			expect(first <= guestsAMinute(12, crowd.fullAt) / 2).toBe(true)
		end)
		it("stays at what one person can do alone until the first helpers are in", function()
			-- A newcomer sells, serves and cleans for 9 to 10 guests a minute
			-- (measured with the bot). 16 seats and 60 tickets: about when the
			-- Cleaner is hired.
			expect(guestsAMinute(16, 60) < 9).toBe(true)
		end)
		it("lets a new owner build for a minute without losing a snack sale", function()
			-- The first decorations and the first star come at about 60 to 110
			-- tickets, with nobody hired for the snack bar yet.
			for sold = 0, 110 do
				expect(Crowd.patience(crowd, sold, GameConfig.SNACK_PATIENCE_SECONDS) >= 60).toBe(true)
			end
			expect(Crowd.patience(crowd, crowd.fullAt, GameConfig.SNACK_PATIENCE_SECONDS)).toBe(30)
		end)
		it("keeps the line short while the owner is alone", function()
			expect(Crowd.lineMax(crowd, 0, 12)).toBe(3)
			expect(Crowd.lineMax(crowd, 25, 12) <= 5).toBe(true)
		end)
	end)
end
