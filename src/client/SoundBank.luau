--!strict
-- SoundBank: plays a sound by asset ID at a part, or on your screen, on time;
-- and hands out the music's long tracks (D-063, docs/29-SOUND-AND-MUSIC.md).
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
-- every one plays in one of two SoundGroups: the Settings' SOUNDS
-- (GameSounds: sales, menus, build mode, the carpet, the audience) and
-- MUSIC (GameMusic: the lobby and the films). SettingsController sets both.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FOLDER_NAME = "SoundBank"
local GROUP_NAME = "GameSounds"
local MUSIC_GROUP_NAME = "GameMusic"
local LIFETIME = 10 -- seconds; a sound whose Ended never fires is removed anyway
local FADE_OUT = 0.3 -- seconds: a sound cut short (`stopAfter`) fades out this fast

-- Recordings that play from this many seconds in, not from their beginning
-- (measured in the Studio tests of PR #99 and PR #107). Most begin with
-- silence, so they landed late: the opossum's thud came 0.12 s after it hit
-- the floor. Of the last two we want one part only.
local START_AT: { [string]: number } = {
	["rbxassetid://9113480917"] = 0.1, -- "Body Fall Thud 1": the opossum plays dead
	["rbxassetid://9116453449"] = 0.18, -- "Male Reaction 2": the fox's MAH!
	["rbxassetid://9125715516"] = 0.14, -- "Ninja Robe Swish 15": the squirrel's screens snap open
	["rbxassetid://9119197896"] = 0.64, -- "Slide Whistle 1" slides down until here, then up: the squirrel jumps
	["rbxassetid://9117845085"] = 6.15, -- "Popping Corn 4": where its kernels pop the fastest, for the squirrel's cheeks
}

export type Options = {
	volume: number?, -- default 0.5 (Roblox's default)
	rollOffMode: Enum.RollOffMode?, -- default Inverse
	minDistance: number?, -- full volume within this many studs; default 10
	maxDistance: number?, -- silent past this many studs; default 10000
	speed: number?, -- PlaybackSpeed: a little higher or lower pitch (1 = as recorded)
	stopAfter: number?, -- seconds: fade out and stop then (nil = play it all)
}

-- What playCue needs of an Audio.Cue (shared/Audio).
export type Cue = { id: string, volume: number, play: number? }

local SoundBank = {}

local templates: { [string]: Sound } = {}
local folder: Folder? = nil
local groups: { [string]: SoundGroup } = {}
local volumes: { [string]: number } = { [GROUP_NAME] = 1, [MUSIC_GROUP_NAME] = 1 }
local lastUiAt = -math.huge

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

-- A SoundGroup in SoundService: its Volume is a Settings volume.
local function group(name: string): SoundGroup
	local existing = groups[name]
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("SoundGroup")
	made.Name = name
	made.Volume = volumes[name] or 1
	made.Parent = SoundService
	groups[name] = made
	return made
end

local function setGroupVolume(name: string, level: number)
	volumes[name] = math.clamp(level, 0, 1)
	group(name).Volume = volumes[name]
end

-- How loud every sound plays, 0 to 1 (1 = the game's own mix): the
-- Settings' SOUNDS. Sounds already playing follow at once.
function SoundBank.setVolume(level: number)
	setGroupVolume(GROUP_NAME, level)
end

-- How loud the music plays, 0 to 1: the Settings' MUSIC.
function SoundBank.setMusicVolume(level: number)
	setGroupVolume(MUSIC_GROUP_NAME, level)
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
	sound.SoundGroup = group(GROUP_NAME) -- a clone keeps it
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

-- Plays a clone once, then removes it: when it ends, after `stopAfter`
-- (faded out), or after LIFETIME at the latest.
local function playOnce(sound: Sound, stopAfter: number?)
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	local start = START_AT[sound.SoundId]
	if start then
		sound.TimePosition = start
	end
	sound:Play()
	local cut = stopAfter
	if cut and cut < LIFETIME then
		task.delay(cut, function()
			if sound.Parent then
				local fade = TweenService:Create(sound, TweenInfo.new(FADE_OUT), { Volume = 0 })
				fade.Completed:Once(function()
					sound:Destroy()
				end)
				fade:Play()
			end
		end)
	end
	task.delay(LIFETIME, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- Plays `soundId` from `parent` (a part or attachment: the sound comes from
-- there and fades with distance). "" = no sound picked yet: plays nothing.
function SoundBank.play(soundId: string, parent: Instance, options: Options?)
	if soundId == "" then
		return
	end
	local sound = template(soundId):Clone()
	local stopAfter: number? = nil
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
		if options.speed then
			sound.PlaybackSpeed = options.speed
		end
		stopAfter = options.stopAfter
	end
	sound.Parent = parent
	playOnce(sound, stopAfter)
end

-- On your screen only: a Sound in SoundService has no place in the world.
local function playOnScreen(soundId: string, volume: number?, speed: number?, stopAfter: number?)
	if soundId == "" then
		return
	end
	local sound = template(soundId):Clone()
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = speed or 1
	sound.Parent = bankFolder()
	playOnce(sound, stopAfter)
end

-- Plays `soundId` on your screen only, at the same loudness wherever you
-- are: the sound of something you did (build mode's answers, an upgrade
-- bought, a toast; docs/05-UI.md 4.3). `speed` changes the pitch a little,
-- so a sound heard often doesn't tire (1 = as recorded).
function SoundBank.playUi(soundId: string, volume: number?, speed: number?, stopAfter: number?)
	if soundId == "" then
		return
	end
	lastUiAt = os.clock()
	playOnScreen(soundId, volume, speed, stopAfter)
end

-- A button's quiet click (every candy button, Ui/Kit): on your screen, and
-- it is not the action's sound (sinceUi), so the answer that follows it
-- still sounds.
function SoundBank.playClick(cue: Cue)
	playOnScreen(cue.id, cue.volume, 1, cue.play)
end

-- Seconds since the last playUi: a toast keeps quiet right after another
-- action's sound, so one action makes one sound (ToastController).
function SoundBank.sinceUi(): number
	return os.clock() - lastUiAt
end

-- Plays an Audio cue (shared/Audio): at its volume, cut at its `play`
-- seconds. From `parent` with `options` (as `play`), or on your screen when
-- there is no parent.
function SoundBank.playCue(cue: Cue, parent: Instance?, options: Options?)
	if parent == nil then
		SoundBank.playUi(cue.id, cue.volume, if options then options.speed else nil, cue.play)
		return
	end
	local merged: Options = {
		volume = cue.volume,
		stopAfter = cue.play,
	}
	if options then
		merged.rollOffMode = options.rollOffMode
		merged.minDistance = options.minDistance
		merged.maxDistance = options.maxDistance
		merged.speed = options.speed
		if options.volume then
			merged.volume = options.volume
		end
		if options.stopAfter then
			merged.stopAfter = options.stopAfter
		end
	end
	SoundBank.play(cue.id, parent, merged)
end

-- A long sound the caller plays, fades and destroys itself: a music track
-- (`music` = true: in the Settings' MUSIC) or a loop such as a snore. In
-- `parent` (a part: heard from there), or on your screen when nil. Nil for
-- "" (nothing picked). It starts stopped, at volume 0.
--
-- A music track is a Sound of its own, not a clone of a kept one: tracks
-- run minutes, and a kept Sound would hold every one heard in memory for
-- the whole session. Its audio loads when asked for (a moment late, under
-- a fade in), or at once if preload kept its ID (the films' stings).
function SoundBank.track(soundId: string, parent: Instance?, music: boolean): Sound?
	if soundId == "" then
		return nil
	end
	local sound: Sound
	if music then
		sound = Instance.new("Sound")
		sound.Name = soundId
		sound.SoundId = soundId
		sound.SoundGroup = group(MUSIC_GROUP_NAME)
	else
		sound = template(soundId):Clone()
	end
	sound.Volume = 0
	sound.Parent = parent or bankFolder()
	return sound
end

return SoundBank
