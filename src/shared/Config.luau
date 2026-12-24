--!strict
-- Tunable gameplay numbers (the "balance sheet" in code form).
-- Replicated to clients, so nothing secret goes here. The client may READ
-- these to show prices, but the server never trusts a price the client sends.

export type UpgradeDef = {
	id: string,
	displayName: string,
	baseCost: number,
	costGrowth: number, -- cost multiplier per level already owned
	maxLevel: number,
	order: number, -- where its row goes in its section of the Upgrades panel
	-- Staff (D-022, docs/ECONOMY.md section 5): level 1 hires them, levels 2
	-- to 10 train them. They work at rateBase jobs a minute, plus
	-- ratePerLevel for each level past the first. No wages.
	-- Menu (D-032, docs/11-SNACK-MENU.md): level 1 puts the snack on the
	-- menu, each level after it raises its price (SnackMenu below). Popcorn
	-- (the Popcorn Machine) is on the menu from the start: its levels only
	-- raise its price.
	category: ("Counter" | "Menu" | "Staff")?,
	rateBase: number?,
	ratePerLevel: number?,
}

export type RarityTier = {
	id: string,
	weight: number, -- relative chance; 0 = off until that tier has creatures
	payMultiplier: number, -- ticket and snack price multiplier
	announce: boolean, -- a star: tell the whole server and roll out the red carpet (D-045)
}

export type GuestOutfits = {
	-- Marketplace asset IDs picked by the team (see docs/04-BUILDING-A-PLOT.md).
	-- Empty lists are fine: guests then wear plain coloured "clothes".
	shirts: { number },
	pants: { number },
	faces: { number },
	hair: { number },
	skinTones: { Color3 },
	clothingColors: { Color3 },
}

