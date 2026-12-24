--!strict
-- Undo (D-031, docs/10-EASIER-BUILDING.md): the journal of build actions
-- (BuildJournal) and what taking one back changes (BuildGrid.undoPlan,
-- applyUndo). The money must always come back exactly, whatever order things
-- were built, swapped and sold in.
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildJournal = require("../src/shared/Logic/BuildJournal")
local BuildCatalog = require("../src/shared/BuildCatalog")

type Placement = BuildGrid.Placement

local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local TOOLS = BuildCatalog.tools
local SETTINGS = BuildCatalog.settings
local CATALOG: BuildGrid.Catalog = {}
for _, def in BuildCatalog.items do
	CATALOG[def.id] = def
end
local ALL_LAND: { [string]: boolean } = {}
for row = 1, 4 do
	for col = 1, 4 do
		ALL_LAND[`{col},{row}`] = true
	end
end

local function contextFor(layout: { Placement }): BuildGrid.Context
	return { owned = ALL_LAND, occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout), reserved = {} }
end

local function placed(placedId: number, itemId: string, x: number, z: number, rotation: number): Placement
	return { placedId = placedId, itemId = itemId, x = x, z = z, rotation = rotation }
end

local function step(kind: string, fields: { [string]: any }?): BuildJournal.Entry
	local given = fields or {}
	return {
		kind = kind,
		at = given.at or 0,
		before = given.before or {},
		after = given.after or {},
		paid = given.paid or {},
		cash = given.cash or 0,
	}
end

-- The cinema without its ids: "itemId x,z,rotation paint", sorted.
local function shape(layout: { Placement }): { string }
	local out: { string } = {}
	for _, p in layout do
		table.insert(out, `{p.itemId} {p.x},{p.z},{p.rotation} {p.color or "-"}/{p.finish or "-"}`)
	end
	table.sort(out)
	return out
end

-- A small stand-in for the server (Build.luau): each request checked and
-- written to the journal the same way, so the tests can build, sell and undo.
type Sim = {
	layout: { Placement },
	cash: number,
	nextId: number,
	journal: BuildJournal.Journal,
	now: number,
}

local function newSim(cash: number, layout: { Placement }?): Sim
	local list = layout or {}
	local nextId = 1
	for _, p in list do
		nextId = math.max(nextId, p.placedId + 1)
	end
	return {
		layout = list,
		cash = cash,
		nextId = nextId,
		journal = BuildJournal.new(TOOLS.undoMax, TOOLS.undoSeconds),
		now = 1000,
	}
end

local function record(
	sim: Sim,
	kind: string,
	before: { Placement },
	after: { Placement },
	paid: { number },
	cash: number
)
	BuildJournal.push(
		sim.journal,
		{ kind = kind, at = sim.now, before = before, after = after, paid = paid, cash = cash }
	)
end

local function placeMany(sim: Sim, entries: { Placement }): boolean
	local fit = BuildGrid.fitMany(
		PARAMS,
		CATALOG,
		contextFor(sim.layout),
		sim.layout,
		entries,
		16,
		SETTINGS.maxItems,
		sim.cash
	)
	if #fit.ok < #entries then
		return false
	end
	sim.cash -= fit.total
	local after: { Placement } = {}
	for _, wanted in fit.ok do
		local p = BuildJournal.copy(wanted)
		p.placedId = sim.nextId
		sim.nextId += 1
		table.insert(sim.layout, p)
		table.insert(after, BuildJournal.copy(p))
	end
	record(sim, "place", {}, after, fit.prices, 0)
	return true
end

local function sell(sim: Sim, placedId: number): boolean
	local current, index = BuildGrid.find(sim.layout, placedId)
	if current == nil or index == nil or not BuildGrid.canSell(CATALOG, sim.layout, current.itemId) then
		return false
	end
	local refund = BuildGrid.sellRefund(CATALOG, sim.layout, current, SETTINGS.sellRefund)
	table.remove(sim.layout, index)
	sim.cash += refund
	record(sim, "sell", { BuildJournal.copy(current) }, {}, {}, refund)
	return true
end

local function move(sim: Sim, placedId: number, x: number, z: number, rotation: number): boolean
	local current, index = BuildGrid.find(sim.layout, placedId)
	if current == nil or index == nil then
		return false
	end
	local moved = BuildJournal.copy(current)
	moved.x, moved.z, moved.rotation = x, z, rotation
	if not BuildGrid.check(PARAMS, CATALOG, contextFor(sim.layout), moved, placedId) then
		return false
	end
	sim.layout[index] = moved
	record(sim, "move", { BuildJournal.copy(current) }, { BuildJournal.copy(moved) }, {}, 0)
	return true
