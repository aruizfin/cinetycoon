--!strict
-- BuildPaint: the rules for paint in build mode (D-030, docs/09-BUILD-CATALOG.md
-- section 4). The server decides with these; the client previews with the
-- same functions. No Roblox APIs and no requires: callers pass the palette
-- (BuildCatalog.colorById and .finishById), so the unit tests run in Lune.
--
-- A placed item's PAINT is an optional colour id and an optional finish id;
-- nil means the item's own look ("Original"). A BRUSH says what painting
-- does to each of the two: KEEP leaves it as it is, ORIGINAL goes back to the
-- item's own look, an id sets it.

local BuildPaint = {}

BuildPaint.KEEP = ""
BuildPaint.ORIGINAL = "original"

export type Paint = { color: string?, finish: string? }

export type Brush = {
	color: string, -- KEEP, ORIGINAL or a colour id
	finish: string, -- KEEP, ORIGINAL or a finish id
}

export type Palette = {
	colors: { [string]: any }, -- colour id -> anything (BuildCatalog.colorById)
	finishes: { [string]: any }, -- finish id -> anything (BuildCatalog.finishById)
}

-- What the client remembers or reads off a placed item.
export type PaintedItem = { placedId: number, itemId: string, color: string?, finish: string? }

local function isSide(value: unknown, known: { [string]: any }): boolean
	if value == BuildPaint.KEEP or value == BuildPaint.ORIGINAL then
		return true
	end
	return type(value) == "string" and known[value] ~= nil
end

-- A brush from a request's two values, or nil when either is junk or the
-- brush would change nothing (both KEEP).
function BuildPaint.brush(palette: Palette, color: unknown, finish: unknown): Brush?
	if not isSide(color, palette.colors) or not isSide(finish, palette.finishes) then
		return nil
	end
	if color == BuildPaint.KEEP and finish == BuildPaint.KEEP then
		return nil
	end
	return { color = color :: string, finish = finish :: string }
end

-- The paint after `brush` goes over `current`.
function BuildPaint.apply(current: Paint, brush: Brush): Paint
	local color = current.color
	if brush.color == BuildPaint.ORIGINAL then
		color = nil
	elseif brush.color ~= BuildPaint.KEEP then
		color = brush.color
	end
	local finish = current.finish
	if brush.finish == BuildPaint.ORIGINAL then
		finish = nil
	elseif brush.finish ~= BuildPaint.KEEP then
		finish = brush.finish
	end
	return { color = color, finish = finish }
end

-- Paint from a save or a request, cleaned: an id the palette does not know
-- (junk, or one an update removed) becomes nil, the item's own look.
function BuildPaint.clean(palette: Palette, color: unknown, finish: unknown): Paint
	return {
		color = if type(color) == "string" and palette.colors[color] ~= nil then color else nil,
		finish = if type(finish) == "string" and palette.finishes[finish] ~= nil then finish else nil,
	}
end

-- The gamepass `finish` comes with (Star Paint, D-059: its `pass`), or nil
-- when anyone can paint with it or the palette doesn't know it.
function BuildPaint.passFor(palette: Palette, finish: unknown): string?
	if type(finish) ~= "string" then
		return nil
	end
	local def = palette.finishes[finish]
	local pass = if type(def) == "table" then def.pass else nil
	return if type(pass) == "string" then pass else nil
end

-- The palette a player may paint with now: every colour, and every finish
-- but those whose pass `has` says the player lacks. New paint is checked
-- against this one; paint already on an item stays (BuildPaint.clean with
-- the whole palette), so an item keeps its look if a pass goes away.
function BuildPaint.unlocked(palette: Palette, has: (pass: string) -> boolean): Palette
	local finishes: { [string]: any } = {}
	local locked = false
	for id, def in palette.finishes do
		local pass = BuildPaint.passFor(palette, id)
		if pass and not has(pass) then
			locked = true
		else
			finishes[id] = def
		end
	end
	if not locked then
		return palette
	end
	return { colors = palette.colors, finishes = finishes }
end

function BuildPaint.same(a: Paint, b: Paint): boolean
	return a.color == b.color and a.finish == b.finish
end

-- Whether painting changes the item's own look at all.
function BuildPaint.isPainted(paint: Paint): boolean
	return paint.color ~= nil or paint.finish ~= nil
end

-- The placed ids of a paint request, checked: a list of 1 to `max` whole
-- numbers, without repeats. Nil when it is anything else.
function BuildPaint.idList(value: unknown, max: number): { number }?
	if type(value) ~= "table" then
		return nil
	end
	local list = value :: { [any]: any }
	local count = #list
	if count < 1 or count > max then
		return nil
	end
	local seen: { [number]: boolean } = {}
	local ids: { number } = {}
	local entries = 0
	for key, id in list do
		entries += 1
		if type(key) ~= "number" or type(id) ~= "number" or id ~= id or id % 1 ~= 0 or seen[id] then
			return nil
		end
		seen[id] = true
		table.insert(ids, id)
	end
	if entries ~= count then
		return nil -- holes or extra keys: not a plain list
	end
	return ids
end

-- The paint a new `itemId` gets (section 4, step 6): what you last painted
-- that kind of item with in this session, else the paint of the newest one
-- of that kind in your cinema, else its own look.
function BuildPaint.forNew(itemId: string, remembered: { [string]: Paint }, layout: { PaintedItem }): Paint
	local last = remembered[itemId]
	if last then
		return { color = last.color, finish = last.finish }
	end
	local newest: PaintedItem? = nil
	for _, placed in layout do
		if placed.itemId == itemId and (newest == nil or placed.placedId > newest.placedId) then
			newest = placed
		end
	end
	if newest then
		return { color = newest.color, finish = newest.finish }
	end
	return { color = nil, finish = nil }
end

-- Hologram's colour (D-059; Studio test of PR 61, finding 2). A hologram
-- glows only as brightly as its colour: as Roblox's ForceField, a marquee
-- post in its own Wine left only its bulbs in the air, and as see-through
-- Neon (what it is now) a dark colour is a dim smudge. So a hologram is drawn
-- in its colour's own hue at full brightness, then mixed with white until
-- its luma (Rec. 709 weights) is at least `light`. Channels run 0 to 1;
-- black has no hue and comes out white. Colours already that light keep
-- their mix of red, green and blue.
function BuildPaint.lift(r: number, g: number, b: number, light: number): (number, number, number)
	local top = math.max(r, g, b)
	if top <= 0 then
		return 1, 1, 1
	end
	r, g, b = r / top, g / top, b / top
	local luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
	if luma < light then
		local mix = math.min(1, (light - luma) / (1 - luma))
		r, g, b = r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix
	end
	return r, g, b
end

return BuildPaint
