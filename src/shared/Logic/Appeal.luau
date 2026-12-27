--!strict
-- Appeal: how good a cinema looks, as stars that make every sale pay more
-- (D-082, PROPOSED; docs/33-CINEMA-STARS.md). Pure: no Roblox APIs and no
-- requires, so the server (Systems/Appeal) pays with it, the client shows
-- the same numbers (the stars chip, the card badges, the build meter) and
-- the unit tests (tests/Appeal.spec.luau) and tools/economy-sim check it.
--
-- The rules (Config.Appeal holds the numbers):
--   1. Decorations add appeal: every item in build mode's Lights and Decor
--      tabs (`tabs`; the same items the "Buy 3 decorations" goal counts),
--      whoever paid for it, the starter cinema's gifts too. Seats, walls,
--      floors, screens and counters add none: seats stay a look (D-030).
--   2. One decoration's appeal comes from its price (`byPrice`: the first
--      step its price fits under), so a pricier one adds more, but less
--      for each dollar: a $10 bin adds 5, a $2,500 Star Trophy 100. An
--      award (D-093), which no money buys, adds `award`, as much as the
--      priciest. The Star Wall (D-103) adds what its photos are worth
--      (`extra`: 10 for each of their stars, Logic/Photos), and nothing
--      by itself.
--   3. The first `perKind` of each item count. More look nice and add
--      nothing, so a row of 200 bins is worth 4 bins.
--   4. Stars: the cinema has as many as the `stars` steps its appeal
--      reaches (0 to 5).
--   5. Every ticket and snack sale pays `bonusPerStar` more for each star
--      (5% a star: x1.25 at five).
-- Nothing is saved: the stars come from the layout every time it changes,
-- so selling a decoration takes its appeal away (and gives half its price
-- back, as any sale does).

local Appeal = {}

export type Step = {
	upTo: number, -- prices up to this (inclusive) ...
	points: number, -- ... add this much appeal each
}

-- Same shape as Config.Appeal.
export type Rules = {
	tabs: { string }, -- build mode tabs whose items add appeal
	perKind: number, -- copies of one item that count
	byPrice: { Step }, -- from the cheapest step up
	award: number, -- an award's appeal (D-093): it has no price to go by
	stars: { number }, -- appeal for star 1, 2, 3 ...
	bonusPerStar: number, -- each star: sales pay this share more
}

-- What Appeal needs of a catalog item (BuildCatalog.ItemDef has it all).
export type ItemDef = {
	id: string,
	category: string,
	price: number,
	styleOf: string?, -- styles of one item share its count (BuildGrid.kindOf)
	award: boolean?, -- won from a goal, not bought (D-093)
	photos: boolean?, -- the Star Wall (D-103): its photos add the appeal
}

export type Score = {
	points: number, -- appeal from every decoration that counts
	stars: number, -- 0 to #rules.stars
	counted: { [string]: number }, -- per item kind: copies placed (what counts is min(this, perKind))
}

local function counts(rules: Rules, def: ItemDef): boolean
	return table.find(rules.tabs, def.category) ~= nil
end

-- The kind an item counts as: styles share their plain item's count.
function Appeal.kindOf(def: ItemDef): string
	return def.styleOf or def.id
end

-- One `def`'s appeal: 0 when its tab adds none.
function Appeal.pointsOf(rules: Rules, def: ItemDef): number
	if not counts(rules, def) or def.photos then
		return 0
	end
	if def.award then
		return rules.award
	end
	local last = 0
	for _, step in rules.byPrice do
		last = step.points
		if def.price <= step.upTo then
			return step.points
		end
	end
	return last -- pricier than every step: the top step's
end

-- The number of stars `points` of appeal reach.
function Appeal.starsFor(rules: Rules, points: number): number
	local stars = 0
	for index, needed in rules.stars do
		if points >= needed then
			stars = index
		else
			break
		end
	end
	return stars
end

-- The appeal of a cinema whose placed items are `itemIds` (one entry per
-- placed item, as a save's layout lists them). `find` gives each item's
-- definition (BuildCatalog.byId[itemId]); ids it doesn't know add nothing.
-- `photos`: what the player's photos are worth (Logic/Photos.appeal), which
-- counts once a Star Wall shows them (D-103).
function Appeal.score(
	rules: Rules,
	find: (itemId: string) -> ItemDef?,
	itemIds: { string },
	photos: number?
): Score
	local counted: { [string]: number } = {}
	local points = 0
	local shown = false
	for _, itemId in itemIds do
		local def = find(itemId)
		if def == nil then
			continue
		end
		if def.photos and not shown then
			shown = true
			points += photos or 0
		end
		local each = Appeal.pointsOf(rules, def)
		if each <= 0 then
			continue
		end
		local kind = Appeal.kindOf(def)
		local placed = (counted[kind] or 0) + 1
		counted[kind] = placed
		if placed <= rules.perKind then
			points += each
		end
	end
	return { points = points, stars = Appeal.starsFor(rules, points), counted = counted }
end

-- What one more `def` would add to `score` now: its appeal while fewer than
-- `perKind` of its kind are placed, else 0.
function Appeal.adds(rules: Rules, score: Score, def: ItemDef): number
	local each = Appeal.pointsOf(rules, def)
	if each <= 0 or (score.counted[Appeal.kindOf(def)] or 0) >= rules.perKind then
		return 0
	end
	return each
end

-- What every sale is multiplied by at `stars` stars (1 at none).
function Appeal.multiplier(rules: Rules, stars: number): number
	local clamped = math.clamp(math.floor(stars), 0, #rules.stars)
	return 1 + rules.bonusPerStar * clamped
end

-- Cash stays in whole dollars: a sale worth `exact` with the stars' bonus
-- (a $5 ticket at three stars is $5.75) pays its whole dollars now, and
-- what is left over joins `carry` (left from the sales before) for the
-- next one, so over many sales the bonus is paid in full. Returns (dollars
-- to pay, what to carry).
function Appeal.wholeDollars(exact: number, carry: number): (number, number)
	local total = exact + carry
	local dollars = math.max(0, math.floor(total + 1e-6)) -- 1e-6: 4.9999999 is $5
	return dollars, total - dollars
end

-- The bonus as players read it: "+15%" at three stars ("+0%" at none).
function Appeal.bonusText(rules: Rules, stars: number): string
	local percent = (Appeal.multiplier(rules, stars) - 1) * 100
	return `+{math.floor(percent + 0.5)}%`
end

-- A cinema's stars as its street sign shows them to everyone (Plots.setStars):
-- one ⭐ a star, "" with none.
function Appeal.starsText(rules: Rules, stars: number): string
	return string.rep("⭐", math.clamp(math.floor(stars), 0, #rules.stars))
end

-- The appeal the next star needs and the one before it (the meter's two
-- ends), or nil at the top star.
function Appeal.nextStar(rules: Rules, points: number): (number?, number)
	local stars = Appeal.starsFor(rules, points)
	local floor = if stars > 0 then rules.stars[stars] else 0
	return rules.stars[stars + 1], floor
end

return Appeal
