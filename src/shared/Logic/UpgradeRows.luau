--!strict
-- UpgradeRows: what the Upgrades panel shows, worked out without any UI
-- (docs/05-UI.md section 6), so the unit tests (tests/UpgradeRows.spec.luau)
-- check the order, the buttons and the wording.
--
--   * Three sections: Counters (the ticket price), Menu (the snacks, D-032),
--     then Staff (D-022).
--   * Inside each, the cheapest next level first; maxed rows last.
--   * Buttons: BUY (a price level), ADD (a snack not on the menu yet), HIRE
--     (staff not hired yet), TRAIN, or MAX.
--
-- No Roblox APIs and no requires: the panel passes in the game's own cost,
-- rate, price and money-format functions (Economy, StaffWork, Format), so the
-- numbers shown are the ones the server charges and pays.

local UpgradeRows = {}

export type Section = "Counters" | "Menu" | "Staff"

export type Def = {
	id: string,
	displayName: string,
	order: number,
	section: Section,
	starter: boolean?, -- a Menu item sold from the start (popcorn): its levels only raise the price
}

export type Deps = {
	-- Price of the next level when `level` levels are owned; nil when maxed.
	cost: (id: string, level: number) -> number?,
	-- Jobs a minute for staff at `level` (0 when not hired).
	rate: (id: string, level: number) -> number,
	-- What one sale earns at a counter's or menu item's `level`; nil for
	-- other upgrades, and for a menu item not on the menu at that level.
	salePrice: (id: string, level: number) -> number?,
	-- Money as the HUD writes it ("$1,250").
	money: (amount: number) -> string,
	-- What a snack not on the menu yet would bring ("$14 each, 18% want
	-- one"); nil for anything else.
	pitch: ((id: string) -> string?)?,
}

export type Verb = "BUY" | "ADD" | "HIRE" | "TRAIN" | "MAX"

export type Row = {
	id: string,
	name: string,
	section: Section,
	level: number,
	price: number?, -- the next level's price; nil when maxed
	verb: Verb,
	affordable: boolean,
	levelText: string,
	detail: string,
}

-- Wording per upgrade: the thing a counter sells, or what a staff member does.
type Words = { verb: string, unit: string, units: string }

local WORDS: { [string]: Words } = {
	TicketBooth = { verb = "Sells", unit = "ticket", units = "tickets" },
	PopcornMachine = { verb = "Serves", unit = "popcorn", units = "popcorn" },
	Soda = { verb = "Serves", unit = "soda", units = "sodas" },
	HotDog = { verb = "Serves", unit = "hot dog", units = "hot dogs" },
	Nachos = { verb = "Serves", unit = "nachos", units = "nachos" },
	Wings = { verb = "Serves", unit = "wings", units = "wings" },
	Cashier = { verb = "Sells", unit = "ticket", units = "tickets" },
	SnackWorker = { verb = "Serves", unit = "order", units = "orders" },
	Cleaner = { verb = "Cleans", unit = "seat", units = "seats" },
}

local SECTION_ORDER: { [Section]: number } = { Counters = 1, Menu = 2, Staff = 3 }

local FALLBACK: Words = { verb = "Does", unit = "job", units = "jobs" }

-- "$11 a ticket, next $13" (or just "$25 a ticket" at the top level).
local function counterDetail(def: Def, level: number, maxed: boolean, deps: Deps): string
	local words = WORDS[def.id] or FALLBACK
	local now = deps.salePrice(def.id, level)
	if now == nil then
		return ""
	end
	local text = `{deps.money(now)} a {words.unit}`
	local nextPrice = if maxed then nil else deps.salePrice(def.id, level + 1)
	if nextPrice then
		text ..= `, next {deps.money(nextPrice)}`
	end
	return text
end

-- "Sells 11 tickets a minute, next 16" (or what hiring them would give).
local function staffDetail(def: Def, level: number, maxed: boolean, deps: Deps): string
	local words = WORDS[def.id] or FALLBACK
	if level < 1 then
		return `{words.verb} {deps.rate(def.id, 1)} {words.units} a minute`
	end
	local text = `{words.verb} {deps.rate(def.id, level)} {words.units} a minute`
	if not maxed then
		text ..= `, next {deps.rate(def.id, level + 1)}`
	end
	return text
end

-- Rows in display order. `levels` maps an upgrade id to the level owned
-- (missing = 0); `cash` is what the player has.
function UpgradeRows.build(defs: { Def }, levels: { [string]: number }, cash: number, deps: Deps): { Row }
	local rows: { Row } = {}
	local orderOf: { [string]: number } = {}
	for _, def in defs do
		local level = levels[def.id] or 0
		local price = deps.cost(def.id, level)
		local maxed = price == nil
		local staff = def.section == "Staff"
		local notOnMenu = def.section == "Menu" and not def.starter and level < 1
		local verb: Verb = if maxed
			then "MAX"
			elseif staff then (if level < 1 then "HIRE" else "TRAIN")
			elseif notOnMenu then "ADD"
			else "BUY"
		local pitch = deps.pitch
		local detail = if staff
			then staffDetail(def, level, maxed, deps)
			elseif notOnMenu then (if pitch then pitch(def.id) else nil) or ""
			else counterDetail(def, level, maxed, deps)
		local row: Row = {
			id = def.id,
			name = def.displayName,
			section = def.section,
			level = level,
			price = price,
			verb = verb,
			affordable = price ~= nil and cash >= price,
			levelText = if staff and level < 1
				then "Not hired"
				elseif notOnMenu then "Not on menu"
				else `Lv {level}`,
			detail = detail,
		}
		table.insert(rows, row)
		orderOf[def.id] = def.order
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.section ~= b.section then
			return SECTION_ORDER[a.section] < SECTION_ORDER[b.section]
		end
		local aPrice, bPrice = a.price, b.price
		if aPrice == nil or bPrice == nil then
			if aPrice ~= nil or bPrice ~= nil then
				return bPrice == nil -- maxed rows go last
			end
		elseif aPrice ~= bPrice then
			return aPrice < bPrice
		end
		return orderOf[a.id] < orderOf[b.id]
	end)
	return rows
end

-- Whether any row can be bought now (the red dot on the rail's Upgrades).
function UpgradeRows.anyAffordable(rows: { Row }): boolean
	for _, row in rows do
		if row.affordable then
			return true
		end
	end
	return false
end

return UpgradeRows
