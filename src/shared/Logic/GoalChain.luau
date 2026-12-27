--!strict
-- GoalChain: the NEXT GOAL chain that follows the new-player guide (D-054,
-- docs/24-GOALS.md). One goal at a time, in a fixed order, each paying a
-- reward when it is done: from "Name your cinema" right after the guide to
-- "Open a 3rd screen" about an hour in, then the late goals (D-093): all it
-- takes to open the 4th screen and top everything up, and last tickets
-- sold, so the chip has a next step for weeks. Every goal is something the
-- player does (names, builds, hires, adds, buys, sells), never luck. Some
-- goals also unlock a film (D-083, docs/34-FILM-UNLOCKS.md): `film` names
-- it, and Systems/Goals gives it with the cash. Nine late goals win an
-- award for the cinema, a golden statue, instead of cash (`award`, D-093):
-- a player that far has more cash than things to spend it on.
--
-- The first half hour brings one new thing at a time (D-100,
-- docs/37-EARLY-GAME.md): a name, then just selling, then each helper when
-- their job has become too much for one pair of hands (the Cleaner, the
-- Cashier, the Snack Worker), decorations in between, the first star, land
-- once the first room is full, and the 2nd screen near minute 25. Films come
-- minutes apart. Every bigger room is followed by the training its staff
-- needs for it, and now and then a goal asks for nothing but tickets: time
-- to look around, and to spend some money on whatever you like.
--
-- A goal is done when the player's cinema and save reach its target:
-- seats placed, screens placed, land tiles owned (the 4 start tiles
-- included), decorations placed, an upgrade's level, the most guests
-- seated in one screen at once or tickets sold in all (the save's stats;
-- D-083: goals you do rather than buy, from the playtests of 2026-12-24
-- and 2026-12-25), the cinema's stars (D-082), the levels of the three
-- staff or the things placed above the ground floor (D-093). The first goal
-- is to give the cinema a name (D-058): the moment the guide ends, a new
-- cinema gets its owner's mark on the sign. The goals mix
-- what grows a cinema (seats, land, screens, staff) with what keeps its
-- income up (prices, the snack menu): a player who only follows the chip
-- still earns well (docs/24-GOALS.md, "What the sim says"). The server feeds the
-- facts in (Systems/Goals) and pays; the client only draws the chip
-- (GoalController). Pure: tests/GoalChain.spec.luau checks it, and
-- tools/economy-sim.luau plays the chain to time it.

local GoalChain = {}

export type Kind =
	"seats"
	| "screens"
	| "land"
	| "decor"
	| "level"
	| "name"
	| "crowd"
	| "tickets"
	| "stars"
	| "staff"
	| "upstairs"

-- What the chip's bar shows: how far along the count is ("13/16"), or
-- the player's cash toward the price of the one thing left to buy.
export type Bar = "count" | "cash"

