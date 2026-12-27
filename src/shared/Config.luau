--!strict
-- Tunable gameplay numbers (the "balance sheet" in code form).
-- Replicated to clients, so nothing secret goes here. The client may READ
-- these to show prices, but the server never trusts a price the client sends.
--
-- What sets the pace (prices, staff speeds, land, the crowd) is in Balance,
-- which the tests and tools/economy-sim.luau read too (D-100).

local Balance = require(script.Parent.Balance)

export type UpgradeDef = {
	id: string,
	displayName: string,
	prices: { number }, -- what each level costs, level 1 first (Balance.prices)
	maxLevel: number, -- #prices
	order: number, -- where its row goes in its section of the Upgrades panel
	-- Staff (D-022, docs/ECONOMY.md section 5): level 1 hires them, levels 2
	-- to 10 train them. They work at rates[level] jobs a minute (D-068: one
	-- number per level). No wages.
	-- Menu (D-032, docs/11-SNACK-MENU.md): level 1 puts the snack on the
	-- menu, each level after it raises its price (SnackMenu below). Popcorn
	-- (the Popcorn Machine) is on the menu from the start: its levels only
	-- raise its price.
	category: ("Counter" | "Menu" | "Staff")?,
	rates: { number }?, -- staff: jobs a minute at levels 1 to maxLevel
	walkSpeeds: { number }?, -- the cleaner: studs a second at levels 1 to maxLevel (D-072; else STAFF_WALK_SPEED)
}

export type RarityTier = {
	id: string,
	weight: number, -- relative chance; 0 = off until that tier has creatures
	payMultiplier: number, -- ticket and snack price multiplier
	announce: boolean, -- a star: tell the whole server and roll out the red carpet (D-045)
}

-- Common guests' outfits (D-012, D-062): free Marketplace items made by
-- Roblox (docs/28-GUEST-OUTFITS.md), each guest a mix of them that is
-- theirs for the whole visit (Logic/Audience lookFor). Classic shirts and
-- pants are pictures on the body, so they add no triangles; a hair adds its
-- mesh. A seated figure (D-055) is painted in the colours given here. No
-- faces: Roblox's default head is a dynamic head now, whose face is part of
-- the head, so a classic face doesn't show on it (PR 64 Studio test).
-- Guests keep the default head's face; figures smile Roblox's classic smile.
export type ShirtItem = {
	id: number, -- its Marketplace asset id (a classic shirt)
	name: string, -- its Marketplace name, for people reading this file
	color: Color3, -- its main colour as it looks in the game: a figure's torso and upper arms
	long: boolean, -- long sleeves: a figure's forearms are `color` too, not skin
}

export type PantsItem = {
	id: number, -- its Marketplace asset id (classic pants)
	name: string,
	color: Color3, -- its main colour: a figure's thighs and shins
	shoes: Color3, -- a figure's feet
	shorts: boolean, -- a figure's shins are skin
}

export type HairItem = {
	id: number, -- its Marketplace asset id (a hair accessory)
	name: string,
	color: Color3, -- its colour as it looks in the game: a figure's shell of hair
	long: boolean, -- reaches the shoulders: a figure's hair goes down its back too
	back: Color3?, -- that hair's colour, if not `color` (a beanie over black hair)
}

export type GuestOutfits = {
	-- Empty lists are fine: guests then wear plain coloured "clothes"
	-- (clothingColors) and no hair.
	shirts: { ShirtItem },
	pants: { PantsItem },
	hair: { HairItem }, -- a guest's one accessory (the Vision's section 6: 1 or 2 at most)
	hairShare: number, -- guests who wear hair; the rest are bald
	skinTones: { Color3 },
	clothingColors: { Color3 },
}

-- Same shape as LandGrid.Params (shared/Logic/LandGrid.luau).
export type LandParams = {
	cols: number,
	rows: number,
	tileSize: number, -- studs per tile side
	startTiles: { { col: number, row: number } }, -- owned by everyone from the start
	prices: { number }, -- what the 1st, 2nd, 3rd ... tile you buy costs (Balance.landPrices)
}

-- How the crowd grows with the tickets sold (D-100, docs/37-EARLY-GAME.md).
-- Same shape as Crowd.Rules (shared/Logic/Crowd.luau), which holds the rules.
export type CrowdRules = {
	from: number,
	fullAt: number,
	lineFrom: number,
	lineEach: number,
	ordersFrom: number,
	sureOrders: number,
	patience: number,
	tiersFrom: { [string]: number },
	hello: { guest: number, tier: string },
}

-- When the HUD's buttons come in for a new player, in tickets sold (D-100).
-- Same shape as HudReveal.Rules (shared/Logic/HudReveal.luau).
export type HudRevealRules = {
	staffFrom: number,
	shopFrom: number,
	starsFrom: number,
}

export type ServiceSounds = {
	-- Sound asset IDs ("rbxassetid://123") from the Creator Store. Empty
	-- string = no sound (Decision D-018). tests/Sounds.spec checks the format.
	ticketSale: string,
	snackServe: string,
	legendary: string,
	cleanSeat: string,
}

