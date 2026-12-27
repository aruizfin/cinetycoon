--!strict
-- BoothMeshes: the Blender meshes of the ticket booth, the snack bar and the
-- Grand Entrance (D-102, docs/40-BOOTHS-AND-FIRST-CINEMA.md): each piece's
-- mesh on Roblox and where it stands. [MVP]
--
-- The places and sizes come from tools/booth-models/build.py (its
-- sheet.luau); the ids go in by hand after an upload Andres approved. An id
-- of 0 is not uploaded yet: until every id of an item is in, or when Roblox
-- can't load one, the item is drawn from parts (Shared/BoothModels).
--
-- Pure data, so the unit tests load it (tests/BoothMeshes.spec.luau).

local BoothMeshes = {}

export type Piece = {
	mesh: number, -- a Mesh asset id; 0 = not uploaded yet
	at: { number }, -- its middle: studs from the item's middle on the floor (x, y, z)
	size: { number }, -- studs
}
export type Sheet = { pieces: { [string]: Piece } }

local function piece(mesh: number, at: { number }, size: { number }): Piece
	return { mesh = mesh, at = at, size = size }
end

BoothMeshes.sheets = {
	ticket_booth = {
		pieces = {
			Body = piece(0, { 0, 4.46, -0.002 }, { 8, 8.32, 4.005 }), -- 766 triangles
			BulbsA = piece(0, { 0, 7.56, -0.462 }, { 7.791, 1.911, 0.125 }), -- 270 triangles
			BulbsB = piece(0, { 0, 7.56, -0.462 }, { 7.791, 1.911, 0.125 }), -- 270 triangles
			Drawer = piece(0, { 2.456, 3.86, -1.239 }, { 1.694, 0.4, 1.701 }), -- 242 triangles
			Face = piece(0, { 0, 7.56, -0.42 }, { 7.28, 1.4, 0.04 }), -- 76 triangles
			Props = piece(0, { 0.193, 4.741, -0.089 }, { 8.425, 9.482, 4.318 }), -- 4269 triangles
		},
	},
	snack_bar = {
		pieces = {
			Body = piece(0, { -0.074, 4.525, -0.063 }, { 7.891, 8.65, 5.866 }), -- 626 triangles
			BulbsA = piece(0, { -1.42, 7.8, 1.977 }, { 4.991, 1.891, 0.125 }), -- 180 triangles
			BulbsB = piece(0, { -1.42, 7.8, 1.977 }, { 4.991, 1.891, 0.125 }), -- 180 triangles
			Face = piece(0, { -0.03, 6.835, 1.543 }, { 7.26, 3.31, 0.995 }), -- 168 triangles
			Glass = piece(0, { 1.585, 3.39, -0.12 }, { 4.17, 4.82, 5.5 }), -- 30 triangles
			Glow = piece(0, { 1.54, 3.4, 0.525 }, { 4.08, 4.84, 4.44 }), -- 12 triangles
			HotDog = piece(0, { 2.45, 4.038, -2.121 }, { 1.94, 1.077, 1.142 }), -- 935 triangles
			Nachos = piece(0, { 0.55, 4.04, 1.93 }, { 1.32, 1.68, 1.16 }), -- 618 triangles
			Props = piece(0, { 0, 4.876, 0.005 }, { 8.04, 9.752, 6.3 }), -- 6985 triangles
			Soda = piece(0, { -2.56, 4.73, 1.973 }, { 2.2, 3.06, 1.513 }), -- 882 triangles
			Wings = piece(0, { -0.78, 4.04, 1.93 }, { 1.32, 1.68, 1.16 }), -- 717 triangles
		},
	},
	marquee_front = {
		pieces = {
			Body = piece(0, { 0, 12.675, -2.181 }, { 32.6, 24.75, 6.439 }), -- 620 triangles
			BulbsA = piece(0, { 0, 14.11, -3.804 }, { 33.454, 21.448, 4.072 }), -- 1300 triangles
			BulbsB = piece(0, { 0, 13.955, -3.804 }, { 31.342, 21.139, 4.072 }), -- 1188 triangles
			Face = piece(0, { 0, 11.6, -3.978 }, { 32.004, 2.64, 3.003 }), -- 30 triangles
			Glow = piece(0, { 0, 17.825, -3.3 }, { 0.964, 7.389, 1.8 }), -- 162 triangles
			Trim = piece(0, { 0, 12.455, -2.102 }, { 33.04, 24.91, 7.036 }), -- 3104 triangles
		},
	},
} :: { [string]: Sheet }

-- Which meshes an item wears, and the picture on them (an Image asset id,
-- 0 = not uploaded yet). A style of a booth (D-043) is the same meshes with a
-- picture of its own; the ticket booth and the front share theirs.
export type Wear = { sheet: string, picture: number }

BoothMeshes.items = {
	ticket_booth = { sheet = "ticket_booth", picture = 0 },
	ticket_retro = { sheet = "ticket_booth", picture = 0 },
	ticket_glass = { sheet = "ticket_booth", picture = 0 },
	ticket_marquee = { sheet = "ticket_booth", picture = 0 },
	ticket_neon = { sheet = "ticket_booth", picture = 0 },
	snack_bar = { sheet = "snack_bar", picture = 0 },
	snack_candy = { sheet = "snack_bar", picture = 0 },
	snack_diner = { sheet = "snack_bar", picture = 0 },
	snack_neon = { sheet = "snack_bar", picture = 0 },
	marquee_front = { sheet = "marquee_front", picture = 0 },
} :: { [string]: Wear }

-- Whether every mesh of a sheet is uploaded.
function BoothMeshes.uploaded(sheetId: string): boolean
	local sheet = BoothMeshes.sheets[sheetId]
	if sheet == nil then
		return false
	end
	for _, entry in sheet.pieces do
		if entry.mesh == 0 then
			return false
		end
	end
	return true
end

return BoothMeshes
