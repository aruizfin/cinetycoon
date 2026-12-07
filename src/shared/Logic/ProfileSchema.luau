--!strict
-- The shape of a player's saved data, plus migrations between versions.
--
-- RULES (read before editing):
-- 1. Never rename or delete a field without adding a migration below.
-- 2. Bump CURRENT_VERSION by 1 for each migration.
-- 3. Add a unit test in tests/ProfileSchema.spec.luau for every migration.
-- 4. Record the change in DECISION_LOG.md and CHANGELOG.md.

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 7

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
}

export type Profile = {
	version: number,
	cash: number,
	upgrades: { [string]: number }, -- upgrade id -> level owned
	land: { string }, -- v2: PURCHASED land tile keys ("col,row"); start tiles are not saved (LandGrid)
	floors: { string }, -- v6: floor tiles bought over or under the ground, "col,row,level" (docs/16-FLOORS.md)
	layout: { LayoutEntry }, -- v3: the cinema the player built; empty = give the starter cinema (Build). v4: with paint. v5: may hold projectors
	nextPlacedId: number, -- v3: id for the next placed item
	stats: {
		ticketsSold: number,
		snacksSold: number,
	},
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
		layout = {},
		nextPlacedId = 1,
		stats = {
			ticketsSold = 0,
			snacksSold = 0,
		},
	}
end

-- The removed "Bigger Lobby" upgrade as it was in save v2 (Config then).
-- Frozen here on purpose: a migration must not change when Config does.
local LOBBY_BASE_COST = 120
local LOBBY_COST_GROWTH = 1.8
local LOBBY_MAX_LEVEL = 5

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
	-- v6 -> v7 (D-043, docs/21-CATALOG-EXPANSION.md): the catalog's first
	-- wave, 30 new items (counter styles among them). Nothing to change:
	-- like v5, the bump makes an older server refuse the save instead of
	-- dropping items it does not know.
	[6] = function(data)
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
