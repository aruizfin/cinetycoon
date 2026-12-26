--!strict
-- PlayerData: the ONLY module that touches DataStores.
--
-- Gameplay code never saves directly. It changes the in-memory profile via
-- other systems (Cash, Upgrades), and this module saves it:
--   * on an autosave timer (staggered per player),
--   * when the player leaves,
--   * when the server shuts down (BindToClose).
--
-- Session locking: one server owns a player's save at a time. If another
-- live server still owns it (the player server-hopped fast), we retry, then
-- kick with a friendly message rather than load stale data. Loading anyway is
-- how item duplication and progress wipes happen.
--
-- If loading FAILS, we kick. We never let a player play on a blank profile,
-- because the next save would overwrite their real progress.
--
-- Coming back to the SAME server: a quick rejoin often lands on the server
-- the player just left, as a new Player with the same save. Our own lock
-- does not stop that load, so it waits until this server is done with the
-- earlier visit (its load, its play, its final save). Read sooner, the save
-- would be older than their progress, and the next autosave would write
-- that older progress back over it.
--
-- Test stores: Studio tests point STORE_NAME at a store of their own, so
-- they never touch real saves. That only counts in Studio and Team Test: a
-- live server always saves to LIVE_STORE_NAME, so a build published by
-- mistake with a test store set can't send real players to it.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local ProfileSchema = require(Logic:WaitForChild("ProfileSchema"))
local SessionLock = require(Logic:WaitForChild("SessionLock"))

type Profile = ProfileSchema.Profile
type Lock = SessionLock.Lock

-- What is physically stored under each player's key.
type Record = {
	data: any,
	lock: Lock?,
}

-- The real saves. Change only with a written migration plan.
local LIVE_STORE_NAME = "PlayerData_v1"
-- The store this build saves to in Studio and Team Test. Studio tests point
-- this line at a test store (never commit one). A live server ignores it and
-- always saves to LIVE_STORE_NAME, so a build published while a test store
-- is set still saves to the real one (beta safety review, 2026-12-24).
local STORE_NAME = "PlayerData_v1"
local LOAD_ATTEMPTS = 5
local SAVE_ATTEMPTS = 4
local LOCK_STALE_SECONDS = Config.AUTOSAVE_INTERVAL_SECONDS * 3
local SHUTDOWN_WAIT_SECONDS = 25 -- Roblox gives BindToClose 30 seconds in total
local STUDIO_SHUTDOWN_WAIT_SECONDS = 10 -- so Stop never hangs for long in Studio
-- How long a player back on this server waits for their earlier visit's
-- final save: it waits up to 15 s for an autosave, then 4 tries 1, 2 and 4 s
-- apart. Past this the save is not safe to read yet, and they are kicked.
local EARLIER_VISIT_WAIT_SECONDS = 30

local PlayerData = {}

local store: DataStore? = nil
local profiles: { [Player]: Profile } = {}
local autosaving: { [Player]: boolean } = {} -- an autosave write is in flight
local releasing: { [Player]: boolean } = {}
local loading: { [Player]: boolean } = {} -- a load (and lock claim) is running for this Player
local loadsInFlight = 0 -- players whose load (and lock claim) has not finished yet
local loadedCallbacks: { (Player, Profile) -> () } = {}
local releasedCallbacks: { (Player) -> () } = {}

local function keyFor(userId: number): string
	return `player_{userId}`
end

local function jobId(): string
	-- In Studio JobId is "", so every Studio session shares one id. That is
	-- fine: it lets you stop and replay quickly without waiting on your own lock.
	return game.JobId
end

