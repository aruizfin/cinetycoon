--!strict
-- GuestFadeController: guests fade in where they appear on the street and
-- fade out where they go (docs/20-GUEST-ARRIVALS.md), so nobody pops in or
-- out of the world.
--
-- The server (GuestNpcs) tags every guest "CinemaGuest" with the server
-- time it appeared ("SpawnedAt"), and sets "Vanishing" a moment before it
-- removes one. This sets LocalTransparencyModifier on the guest's parts and
-- decals over FADE_SECONDS: this screen only, nothing is sent anywhere. A
-- guest that streamed in later (older than FRESH_SECONDS) just shows. A
-- rarity outline (Highlight) draws only on solid parts, so it is gone while
-- the guest fades and back once they are solid.
--
-- Full rooms (D-055, Logic/Audience rule 2): when a seated figure takes a
-- sitting guest's place, the server keeps their person a moment, and this
-- hides the person in the frame the figure arrives here. A new model can
-- reach a client frames after a removal does (the PR 57 Studio test: up to
-- 0.9 s), so removing the person at once left their seat empty that long.
--
-- Settings, Other cinemas: Hide (docs/05-UI.md section 8): the guests of
-- every cinema but your own are left out of this screen, with no fade: their
-- parts and face unseen (so their outline goes too), the bubbles and tags
-- over them hidden (PlayerToHideFrom), their lights and sparkles off
-- (ScreenOff, reason "hidden"). Show brings them back as they are.
--
-- COSMETIC ONLY.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local ScreenOff = require(Client:WaitForChild("ScreenOff"))
local Audience =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("Audience"))

local TAG = "CinemaGuest" -- GuestNpcs' GUEST_TAG
local VANISHING = "Vanishing" -- GuestNpcs' VANISHING
local FADE_SECONDS = 0.6 -- GuestNpcs' FADE_SECONDS: it removes a vanishing guest after this
local FRESH_SECONDS = 1 -- a guest older than this when first seen streamed in: no fade in
local HIDDEN = "hidden" -- ScreenOff's reason

local player = Players.LocalPlayer

type Fade = {
	from: number, -- LocalTransparencyModifier at the start: 1 = unseen
	to: number,
	started: number, -- os.clock()
	parts: { BasePart }, -- what fades: the body, hair, hats, held snacks...
	decals: { Decal }, -- ...and the face
	added: RBXScriptConnection, -- parts that arrive during the fade fade too
}

local GuestFadeController = {}

local fades: { [Model]: Fade } = {}
local watched: { [Model]: RBXScriptConnection } = {}
local hidden: { [Model]: RBXScriptConnection } = {} -- left out (Other cinemas: Hide); watches what is added to them
local replaced: { [Model]: RBXScriptConnection } = {} -- people whose seated figure is here: gone until the server removes them

local function apply(fade: Fade, value: number)
	for _, part in fade.parts do
		part.LocalTransparencyModifier = value
	end
	for _, decal in fade.decals do
		decal.LocalTransparencyModifier = value
	end
end

local function stopFade(model: Model)
	local fade = fades[model]
	if fade then
		fade.added:Disconnect()
		fades[model] = nil
	end
end

-- How far the model's fade has got (its modifier now): 0 when not fading.
local function current(model: Model): number
	local fade = fades[model]
	if fade == nil then
		return 0
	end
	local progress = math.clamp((os.clock() - fade.started) / FADE_SECONDS, 0, 1)
	return fade.from + (fade.to - fade.from) * progress
end

local function startFade(model: Model, from: number, to: number)
	stopFade(model)
	if hidden[model] then
		return -- unseen anyway
	end
	local parts: { BasePart } = {}
	local decals: { Decal } = {}
	local function take(descendant: Instance)
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
			descendant.LocalTransparencyModifier = from
		elseif descendant:IsA("Decal") then
			table.insert(decals, descendant)
			descendant.LocalTransparencyModifier = from
		end
	end
	for _, descendant in model:GetDescendants() do
		take(descendant)
	end
	fades[model] = {
		from = from,
		to = to,
		started = os.clock(),
		parts = parts,
		decals = decals,
		added = model.DescendantAdded:Connect(take),
	}
end