-- Same shape as LandGrid.Params (shared/Logic/LandGrid.luau).
export type LandParams = {
	cols: number,
	rows: number,
	tileSize: number, -- studs per tile side
	startTiles: { { col: number, row: number } }, -- owned by everyone from the start
	baseCost: number, -- price of the first purchased tile
	costGrowth: number, -- each purchase multiplies the next price by this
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
-- bad-luck cap (D-039). To test other numbers in Studio, edit this file's
-- line between plays: a require from the command bar gets its own copy of
-- Config, not the running game's.
export type LegendaryLuck = {
	tier: string,
	newSaveTickets: number,
	firstFrom: number,
	firstBy: number,
	cap: number,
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

export type Config = {
	-- Economy
	TICKET_BASE_PRICE: number,
	TICKET_PRICE_PER_LEVEL: number,
	SnackMenu: SnackMenu, -- what the snack bar sells and who buys it (D-032)

	-- Service feel (D-018)
	SNACK_HOLD_SECONDS: number, -- hold E this long to scoop popcorn; 0 = tap
	ServiceSounds: ServiceSounds,

	-- Guests (D-021: seats bring guests)
	SHOW_CYCLE_SECONDS: number, -- each seat brings one guest per cycle: a guest every SHOW_CYCLE_SECONDS / seats
	MIN_GUEST_SEATS: number, -- walk-ins: a cinema with fewer seats still gets guests as if it had this many
	GUEST_QUEUE_MAX: number, -- most guests in the ticket line; a crowded lobby holds fewer (Build.lineRoom)
	SNACK_PATIENCE_SECONDS: number, -- a ticket holder gives up on the snack after this long

	-- Showtimes and cleaning (D-028, PROPOSED; docs/07-SHOWTIMES.md)
	FILM_SECONDS: number, -- the film at the end of each SHOW_CYCLE_SECONDS show; the doors are open before it
	SHOW_STAGGER: { number }, -- when each screen's shows start, as a share of a show, in the order screens were placed
	WALK_TO_SEAT_SECONDS: number, -- a guest counts as at their seat this long after leaving the snack line, drawn or not
	LATE_SEATING_SECONDS: number, -- nobody sits down in a film's last seconds: they wait by the seat for the next show
	CLEAN_HOLD_SECONDS: number, -- hold E this long on a seat with trash to clean it
	FILM_TITLES: { string }, -- fictional films (D-002): each show plays the next one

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
	STAFF_WALK_SPEED: number, -- the cleaner hurries from seat to seat
	MAX_GUEST_NPCS_PER_PLOT: number, -- visual cap for phones; the economy keeps counting
	LEGENDARY_SCALE: number, -- only for the avatar stand-in if a Legendary creature fails to build
	RarityTiers: { RarityTier },
	LegendaryLuck: LegendaryLuck,
	GuestOutfits: GuestOutfits,

	-- Plots (each player owns one cinema on a shared server)
	PLOT_COUNT: number, -- greybox plots to build; set the server's max players to the same number
	Land: LandParams, -- land you can expand (D-016, D-017)

	-- Interaction
	INTERACT_COOLDOWN_SECONDS: number,
	INTERACT_MAX_DISTANCE: number,

	-- Saving
	AUTOSAVE_INTERVAL_SECONDS: number,

	Upgrades: { [string]: UpgradeDef },

	-- Gamepasses (D-059, docs/26-GAMEPASSES.md): the Shop's cards, in order.
	Passes: { PassDef },
	PASS_CHECK_SECONDS: number, -- the server asks Roblox again this often whether each player owns each pass
}

local Upgrades: { [string]: UpgradeDef } = {
	TicketBooth = {
		id = "TicketBooth",
		displayName = "Ticket Booth",
		baseCost = 50,
		costGrowth = 1.6,
		maxLevel = 10,
		order = 1,
		category = "Counter",
	},
	-- The snack menu (D-032, docs/11-SNACK-MENU.md): what each item sells
	-- for is in SnackMenu below.
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn",
		baseCost = 40,
		costGrowth = 1.5,
		maxLevel = 10,
		order = 1,
		category = "Menu",
	},
	Soda = {
		id = "Soda",
		displayName = "Soda",
		baseCost = 150, -- puts it on the menu
		costGrowth = 1.6,
		maxLevel = 5,
		order = 2,
		category = "Menu",
	},
	HotDog = {
		id = "HotDog",
		displayName = "Hot Dog",
		baseCost = 500,
		costGrowth = 1.6,
		maxLevel = 5,
		order = 3,
		category = "Menu",
	},
	Nachos = {
		id = "Nachos",
		displayName = "Nachos",
		baseCost = 3000,
		costGrowth = 1.6,
		maxLevel = 5,
		order = 4,
		category = "Menu",
	},
	Wings = {
		id = "Wings",
		displayName = "Wings",
		baseCost = 25000,
		costGrowth = 1.6,
		maxLevel = 5,
		order = 5,
		category = "Menu",
	},
	-- Staff (D-022): docs/ECONOMY.md section 4 has the numbers and why.
	Cashier = {
		id = "Cashier",
		displayName = "Cashier",
		baseCost = 750,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 3,
		category = "Staff",
		-- Tickets a minute (55 at level 10). 10 since D-054: the first
		-- hire keeps the starter cinema's 12 seats full (9.6 a minute);
		-- at D-022's 6 a cinema left alone kept over a third of them empty.
		rateBase = 10,
		ratePerLevel = 5,
	},
	SnackWorker = {
		id = "SnackWorker",
		displayName = "Snack Worker",
		baseCost = 1000,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 4,
		category = "Staff",
		rateBase = 5, -- popcorn a minute (41 at level 10)
		ratePerLevel = 4,
	},
	Cleaner = {
		id = "Cleaner",
		displayName = "Cleaner",
		baseCost = 400,
		costGrowth = 1.45,
		maxLevel = 10,
		order = 5,
		category = "Staff",
		rateBase = 10, -- seats cleaned a minute (64 at level 10)
		ratePerLevel = 6,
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

-- Decisions D-010 and D-045. Weights per 4,000 guests. MVP: Common,
-- Legendary (10: 1 in 400) and Mythic (1: 1 in 4,000, the Golden Pellicano)
-- are on. At [Release] Rare 440 and Epic 140 come on (11% and 3.5%) and
-- Common drops to 3,409. Keep the list from the most common to the rarest:
-- the luck rules count a later tier as at least as good (Logic/Rarity).
local RarityTiers: { RarityTier } = {
	{ id = "Common", weight = 3989, payMultiplier = 1, announce = false },
	{ id = "Rare", weight = 0, payMultiplier = 2, announce = false },
	{ id = "Epic", weight = 0, payMultiplier = 5, announce = false },
	{ id = "Legendary", weight = 10, payMultiplier = 15, announce = true },
	{ id = "Mythic", weight = 1, payMultiplier = 50, announce = true },
}

local GuestOutfits: GuestOutfits = {
	shirts = {},
	pants = {},
	faces = {},
	hair = {},
	skinTones = {
		Color3.fromRGB(255, 224, 189),
		Color3.fromRGB(234, 192, 134),
		Color3.fromRGB(198, 134, 66),
		Color3.fromRGB(141, 85, 36),
		Color3.fromRGB(96, 57, 32),
	},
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
-- centre (row 1 is the street side). Prices are a first guess for playtests.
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
	baseCost = 500,
	costGrowth = 1.5,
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

-- Fictional, D-002. Check them against real films before launch.
local FILM_TITLES: { string } = {
	"Popcorn Planet 3",
	"The Popcorn Heist",
	"Night of the Sticky Floor",
	"The Last Usher",
	"Ciak Ciak in Space",
	"Love in Row F",
	"Revenge of the Nachos",
}

-- The gamepasses (D-059, PROPOSED: Andres picks the passes and prices).
-- Ids are 0 until each pass exists on Roblox. Prices are Robux defaults.
local Passes: { PassDef } = {
	{
		key = "DoubleCash",
		id = 0,
		name = "2x Cash",
		pitch = "Every ticket and snack pays double, star guests too.",
		icon = "coin",
		mark = "2X",
		price = 249,
		cashMultiplier = 2,
	},
	{
		-- Its finishes are the ones marked pass = "StarPaint" in BuildCatalog.
		key = "StarPaint",
		id = 0,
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

	SHOW_CYCLE_SECONDS = 75, -- docs/ECONOMY.md: 40 s of film + about 35 s getting in, out and cleaning
	MIN_GUEST_SEATS = 4,
	GUEST_QUEUE_MAX = 12,
	SNACK_PATIENCE_SECONDS = 30,

	FILM_SECONDS = 40, -- docs/ECONOMY.md: so the doors are open for the first 35 s of each show
	SHOW_STAGGER = { 0, 0.5, 0.25, 0.75 }, -- the 2nd screen half a show after the 1st, the 3rd and 4th a quarter
	WALK_TO_SEAT_SECONDS = 5,
	LATE_SEATING_SECONDS = 10, -- a playtest knob: so a seat cleaned as a film ends stays clean for the next show
	CLEAN_HOLD_SECONDS = 0.4, -- a playtest knob: long enough to feel like a job, short enough for 24 seats
	FILM_TITLES = FILM_TITLES,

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
	-- between tickets 30 and 60 (about minutes 3 to 6 in the starter cinema);
	-- nobody waits more than 1,000 guests for a star (the average gap is about
	-- 340, so a Legendary comes about 1 in 372 guests: D-045).
	LegendaryLuck = { tier = "Legendary", newSaveTickets = 100, firstFrom = 30, firstBy = 60, cap = 1000 },
	GuestOutfits = GuestOutfits,

	PLOT_COUNT = 6, -- on the island map, each on a 192 x 192 lot (D-034, Logic/IslandLayout)
	Land = Land,

	INTERACT_COOLDOWN_SECONDS = 0.35,
	INTERACT_MAX_DISTANCE = 14,

	AUTOSAVE_INTERVAL_SECONDS = 60,

	Upgrades = Upgrades,

	Passes = Passes,
	-- Cheap: Roblox keeps its own answers. Also how soon a free trial that
	-- ended stops counting (no event says so) and a purchase made in
	-- Roblox's own Shop menu starts.
	PASS_CHECK_SECONDS = 60,
}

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
table.freeze(GuestOutfits.shirts)
table.freeze(GuestOutfits.pants)
table.freeze(GuestOutfits.faces)
table.freeze(GuestOutfits.hair)
table.freeze(GuestOutfits.skinTones)
table.freeze(GuestOutfits.clothingColors)
table.freeze(GuestOutfits)
table.freeze(ServiceSounds)
table.freeze(FILM_TITLES)
table.freeze(Config.SHOW_STAGGER)
for _, tile in Land.startTiles do
	table.freeze(tile)
end
table.freeze(Land.startTiles)
table.freeze(Land)
return table.freeze(Config)
