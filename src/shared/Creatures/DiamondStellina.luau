--!strict
-- Variant sheet: DIAMOND STELLINA, the second Mythic guest (D-081, PROPOSED).
-- Muah Muah Stellina cut from diamond: the same rig, size, gags and sounds,
-- so she needs no new model. Gold is the Golden Pellicano's, and a gold wash
-- over a gold starfish would barely show, so this Mythic is ice instead. On
-- her game-ready model (D-087) she is the same mesh in her own texture, on
-- the same layout: ice-blue crystal facets and white star glints. On the
-- blocky stand-in (`recolor`) her body turns to clear, pale-blue glass and
-- her freckles become glowing white sparkles. Either way her ruby shades, red
-- lips, pearls, violet boa, gloves and heels stay, so she still reads as
-- Stellina. Creatures/init.luau builds her with CreatureSpec.variant from
-- Stellina's sheet.
--
-- Pure data, no requires (Lune tests read it). Keys are Stellina's palette
-- (MuahMuahStellina.luau); the type must match CreatureSpec.Variant.

type Recolor = { color: string, material: string? }
type MeshLook = { textureId: number?, material: string?, tint: string?, tintTransparency: number? }

local recolor: { [string]: Recolor } = {
	FFC531 = { color = "BDEBFF", material = "Glass" }, -- her body: ice-blue glass
	FFF4D6 = { color = "FFFFFF", material = "Neon" }, -- freckles: white sparkles
}

-- Her game-ready look: the diamond texture (Stellina_Diamond_Atlas_v02.png,
-- uploaded with the import of 2026-12-25), glossy like cut glass.
local mesh: MeshLook? = {
	textureId = 76414947529163, -- private to the game's group
	material = "Glass",
}

return {
	id = "DiamondStellina",
	displayName = "Diamond Stellina",
	rarity = "Mythic",
	recolor = recolor,
	mesh = mesh,
}
