--!strict
-- CinemaNames: every cinema's own name, on its marquee sign (D-058,
-- docs/27-CINEMA-NAMES.md). [MVP]
--
-- A cinema's sign says "<DisplayName>'s Cinema" until its owner names it
-- on the naming card (Ui/NameCard): from the first NEXT GOAL, "Name your
-- cinema", or from SETTINGS > CINEMA NAME. The client asks with
-- RequestCinemaName(requestId, name) and hears back on CinemaNameResult.
--
-- Everyone on the server reads the sign, so a name goes through Roblox's
-- text filter for everyone (TextService:FilterStringAsync, then
-- GetNonChatStringForBroadcastAsync) before it is saved or shown, and a
-- name the filter changes at all is refused: no sign ever shows # marks.
-- Like every remote, the request is checked first: types, the data is
-- loaded, one filter call at a time and at most one every 2 s per player,
-- one rename a minute (Logic/CinemaName.RENAME_SECONDS), and the name's
-- rules (Logic/CinemaName.clean: 3 to 24 characters, letters, digits,
-- spaces and a little punctuation, at most 4 digits).
--
-- Saved as typed (profile.cinemaName, save v15) and filtered again on every
-- join, while its owner is in the server: the filter's rules change, and
-- Roblox asks for stored text to be filtered when it is shown again. Until
-- that check passes (or if it now fails), the sign shows the default name.
--
-- Player attributes (display only, for the owner's card):
--   CinemaName   the name on the sign now
--   CinemaNamed  whether the cinema has a name of its own saved

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local CinemaName = require(Logic:WaitForChild("CinemaName"))
local RateLimiter = require(Logic:WaitForChild("RateLimiter"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Remotes = require(Systems:WaitForChild("Remotes"))
local Plots = require(Systems:WaitForChild("Plots"))

local REQUEST_SECONDS = 2 -- between two requests of one player (each runs the filter)
local LOAD_TRIES = 4 -- filter calls for a saved name on join, 2, 4 then 8 s apart

type State = {
	checking: boolean, -- a request is waiting on the filter
	renamedAt: number?, -- os.clock() of this session's last rename
	blocked: boolean, -- /namefilter (dev): the filter hides every name, as a live one would a bad one
}

local CinemaNames = {}

local states: { [Player]: State } = {}
local limiter = RateLimiter.new(REQUEST_SECONDS)

-- Roblox's text filter, for text every player sees: `text` as it may be
-- shown to anyone, or nil when the filter could not answer. Never logs the
-- text itself.
local function filterForEveryone(player: Player, text: string): string?
	local state = states[player]
	if state and state.blocked then
		return string.rep("#", CinemaName.length(text))
	end
	local ok, result = pcall(function(): string
		local filtered = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		warn(`[CinemaNames] the text filter failed: {result}`)
		return nil
	end
	return result
end

-- Puts the cinema's name on its sign and the owner's attributes: `shown`
-- (a name the filter passed) or the default.
local function show(player: Player, shown: string?)
	Plots.setCinemaName(player, shown)
	local profile = PlayerData.get(player)
	player:SetAttribute("CinemaName", Plots.cinemaName(player))
	player:SetAttribute("CinemaNamed", profile ~= nil and profile.cinemaName ~= nil)
end

local function reply(
	player: Player,
	requestId: number,
	ok: boolean,
	problem: CinemaName.Problem?,
	seconds: number?
)
	Remotes.get("CinemaNameResult"):FireClient(player, requestId, ok, problem, seconds)
end

local function onRequest(player: Player, requestId: unknown, raw: unknown)
	-- 1. Types.
	if typeof(requestId) ~= "number" or typeof(raw) ~= "string" then
		return
	end
	local id = requestId :: number
	-- 2. Data loaded, and the player's state.
	local state = states[player]
	local profile = PlayerData.get(player)
	if state == nil or profile == nil then
		return reply(player, id, false, "busy")
	end
	-- 3. One at a time, and a rate limit.
	if state.checking or not limiter:allow(player, os.clock()) then
		return reply(player, id, false, "slow")
	end
	-- 4. The name's own rules.
	local name: string?, problem: CinemaName.Problem? = CinemaName.clean(raw)
	if name == nil then
		return reply(player, id, false, problem or "chars")
	end
	if profile.cinemaName == name and Plots.cinemaName(player) == name then
		return reply(player, id, true) -- already its name, on the sign
	end
	-- 5. One rename a minute.
	local wait = CinemaName.waitLeft(state.renamedAt, os.clock())
	if wait > 0 then
		return reply(player, id, false, "wait", wait)
	end
	-- 6. Roblox's text filter, for everyone who reads the sign.
	state.checking = true
	local filtered = filterForEveryone(player, name)
	state.checking = false
	if states[player] ~= state or player.Parent == nil then
		return -- left meanwhile
	end
	local verdict: CinemaName.Problem? = CinemaName.judge(name, filtered)
	if verdict then
		return reply(player, id, false, verdict)
	end
	profile.cinemaName = name
	state.renamedAt = os.clock()
	show(player, name)
	reply(player, id, true)
	Remotes.get("Announce"):FireClient(player, `Welcome to {name}!`, "success")
end

-- A saved name goes back on the sign once the filter passes it again. The
-- default stays up while it can't answer, or if it now hides the name (the
-- save keeps it: the owner can pick another).
local function loadName(player: Player, state: State, name: string)
	local wait = 2
	for try = 1, LOAD_TRIES do
		if states[player] ~= state then
			return -- left
		end
		local verdict: CinemaName.Problem? = CinemaName.judge(name, filterForEveryone(player, name))
		if states[player] ~= state then
			return
		end
		if verdict == nil then
			show(player, name)
			return
		elseif verdict == "filtered" then
			return
		end
		if try < LOAD_TRIES then
			task.wait(wait)
			wait *= 2
		end
	end
end

-- PUBLIC API ---------------------------------------------------------------

-- /namefilter (dev): the filter hides every name `player` asks for, as the
-- live filter would a bad one (Studio does not filter text), or works again.
-- Returns whether it now hides them.
function CinemaNames.toggleBlockForTesting(player: Player): boolean
	local state = states[player]
	if state == nil then
		return false
	end
	state.blocked = not state.blocked
	return state.blocked
end

-- Looks at the save again as on a join (after /resetdata).
function CinemaNames.refresh(player: Player)
	local state = states[player]
	local profile = PlayerData.get(player)
	if state == nil or profile == nil then
		return
	end
	state.renamedAt = nil
	if type(profile.cinemaName) ~= "string" then
		profile.cinemaName = nil -- junk in a save (by hand, or from a bug)
	end
	show(player, nil)
	-- A name that no longer meets the rules stays saved but off the sign,
	-- like one the filter now hides.
	local name = CinemaName.clean(profile.cinemaName)
	if name then
		task.spawn(loadName, player, state, name)
	end
end

function CinemaNames.init() end

function CinemaNames.start()
	Remotes.get("RequestCinemaName").OnServerEvent:Connect(onRequest)
	PlayerData.onLoaded(function(player, _profile)
		states[player] = { checking = false, renamedAt = nil, blocked = false }
		CinemaNames.refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		limiter:forget(player)
	end)
end

return CinemaNames
