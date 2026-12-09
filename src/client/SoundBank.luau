--!strict
-- SoundBank: plays a sound by asset ID at a part, on time.
--
-- Roblox drops a sound's audio once the last Sound with that ID is
-- destroyed. When every sale made a new Sound and destroyed it afterwards,
-- each rare sound loaded again every time and started 0.23 to 0.30 s late,
-- so the Pellicano's clap landed after its beak slammed (PR #13 Studio test).
-- The bank keeps one silent Sound per ID alive in SoundService, loaded at
-- start, and every play is a clone of it: ready at once (0.000 s in Studio).
--
-- COSMETIC ONLY, client side. Every sound in the game goes through here
-- (tests/Sounds.spec checks that no controller makes its own Sound), so
-- every one plays in one SoundGroup: the Settings' Sounds volume
-- (SettingsController calls setVolume).

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local FOLDER_NAME = "SoundBank"
local GROUP_NAME = "GameSounds"
local LIFETIME = 10 -- seconds; a sound whose Ended never fires is removed anyway

export type Options = {
	volume: number?, -- default 0.5 (Roblox's default)
	rollOffMode: Enum.RollOffMode?, -- default Inverse
	minDistance: number?, -- full volume within this many studs; default 10
	maxDistance: number?, -- silent past this many studs; default 10000
}

local SoundBank = {}

local templates: { [string]: Sound } = {}
local folder: Folder? = nil
local group: SoundGroup? = nil
local volume = 1

local function bankFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = FOLDER_NAME
	made.Parent = SoundService
	folder = made
	return made
end

-- The SoundGroup every sound plays in: its Volume is the Settings' Sounds.
local function soundGroup(): SoundGroup
	local existing = group
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("SoundGroup")
	made.Name = GROUP_NAME
	made.Volume = volume
	made.Parent = SoundService
	group = made
	return made
end

-- How loud every sound plays, 0 to 1 (1 = the game's own mix): the
-- Settings' Sounds. Sounds already playing follow at once.
function SoundBank.setVolume(level: number)
	volume = math.clamp(level, 0, 1)
	soundGroup().Volume = volume
end

-- The Sound kept alive for this ID (made the first time it is asked for).
local function template(soundId: string): Sound
	local existing = templates[soundId]
	if existing and existing.Parent then
		return existing
	end
	local sound = Instance.new("Sound")
	sound.Name = soundId
	sound.SoundId = soundId
	sound.SoundGroup = soundGroup() -- a clone keeps it
	sound.Parent = bankFolder()
	templates[soundId] = sound
	return sound
end

-- Keeps these sounds loaded from now on and loads them now. Yields until
-- they load or fail, so call it in its own thread (task.spawn). Empty IDs
-- (no sound picked yet) are skipped.
function SoundBank.preload(soundIds: { string })
	local list: { Instance } = {}
	for _, soundId in soundIds do
		if soundId ~= "" then
			table.insert(list, template(soundId))
		end
	end
	if #list == 0 then
		return
	end
	local ok, err = pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	if not ok then
		warn(`[SoundBank] preload failed: {err}`)
	end
end

-- Plays `soundId` from `parent` (a part or attachment: the sound comes from
-- there and fades with distance). "" = no sound picked yet: plays nothing.
function SoundBank.play(soundId: string, parent: Instance, options: Options?)
	if soundId == "" then
		return
	end
	local sound = template(soundId):Clone()
	if options then
		if options.volume then
			sound.Volume = options.volume
		end
		if options.rollOffMode then
			sound.RollOffMode = options.rollOffMode
		end
		if options.minDistance then
			sound.RollOffMinDistance = options.minDistance
		end
		if options.maxDistance then
			sound.RollOffMaxDistance = options.maxDistance
		end
	end
	sound.Parent = parent
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(LIFETIME, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

return SoundBank
