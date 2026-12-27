--!strict
-- The moment to catch in each creature's photo (D-103, "Catch it on
-- camera"; docs/38-STAR-PHOTOS.md). [Release]
-- Pure data and small sums: no Roblox APIs and no requires.
-- tests/PhotoMoments.spec.luau holds the times to the moves themselves
-- (Logic/CreaturePose) and the moves to the species sheets.
--
-- A star makes its moves on the red carpet, one after another. One of them
-- holds the picture everybody wants: from `from` to `to` seconds after it
-- starts, a photo is perfect. Each star has its own, and they get harder in
-- the order a new cinema meets them:
--   Glu Glu Tricheco     a slow slurp gives its brain freeze away, and the
--                        ice cap stays on for a whole second
--   Muah Muah Stellina   the wink over her shades: two thirds of a second
--   Ciak Ciak Pellicano  the clap of his beak: a third of a second, but he
--                        claps up to three times in a row, on a beat
-- A Mythic is its Legendary in gold or diamonds, and has the same moment.
--
-- A Rare or an Epic has no carpet and no timing: one tap, it does its thing
-- and the photo shows it at its `best`.

local PhotoMoments = {}

export type Moment = {
	action: string, -- the move to catch (a CreaturePose action)
	from: number, -- a photo is perfect from this many seconds into it...
	to: number, -- ...until this many
	best: number, -- the second it looks its best: what a perfect photo shows
	seconds: number, -- how long the whole move takes
	wait: string, -- what to wait for: "Snap when Glu Glu's brain freezes!"
	other: string?, -- a star's other move, in between
	otherSeconds: number?,
	inARow: number, -- how many times in a row it makes the move, at most
	gap: number, -- seconds between two in a row: a beat to learn
}

local BRAIN_FREEZE: Moment = {
	action = "BrainFreeze",
	from = 1.2, -- the ice cap is on...
	to = 2.2, -- ...until it thaws
	best = 1.6,
	seconds = 2.8,
	wait = "Snap when Glu Glu's brain freezes!",
	other = "Brrr",
	otherSeconds = 1.6,
	inARow = 1,
	gap = 0,
}

local WINK: Moment = {
	action = "StarPose",
	from = 0.95, -- the shades are down her nose...
	to = 1.6, -- ...until they go back up
	best = 1.2,
	seconds = 2.6,
	wait = "Snap when Stellina winks over her shades!",
	other = "Kiss",
	otherSeconds = 1.2,
	inARow = 1,
	gap = 0,
}

local CLAP: Moment = {
	action = "Snap",
	from = 0.22, -- the beak is wide open...
	to = 0.56, -- ...it claps, and the wings are out
	best = 0.33, -- on its way down: open, with both eyes over it
	seconds = 0.6,
	wait = "Snap when the Pellicano claps his beak!",
	other = "Honk",
	otherSeconds = 1.4,
	inARow = 3,
	gap = 0.2,
}

local function oneTap(action: string, best: number, seconds: number): Moment
	return {
		action = action,
		from = 0,
		to = seconds,
		best = best,
		seconds = seconds,
		wait = "",
		inARow = 1,
		gap = 0,
	}
end

local MOMENTS: { [string]: Moment } = {
	GluGluTricheco = BRAIN_FREEZE,
	MuahMuahStellina = WINK,
	CiakCiakPellicano = CLAP,
	DiamondStellina = WINK,
	GoldenPellicano = CLAP,
	-- One tap each: the glasses fly off and the real eyes are tiny, it plays
	-- dead, it sniffles into its hanky, it is up in its star jump.
	OcchioOcchioTarsio = oneTap("Occhio", 0.42, 0.95),
	BuBuOpossum = oneTap("PlayDead", 0.8, 1.6),
	MahMahVolpe = oneTap("Mah", 1.5, 2.5),
	HopHopScoiattolo = oneTap("Hop", 0.75, 1.6),
}

-- The moment of this species, or nil if it has none (it can't be
-- photographed).
function PhotoMoments.of(species: string?): Moment?
	return if species then MOMENTS[species] else nil
end

-- Every species with a moment, in no order.
function PhotoMoments.all(): { [string]: Moment }
	return table.clone(MOMENTS)
end

return PhotoMoments
