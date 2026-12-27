--!strict
-- Where each photo hangs on the Star Wall (D-103, "Catch it on camera";
-- docs/36-STAR-PHOTOS.md). [Release]
-- Pure data: no Roblox APIs and no requires. Shared/BuildItems builds the
-- wall and its empty frames from it, StarWallController puts the photos in
-- them on every screen. tests/StarWallLayout.spec.luau holds it to the
-- wall's size and to the creatures there are.
--
-- Studs, seen from the front: x from the wall's middle to the right, y up
-- from the floor. The Pellicano, who comes last, has the big frame in the
-- middle, his two stars beside him, the Mythics at the ends and the Rares
-- and Epics small under them.

local StarWallLayout = {}

export type Size = "big" | "star" | "mythic" | "small"

export type Spot = {
	species: string,
	size: Size,
	x: number, -- the frame's middle
	y: number,
	width: number, -- of the frame, its border included
	height: number,
}

StarWallLayout.WIDTH = 20
StarWallLayout.HEIGHT = 11
StarWallLayout.BORDER = 0.28 -- studs: how wide a frame's border is
-- The lit sign over the frames, and the brass plate under the middle one.
StarWallLayout.SIGN = { x = 0, y = 10.05, width = 7.4, height = 1.5 }
StarWallLayout.PLATE = { x = 0, y = 2.35, width = 5.2, height = 1.1 }
StarWallLayout.PANEL_TOP = 10.3 -- the velvet panel ends behind the sign

local SIZES: { [Size]: { width: number, height: number } } = {
	big = { width = 4.3, height = 5.3 },
	star = { width = 3.7, height = 4.6 },
	mythic = { width = 3.1, height = 3.9 },
	small = { width = 2.3, height = 2.7 },
}

local function spot(species: string, size: Size, x: number, y: number): Spot
	local box = SIZES[size]
	return { species = species, size = size, x = x, y = y, width = box.width, height = box.height }
end

StarWallLayout.SPOTS = {
	spot("CiakCiakPellicano", "big", 0, 6.2),
	spot("GluGluTricheco", "star", -4.25, 6.25),
	spot("MuahMuahStellina", "star", 4.25, 6.25),
	spot("DiamondStellina", "mythic", -7.95, 6.4),
	spot("GoldenPellicano", "mythic", 7.95, 6.4),
	spot("OcchioOcchioTarsio", "small", -8.2, 2.45),
	spot("BuBuOpossum", "small", -5.5, 2.45),
	spot("MahMahVolpe", "small", 5.5, 2.45),
	spot("HopHopScoiattolo", "small", 8.2, 2.45),
} :: { Spot }

return StarWallLayout
