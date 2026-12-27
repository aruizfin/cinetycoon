--!strict
-- How each creature's photo is framed (D-103, "Catch it on camera";
-- docs/38-STAR-PHOTOS.md). [Release]
-- Pure data: no Roblox APIs and no requires. The camera of a photo looks at
-- the creature as it stands in its own frame: feet on y = 0, facing -Z.
-- Ui/PhotoPicture draws it; the numbers were picked on pictures of the real
-- models in their best moment (Logic/PhotoMoments), close enough to see the
-- face and far enough to see the joke: the walrus's hands on its frozen
-- head, the wink over the shades, the open clapper beak from the side.
-- tests/PhotoViews.spec.luau checks that every creature with a moment has one.

local PhotoViews = {}

export type View = {
	-- What the picture is centred on, in the creature's frame (studs).
	x: number,
	up: number,
	z: number,
	height: number, -- studs from the picture's bottom edge to its top one
	turn: number, -- degrees round it: 0 from the front, more from its right
	tip: number, -- degrees: from a little above, or below (less than 0)
	roll: number, -- degrees: a photo held at an angle has more life
	light: string, -- hex: the rays behind it...
	dark: string, -- ...and between them
}

local function view(options: {
	x: number?,
	up: number,
	z: number?,
	height: number,
	turn: number,
	tip: number,
	roll: number,
	light: string,
	dark: string,
}): View
	return {
		x = options.x or 0,
		up = options.up,
		z = options.z or 0,
		height = options.height,
		turn = options.turn,
		tip = options.tip,
		roll = options.roll,
		light = options.light,
		dark = options.dark,
	}
end

-- The same picture on other rays: a Mythic is its Legendary in gold or
-- diamonds, in the same moment.
local function on(base: View, light: string, dark: string): View
	local copy = table.clone(base)
	copy.light = light
	copy.dark = dark
	return copy
end

local STELLINA = view({
	x = 0.05,
	up = 5.6,
	height = 5.3,
	turn = 8,
	tip = 0,
	roll = 6,
	light = "FFB9DC",
	dark = "FF74B4",
})
local PELLICANO = view({
	up = 6.35,
	z = -2, -- his beak is as long as he is
	height = 7.6,
	turn = -46,
	tip = -4,
	roll = -5,
	light = "FFE58A",
	dark = "FFB834",
})

local VIEWS: { [string]: View } = {
	GluGluTricheco = view({
		up = 4.8,
		height = 5.9,
		turn = 14,
		tip = 2,
		roll = -5,
		light = "C9EEFF",
		dark = "5FB9F2",
	}),
	MuahMuahStellina = STELLINA,
	CiakCiakPellicano = PELLICANO,
	DiamondStellina = on(STELLINA, "B9A4FF", "7F62E8"),
	GoldenPellicano = on(PELLICANO, "FF8F7D", "DD4B52"),
	OcchioOcchioTarsio = view({
		x = 0.35,
		up = 3.75,
		height = 5,
		turn = 14,
		tip = 2,
		roll = -5,
		light = "CDF7BD",
		dark = "74D36F",
	}),
	BuBuOpossum = view({
		x = -1.2, -- it lies on its back
		up = 1.55,
		height = 4.7,
		turn = 10,
		tip = 16,
		roll = 0,
		light = "DCD1FF",
		dark = "A08AEE",
	}),
	MahMahVolpe = view({
		x = -0.1,
		up = 4.8,
		height = 4.9,
		turn = 8,
		tip = 2,
		roll = 4,
		light = "BFE3FF",
		dark = "6FA8F5",
	}),
	HopHopScoiattolo = view({
		up = 5.3, -- it is up in the air
		height = 6.3,
		turn = 8,
		tip = -6,
		roll = -5,
		light = "B0F1ED",
		dark = "43C6C6",
	}),
}

-- The dark shape of a creature whose photo is still to come: the same
-- picture at night.
PhotoViews.NIGHT = { light = "2B3A72", dark = "1D2A58", shape = "0B1128" }

function PhotoViews.of(species: string?): View?
	return if species then VIEWS[species] else nil
end

return PhotoViews
