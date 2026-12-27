--!strict
-- The shape of a player's saved data, plus migrations between versions.
--
-- RULES (read before editing):
-- 1. Never rename or delete a field without adding a migration below.
-- 2. Bump CURRENT_VERSION by 1 for each migration.
-- 3. Add a unit test in tests/ProfileSchema.spec.luau for every migration.
-- 4. Record the change in DECISION_LOG.md and CHANGELOG.md.

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 23

-- One placed build item (same shape as BuildGrid.Placement).
export type LayoutEntry = {
	placedId: number,
	itemId: string, -- BuildCatalog id
	x: number, -- grid cell of the corner with the lowest x and z
	z: number,
	rotation: number, -- 0 to 3 quarter turns
	color: string?, -- v4: paint colour id (BuildCatalog.colors); nil = the item's own look
	finish: string?, -- v4: paint finish id (BuildCatalog.finishes); nil = the item's own
	level: number?, -- v6: the floor it stands on; nil = the ground, 1-3 up, -1 the basement (docs/16-FLOORS.md)
	lift: number?, -- v10 (D-049): studs a light or decor item is raised (below 0: lowered); nil = 0 (BuildGrid.isLift). v12 (D-053): a wall piece on top of another sits this high
	tall: number?, -- v12 (D-053): how tall a wall piece stands, in whole studs; nil = its own height (BuildGrid.isTall)
	gift: boolean?, -- v14 (D-056): came with the starter cinema, sells for $0; nil = bought (BuildGrid.Placement)
}

-- An area of floor laid upstairs (FloorAreas.Saved, D-044).
export type FloorArea = {
	level: number, -- the level it is the floor of: 1 = Floor 2, up to 3
	cells: { number }, -- its rectangles of cells, four numbers each: x0, z0, x1, z1 ([x0, x1) x [z0, z1))
	color: string?, -- paint colour id (BuildCatalog.colors); nil = the floor's own look
	finish: string?, -- paint finish id (BuildCatalog.finishes)
}

-- A creature who came to the cinema, and its photo (Logic/Photos.Photo, D-103).
export type Photo = {
	stars: number, -- its best photo's, 1 to 3; 0 = no photo of it yet
	visits: number, -- how many tickets it bought
	action: string?, -- the move in the picture; nil = it just stands there
	at: number?, -- how many seconds into the move
	signed: boolean?, -- the star signed it
}

export type Profile = {
	version: number,
	cash: number,
	upgrades: { [string]: number }, -- upgrade id -> level owned
	land: { string }, -- v2: PURCHASED land tile keys ("col,row"); start tiles are not saved (LandGrid)
	floors: { string }, -- v6: floor tiles bought over or under the ground, "col,row,level" (docs/16-FLOORS.md). v7: above the ground they only unlock the tile
	floorAreas: { FloorArea }, -- v7 (D-044): the floor laid upstairs, in areas (FloorAreas)
	layout: { LayoutEntry }, -- v3: the cinema the player built; empty = give the starter cinema (Build). v4: with paint. v5: may hold projectors
	nextPlacedId: number, -- v3: id for the next placed item
	stats: {
		ticketsSold: number,
		snacksSold: number,
	},
	settings: { [string]: number | string }, -- v11: the settings the player changed (SettingsRules); the rest are defaults
	goals: { string }, -- v13 (D-054): the NEXT GOAL chain's goals done, by id (Logic/GoalChain)
	-- v13: set on a save from before the chain. Its first load marks the
	-- goals its cinema already meets done WITHOUT their rewards, then
	-- clears this (Systems/Goals). Nil on every save made since.
	goalsCatchUp: boolean?,
	-- v15 (D-058): the name the player gave their cinema, as they typed it
	-- (cleaned by Logic/CinemaName) and Roblox's text filter passed it. The
	-- server filters it again on every join before the sign shows it
	-- (Systems/CinemaNames). Nil: the sign says "<DisplayName>'s Cinema".
	cinemaName: string?,
	-- v17 (D-023, D-078, docs/ECONOMY.md section 6): when the player was
	-- last in the game, in seconds on the server's clock (os.time). Kept up
	-- to date while they play, from the moment their time away was paid
	-- (Systems/OfflineEarnings); the next join pays the staff's share for
	-- the time since. Nil: no v17 server saved it yet (a new save, or one
	-- from before v17), so that join pays nothing.
	lastOnline: number?,
	-- v18 (D-083, docs/34-FILM-UNLOCKS.md): the films the player won, by
	-- title (Config.FILM_TITLES: titles are never renamed). The opening
	-- reel (Config.OPENING_FILMS) isn't saved, like the start land tiles.
	-- Logic/FilmLoop.owned adds both, and the films of the goals done.
	films: { string },
	-- v23 (D-103, docs/38-STAR-PHOTOS.md): the creatures who came, by
	-- species id (ids are never renamed), with their best photo.
	photos: { [string]: Photo },
}

