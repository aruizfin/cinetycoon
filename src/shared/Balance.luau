--!strict
-- Balance: the numbers that set the pace of the game (D-100,
-- docs/37-EARLY-GAME.md): what every upgrade, staff level and land tile
-- costs, how fast staff work, and how the crowd grows. Config hands them to
-- the game; tools/economy-sim.luau and the tests read this same table, so
-- there is one copy to change. Plain numbers, no Roblox types.
--
-- PRICES are written out, one for each level, and each is a round number
-- ("why is he 841?", Andres's playtest of 2026-12-27): fives under $100,
-- tens under $200, fifties under $1,000, five hundreds under $10,000,
-- thousands from there. tests/Balance.spec.luau checks every one, and the
-- build catalog's (BuildCatalog) by the same rule.

local Balance = {}

-- What each level costs: the first number is level 1. A staff member's level
-- 1 is the hire, the rest is training; the first training costs less than
-- the hire (Restaurant Tycoon 3: $250, then $200).
Balance.prices = {
	TicketBooth = { 40, 80, 150, 250, 400, 650, 1000, 1500, 2500, 3500 },
	PopcornMachine = { 30, 50, 80, 150, 200, 300, 450, 700, 1000, 1500 },
	Soda = { 150, 250, 400, 600, 1000 },
	HotDog = { 500, 800, 1500, 2000, 3500 },
	Nachos = { 3000, 5000, 7500, 12000, 20000 },
	Wings = { 25000, 40000, 65000, 100000, 165000 },
	Cleaner = { 200, 150, 350, 800, 1500, 2500, 4000, 6000, 8000, 12000 },
	Cashier = { 300, 250, 600, 1500, 3000, 5000, 7500, 11000, 16000, 22000 },
	SnackWorker = { 400, 350, 800, 2000, 4000, 6500, 9500, 14000, 20000, 28000 },
} :: { [string]: { number } }

-- Jobs a minute at levels 1 to 10: tickets, snack orders, seats cleaned.
-- Each level that a goal asks for is made for a room (D-100), so paying for
-- it empties the line. With the speeds of D-068 it didn't: 2 full screens
-- took level 6, and the goals ask for 3 and 4 by then.
--
--   level   keeps up with            guests a minute at a full crowd
--     1     the starter's 12 seats    9.6
--     2     one full screen, 24      19.2
--     3     36 seats                 28.8
--     4     two full screens, 48     38.4
--     8     three, 72                57.6
--    10     four, 96                 76.8 (57.6 snack orders, whole menu)
--
-- Levels 5 to 7 are steps on the way to the third room; 8 to 10 stay as
-- D-068 set them. The Cleaner has the most to spare, a quarter: they walk
-- from room to room and up the stairs, so up to level 4 they clean as many
-- seats a minute as their room has.
Balance.staffRates = {
	Cashier = { 15, 20, 30, 40, 45, 50, 55, 60, 70, 80 },
	SnackWorker = { 10, 14, 20, 27, 31, 35, 40, 45, 53, 61 },
	Cleaner = { 12, 24, 36, 48, 53, 58, 64, 70, 82, 94 },
} :: { [string]: { number } }

-- What the 1st, 2nd, 3rd ... land tile you buy costs.
Balance.landPrices =
	{ 1000, 1500, 2000, 3000, 4000, 5500, 7500, 10000, 14000, 20000, 28000, 42000 } :: { number }

-- How the crowd grows with the tickets sold (Logic/Crowd). In the starter's
-- 12 seats that is about 5 guests a minute at the start, half of what they
-- bring once the word is out; a newcomer selling, serving and cleaning
-- alone keeps up with 9 or 10 (docs/37-EARLY-GAME.md, "The newcomer bot").
Balance.crowd = {
	from = 0.5,
	fullAt = 250,
	lineFrom = 3,
	lineEach = 10,
	ordersFrom = 3,
	sureOrders = 2,
	-- 30 seconds for a snack once the crowd is full (Config). Until then
	-- more: about 75 when the goals first send you decorating.
	patience = 90,
	-- One kind at a time: the small ones first, then the first Legendary
	-- (Config.LegendaryLuck brings it by ticket 60), the Epics once it left.
	tiersFrom = { Rare = 15, Legendary = 45, Epic = 80, Mythic = 300 } :: { [string]: number },
	-- One of the small ones says hello first: the third guest, about 40
	-- seconds in. Like the two before it, it only wants a ticket.
	hello = { guest = 3, tier = "Rare" },
}

-- What the staff earn while their owner is away (Logic/OfflineEarnings): this
-- share of what they sell with nobody at the counters, for up to 4 hours. A
-- night buys one big thing, not everything at once: about $15,000 after a
-- first day of 40 minutes, the 3rd screen and a bit. With D-023's 20% it was
-- $62,000 with D-100's staff, and day 2 opened with six goals done in the
-- same second (docs/37-EARLY-GAME.md, "The first night away").
Balance.offline = {
	share = 0.05,
	maxSeconds = 4 * 60 * 60,
	minSeconds = 5 * 60, -- a rejoin or a dropped connection is not a welcome back (D-078)
}

-- When the HUD brings its buttons in for a new player (Logic/HudReveal), in
-- tickets sold: at the latest, if the goal that needs one hasn't come first.
Balance.reveal = {
	staffFrom = 60,
	-- No goal asks for the shop: between the first film won (100 tickets) and
	-- the first star, a quiet minute with all three helpers at work.
	shopFrom = 110,
	starsFrom = 80,
}

-- Seconds between two goals done (Systems/Goals): time to read one reward and
-- see the next goal before that one is done too.
Balance.goalGapSeconds = 8

return Balance
