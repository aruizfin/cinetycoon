--!strict
-- CatalogCards: what each card in build mode's catalog shows and what a tap
-- on it does (docs/05-UI.md 5.4). The facts come from the same rules the
-- server checks (BuildGrid.canAdd, BuildGrid.priceFor), so a card never
-- promises what the server would refuse.
--
-- No Roblox APIs and no requires: BuildController passes the facts in, and
-- the tests run it.

local CatalogCards = {}

-- "buy": full colour, white price, a tap starts placing.
-- "expensive": red price, dimmer picture, a tap says how much is missing.
-- "land": dimmed with a "N tiles" badge, a tap says how much land it needs.
-- "limit": dimmed with a "1/1" (or "FULL") badge, a tap says why.
-- "goal": an award not won yet (D-093), dimmed with a "GOAL 40" badge, a tap
-- says which goal wins it. Once won it is "buy" at $0: the card says FREE.
-- The Star Wall (D-103) is one too, won with a photo: its badge is "PHOTO".
-- At the cinema's cap a wall piece that can swap into a wall stays "buy",
-- with a "SWAP" badge and no price (D-031): a swap keeps the count.
-- A style of an item the cinema has all it can of (a counter, D-043), or
-- one more of which needs land the cinema doesn't own (a 2nd screen), is
-- "buy" with a "SWAP" badge and its price, or "expensive" when the swap
-- costs more than the cash: a swap takes no new land.
export type Kind = "buy" | "expensive" | "land" | "limit" | "goal"

export type Facts = {
	count: number, -- how many of this item the cinema has
	maxCount: number?, -- the item's per-cinema limit, if any
	addReason: string?, -- BuildGrid.canAdd's reason for one more; nil when it can be added
	landNeeded: number?, -- land tiles the next one needs (BuildCatalog landNeeded)
	price: number?, -- the next one's price (BuildGrid.priceFor); nil when none is left
	cash: number,
	-- The cinema holds as many things as it can, but this one can still go
	-- in place of a wall piece (BuildCatalog.tools.swap, D-031).
	swapOnly: boolean?,
	-- A style (D-043) with no room, or no land, for one more of its kind:
	-- what swapping it in for the one there costs now (below 0: money
	-- back). nil when there is no other style to swap with.
	styleSwap: number?,
	-- Cinema stars (D-082, Logic/Appeal): the appeal one more of it adds,
	-- 0 once as many as count are placed; nil for an item that adds none
	-- (anything but a decoration).
	appeal: number?,
	-- An award the player has not won yet (D-093): the number of the goal
	-- that wins it. nil once it is won, and for everything else.
	goal: number?,
	-- The Star Wall (D-103) before the player's first photo of a star.
	photo: boolean?,
}

export type Card = {
	kind: Kind,
	price: number?, -- shown on the card (nil: no price, the badge says why)
	badge: string?, -- "1/1", "4/4", "FULL", "6 tiles", "GOAL 40", "PHOTO"
	short: number?, -- "expensive": the cash still missing
	swapOnly: boolean?, -- "buy" only to swap into a wall: the cinema is full
	appeal: number?, -- Facts.appeal: the card's stars ribbon ("⭐ +15"; "⭐ MAX" at 0)
}

local function cardOf(facts: Facts): Card
	if facts.goal then
		return { kind = "goal", price = nil, badge = `GOAL {facts.goal}` }
	elseif facts.photo then
		return { kind = "goal", price = nil, badge = "PHOTO" }
	end
	local reason = facts.addReason
	local cost = facts.styleSwap
	if cost ~= nil and (reason == "LimitReached" or reason == "NeedsMoreLand") then
		-- Every one of its kind is in, or the next needs more land: this
		-- style swaps in for one (D-043), which takes no new land (the
		-- Curtain Screen onto a cinema's only screen). The card shows its
		-- price; the ghost shows the difference.
		if cost > facts.cash then
			return {
				kind = "expensive",
				price = facts.price,
				badge = "SWAP",
				short = cost - facts.cash,
				swapOnly = true,
			}
		end
		return { kind = "buy", price = facts.price, badge = "SWAP", swapOnly = true }
	elseif reason == "NeedsMoreLand" then
		local tiles = facts.landNeeded
		return {
			kind = "land",
			price = facts.price,
			badge = if tiles then `{tiles} tiles` else nil,
		}
	elseif reason == "LimitReached" and facts.swapOnly then
		-- Full, but a swap keeps the count: the price depends on the wall it
		-- swaps with, so the ghost shows it.
		return { kind = "buy", price = nil, badge = "SWAP", swapOnly = true }
	elseif reason ~= nil then
		-- LimitReached (or anything else the server would refuse): no more.
		local max = facts.maxCount
		return {
			kind = "limit",
			price = nil,
			badge = if max and facts.count >= max then `{facts.count}/{max}` else "FULL",
		}
	end
	local price = facts.price
	if price == nil then
		return { kind = "limit", price = nil, badge = "FULL" }
	end
	if price > facts.cash then
		return { kind = "expensive", price = price, short = price - facts.cash }
	end
	return { kind = "buy", price = price }
end

function CatalogCards.card(facts: Facts): Card
	local card = cardOf(facts)
	card.appeal = facts.appeal
	return card
end

-- The stars ribbon's words on a decoration's card (D-082): "⭐ +15", or
-- "⭐ MAX" once one more adds nothing; nil for a card without appeal.
function CatalogCards.appealText(appeal: number?): string?
	if appeal == nil then
		return nil
	end
	return if appeal > 0 then `⭐ +{appeal}` else "⭐ MAX"
end

return table.freeze(CatalogCards)
