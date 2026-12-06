--!strict
-- Plots: every player owns one cinema plot on a shared server, like the
-- restaurants in Restaurant Tycoon.
--
-- A plot is any Model tagged "Plot" (see docs/04-BUILDING-A-PLOT.md for what
-- it must contain). The Greybox system builds placeholder plots until the
-- real map exists. Set the server's max players to the number of plots.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Slots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic"):WaitForChild("Slots"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"

local Plots = {}

local plotList: { Model } = {} -- sorted by PlotIndex
local plotByPlayer: { [Player]: Model } = {}
local ownerByPlot: { [Model]: Player } = {}
local assignedCallbacks: { (Player, Model) -> () } = {}
local releasedCallbacks: { (Player, Model) -> () } = {}

local function plotIndexOf(plot: Model): number
	local index = plot:GetAttribute("PlotIndex")
	return if type(index) == "number" then index else math.huge
end

-- Every label on the sign: a sign can say it on both faces.
local function setSign(plot: Model, text: string)
	local sign = plot:FindFirstChild("Sign")
	if sign == nil then
		return
	end
	for _, item in sign:GetDescendants() do
		if item:IsA("TextLabel") then
			item.Text = text
		end
	end
end

local function moveCharacterToPlot(player: Player, character: Model)
	local plot: Model? = plotByPlayer[player]
	if plot == nil then
		return
	end
	local spawnMarker = Plots.marker(plot, "OwnerSpawn")
	if spawnMarker then
		character:PivotTo(spawnMarker.CFrame + Vector3.new(0, 3, 0))
	end
end

local function assign(player: Player)
	if plotByPlayer[player] then
		return
	end
	local taken: { [number]: boolean } = {}
	for index, plot in plotList do
		if ownerByPlot[plot] then
			taken[index] = true
		end
	end
	local index = Slots.firstFree(taken, #plotList)
	if index == nil then
		warn(`[Plots] no free plot for {player.Name}; set max players to {#plotList}`)
		return
	end
	local plot = plotList[index]
	plotByPlayer[player] = plot
	ownerByPlot[plot] = player
	plot:SetAttribute(OWNER_ATTRIBUTE, player.UserId)
	setSign(plot, `{player.DisplayName}'s Cinema`)

	for _, callback in assignedCallbacks do
		task.spawn(callback, player, plot)
	end
	if player.Character then
		moveCharacterToPlot(player, player.Character)
	end
end

local function release(player: Player)
	local plot: Model? = plotByPlayer[player]
	if plot == nil then
		return
	end
	for _, callback in releasedCallbacks do
		task.spawn(callback, player, plot)
	end
	plotByPlayer[player] = nil
	ownerByPlot[plot] = nil
	plot:SetAttribute(OWNER_ATTRIBUTE, 0)
	setSign(plot, "Free plot")
end

local function addPlot(instance: Instance)
	if not instance:IsA("Model") then
		warn(`[Plots] {instance:GetFullName()} is tagged Plot but is not a Model`)
		return
	end
	if table.find(plotList, instance) then
		return
	end
	table.insert(plotList, instance)
	table.sort(plotList, function(a, b)
		return plotIndexOf(a) < plotIndexOf(b)
	end)
	if not ownerByPlot[instance] then
		instance:SetAttribute(OWNER_ATTRIBUTE, 0)
		setSign(instance, "Free plot")
	end
	-- A new plot may be the one a waiting player needs.
	for _, player in Players:GetPlayers() do
		if not plotByPlayer[player] then
			assign(player)
		end
	end
end

-- PUBLIC API ---------------------------------------------------------------

function Plots.getPlot(player: Player): Model?
	return plotByPlayer[player]
end

-- Returns the player who owns the plot that `instance` is inside, if any.
function Plots.ownerOf(instance: Instance): Player?
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, PLOT_TAG) then
			return ownerByPlot[current]
		end
		current = current.Parent
	end
	return nil
end

-- Finds a marker part by name in the plot's "Markers" folder.
function Plots.marker(plot: Model, name: string): BasePart?
	local markers = plot:FindFirstChild("Markers")
	local marker = markers and markers:FindFirstChild(name)
	if marker and marker:IsA("BasePart") then
		return marker
	end
	return nil
end

-- Returns numbered markers in order: prefix1, prefix2, ... (stops at the first gap).
function Plots.markerSeries(plot: Model, prefix: string): { BasePart }
	local series: { BasePart } = {}
	local index = 1
	while true do
		local marker = Plots.marker(plot, `{prefix}{index}`)
		if marker == nil then
			break
		end
		table.insert(series, marker)
		index += 1
	end
	return series
end

function Plots.onAssigned(callback: (Player, Model) -> ())
	table.insert(assignedCallbacks, callback)
	for player, plot in plotByPlayer do
		task.spawn(callback, player, plot)
	end
end

function Plots.onReleased(callback: (Player, Model) -> ())
	table.insert(releasedCallbacks, callback)
end

function Plots.init() end

function Plots.start()
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(addPlot)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		addPlot(instance)
	end

	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			-- Wait one frame so the default spawn finishes, then move to the plot.
			task.defer(moveCharacterToPlot, player, character)
		end)
		assign(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(release)
end

return Plots
