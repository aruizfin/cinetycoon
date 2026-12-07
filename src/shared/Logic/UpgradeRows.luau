--!strict
-- UpgradeRows: what the Upgrades and Staff menus show, worked out without
-- any UI (docs/05-UI.md section 6, docs/19-MENUS.md), so the unit tests
-- (tests/UpgradeRows.spec.luau) check the order, the buttons and the wording.
--
--   * Three sections: Counters (the ticket price) and Menu (the snacks,
--     D-032) fill the Upgrades menu; Staff (D-022) fills the Staff menu
--     (D-041).
--   * A fixed order inside each section (the upgrade's `order`), so a card
--     never jumps away from under your finger after you buy it. Maxed cards
--     stay where they are and say MAX.
--   * Buttons: BUY (a price level), ADD (a snack not on the menu yet), HIRE
--     (staff not hired yet), TRAIN, or MAX.
--   * What a card says it does comes in parts (`effect`), so the menu can
--     colour the next level's number: "$17 » $19 a ticket", "Sells 16 » 21
--     tickets a minute". `detail` is the same line as plain text.
--
-- No Roblox APIs and no requires: the menus pass in the game's own cost,
-- rate, price and money-format functions (Economy, StaffWork, Format), so the
-- numbers shown are the ones the server charges and pays.

local UpgradeRows = {}

export type Section = "Counters" | "Menu" | "Staff"

export type Def = {
	id: string,
	displayName: string,
	order: number,
	section: Section,
	maxLevel: number,
	starter: boolean?, -- a Menu item sold from the start (popcorn): its levels only raise the price
}

-- What adding a snack would bring: its price ("$14 each") and who wants it
-- ("18% of guests want one").
export type Pitch = {
	price: string,
	note: string,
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
	-- What a snack not on the menu yet would bring; nil for anything else.
	pitch: ((id: string) -> Pitch?)?,
}

export type Verb = "BUY" | "ADD" | "HIRE" | "TRAIN" | "MAX"

-- One card's line about what it does, in parts:
-- lead .. now .. " » " .. nextValue .. tail, then `note` on a line of its own.
export type Effect = {
	lead: string, -- words before the number ("Sells "), or ""
	now: string, -- what it gives now ("$17", "16"), or a new snack's price ("$14")
	nextValue: string?, -- what the next level gives ("$19", "21"); nil at the top level or before you own it
	tail: string, -- words after the numbers (" a ticket", " tickets a minute", " each")
	note: string?, -- a second line ("18% of guests want one")
}

export type Row = {
	id: string,
	name: string,
	section: Section,
	level: number,
	maxLevel: number,
	price: number?, -- the next level's price; nil when maxed
	verb: Verb,
	affordable: boolean,
	-- How much of the price your cash covers, 0 to 1 (the green fill on a
	-- grey button). 1 when you can afford it, and when it is maxed.
	progress: number,
	levelText: string, -- "Lv 6", "Not hired", "Not on menu"
	ribbon: string?, -- "NOT ON MENU" or "NOT HIRED" over the card's top; nil otherwise
	effect: Effect,
	detail: string, -- the effect as plain text ("$17 » $19 a ticket")
}

-- The sign between a number now and the next level's (Fredoka One has "»"
-- but no arrow: an arrow would draw nothing in Roblox).
UpgradeRows.NEXT_SIGN = " » "

-- Wording per upgrade: the thing a counter sells, or what a staff member does.
type Words = { verb: string, unit: string, units: string }

local WORDS: { [string]: Words } = {
	TicketBooth = { verb = "Sells", unit = "ticket", units = "tickets" },
	Cashier = { verb = "Sells", unit = "ticket", units = "tickets" },
	SnackWorker = { verb = "Serves", unit = "order", units = "orders" },
	Cleaner = { verb = "Cleans", unit = "seat", units = "seats" },
}

local SECTION_ORDER: { [Section]: number } = { Counters = 1, Menu = 2, Staff = 3 }

local FALLBACK: Words = { verb = "Does", unit = "job", units = "jobs" }

-- The effect as one plain line.
function UpgradeRows.effectText(effect: Effect): string
	local text = effect.lead .. effect.now
	local nextValue = effect.nextValue
	if nextValue then
		text ..= UpgradeRows.NEXT_SIGN .. nextValue
	end
	return text .. effect.tail
end

-- "$17 » $19 a ticket", "$8 » $9 each" (a snack), or just "$25 a ticket" at
-- the top level.
local function counterEffect(def: Def, level: number, maxed: boolean, deps: Deps): Effect
	local words = WORDS[def.id] or FALLBACK
	local now = deps.salePrice(def.id, level)
	if now == nil then
		return { lead = "", now = "", tail = "" }
	end
	local nextPrice = if maxed then nil else deps.salePrice(def.id, level + 1)
	return {
		lead = "",
		now = deps.money(now),
		nextValue = if nextPrice then deps.money(nextPrice) else nil,
		tail = if def.section == "Menu" then " each" else ` a {words.unit}`,
	}
