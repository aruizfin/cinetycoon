--!strict
-- PlayerSettings: the player's settings on this client (docs/05-UI.md
-- section 8, Logic/SettingsRules). Reads what the server mirrors onto the
-- Player ("Setting_sounds", ...) and asks the server to change a setting
-- (RequestSetting). A change shows at once on this screen; one the server
-- has not taken within PENDING_SECONDS goes back to what the server says.
--
-- It also answers "is this drawn here?" for the Other cinemas setting: with
-- Hide, the guests of every cinema but your own are left out, and so are
-- the effects at those cinemas (GuestFadeController, CreatureController,
-- ServiceFxController, StarArrivalController read `hidden`). Effects: Low
-- is `lowEffects` (SettingsController stops particle emitters; the effects
-- skip their bursts).
--
-- COSMETIC ONLY: settings never touch money, and nobody else sees them.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsRules =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("SettingsRules"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId" -- Plots: the owner's UserId, 0 for a free plot
local SEND_GAP = 0.3 -- seconds between two requests for one setting (the server takes one per 0.2 s)
local RETRY_SECONDS = 1 -- a change the server has not taken by then is sent once more
local PENDING_SECONDS = 3 -- a change the server has not taken by then is dropped

local player = Players.LocalPlayer

type Pending = { value: SettingsRules.Value, retried: boolean? }

local PlayerSettings = {}

local pending: { [string]: Pending } = {} -- changes made here that the server has not confirmed yet
local lastSent: { [string]: number } = {}
local queued: { [string]: boolean } = {}
local shown: { [string]: SettingsRules.Value } = {} -- what listeners were last told
local listeners: { (key: string) -> () } = {}
local remote: RemoteEvent? = nil

-- What the server says a setting is, else its default.
local function fromServer(key: string): SettingsRules.Value
	return SettingsRules.value({ [key] = player:GetAttribute(SettingsRules.attribute(key)) }, key)
end

-- A setting's value on this screen: a change waiting for the server, else
-- what the server says, else the default.
function PlayerSettings.get(key: string): SettingsRules.Value
	local waiting = pending[key]
	if waiting then
		return waiting.value
	end
	return fromServer(key)
end

-- How loud our sounds play: 0 to 1, 1 being the game's own mix.
function PlayerSettings.volume(): number
	return SettingsRules.volume(PlayerSettings.get("sounds"))
end

-- How loud the music plays (D-063): 0 to 1, 1 being the game's own mix. At
-- 0 MusicController plays no music at all.
function PlayerSettings.musicVolume(): number
	return SettingsRules.volume(PlayerSettings.get("music"))
end

-- Effects: Low (no particles, no coin bursts). Read from what listeners were
-- last told (always the same as `get`): effects ask this every frame.
function PlayerSettings.lowEffects(): boolean
	return shown.effects == "low"
end

-- Other cinemas: Hide. Read like lowEffects.
function PlayerSettings.hideOtherCinemas(): boolean
	return shown.otherCinemas == "hide"
end

-- Whether `instance` is in someone else's cinema: inside a plot whose owner
-- is another player (a free plot, or anything outside the plots, is not).
function PlayerSettings.inOtherCinema(instance: Instance): boolean
	local current: Instance? = instance
	while current do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			local owner = current:GetAttribute(OWNER_ATTRIBUTE)
			return type(owner) == "number" and owner ~= 0 and owner ~= player.UserId
		end
		current = current.Parent
	end
	return false
end

-- Whether this screen leaves out what is at `instance` (a guest, a counter):
-- Other cinemas is Hide and it is in someone else's cinema.
function PlayerSettings.hidden(instance: Instance): boolean
	return PlayerSettings.hideOtherCinemas() and PlayerSettings.inOtherCinema(instance)
end

-- `listener(key)` runs whenever a setting's value on this screen changes
-- (also when it first arrives from the server). "otherCinemas" also fires
-- when a cinema changes owner, as that changes what is hidden.
function PlayerSettings.onChanged(listener: (key: string) -> ())
	table.insert(listeners, listener)
end

local function fire(key: string)
	for _, listener in listeners do
		task.spawn(listener, key)
	end
end

local function refresh(key: string)
	local now = PlayerSettings.get(key)
	if shown[key] ~= now then
		shown[key] = now
		fire(key)
	end
end

-- RequestSetting, found the first time it is needed.
local function requestRemote(): RemoteEvent?
	local known = remote
	if known then
		return known
	end
	local found = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestSetting")
	if found:IsA("RemoteEvent") then
		remote = found
		return found
	end
	return nil
end

local function send(key: string)
	if queued[key] then
		return -- a send is already waiting; it takes the newest value
	end
	local remaining = (lastSent[key] or -math.huge) + SEND_GAP - os.clock()
	if remaining > 0 then
		queued[key] = true
		task.delay(remaining, function()
			queued[key] = nil
			send(key)
		end)
		return
	end
	local waiting = pending[key]
	if waiting == nil then
		return
	end
	local event = requestRemote()
	if event == nil then
		return
	end
	lastSent[key] = os.clock()
	event:FireServer(key, waiting.value)
	-- A request the network held up can reach the server less than its 0.2 s
	-- after the one before, and be dropped: one not taken by RETRY_SECONDS is
	-- sent once more.
	task.delay(RETRY_SECONDS, function()
		if pending[key] ~= waiting or waiting.retried then
			return -- taken, dropped, newer, or already sent again
		end
		if fromServer(key) == waiting.value then
			pending[key] = nil -- the server had it already (no attribute change to tell us)
			refresh(key)
			return
		end
		waiting.retried = true
		send(key)
	end)
	task.delay(PENDING_SECONDS, function()
		if pending[key] == waiting then -- not confirmed, and nothing newer since
			pending[key] = nil
			refresh(key)
		end
	end)
end

-- Asks the server to change a setting. It shows at once on this screen;
-- quick changes (dragging the volume) send the newest value at most once
-- per SEND_GAP. Values the rules refuse are ignored.
function PlayerSettings.set(key: string, value: SettingsRules.Value)
	local allowed = SettingsRules.check(key, value)
	if allowed == nil then
		return
	end
	if pending[key] == nil and fromServer(key) == allowed then
		return -- already so
	end
	pending[key] = { value = allowed }
	refresh(key)
	send(key)
end

for _, key in SettingsRules.ORDER do
	shown[key] = PlayerSettings.get(key)
	player:GetAttributeChangedSignal(SettingsRules.attribute(key)):Connect(function()
		local waiting = pending[key]
		if waiting and player:GetAttribute(SettingsRules.attribute(key)) == waiting.value then
			pending[key] = nil -- the server took it
		end
		refresh(key)
	end)
end

-- A cinema changing owner changes which guests are someone else's.
local function watchPlot(plot: Instance)
	plot:GetAttributeChangedSignal(OWNER_ATTRIBUTE):Connect(function()
		if PlayerSettings.hideOtherCinemas() then
			fire("otherCinemas")
		end
	end)
end
CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(watchPlot)
for _, plot in CollectionService:GetTagged(PLOT_TAG) do
	watchPlot(plot)
end

return PlayerSettings