-- One snack on the menu (D-032). Same shape as SnackOrders.Item
-- (shared/Logic/SnackOrders.luau), which does the math.
export type SnackItem = {
	id: string,
	name: string, -- one of them: "Hot Dog"
	plural: string, -- "hot dogs" (toasts and the Upgrades panel)
	upgrade: string, -- its Upgrades id: its level is how it sells
	craving: number, -- weight among the foods hungry guests want most; 0 = the drink (a food order adds one)
	basePrice: number, -- price at its first level on the menu
	pricePerLevel: number, -- added for each level after the first
	starter: boolean?, -- on the menu from the start: level 0 sells at basePrice (popcorn)
}

export type SnackMenu = {
	hungryShare: number, -- guests who buy a ticket and want a snack at all
	settleShare: number, -- a craving you don't sell: they take the starter item instead
	drinkAddOn: number, -- a food order adds the drink, when the drink is on your menu
	items: { SnackItem },
}

-- Logic/Rarity LuckRules: an early first Legendary for new saves and a
-- bad-luck cap (D-039), and a second one for new saves (D-067). To test
-- other numbers in Studio, edit this file's line between plays (a require
-- from the command bar gets its own copy of Config, not the running
-- game's), or use the /luck dev command.
export type LegendaryLuck = {
	tier: string,
	newSaveTickets: number,
	firstFrom: number,
	firstBy: number,
	secondFrom: number,
	secondBy: number,
	secondAfterMinutes: number,
	cap: number,
}

-- Logic/StarWait Rules (D-103): a star guest waits outside until
-- its owner can see it.
export type StarWaitRules = {
	settleSeconds: number, -- it walks in this long after they are out of build mode
	bannerSeconds: number, -- ...and this long after the last big banner: a cinema star's or another star guest's
	maxSeconds: number, -- it waits no longer than this
}

-- Logic/Headliner Rules (D-103): the star guest who only visits a
-- cinema that has earned him.
export type HeadlinerRules = {
	species: string, -- a Creatures species id
	gold: string, -- his Mythic look, never before him
	tier: string, -- the rarity he comes at
	stars: number, -- the cinema stars he wants (Appeal.stars)
	goal: string, -- the Logic/GoalChain goal that asks for as many: once done, he keeps coming
}

-- Logic/PhotoStop and Logic/Photos Rules (D-103): a star's stop on the red
-- carpet, and what its photos are worth.
export type PhotoRules = {
	shots: number, -- photos a visit
	comeSeconds: number, -- the walk to its mark takes this long at most
	waitSeconds: number, -- then it waits this long for its owner's camera
	shortWaitSeconds: number, -- ...once there is nothing left to win from it
	shootSeconds: number, -- the camera is out this long at most
	byeSeconds: number, -- after the last photo it stands there this long, for the screen to look at
	firstRest: number, -- before its first move for the camera
	rest: { number }, -- between two moves for the camera, from and to
	idleRest: { number }, -- between two moves while it waits, from and to
	graceSeconds: number, -- a photo this much too early or too late is still perfect
	lagSeconds: number, -- how far behind the server a press of the button may be
	silverVisits: number, -- the frame turns silver at this many visits...
	goldVisits: number, -- ...and gold at this many
	appealPerStar: number, -- each star of a photo, while the Star Wall stands
	tapStuds: number, -- a Rare or an Epic this near its owner has its photo taken with one tap
}

-- A gamepass sold in the Shop (D-059, docs/26-GAMEPASSES.md). Same shape as
-- PassState.Def (shared/Logic/PassState.luau), which holds the rules.
export type PassDef = {
	key: string, -- "DoubleCash": the Player attribute Pass_DoubleCash, and /pass DoubleCash in Studio
	-- The pass's id on Roblox (Creator Hub > Monetization > Passes), pasted
	-- in once Andres has made it. 0 = not on Roblox yet: nobody owns it, and
	-- its BUY says the Shop opens soon.
	id: number,
	name: string, -- on its Shop card, in capitals
	pitch: string, -- one line on its card: what you get
	icon: string, -- an IconAtlas name: the card's picture
	mark: string?, -- big letters stamped on the picture ("2X")
	badge: string?, -- a small IconAtlas icon on the picture's corner ("sparkle")
	price: number, -- Robux, the price set on Roblox. Shown only when Roblox can't be asked: the card shows Roblox's price for that player (regional prices)
	cashMultiplier: number?, -- every ticket and snack sale is multiplied by this while you have it
}

-- Offline earnings (D-023: a share of the staff's income for up to 4 hours;
-- D-078: how it is paid; D-100: the share; docs/ECONOMY.md section 6). Same
-- shape as OfflineEarnings.Rules (shared/Logic/OfflineEarnings.luau), which
-- holds the rules.
export type OfflineRules = {
	share: number, -- of what the staff earn a minute with nobody at the counters
	maxSeconds: number, -- time away counted at most
	minSeconds: number, -- away for less pays nothing
}

-- Cinema stars (D-082, PROPOSED; docs/33-CINEMA-STARS.md): decorations add
-- appeal, appeal gives stars, stars make every sale pay more. Same shape as
-- Appeal.Rules (shared/Logic/Appeal.luau), which holds the rules.
export type AppealStep = {
	upTo: number, -- a decoration priced up to this (inclusive) ...
	points: number, -- ... adds this much appeal
}
export type AppealRules = {
	tabs: { string }, -- build mode tabs whose items add appeal
	perKind: number, -- copies of one item that count
	byPrice: { AppealStep }, -- from the cheapest step up
	award: number, -- a statue won from a late goal (D-093)
	stars: { number }, -- appeal for star 1, 2, 3 ...
	bonusPerStar: number, -- each star: every ticket and snack sale pays this share more
}

