--!strict
-- BuildWords: why build mode can't do something, said in one friendly
-- sentence (docs/05-UI.md section 9). The server and the preview answer
-- with a reason code (BuildCatalog.Reasons); players never see a code.
--
--   * REASONS: a sentence for every code, and for the few only the client
--     has.
--   * explain: that sentence, or a better one with the details that matter:
--     how much land the next screen needs, which counter a style takes the
--     place of, which goal wins an award.
--   * limit: why a card at its limit ("1/1", "4/4", "Full") can't be added.
--
-- Pure: BuildController gathers the facts (it held these sentences itself
-- until its text came near the 200,000 characters Roblox lets a script
-- have), and tests/BuildWords.spec.luau checks them.

local BuildWords = {}

BuildWords.REASONS = table.freeze({
	NotYourPlot = "You can only build in your own cinema.",
	LandNotOwned = "Buy this land first.",
	Overlap = "Something is already there.",
	BlocksLane = "Keep the space in front of the counters clear for the line.",
	TooExpensive = "You need more cash for that.",
	LimitReached = "You already have as many of these as you can.",
	NeedsMoreLand = "Buy more land first.",
	NotSellable = "Your cinema needs this. You can move it, not sell it.",
	OutOfBounds = "That is outside your plot.",
	RateLimited = "One thing at a time!",
	Invalid = "That did not work. Try again.",
	-- Client only: the server answers Overlap for these cells (a kept-clear
	-- cell is "taken"), but the player sees white squares, not an item.
	KeepClear = "Keep the white squares clear: guests and players walk in there.",
	-- Client only: ROTATE on a placed item found no turn that fits there.
	NoRoomToTurn = "No room to turn it here. Press Move, then Rotate.",
	-- Client only: the Paint tab (D-030).
	NotPaintable = "That can't be painted.",
	NoBrush = "Pick a color or a material first.",
	-- Undo (D-031).
	NothingToUndo = "Nothing to undo.",
	CantUndo = "That can't be undone any more.",
	-- Floors (D-037) and floors you lay (D-044).
	NeedsFloor = "Unlock this floor first: tap a price tag on its tiles.",
	GroundOnly = "Counters stay on the ground floor, where guests come in.",
	BlocksStairs = "Keep the stairs, their landings and the opening over them clear.",
	NoFloorAbove = "Stairs need floor laid above where they arrive.",
	FloorNotLaid = "Lay a floor here first: press Floor.",
	NeedsSupport = "Needs support: build a wall or a pillar under it.",
	FloorInUse = "Something stands on that floor: move it first.",
	NotARoom = "That's not a walled room: drag to lay a floor there.",
	HoldsFloor = "It holds up the floor above. Add a pillar near it first, or take that floor up.",
	-- Wall heights and pieces on top of walls (D-053).
	HoldsUp = "Something stands on top of it. Move or sell that first.",
	NotOnWall = "On top, it needs a wall under all of it, all one height.",
	TooTall = "Too tall to fit on top of that wall. Make the wall shorter, or use a smaller piece.",
	-- Gamepasses (D-059).
	NeedsPass = "That paint comes with Star Paint, in the Shop.",
	-- Awards (D-093); explain names the goal.
	NeedsGoal = "That award is still to be won: follow your goals.",
})

-- What the sentences read of a catalog item (BuildCatalog.ItemDef).
export type ItemDef = {
	name: string,
	width: number,
	styleOf: string?,
	landNeeded: { number }?,
	audience: number?,
	sellable: boolean,
	seats: any,
	maxCount: number?,
	award: boolean?,
	photos: boolean?, -- the Star Wall (D-103)
}

-- What BuildController knows as something can't be done.
export type Facts = {
	def: ItemDef?, -- the item it is about, if any
	kindName: string?, -- a style (D-043): the name of the item it is a style of
	count: number, -- how many of its kind the cinema has: every style counts
	ownedTiles: number, -- land tiles, the start tiles included
	items: number, -- things in the cinema...
	maxItems: number, -- ...and the most it holds
	swaps: boolean, -- a wall piece that can take another's place (D-031)
	perScreen: number, -- the seats one screen shows its film to
	fitsSign: boolean, -- a land price tag wears "Fits a screen" now (D-065)
	goalNumber: number?, -- an award still to be won (D-093): its goal's number...
	goalText: string?, -- ...and words
}

-- What a style's kind is called (D-043): "ticket booth" for every style of
-- the Ticket Booth.
local function kindName(facts: Facts, def: ItemDef): string
	return string.lower(facts.kindName or def.name)
end

-- What a wall piece can be swapped in for (D-031, D-043): a piece swaps
-- only with one as wide, so a Slim Window goes into a short wall and an
-- Arch Doorway into another wide doorway.
local function partnerName(def: ItemDef): string
	if def.width == 2 then
		return "a short wall"
	elseif def.width == 6 then
		return "a wide doorway"
	end
	return "a wall"
end

-- Why it can't be done, for the reason code `reason`.
function BuildWords.explain(reason: string?, facts: Facts): string
	local def = facts.def
	if def and reason == "NeedsGoal" and facts.goalNumber and facts.goalText then
		return `Goal {facts.goalNumber} wins {def.name}: {facts.goalText}.`
	elseif def and reason == "NeedsGoal" and def.photos then
		return `Take a photo of a star guest to win your {def.name}.`
	elseif reason == "LimitReached" and facts.items >= facts.maxItems then
		local full = `Your cinema holds at most {facts.maxItems} things.`
		-- A wall piece or a style can still take another's place (D-031, D-043): say how.
		if def and def.styleOf then
			return `{full} Aim at your {kindName(facts, def)} to swap this in.`
		elseif def and facts.swaps then
			return `{full} Aim at {partnerName(def)} to swap this in.`
		end
		return full
	elseif def and reason == "LimitReached" then
		if def.styleOf then
			return `Aim at your {kindName(facts, def)} to swap in the {def.name}.`
		elseif def.seats then
			return `Each screen seats {facts.perScreen}. Add a screen for more seats.`
		end
	elseif def and reason == "NeedsMoreLand" then
		local landNeeded = def.landNeeded
		local needed = if landNeeded then landNeeded[facts.count + 1] else nil
		if needed then
			-- One tile short, and a tag wears "Fits a screen": that tile is
			-- the one to buy (PR 65 test, finding 3; D-065).
			if def.audience and needed == facts.ownedTiles + 1 and facts.fitsSign then
				return `Buy the land tile marked "Fits a screen" to add {def.name} #{facts.count + 1}.`
			end
			return `Own {needed} land tiles to add {def.name} #{facts.count + 1} (you own {facts.ownedTiles}).`
		end
	elseif def and reason == "NotSellable" and def.audience and def.sellable then
		return "Your cinema needs at least one screen. You can move it, not sell it."
	end
	local reasons: { [string]: string } = BuildWords.REASONS :: any
	return reasons[reason or "Invalid"] or BuildWords.REASONS.Invalid
end

-- Why a card at its limit can't be added ("1/1", "4/4", "Full").
function BuildWords.limit(facts: Facts): string
	local def = facts.def
	local max = if def then def.maxCount else nil
	if def and max and facts.count >= max then
		if max == 1 and def.styleOf then
			return `You have the {def.name}. Tap another style to swap it in, or tap yours to move it.`
		elseif def.award then
			return `{def.name} is on show already. Tap it to move it.`
		elseif max == 1 then
			return `Your cinema has its {string.lower(def.name)}. Tap it to move it.`
		end
		return `{def.name}: {facts.count} of {max}, the most a cinema can have.`
	end
	return BuildWords.explain("LimitReached", facts)
end

return BuildWords
