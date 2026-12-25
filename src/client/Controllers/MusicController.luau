--!strict
-- MusicController: the game's music and its films' audiences (Decision
-- D-063, docs/29-SOUND-AND-MUSIC.md), on this client only.
--
--   * The lobby: Audio.lobby's tracks one after another on your screen, in
--     a shuffled order, each fading into the next. It sinks away as you
--     come near a film that is on, and comes back when you walk out or the
--     film ends.
--   * A film: the nearest screen whose film is on, within filmFar studs of
--     the camera, plays its sting over the title card and its bed under the
--     scenes and THE END, from the screen (full within filmNear, fading
--     out by filmFar). On the show clock: every client hears the same bar
--     at the same second of the film. One film's music at a time: walking
--     from one room to the next fades one out and the other in.
--   * Its audience: at each moment of a film (FilmMoments) the crowd
--     laughs, gasps, boos, sighs or cheers from the screen, louder for a
--     fuller room: the screen's "Audience" attribute, guests watching it on
--     this client (AudienceController, D-064; none or 0 = silent, and then
--     the music doesn't dip for it either). A guest tagged "Dozing" snores
--     (heard only near them) and snorts if they wake at a moment marked
--     `wake`; one tagged "Spilling" spills their popcorn with a rustle.
--
-- Settings: MUSIC (the lobby and the films' music; at 0 none plays at all,
-- for players who stream or play their own) and SOUNDS (the audience).
-- Every sound comes from SoundBank. A track that fails to load (a licensed
-- track can be taken down) is skipped; the game goes on without it.
--
-- COSMETIC ONLY: nothing is sent to the server. Budget: one loop TICK times
-- a second reading the screens' clocks; at most two film tracks, two lobby
-- tracks (crossfading) and MAX_SNORES snores at once.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local FilmMoments = require(Shared:WaitForChild("FilmMoments"))
local Logic = Shared:WaitForChild("Logic")
local FilmAudio = require(Logic:WaitForChild("FilmAudio"))
local FilmLoop = require(Logic:WaitForChild("FilmLoop"))
local FilmReel = require(Logic:WaitForChild("FilmReel"))
local Showtimes = require(Logic:WaitForChild("Showtimes"))

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))

local SCREEN_TAG = "CinemaScreen" -- Shows tags each screen model
local PICTURE_NAME = "Screen" -- a screen's picture part (docs/06-BUILD-ITEMS.md)
local AUDIENCE_ATTRIBUTE = "Audience" -- AudienceController: guests watching this screen here
local DOZING_TAG = "Dozing" -- AudienceController: on a dozing guest's model
local SPILLING_TAG = "Spilling" -- AudienceController: on a guest's model as they spill

local TICK_SECONDS = 0.1
local RESYNC_SECONDS = 0.4 -- a film track this far off the show clock jumps back to it
local LATE_SECONDS = 0.6 -- a moment first seen later than this is skipped (as AudienceController)
local WAKE_WINDOW = 0.8 -- seconds: a dozer whose tag goes this close to a `wake` moment woke at it
local DOZER_SCREEN_STUDS = 150 -- a dozer watches the nearest screen with its film on within this
local LOAD_GIVE_UP = 15 -- seconds: a lobby track not loaded by then is skipped
local RETRY_SECONDS = 60 -- when every lobby track failed: try again after this
local MAX_SNORES = 3
local TAIL_SECONDS = 0.1 -- a film track this near its end is left to finish, not started again
local NO_MOMENTS: { number } = table.freeze({} :: { number })

local mix = Audio.mix

-- How a screen's sounds carry: full within filmNear, gone at filmFar.
local FILM_SOUND: SoundBank.Options = {
	rollOffMode = Enum.RollOffMode.Linear,
	minDistance = mix.filmNear,
	maxDistance = mix.filmFar,
}
-- A guest's own sounds (a snore, a spill) are heard only near them.
local GUEST_NEAR = 8
local GUEST_FAR = 45

local PARAMS: Showtimes.Params = {
	cycleSeconds = Config.SHOW_CYCLE_SECONDS,
	filmSeconds = Config.FILM_SECONDS,
	stagger = Config.SHOW_STAGGER,
	walkSeconds = Config.WALK_TO_SEAT_SECONDS,
	lateSeconds = Config.LATE_SEATING_SECONDS,
}