export type Config = {
	-- Economy
	TICKET_BASE_PRICE: number,
	TICKET_PRICE_PER_LEVEL: number,
	SnackMenu: SnackMenu, -- what the snack bar sells and who buys it (D-032)

	-- Service feel (D-018)
	SNACK_HOLD_SECONDS: number, -- hold E this long to scoop popcorn; 0 = tap
	ServiceSounds: ServiceSounds,

	-- Guests (D-021: seats bring guests; D-100: a new cinema's crowd grows)
	Crowd: CrowdRules,
	HudReveal: HudRevealRules, -- a new player's HUD starts almost empty (D-100)
	GOAL_GAP_SECONDS: number, -- between two goals done, so each reward is read (D-100)
	SHOW_CYCLE_SECONDS: number, -- at a full crowd each seat brings one guest per cycle: a guest every SHOW_CYCLE_SECONDS / seats
	MIN_GUEST_SEATS: number, -- walk-ins: a cinema with fewer seats still gets guests as if it had this many
	GUEST_QUEUE_MAX: number, -- most guests in the ticket line; a crowded lobby holds fewer (Build.lineRoom)
	GUEST_STREET_MAX: number, -- most guests on their way in from the street at once (D-070; GuestQueue streetMax)
	SNACK_PATIENCE_SECONDS: number, -- a ticket holder gives up on the snack after this long (later in a new cinema: Crowd.patience)

	-- Showtimes and cleaning (D-028, PROPOSED; docs/07-SHOWTIMES.md)
	FILM_SECONDS: number, -- the film at the end of each SHOW_CYCLE_SECONDS show; the doors are open before it
	SHOW_STAGGER: { number }, -- when each screen's shows start, as a share of a show, in the order screens were placed
	WALK_TO_SEAT_SECONDS: number, -- a guest counts as at their seat this long after leaving the snack line, drawn or not
	LATE_SEATING_SECONDS: number, -- nobody sits down in a film's last seconds: they wait by the seat for the next show
	CLEAN_HOLD_SECONDS: number, -- hold E this long on a seat with trash to clean it
	FILM_TITLES: { string }, -- fictional films (D-002): each screen plays the ones its cinema owns, in this order
	OPENING_FILMS: { string }, -- the films a new save owns (D-083); the others come with goals (Logic/GoalChain)
	FILM_COMEBACK_SECONDS: number, -- a film doesn't come back on any screen this soon if another can play (Logic/FilmLoop)
	FILM_PICK_LEAD_SECONDS: number, -- the server picks each show's film this long before its doors open

	-- Films on the screens and projectors (D-033; docs/12-PROJECTOR-AND-FILMS.md)
	FILM_FPS: number, -- frames a second of a moving film: a flip-book look, and cheap
	FILM_ANIMATED_SCREENS: number, -- films move on at most this many screens per player (the nearest in view)
	FILM_DRAW_DISTANCE: number, -- studs: nearer screens show the film (moving or a still), farther ones the title card
	PROJECTOR_THROW: number, -- studs: the farthest screen a projector lights
	PROJECTOR_SPIN_DISTANCE: number, -- studs: projectors farther from the camera keep their reels still

	PLAYER_WALK_SPEED: number, -- studs a second: every player's character (Roblox's default is 16)
	PLAYER_SPRINT_SPEED: number, -- studs a second while Shift is held or the RUN button is on (SprintController)
	AVATAR_HEIGHT_MIN: number, -- studs: shorter players' avatars are scaled up to this (Plots, D-042)
	AVATAR_HEIGHT_MAX: number, -- studs: taller ones are scaled down to this; in between, as they are
	GUEST_WALK_SPEED: number,
	GUEST_WALK_IN_SECONDS: number, -- a new guest walks in from the street (GuestNpcs) and can't buy a ticket before this
	STAFF_WALK_SPEED: number, -- the cleaner hurries from seat to seat (from level 6, faster: Upgrades.Cleaner.walkSpeeds)
	MAX_GUEST_NPCS_PER_PLOT: number, -- visual cap for phones; the economy keeps counting
	LEGENDARY_SCALE: number, -- only for the avatar stand-in if a Legendary creature fails to build
	RarityTiers: { RarityTier },
	LegendaryLuck: LegendaryLuck,
	StarWait: StarWaitRules,
	Headliner: HeadlinerRules,
	Photos: PhotoRules,
	GuestOutfits: GuestOutfits,

	-- Plots (each player owns one cinema on a shared server)
	PLOT_COUNT: number, -- greybox plots to build; set the server's max players to the same number
	Land: LandParams, -- land you can expand (D-016, D-017)

	-- Interaction
	INTERACT_COOLDOWN_SECONDS: number,
	INTERACT_MAX_DISTANCE: number,

	-- Saving
	AUTOSAVE_INTERVAL_SECONDS: number,

	-- While you're away (D-023, D-078, D-100; Systems/OfflineEarnings)
	OfflineEarnings: OfflineRules,

	-- Cinema stars (D-082; Systems/Appeal)
	Appeal: AppealRules,

	Upgrades: { [string]: UpgradeDef },

	-- Gamepasses (D-059, docs/26-GAMEPASSES.md): the Shop's cards, in order.
	Passes: { PassDef },
	PASS_CHECK_SECONDS: number, -- the server asks Roblox again this often whether each player owns each pass
}

