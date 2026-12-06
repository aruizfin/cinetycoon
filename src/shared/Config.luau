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
	order: number, -- where its button goes (HUD), left to right
	-- Staff (D-022, docs/ECONOMY.md section 5): level 1 hires them, levels 2
	-- to 10 train them. They work at rateBase jobs a minute, plus
	-- ratePerLevel for each level past the first. No wages.
	category: ("Counter" | "Staff")?,
	rateBase: number?,
	ratePerLevel: number?,
}

export type RarityTier = {
	id: string,
	weight: number, -- relative chance; 0 = off until that tier has creatures
	payMultiplier: number, -- ticket and snack price multiplier
	announce: boolean, -- tell the whole server when one arrives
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

export type Config = {
	-- Economy
	TICKET_BASE_PRICE: number,
	TICKET_PRICE_PER_LEVEL: number,
	SNACK_BASE_PRICE: number,
	SNACK_PRICE_PER_LEVEL: number,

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

	-- Films on the screens and projectors (D-033, PROPOSED; docs/12-PROJECTOR-AND-FILMS.md)
	FILM_FPS: number, -- frames a second of a moving film: a flip-book look, and cheap
	FILM_ANIMATED_SCREENS: number, -- films move on at most this many screens per player (the nearest in view)
	FILM_DRAW_DISTANCE: number, -- studs: nearer screens show the film (moving or a still), farther ones the title card
	PROJECTOR_THROW: number, -- studs: the farthest screen a projector lights
	PROJECTOR_SPIN_DISTANCE: number, -- studs: projectors farther from the camera keep their reels still

	GUEST_WALK_SPEED: number,
	STAFF_WALK_SPEED: number, -- the cleaner hurries from seat to seat
	MAX_GUEST_NPCS_PER_PLOT: number, -- visual cap for phones; the economy keeps counting
	LEGENDARY_SCALE: number, -- only for the avatar stand-in if a Legendary creature fails to build
	RarityTiers: { RarityTier },
	GuestOutfits: GuestOutfits,

	-- Plots (each player owns one cinema on a shared server)
	PLOT_COUNT: number, -- greybox plots to build; set the server's max players to the same number
	PLOT_SPACING: number, -- studs between greybox plot centres (plots are Land.cols * tileSize wide)
	Land: LandParams, -- land you can expand (D-016, D-017)

	-- Interaction
	INTERACT_COOLDOWN_SECONDS: number,
	INTERACT_MAX_DISTANCE: number,

	-- Saving
	AUTOSAVE_INTERVAL_SECONDS: number,

	Upgrades: { [string]: UpgradeDef },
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
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn Machine",
		baseCost = 40,
		costGrowth = 1.5,
		maxLevel = 10,
		order = 2,
		category = "Counter",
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
		rateBase = 6, -- tickets a minute (51 at level 10)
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

-- Decision D-010. MVP: only Common and Legendary are on. At [Release] the
-- target weights are Common 850, Rare 110, Epic 35, Legendary 5 (per 1000).
local RarityTiers: { RarityTier } = {
	{ id = "Common", weight = 995, payMultiplier = 1, announce = false },
	{ id = "Rare", weight = 0, payMultiplier = 2, announce = false },
	{ id = "Epic", weight = 0, payMultiplier = 5, announce = false },
	{ id = "Legendary", weight = 5, payMultiplier = 15, announce = true },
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

local Config: Config = {
	TICKET_BASE_PRICE = 5,
	TICKET_PRICE_PER_LEVEL = 2,
	SNACK_BASE_PRICE = 3,
	SNACK_PRICE_PER_LEVEL = 1,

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

	GUEST_WALK_SPEED = 10,
	STAFF_WALK_SPEED = 16,
	MAX_GUEST_NPCS_PER_PLOT = 20,
	LEGENDARY_SCALE = 1.5,
	RarityTiers = RarityTiers,
	GuestOutfits = GuestOutfits,

	PLOT_COUNT = 6,
	PLOT_SPACING = 160,
	Land = Land,

	INTERACT_COOLDOWN_SECONDS = 0.35,
	INTERACT_MAX_DISTANCE = 14,

	AUTOSAVE_INTERVAL_SECONDS = 60,

	Upgrades = Upgrades,
}

table.freeze(Upgrades)
for _, tier in RarityTiers do
	table.freeze(tier)
end
table.freeze(RarityTiers)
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
