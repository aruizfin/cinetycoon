--!strict
-- UpgradeRows: what the Upgrades panel shows, worked out without any UI
-- (docs/05-UI.md section 6), so the unit tests (tests/UpgradeRows.spec.luau)
-- check the order, the buttons and the wording.
--
--   * Two sections: Counters (price upgrades), then Staff (D-022).
--   * Inside each, the cheapest next level first; maxed rows last.
--   * Buttons: BUY (counters), HIRE (staff not hired yet), TRAIN, or MAX.
--
-- No Roblox APIs and no requires: the panel passes in the game's own cost,
-- rate, price and money-format functions (Economy, StaffWork, Format), so the
-- numbers shown are the ones the server charges and pays.

local UpgradeRows = {}

export type Def = {
	id: string,
	displayName: string,
	order: number,
	staff: boolean,
}

export type Deps = {
	-- Price of the next level when `level` levels are owned; nil when maxed.
	cost: (id: string, level: number) -> number?,
	-- Jobs a minute for staff at `level` (0 when not hired).
	rate: (id: string, level: number) -> number,
	-- What one sale earns at a counter's `level`; nil for other upgrades.
	salePrice: (id: string, level: number) -> number?,
	-- Money as the HUD writes it ("$1,250").
	money: (amount: number) -> string,
}

export type Verb = "BUY" | "HIRE" | "TRAIN" | "MAX"
export type Section = "Counters" | "Staff"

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
	Cashier = { verb = "Sells", unit = "ticket", units = "tickets" },
	SnackWorker = { verb = "Serves", unit = "popcorn", units = "popcorn" },
	Cleaner = { verb = "Cleans", unit = "seat", units = "seats" },
}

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
		local verb: Verb = if maxed
			then "MAX"
			elseif not def.staff then "BUY"
			elseif level < 1 then "HIRE"
			else "TRAIN"
		local section: Section = if def.staff then "Staff" else "Counters"
		local row: Row = {
			id = def.id,
			name = def.displayName,
			section = section,
			level = level,
			price = price,
			verb = verb,
			affordable = price ~= nil and cash >= price,
			levelText = if def.staff and level < 1 then "Not hired" else `Lv {level}`,
			detail = if def.staff
				then staffDetail(def, level, maxed, deps)
				else counterDetail(def, level, maxed, deps),
		}
		table.insert(rows, row)
		orderOf[def.id] = def.order
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.section ~= b.section then
			return a.section == "Counters"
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