-- Studio, or a Team Test server: it runs on Roblox, but RunService:IsStudio()
-- is false there, so it is told apart by its private server with no owner
-- (the same rule as Logic/Funnel's `sends`). A reserved server looks the
-- same; the game makes none (a test fails if one appears): revisit this first.
local function isTestServer(): boolean
	return RunService:IsStudio() or (game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0)
end

-- The store this server saves to: STORE_NAME in Studio and Team Test,
-- LIVE_STORE_NAME on every live server.
local function storeName(): string
	if STORE_NAME == LIVE_STORE_NAME or isTestServer() then
		return STORE_NAME
	end
	warn(
		`[PlayerData] this build is set to the test store {STORE_NAME}; live servers save to {LIVE_STORE_NAME}`
	)
	return LIVE_STORE_NAME
end

local function getStore(): DataStore
	if store == nil then
		store = DataStoreService:GetDataStore(storeName())
	end
	return store :: DataStore
end

-- Claims the lock and loads (or creates) the profile in ONE UpdateAsync,
-- so no other server can sneak in between the read and the claim.
local function claimAndLoad(userId: number): (Profile?, string?)
	local backoff = 1
	local lastProblem = "unknown"
	for attempt = 1, LOAD_ATTEMPTS do
		local loaded: Profile? = nil
		local lockedByOther = false
		local migrateError: string? = nil

		local ok, err = pcall(function()
			getStore():UpdateAsync(keyFor(userId), function(old: any): any
				-- This function can run more than once; reset the outputs each time.
				loaded = nil
				lockedByOther = false
				migrateError = nil

				local record: Record = if type(old) == "table" then old else { data = nil, lock = nil }
				if SessionLock.isHeldByOther(record.lock, jobId(), os.time(), LOCK_STALE_SECONDS) then
					lockedByOther = true
					return nil -- abort the write, leave their data untouched
				end

				local data = if record.data ~= nil then record.data else ProfileSchema.new()
				local migrated, result = ProfileSchema.migrate(data)
				if not migrated then
					migrateError = result :: string
					return nil
				end

				loaded = result :: Profile
				return { data = result, lock = SessionLock.make(jobId(), os.time()) }
			end)
		end)

		if ok and loaded ~= nil then
			return loaded, nil
		elseif ok and migrateError ~= nil then
			-- Retrying will not fix a version problem.
			return nil, migrateError
		elseif ok and lockedByOther then
			lastProblem = "save is still in use by another server"
		else
			lastProblem = tostring(err)
		end

		warn(`[PlayerData] load attempt {attempt}/{LOAD_ATTEMPTS} for {userId} failed: {lastProblem}`)
		if attempt < LOAD_ATTEMPTS then
			task.wait(backoff)
			backoff = math.min(backoff * 2, 16)
		end
	end
	return nil, lastProblem
end

-- Writes the profile. `release` clears the lock (player left / shutdown).
local function save(userId: number, profile: Profile, release: boolean): boolean
	local backoff = 1
	for attempt = 1, SAVE_ATTEMPTS do
		local lostLock = false
		local ok, err = pcall(function()
			getStore():UpdateAsync(keyFor(userId), function(old: any): any
				lostLock = false
				local record: Record = if type(old) == "table" then old else { data = nil, lock = nil }
				if not SessionLock.canWrite(record.lock, jobId()) then
					lostLock = true
					return nil -- another server owns it now; do not overwrite
				end
				return {
					data = profile,
					lock = if release then nil else SessionLock.make(jobId(), os.time()),
				}
			end)
		end)
		if ok then
			if lostLock then
				warn(`[PlayerData] {userId}: lock taken by another server, save skipped`)
				return false
			end
			return true
		end
		warn(`[PlayerData] save attempt {attempt}/{SAVE_ATTEMPTS} for {userId} failed: {err}`)
		if attempt < SAVE_ATTEMPTS then
			task.wait(backoff)
			backoff = math.min(backoff * 2, 8)
		end
	end
	return false
end

-- Whether `visits` holds another Player with this player's UserId.
local function hasOtherVisit(visits: { [Player]: any }, player: Player): boolean
	for other in visits do
		if other ~= player and other.UserId == player.UserId then
			return true
		end
	end
	return false
end

-- Whether this server is not done yet with an EARLIER visit of the same user
-- (another Player with the same UserId): still loading it, still playing it
-- (the old device, about to be removed) or still writing its final save.
local function earlierVisitBusy(player: Player): boolean
	return hasOtherVisit(loading, player)
		or hasOtherVisit(profiles, player)
		or hasOtherVisit(releasing, player)
end

-- Whether the player is still in the game. A call, not an inline check, so
-- the type checker does not take it as still true after the waits below.
local function inGame(player: Player): boolean
	return player.Parent ~= nil
end

local function loadPlayer(player: Player)
	-- Back on the server they just left: wait for that visit (see the top).
	-- Only while they are in the game: once they have left again, their next
	-- visit waits for this one, and the two would hold each other up.
	local waited = 0
	while inGame(player) and earlierVisitBusy(player) and waited < EARLIER_VISIT_WAIT_SECONDS do
		waited += task.wait(0.1)
	end
	if not inGame(player) then
		return -- left again while waiting: nothing loaded, nothing to hand back
	end
	if earlierVisitBusy(player) then
		warn(`[PlayerData] {player.UserId}: the last visit's save is still being written; not loading yet`)
		player:Kick("Your cinema could not load safely. Please rejoin in a minute.")
		return
	end

	local profile, problem = claimAndLoad(player.UserId)

	if profile == nil then
		warn(`[PlayerData] could not load {player.UserId}: {problem}`)
		if player.Parent ~= nil then
			player:Kick("Your cinema could not load safely. Please rejoin in a minute.")
		end
		return
	end

	if player.Parent == nil then
		-- Player left while we were loading: hand the lock back right away.
		save(player.UserId, profile, true)
		return
	end

	profiles[player] = profile
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile)
	end
