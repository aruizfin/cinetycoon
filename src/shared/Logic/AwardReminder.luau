--!strict
-- The red "!" on the BUILD button for an award you won and have not put in
-- your cinema yet (D-093; round 4 playtest, 2026-12-25, run 3: the banner
-- goes after 9 seconds, and then nothing pointed at the statue).
--
--   * An award won while you play keeps the "!" until it stands.
--   * One won in an earlier session keeps it only until you press BUILD
--     once: you may have taken it down on purpose.
--   * One that has stood in your cinema this session never brings it back.
--   * The first BUILD after a win opens on the Awards shelf (`lead`), once
--     for each award.
--
-- Pure: no Roblox APIs and no requires. HudController feeds it the player's
-- AwardsWon and AwardsToPlace attributes (Systems/Goals). Unit tested in
-- tests/AwardReminder.spec.

local AwardReminder = {}

export type State = {
	loaded: boolean, -- the first lists came
	old: { [string]: boolean }, -- to place already when you joined
	done: { [string]: boolean }, -- stood, or let go: no more "!"
	led: { [string]: boolean }, -- BUILD opened on the shelf for it
	waiting: { string }, -- to place and not done, the newest last
}

function AwardReminder.new(): State
	return { loaded = false, old = {}, done = {}, led = {}, waiting = {} }
end

local function idsOf(list: unknown): { string }
	return if type(list) == "string" and list ~= "" then string.split(list, ",") else {}
end

-- The lists as the server has them now: `won` (AwardsWon) and `toPlace`
-- (AwardsToPlace), ids with commas between. Not text yet: still loading.
function AwardReminder.update(state: State, won: unknown, toPlace: unknown)
	if type(won) ~= "string" or type(toPlace) ~= "string" then
		return
	end
	local missing: { [string]: boolean } = {}
	for _, id in idsOf(toPlace) do
		missing[id] = true
		if not state.loaded then
			state.old[id] = true
		end
	end
	state.loaded = true
	for _, id in idsOf(won) do
		if not missing[id] then
			state.done[id] = true -- it stands
		end
	end
	local waiting: { string } = {}
	for _, id in idsOf(toPlace) do
		if not state.done[id] then
			table.insert(waiting, id)
		end
	end
	state.waiting = waiting
end

-- Whether BUILD wears its "!".
function AwardReminder.shows(state: State): boolean
	return #state.waiting > 0
end

-- BUILD was pressed: the award to open the Awards shelf for, or nil to open
-- as ever. The newest one it has not opened for yet.
function AwardReminder.lead(state: State): string?
	local newest: string? = nil
	local kept: { string } = {}
	for _, id in state.waiting do
		if not state.led[id] then
			state.led[id] = true
			newest = id
		end
		if state.old[id] then
			state.done[id] = true
		else
			table.insert(kept, id)
		end
	end
	state.waiting = kept
	return newest
end

return AwardReminder
