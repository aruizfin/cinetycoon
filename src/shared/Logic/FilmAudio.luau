--!strict
-- FilmAudio: the maths of the music and the audience sounds (Decision
-- D-063, docs/29-SOUND-AND-MUSIC.md). Pure: no Roblox APIs and no requires,
-- so the unit tests (tests/FilmAudio.spec.luau) run it. MusicController
-- plays what this says, on each client, on the show clock.
--
--   * A film's music: a sting over the title card, then a bed under the
--     three scenes and THE END that fades in and out and dips under each
--     audience moment (FilmMoments), so the crowd is heard.
--   * Where it is heard: at full volume within `near` studs of the screen,
--     fading out by `far`; the lobby music sinks under it as it grows.
--   * The audience: louder for a fuller room, silent for an empty one.
--   * The lobby music: its tracks in a shuffled order, a new order each time
--     round, never the same track twice in a row.

local FilmAudio = {}

-- When a film's music plays, in seconds into the film (from Logic/FilmReel's
-- parts): the sting from `stingAt` (the title card), the bed from `bedFrom`
-- (scene 1) to `bedTo` (the end of the film, after THE END).
export type Timing = {
	stingAt: number,
	bedFrom: number,
	bedTo: number,
	stingFade: number, -- seconds the sting takes to fade out as the bed comes in
	bedFade: number, -- seconds the bed takes to fade in
	outFade: number, -- seconds the bed takes to fade out, ending at `bedTo`
	dip: number, -- the bed's share under an audience moment
	dipSeconds: number, -- how long a moment holds the dip
}

-- What should be heard of a film's music `filmTime` seconds in.
export type Mix = {
	sting: number, -- the sting's share of its volume: 0 = silent
	stingAt: number, -- where the sting should be (seconds into it)
	bed: number, -- the bed's share of its volume
	bedAt: number, -- where the bed should be (seconds into it)
}

-- The sting starts with the title card and fades as the bed comes in; the
-- bed plays from the first scene to the end, easing in and out, and dips
-- under each moment in `moments` (seconds into the film) for `dipSeconds`.
-- Outside the film (before 0, after the end) both are silent.
function FilmAudio.mixAt(timing: Timing, filmTime: number, moments: { number }): Mix
	local sting = 0
	if filmTime >= timing.stingAt and filmTime < timing.bedFrom + timing.stingFade then
		sting = 1
		local fadeFrom = timing.bedFrom
		if filmTime > fadeFrom then
			sting = 1 - (filmTime - fadeFrom) / timing.stingFade
		end
	end
	local bed = 0
	if filmTime >= timing.bedFrom and filmTime < timing.bedTo then
		local fadeIn = math.max(timing.bedFade, 0.001)
		local fadeOut = math.max(timing.outFade, 0.001)
		bed = math.min(1, (filmTime - timing.bedFrom) / fadeIn, (timing.bedTo - filmTime) / fadeOut)
		for _, at in moments do
			if filmTime >= at and filmTime < at + timing.dipSeconds then
				bed = math.min(bed, timing.dip)
				break
			end
		end
	end
	return {
		sting = math.clamp(sting, 0, 1),
		stingAt = math.max(filmTime - timing.stingAt, 0),
		bed = math.clamp(bed, 0, 1),
		bedAt = math.max(filmTime - timing.bedFrom, 0),
	}
end

-- How much of a screen's sound reaches the camera `distance` studs away: 1
-- within `near`, 0 from `far`, falling in a straight line between (as
-- Roblox's Linear roll-off does, so this matches what is heard).
function FilmAudio.presence(distance: number, near: number, far: number): number
	if distance <= near then
		return 1
	end
	if distance >= far or far <= near then
		return 0
	end
	return 1 - (distance - near) / (far - near)
end

-- The lobby music's share of its volume when a film's music is `presence`
-- here: 1 with no film nearby, `under` where a film is at full volume.
function FilmAudio.lobbyShare(presence: number, under: number): number
	local p = math.clamp(presence, 0, 1)
	return 1 - p * (1 - math.clamp(under, 0, 1))
end

-- How loud an audience of `watching` guests sounds, as a share: 0 for an
-- empty room (or one we know nothing about), `least` for one guest, rising
-- in a straight line to 1 at `full` guests and more.
function FilmAudio.crowdShare(watching: number?, full: number, least: number): number
	if watching == nil or watching ~= watching or watching < 1 then
		return 0
	end
	if full <= 1 or watching >= full then
		return 1
	end
	return least + (1 - least) * (watching - 1) / (full - 1)
end

-- A new order for the lobby's `count` tracks: every track once, shuffled by
-- `random` (a function giving a whole number from 1 to n), never starting
-- with `last` (the track that just played) when there is a choice.
function FilmAudio.playOrder(count: number, last: number?, random: (n: number) -> number): { number }
	local order: { number } = {}
	for index = 1, count do
		table.insert(order, index)
	end
	for index = count, 2, -1 do
		local other = random(index)
		order[index], order[other] = order[other], order[index]
	end
	if count > 1 and order[1] == last then
		order[1], order[count] = order[count], order[1]
	end
	return order
end

return table.freeze(FilmAudio)
