--!strict
-- Variant sheet: DIAMOND STELLINA, the second Mythic guest (D-081, PROPOSED).
-- Muah Muah Stellina cut from diamond: the same rig, size, gags and sounds,
-- so she needs no new model. Gold is the Golden Pellicano's, and a gold wash
-- over a gold starfish would barely show, so this Mythic is ice instead: her
-- body turns to clear, pale-blue glass and her freckles become glowing white
-- sparkles. Her ruby shades, red lips, pearls, violet boa, gloves and heels
-- stay, so she still reads as Stellina. Creatures/init.luau builds her with
-- CreatureSpec.variant from Stellina's sheet.
--
-- No `mesh` look yet: on her game-ready model she will get her own diamond
-- texture (the same layout as Stellina's, made with it in Blender), which
-- uploads with the model. Until then CreatureSpec.variant shows this
-- recoloured blocky stand-in.
--
-- Pure data, no requires (Lune tests read it). Keys are Stellina's palette
-- (MuahMuahStellina.luau); the type must match CreatureSpec.Variant.

type Recolor = { color: string, material: string? }
type MeshLook = { textureId: number?, material: string?, tint: string?, tintTransparency: number? }

local recolor: { [string]: Recolor } = {
	FFC531 = { color = "BDEBFF", material = "Glass" }, -- her body: ice-blue glass
	FFF4D6 = { color = "FFFFFF", material = "Neon" }, -- freckles: white sparkles
}

-- Her diamond texture's look comes with the import (see above).
local mesh: MeshLook? = nil

return {
	id = "DiamondStellina",
	displayName = "Diamond Stellina",
	rarity = "Mythic",
	recolor = recolor,
	mesh = mesh,
}
