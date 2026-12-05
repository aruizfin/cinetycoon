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

export type Config = {
	-- Economy
	TICKET_BASE_PRICE: number,
	TICKET_PRICE_PER_LEVEL: number,
	SNACK_BASE_PRICE: number,
	SNACK_PRICE_PER_LEVEL: number,

	-- Guests (placeholder virtual queue until NPC creatures exist)
	GUEST_ARRIVAL_SECONDS: number,
	GUEST_QUEUE_BASE_MAX: number,
	GUEST_QUEUE_MAX_PER_LEVEL: number,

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

local Config: Config = {
	TICKET_BASE_PRICE = 5,
	TICKET_PRICE_PER_LEVEL = 2,
	SNACK_BASE_PRICE = 3,
	SNACK_PRICE_PER_LEVEL = 1,

	GUEST_ARRIVAL_SECONDS = 4,
	GUEST_QUEUE_BASE_MAX = 5,
	GUEST_QUEUE_MAX_PER_LEVEL = 3,

	INTERACT_COOLDOWN_SECONDS = 0.35,
	INTERACT_MAX_DISTANCE = 14,

	AUTOSAVE_INTERVAL_SECONDS = 60,

	Upgrades = Upgrades,
}

table.freeze(Upgrades)
return table.freeze(Config)