end

local function paint(sim: Sim, placedId: number, color: string): boolean
	local current = BuildGrid.find(sim.layout, placedId)
	if current == nil then
		return false
	end
	local before = BuildJournal.copy(current)
	current.color = color
	record(sim, "paint", { before }, {}, {}, 0)
	return true
end

local function swap(sim: Sim, placedId: number, itemId: string): boolean
	local current, index = BuildGrid.find(sim.layout, placedId)
	if current == nil or index == nil or not BuildGrid.canSwap(CATALOG, TOOLS, current, itemId) then
		return false
	end
	local price = BuildGrid.swapPrice(CATALOG, sim.layout, current, itemId)
	if price == nil or price > sim.cash then
		return false
	end
	local swapped = BuildJournal.copy(current)
	swapped.placedId, swapped.itemId = sim.nextId, itemId
	swapped.gift = nil -- the new piece is bought (D-056), as the server builds it
	if not BuildGrid.check(PARAMS, CATALOG, contextFor(sim.layout), swapped, current.placedId) then
		return false
	end
	sim.nextId += 1
	sim.cash -= price
	sim.layout[index] = swapped
	record(sim, "swap", { BuildJournal.copy(current) }, { BuildJournal.copy(swapped) }, {}, price)
	return true
end

-- The server's RequestUndo.
local function undo(sim: Sim): (boolean, string?)
	local newest = BuildJournal.peek(sim.journal, sim.now)
	if newest == nil then
		return false, "NothingToUndo"
	end
	local plan, reason =
		BuildGrid.undoPlan(PARAMS, CATALOG, contextFor(sim.layout), sim.layout, newest, SETTINGS.maxItems)
	if plan == nil then
		BuildJournal.clear(sim.journal)
		return false, reason
	end
	if plan.cash < 0 and sim.cash < -plan.cash then
		return false, "TooExpensive"
	end
	sim.cash += plan.cash
	BuildJournal.pop(sim.journal, sim.now)
	local nextId, added = BuildGrid.applyUndo(sim.layout, plan, sim.nextId)
	sim.nextId = nextId
	for index, p in added do
		BuildJournal.remap(sim.journal, plan.add[index].placedId, p.placedId)
	end
	return true, nil
end

