--!strict
-- Variant sheet: the GOLDEN PELLICANO, the first Mythic guest (D-045).
-- Ciak Ciak Pellicano in gold: the same rig, sizes, gags and sounds, so it
-- needs no new model. On the game-ready model (D-066) it is the same mesh and
-- texture in shiny Foil, washed in gold by its Highlight (`mesh` below), so
-- the slate, the eyes and the beret still show through and it still reads as
-- the director pelican; a gold texture would need one more upload (D-066).
-- On the blocky stand-in (`recolor`): feathers, chest, wings and legs turn to
-- gold foil, the film-reel medallion and its chains glow; the black flight
-- feathers, the clapperboard slate, the eyes and the red beret stay as they
-- are. Creatures/init.luau builds it with CreatureSpec.variant from the
-- Pellicano's sheet.
--
-- Pure data, no requires (Lune tests read it). Keys are the Pellicano's
-- palette (CiakCiakPellicano.luau); the type must match CreatureSpec.Variant.

type Recolor = { color: string, material: string? }
type MeshLook = { textureId: number?, material: string?, tint: string?, tintTransparency: number? }

local recolor: { [string]: Recolor } = {
	F5F3EC = { color = "FFC93C", material = "Foil" }, -- feathers
	FFE7B8 = { color = "FFE38A", material = "Foil" }, -- chest and belly
	E6E8EC = { color = "F2B526", material = "Foil" }, -- wing coverts
	FF8C28 = { color = "E39A17", material = "Foil" }, -- legs, feet, beak hook
	FFB347 = { color = "FFD36B" }, -- bare skin around the eye
	FFC828 = { color = "FFF4C2", material = "Neon" }, -- medallion and chains glow
}

-- Gold over the real model, tuned in the Studio test
-- (docs/testing/PR-070-real-pellicano.md): at 0.35 the gold is rich and the
-- eyes and the slate still read; 0.25 went flat yellow, 0.45 looked pale.
local mesh: MeshLook? = {
	material = "Foil",
	tint = "FFC93C", -- the stand-in's feather gold
	tintTransparency = 0.35,
}

return {
	id = "GoldenPellicano",
	displayName = "Golden Pellicano",
	rarity = "Mythic",
	recolor = recolor,
	mesh = mesh,
}
