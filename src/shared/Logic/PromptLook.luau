--!strict
-- PromptLook: what the key on a prompt says and looks like (D-104,
-- docs/05-UI.md section 3): "Sell ticket" at your booth, "Serve hot dog" at
-- your snack bar, "Clean" on a dirty seat, "Buy land" at a sign. Ui/PromptKey
-- draws it. Pure; tests/PromptLook.spec.luau checks it.
--
-- Its colour means what it means on every other key (docs/14-UI-STYLE.md):
-- green earns or spends money, cream is a chore, and grey does nothing now.
-- So the booth's key turns green when a guest can buy a ticket. A grey one
-- can still be pressed: the server says why it can't (BoxOffice, Land).

local PromptLook = {}

export type Look = {
	words: string,
	icon: string?, -- an IconAtlas name
	style: "go" | "plain" | "disabled",
	saved: number, -- a grey key's price: how much of it you have, 0 to 1
}

-- What the game knows now about what the prompt is on.
export type State = {
	action: string, -- its ActionText: what the server says it does
	object: string, -- its ObjectText: what land costs, or the name of the thing
	guests: number, -- how many can buy a ticket now
	soldOut: boolean, -- the booth can't sell one
	food: string?, -- the icon of what the snack bar would serve now
	cash: number,
}

-- "$1,250" as a number; nil for words without one.
function PromptLook.price(text: string): number?
	local digits = string.gsub(text, "%D", "")
	return tonumber(digits)
end

-- The look of the prompt on a thing with `tag` (PlotPromptController).
function PromptLook.of(tag: string, state: State): Look
	local look: Look = { words = state.action, icon = nil, style = "plain", saved = 0 }
	if tag == "TicketCounter" then
		look.icon = "ticket"
		look.style = if state.guests > 0 and not state.soldOut then "go" else "disabled"
	elseif tag == "SnackCounter" then
		look.icon = state.food or "popcorn"
		look.style = if state.food then "go" else "disabled"
	elseif tag == "LandForSale" then
		look.icon = "pin"
		look.words = `{state.action} {state.object}`
		local price = PromptLook.price(state.object)
		local short = price ~= nil and state.cash < price
		look.style = if short then "disabled" else "go"
		look.saved = if price and short then math.max(state.cash, 0) / price else 0
	elseif tag == "Trash" then
		look.icon = "broom"
	end
	return look
end

return table.freeze(PromptLook)
