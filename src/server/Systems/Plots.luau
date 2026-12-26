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
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local CinemaName = require(Logic:WaitForChild("CinemaName"))
local Slots = require(Logic:WaitForChild("Slots"))

local PLOT_TAG = "Plot"
local OWNER_ATTRIBUTE = "OwnerUserId"
local STAR_BOARD = "SignStars" -- the board over the sign for the cinema's stars

local Plots = {}

local plotList: { Model } = {} -- sorted by PlotIndex
local plotByPlayer: { [Player]: Model } = {}
local ownerByPlot: { [Model]: Player } = {}
-- Names players gave their cinemas, once Roblox's text filter passed them
-- (CinemaNames, D-058). A player missing here has the default name.
local ownNames: { [Player]: string } = {}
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

-- The cinema's stars on the board over its sign (D-082), on every label in
-- it; with no stars ("") the board is hidden. A plot may have no board.
local function setSignStars(plot: Model, stars: string)
	local board = plot:FindFirstChild(STAR_BOARD)
	if board == nil or not board:IsA("BasePart") then
		return
	end
	local shown = stars ~= ""
	board.Transparency = if shown then 0 else 1
	for _, item in board:GetDescendants() do
		if item:IsA("SurfaceGui") then
			item.Enabled = shown
		elseif item:IsA("TextLabel") then
			item.Text = stars
		end
	end
end

-- Every character walks at Config.PLAYER_WALK_SPEED. StarterPlayer gives it
-- to characters that spawn from now on; one that spawned before this server
-- started (a Studio test) gets it here. Build mode stops the walk on the
-- client and gives back whatever it was (BuildCamera).
local function setWalkSpeed(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Config.PLAYER_WALK_SPEED
	end
end

-- Every avatar stands Config.AVATAR_HEIGHT_MIN to AVATAR_HEIGHT_MAX studs
-- tall (D-042), so it fits the cinema: 10-stud walls, guests 5 to 5.7
-- studs. Taller or shorter ones are scaled as a whole, so they keep their
-- own build; one in between is left as it is. The server does it rather
-- than Studio's Avatar Settings, which code can't read or check. The rule
-- stands in for the place's Avatar Settings for that character: the parts
-- it leaves out (animations, collisions, accessories, clothing) take
-- Roblox's defaults. Only R15 bodies scale.
local function fitAvatar(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local rules = Instance.new("AvatarRules")
	local body = Instance.new("AvatarBodyRules")
	body.ScaleMode = Enum.AvatarSettingsScaleMode.CustomScale
	body.CustomWorldHeight = NumberRange.new(Config.AVATAR_HEIGHT_MIN, Config.AVATAR_HEIGHT_MAX)
	body.Parent = rules
	local ok, err = pcall(function()
		humanoid:ApplyAvatarRulesAsync(rules)
	end)
	rules:Destroy() -- read once, when applied
	if not ok then
		warn(
			`[Plots] could not scale an avatar to {Config.AVATAR_HEIGHT_MIN}-{Config.AVATAR_HEIGHT_MAX} studs: {err}`
		)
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
	setSign(plot, Plots.cinemaName(player))

	for _, callback in assignedCallbacks do
		task.spawn(callback, player, plot)
	end
	if player.Character then
		moveCharacterToPlot(player, player.Character)
	end
end

local function release(player: Player)
	ownNames[player] = nil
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
	setSignStars(plot, "")
	-- Roblox can let one player too many in for a moment while somebody
	-- leaves: a player still without a cinema gets this one. The one leaving
	-- can still be in the list here.
	for _, waiting in Players:GetPlayers() do
		if waiting ~= player and not plotByPlayer[waiting] then
			assign(waiting)
			break
		end
	end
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
		setSignStars(instance, "")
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

-- The name on `player`'s sign: the one they gave their cinema, or
-- "<DisplayName>'s Cinema" (D-058). Safe to show anyone.
function Plots.cinemaName(player: Player): string
	return ownNames[player] or CinemaName.default(player.DisplayName)
end

-- Puts `name` on `player`'s sign, or with nil the default name. Only for a
-- name Roblox's text filter passed for everyone (CinemaNames).
function Plots.setCinemaName(player: Player, name: string?)
	if player.Parent == nil then
		return -- left: their plot is free again
	end
	if name then
		ownNames[player] = name
	else
		ownNames[player] = nil
	end
	local plot = plotByPlayer[player]
	if plot then
		setSign(plot, Plots.cinemaName(player))
	end
end

-- Shows `player`'s cinema stars over their sign, for everyone to see:
-- `stars` holds one star emoji each, "" for none (Systems/Appeal, D-082).
function Plots.setStars(player: Player, stars: string)
	local plot = plotByPlayer[player]
	if plot then
		setSignStars(plot, stars)
	end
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

-- The ways guests walk on the street (docs/04-BUILDING-A-PLOT.md): the
-- folder `name` ("StreetIn" or "StreetOut") in "Markers" holds a folder per
-- way, each with marker parts named 1, 2, ... in walking order. Returns each
-- way's positions; ways with no "1" are left out. Empty when the plot has
-- none (guests then appear at the entrance and vanish at the exit).
function Plots.markerWays(plot: Model, name: string): { { Vector3 } }
	local ways: { { Vector3 } } = {}
	local markers = plot:FindFirstChild("Markers")
	local folder = markers and markers:FindFirstChild(name)
	if folder == nil then
		return ways
	end
	for _, path in folder:GetChildren() do
		local points: { Vector3 } = {}
		while true do
			local point = path:FindFirstChild(tostring(#points + 1))
			if point == nil or not point:IsA("BasePart") then
				break
			end
			table.insert(points, point.Position)
		end
		if #points > 0 then
			table.insert(ways, points)
		end
	end
	return ways
end

function Plots.onAssigned(callback: (Player, Model) -> ())
	table.insert(assignedCallbacks, callback)
	for player, plot in plotByPlayer do
		task.spawn(callback, player, plot)
	end
end

-- `callback` clears the plot without waiting: the next owner can get it the
-- moment every callback has run.
function Plots.onReleased(callback: (Player, Model) -> ())
	table.insert(releasedCallbacks, callback)
end

function Plots.init()
	StarterPlayer.CharacterWalkSpeed = Config.PLAYER_WALK_SPEED
	-- Shift runs (SprintController, D-049), so Roblox's Shift Lock is off:
	-- the default each player who joins gets (hidden from Studio's
	-- Properties window since 2023, still set from code).
	StarterPlayer.EnableMouseLockOption = false
end

function Plots.start()
	CollectionService:GetInstanceAddedSignal(PLOT_TAG):Connect(addPlot)
	for _, instance in CollectionService:GetTagged(PLOT_TAG) do
		addPlot(instance)
	end

	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			setWalkSpeed(character)
			task.spawn(fitAvatar, character)
			-- Wait one frame so the default spawn finishes, then move to the plot.
			task.defer(moveCharacterToPlot, player, character)
		end)
		if player.Character then
			setWalkSpeed(player.Character)
			task.spawn(fitAvatar, player.Character)
		end
		assign(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(release)
end

return Plots