end

local function onPlayerAdded(player: Player)
	-- Counted so a shutdown waits for loads too: a load that finishes after
	-- the server closed would leave its lock behind for minutes.
	loadsInFlight += 1
	loading[player] = true -- until the load is over, its hand-back included
	xpcall(loadPlayer, function(err)
		warn(`[PlayerData] load error for {player.UserId}: {err}\n{debug.traceback()}`)
	end, player)
	loading[player] = nil
	loadsInFlight -= 1
end

local function releasePlayer(player: Player)
	local profile = profiles[player]
	if profile == nil or releasing[player] then
		return
	end
	releasing[player] = true
	for _, callback in releasedCallbacks do
		task.spawn(callback, player)
	end
	-- Let an in-flight autosave finish first. Otherwise it could land AFTER the
	-- release and put the lock back, blocking the player's next server for minutes.
	local waited = 0
	while autosaving[player] and waited < 15 do
		waited += task.wait(0.1)
	end
	save(player.UserId, profile, true)
	profiles[player] = nil
	releasing[player] = nil
end

local function autosave(player: Player, profile: Profile)
	autosaving[player] = true
	save(player.UserId, profile, false)
	autosaving[player] = nil
end

local nextAutosaveAt: { [Player]: number } = {}

local function autosaveLoop()
	local interval = Config.AUTOSAVE_INTERVAL_SECONDS
	while true do
		task.wait(1)
		local now = os.clock()
		for player, profile in profiles do
			local due = nextAutosaveAt[player]
			if due == nil then
				-- Stagger: spread first saves across the interval so 30 players
				-- do not all hit the DataStore on the same tick.
				nextAutosaveAt[player] = now + (player.UserId % interval) + 1
			elseif now >= due and not releasing[player] and not autosaving[player] then
				nextAutosaveAt[player] = now + interval
				task.spawn(autosave, player, profile)
			end
		end
		for player in nextAutosaveAt do
			if profiles[player] == nil then
				nextAutosaveAt[player] = nil
			end
		end
	end
end

local function onShutdown()
	for player in profiles do
		-- Returns at once if PlayerRemoving already started this release.
		task.spawn(releasePlayer, player)
	end
	-- Wait for EVERY save to land, including releases that PlayerRemoving
	-- started before we got here: a profile leaves `profiles` only after its
	-- final save. Returning early lets the server close mid-save, which loses
	-- progress and leaves the lock, so the player's next server kicks them.
	local limit = if RunService:IsStudio() then STUDIO_SHUTDOWN_WAIT_SECONDS else SHUTDOWN_WAIT_SECONDS
	local started = os.clock()
	while (next(profiles) ~= nil or loadsInFlight > 0) and os.clock() - started < limit do
		task.wait(0.1)
	end
	if next(profiles) ~= nil or loadsInFlight > 0 then
		warn("[PlayerData] shutdown timed out with saves still running")
	end
end

-- PUBLIC API ---------------------------------------------------------------

-- Returns the live profile, or nil if the player's data is not loaded yet.
function PlayerData.get(player: Player): Profile?
	return profiles[player]
end

-- Replaces the profile with a fresh default (used by the /resetdata dev command).
function PlayerData.resetForTesting(player: Player): Profile?
	if profiles[player] == nil then
		return nil
	end
	local fresh = ProfileSchema.new()
	profiles[player] = fresh
	return fresh
end

-- Runs `callback` for every player whose data loads (including ones already loaded).
function PlayerData.onLoaded(callback: (Player, Profile) -> ())
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile)
	end
end

-- Runs `callback` just before a player's data is saved and released.
function PlayerData.onReleasing(callback: (Player) -> ())
	table.insert(releasedCallbacks, callback)
end

function PlayerData.init() end

function PlayerData.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(releasePlayer)
	game:BindToClose(onShutdown)
	task.spawn(autosaveLoop)
end

return PlayerData
