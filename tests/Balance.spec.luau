--!strict
-- Balance: the pace numbers (D-100). Every price is a round number, staff
-- cost less than the land they work on, and each level is worth buying.

local GameConfig = require("./GameConfig")
local TestKit = require("./TestKit")
local Balance = require("../src/shared/Balance")
local BuildCatalog = require("../src/shared/BuildCatalog")
local Crowd = require("../src/shared/Logic/Crowd")
local GoalChain = require("../src/shared/Logic/GoalChain")
local Rarity = require("../src/shared/Logic/Rarity")
local Tarsio = require("../src/shared/Creatures/OcchioOcchioTarsio")
local Tutorial = require("../src/shared/Logic/Tutorial")

-- The rule in Balance's header: fives under $100, tens under $200, fifties
-- under $1,000, five hundreds under $10,000, thousands from there.
local function isRound(price: number): boolean
	local step = if price < 100
		then 5
		elseif price < 200 then 10
		elseif price < 1000 then 50
		elseif price < 10_000 then 500
		else 1000
	return price % step == 0
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function checkRound(price: number, what: string)
		assert(isRound(price), `{what} costs ${price}, which isn't a round number`)
	end

	describe('Prices are round numbers (D-100: "why is he 841?")', function()
		it("knows a round number", function()
			for _, price in { 0, 5, 45, 95, 100, 190, 200, 850, 1000, 2500, 9500, 10_000, 28_000 } do
				expect(isRound(price)).toBe(true)
			end
			for _, price in { 8, 97, 105, 210, 841, 1050, 1250, 10_500 } do
				expect(isRound(price)).toBe(false)
			end
		end)
		it("for every upgrade and staff level", function()
			for id, prices in Balance.prices do
				for level, price in prices do
					checkRound(price, `{id} Lv {level}`)
				end
			end
		end)
		it("for every land tile", function()
			for index, price in Balance.landPrices do
				checkRound(price, `land tile {index}`)
			end
		end)
		it("for everything in the build catalog", function()
			for _, item in BuildCatalog.items do
				checkRound(item.price, item.id)
				for number, price in item.prices or {} do
					checkRound(price, `{item.id} number {number}`)
				end
			end
		end)
		it("for every goal's reward", function()
			for _, goal in GoalChain.CHAIN do
				checkRound(goal.reward, `the goal {goal.id}`)
			end
		end)
	end)

	describe("Upgrades and staff", function()
		it("have a price for every level, and Config uses them", function()
			for id, def in GameConfig.Upgrades do
				local prices = Balance.prices[id]
				assert(prices, `Balance has no prices for {id}`)
				expect(#prices).toBe(def.maxLevel)
				expect(def.prices).toEqual(prices)
			end
			for id in Balance.prices do
				assert(GameConfig.Upgrades[id], `Config has no upgrade {id}`)
			end
			expect(GameConfig.Land.prices).toEqual(Balance.landPrices)
		end)
		it("cost more with every level (a hire aside: the first training is cheaper than it)", function()
			for id, prices in Balance.prices do
				local staff = Balance.staffRates[id] ~= nil
				for level = 2, #prices do
					if staff and level == 2 then
						expect(prices[2] < prices[1]).toBe(true)
					else
						assert(
							prices[level] > prices[level - 1],
							`{id} Lv {level} isn't dearer than the level before`
						)
					end
				end
				if staff then
					expect(prices[3] > prices[1]).toBe(true)
				end
			end
			for index = 2, #Balance.landPrices do
				expect(Balance.landPrices[index] > Balance.landPrices[index - 1]).toBe(true)
			end
		end)
		it("a person costs less than a piece of land (it was $750 against $500)", function()
			for _, role in GoalChain.STAFF do
				expect(Balance.prices[role][1] < Balance.landPrices[1]).toBe(true)
			end
		end)
		it("the three hires cost a little more each, in the order the goals ask for them", function()
			local prices = Balance.prices
			expect(prices.Cleaner[1] < prices.Cashier[1]).toBe(true)
			expect(prices.Cashier[1] < prices.SnackWorker[1]).toBe(true)
		end)
		it("staff get faster with every level", function()
			for role, rates in Balance.staffRates do
				expect(#rates).toBe(#Balance.prices[role])
				expect(GameConfig.Upgrades[role].rates).toEqual(rates)
				for level = 2, #rates do
					assert(rates[level] > rates[level - 1], `{role} Lv {level} isn't faster`)
				end
			end
		end)
		it("a new hire keeps up with the starter's 12 seats, whole crowd", function()
			-- "He's slow" (Andres, 2026-12-27): the first Cashier and Cleaner do
			-- more than the 9.6 guests a minute that 12 seats bring, and the
			-- first Snack Worker more than the 5 or so who are hungry.
			local guests = 12 * 60 / GameConfig.SHOW_CYCLE_SECONDS
			expect(Balance.staffRates.Cashier[1] > guests).toBe(true)
			expect(Balance.staffRates.Cleaner[1] > guests).toBe(true)
			expect(Balance.staffRates.SnackWorker[1] > guests * GameConfig.SnackMenu.hungryShare).toBe(true)
		end)
	end)

	describe("The opening's numbers fit each other", function()
		it("the first orders that come for sure are the ones the guide asks for", function()
			expect(Balance.crowd.sureOrders).toBe(Tutorial.NEEDED.snack)
			expect(Balance.crowd.ordersFrom).toBe(Tutorial.NEEDED.ticket)
		end)
		it("the first Legendary may come when its rule says it must", function()
			local luck = GameConfig.LegendaryLuck
			expect(Crowd.comes(Balance.crowd, luck.firstFrom, "Legendary")).toBe(true)
			expect(Crowd.comes(Balance.crowd, luck.firstFrom - 1, "Legendary")).toBe(false)
		end)
		it("the creatures come in one kind at a time, tickets apart: small ones first", function()
			local from = Balance.crowd.tiersFrom
			local luck = GameConfig.LegendaryLuck
			for id in from do
				local known = false
				for _, tier in GameConfig.RarityTiers do
					known = known or tier.id == id
				end
				assert(known, `{id} is no tier`)
			end
			expect(from.Rare >= 15).toBe(true) -- people only while the guide runs, but for one
			expect(from.Legendary - from.Rare >= 20).toBe(true)
			expect(from.Epic - luck.firstBy >= 20).toBe(true) -- the first star had its moment
			expect(from.Mythic > luck.secondFrom).toBe(true)
		end)
		it("the creature that says hello asks for nothing new and shouts nothing", function()
			local hello = Balance.crowd.hello
			-- It only wants a ticket, and comes before the first snack order.
			expect(hello.guest <= Tutorial.NEEDED.ticket).toBe(true)
			expect(hello.guest <= Balance.crowd.ordersFrom).toBe(true)
			local tier = Rarity.find(GameConfig.RarityTiers :: any, hello.tier)
			assert(tier, `{hello.tier} is no tier`)
			expect(tier.weight > 0).toBe(true)
			expect(tier.announce).toBe(false) -- no banner, no red carpet: that is the first Legendary's
			expect(Tarsio.rarity).toBe(hello.tier) -- somebody of that kind exists
		end)
		it("the crowd is whole again long before the second screen's guests come", function()
			expect(Crowd.share(Balance.crowd, Balance.crowd.fullAt)).toBe(1)
			expect(Balance.crowd.from > 0 and Balance.crowd.from < 1).toBe(true)
		end)
		it("each button's latest moment is after the guide, and Shop's comes alone", function()
			local reveal = Balance.reveal
			expect(reveal.staffFrom > Tutorial.NEEDED.ticket).toBe(true)
			expect(reveal.shopFrom ~= reveal.staffFrom and reveal.shopFrom ~= reveal.starsFrom).toBe(true)
			-- After the first film, which 100 tickets win: not in the same moment.
			local film = GoalChain.CHAIN[GoalChain.number("tickets100") :: number]
			expect(reveal.shopFrom >= film.target + 10).toBe(true)
		end)
	end)
end
