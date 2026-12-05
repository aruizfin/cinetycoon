--!strict
-- PlotPromptController: shows the counter prompts ("Sell ticket", "Serve
-- popcorn"), the "Buy land" signs and the "Clean" prompts on trash only on
-- YOUR plot, so you never see buttons for someone else's cinema.
--
-- Cosmetic only. The server already ignores prompts on other plots
-- (BoxOffice, Land and Cleaning check the plot owner), so a hacked client
-- gains nothing.
-- Works with StreamingEnabled: counters, signs and prompts are picked up
-- whenever they stream in.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local PROMPT_HOLDER_TAGS = { "TicketCounter", "SnackCounter", "LandForSale", "Trash" }

local player = Players.LocalPlayer

local PlotPromptController = {}

local tracked: { [ProximityPrompt]: true } = {}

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

local function track(prompt: ProximityPrompt)
	if tracked[prompt] then
		return
	end
	tracked[prompt] = true
	update(prompt)
	prompt.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			tracked[prompt] = nil -- streamed out or destroyed
		end
	end)
end

local function watchHolder(holder: Instance)
	for _, child in holder:GetChildren() do
		if child:IsA("ProximityPrompt") then
			track(child)
		end
	end
	-- The server may add the prompt a moment after the part appears.
	holder.ChildAdded:Connect(function(child)
		if child:IsA("ProximityPrompt") then
			track(child)
		end
	end)
end

local function watchPlot(plot: Instance)
	plot:GetAttributeChangedSignal(OWNER_ATTRIBUTE):Connect(updateAll)
	updateAll()
end

function PlotPromptController.init() end

function PlotPromptController.start()
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(watchPlot)
	for _, plot in CollectionService:GetTagged(PLOT_TAG) do
		watchPlot(plot)
	end
	for _, tag in PROMPT_HOLDER_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watchHolder)
		for _, holder in CollectionService:GetTagged(tag) do
			watchHolder(holder)
		end
	end
end

return PlotPromptController
