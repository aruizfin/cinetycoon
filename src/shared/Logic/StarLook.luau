--!strict
-- StarLook: how a Legendary guest shines, its "projector light" (D-047,
-- docs/creatures/PELLICANO-AURA.md). The whole visit: a warm white spotlight
-- from above, a sky-blue rim light behind its head and star sparkles rising
-- from a ring round its feet. On arrival: a sky-blue light pillar that opens
-- over it and follows it for a moment, while the sparkles pour out. The same
-- warm white and sky blue as its searchlights (StarArrivalController).
--
-- Its thin gold outline and gold LEGENDARY tag stay as its rarity marker
-- (GuestNpcs). Gold light and gold sparkles belong to the Mythic alone, whose
-- gold look stays in CreatureController (D-045).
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
	-- over the head, but that is inside the floor above: a room is 14 tall
	-- (BuildCatalog: a level of 16 less a slab of 2).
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
}

export type Pillar = {
	color: string,
	height: number, -- studs from the floor
	width0: number, -- studs, at the floor
	width1: number, -- studs, at the top
	transparency0: number, -- at the floor
	transparency1: number, -- at the top: it fades upward
	brightness: number,
	openSeconds: number, -- the shutter opening (its width grows from 0)
	seconds: number, -- from the start until it begins to close
	closeSeconds: number, -- the shutter closing
}

export type Projector = {
	text: string, -- colour of "CIAK CIAK!" on arrival
	spot: Spot,
	rim: Rim,
	sparkles: Sparkles,
	pillar: Pillar,
}

-- Starting values from the aura sheet (PELLICANO-AURA.md); tune them in a
-- Studio test.
StarLook.PROJECTOR = table.freeze({
	text = StarLook.WARM,
	spot = table.freeze({
		color = StarLook.WARM,
		brightness = 3,
		range = 18,
		angle = 50,
		height = 11,
		shadows = false,
	}),
	rim = table.freeze({
		color = StarLook.SKY,
		brightness = 1.5,
		range = 10,
		above = 1,
		behind = 1.5,
	}),
	sparkles = table.freeze({
		from = StarLook.WARM,
		to = StarLook.SKY,
		ring = 4,
		partial = 0.7,
		size = 0.35,
		lifetime = table.freeze({ min = 1.5, max = 2.5 }),
		speed = table.freeze({ min = 2.5, max = 4 }),
		spin = 90,
		-- The sheet's 20 a second is for the arrival. The whole visit it
		-- glitters at the Mythic's rate, in its own colours, from its feet.
		rate = 8,
		arrivalRate = 20,
	}),
	pillar = table.freeze({
		color = StarLook.SKY,
		height = 12,
		width0 = 6.5,
		width1 = 5,
		transparency0 = 0.35,
		transparency1 = 1,
		brightness = 1,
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

return StarLook
