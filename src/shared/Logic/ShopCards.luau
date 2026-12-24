--!strict
-- ShopCards: what the Shop's cards say and where they go (D-059,
-- docs/26-GAMEPASSES.md, docs/05-UI.md section 7). Pure and unit tested
-- (tests/ShopCards.spec.luau); Ui/ShopPanel draws what these return.
--
-- A card's button:
--   SOON     the pass is not on Roblox yet (id 0): tapping says so
--   R$ 249   you can buy it: green, with Roblox's price for this player
--            (regional prices: never a price typed into the game)
--   BUY      the same when Roblox can't say the price right now
--   ...      Roblox's purchase window is open
--   OWNED    you have it (a free trial too): gold, nothing to do
--   OFF SALE the pass is on Roblox but not for sale
--
-- Layout: side by side as tall tiles when the Shop's body is tall enough
-- (a PC, a tablet), else one row per pass (a phone held sideways), with a
-- line of small print at the bottom either way.

local ShopCards = {}

export type State = "soon" | "buy" | "buying" | "owned" | "offsale"

-- What Roblox said about a pass (MarketplaceService:GetProductInfoAsync),
-- or nil before it was asked or when it couldn't answer.
export type Info = {
	price: number?, -- PriceInRobux for this player
	forSale: boolean,
}

export type Look = {
	state: State,
	text: string, -- the button's words
	style: "go" | "gold" | "disabled" | "dark",
}

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	mode: "tiles" | "rows",
	cards: { Rect },
	footer: Rect, -- the small print
	height: number, -- the content's height (the body scrolls past its own)
}

ShopCards.GAP = 12 -- px between cards
ShopCards.TILE_MIN_HEIGHT = 200 -- a body shorter than this (plus the footer) gets rows
ShopCards.TILE_MAX_WIDTH = 250
ShopCards.TILE_ASPECT = 1.4 -- a tile is at most this many times as tall as wide
ShopCards.TILE_MIN_WIDTH = 150
ShopCards.ROW_MIN_HEIGHT = 56 -- a 44 px button with room round it
ShopCards.ROW_MAX_HEIGHT = 92
ShopCards.FOOTER_MIN = 16
ShopCards.FOOTER_MAX = 24

-- "R$ 1,499": a Robux price.
function ShopCards.robux(price: number): string
	local whole = math.max(0, math.floor(price + 0.5))
	local digits = tostring(whole)
	local first = #digits % 3
	local groups: { string } = {}
	if first > 0 then
		table.insert(groups, string.sub(digits, 1, first))
	end
	for index = first + 1, #digits, 3 do
		table.insert(groups, string.sub(digits, index, index + 2))
	end
	return `R$ {table.concat(groups, ",")}`
end

-- What a pass's card shows. `placeholder`: not on Roblox yet (id 0);
-- `has`: the server says you have it; `buying`: its purchase window is open;
-- `info`: what Roblox said about it (nil: not asked yet, or no answer).
function ShopCards.look(placeholder: boolean, has: boolean, buying: boolean, info: Info?): Look
	if has then
		return { state = "owned", text = "OWNED", style = "gold" }
	end
	if placeholder then
		return { state = "soon", text = "SOON", style = "disabled" }
	end
	if buying then
		return { state = "buying", text = "...", style = "disabled" }
	end
	if info and not info.forSale then
		return { state = "offsale", text = "OFF SALE", style = "dark" }
	end
	local price = if info then info.price else nil
	if price and price > 0 then
		return { state = "buy", text = ShopCards.robux(price), style = "go" }
	end
	return { state = "buy", text = "BUY", style = "go" }
end

-- Reads GetProductInfoAsync's answer for a pass. Nil when it is not a table
-- or has no IsForSale; a pass off sale has no price.
function ShopCards.readInfo(raw: unknown): Info?
	if type(raw) ~= "table" then
		return nil
	end
	local data = raw :: { [string]: unknown }
	local forSale = data.IsForSale
	if type(forSale) ~= "boolean" then
		return nil
	end
	local price = data.PriceInRobux
	return {
		price = if type(price) == "number" and price > 0 then price else nil,
		forSale = forSale,
	}
end

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- Where `count` cards go in a body `width` x `height` px (its padding
-- already taken off).
function ShopCards.layout(width: number, height: number, count: number): Layout
	local gap = ShopCards.GAP
	local footerHeight = math.floor(math.clamp(height * 0.06, ShopCards.FOOTER_MIN, ShopCards.FOOTER_MAX))
	local room = height - footerHeight - gap
	local cards: { Rect } = {}
	local n = math.max(count, 1)

	local tileWidth = math.min(math.floor((width - gap * (n - 1)) / n), ShopCards.TILE_MAX_WIDTH)
	if room >= ShopCards.TILE_MIN_HEIGHT and tileWidth >= ShopCards.TILE_MIN_WIDTH then
		local tileHeight = math.min(room, math.floor(tileWidth * ShopCards.TILE_ASPECT))
		local total = tileWidth * count + gap * math.max(count - 1, 0)
		local x = math.floor((width - total) / 2)
		for index = 1, count do
			table.insert(cards, rect(x + (index - 1) * (tileWidth + gap), 0, tileWidth, tileHeight))
		end
		local bottom = tileHeight + gap
		return {
			mode = "tiles",
			cards = cards,
			footer = rect(0, bottom, width, footerHeight),
			height = bottom + footerHeight,
		}
	end

	-- Rows: share the height, within limits; past that the body scrolls.
	local rowHeight =
		math.floor(math.clamp((room - gap * (n - 1)) / n, ShopCards.ROW_MIN_HEIGHT, ShopCards.ROW_MAX_HEIGHT))
	local y = 0
	for _ = 1, count do
		table.insert(cards, rect(0, y, width, rowHeight))
		y += rowHeight + gap
	end
	return {
		mode = "rows",
		cards = cards,
		footer = rect(0, y, width, footerHeight),
		height = y + footerHeight,
	}
end

return ShopCards
