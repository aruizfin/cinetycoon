--!strict
-- A star's stop on the red carpet (D-103, "Catch it on camera";
-- docs/36-STAR-PHOTOS.md). [Release]
-- Pure: no Roblox APIs and no requires. The server keeps one State while a
-- star stands outside a cinema (Systems/Photos); the owner's screen scores a
-- photo with the same `score`, so it can say PERFECT! at once. The seconds
-- are Config.Photos, the moves Logic/PhotoMoments.
-- tests/PhotoStop.spec.luau checks the rules:
--
--   1. The star walks to its mark, waits there for its owner's camera, and
--      goes on to the ticket line: it never waits for ever, and a cinema
--      whose owner is busy only gets its ticket a little later.
--   2. On its mark it makes its moves, one after another, with a short rest
--      between two. The one to catch comes first and never stays away for
--      more than one other move.
--   3. A photo in that move's moment has 3 stars, one of any other bit of a
--      move 2, one of the star just standing there 1.
--   4. Three photos a visit. A perfect one ends it: there is nothing better.
--   5. The camera is the owner's screen, so it says when the button was
--      pressed. The server only believes what the network could have held up
--      (`lagSeconds`). No money hangs on it.

local PhotoStop = {}

-- Same shape as Config.Photos (the rest of it is Logic/Photos').
export type Rules = {
	shots: number, -- photos a visit
	comeSeconds: number, -- the walk to the mark takes this long at most
	waitSeconds: number, -- then it waits this long for the camera
	shortWaitSeconds: number, -- ...once there is nothing left to win from it
	shootSeconds: number, -- the camera is out this long at most
	byeSeconds: number, -- after the last photo it stands there this long, for the screen to look at
	firstRest: number, -- before its first move for the camera: time to read what to wait for
	rest: { number }, -- between two moves for the camera, from and to
	idleRest: { number }, -- between two moves while it waits, from and to
	graceSeconds: number, -- a photo this much too early or too late is still perfect
	lagSeconds: number, -- how far behind the server a press may be
}

-- Same shape as Logic/PhotoMoments.Moment (what this module reads of it).
export type Moment = {
	action: string,
	from: number,
	to: number,
	best: number,
	seconds: number,
	other: string?,
	otherSeconds: number?,
	inARow: number,
	gap: number,
}

export type Phase = "coming" | "posing" | "shooting" | "bye" | "over"

-- What a photo caught: the moment, a move before or after it, its other
-- move, or a star who just stands there.
export type Verdict = "perfect" | "early" | "late" | "other" | "still"

export type Shot = {
	stars: number, -- 1 to 3
	verdict: Verdict,
	action: string?, -- the move in the picture; nil: none
	at: number, -- how many seconds into it (0 for none)
}

export type Move = {
	serial: number, -- the model's own count of its moves (Creatures.playAction)
	action: string,
	startedAt: number, -- the server's clock
	seconds: number,
}

export type State = {
	phase: Phase,
	ends: number, -- the clock when this phase is over
	shots: { Shot },
	best: Shot?,
	moves: { Move }, -- the last two, the newest last
	nextAt: number, -- the clock when the next one starts
	inARow: number, -- how many more times it repeats the one it makes now
	wasOther: boolean, -- the last move was its other one: the one to catch is next
}

-- A move that ended this long ago still counts as "too late", not as a star
-- standing still.
local JUST_OVER = 0.25

function PhotoStop.new(now: number, rules: Rules): State
	return {
		phase = "coming",
		ends = now + rules.comeSeconds,
		shots = {},
		best = nil,
		moves = {},
		nextAt = math.huge,
		inARow = 0,
		wasOther = true,
	}
end

local function between(range: { number }, roll: () -> number): number
	return range[1] + (range[2] - range[1]) * roll()
end

-- It stands on its mark. `short`: its owner has nothing left to win from it,
-- so it doesn't keep its ticket waiting for long.
function PhotoStop.onMark(state: State, now: number, rules: Rules, short: boolean)
	if state.phase ~= "coming" then
		return
	end
	state.phase = "posing"
	state.ends = now + (if short then rules.shortWaitSeconds else rules.waitSeconds)
	state.nextAt = now + rules.firstRest
end

-- When the move it makes now is over (the past when it stands still).
local function moveEnds(state: State): number
	local move = state.moves[#state.moves]
	return if move then move.startedAt + move.seconds else -math.huge
end

-- The owner takes the camera out. False when there is no star to shoot.
function PhotoStop.open(state: State, now: number, rules: Rules): boolean
	if state.phase ~= "posing" then
		return false
	end
	state.phase = "shooting"
	state.ends = now + rules.shootSeconds
	-- From here the moves are for the camera: the one to catch comes first.
	state.nextAt = math.max(now, moveEnds(state)) + rules.firstRest
	state.inARow = 0
	state.wasOther = true
	return true
end

-- The owner puts the camera away: the star goes on its way.
function PhotoStop.close(state: State)
	state.phase = "over"
end

-- Is the stop over, now?
function PhotoStop.isOver(state: State, now: number): boolean
	return state.phase == "over" or now >= state.ends
end

-- The move it starts now, or nil when it is not time for one. Say when it
-- did with `moved`.
function PhotoStop.nextMove(state: State, now: number, moment: Moment, roll: () -> number): string?
	if (state.phase ~= "posing" and state.phase ~= "shooting") or now < state.nextAt then
		return nil
	end
	if state.inARow > 0 then
		state.inARow -= 1
		return moment.action
	end
	local other = moment.other
	if other ~= nil and not state.wasOther and roll() < 0.5 then
		state.wasOther = true
		return other
	end
	state.wasOther = false
	state.inARow = math.floor(roll() * moment.inARow)
	return moment.action
end

-- It started that move, `serial` in the model's count.
function PhotoStop.moved(
	state: State,
	now: number,
	rules: Rules,
	moment: Moment,
	action: string,
	serial: number,
	roll: () -> number
)
	local seconds = if action == moment.action then moment.seconds else moment.otherSeconds or 0
	table.insert(state.moves, { serial = serial, action = action, startedAt = now, seconds = seconds })
	if #state.moves > 2 then
		table.remove(state.moves, 1)
	end
	local rest = if state.inARow > 0
		then moment.gap
		else between(if state.phase == "shooting" then rules.rest else rules.idleRest, roll)
	state.nextAt = now + seconds + rest
end

-- What a photo is worth, `seconds` after the move `action` began (nil: it
-- made none yet).
function PhotoStop.score(moment: Moment, action: string?, seconds: number, grace: number): Shot
	if action == nil then
		return { stars = 1, verdict = "still", action = nil, at = 0 }
	end
	local wanted = action == moment.action
	local length = if wanted then moment.seconds else moment.otherSeconds or 0
	if seconds > length + JUST_OVER then
		return { stars = 1, verdict = "still", action = nil, at = 0 }
	end
	local at = math.clamp(seconds, 0, length)
	if not wanted then
		return { stars = 2, verdict = "other", action = action, at = at }
	elseif seconds < moment.from - grace then
		return { stars = 2, verdict = "early", action = action, at = at }
	elseif seconds > moment.to + grace then
		return { stars = 2, verdict = "late", action = action, at = at }
	end
	-- Whoever caught the moment gets the picture of it at its best: the
	-- Pellicano's beak is open for less than half of his.
	return { stars = 3, verdict = "perfect", action = action, at = moment.best }
end

-- Is this photo the one to keep? Of two with as many stars it is the one
-- nearer to the moment; else the newer.
local function beats(shot: Shot, best: Shot, moment: Moment): boolean
	if shot.stars ~= best.stars then
		return shot.stars > best.stars
	elseif shot.action ~= moment.action or best.action ~= moment.action then
		return shot.action == moment.action or best.action ~= moment.action
	end
	return math.abs(shot.at - moment.best) <= math.abs(best.at - moment.best)
end

-- The owner presses the button: `serial` is the move on their screen (nil:
-- none), `seconds` how long ago it began there. Nil when no photo is taken.
function PhotoStop.snap(
	state: State,
	now: number,
	rules: Rules,
	moment: Moment,
	serial: number?,
	seconds: number
): Shot?
	if state.phase ~= "shooting" or #state.shots >= rules.shots or seconds ~= seconds then
		return nil
	end
	local newest = state.moves[#state.moves]
	local move = newest
	for _, known in state.moves do
		if known.serial == serial then
			move = known
		end
	end
	local shot: Shot
	if move == nil then
		shot = PhotoStop.score(moment, nil, 0, rules.graceSeconds)
	else
		local passed = now - move.startedAt
		local pressed = math.clamp(seconds, passed - rules.lagSeconds, passed)
		shot = PhotoStop.score(moment, move.action, pressed, rules.graceSeconds)
	end
	table.insert(state.shots, shot)
	local best = state.best
	if best == nil or beats(shot, best, moment) then
		state.best = shot
	end
	if shot.stars >= 3 or #state.shots >= rules.shots then
		state.phase = "bye"
		state.ends = now + rules.byeSeconds
	end
	return shot
end

-- How many photos are left.
function PhotoStop.left(state: State, rules: Rules): number
	return if state.phase == "shooting" then rules.shots - #state.shots else 0
end

return PhotoStop
