--!strict
-- Variant sheet: the GOLDEN PELLICANO, the first Mythic guest (D-045).
-- Ciak Ciak Pellicano in gold: the same rig, sizes, gags and sounds, so it
-- needs no new model. Feathers, chest, wings and legs turn to shiny gold
-- foil, the film-reel medallion and its chains glow; the black flight
-- feathers, the clapperboard slate, the eyes and the red beret stay as they
-- are, so it still reads as the director pelican. Creatures/init.luau builds
-- it with CreatureSpec.variant from the Pellicano's sheet.
--
-- Pure data, no requires (Lune tests read it). Keys are the Pellicano's
-- palette (CiakCiakPellicano.luau); the type must match CreatureSpec.Variant.

type Recolor = { color: string, material: string? }

local recolor: { [string]: Recolor } = {
	F5F3EC = { color = "FFC93C", material = "Foil" }, -- feathers
	FFE7B8 = { color = "FFE38A", material = "Foil" }, -- chest and belly
	E6E8EC = { color = "F2B526", material = "Foil" }, -- wing coverts
	FF8C28 = { color = "E39A17", material = "Foil" }, -- legs, feet, beak hook
	FFB347 = { color = "FFD36B" }, -- bare skin around the eye
	FFC828 = { color = "FFF4C2", material = "Neon" }, -- medallion and chains glow
}

return {
	id = "GoldenPellicano",
	displayName = "Golden Pellicano",
	rarity = "Mythic",
	recolor = recolor,
}
