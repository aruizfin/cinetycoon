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
-- COSMETIC ONLY.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "CinemaGuest" -- GuestNpcs' GUEST_TAG
local VANISHING = "Vanishing" -- GuestNpcs' VANISHING
local FADE_SECONDS = 0.6 -- GuestNpcs' FADE_SECONDS: it removes a vanishing guest after this
local FRESH_SECONDS = 1 -- a guest older than this when first seen streamed in: no fade in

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

local function remove(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	stopFade(instance)
	local connection = watched[instance]
	if connection then
		connection:Disconnect()
		watched[instance] = nil
	end
end

local function add(instance: Instance)
	if not instance:IsA("Model") or watched[instance] then
		return
	end
	local model = instance
	local function vanish()
		if model:GetAttribute(VANISHING) == true then
			startFade(model, current(model), 1) -- from wherever a fade in got to
		end
	end
	watched[model] = model:GetAttributeChangedSignal(VANISHING):Connect(vanish)
	local spawnedAt = model:GetAttribute("SpawnedAt")
	if type(spawnedAt) == "number" and Workspace:GetServerTimeNow() - spawnedAt < FRESH_SECONDS then
		startFade(model, 1, 0)
	end
	vanish()
end

function GuestFadeController.init() end

function GuestFadeController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
	RunService.RenderStepped:Connect(step)
end

return GuestFadeController
