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
export type Kind = "buy" | "expensive" | "land" | "limit"

export type Facts = {
	count: number, -- how many of this item the cinema has
	maxCount: number?, -- the item's per-cinema limit, if any
	addReason: string?, -- BuildGrid.canAdd's reason for one more; nil when it can be added
	landNeeded: number?, -- land tiles the next one needs (BuildCatalog landNeeded)
	price: number?, -- the next one's price (BuildGrid.priceFor); nil when none is left
	cash: number,
}

export type Card = {
	kind: Kind,
	price: number?, -- shown on the card (nil: no price, the badge says why)
	badge: string?, -- "1/1", "4/4", "FULL", "6 tiles"
	short: number?, -- "expensive": the cash still missing
}

function CatalogCards.card(facts: Facts): Card
	local reason = facts.addReason
	if reason == "NeedsMoreLand" then
		local tiles = facts.landNeeded
		return {
			kind = "land",
			price = facts.price,
			badge = if tiles then `{tiles} tiles` else nil,
		}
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

return table.freeze(CatalogCards)
