--!strict
-- The shape of a player's saved data, plus migrations between versions.
--
-- RULES (read before editing):
-- 1. Never rename or delete a field without adding a migration below.
-- 2. Bump CURRENT_VERSION by 1 for each migration.
-- 3. Add a unit test in tests/ProfileSchema.spec.luau for every migration.
-- 4. Record the change in DECISION_LOG.md and CHANGELOG.md.

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 2

export type Profile = {
	version: number,
	cash: number,
	upgrades: { [string]: number }, -- upgrade id -> level owned
	land: { string }, -- v2: PURCHASED land tile keys ("col,row"); start tiles are not saved (LandGrid)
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
		stats = {
			ticketsSold = 0,
			snacksSold = 0,
		},
	}
end

-- MIGRATIONS[n] turns version n data into version n + 1 data.
local MIGRATIONS: { [number]: (any) -> any } = {
	-- v1 -> v2 (D-016): land you can expand. Old players own only the start tiles.
	[1] = function(data)
		data.land = {}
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
