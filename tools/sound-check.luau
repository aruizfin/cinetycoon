-- Sound check (D-063, docs/29-SOUND-AND-MUSIC.md section 9): a probe for a
-- Studio test, run on the CLIENT during Play (the Studio MCP's execute_luau
-- in the client, or the client's command bar). It keeps its helpers in
-- _G.soundCheck; run it again after every Play (Play gives the client a new
-- VM). It only listens and reads, except `goNear` (moves your character),
-- `setting` (asks the server for a setting, as the Settings panel does) and
-- `command` (types a dev command in chat). Claude can't hear Studio: this
-- reports what the engine says (loaded, length, playing, volume,
-- PlaybackLoudness); whether a sound is right is for a person to hear.
--
--   probe(seconds?)     every Audio cue once: loads? its length? plays? (each 0.8 s at half volume)
--   census()            every sound of ours playing now, and the SoundGroups' volumes
--   screens()           the screens by distance from your character: film on or off, title, Audience
--   goNear(i, studs)    stands your character `studs` from screen i's picture (negative: the other side)
--   log(i, seconds)     records 4 times a second: film time on screen i and each sound of ours playing
--   dump(from, to)      the recorded lines with film time from..to (nil = all)
--   moments(i)          the film moments (FilmMoments) of the film on screen i
--   setting(key, value) asks the server to change a setting, e.g. ("music", 0); returns what it says
--   command(text)       types a dev command in chat, e.g. "/mythic"
--   hideNames()         hides the plot signs, the player list and chat (screenshots); Stop puts them back
--
-- Locations are reported as "screen 2", "a guest", "on your screen": never a
-- plot or player name.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local FilmMoments = require(Shared:WaitForChild("FilmMoments"))
local FilmLoop = require(Shared:WaitForChild("Logic"):WaitForChild("FilmLoop"))
local Showtimes = require(Shared:WaitForChild("Logic"):WaitForChild("Showtimes"))

local SCREEN_TAG = "CinemaScreen"
local PICTURE_NAME = "Screen"
local PARAMS = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

local check = {}
_G.soundCheck = check

-- What each sound ID is, for the reports.
local names: { [string]: string } = {}
local function name(id: string, label: string)
	names[id] = if names[id] then names[id] .. "/" .. label else label
end
for key, cue in Audio.ui do
	name(cue.id, "ui." .. key)
end
for key, cue in Audio.star do
	name(cue.id, "star." .. key)
end
for key, cue in Audio.crowd do
	name(cue.id, "crowd." .. key)
end
for index, cue in Audio.lobby do
	name(cue.id, "lobby " .. index)
end
for title, music in Audio.films do
	name(music.sting.id, title .. " sting")
	name(music.bed.id, title .. " bed")
end
check.names = names

local list: { any } = {} -- screens(), nearest first

local function screenIndex(screen: Instance): string
	for index, entry in list do
		if entry.screen == screen then
			return "screen " .. index
		end
	end
	return "a screen"
end

-- Where a sound plays, without plot or player names.
local function where(sound: Sound): string
	if sound:IsDescendantOf(SoundService) then
		return "on your screen"
	end
	local parent = sound.Parent
	if
		parent
		and parent.Name == PICTURE_NAME
		and parent.Parent
		and CollectionService:HasTag(parent.Parent, SCREEN_TAG)
	then
		return screenIndex(parent.Parent)
	end
	local character = Players.LocalPlayer.Character
	if character and sound:IsDescendantOf(character) then
		return "your character"
	end
	local model = sound:FindFirstAncestorWhichIsA("Model")
	if
		model and (CollectionService:HasTag(model, "Dozing") or CollectionService:HasTag(model, "Spilling"))
	then
		return "a guest (" .. table.concat(CollectionService:GetTags(model), ",") .. ")"
	end
	if model and model:FindFirstChildWhichIsA("Humanoid") then
		return "a guest"
	end
	return "a part named " .. (if parent then parent.Name else "?")
end

local function line(sound: Sound): string
	return string.format(
		"%s @%s v%.2f t%.1f/%.1f L%.0f",
		names[sound.SoundId] or sound.SoundId,
		where(sound),
		sound.Volume,
		sound.TimePosition,
		sound.TimeLength,
		sound.PlaybackLoudness
	)
end

local function groups(): string
	local out = {}
	for _, child in SoundService:GetChildren() do
		if child:IsA("SoundGroup") then
			table.insert(out, string.format("%s %.2f", child.Name, child.Volume))
		end
	end
	return table.concat(out, ", ")
end

-- Every cue once: loads, its length against Audio's, the loudest
-- PlaybackLoudness while it plays `seconds` (default 0.8) at half volume.
function check.probe(seconds: number?): string
	local playFor = seconds or 0.8
	local cues: { { label: string, cue: Audio.Cue } } = {}
	local seen: { [string]: boolean } = {}
	local function add(label: string, cue: Audio.Cue)
		if cue.id ~= "" and not seen[cue.id] then
			seen[cue.id] = true
			table.insert(cues, { label = label, cue = cue })
		end
	end
	for key, cue in Audio.ui do
		add("ui." .. key, cue)
	end
	for key, cue in Audio.star do
		add("star." .. key, cue)
	end
	for key, cue in Audio.crowd do
		add("crowd." .. key, cue)
	end
	for index, cue in Audio.lobby do
		add("lobby " .. index, cue)
	end
	for title, music in Audio.films do
		add(title .. " sting", music.sting)
		add(title .. " bed", music.bed)
	end
	local folder = Instance.new("Folder")
	folder.Name = "SoundCheckProbe"
	folder.Parent = SoundService
	local sounds: { Sound } = {}
	for _, entry in cues do
		local sound = Instance.new("Sound")
		sound.SoundId = entry.cue.id
		sound.Volume = 0.5
		sound.Parent = folder
		table.insert(sounds, sound)
	end
	local status: { [string]: string } = {}
	ContentProvider:PreloadAsync(sounds, function(assetId: string, fetch: Enum.AssetFetchStatus)
		status[assetId] = fetch.Name
	end)
	local started = os.clock()
	while os.clock() - started < 15 do
		local all = true
		for _, sound in sounds do
			if not sound.IsLoaded then
				all = false
				break
			end
		end
		if all then
			break
		end
		task.wait(0.2)
	end
	local rows = {}
	local bad = 0
	for index, entry in cues do
		local sound = sounds[index]
		local peak = 0
		if sound.IsLoaded then
			sound:Play()
			local from = os.clock()
			while os.clock() - from < playFor do
				peak = math.max(peak, sound.PlaybackLoudness)
				RunService.Heartbeat:Wait()
			end
			sound:Stop()
		end
		local want = entry.cue.seconds
		local lengthOk = math.abs(sound.TimeLength - want) <= math.max(1.5, want * 0.1)
		local ok = sound.IsLoaded and peak > 0 and lengthOk
		if not ok then
			bad += 1
		end
		table.insert(
			rows,
			string.format(
				"%s %s (%s): loaded %s, %.1f s (Audio says %.1f), loudest %.0f %s",
				if ok then "ok " else "LOOK",
				entry.label,
				string.match(entry.cue.id, "%d+") or entry.cue.id,
				tostring(sound.IsLoaded),
				sound.TimeLength,
				want,
				peak,
				status[entry.cue.id] or ""
			)
		)
	end
	folder:Destroy()
	table.insert(
		rows,
		1,
		`{#cues} sounds, {bad} to look at (not loaded, silent, or not the length Audio says)`
	)
	return table.concat(rows, "\n")
end

-- Every sound of ours playing now (and every music track, playing or not).
function check.census(): string
	local rows = { "groups: " .. groups() }
	local function look(container: Instance)
		for _, item in container:GetDescendants() do
			if item:IsA("Sound") and names[item.SoundId] then
				local music = item.SoundGroup and item.SoundGroup.Name == "GameMusic"
				if item.IsPlaying or music then
					table.insert(rows, (if item.IsPlaying then "" else "(stopped) ") .. line(item))
				end
			end
		end
	end
	look(SoundService)
	look(Workspace)
	return table.concat(rows, "\n")
end

-- The screens with their film's state, nearest to your character first.
function check.screens(): string
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	local at = if root and root:IsA("BasePart")
		then root.Position
		elseif camera then camera.CFrame.Position
		else Vector3.zero
	local t = Workspace:GetServerTimeNow()
	table.clear(list)
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		local picture = screen:FindFirstChild(PICTURE_NAME)
		local epoch = screen:GetAttribute("ShowEpoch")
		if picture and picture:IsA("BasePart") and type(epoch) == "number" then
			local on, left = Showtimes.signAt(PARAMS, epoch, t)
			local show = Showtimes.showAt(PARAMS, epoch, t)
			table.insert(list, {
				screen = screen,
				picture = picture,
				distance = (picture.Position - at).Magnitude,
				on = on,
				left = left,
				-- the server's pick for this show (D-083), "" before it comes
				title = FilmLoop.titleOf(
					show,
					screen:GetAttribute(FilmLoop.ATTRIBUTES[1]),
					screen:GetAttribute(FilmLoop.ATTRIBUTES[2])
				) or "",
			})
		end
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	local rows = {}
	for index, entry in list do
		table.insert(
			rows,
			string.format(
				"screen %d: %.0f studs, %s, film %s %.1f s, Audience %s",
				index,
				entry.distance,
				entry.title,
				if entry.on then "ON, ends in" else "off, starts in",
				entry.left,
				tostring(entry.screen:GetAttribute("Audience"))
			)
		)
	end
	return if #rows > 0 then table.concat(rows, "\n") else "no screens with a show clock"
end

local function entryOf(index: number)
	local entry = list[index]
	assert(entry, "run screens() first; no screen " .. tostring(index))
	return entry
end

-- Film time on a screen now: seconds into the film, or minus the seconds
-- until it starts.
local function filmTime(entry): number
	local epoch = entry.screen:GetAttribute("ShowEpoch")
	local on, left = Showtimes.signAt(PARAMS, epoch, Workspace:GetServerTimeNow())
	return if on then Config.FILM_SECONDS - left else -left
end

function check.goNear(index: number, studs: number): string
	local entry = entryOf(index)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	assert(root and root:IsA("BasePart"), "no character")
	local picture: BasePart = entry.picture
	local spot = picture.Position + picture.CFrame.LookVector * studs
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Instance }
	local hit = Workspace:Raycast(spot + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
	local stand = if hit then hit.Position + Vector3.new(0, 3, 0) else spot
	root.CFrame = CFrame.lookAt(stand, Vector3.new(picture.Position.X, stand.Y, picture.Position.Z))
	return string.format(
		"standing %.0f studs from screen %d's picture",
		(picture.Position - stand).Magnitude,
		index
	)
end

function check.moments(index: number): string
	local entry = entryOf(index)
	local film = FilmMoments.forTitle(entry.title)
	if film == nil then
		return entry.title .. ": no moments"
	end
	local rows = {}
	for _, moment in film.moments do
		local extra = (if moment.spill then " +spill" else "") .. (if moment.wake then " +wake" else "")
		table.insert(rows, string.format("%.1f s %s%s", moment.at, tostring(moment.kind), extra))
	end
	return entry.title .. ": " .. table.concat(rows, ", ")
end

-- Records for `seconds`, 4 times a second, in the background.
function check.log(index: number, seconds: number): string
	local entry = entryOf(index)
	local rows: { { t: number, text: string } } = {}
	check.rows = rows
	local tracked: { [Sound]: boolean } = {}
	for _, item in Workspace:GetDescendants() do
		if item:IsA("Sound") and names[item.SoundId] then
			tracked[item] = true
		end
	end
	local added = Workspace.DescendantAdded:Connect(function(item)
		if item:IsA("Sound") then
			tracked[item] = true
		end
	end)
	local started = os.clock()
	task.spawn(function()
		while os.clock() - started < seconds do
			local parts = { string.format("t=%6.2f", filmTime(entry)) }
			for _, item in SoundService:GetDescendants() do
				if item:IsA("Sound") and item.IsPlaying and names[item.SoundId] then
					table.insert(parts, line(item))
				end
			end
			for sound in tracked do
				if sound.Parent == nil then
					tracked[sound] = nil
				elseif sound.IsPlaying and names[sound.SoundId] then
					table.insert(parts, line(sound))
				end
			end
			table.insert(parts, "Audience " .. tostring(entry.screen:GetAttribute("Audience")))
			table.insert(rows, { t = filmTime(entry), text = table.concat(parts, " | ") })
			task.wait(0.25)
		end
		added:Disconnect()
	end)
	return `logging screen {index} ({entry.title}) for {seconds} s`
end

function check.dump(from: number?, to: number?): string
	local out = {}
	for _, row in check.rows or {} do
		if (from == nil or row.t >= from) and (to == nil or row.t <= to) then
			table.insert(out, row.text)
		end
	end
	return table.concat(out, "\n")
end

function check.setting(key: string, value: number | string): string
	local player = Players.LocalPlayer
	local attribute = "Setting_" .. key
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestSetting") :: RemoteEvent
	remote:FireServer(key, value)
	local started = os.clock()
	while os.clock() - started < 3 and player:GetAttribute(attribute) ~= value do
		task.wait(0.1)
	end
	task.wait(0.5) -- MusicController reacts on its next tick
	return string.format("%s = %s; groups: %s", attribute, tostring(player:GetAttribute(attribute)), groups())
end

function check.command(text: string): string
	task.spawn(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general and general:IsA("TextChannel") then
			general:SendAsync(text)
		end
	end)
	return "sent " .. text
end

function check.hideNames(): string
	local hidden = 0
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SurfaceGui") and item.Parent and item.Parent.Name == "Sign" then
			item.Enabled = false
			hidden += 1
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
	end)
	return `{hidden} sign surfaces hidden; player list and chat off`
end

return "soundCheck ready: " .. groups()
