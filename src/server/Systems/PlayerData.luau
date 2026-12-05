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

local STORE_NAME = "PlayerData_v1" -- change only with a written migration plan
local LOAD_ATTEMPTS = 5
local SAVE_ATTEMPTS = 4
local LOCK_STALE_SECONDS = Config.AUTOSAVE_INTERVAL_SECONDS * 3
local SHUTDOWN_WAIT_SECONDS = 25 -- Roblox gives BindToClose 30 seconds in total
local STUDIO_SHUTDOWN_WAIT_SECONDS = 10 -- so Stop never hangs for long in Studio

local PlayerData = {}

local store: DataStore? = nil
local profiles: { [Player]: Profile } = {}
local autosaving: { [Player]: boolean } = {} -- an autosave write is in flight
local releasing: { [Player]: boolean } = {}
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

local function getStore(): DataStore
	if store == nil then
		store = DataStoreService:GetDataStore(STORE_NAME)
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

local function loadPlayer(player: Player)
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
	xpcall(loadPlayer, function(err)
		warn(`[PlayerData] load error for {player.UserId}: {err}\n{debug.traceback()}`)
	end, player)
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