return function(t: TestKit.Suite)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the journal", function()
		it("gives back the newest action first", function()
			local journal = BuildJournal.new(20, 120)
			BuildJournal.push(journal, step("place", { at = 1 }))
			BuildJournal.push(journal, step("sell", { at = 2 }))
			local newest = BuildJournal.peek(journal, 3)
			expect(newest and newest.kind).toBe("sell")
			local first = BuildJournal.pop(journal, 3)
			local second = BuildJournal.pop(journal, 3)
			expect(first and first.kind).toBe("sell")
			expect(second and second.kind).toBe("place")
			expect(BuildJournal.pop(journal, 3)).toBeNil()
		end)
		it("remembers the last 20 actions", function()
			local journal = BuildJournal.new(TOOLS.undoMax, TOOLS.undoSeconds)
			for k = 1, 25 do
				BuildJournal.push(journal, step("move", { at = k }))
			end
			expect(#journal.entries).toBe(20)
			expect(journal.entries[1].at).toBe(6)
		end)
		it("forgets actions older than 2 minutes", function()
			local journal = BuildJournal.new(TOOLS.undoMax, TOOLS.undoSeconds)
			BuildJournal.push(journal, step("place", { at = 0 }))
			BuildJournal.push(journal, step("sell", { at = 100 }))
			expect(BuildJournal.expiresAt(journal)).toBe(220)
			local still = BuildJournal.peek(journal, 121)
			expect(still and still.kind).toBe("sell")
			expect(#journal.entries).toBe(1)
			expect(BuildJournal.peek(journal, 221)).toBeNil()
			expect(BuildJournal.expiresAt(journal)).toBe(0)
		end)
		it("follows an item that came back with a new id", function()
			local journal = BuildJournal.new(20, 120)
			BuildJournal.push(
				journal,
				step("place", { after = { placed(5, "wall", 0, 0, 0) }, paid = { 15 } })
			)
			BuildJournal.push(
				journal,
				step(
					"move",
					{ before = { placed(5, "wall", 0, 0, 0) }, after = { placed(5, "wall", 4, 0, 0) } }
				)
			)
			BuildJournal.push(journal, step("paint", { before = { placed(6, "wall", 8, 0, 0) } }))
			BuildJournal.remap(journal, 5, 9)
			expect(journal.entries[1].after[1].placedId).toBe(9)
			expect(journal.entries[2].before[1].placedId).toBe(9)
			expect(journal.entries[2].after[1].placedId).toBe(9)
			expect(journal.entries[3].before[1].placedId).toBe(6)
		end)
		it("keeps its own copies of items", function()
			local item = placed(1, "wall", 0, 0, 0)
			local copy = BuildJournal.copy(item)
			item.color = "red"
			item.x = 10
			expect(copy.color).toBeNil()
			expect(copy.x).toBe(0)
		end)
	end)

	describe("what an undo changes", function()
		local function plan(layout: { Placement }, entry: BuildJournal.Entry, maxItems: number?)
			return BuildGrid.undoPlan(PARAMS, CATALOG, contextFor(layout), layout, entry, maxItems or 200)
		end
		it("takes back a place with a full refund", function()
			local layout = { placed(4, "wall", 10, 20, 0), placed(5, "wall", 14, 20, 0) }
			local result =
				plan(layout, step("place", { after = { layout[1], layout[2] }, paid = { 15, 15 } }))
			expect(result and result.cash).toBe(30)
			expect(result and result.remove).toEqual({ 4, 5 })
			expect(result and result.count).toBe(2)
		end)
		it("won't take back a place whose item is gone or is something else now", function()
			local entry = step("place", { after = { placed(7, "wall", 10, 20, 0) }, paid = { 15 } })
			local gone, reason = plan({}, entry)
			expect(gone).toBeNil()
			expect(reason).toBe("CantUndo")
			expect(plan({ placed(7, "doorway", 10, 20, 0) }, entry)).toBeNil()
		end)
		it("never takes away the last screen", function()
			local screen = placed(1, "screen", 0, 60, 0)
			expect(plan({ screen }, step("place", { after = { screen }, paid = { 0 } }))).toBeNil()
		end)
		it("moves an item back, in the paint it has now", function()
			local wall = placed(3, "wall", 10, 20, 0)
			wall.color = "red"
			local result = plan(
				{ wall },
				step(
					"move",
					{ before = { placed(3, "wall", 30, 30, 1) }, after = { placed(3, "wall", 10, 20, 0) } }
				)
			)
			local back = result and result.restore[1]
			expect(back and `{back.x},{back.z},{back.rotation},{back.color}`).toBe("30,30,1,red")
			expect(result and result.cash).toBe(0)
		end)
		it("won't move an item back onto something", function()
			local layout = { placed(3, "wall", 10, 20, 0), placed(4, "wall", 30, 30, 0) }
			local entry = step("move", { before = { placed(3, "wall", 30, 30, 0) }, after = { layout[1] } })
			local result, reason = plan(layout, entry)
			expect(result).toBeNil()
			expect(reason).toBe("CantUndo")
		end)
		it("buys a sale back where it was, for what the sale gave", function()
			local result = plan({}, step("sell", { before = { placed(3, "wall", 10, 20, 0) }, cash = 7 }))
			expect(result and result.cash).toBe(-7)
			local back = result and result.add[1]
			expect(back and `{back.placedId} {back.itemId} {back.x},{back.z}`).toBe("3 wall 10,20")
		end)
		it("won't buy a sale back onto something, or past the item cap", function()
			local entry = step("sell", { before = { placed(3, "wall", 10, 20, 0) }, cash = 7 })
			expect(plan({ placed(4, "pillar", 12, 20, 0) }, entry)).toBeNil()
			expect(plan({ placed(4, "pillar", 40, 40, 0) }, entry, 1)).toBeNil()
		end)
		it("puts the paint back on what is still there", function()
			local a = placed(1, "wall", 10, 20, 0)
			a.color = "red"
			local result = plan(
				{ a },
				step("paint", { before = { placed(1, "wall", 10, 20, 0), placed(2, "wall", 0, 0, 0) } })
			)
			expect(result and #result.restore).toBe(1)
			expect(result and result.restore[1].color).toBeNil()
			expect(plan({}, step("paint", { before = { placed(1, "wall", 10, 20, 0) } }))).toBeNil()
		end)
		it("swaps a doorway back into the wall, and the money back", function()
			local door = placed(2, "doorway", 10, 20, 0)
			door.color = "blue"
			local wall = placed(1, "wall", 10, 20, 0)
			wall.color = "blue"
			local result = plan({ door }, step("swap", { before = { wall }, after = { door }, cash = 15 }))
			expect(result and result.cash).toBe(15)
			expect(result and result.remove).toEqual({ 2 })
			local back = result and result.add[1]
			expect(back and `{back.itemId} {back.x},{back.z},{back.rotation} {back.color}`).toBe(
				"wall 10,20,0 blue"
			)
		end)
		it("knows nothing else", function()
			expect(plan({}, step("teleport"))).toBeNil()
		end)
	end)

	describe("money comes back exactly", function()
		local screen = placed(1, "screen", 40, 50, 0)
		it("undoes a drag of walls in one go", function()
			local sim = newSim(1000, { BuildJournal.copy(screen) })
			local start = shape(sim.layout)
			local walls =
				BuildGrid.lineOf(PARAMS, CATALOG, TOOLS, contextFor(sim.layout), "wall", 0, 10, 20, 21, 20)
			expect(placeMany(sim, walls)).toBe(true)
			expect(sim.cash).toBe(1000 - 45)
			expect(undo(sim)).toBe(true)
			expect(sim.cash).toBe(1000)
			expect(shape(sim.layout)).toEqual(start)
		end)
		it("builds, swaps, paints, moves and sells, then undoes it all back to the start", function()
			local sim = newSim(5000, { BuildJournal.copy(screen) })
			local start = shape(sim.layout)
			local walls =
				BuildGrid.lineOf(PARAMS, CATALOG, TOOLS, contextFor(sim.layout), "wall", 0, 10, 20, 21, 20)
			expect(placeMany(sim, walls)).toBe(true) -- ids 2, 3, 4
			expect(swap(sim, 3, "doorway")).toBe(true) -- id 5
			expect(paint(sim, 2, "red")).toBe(true)
			expect(move(sim, 4, 18, 30, 0)).toBe(true)
			expect(sell(sim, 5)).toBe(true)
			expect(placeMany(sim, { placed(0, "seat_row", 28, 40, 2) })).toBe(true)
			expect(sim.cash).toBe(5000 - 45 - 15 + 15 - BuildCatalog.byId.seat_row.price)
			for _ = 1, 6 do
				expect(undo(sim)).toBe(true)
			end
			expect(sim.cash).toBe(5000)
			expect(shape(sim.layout)).toEqual(start)
			local done, reason = undo(sim)
			expect(done).toBe(false)
			expect(reason).toBe("NothingToUndo")
		end)
		it("screens at rising prices: a sale bought back, then every place undone", function()
			local sim = newSim(20000, { BuildJournal.copy(screen) })
			local start = shape(sim.layout)
			expect(placeMany(sim, { placed(0, "screen", 0, 60, 0) })).toBe(true) -- 2nd: $2,500
			expect(placeMany(sim, { placed(0, "screen", 20, 62, 0) })).toBe(true) -- 3rd: $12,000
			expect(sim.cash).toBe(20000 - 2500 - 12000)
			expect(sell(sim, 2)).toBe(true) -- half the 3rd's price
			expect(sim.cash).toBe(20000 - 2500 - 12000 + 6000)
			for _ = 1, 3 do
				expect(undo(sim)).toBe(true)
			end
			expect(sim.cash).toBe(20000)
			expect(shape(sim.layout)).toEqual(start)
		end)
		it("waits when buying a sale back costs more than you have", function()
			local sim = newSim(100, {})
			expect(placeMany(sim, { placed(0, "wall", 10, 20, 0) })).toBe(true)
			expect(sell(sim, 1)).toBe(true)
			sim.cash = 0 -- spent on an upgrade
			local done, reason = undo(sim)
			expect(done).toBe(false)
			expect(reason).toBe("TooExpensive")
			expect(#sim.journal.entries).toBe(2)
			sim.cash = 7
			expect(undo(sim)).toBe(true)
			expect(undo(sim)).toBe(true)
			expect(sim.cash).toBe(7 + 15 - 7)
		end)
		it("forgets the older actions when the newest can't be undone", function()
			local sim = newSim(100, {})
			expect(placeMany(sim, { placed(0, "wall", 10, 20, 0) })).toBe(true)
			expect(sell(sim, 1)).toBe(true)
			table.insert(sim.layout, placed(50, "pillar", 12, 20, 0)) -- something else took the spot
			local done, reason = undo(sim)
			expect(done).toBe(false)
			expect(reason).toBe("CantUndo")
			local again, why = undo(sim)
			expect(again).toBe(false)
			expect(why).toBe("NothingToUndo")
		end)
		it("lets nothing be undone after 2 minutes", function()
			local sim = newSim(100, {})
			expect(placeMany(sim, { placed(0, "wall", 10, 20, 0) })).toBe(true)
			sim.now += TOOLS.undoSeconds + 1
			local done, reason = undo(sim)
			expect(done).toBe(false)
			expect(reason).toBe("NothingToUndo")
			expect(sim.cash).toBe(85)
		end)
	end)

	-- The starter cinema's pieces are gifts (D-056): no way through selling,
	-- swapping, moving and undoing turns them into cash.
	describe("starter pieces", function()
		local function starterSim(cash: number): Sim
			return newSim(cash, (BuildGrid.fromStarter(BuildCatalog.starter, 1)))
		end
		local function find(sim: Sim, itemId: string): Placement
			for _, p in sim.layout do
				if p.itemId == itemId then
					return p
				end
			end
			error(`no {itemId}`)
		end
		-- The one at (x, z): the starter has doorways of its own (D-065).
		local function findAt(sim: Sim, itemId: string, x: number, z: number): Placement
			for _, p in sim.layout do
				if p.itemId == itemId and p.x == x and p.z == z then
					return p
				end
			end
			error(`no {itemId} at {x},{z}`)
		end

		it("sell for $0, and an undone sale brings back a gift for $0", function()
			local sim = starterSim(0)
			local row = find(sim, "seat_row")
			expect(sell(sim, row.placedId)).toBe(true)
			expect(sim.cash).toBe(0)
			expect(undo(sim)).toBe(true)
			expect(sim.cash).toBe(0)
			local back = sim.layout[#sim.layout]
			expect(back.itemId).toBe("seat_row")
			expect(back.gift).toBe(true)
			expect(sell(sim, back.placedId)).toBe(true)
			expect(sim.cash).toBe(0)
		end)
		it("give nothing for the whole cinema sold piece by piece", function()
			local sim = starterSim(0)
			local before = #sim.layout
			local ids: { number } = {}
			for _, p in sim.layout do
				table.insert(ids, p.placedId)
			end
			local sold = 0
			for _, id in ids do
				if sell(sim, id) then
					sold += 1
				end
			end
			expect(sold).toBe(before - 3) -- all but the ticket booth, the snack bar and the screen
			expect(sim.cash).toBe(0)
		end)
		it("are worth nothing in a swap: the new piece costs its full price and is bought", function()
			local doorway = CATALOG.doorway.price
			local sim = starterSim(1000)
			local wall = find(sim, "wall") -- behind the screen's end
			expect(BuildGrid.swapPrice(CATALOG, sim.layout, wall, "doorway")).toBe(doorway)
			expect(swap(sim, wall.placedId, "doorway")).toBe(true)
			expect(sim.cash).toBe(1000 - doorway)
			local door = findAt(sim, "doorway", wall.x, wall.z)
			expect(door.gift).toBeNil()
			-- Undone: the gift is back, and the money with it.
			expect(undo(sim)).toBe(true)
			expect(sim.cash).toBe(1000)
			expect(find(sim, "wall").gift).toBe(true)
			-- Swapped again and the doorway sold: half its price back, never more than was paid.
			wall = find(sim, "wall")
			expect(swap(sim, wall.placedId, "doorway")).toBe(true)
			expect(sell(sim, findAt(sim, "doorway", wall.x, wall.z).placedId)).toBe(true)
			expect(sim.cash).toBe(1000 - doorway + math.floor(doorway * SETTINGS.sellRefund))
		end)
		it("stay gifts when moved, painted, turned and moved back", function()
			local sim = starterSim(0)
			local plant = find(sim, "plant")
			expect(move(sim, plant.placedId, 20, 12, 0)).toBe(true)
			expect(paint(sim, plant.placedId, "gold")).toBe(true)
			local moved = find(sim, "plant")
			expect(moved.gift).toBe(true)
			expect(BuildGrid.rotatedInPlace(CATALOG.plant, moved).gift).toBe(true)
			expect(undo(sim)).toBe(true) -- the paint
			expect(undo(sim)).toBe(true) -- the move
			expect(find(sim, "plant").gift).toBe(true)
			expect(sim.cash).toBe(0)
		end)
	end)
end
