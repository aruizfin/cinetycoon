--!strict
-- BuildJournal: a player's last build actions, newest last, so build mode's
-- UNDO can take them back one by one (D-031, docs/10-EASIER-BUILDING.md).
--
-- The server keeps one per player, in memory only (it is gone when they
-- leave or the server restarts), and checks each undo again like any request
-- (BuildGrid.undoPlan). It remembers at most `max` actions, each for
-- `seconds`, so nobody "rents" seats for free.
--
-- Undo goes newest first, so the cinema is always as the newest action left
-- it. When one can't be taken back, the server forgets the older ones too
-- (`clear`): they would no longer add up.
--
-- Pure: no Roblox APIs and no requires, so it runs in Studio and in Lune.

export type Placement = {
	placedId: number,
	itemId: string,
	x: number,
	z: number,
	rotation: number,
	color: string?,
	finish: string?,
	level: number?, -- floors (docs/16-FLOORS.md)
	lift: number?, -- free height (D-049)
	tall: number?, -- a wall piece's height (D-053)
	gift: boolean?, -- a starter piece (D-056)
}

-- An area of floor laid upstairs (FloorAreas.Area, D-044).
export type FloorArea = {
	level: number,
	rects: { { x0: number, z0: number, x1: number, z1: number } },
	color: string?,
	finish: string?,
}

-- One build action (BuildGrid.UndoStep, plus when it was done).
export type Entry = {
	kind: string, -- "place", "move", "sell", "paint", "swap" or "floor"
	at: number, -- when it was done (server time, seconds)
	before: { Placement },
	after: { Placement },
	paid: { number },
	cash: number,
	-- "floor", and "paint" that painted floor (D-044): the floor laid
	-- upstairs before it, all of it (lists of areas are never changed in
	-- place, so this one stays as it was).
	floors: { FloorArea }?,
}

export type Journal = {
	entries: { Entry }, -- oldest first
	max: number,
	seconds: number,
}

local BuildJournal = {}

function BuildJournal.new(max: number, seconds: number): Journal
	return { entries = {}, max = max, seconds = seconds }
end

-- A copy of an item for the journal, so later changes to the cinema (paint
-- changes items in place) don't change what it remembers.
function BuildJournal.copy(placement: Placement): Placement
	return {
		placedId = placement.placedId,
		itemId = placement.itemId,
		x = placement.x,
		z = placement.z,
		rotation = placement.rotation,
		color = placement.color,
		finish = placement.finish,
		level = placement.level,
		lift = placement.lift, -- D-049
		tall = placement.tall, -- D-053
		gift = placement.gift, -- D-056: undoing a sale of a starter piece brings back a gift
	}
end

-- Forgets the actions older than `seconds` (the oldest are first).
function BuildJournal.prune(journal: Journal, now: number)
	local entries = journal.entries
	local drop = 0
	for _, entry in entries do
		if now - entry.at <= journal.seconds then
			break
		end
		drop += 1
	end
	for _ = 1, drop do
		table.remove(entries, 1)
	end
end

-- Remembers an action; past `max`, the oldest is forgotten.
function BuildJournal.push(journal: Journal, entry: Entry)
	table.insert(journal.entries, entry)
	while #journal.entries > journal.max do
		table.remove(journal.entries, 1)
	end
end

-- The newest action still in time, or nil.
function BuildJournal.peek(journal: Journal, now: number): Entry?
	BuildJournal.prune(journal, now)
	return journal.entries[#journal.entries]
end

-- Takes the newest action off (after it was taken back).
function BuildJournal.pop(journal: Journal, now: number): Entry?
	BuildJournal.prune(journal, now)
	local entries = journal.entries
	if #entries == 0 then
		return nil
	end
	return table.remove(entries)
end

function BuildJournal.clear(journal: Journal)
	table.clear(journal.entries)
end

-- An item came back with a new id (D-027: ids are never reused): the older
-- actions that name it now name the new one.
function BuildJournal.remap(journal: Journal, oldId: number, newId: number)
	for _, entry in journal.entries do
		for _, placement in entry.before do
			if placement.placedId == oldId then
				placement.placedId = newId
			end
		end
		for _, placement in entry.after do
			if placement.placedId == oldId then
				placement.placedId = newId
			end
		end
	end
end

-- When the newest action runs out (and with it the last chance to undo):
-- 0 when there is nothing to undo. Build mode greys UNDO out after it.
function BuildJournal.expiresAt(journal: Journal): number
	local newest = journal.entries[#journal.entries]
	if newest == nil then
		return 0
	end
	return newest.at + journal.seconds
end

return BuildJournal