-- When the music plays in a film (Logic/FilmReel's parts).
local TIMING: FilmAudio.Timing = {
	stingAt = Config.FILM_SECONDS * FilmReel.LEADER_SHARE, -- the title card
	bedFrom = Config.FILM_SECONDS * (FilmReel.LEADER_SHARE + FilmReel.TITLE_SHARE), -- scene 1
	bedTo = Config.FILM_SECONDS, -- the film's end, after THE END
	stingFade = mix.stingFade,
	bedFade = mix.bedFade,
	outFade = mix.outFade,
	dip = mix.dip,
	dipSeconds = mix.dipSeconds,
}

-- A film on a screen, as this client sees it now.
type Film = {
	screen: Model,
	picture: BasePart,
	show: number, -- Showtimes.showAt: which showing
	title: string,
	filmTime: number, -- seconds into the film
	distance: number, -- studs from the camera to the picture
}

-- One film's music, playing from its screen.
type Voice = {
	screen: Model,
	show: number,
	music: Audio.FilmMusic,
	moments: { number }, -- when its bed dips
	sting: Sound?,
	bed: Sound?,
	gain: number, -- 0 to 1: up while it is the nearest film, down after
	wanted: boolean,
}

-- One lobby track.
type Track = {
	sound: Sound,
	cue: Audio.Cue,
	gain: number, -- 0 to 1: fades in, and out when `leaving`
	leaving: boolean,
	born: number, -- os.clock() it was asked for
}

-- A dozing guest's snore.
type Dozer = {
	sound: Sound?,
	screen: Model?, -- the screen they doze in front of
}

local MusicController = {}

local random = Random.new()
local voices: { Voice } = {}
local tracks: { Track } = {} -- the lobby: the one playing last, older ones fading out
local order: { number } = {} -- the lobby's tracks still to play this time round
local lastTrack: number? = nil
local failures = 0 -- lobby tracks in a row that would not load
local retryAt = 0 -- os.clock(): when to try the lobby again after every track failed
local lobbyShare = 1 -- the lobby's share of its volume now (eases towards the target)
local seen: { [Model]: { show: number, filmTime: number } } = {} -- the moments each screen has passed
local momentTimes: { [string]: { number } } = {} -- by title
local dozers: { [Instance]: Dozer } = {}
local snoring = 0

-- Where a guest model's sounds come from: its head, else any part of it.
local function partOf(model: Instance): BasePart?
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head
	end
	if model:IsA("Model") and model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

-- The film on `screen` at `t`, or nil (off, not set up, or streamed out).
local function filmOn(screen: Instance, t: number, from: Vector3): Film?
	if not screen:IsA("Model") then
		return nil
	end
	local epoch = screen:GetAttribute("ShowEpoch")
	local picture = screen:FindFirstChild(PICTURE_NAME)
	if type(epoch) ~= "number" or picture == nil or not picture:IsA("BasePart") then
		return nil
	end
	local on, left = Showtimes.signAt(PARAMS, epoch, t)
	if not on then
		return nil
	end
	local show = Showtimes.showAt(PARAMS, epoch, t)
	-- The server's pick for this show (Shows, D-083: ShowFilm0/ShowFilm1).
	local title = FilmLoop.titleOf(
		show,
		screen:GetAttribute(FilmLoop.ATTRIBUTES[1]),
		screen:GetAttribute(FilmLoop.ATTRIBUTES[2])
	)
	if title == nil then
		return nil
	end
	return {
		screen = screen,
		picture = picture,
		show = show,
		title = title,
		filmTime = Config.FILM_SECONDS - left,
		distance = (picture.Position - from).Magnitude,
	}
end

-- When a film's audience reacts, in seconds into it.
local function timesOf(title: string): { number }
	local known = momentTimes[title]
	if known then
		return known
	end
	local times: { number } = {}
	local film = FilmMoments.forTitle(title)
	if film then
		for _, moment in film.moments do
			table.insert(times, moment.at)
		end
	end
	momentTimes[title] = times
	return times
end

-- How loud this screen's audience is, as a share (0 = silent).
local function crowdOf(screen: Instance): number
	local watching = screen:GetAttribute(AUDIENCE_ATTRIBUTE)
	return FilmAudio.crowdShare(
		if type(watching) == "number" then watching else nil,
		mix.crowdFull,
		mix.crowdLeast
	)
end

-- THE FILMS' MUSIC ----------------------------------------------------------

local function dropVoice(index: number)
	local voice = table.remove(voices, index)
	if voice then
		if voice.sting then
			voice.sting:Destroy()
		end
		if voice.bed then
			voice.bed:Destroy()
		end
	end
end

local function filmTrack(cue: Audio.Cue, picture: BasePart): Sound?
	local sound = SoundBank.track(cue.id, picture, true)
	if sound then
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = mix.filmNear
		sound.RollOffMaxDistance = mix.filmFar
	end
	return sound
end

-- Plays `sound` at `share` of `cue`'s volume, `at` seconds into it, on the
-- show clock: started when it should be heard, moved back if it drifted,
-- stopped once silent or played through.
local function drive(sound: Sound?, cue: Audio.Cue, share: number, at: number)
	if sound == nil then
		return
	end
	sound.Volume = cue.volume * share
	local length = if sound.IsLoaded and sound.TimeLength > 0 then sound.TimeLength else cue.seconds
	if share <= 0 or at >= length - TAIL_SECONDS then
		if sound.IsPlaying and share <= 0 then
			sound:Stop()
		end
		return
	end
	if not sound.IsPlaying then
		sound.TimePosition = at
		sound:Play()
	elseif sound.IsLoaded and math.abs(sound.TimePosition - at) > RESYNC_SECONDS then
		sound.TimePosition = at
	end
end

-- The nearest film gets the music; any other voice fades out and goes.
local function updateFilms(nearest: Film?, t: number, from: Vector3, dt: number)
	for _, voice in voices do
		voice.wanted = false
	end
	if nearest then
		local found: Voice? = nil
		for _, voice in voices do
			if voice.screen == nearest.screen and voice.show == nearest.show then
				found = voice
			end
		end
		local music = Audio.films[nearest.title]
		if found == nil and music then
			local made: Voice = {
				screen = nearest.screen,
				show = nearest.show,
				music = music,
				moments = timesOf(nearest.title),
				sting = filmTrack(music.sting, nearest.picture),
				bed = filmTrack(music.bed, nearest.picture), -- made now, so it has loaded by scene 1
				gain = 0,
				wanted = true,
			}
			table.insert(voices, made)
		elseif found then
			found.wanted = true
		end
	end
	for index = #voices, 1, -1 do
		local voice = voices[index]
		local film = if voice.screen.Parent then filmOn(voice.screen, t, from) else nil
		if film == nil or film.show ~= voice.show then
			dropVoice(index) -- the film ended (its music faded out by then) or the screen went
			continue
		end
		local step = dt / math.max(mix.bedFade, 0.01)
		voice.gain = math.clamp(voice.gain + (if voice.wanted then step else -step), 0, 1)
		if voice.gain <= 0 and not voice.wanted then
			dropVoice(index)
			continue
		end
		local moments = if crowdOf(voice.screen) > 0 then voice.moments else NO_MOMENTS
		local now = FilmAudio.mixAt(TIMING, film.filmTime, moments)
		drive(voice.sting, voice.music.sting, now.sting * voice.gain, now.stingAt)
		drive(voice.bed, voice.music.bed, now.bed * voice.gain, now.bedAt)
	end
end

-- THE LOBBY -----------------------------------------------------------------

local function startTrack()
	local count = #Audio.lobby
	if count == 0 then
		return
	end
	if #order == 0 then
		order = FilmAudio.playOrder(count, lastTrack, function(n: number): number
			return random:NextInteger(1, n)
		end)
	end
	local index = table.remove(order, 1) :: number
	lastTrack = index
	local cue = Audio.lobby[index]
	local sound = SoundBank.track(cue.id, nil, true)
	if sound == nil then
		return
	end
	sound.Looped = false
	sound:Play()
	table.insert(tracks, { sound = sound, cue = cue, gain = 0, leaving = false, born = os.clock() })
end

local function dropTracks()
	for _, track in tracks do
		track.sound:Destroy()
	end
	table.clear(tracks)
end

-- `presence`: how much of a film's music reaches the camera (0 to 1).
local function updateLobby(presence: number, dt: number)
	local target = FilmAudio.lobbyShare(presence, mix.lobbyUnder)
	local ease = dt / math.max(mix.lobbyFade, 0.01)
	lobbyShare = if lobbyShare < target
		then math.min(target, lobbyShare + ease)
		else math.max(target, lobbyShare - ease)

	local now = os.clock()
	local current = tracks[#tracks]
	if current and not current.leaving then
		local sound = current.sound
		local length = sound.TimeLength
		if sound.IsLoaded and length > 0 then
			failures = 0
			-- Near its end (or ended): the next one fades in over it.
			if sound.TimePosition >= length - mix.lobbyFade or not sound.IsPlaying then
				current.leaving = true
			end
		elseif now - current.born > LOAD_GIVE_UP then
			current.leaving = true -- it won't load: skip it
			failures += 1
			if failures >= #Audio.lobby then
				failures = 0
				retryAt = now + RETRY_SECONDS -- every track failed: wait a while
			end
		end
	end
	current = tracks[#tracks]
	if (current == nil or current.leaving) and now >= retryAt then
		startTrack()
	end

	for index = #tracks, 1, -1 do
		local track = tracks[index]
		track.gain = math.clamp(track.gain + (if track.leaving then -ease else ease), 0, 1)
		if track.leaving and track.gain <= 0 then
			track.sound:Destroy()
			table.remove(tracks, index)
		else
			track.sound.Volume = track.cue.volume * track.gain * lobbyShare
		end
	end
end

-- THE AUDIENCE --------------------------------------------------------------

-- The moments `film` passed since the last look play their crowd sounds.
local function audience(film: Film)
	local last = seen[film.screen]
	local after = if last and last.show == film.show then last.filmTime else film.filmTime
	seen[film.screen] = { show = film.show, filmTime = film.filmTime }
	local moments = FilmMoments.forTitle(film.title)
	if moments == nil or film.filmTime <= after then
		return
	end
	local share = crowdOf(film.screen)
	if share <= 0 then
		return
	end
	for _, moment in FilmMoments.between(moments, after, film.filmTime) do
		local cue = Audio.crowd[moment.kind]
		if cue and film.filmTime - moment.at <= LATE_SECONDS then
			SoundBank.playCue(cue, film.picture, {
				rollOffMode = FILM_SOUND.rollOffMode,
				minDistance = FILM_SOUND.minDistance,
				maxDistance = FILM_SOUND.maxDistance,
				volume = cue.volume * share,
			})
		end
	end
end

-- The screen with its film on nearest to `part`, within DOZER_SCREEN_STUDS.
local function screenNear(part: BasePart): Model?
	local t = Workspace:GetServerTimeNow()
	local best: Model? = nil
	local bestDistance = DOZER_SCREEN_STUDS
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		local film = filmOn(screen, t, part.Position)
		if film and film.distance < bestDistance then
			best = film.screen
			bestDistance = film.distance
		end
	end
	return best
end

local function startSnore(model: Instance)
	if dozers[model] then
		return
	end
	local part = partOf(model)
	if part == nil then
		return
	end
	local dozer: Dozer = { screen = screenNear(part) }
	dozers[model] = dozer
	if snoring >= MAX_SNORES then
		return -- still a dozer, so their wake can snort
	end
	local cue = Audio.crowd.snore
	local sound = SoundBank.track(cue.id, part, false)
	if sound then
		sound.Looped = true
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = GUEST_NEAR
		sound.RollOffMaxDistance = GUEST_FAR
		sound.Volume = cue.volume
		sound.TimePosition = random:NextNumber(0, cue.seconds * 0.8) -- dozers don't snore in step
		sound:Play()
		dozer.sound = sound
		snoring += 1
	end
end

-- Whether `screen`'s film has a `wake` moment within WAKE_WINDOW of now.
local function wokeAtMoment(screen: Model): boolean
	if screen.Parent == nil then
		return false
	end
	local part = screen:FindFirstChild(PICTURE_NAME)
	if part == nil or not part:IsA("BasePart") then
		return false
	end
	local film = filmOn(screen, Workspace:GetServerTimeNow(), part.Position)
	local moments = if film then FilmMoments.forTitle(film.title) else nil
	if film == nil or moments == nil then
		return false
	end
	for _, moment in moments.moments do
		if moment.wake and math.abs(film.filmTime - moment.at) <= WAKE_WINDOW then
			return true
		end
	end
	return false
end

local function stopSnore(model: Instance)
	local dozer = dozers[model]
	if dozer == nil then
		return
	end
	dozers[model] = nil
	if dozer.sound then
		dozer.sound:Destroy()
		snoring -= 1
	end
	-- Woken with a start at a big moment (not the film ending, not the guest
	-- leaving): a snort.
	local screen = dozer.screen
	local part = if model.Parent then partOf(model) else nil
	if part and screen and wokeAtMoment(screen) then
		SoundBank.playCue(Audio.crowd.snort, part, {
			rollOffMode = Enum.RollOffMode.Linear,
			minDistance = GUEST_NEAR,
			maxDistance = GUEST_FAR + 15,
		})
	end
end

local function onSpill(model: Instance)
	local part = partOf(model)
	if part then
		SoundBank.playCue(Audio.crowd.spill, part, {
			rollOffMode = Enum.RollOffMode.Linear,
			minDistance = GUEST_NEAR,
			maxDistance = GUEST_FAR + 15,
		})
	end
end

-- THE LOOP ------------------------------------------------------------------

local function stopMusic()
	for index = #voices, 1, -1 do
		dropVoice(index)
	end
	dropTracks()
	table.clear(order)
	lobbyShare = 1
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local from = camera.CFrame.Position
	local t = Workspace:GetServerTimeNow()
	local nearest: Film? = nil
	local near: { [Model]: boolean } = {}
	for _, screen in CollectionService:GetTagged(SCREEN_TAG) do
		local film = filmOn(screen, t, from)
		if film and film.distance <= mix.filmFar then
			near[film.screen] = true
			audience(film)
			if nearest == nil or film.distance < nearest.distance then
				nearest = film
			end
		end
	end
	for screen in seen do
		if not near[screen] then
			seen[screen] = nil -- out of earshot: when it comes back, past moments stay past
		end
	end

	if PlayerSettings.musicVolume() <= 0 then
		if #voices > 0 or #tracks > 0 then
			stopMusic()
		end
		return
	end
	local scored = if nearest and Audio.films[nearest.title] then nearest else nil
	updateFilms(scored, t, from, dt)
	local presence = 0
	if scored then
		presence = FilmAudio.presence(scored.distance, mix.filmNear, mix.filmFar)
	end
	updateLobby(presence, dt)
end

function MusicController.init() end

function MusicController.start()
	-- The short sounds that must play on time, loaded now: the stings (on
	-- the title card), the audience, the red carpet.
	local ids: { string } = {}
	for _, music in Audio.films do
		table.insert(ids, music.sting.id)
	end
	for _, cue in Audio.crowd do
		table.insert(ids, cue.id)
	end
	for _, cue in Audio.star do
		table.insert(ids, cue.id)
	end
	task.spawn(SoundBank.preload, ids)

	CollectionService:GetInstanceAddedSignal(DOZING_TAG):Connect(startSnore)
	CollectionService:GetInstanceRemovedSignal(DOZING_TAG):Connect(stopSnore)
	for _, model in CollectionService:GetTagged(DOZING_TAG) do
		startSnore(model)
	end
	CollectionService:GetInstanceAddedSignal(SPILLING_TAG):Connect(onSpill)

	local last = os.clock()
	while true do
		task.wait(TICK_SECONDS)
		local now = os.clock()
		local dt = math.min(now - last, 1)
		last = now
		local ok, err = pcall(function()
			update(dt)
		end)
		if not ok then
			warn(`[Music] {err}`)
		end
	end
end

return MusicController