local Upgrades: { [string]: UpgradeDef } = {
	TicketBooth = {
		id = "TicketBooth",
		displayName = "Ticket Booth",
		prices = Balance.prices.TicketBooth,
		maxLevel = 10,
		order = 1,
		category = "Counter",
	},
	-- The snack menu (D-032, docs/11-SNACK-MENU.md): what each item sells
	-- for is in SnackMenu below.
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn",
		prices = Balance.prices.PopcornMachine,
		maxLevel = 10,
		order = 1,
		category = "Menu",
	},
	Soda = {
		id = "Soda",
		displayName = "Soda",
		prices = Balance.prices.Soda, -- the first puts it on the menu
		maxLevel = 5,
		order = 2,
		category = "Menu",
	},
	HotDog = {
		id = "HotDog",
		displayName = "Hot Dog",
		prices = Balance.prices.HotDog,
		maxLevel = 5,
		order = 3,
		category = "Menu",
	},
	Nachos = {
		id = "Nachos",
		displayName = "Nachos",
		prices = Balance.prices.Nachos,
		maxLevel = 5,
		order = 4,
		category = "Menu",
	},
	Wings = {
		id = "Wings",
		displayName = "Wings",
		prices = Balance.prices.Wings,
		maxLevel = 5,
		order = 5,
		category = "Menu",
	},
	-- Staff (D-022): docs/ECONOMY.md section 4 has the numbers and why;
	-- the lists are in Balance, tests/StaffWork.spec.luau checks them.
	Cashier = {
		id = "Cashier",
		displayName = "Cashier",
		prices = Balance.prices.Cashier,
		maxLevel = 10,
		order = 3,
		category = "Staff",
		rates = Balance.staffRates.Cashier, -- tickets a minute
	},
	SnackWorker = {
		id = "SnackWorker",
		displayName = "Snack Worker",
		prices = Balance.prices.SnackWorker,
		maxLevel = 10,
		order = 4,
		category = "Staff",
		rates = Balance.staffRates.SnackWorker, -- snack orders a minute
	},
	Cleaner = {
		id = "Cleaner",
		displayName = "Cleaner",
		prices = Balance.prices.Cleaner,
		maxLevel = 10,
		order = 5,
		category = "Staff",
		rates = Balance.staffRates.Cleaner, -- seats cleaned a minute
		-- Studs a second (D-072): levels 1 to 5 walk at STAFF_WALK_SPEED, so
		-- the first hour is the same; from level 6 each level walks 1.6 faster,
		-- up to a player's walk (24) at level 10. At 16 a top cleaner spent
		-- the whole of each seat walking to it and cleaned about 57 seats a
		-- minute in a 4-screen cinema whose guests leave 76.8 (PR 72's
		-- Studio test): sales fell to about 59 a minute. At 24 it keeps up
		-- (tools sim, calibrated to that test: 75 a minute after 10 minutes).
		walkSpeeds = { 16, 16, 16, 16, 16, 17.6, 19.2, 20.8, 22.4, 24 },
	},
	-- "Bigger Lobby" is gone (D-027): the ticket line is as long as the lobby
	-- you leave free in build mode. Save v3 refunded its levels (ProfileSchema).
}

-- The snack menu (D-032, docs/11-SNACK-MENU.md; numbers from
-- tools/economy-sim.luau). A guest who buys a ticket is hungry or not; a
-- hungry guest craves one food (by weight) and orders it if you sell it,
-- else takes popcorn (settleShare) or nothing; a food order adds a soda
-- (drinkAddOn) once soda is on the menu. The roll is Logic/SnackOrders.
local SnackItems: { SnackItem } = {
	{
		id = "Popcorn",
		name = "Popcorn",
		plural = "popcorn",
		upgrade = "PopcornMachine",
		craving = 50,
		basePrice = 3, -- $3 + $1 a Popcorn Machine level, as before the menu
		pricePerLevel = 1,
		starter = true,
	},
	{
		id = "Soda",
		name = "Soda",
		plural = "sodas",
		upgrade = "Soda",
		craving = 0, -- the drink: half of food orders add one
		basePrice = 4,
		pricePerLevel = 1,
	},
	{
		id = "HotDog",
		name = "Hot Dog",
		plural = "hot dogs",
		upgrade = "HotDog",
		craving = 24,
		basePrice = 14,
		pricePerLevel = 2,
	},
	{
		id = "Nachos",
		name = "Nachos",
		plural = "nachos",
		upgrade = "Nachos",
		craving = 16,
		basePrice = 20,
		pricePerLevel = 3,
	},
	{
		id = "Wings",
		name = "Wings",
		plural = "wings",
		upgrade = "Wings",
		craving = 10, -- the premium item
		basePrice = 32,
		pricePerLevel = 5,
	},
}

