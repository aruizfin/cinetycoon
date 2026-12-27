--!strict
-- PlotPromptController: shows the counter prompts ("Sell ticket", "Serve
-- popcorn"), the "Buy land" signs and the "Clean" prompts on trash only on
-- YOUR plot, so you never see buttons for someone else's cinema. They are
-- drawn as the game's own keys (Ui/PromptKey), in the colour that fits what
-- is going on: "Sell ticket" is green while a guest waits (Logic/PromptLook).
--
-- Cosmetic only. The server already ignores prompts on other plots
-- (BoxOffice, Land and Cleaning check the plot owner), so a hacked client
-- gains nothing.
-- Works with StreamingEnabled: counters, signs and prompts are picked up
-- whenever they stream in.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local IconAtlas = require(Logic:WaitForChild("IconAtlas"))
local PromptLook = require(Logic:WaitForChild("PromptLook"))

local PromptKey = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("PromptKey"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local PROMPT_HOLDER_TAGS = { "TicketCounter", "SnackCounter", "LandForSale", "Trash" }
local GUESTS_ATTRIBUTE = "GuestsWaiting" -- on you: how many guests can buy a ticket now
local SOLD_OUT_ATTRIBUTE = "SoldOut" -- on a booth: why it can't sell; "" while it can
local ORDER_ATTRIBUTE = "SnackOrder" -- on a snack bar: what it would serve now ("HotDog,Soda")

local player = Players.LocalPlayer

local PlotPromptController = {}

local tracked: { [ProximityPrompt]: string } = {} -- the tag of what each is on
local shown: { [ProximityPrompt]: () -> () } = {} -- those on the screen now: takes it away

local function ownerUserIdOf(instance: Instance): number?
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			local owner = current:GetAttribute(OWNER_ATTRIBUTE)
			return if type(owner) == "number" then owner else nil
		end
		current = current.Parent
	end
	return nil
end

local function update(prompt: ProximityPrompt)
	prompt.Enabled = ownerUserIdOf(prompt) == player.UserId
end

local function updateAll()
	for prompt in tracked do
		update(prompt)
	end
end

-- What the key of `prompt`, on a thing with `tag`, looks like now.
local function lookOf(
	prompt: ProximityPrompt,
	holder: Instance,
	tag: string,
	cash: NumberValue
): PromptLook.Look
	local guests = player:GetAttribute(GUESTS_ATTRIBUTE)
	local soldOut = holder:GetAttribute(SOLD_OUT_ATTRIBUTE)
	local order = holder:GetAttribute(ORDER_ATTRIBUTE)
	local first = if type(order) == "string" then string.match(order, "^[^,]+") else nil
	return PromptLook.of(tag, {
		action = prompt.ActionText,
		object = prompt.ObjectText,
		guests = if type(guests) == "number" then guests else 0,
		soldOut = type(soldOut) == "string" and soldOut ~= "",
		food = if first then IconAtlas.SNACKS[first] else nil,
		cash = cash.Value,
	})
end

local function hide(prompt: ProximityPrompt)
	local remove = shown[prompt]
	if remove then
		shown[prompt] = nil
		remove()
	end
end

-- Roblox wants `prompt` on the screen, for `input`.
local function show(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
	local tag, holder = tracked[prompt], prompt.Parent
	if tag == nil or holder == nil then
		return -- not ours: a worker's Train is drawn on their name
	end
	hide(prompt)
	local wanted = true
	shown[prompt] = function()
		wanted = false
	end
	local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash") :: NumberValue
	if not wanted then
		return -- you walked on before your cash was there
	end
	local key = PromptKey.show(prompt, input, lookOf(prompt, holder, tag, cash))
	local function draw()
		key.draw(lookOf(prompt, holder, tag, cash))
	end
	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(draw),
		holder.AttributeChanged:Connect(draw),
		player:GetAttributeChangedSignal(GUESTS_ATTRIBUTE):Connect(draw),
		cash.Changed:Connect(draw),
	}
	shown[prompt] = function()
		for _, connection in connections do
			connection:Disconnect()
		end
		key.remove()
	end
end

local function track(prompt: ProximityPrompt, tag: string)
	if tracked[prompt] then
		return
	end
	tracked[prompt] = tag
	prompt.Style = Enum.ProximityPromptStyle.Custom -- on this client: `show` draws it
	update(prompt)
	prompt.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			tracked[prompt] = nil -- streamed out or destroyed
			hide(prompt)
		end
	end)
end

local function watchHolder(holder: Instance, tag: string)
	for _, child in holder:GetChildren() do
		if child:IsA("ProximityPrompt") then
			track(child, tag)
		end
	end
	-- The server may add the prompt a moment after the part appears.
	holder.ChildAdded:Connect(function(child)
		if child:IsA("ProximityPrompt") then
			track(child, tag)
		end
	end)
end

local function watchPlot(plot: Instance)
	plot:GetAttributeChangedSignal(OWNER_ATTRIBUTE):Connect(updateAll)
	updateAll()
end

function PlotPromptController.init() end

function PlotPromptController.start()
	ProximityPromptService.PromptShown:Connect(show)
	ProximityPromptService.PromptHidden:Connect(hide)
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(watchPlot)
	for _, plot in CollectionService:GetTagged(PLOT_TAG) do
		watchPlot(plot)
	end
	for _, tag in PROMPT_HOLDER_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(holder)
			watchHolder(holder, tag)
		end)
		for _, holder in CollectionService:GetTagged(tag) do
			watchHolder(holder, tag)
		end
	end
end

return PlotPromptController