local function step()
	for model, fade in fades do
		local value = current(model)
		apply(fade, value)
		if value == fade.to or model.Parent == nil then
			stopFade(model)
		end
	end
end

-- One thing on a guest, left out of this screen or brought back. Parts and
-- decals come back at `seen` (0, or 1 for a guest on its way out).
local function setHidden(thing: Instance, hide: boolean, seen: number)
	if thing:IsA("BasePart") or thing:IsA("Decal") then
		(thing :: any).LocalTransparencyModifier = if hide then 1 else seen
	elseif thing:IsA("BillboardGui") then
		if hide then
			thing.PlayerToHideFrom = player
		elseif thing.PlayerToHideFrom == player then
			(thing :: any).PlayerToHideFrom = nil
		end
	elseif ScreenOff.handles(thing) then
		ScreenOff.set(thing, HIDDEN, hide)
	end
end

local function hide(model: Model)
	if hidden[model] then
		return
	end
	stopFade(model)
	hidden[model] = model.DescendantAdded:Connect(function(descendant)
		setHidden(descendant, true, 1)
	end)
	for _, descendant in model:GetDescendants() do
		setHidden(descendant, true, 1)
	end
end

local function show(model: Model)
	local connection = hidden[model]
	if not connection then
		return
	end
	connection:Disconnect()
	hidden[model] = nil
	local seen = if model:GetAttribute(VANISHING) == true then 1 else 0
	for _, descendant in model:GetDescendants() do
		setHidden(descendant, false, seen)
	end
end

-- A person whose seated figure has just arrived (rule 2): gone from this
-- screen now, with all they carry, until the server removes them.
local function replace(person: Model)
	if replaced[person] then
		return
	end
	stopFade(person)
	replaced[person] = person.DescendantAdded:Connect(function(descendant)
		setHidden(descendant, true, 1)
	end)
	for _, descendant in person:GetDescendants() do
		setHidden(descendant, true, 1)
	end
end

-- Hides or shows a guest for the Other cinemas setting.
local function update(model: Model)
	if replaced[model] then
		return -- their figure is here instead
	end
	if PlayerSettings.hidden(model) then
		hide(model)
	else
		show(model)
	end
end

local function remove(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	stopFade(instance)
	local hiding = hidden[instance]
	if hiding then
		hiding:Disconnect()
		hidden[instance] = nil
	end
	local connection = watched[instance]
	if connection then
		connection:Disconnect()
		watched[instance] = nil
	end
	local replacing = replaced[instance]
	if replacing then
		replacing:Disconnect()
		replaced[instance] = nil
	end
end

local function add(instance: Instance)
	if not instance:IsA("Model") or watched[instance] then
		return
	end
	local model = instance
	local function vanish()
		if model:GetAttribute(VANISHING) == true and not replaced[model] then
			startFade(model, current(model), 1) -- from wherever a fade in got to
		end
	end
	watched[model] = model:GetAttributeChangedSignal(VANISHING):Connect(vanish)
	update(model)
	local spawnedAt = model:GetAttribute("SpawnedAt")
	if type(spawnedAt) == "number" and Workspace:GetServerTimeNow() - spawnedAt < FRESH_SECONDS then
		startFade(model, 1, 0)
	end
	vanish()
	-- A seated figure that took a person's place: the person goes now, in
	-- the frame the figure shows (rule 2). A person streaming in after their
	-- figure (a moment before the server removes them) never shows.
	local parent = model.Parent
	if parent == nil then
		return
	end
	local personName = Audience.personOf(model.Name)
	if personName then
		local person = parent:FindFirstChild(personName)
		if person and person:IsA("Model") and person ~= model then
			replace(person)
		end
		return
	end
	local guestId = tonumber(string.match(model.Name, "^Guest(%-?%d+)$"))
	local figure = if guestId then parent:FindFirstChild(Audience.figureName(guestId)) else nil
	local root = model.PrimaryPart
	if figure and figure:GetAttribute(VANISHING) ~= true and root and root.Anchored then
		replace(model) -- still sitting where their figure sits
	end
end

function GuestFadeController.init() end

function GuestFadeController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
	RunService.RenderStepped:Connect(step)
	PlayerSettings.onChanged(function(key: string)
		if key == "otherCinemas" then
			for model in watched do
				update(model)
			end
		end
	end)
end

return GuestFadeController