end

-- "Sells 16 » 21 tickets a minute" (or what hiring them would give).
local function staffEffect(def: Def, level: number, maxed: boolean, deps: Deps): Effect
	local words = WORDS[def.id] or FALLBACK
	local tail = ` {words.units} a minute`
	if level < 1 then
		return { lead = `{words.verb} `, now = tostring(deps.rate(def.id, 1)), tail = tail }
	end
	return {
		lead = `{words.verb} `,
		now = tostring(deps.rate(def.id, level)),
		nextValue = if maxed then nil else tostring(deps.rate(def.id, level + 1)),
		tail = tail,
	}
end

-- "$14 each", then "18% of guests want one": a snack not on the menu yet.
local function pitchEffect(def: Def, deps: Deps): Effect
	local pitch = deps.pitch
	local found = if pitch then pitch(def.id) else nil
	if found == nil then
		return { lead = "", now = "", tail = "" }
	end
	return { lead = "", now = found.price, tail = " each", note = found.note }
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
		local notHired = staff and level < 1
		local verb: Verb = if maxed
			then "MAX"
			elseif staff then (if level < 1 then "HIRE" else "TRAIN")
			elseif notOnMenu then "ADD"
			else "BUY"
		local effect = if staff
			then staffEffect(def, level, maxed, deps)
			elseif notOnMenu then pitchEffect(def, deps)
			else counterEffect(def, level, maxed, deps)
		local affordable = price ~= nil and cash >= price
		local row: Row = {
			id = def.id,
			name = def.displayName,
			section = def.section,
			level = level,
			maxLevel = def.maxLevel,
			price = price,
			verb = verb,
			affordable = affordable,
			progress = if price == nil or price <= 0 then 1 else math.clamp(cash / price, 0, 1),
			levelText = if notHired then "Not hired" elseif notOnMenu then "Not on menu" else `Lv {level}`,
			ribbon = if notHired then "NOT HIRED" elseif notOnMenu then "NOT ON MENU" else nil,
			effect = effect,
			detail = UpgradeRows.effectText(effect),
		}
		table.insert(rows, row)
		orderOf[def.id] = def.order
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.section ~= b.section then
			return SECTION_ORDER[a.section] < SECTION_ORDER[b.section]
		end
		if orderOf[a.id] ~= orderOf[b.id] then
			return orderOf[a.id] < orderOf[b.id]
		end
		return a.id < b.id
	end)
	return rows
end

-- The rows of one section, in order.
function UpgradeRows.inSection(rows: { Row }, section: Section): { Row }
	local result: { Row } = {}
	for _, row in rows do
		if row.section == section then
			table.insert(result, row)
		end
	end
	return result
end

-- Whether any row can be bought now (a red "!" on the menu's rail button).
-- With `sections`, only rows in those sections count.
function UpgradeRows.anyAffordable(rows: { Row }, sections: { Section }?): boolean
	for _, row in rows do
		if row.affordable and (sections == nil or table.find(sections, row.section) ~= nil) then
			return true
		end
	end
	return false
end

-- A staff card's live line: what waits at the place they work ("Booth: 7
-- waiting"), `busy` when it is BUSY or more (the line turns red). nil for an
-- upgrade that is not staff.
export type Status = { text: string, busy: boolean }

UpgradeRows.BUSY = 5

type StatusWords = { place: string, one: string, many: string }

local STATUS: { [string]: StatusWords } = {
	Cashier = { place = "Booth", one = "waiting", many = "waiting" },
	SnackWorker = { place = "Snack bar", one = "order", many = "orders" },
	Cleaner = { place = "To clean", one = "seat", many = "seats" },
}

function UpgradeRows.staffStatus(id: string, count: number): Status?
	local words = STATUS[id]
	if words == nil then
		return nil
	end
	local n = math.max(0, math.floor(count))
	return {
		text = `{words.place}: {n} {if n == 1 then words.one else words.many}`,
		busy = n >= UpgradeRows.BUSY,
	}
end

-- How many staff are hired, and how many kinds there are ("2 of 3 hired").
function UpgradeRows.hired(rows: { Row }): (number, number)
	local hired, total = 0, 0
	for _, row in rows do
		if row.section == "Staff" then
			total += 1
			if row.level >= 1 then
				hired += 1
			end
		end
	end
	return hired, total
end

return UpgradeRows
