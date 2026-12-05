--!strict
-- PlotPromptController: shows the counter prompts ("Sell ticket", "Serve
-- popcorn") only on YOUR plot, so you never see buttons for someone else's
-- cinema.
--
-- Cosmetic only. The server already ignores prompts on other plots
-- (BoxOffice checks the plot owner), so a hacked client gains nothing.
-- Works with StreamingEnabled: counters and prompts are picked up whenever
-- they stream in.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local COUNTER_TAGS = { "TicketCounter", "SnackCounter" }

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

local function watchCounter(counter: Instance)
	for _, child in counter:GetChildren() do
		if child:IsA("ProximityPrompt") then
			track(child)
		end
	end
	-- The server adds the prompt a moment after the counter appears.
	counter.ChildAdded:Connect(function(child)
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
	for _, tag in COUNTER_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watchCounter)
		for _, counter in CollectionService:GetTagged(tag) do
			watchCounter(counter)
		end
	end
end

return PlotPromptController