local SnackMenu: SnackMenu = {
	hungryShare = 0.75,
	settleShare = 0.5,
	drinkAddOn = 0.5,
	items = SnackItems,
}

-- Decisions D-010, D-045 and D-094. Weights per 4,000 guests: Legendary 10
-- (1 in 400), Mythic 1 (1 in 4,000). D-094 [Release, built early] turns on
-- Rare (220: 1 in 18) and Epic (70: 1 in 57) at half of D-045's weights (440
-- and 140): a full screen brings about one Rare a minute and one Epic every
-- three, four full screens four times as many, and only two Rares and two
-- Epics (D-096) exist of the seven and five planned: at full weight you
-- would tire of them. Common gives up their share, never the stars. A tier
-- with a weight needs a creature in Creatures/init.luau (tests/Rarity.spec).
-- Keep the list from the most common to the rarest: the luck rules count a
-- later tier as at least as good (Logic/Rarity).
local RarityTiers: { RarityTier } = {
	{ id = "Common", weight = 3699, payMultiplier = 1, announce = false },
	{ id = "Rare", weight = 220, payMultiplier = 2, announce = false },
	{ id = "Epic", weight = 70, payMultiplier = 5, announce = false },
	{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
	{ id = "Mythic", weight = 1, payMultiplier = 50, announce = true },
}

-- D-062 (docs/28-GUEST-OUTFITS.md): 26 free items made by Roblox, all
-- checked on Roblox's catalog (creator Roblox, price 0): the classic clothes
-- new Roblox accounts wore and ten hairstyles, none over 2,000 triangles
-- (PR 64 Studio test). Colours are each item's main colours as they look in
-- the game, matched in that test against guests wearing them, front and
-- back: they paint seated figures (D-055), so a guest who turns into one
-- looks the same. No brands or characters (D-011).
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local GuestOutfits: GuestOutfits = {
	shirts = {
		{
			id = 398634295,
			name = "Pastel Starburst Top with Gray Jacket",
			color = rgb(174, 167, 159),
			long = true,
		},
		{ id = 382537085, name = "I <3 Pizza Shirt", color = rgb(70, 90, 105), long = true },
		{ id = 382538059, name = "Green Jersey", color = rgb(44, 85, 46), long = false },
		{ id = 398633584, name = "Denim Jacket with White Hoodie", color = rgb(170, 190, 192), long = true },
		{ id = 382538295, name = "Guitar Tee with Black Jacket", color = rgb(52, 46, 42), long = true },
		{
			id = 144076436,
			name = "Grey Striped Shirt with Denim Jacket",
			color = rgb(16, 80, 103),
			long = true,
		},
		{ id = 382537702, name = "Teal Shirt", color = rgb(16, 210, 166), long = false },
		{ id = 398635081, name = "Blue Plaid Shirt", color = rgb(48, 62, 140), long = false },
		{ id = 144076358, name = "Blue and Black Motorcycle Shirt", color = rgb(38, 32, 30), long = false },
	},
	pants = {
		{
			id = 398633812,
			name = "Black Jeans with White Shoes",
			color = rgb(20, 20, 20),
			shoes = rgb(210, 210, 210),
			shorts = false,
		},
		{
			id = 398635338,
			name = "Ripped Skater Pants",
			color = rgb(18, 18, 18),
			shoes = rgb(21, 197, 207),
			shorts = false,
		},
		{
			id = 398634487,
			name = "Beautiful You Jeans",
			color = rgb(22, 52, 82),
			shoes = rgb(190, 190, 190),
			shorts = false, -- denim to below the knee
		},
		{
			id = 382537950,
			name = "Jean Shorts with White Shoes",
			color = rgb(26, 44, 66),
			shoes = rgb(170, 165, 195),
			shorts = true,
		},
		{
			id = 382538503,
			name = "Black Jeans with Sneakers",
			color = rgb(34, 34, 34),
			shoes = rgb(36, 66, 60),
			shorts = false,
		},
		{
			id = 382537806,
			name = "Jean Shorts",
			color = rgb(100, 124, 152),
			shoes = rgb(20, 20, 20),
			shorts = true,
		},
		{
			id = 144076760,
			name = "Dark Green Jeans",
			color = rgb(24, 32, 28),
			shoes = rgb(200, 200, 205),
			shorts = false,
		},
	},
	-- Triangles each, measured close up in the PR 64 Studio test (a guest's
	-- body is about 5,200): about 1,090 on average, 980 a guest with the
	-- bald ones. That test swapped three for the spares on the sheet: Brown
	-- Hair (its texture is gone from Roblox: it showed black and logged an
	-- error), Colorful Braids (2,460) and Orange Beanie (2,220).
	hair = {
		{ id = 3814474927, name = "Cool Side Shave", color = rgb(28, 28, 34), long = false }, -- 600
		{ id = 63690008, name = "Pal Hair", color = rgb(148, 98, 28), long = false }, -- 1,570
		{ id = 376524487, name = "Blonde Spiked Hair", color = rgb(208, 170, 40), long = false }, -- 590
		{ id = 376526888, name = "Straight Blonde Hair", color = rgb(214, 190, 84), long = true }, -- 1,050
		{ id = 376527350, name = "Black Ponytail", color = rgb(24, 26, 41), long = true }, -- 930
		{ id = 2956239660, name = "Belle Of Belfast Long Red Hair", color = rgb(173, 43, 26), long = true }, -- 1,330
		{ id = 376548738, name = "Brown Charmer Hair", color = rgb(92, 42, 30), long = false }, -- 1,980
		{ id = 7193450455, name = "Curly Afro - Black", color = rgb(32, 30, 32), long = false }, -- 1,000
		{ id = 451220849, name = "Lavender Updo", color = rgb(190, 150, 215), long = false }, -- 1,070
		{ id = 451221329, name = "True Blue Hair", color = rgb(30, 50, 150), long = false }, -- 800
	},
	hairShare = 0.9, -- 1 guest in 10 is bald
	skinTones = {
		Color3.fromRGB(255, 224, 189),
		Color3.fromRGB(234, 192, 134),
		Color3.fromRGB(198, 134, 66),
		Color3.fromRGB(141, 85, 36),
		Color3.fromRGB(96, 57, 32),
	},
	-- Plain "clothes": for guests if the shirt or pants list above is empty,
	-- or if their outfit can't load (GuestNpcs).
	clothingColors = {
		Color3.fromRGB(196, 40, 28),
		Color3.fromRGB(13, 105, 172),
		Color3.fromRGB(40, 127, 71),
		Color3.fromRGB(245, 205, 48),
		Color3.fromRGB(98, 37, 209),
		Color3.fromRGB(27, 42, 53),
		Color3.fromRGB(242, 243, 243),
		Color3.fromRGB(255, 102, 204),
	},
}

-- D-017 (PROPOSED): 4 x 4 tiles of 32 studs, start on the 2 x 2 at the front
-- centre (row 1 is the street side). Prices: D-100.
local Land: LandParams = {
	cols = 4,
	rows = 4,
	tileSize = 32,
	startTiles = {
		{ col = 2, row = 1 },
		{ col = 3, row = 1 },
		{ col = 2, row = 2 },
		{ col = 3, row = 2 },
	},
	prices = Balance.landPrices,
}

-- From the Creator Store's partner libraries (Pro Sound Effects, APM Music),
-- which are free to use in any Roblox game. Picked by name and length, not by
-- ear: swap any that sound wrong in a playtest. Each plays at its counter.
local ServiceSounds: ServiceSounds = {
	ticketSale = "rbxassetid://9113728625", -- "Cash Register 1 (SFX)", Pro Sound Effects, 1.1 s
	snackServe = "rbxassetid://9119669618", -- "Suction Pop 6 (SFX)", Pro Sound Effects, 0.3 s: a cork pop
	legendary = "rbxassetid://1844584807", -- "Glamour Fanfare 4", APM Music, 3.7 s (played quieter: ServiceFxController)
	cleanSeat = "rbxassetid://9113596014", -- "Brush Scrub Rubbing On Wood 3 (SFX)", Pro Sound Effects, 0.9 s
}

-- Fictional, D-002. Check them against real films before launch. The
-- second reel (D-073) is shuffled in with the first. They are ids too (a
-- save lists the films it won by title, D-083): never rename one.
local FILM_TITLES: { string } = {
	"Popcorn Planet 3",
	"Captain Shush",
	"The Popcorn Heist",
	"Rex Can't Reach",
	"Night of the Sticky Floor",
	"One Adult, Please",
	"The Last Usher",
	"Don't Feed the Shark",
	"Ciak Ciak in Space",
	"The Butter Did It",
	"Love in Row F",
	"Rescue Me Later",
	"Revenge of the Nachos",
	"Granny's Grand Prix",
}

-- Film unlocks (D-083, PROPOSED; docs/34-FILM-UNLOCKS.md): a new save owns
-- these 6, each a different kind (space adventure, superhero, dinosaur,
-- beach film, fairy tale, monster movie) in a different lettering; the
-- other 8 come with goals in about the first hour (GoalChain, film =).
-- Saves from before D-083 own all 14 (ProfileSchema, version 18).
local OPENING_FILMS: { string } = {
	"Popcorn Planet 3",
	"Captain Shush",
	"Rex Can't Reach",
	"Don't Feed the Shark",
	"Rescue Me Later",
	"Revenge of the Nachos",
}

-- The gamepasses (D-059): 2x Cash and Star Paint, Andres's pick. Ids are
-- the passes on Roblox (created 2026-12-25, not on sale until Andres says
-- so: the Shop shows OFF SALE until then); 0 would mean "not on Roblox yet"
-- (SOON). Prices are Robux defaults; the Shop shows Roblox's own price.
local Passes: { PassDef } = {
	{
		key = "DoubleCash",
		id = 2132961525,
		name = "2x Cash",
		pitch = "Every ticket and snack pays double, offline too.",
		icon = "coin",
		mark = "2X",
		price = 249,
		cashMultiplier = 2,
	},
	{
		-- Its finishes are the ones marked pass = "StarPaint" in BuildCatalog.
		key = "StarPaint",
		id = 2133069019,
		name = "Star Paint",
		pitch = "Foil, neon, glass and hologram paint for your cinema.",
		icon = "palette",
		badge = "sparkle",
		price = 149,
	},
}

local Config: Config = {
	TICKET_BASE_PRICE = 5,
	TICKET_PRICE_PER_LEVEL = 2,
	SnackMenu = SnackMenu,

	SNACK_HOLD_SECONDS = 0.5,
	ServiceSounds = ServiceSounds,

	Crowd = Balance.crowd,
	HudReveal = Balance.reveal,
	GOAL_GAP_SECONDS = Balance.goalGapSeconds,
	SHOW_CYCLE_SECONDS = 75, -- docs/ECONOMY.md: 40 s of film + about 35 s getting in, out and cleaning
	MIN_GUEST_SEATS = 4,
	GUEST_QUEUE_MAX = 12,
	-- Guests walking in don't take the line's places (D-070), so this caps
	-- them instead: 4 full screens bring a guest every 0.78 s, and a long way
	-- in from the street to the booth takes up to about 25 s (the showcase:
	-- about 12). Only a number in the economy: drawing stays capped by
	-- MAX_GUEST_NPCS_PER_PLOT, so the frame rate doesn't change.
	GUEST_STREET_MAX = 32,
	SNACK_PATIENCE_SECONDS = 30,

	FILM_SECONDS = 40, -- docs/ECONOMY.md: so the doors are open for the first 35 s of each show
	SHOW_STAGGER = { 0, 0.5, 0.25, 0.75 }, -- the 2nd screen half a show after the 1st, the 3rd and 4th a quarter
	WALK_TO_SEAT_SECONDS = 5,
	LATE_SEATING_SECONDS = 10, -- a playtest knob: so a seat cleaned as a film ends stays clean for the next show
	CLEAN_HOLD_SECONDS = 0.4, -- a playtest knob: long enough to feel like a job, short enough for 24 seats
	FILM_TITLES = FILM_TITLES,
	OPENING_FILMS = OPENING_FILMS,
	-- 4 minutes: a premiere isn't followed by the same film when its
	-- screen's loop gets to it, and 2 screens never play one film close
	-- together. Under PR 82's 243.75 s (4 screens, 14 films), so a save with
	-- every film sees just the films it saw before D-083.
	FILM_COMEBACK_SECONDS = 240,
	FILM_PICK_LEAD_SECONDS = 5, -- over a second of replication to spare: no sign shows a gap

	FILM_FPS = 15,
	FILM_ANIMATED_SCREENS = 2, -- 6 plots x 4 screens could otherwise be 24 films at once
	FILM_DRAW_DISTANCE = 220,
	PROJECTOR_THROW = 140,
	PROJECTOR_SPIN_DISTANCE = 120,

	-- Andres's playtest (2026-12-07): 16 felt slow. 24 crosses the 128-stud plot in about 5 s.
	PLAYER_WALK_SPEED = 24,
	-- Playtest #2 (2026-12-08): the walk is fine, and a sprint on Shift (a RUN
	-- button on phones) for longer trips: 1.5 times the walk, the plot in
	-- about 3.5 s (D-049). A first guess: tune after a playtest.
	PLAYER_SPRINT_SPEED = 36,
	-- Andres's pick (D-042): avatars 5 to 6 studs tall fit 10-stud walls and
	-- stand about as tall as the guests (5.1 to 5.7); a full-size one is 6.6.
	AVATAR_HEIGHT_MIN = 5,
	AVATAR_HEIGHT_MAX = 6,
	GUEST_WALK_SPEED = 10,
	-- About the walk from where a guest appears on the street to the cinema's
	-- door (Greybox's street paths: 4 to 7 s at GUEST_WALK_SPEED).
	GUEST_WALK_IN_SECONDS = 6,
	STAFF_WALK_SPEED = 16,
	MAX_GUEST_NPCS_PER_PLOT = 20,
	LEGENDARY_SCALE = 1.5,
	RarityTiers = RarityTiers,
	-- With a star (Legendary or Mythic) at 1 in 364, 77% of new players would
	-- meet none in their first 10 minutes. New saves get their first Legendary
	-- between tickets 45 and 60 (about minutes 8 to 10 since D-100, once the
	-- first creatures have come: Balance.crowd.tiersFrom) and their second
	-- (D-067) between tickets 270 and 330, or 15 minutes after the first if
	-- that is sooner: about minute 23 whether you sell fast or by hand (the
	-- 2026-12-24 playtest met no star from minute 4 to 33). None comes by luck
	-- between those two, so each is a moment of its own (D-100). Nobody waits
	-- more than 1,000 guests for a star (the average gap is about 340, so a
	-- Legendary comes about 1 in 372 guests: D-045).
	LegendaryLuck = {
		tier = "Legendary",
		newSaveTickets = 100,
		firstFrom = 45,
		firstBy = 60,
		secondFrom = 270,
		secondBy = 330,
		secondAfterMinutes = 15,
		cap = 1000,
	},

	-- D-103 (Andres's playtest of 2026-12-27): the walrus walked in
	-- behind the building grid. A star waits outside until its owner is out of
	-- build mode, and the banner of a cinema star, mostly earned there, has
	-- its 4 seconds, the goal's reward and the next goal behind it first.
	StarWait = {
		settleSeconds = 3,
		bannerSeconds = 20,
		maxSeconds = 120,
	},

	-- D-103 (Andres's playtest of 2026-12-27): the Pellicano is no
	-- gift any more. A new save meets the walrus and Stellina first
	-- (Creatures' order); he comes once the cinema has 3 cinema stars, about
	-- minute 35 for a player who follows the goals (docs/24-GOALS.md).
	Headliner = {
		species = "CiakCiakPellicano",
		gold = "GoldenPellicano",
		tier = "Legendary",
		stars = 3,
		goal = "stars3",
	},

	-- D-103 (Andres's pick of 2026-12-27, "Catch it on camera";
	-- docs/38-STAR-PHOTOS.md): a star stops on the red carpet for its photo,
	-- then buys its ticket. The first star's ticket pays for a new cinema's
	-- Cashier, so it never waits long (D-100's pace). PROPOSED numbers: edit
	-- them here only.
	Photos = {
		shots = 3,
		comeSeconds = 30,
		waitSeconds = 45,
		shortWaitSeconds = 20,
		shootSeconds = 25,
		byeSeconds = 1.6,
		firstRest = 1.4,
		rest = { 1, 2 },
		idleRest = { 3, 5 },
		graceSeconds = 0.06,
		lagSeconds = 1,
		silverVisits = 3,
		goldVisits = 10,
		appealPerStar = 10,
		tapStuds = 45,
	},
	GuestOutfits = GuestOutfits,

	PLOT_COUNT = 6, -- on the island map, each on a 192 x 192 lot (D-034, Logic/IslandLayout)
	Land = Land,

	INTERACT_COOLDOWN_SECONDS = 0.35,
	INTERACT_MAX_DISTANCE = 14,

	AUTOSAVE_INTERVAL_SECONDS = 60,

	OfflineEarnings = Balance.offline,

	-- D-082 (PROPOSED, Andres's to change): cinema stars. The starter
	-- cinema's gifts make 130 appeal; all 25 decorations 4 times make 2,140.
	-- D-100: the first star takes 120 more (about $280 of decorations, a goal
	-- of its own at about minute 14; it took any 2 decorations before, at
	-- minute 4), and the others move up with it. tools/economy-sim holds a
	-- copy (tests/Appeal.spec.luau keeps the two the same). PROPOSED numbers:
	-- edit them here and in the sim.
	Appeal = {
		tabs = { "Lights", "Decor" },
		perKind = 4,
		byPrice = {
			{ upTo = 15, points = 5 },
			{ upTo = 35, points = 10 },
			{ upTo = 60, points = 15 },
			{ upTo = 90, points = 20 },
			{ upTo = 150, points = 25 },
			{ upTo = 250, points = 30 },
			{ upTo = 400, points = 40 },
			{ upTo = 600, points = 50 },
			{ upTo = math.huge, points = 100 },
		},
		award = 100, -- D-093: an award adds as much as the priciest decoration
		stars = { 250, 450, 750, 1100, 1500 },
		bonusPerStar = 0.05,
	},

	Upgrades = Upgrades,

	Passes = Passes,
	-- Cheap: Roblox keeps its own answers. Also how soon a free trial that
	-- ended stops counting (no event says so) and a purchase made in
	-- Roblox's own Shop menu starts.
	PASS_CHECK_SECONDS = 60,
}

for _, def in Upgrades do
	table.freeze(def.prices)
	if def.rates then
		table.freeze(def.rates)
	end
	if def.walkSpeeds then
		table.freeze(def.walkSpeeds)
	end
end
table.freeze(Upgrades)
for _, pass in Passes do
	table.freeze(pass)
end
table.freeze(Passes)
for _, item in SnackItems do
	table.freeze(item)
end
table.freeze(SnackItems)
table.freeze(SnackMenu)
for _, tier in RarityTiers do
	table.freeze(tier)
end
table.freeze(RarityTiers)
table.freeze(Config.LegendaryLuck)
table.freeze(Config.Headliner)
table.freeze(Config.Photos.rest)
table.freeze(Config.Photos.idleRest)
table.freeze(Config.Photos)
table.freeze(Config.OfflineEarnings)
for _, step in Config.Appeal.byPrice do
	table.freeze(step)
end
table.freeze(Config.Appeal.byPrice)
table.freeze(Config.Appeal.tabs)
table.freeze(Config.Appeal.stars)
table.freeze(Config.Appeal)
local function freezeItems(list: { any })
	for _, item in list do
		table.freeze(item)
	end
	table.freeze(list)
end
freezeItems(GuestOutfits.shirts)
freezeItems(GuestOutfits.pants)
freezeItems(GuestOutfits.hair)
table.freeze(GuestOutfits.skinTones)
table.freeze(GuestOutfits.clothingColors)
table.freeze(GuestOutfits)
table.freeze(ServiceSounds)
table.freeze(FILM_TITLES)
table.freeze(OPENING_FILMS)
table.freeze(Config.SHOW_STAGGER)
for _, tile in Land.startTiles do
	table.freeze(tile)
end
table.freeze(Land.startTiles)
table.freeze(Land.prices)
table.freeze(Land)
table.freeze(Config.Crowd.tiersFrom)
table.freeze(Config.Crowd.hello)
table.freeze(Config.Crowd)
table.freeze(Config.HudReveal)
return table.freeze(Config)