function ProfileSchema.new(): Profile
	-- Always build a fresh table: a shared default table would leak
	-- progress between players.
	return {
		version = ProfileSchema.CURRENT_VERSION,
		cash = 0,
		upgrades = {},
		land = {},
		floors = {},
		floorAreas = {},
		layout = {},
		nextPlacedId = 1,
		stats = {
			ticketsSold = 0,
			snacksSold = 0,
		},
		settings = {},
		goals = {},
		films = {},
		photos = {},
	}
end

-- The removed "Bigger Lobby" upgrade as it was in save v2 (Config then).
-- Frozen here on purpose: a migration must not change when Config does.
local LOBBY_BASE_COST = 120
local LOBBY_COST_GROWTH = 1.8
local LOBBY_MAX_LEVEL = 5

-- Cells along a land tile's side in save v7 (32-stud tiles, 2-stud cells).
-- Frozen here on purpose too.
local CELLS_PER_TILE_V7 = 16

-- Every film in the game when films became something you win (save v18,
-- D-083). Frozen here on purpose: a save from before then keeps all of
-- these, whatever films come or go later.
local FILMS_V18: { string } = {
	"Popcorn Planet 3",
	"Captain Shush",
	"The Popcorn Heist",
	"Rex Can't Reach",
	"Night of the Sticky Floor",
	"One Adult, Please",
	"The Last Usher",
	"Don't Feed the Shark",
	"Ciak Ciak in Space",
	"The Butter Did It",
	"Love in Row F",
	"Rescue Me Later",
	"Revenge of the Nachos",
	"Granny's Grand Prix",
}

