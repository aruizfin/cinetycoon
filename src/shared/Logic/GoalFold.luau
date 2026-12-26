--!strict
-- GoalFold: when the NEXT GOAL chip folds to its icon, and where the icon
-- goes (D-098, docs/24-GOALS.md "While a film plays"). [MVP]
--
-- Round 5 playtest (2026-12-26), finding 2: on a phone the chip covers the
-- film's title and the guests' speech bubbles, right where the jokes are.
-- So it folds to its icon while the player is in a screen's room and its
-- film is on, and opens again when the film ends or they walk out. News
-- opens it at once and keeps it open: a goal done (its cheer and reward),
-- the new goal after it, the guide's last card pointing at it, and a tap on
-- the icon, for PEEK_SECONDS.
--
-- Pure and unit tested (tests/GoalFold.spec.luau): no Roblox APIs.
-- GoalController asks it a few times a second.

local GoalFold = {}

-- Seconds the player watches before it folds: walking through a room, or
-- along its door, doesn't flap it. Also how long the open chip stays after
-- its news is over.
GoalFold.FOLD_AFTER = 1
GoalFold.OPEN_AFTER = 0.5 -- seconds out of the film before it opens
GoalFold.PEEK_SECONDS = 4 -- a tap on the icon opens it this long

export type State = {
	folded: boolean,
	since: number?, -- when it started to want the other way (nil: it is as it wants)
}

-- An open chip.
function GoalFold.new(): State
	return { folded = false, since = nil }
end

-- Whether the chip is folded at `now`. `watching`: the player is in a room
-- whose film is on. `news`: the chip has something to say now.
function GoalFold.step(state: State, now: number, watching: boolean, news: boolean): boolean
	if news then
		state.folded, state.since = false, nil
	elseif watching == state.folded then
		state.since = nil
	else
		local since = state.since or now
		state.since = since
		if now - since >= (if watching then GoalFold.FOLD_AFTER else GoalFold.OPEN_AFTER) then
			state.folded, state.since = watching, nil
		end
	end
	return state.folded
end

-- Where a chip `width` x `height` px goes, `shift` px right of the screen's
-- middle (ScreenDodge): its middle's offset from the screen's, and how wide
-- it is. Folded it is a square around the icon at the chip's own right end:
-- off the middle, where the film's title is, and still clear of the chat.
function GoalFold.place(width: number, height: number, shift: number, folded: boolean): (number, number)
	if folded then
		return shift + math.floor((width - height) / 2), height
	end
	return shift, width
end

return GoalFold
