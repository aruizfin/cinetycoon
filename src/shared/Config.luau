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

export type ServiceSounds = {
	-- Sound asset IDs ("rbxassetid://123") picked by the team from the
	-- Creator Store. Empty string = no sound yet (Decision D-018).
	ticketSale: string,
	snackServe: string,
	legendary: string,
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

	-- Guests
	GUEST_ARRIVAL_SECONDS: number,
	GUEST_QUEUE_BASE_MAX: number,
	GUEST_QUEUE_MAX_PER_LEVEL: number,
	SNACK_PATIENCE_SECONDS: number, -- a ticket holder gives up on the snack after this long
	FILM_SECONDS: number, -- how long a guest sits watching (placeholder until showtimes)
	GUEST_WALK_SPEED: number,
	MAX_GUEST_NPCS_PER_PLOT: number, -- visual cap for phones; the economy keeps counting
	LEGENDARY_SCALE: number, -- placeholder Legendary = big golden avatar until the creature model exists
	RarityTiers: { RarityTier },
	GuestOutfits: GuestOutfits,

	-- Plots (each player owns one cinema on a shared server)
	PLOT_COUNT: number, -- greybox plots to build; set the server's max players to the same number
	PLOT_SPACING: number, -- studs between greybox plots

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
	},
	PopcornMachine = {
		id = "PopcornMachine",
		displayName = "Popcorn Machine",
		baseCost = 40,
		costGrowth = 1.5,
		maxLevel = 10,
	},
	Lobby = {
		id = "Lobby",
		displayName = "Bigger Lobby",
		baseCost = 120,
		costGrowth = 1.8,
		maxLevel = 5,
	},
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

local ServiceSounds: ServiceSounds = {
	ticketSale = "",
	snackServe = "",
	legendary = "",
}

local Config: Config = {
	TICKET_BASE_PRICE = 5,
	TICKET_PRICE_PER_LEVEL = 2,
	SNACK_BASE_PRICE = 3,
	SNACK_PRICE_PER_LEVEL = 1,

	SNACK_HOLD_SECONDS = 0.5,
	ServiceSounds = ServiceSounds,

	GUEST_ARRIVAL_SECONDS = 4,
	GUEST_QUEUE_BASE_MAX = 5,
	GUEST_QUEUE_MAX_PER_LEVEL = 3,
	SNACK_PATIENCE_SECONDS = 30,
	FILM_SECONDS = 40,
	GUEST_WALK_SPEED = 10,
	MAX_GUEST_NPCS_PER_PLOT = 20,
	LEGENDARY_SCALE = 1.5,
	RarityTiers = RarityTiers,
	GuestOutfits = GuestOutfits,

	PLOT_COUNT = 6,
	PLOT_SPACING = 140,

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
return table.freeze(Config)
