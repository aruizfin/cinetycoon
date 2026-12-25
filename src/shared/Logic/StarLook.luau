--!strict
-- StarLook: how a Legendary guest shines, its "projector light" (D-047,
-- docs/creatures/PELLICANO-AURA.md). The whole visit: a warm white spotlight
-- from above, a sky-blue rim light behind its head and star sparkles rising
-- from a ring round its feet. On arrival: a sky-blue light pillar that glows
-- round it and follows it for a moment, while the sparkles pour out. The same
-- warm white and sky blue as its searchlights (StarArrivalController).
--
-- Its thin gold outline and gold LEGENDARY tag stay as its rarity marker
-- (GuestNpcs). Gold light and gold sparkles belong to the Mythic alone, whose
-- gold look stays in CreatureController (D-045).
--
-- Glow (D-087): how much of its tier's own lights a creature takes. Diamond
-- Stellina takes a quarter, or they wash her out to white.
--
-- Pure data (colours as hex, sizes in studs), no Roblox types, so the Lune
-- tests check it. CreatureController draws it on each client; GuestNpcs
-- leaves a Legendary creature's head light to it.

local StarLook = {}

StarLook.WARM = "FFF4D6" -- projector white
StarLook.SKY = "96D2FF" -- sky blue

export type Range = { min: number, max: number }

export type Spot = {
	color: string,
	brightness: number,
	range: number, -- studs the light reaches
	angle: number, -- degrees: the whole cone
	-- Studs above the floor under the creature. The glow-up art hangs it 12
	-- over the head, but that is inside the floor above: a room is 15 tall
	-- (BuildCatalog: a level of 16 less a slab of 1, D-049).
	height: number,
	shadows: boolean, -- off: nothing over it can block it, and it is cheaper
}

export type Rim = {
	color: string,
	brightness: number,
	range: number,
	above: number, -- studs above the creature's top
	behind: number, -- studs behind it
}

export type Sparkles = {
	from: string, -- colour as a sparkle appears...
	to: string, -- ...and as it goes
	ring: number, -- studs across the ring round its feet they rise from
	partial: number, -- ParticleEmitter.ShapePartial: 0 a whole disc, 1 only its edge
	size: number, -- studs at their biggest, halfway through their life
	lifetime: Range, -- seconds
	speed: Range, -- studs a second, upward
	spin: number, -- degrees a second, either way
	rate: number, -- a second, the whole visit
	arrivalRate: number, -- a second, while the pillar is up
	-- Sparkles thrown out at once as it arrives. Roblox thins a ParticleEmitter's
	-- Rate on low graphics quality (phones, a busy PC) but not ParticleEmitter:Emit,
	-- so the arrival shows on every device.
	burst: number,
}

-- A glowing sky-blue tube round the creature (a Neon cylinder, like the
-- Mythic's gold one). The Studio test tried a Beam first: a flat strip with
-- hard edges reads as a white panel, not light.
export type Pillar = {
	color: string,
	height: number, -- studs from the floor
	diameter: number, -- studs
	transparency: number, -- when fully open
	openSeconds: number, -- fading in
	seconds: number, -- from the start until it begins to fade out
	closeSeconds: number, -- fading out
}

export type Projector = {
	text: string, -- colour of "CIAK CIAK!" on arrival
	spot: Spot,
	rim: Rim,
	sparkles: Sparkles,
	pillar: Pillar,
}

-- The aura sheet's values (PELLICANO-AURA.md), tuned in the Studio test of
-- PR 45 (docs/testing/PR-045-legendary-aura.md) on the island's sunny
-- afternoon, where the sheet's lights did not show at all. Then softened
-- up close: seated among guests, the guests next to it and its own white
-- head glowed pure white (playtest 2026-12-24, finding 6).
StarLook.PROJECTOR = table.freeze({
	text = StarLook.WARM,
	spot = table.freeze({
		color = StarLook.WARM,
		-- The sheet's 3 is lost in daylight; 10 is a faint pool, 20 a bright
		-- one. At 16 with a range of 18 what stood close under it (its head 3
		-- studs down, a neighbour's arm 7) got about twice the light of the
		-- floor 11 down, and glowed white. A longer reach lights them more
		-- evenly, so half the brightness keeps about the same pool on the
		-- floor. No longer than 22: it shines through the floor (no shadows)
		-- and dies out there, at the heads of guests on the floor below.
		brightness = 8,
		range = 22,
		angle = 50,
		height = 11,
		shadows = false,
	}),
	rim = table.freeze({
		color = StarLook.SKY,
		brightness = 4, -- the sheet's 1.5 did not show
		-- Enough for its own head, just under it; at 10 it also lit the heads
		-- of the guests in the next seats, about 6 studs away.
		range = 6,
		above = 1,
		behind = 1.5,
	}),
	sparkles = table.freeze({
		from = StarLook.WARM,
		to = StarLook.SKY,
		-- Wider than the creature: from the sheet's 4-stud ring they rose
		-- inside the Pellicano's body and never showed.
		ring = 6.6,
		partial = 0.8,
		size = 0.5,
		lifetime = table.freeze({ min = 1.5, max = 2.5 }),
		speed = table.freeze({ min = 2.5, max = 4 }),
		spin = 90,
		-- The sheet's 20 a second is for the arrival. The whole visit it
		-- glitters calmly, in its own colours, from round its feet.
		rate = 10,
		arrivalRate = 20,
		burst = 30,
	}),
	pillar = table.freeze({
		color = StarLook.SKY,
		height = 12,
		diameter = 6.5,
		transparency = 0.78, -- like the Mythic's gold pillar
		openSeconds = 0.3,
		seconds = 2.2, -- like the gold pillar it replaces
		closeSeconds = 1,
	}),
}) :: Projector

local BY_RARITY: { [string]: Projector } = {
	Legendary = StarLook.PROJECTOR,
}

-- The projector light a guest of this rarity wears, or nil (only the
-- Legendary does; the Mythic is gold).
function StarLook.projectorFor(rarity: string): Projector?
	return BY_RARITY[rarity]
end

-- How much of its tier's own glow (a Mythic's pink light, GuestNpcs, and gold
-- one, CreatureController) a creature takes, by species id, 0 to 1: all of it
-- unless it is here. In all of it Diamond Stellina's ice-blue body was plain
-- white, her facets gone (PR 92's Studio check).
StarLook.GLOW = table.freeze({
	DiamondStellina = 0.25,
} :: { [string]: number })

-- `speciesId`: a guest model's Species attribute (a person has none).
function StarLook.glowOf(speciesId: unknown): number
	return if type(speciesId) == "string" then StarLook.GLOW[speciesId] or 1 else 1
end

return StarLook