export type Goal = {
	id: string, -- saved in profile.goals once done: never rename one
	text: string, -- what the chip says: "Hire a Cleaner"
	icon: string, -- an IconAtlas name
	kind: Kind,
	upgrade: string?, -- kind "level": its Config.Upgrades id
	-- Seats, screens, land tiles owned, decorations, the upgrade's level,
	-- guests seated, tickets sold, cinema stars, the three staff's levels
	-- added up, or things placed above the ground floor.
	target: number,
	-- Kind "staff": the level each of the three must reach. Each counts up
	-- to it, so `target` is three times it and every training moves the bar.
	each: number?,
	reward: number, -- cash paid when it is done (0: it wins an award)
	-- A film this goal unlocks, by its title in Config.FILM_TITLES (D-083):
	-- given with the cash, then it premieres at the next show. Nil: cash only.
	film: string?,
	-- An award this goal wins instead of cash (D-093): the id of a
	-- BuildCatalog item marked `award`, a free statue only this goal opens.
	award: string?,
	-- This goal asks for what the headliner wants (D-103, Config.Headliner:
	-- its `goal` is this one's id): the chip's PELLICANO pill until he comes.
	headliner: boolean?,
	bar: Bar,
	-- Where a tap on the chip takes you: a build mode tab ("Seating"),
	-- "Land" (build mode, where the land price tags are), "Upstairs" (build
	-- mode on Floor 2, D-093), a Config.Upgrades id (its card in the
	-- Upgrades or Staff menu), "Staff" (the Staff menu), "Name" (the naming
	-- card, D-058) or "Booth" (a hint: how to sell more tickets, D-083).
	go: string,
}

-- What the server knows about a player's cinema.
export type Facts = {
	seats: number,
	screens: number,
	land: number, -- tiles owned, the start tiles included
	decor: number, -- items from build mode's Decor and Lights tabs placed, the starter cinema's gifts left out (D-056)
	upgrades: { [string]: number }, -- Config.Upgrades id -> level owned
	named: boolean, -- the cinema has a name of its own (profile.cinemaName, D-058)
	crowd: number, -- the most guests seated in one screen at once since the cinema opened (Systems/Shows, D-083)
	tickets: number, -- tickets sold in all, by the player or their Cashier (profile.stats.ticketsSold)
	stars: number, -- the cinema's stars, 0 to 5 (Systems/Appeal, D-082)
	upstairs: number, -- things placed above the ground floor (D-093)
}

-- The staff a "staff" goal counts: Config.Upgrades ids. It wants all three
-- at the same level, a team that keeps up together (a Cashier at level 8
-- with a Cleaner at 3 left 56 of 72 seats dirty: round 4's playtest,
-- 2026-12-25).
GoalChain.STAFF = table.freeze({ "Cashier", "SnackWorker", "Cleaner" } :: { string })

-- The one of them furthest behind, by `levels` (Config.Upgrades id -> level
-- owned): what a staff goal wants trained next. The first of STAFF on a tie.
function GoalChain.behind(levels: { [string]: number }): string
	local lowest, level = GoalChain.STAFF[1], math.huge
	for _, id in GoalChain.STAFF do
		local owned = levels[id] or 0
		if owned < level then
			lowest, level = id, owned
		end
	end
	return lowest
end

-- The longest goal text the chip fits on a phone in one line.
GoalChain.MAX_TEXT_LENGTH = 30

local function goal(spec: Goal): Goal
	return (table.freeze(spec) :: any) :: Goal -- frozen: a goal is never changed
end

-- The chain, in order: docs/24-GOALS.md has when tools/economy-sim.luau's
-- players get to each goal.
local CHAIN: { Goal } = {
	goal({
		id = "name",
		text = "Name your cinema",
		icon = "now_showing",
		kind = "name",
		target = 1,
		reward = 25,
		bar = "count",
		go = "Name",
	}),
	goal({
		-- The guide is over and nothing has to be bought: a couple of minutes
		-- to do what it taught, and to save up (D-100).
		id = "tickets25",
		text = "Sell 25 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 25,
		reward = 50,
		bar = "count",
		go = "Booth",
	}),
	goal({
		id = "seats16",
		-- The starter cinema has 12 and the guide's build step adds one, so
		-- "Build 4 more seats" over a bar at 13/16 read like a bug (playtest
		-- 2026-12-24, finding 4). Said like the next one, "Reach 20 seats".
		text = "Reach 16 seats",
		icon = "seat_row",
		kind = "seats",
		target = 16, -- the starter cinema has 12
		reward = 50,
		bar = "count",
		go = "Seating",
	}),
	goal({
		-- The first helper (D-100): a film leaves its whole room dirty at
		-- once, while guests wait at both counters. The HUD's STAFF button
		-- comes in with this goal (HudReveal).
		id = "cleaner",
		text = "Hire a Cleaner",
		icon = "broom",
		kind = "level",
		upgrade = "Cleaner",
		target = 1,
		reward = 50,
		bar = "cash",
		go = "Cleaner",
	}),
	goal({
		id = "popcorn3",
		text = "Upgrade Popcorn to Lv 3",
		icon = "popcorn",
		kind = "level",
		upgrade = "PopcornMachine",
		target = 3,
		reward = 50,
		bar = "count",
		go = "PopcornMachine",
	}),
	goal({
		id = "booth3",
		text = "Upgrade Ticket Booth to Lv 3",
		icon = "ticket",
		kind = "level",
		upgrade = "TicketBooth",
		target = 3,
		reward = 50,
		bar = "count",
		go = "TicketBooth",
	}),
	goal({
		id = "cashier",
		text = "Hire a Cashier",
		icon = "register",
		kind = "level",
		upgrade = "Cashier",
		target = 1,
		reward = 100,
		bar = "cash",
		go = "Cashier",
	}),
	goal({
		id = "seats20",
		text = "Reach 20 seats",
		icon = "seat_row",
		kind = "seats",
		target = 20,
		reward = 100,
		bar = "count",
		go = "Seating",
	}),
	goal({
		-- The first of its kind too: the stars chip comes in with it
		-- (HudReveal). After two helpers, so decorating has your hands free,
		-- and not while the first Legendary is in the cinema (D-100).
		id = "decor5", -- (its first target; ids are never renamed)
		text = "Buy 3 decorations",
		icon = "plant",
		kind = "decor",
		target = 3, -- the starter cinema's own decorations are gifts and don't count (D-056); a plant is $20, a lamp $35
		reward = 50,
		bar = "count",
		go = "Decor",
	}),
	goal({
		id = "soda",
		text = "Add Soda to the menu",
		icon = "soda",
		kind = "level",
		upgrade = "Soda",
		target = 1,
		reward = 50,
		bar = "cash",
		go = "Soda",
	}),
	goal({
		-- The third helper, and the first thing to save up for: the snacks are
		-- yours alone to sell until then. Before the 100 tickets, which the
		-- Cashier sells without you, and before the star, which takes you out
		-- of the lobby for a minute or two. The other way round minutes 11 to
		-- 13 had nothing in them for you to do, and guests gave up on their
		-- snacks while you decorated (played in Studio, D-100).
		id = "snackworker",
		text = "Hire a Snack Worker",
		icon = "cutlery",
		kind = "level",
		upgrade = "SnackWorker",
		target = 1,
		reward = 200,
		bar = "cash",
		go = "SnackWorker",
	}),
	goal({
		-- The first film to win, a moment of its own: nothing to buy, and all
		-- three helpers at work (D-100; the first film came before minute 3
		-- and the next every 80 seconds).
		id = "tickets100",
		text = "Sell 100 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 100,
		reward = 100,
		bar = "count",
		film = "The Last Usher",
		go = "Booth",
	}),
	goal({
		-- About $280 of decorations at least (docs/33-CINEMA-STARS.md): the 3
		-- you bought already are a start, not a star (D-100).
		id = "star1",
		text = "Earn your first cinema star",
		icon = "star",
		kind = "stars",
		target = 1,
		reward = 100,
		bar = "count",
		go = "Decor",
	}),
	goal({
		id = "seats24",
		text = "Fill your screen: 24 seats",
		icon = "seat_row",
		kind = "seats",
		target = 24, -- a screen shows its film to 24 (BuildCatalog)
		reward = 150,
		bar = "count",
		go = "Seating",
	}),
	goal({
		-- A level 1 Cleaner cleans 12 seats a minute and a full screen dirties
		-- 19 (24 seats), so this comes right after the screen is full (D-079,
		-- playtest 2026-12-25, finding 1): nobody should have to clean up
		-- among the guests. Lv 3 cleans 36, enough for the next room's first
		-- seats too.
		id = "cleaner3",
		text = "Train your Cleaner to Lv 3",
		icon = "broom",
		kind = "level",
		upgrade = "Cleaner",
		target = 3,
		reward = 300,
		bar = "count",
		film = "Night of the Sticky Floor",
		go = "Cleaner",
	}),
	goal({
		id = "booth5",
		text = "Upgrade Ticket Booth to Lv 5",
		icon = "ticket",
		kind = "level",
		upgrade = "TicketBooth",
		target = 5,
		reward = 300, -- a start on the land it asks for next
		bar = "count",
		go = "TicketBooth",
	}),
	goal({
		id = "land5",
		text = "Buy a land tile",
		icon = "pin",
		kind = "land",
		target = 5,
		reward = 150,
		bar = "cash",
		go = "Land",
	}),
	goal({
		id = "hotdog",
		text = "Add Hot Dogs to the menu",
		icon = "hotdog",
		kind = "level",
		upgrade = "HotDog",
		target = 1,
		reward = 150,
		bar = "cash",
		go = "HotDog",
	}),
	goal({
		id = "cashier2",
		text = "Train your Cashier to Lv 2",
		icon = "register",
		kind = "level",
		upgrade = "Cashier",
		target = 2,
		reward = 350, -- a start on the next tile
		bar = "cash",
		go = "Cashier",
	}),
	goal({
		id = "land6",
		text = "Own 6 land tiles",
		icon = "pin",
		kind = "land",
		target = 6, -- the 2nd screen needs 6 (BuildCatalog)
		reward = 250,
		bar = "cash",
		go = "Land",
	}),
	goal({
		-- The first goal you do rather than buy (D-083; playtests 2026-12-24
		-- finding 9, 2026-12-25 finding 7). A screen brings a guest a seat
		-- every 75 s, 24 a show, and the level 2 Cashier of the goals before
		-- it sells 25: 20 in one show means every seat clean in time, or a
		-- minute of selling yourself. Counts your best show since you joined,
		-- so the bar only goes up. A full first room pays for much of the
		-- second one (D-100): with a small reward the box asked for one dear
		-- thing for six minutes.
		id = "packedshow",
		text = "Get 20 guests into one show",
		icon = "now_showing",
		kind = "crowd",
		target = 20,
		reward = 1000,
		bar = "count",
		film = "The Butter Did It",
		go = "Booth",
	}),
	goal({
		id = "screen2",
		text = "Open a 2nd screen",
		icon = "screen",
		kind = "screens",
		target = 2,
		reward = 750,
		bar = "cash",
		film = "Ciak Ciak in Space",
		go = "Screens",
	}),
	goal({
		id = "seats36",
		text = "Reach 36 seats",
		icon = "seat_row",
		kind = "seats",
		target = 36,
		reward = 300,
		bar = "count",
		go = "Seating",
	}),
	goal({
		-- A second room brings half as many guests again: nobody told the
		-- player to train anyone for it until the third one stood, and both
		-- counters and every seat were behind for half an hour (D-100).
		id = "staff3",
		text = "Train all 3 staff to Lv 3",
		icon = "staff",
		kind = "staff",
		target = 9,
		each = 3,
		reward = 400,
		bar = "count",
		go = "Staff",
	}),
	goal({
		-- The new room is bare, and a star pays 5% on every sale: something to
		-- make rather than buy between the training and the land (D-100).
		id = "stars2",
		text = "Earn 2 cinema stars",
		icon = "star",
		kind = "stars",
		target = 2,
		reward = 400,
		bar = "count",
		go = "Decor",
	}),
	goal({
		id = "booth8",
		text = "Upgrade Ticket Booth to Lv 8",
		icon = "ticket",
		kind = "level",
		upgrade = "TicketBooth",
		target = 8,
		reward = 400,
		bar = "count",
		film = "One Adult, Please",
		go = "TicketBooth",
	}),
	goal({
		id = "land8",
		text = "Own 8 land tiles",
		icon = "pin",
		kind = "land",
		target = 8,
		reward = 600,
		bar = "count",
		go = "Land",
	}),
	goal({
		id = "seats48",
		text = "Fill 2 screens: 48 seats",
		icon = "seat_row",
		kind = "seats",
		target = 48,
		reward = 750,
		bar = "count",
		film = "Love in Row F",
		go = "Seating",
	}),
	goal({
		-- The same once the second room is full: 48 seats bring 38 guests a
		-- minute, what level 4 is made for (Balance.staffRates).
		id = "staff4",
		text = "Train all 3 staff to Lv 4",
		icon = "staff",
		kind = "staff",
		target = 12,
		each = 4,
		reward = 600,
		bar = "count",
		go = "Staff",
	}),
	goal({
		id = "popcorn6",
		text = "Upgrade Popcorn to Lv 6",
		icon = "popcorn",
		kind = "level",
		upgrade = "PopcornMachine",
		target = 6,
		reward = 400,
		bar = "count",
		film = "The Popcorn Heist",
		go = "PopcornMachine",
	}),
	goal({
		-- Before the long save for the 3rd screen, not after it (D-100): a
		-- star about every quarter of an hour, and the third one brings the
		-- Pellicano (D-103).
		id = "stars3",
		text = "Earn 3 cinema stars",
		icon = "star",
		kind = "stars",
		target = 3, -- as many as the Pellicano wants (D-103)
		reward = 1000,
		headliner = true,
		bar = "count",
		go = "Decor",
	}),
	goal({
		-- Staff first, then the next room (D-097's rule, D-100): Lv 4 only
		-- just keeps up with 48 seats (38 guests a minute), and the save for
		-- the 3rd screen is long. Without this goal the bot spent it beside a
		-- full line and dirty seats.
		id = "staff5",
		text = "Train all 3 staff to Lv 5",
		icon = "staff",
		kind = "staff",
		target = 15,
		each = 5,
		reward = 1000,
		bar = "count",
		go = "Staff",
	}),
	goal({
		id = "land10",
		text = "Own 10 land tiles",
		icon = "pin",
		kind = "land",
		target = 10, -- the 3rd screen needs 10
		reward = 1000,
		bar = "count",
		go = "Land",
	}),
	goal({
		-- A milestone you reach by running the cinema (D-083): tickets sold
		-- by you or your Cashier, since the save began. It comes while you
		-- save up for the 3rd screen, so it holds nothing up: a player who
		-- follows the chip has sold about 900 by then.
		id = "tickets1000",
		text = "Sell 1,000 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 1000,
		reward = 1500,
		bar = "count",
		film = "Granny's Grand Prix",
		go = "TicketBooth",
	}),
	goal({
		id = "screen3",
		text = "Open a 3rd screen",
		icon = "screen",
		kind = "screens",
		target = 3,
		reward = 2000,
		bar = "cash",
		go = "Screens",
	}),

	-- THE LATE GOALS (D-093, from round 4's playtest of 2026-12-25: a night's
	-- offline money finished the list above in under 6 minutes, and nothing
	-- pointed at the 4th screen). First what pays for it: a full 3rd room
	-- and a staff that keeps up with it, Nachos, then its land and the staff
	-- it takes to earn from the day it opens (D-097).
	goal({
		id = "seats72",
		text = "Fill 3 screens: 72 seats",
		icon = "seat_row",
		kind = "seats",
		target = 72,
		reward = 500,
		bar = "count",
		go = "Seating",
	}),
	goal({
		-- 72 seats bring 57.6 guests a minute and a level 5 Cleaner cleans 53
		-- seats: the third room makes this the next problem. Lv 6 cleans 58.
		id = "cleaner6",
		text = "Train your Cleaner to Lv 6",
		icon = "broom",
		kind = "level",
		upgrade = "Cleaner",
		target = 6,
		reward = 0,
		award = "award_broom",
		bar = "count",
		go = "Cleaner",
	}),
	goal({
		id = "nachos",
		text = "Add Nachos to the menu",
		icon = "nachos",
		kind = "level",
		upgrade = "Nachos",
		target = 1,
		reward = 0,
		award = "award_nacho",
		bar = "cash",
		go = "Nachos",
	}),
	goal({
		id = "booth10",
		text = "Upgrade Ticket Booth to Lv 10",
		icon = "ticket",
		kind = "level",
		upgrade = "TicketBooth",
		target = 10,
		reward = 1000,
		bar = "count",
		go = "TicketBooth",
	}),
	goal({
		-- Staff first, then the 4th screen (D-097): with nobody helping, that
		-- screen earns nothing extra until the Cashier and the Cleaner are both
		-- Lv 9. This goal and the next fill the 3rd room by themselves: it
		-- brings 57.6 guests a minute, a Lv 5 Cashier sells to 45 and a Lv 8
		-- one to 60.
		id = "cashier8",
		text = "Train your Cashier to Lv 8",
		icon = "register",
		kind = "level",
		upgrade = "Cashier",
		target = 8,
		reward = 1500,
		bar = "count",
		go = "Cashier",
	}),
	goal({
		-- A full 3rd room needs a Lv 8 Cleaner (D-095). It stood after the 4th
		-- screen's seats until D-097.
		id = "cleaner8",
		text = "Train your Cleaner to Lv 8",
		icon = "broom",
		kind = "level",
		upgrade = "Cleaner",
		target = 8,
		reward = 1500,
		bar = "count",
		go = "Cleaner",
	}),
	goal({
		id = "land12",
		text = "Own 12 land tiles",
		icon = "pin",
		kind = "land",
		target = 12,
		reward = 1500,
		bar = "cash",
		go = "Land",
	}),
	goal({
		-- What the 4th room needs on the day it opens (D-097): its 76.8 guests
		-- a minute take a Lv 9 Cashier (70) and a Lv 9 Cleaner.
		id = "cashier9",
		text = "Train your Cashier to Lv 9",
		icon = "register",
		kind = "level",
		upgrade = "Cashier",
		target = 9,
		reward = 2000,
		bar = "count",
		go = "Cashier",
	}),
	goal({
		id = "cleaner9",
		text = "Train your Cleaner to Lv 9",
		icon = "broom",
		kind = "level",
		upgrade = "Cleaner",
		target = 9,
		reward = 2000,
		bar = "count",
		go = "Cleaner",
	}),
	goal({
		-- Says what the land is for: the screen itself is the next goal.
		id = "land14",
		text = "Get land for a 4th screen",
		icon = "pin",
		kind = "land",
		target = 14, -- the 4th screen needs 14 (BuildCatalog)
		reward = 2500,
		bar = "cash",
		go = "Land",
	}),
	goal({
		id = "screen4",
		text = "Open a 4th screen",
		icon = "screen",
		kind = "screens",
		target = 4,
		reward = 0,
		award = "award_pellicano",
		bar = "cash",
		go = "Screens",
	}),
	-- Then everything the cinema can still grow into.
	goal({
		id = "seats96",
		text = "Fill 4 screens: 96 seats",
		icon = "seat_row",
		kind = "seats",
		target = 96,
		reward = 2000,
		bar = "count",
		go = "Seating",
	}),
	goal({
		id = "wings",
		text = "Add Wings to the menu",
		icon = "wings",
		kind = "level",
		upgrade = "Wings",
		target = 1,
		reward = 0,
		award = "award_wing",
		bar = "cash",
		go = "Wings",
	}),
	goal({
		id = "stars5",
		text = "Earn all 5 cinema stars",
		icon = "star",
		kind = "stars",
		target = 5,
		reward = 0,
		award = "award_stellina",
		bar = "count",
		go = "Decor",
	}),
	goal({
		-- Late enough that the ground floor is full: a whole new storey.
		id = "upstairs",
		text = "Put 10 things on Floor 2",
		icon = "stairs",
		kind = "upstairs",
		target = 10,
		reward = 2000,
		bar = "count",
		go = "Upstairs",
	}),
	goal({
		-- 3 full screens run on their own with level 8 staff (D-068). Since
		-- D-097 only the Snack Worker is left to train here.
		id = "staff8",
		text = "Train all 3 staff to Lv 8",
		icon = "staff",
		kind = "staff",
		target = 24,
		each = 8,
		reward = 4000,
		bar = "count",
		go = "Staff",
	}),
	goal({
		id = "land16",
		text = "Own all 16 land tiles",
		icon = "pin",
		kind = "land",
		target = 16,
		reward = 0,
		award = "award_tricheco",
		bar = "cash",
		go = "Land",
	}),
	goal({
		-- 4 full screens run on their own with level 10 staff (D-068).
		id = "staff10",
		text = "Train all 3 staff to Lv 10",
		icon = "staff",
		kind = "staff",
		target = 30,
		each = 10,
		reward = 8000,
		bar = "count",
		go = "Staff",
	}),
	goal({
		-- The dearest thing in the game: $370,000 from level 1.
		id = "wings5",
		text = "Upgrade Wings to Lv 5",
		icon = "wings",
		kind = "level",
		upgrade = "Wings",
		target = 5,
		reward = 10000,
		bar = "cash",
		go = "Wings",
	}),
	-- Last, tickets sold: the chip's next step once everything is bought.
	-- A cinema with 4 full screens sells 77 a minute, so these are about 3,
	-- 7 and 22 hours of play in.
	goal({
		id = "tickets10000",
		text = "Sell 10,000 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 10000,
		reward = 0,
		award = "award_silver",
		bar = "count",
		go = "Booth",
	}),
	goal({
		id = "tickets25000",
		text = "Sell 25,000 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 25000,
		reward = 0,
		award = "award_gold",
		bar = "count",
		go = "Booth",
	}),
	goal({
		id = "tickets100000",
		text = "Sell 100,000 tickets",
		icon = "ticket",
		kind = "tickets",
		target = 100000,
		reward = 0,
		award = "award_diamond",
		bar = "count",
		go = "Booth",
	}),
}
GoalChain.CHAIN = table.freeze(CHAIN)

local byId: { [string]: Goal } = {}
local byAward: { [string]: Goal } = {}
local indexOf: { [string]: number } = {}
for index, entry in CHAIN do
	byId[entry.id] = entry
	indexOf[entry.id] = index
	if entry.award then
		byAward[entry.award] = entry
	end
end
GoalChain.byId = table.freeze(byId)
-- The goal that wins each award, by the award's BuildCatalog id (D-093).
GoalChain.byAward = table.freeze(byAward)

-- How far along `entry` is: the count its target is measured in.
function GoalChain.progress(entry: Goal, facts: Facts): number
	if entry.kind == "seats" then
		return facts.seats
	elseif entry.kind == "screens" then
		return facts.screens
	elseif entry.kind == "land" then
		return facts.land
	elseif entry.kind == "decor" then
		return facts.decor
	elseif entry.kind == "name" then
		return if facts.named then 1 else 0
	elseif entry.kind == "crowd" then
		return facts.crowd
	elseif entry.kind == "tickets" then
		return facts.tickets
	elseif entry.kind == "stars" then
		return facts.stars
	elseif entry.kind == "staff" then
		local each = entry.each or 0
		local levels = 0
		for _, id in GoalChain.STAFF do
			levels += math.min(facts.upgrades[id] or 0, each)
		end
		return levels
	elseif entry.kind == "upstairs" then
		return facts.upstairs
	end
	local id = entry.upgrade
	return if id then facts.upgrades[id] or 0 else 0
end

function GoalChain.isDone(entry: Goal, facts: Facts): boolean
	return GoalChain.progress(entry, facts) >= entry.target
end

local function doneSet(done: { string }): { [string]: true }
	local set: { [string]: true } = {}
	for _, id in done do
		set[id] = true
	end
	return set
end

-- The goal to show now: the first one in the chain not in `done`, and its
-- place in the chain (1-based). Nil when every goal is done.
function GoalChain.current(done: { string }): (Goal?, number)
	local set = doneSet(done)
	for index, entry in CHAIN do
		if not set[entry.id] then
			return entry, index
		end
	end
	return nil, #CHAIN + 1
end

-- A saved list made safe: known goal ids only, each once, in chain order.
-- Saves come from outside the code.
function GoalChain.clean(saved: any): { string }
	local set: { [string]: true } = {}
	if type(saved) == "table" then
		for _, id in saved do
			if type(id) == "string" and byId[id] then
				set[id] = true
			end
		end
	end
	local clean: { string } = {}
	for _, entry in CHAIN do
		if set[entry.id] then
			table.insert(clean, entry.id)
		end
	end
	return clean
end

-- `done` plus every goal the facts already meet, in chain order. On load
-- these are marked done without their rewards (Systems/Goals): an older
-- save, or a goal reached while another was shown.
function GoalChain.catchUp(done: { string }, facts: Facts): { string }
	local set = doneSet(done)
	local result: { string } = {}
	for _, entry in CHAIN do
		if set[entry.id] or GoalChain.isDone(entry, facts) then
			table.insert(result, entry.id)
		end
	end
	return result
end

-- The ids of the chain's first `count` goals: "/goals N" starts the chain
-- at goal N (DevCommands).
function GoalChain.firstIds(count: number): { string }
	local ids: { string } = {}
	for index = 1, math.clamp(math.floor(count), 0, #CHAIN) do
		table.insert(ids, CHAIN[index].id)
	end
	return ids
end

-- 1-based place of a goal in the chain, or nil.
function GoalChain.number(id: string): number?
	return indexOf[id]
end

-- The place of the first goal that wants somebody hired, and of the first
-- that wants decorations: by then the HUD's STAFF button and stars chip are
-- in (HudReveal, D-100). One past the last goal if there is none.
function GoalChain.firstHire(): number
	for index, entry in CHAIN do
		if entry.kind == "level" and entry.upgrade and table.find(GoalChain.STAFF, entry.upgrade) then
			return index
		end
	end
	return #CHAIN + 1
end

function GoalChain.firstDecoration(): number
	for index, entry in CHAIN do
		if entry.kind == "decor" then
			return index
		end
	end
	return #CHAIN + 1
end

-- Whether the award `itemId` (a BuildCatalog id) is won: the goal that
-- gives it is among `done`. The server asks before it lets one be placed
-- (Systems/Build), so nothing more than the goals done has to be saved.
function GoalChain.hasAward(done: { string }, itemId: string): boolean
	local entry = byAward[itemId]
	return entry ~= nil and table.find(done, entry.id) ~= nil
end

-- The awards won so far, in the order their goals come.
function GoalChain.awards(done: { string }): { string }
	local set = doneSet(done)
	local won: { string } = {}
	for _, entry in CHAIN do
		if entry.award and set[entry.id] then
			table.insert(won, entry.award)
		end
	end
	return won
end

-- Of the awards won, the ones not standing in the cinema: `standing` has the
-- BuildCatalog ids of everything in it.
function GoalChain.awardsToPlace(done: { string }, standing: { [string]: boolean }): { string }
	local missing: { string } = {}
	for _, award in GoalChain.awards(done) do
		if not standing[award] then
			table.insert(missing, award)
		end
	end
	return missing
end

local UNITS: { [Kind]: string } = {
	seats = "seats",
	screens = "screens",
	land = "tiles",
	decor = "decorations",
	level = "",
	name = "",
	crowd = "guests",
	tickets = "tickets",
	stars = "stars",
	staff = "levels",
	upstairs = "things",
}

-- 10000 -> "10,000": tickets are the one count that gets that far.
local function grouped(count: number): string
	local digits = string.format("%d", count)
	repeat
		local cut
		digits, cut = string.gsub(digits, "^(%d+)(%d%d%d)", "%1,%2")
	until cut == 0
	return digits
end

-- How near the star is that a goal wants: the cinema's appeal now, and what
-- that star takes (Config.Appeal.stars).
export type Appeal = { points: number, needed: number }

-- What the chip's bar says for `entry`, and how full it is (0 to 1). For
-- a goal with one thing left to buy: your `cash` toward `cost`, the price
-- of that thing ("$312 / $400", then "Ready to buy!"); with more than one,
-- the count goes first ("11/12: $3,200 / $8,543", D-093). Otherwise, or
-- with nothing to buy: the count ("13/16 seats", "Lv 1/3", "Best show:
-- 14/20"). A goal for a star shows the way there, `appeal`, which every
-- decoration moves ("150/250 appeal": "0/1 stars" stood still while you
-- decorated, D-100). `price` writes money (Logic/Format.price on the client).
function GoalChain.barOf(
	entry: Goal,
	progress: number,
	cost: number,
	cash: number,
	price: (number) -> string,
	appeal: Appeal?
): (number, string)
	local count = math.clamp(progress, 0, entry.target)
	if entry.bar == "cash" and cost > 0 then
		local steps = if entry.target - count > 1 then `{count}/{entry.target}: ` else ""
		if cash >= cost then
			return 1, `{steps}Ready to buy!`
		end
		local have = math.max(cash, 0)
		return have / cost, `{steps}{price(have)} / {price(cost)}`
	end
	local share = if entry.target > 0 then count / entry.target else 1
	if entry.kind == "name" then
		return share, if count >= entry.target then "Named!" else "Tap to pick a name"
	elseif entry.kind == "level" then
		return share, `Lv {count}/{entry.target}`
	elseif entry.kind == "crowd" then
		return share, `Best show: {count}/{entry.target}` -- the most so far, not the show on now
	elseif entry.kind == "stars" and appeal ~= nil and count < entry.target and appeal.needed > 0 then
		local points = math.clamp(appeal.points, 0, appeal.needed)
		return points / appeal.needed, `{grouped(points)}/{grouped(appeal.needed)} appeal`
	end
	return share, `{grouped(count)}/{grouped(entry.target)} {UNITS[entry.kind]}`
end

-- The rewards of every goal, added up.
function GoalChain.totalReward(): number
	local total = 0
	for _, entry in CHAIN do
		total += entry.reward
	end
	return total
end

return GoalChain