-- MIGRATIONS[n] turns version n data into version n + 1 data.
local MIGRATIONS: { [number]: (any) -> any } = {
	-- v1 -> v2 (D-016): land you can expand. Old players own only the start tiles.
	[1] = function(data)
		data.land = {}
		return data
	end,
	-- v2 -> v3 (D-016, D-027): build mode. An empty layout gets the starter
	-- cinema on first load (Build). The "Bigger Lobby" upgrade is gone: the
	-- ticket line now holds as many guests as the lobby you build. Its levels
	-- are refunded at what they cost then (120 x 1.8^level, rounded), so
	-- nobody loses money: 120, 216, 389, 700, 1260.
	[2] = function(data)
		data.layout = {}
		data.nextPlacedId = 1
		local upgrades = data.upgrades
		if type(upgrades) == "table" then
			local level = upgrades.Lobby
			if type(level) == "number" and level == level and type(data.cash) == "number" then
				for owned = 0, math.clamp(math.floor(level), 0, LOBBY_MAX_LEVEL) - 1 do
					data.cash += math.floor(LOBBY_BASE_COST * LOBBY_COST_GROWTH ^ owned + 0.5)
				end
			end
			upgrades.Lobby = nil
		end
		return data
	end,
	-- v3 -> v4 (D-030): paint. Placed items may carry a colour and a finish
	-- (absent = the item's own look, so old items need nothing). Red Carpet
	-- and Blue Carpet became one Carpet you can paint: the red one is the
	-- carpet's own look, the blue one is painted Royal Blue (the same blue).
	-- The ids are frozen here on purpose: the catalog can change, this can't.
	[3] = function(data)
		local layout = data.layout
		if type(layout) == "table" then
			for _, entry in layout do
				if type(entry) == "table" then
					if entry.itemId == "carpet_red" then
						entry.itemId = "carpet"
					elseif entry.itemId == "carpet_blue" then
						entry.itemId = "carpet"
						entry.color = "blue"
					end
				end
			end
		end
		return data
	end,
	-- v4 -> v5 (D-033): the Projector item. Nothing to change: the bump only
	-- makes a server that does not know projectors refuse the save instead
	-- of dropping them (docs/06-BUILD-ITEMS.md section 4).
	[4] = function(data)
		return data
	end,
	-- v5 -> v6 (docs/16-FLOORS.md, D-037): floors over and under the ground.
	-- Nobody has bought one yet, and every placed item stands on the ground
	-- (no `level`).
	[5] = function(data)
		data.floors = {}
		return data
	end,
	-- v6 -> v7 (D-044): floors you lay. A floor tile bought above the ground
	-- was a solid floor; now it only unlocks the tile, and the floor is laid
	-- in areas. So nothing already built changes, each level's bought tiles
	-- become one area laid over all of them. The basement is dug, not laid.
	-- Junk keys are skipped; Build cleans the areas (FloorAreas.clean).
	[6] = function(data)
		local cellsByLevel: { [number]: { number } } = {}
		local levels: { number } = {}
		if type(data.floors) == "table" then
			for _, key in data.floors do
				if type(key) == "string" then
					local col, row, level = string.match(key, "^(%d+),(%d+),(%-?%d+)$")
					local c, r, l = tonumber(col), tonumber(row), tonumber(level)
					if c and r and l and c >= 1 and r >= 1 and l >= 1 then
						local cells = cellsByLevel[l]
						if cells == nil then
							cells = {}
							cellsByLevel[l] = cells
							table.insert(levels, l)
						end
						local per = CELLS_PER_TILE_V7
						table.insert(cells, (c - 1) * per)
						table.insert(cells, (r - 1) * per)
						table.insert(cells, c * per)
						table.insert(cells, r * per)
					end
				end
			end
		end
		table.sort(levels)
		data.floorAreas = {}
		for _, level in levels do
			table.insert(data.floorAreas, { level = level, cells = cellsByLevel[level] })
		end
		return data
	end,
	-- v7 -> v8 (D-043, docs/21-CATALOG-EXPANSION.md): the catalog's first
	-- wave, 30 new items (counter styles among them). Nothing to change:
	-- like v5, the bump makes an older server refuse the save instead of
	-- dropping items it does not know.
	[7] = function(data)
		return data
	end,
	-- v8 -> v9 (D-043, docs/21-CATALOG-EXPANSION.md): the catalog's second
	-- wave, 30 more items (the Curtain Screen and Old Projector among them).
	-- Nothing to change, like v8.
	[8] = function(data)
		return data
	end,
	-- v9 -> v10 (D-049, docs/22-BUILDING-PASS.md): lights and decor may
	-- carry a height (`lift`). Nothing to change: the bump makes an older
	-- server refuse the save instead of putting every raised item back
	-- down.
	[9] = function(data)
		return data
	end,
	-- v10 -> v11 (docs/05-UI.md section 8): settings (sounds, effects, other
	-- cinemas). Nobody has changed one yet, so everyone gets the defaults.
	-- The settings are kept by name, so a new one later needs no migration
	-- (SettingsRules.clean).
	[10] = function(data)
		data.settings = {}
		return data
	end,
	-- v11 -> v12 (D-053, docs/23-WALL-HEIGHTS.md): a wall piece may carry
	-- its height (`tall`), and one may sit on top of another (`lift`).
	-- Nothing to change: the bump makes an older server refuse the save
	-- instead of drawing every wall 10 studs tall and dropping the ones on
	-- top to the floor.
	[11] = function(data)
		return data
	end,
	-- v12 -> v13 (D-054, docs/24-GOALS.md): the NEXT GOAL chain. No goal
	-- is done yet. A save from before the chain is marked, so its first
	-- load marks the goals its cinema already meets done without their
	-- rewards (Systems/Goals): it starts at the first goal it has not
	-- reached, with no windfall.
	[12] = function(data)
		data.goals = {}
		data.goalsCatchUp = true
		return data
	end,
	-- v13 -> v14 (D-056, docs/25-STARTER-CINEMA.md): the starter cinema's
	-- pieces are gifts (`gift`) that sell for $0. Nothing to change: saves
	-- from before keep their cinema as it is, bought pieces and all. The bump
	-- makes an older server refuse a new save instead of dropping the flag,
	-- which would let the free cinema be sold for cash.
	[13] = function(data)
		return data
	end,
	-- v14 -> v15 (D-058, docs/27-CINEMA-NAMES.md): a cinema may have a name
	-- (`cinemaName`), and the NEXT GOAL chain starts with "Name your
	-- cinema". Nothing to change: no cinema has a name yet. The bump makes an
	-- older server refuse the save instead of dropping the "name" goal from
	-- the goals done, which a newer server would then pay again.
	[14] = function(data)
		return data
	end,
	-- v15 -> v16 (D-059, docs/26-GAMEPASSES.md): Star Paint's four finishes
	-- (foil, neon, glass, hologram). Nothing to change: like v5, the bump
	-- makes an older server refuse the save instead of dropping the paint
	-- it does not know.
	[15] = function(data)
		return data
	end,
	-- v16 -> v17 (D-023, D-078, docs/ECONOMY.md section 6): offline
	-- earnings. Nothing to change: a save gets `lastOnline` from its first
	-- save on a v17 server, so nobody is paid for time before the update.
	-- The bump makes an older server refuse the save instead of keeping a
	-- `lastOnline` it never updates, which a newer server would then pay
	-- out, time played on the older server and all, as time away.
	[16] = function(data)
		return data
	end,
	-- v17 -> v18 (D-083, docs/34-FILM-UNLOCKS.md): films you win. A new
	-- save owns 6 films and wins the other 8 from goals; a save from before
	-- keeps every film it could already see: nobody loses a film. The bump
	-- makes an older server refuse a new save instead of dropping `films`
	-- (and showing films the player hasn't won).
	[17] = function(data)
		data.films = table.clone(FILMS_V18)
		return data
	end,
	-- v18 -> v19 (D-093, docs/24-GOALS.md): 20 more goals after the first
	-- 27, and nine awards to place. Nothing to change: the new goals start
	-- at the first one not done. The bump makes an older server refuse the
	-- save instead of dropping the new goals from the goals done, which a
	-- newer server would then pay again, and the awards from the cinema.
	[18] = function(data)
		return data
	end,
	-- v19 -> v20 (D-095, docs/24-GOALS.md): one more goal, "Train your
	-- Cleaner to Lv 8", after the 4th screen's seats. Nothing to change: a
	-- save past it gets it next, once. The bump makes an older server refuse
	-- the save instead of dropping that goal from the goals done, which a
	-- newer server would then pay again.
	[19] = function(data)
		return data
	end,
	-- v20 -> v21 (D-097, docs/24-GOALS.md): three more goals before the 4th
	-- screen, the Cashier to Lv 8 and Lv 9 and the Cleaner to Lv 9, and
	-- "Train your Cleaner to Lv 8" moves up to stand with them. Nothing to
	-- change: every goal done stays done, wherever it stands now, and a save
	-- past the new ones gets them next, once each. The bump makes an older
	-- server refuse the save instead of dropping them from the goals done,
	-- which a newer server would then pay again.
	[20] = function(data)
		return data
	end,
	-- v21 -> v22 (D-100, docs/37-EARLY-GAME.md): six more goals in the
	-- first hour (25 and 100 tickets, the first two stars, all staff to Lv 3
	-- and to Lv 4), and that hour in a new order. Nothing to change: every
	-- goal done stays done, wherever it stands now, and an older save gets
	-- the new ones first, once each. The bump makes an older server refuse
	-- the save instead of dropping them from the goals done, which a newer
	-- server would then pay again.
	[21] = function(data)
		return data
	end,
	-- v22 -> v23 (D-103, docs/38-STAR-PHOTOS.md): photos of the creatures
	-- who came. Nobody has one yet, and nobody counted the visits before: a
	-- save from before meets them all again for its Star Wall.
	[22] = function(data)
		data.photos = {}
		return data
	end,
}

-- Brings saved data up to `currentVersion` using `migrations`.
-- Returns (true, profile) or (false, reason). Fails when the data is from a
-- NEWER version than this server knows (an old server during an update), so
-- the caller can refuse to load instead of corrupting it.
-- Exposed separately so tests can pass their own migration tables.
function ProfileSchema.migrateWith(
	data: any,
	migrations: { [number]: (any) -> any },
	currentVersion: number
): (boolean, Profile | string)
	if type(data) ~= "table" then
		return false, "save is not a table"
	end
	if type(data.version) ~= "number" then
		return false, "save has no version"
	end
	if data.version > currentVersion then
		return false, `save version {data.version} is newer than server version {currentVersion}`
	end
	while data.version < currentVersion do
		local step = migrations[data.version]
		if step == nil then
			return false, `missing migration from v{data.version}`
		end
		data = step(data)
		data.version += 1
	end
	return true, data :: Profile
end

function ProfileSchema.migrate(data: any): (boolean, Profile | string)
	return ProfileSchema.migrateWith(data, MIGRATIONS, ProfileSchema.CURRENT_VERSION)
end

return ProfileSchema
