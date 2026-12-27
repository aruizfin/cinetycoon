--!strict
local TestKit = require("./TestKit")
local BuildGrid = require("../src/shared/Logic/BuildGrid")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildPaint = require("../src/shared/Logic/BuildPaint")

-- Same land as Config.Land: 4 x 4 tiles of 32 studs, 2-stud cells.
local PARAMS = BuildGrid.paramsFor(4, 4, 32, 2)
local START_TILES = { ["2,1"] = true, ["3,1"] = true, ["2,2"] = true, ["3,2"] = true }

-- A small catalog for rule tests.
local CATALOG: BuildGrid.Catalog = {
	box = { width = 2, depth = 2, price = 10, floor = false, paintable = true },
	long = { width = 4, depth = 1, price = 10, floor = false },
	counter = {
		width = 4,
		depth = 2,
		price = 0,
		floor = false,
		maxCount = 1,
		required = true,
		lane = { width = 2, length = 4 },
	},
	carpet = { width = 2, depth = 2, price = 5, floor = true },
	row = {
		width = 4,
		depth = 2,
		price = 100,
		floor = false,
		seats = { { x = -2, z = 0 }, { x = 2, z = 0 } },
	},
	screen = {
		width = 6,
		depth = 1,
		price = 500,
		prices = { 0, 500, 900 },
		landNeeded = { 4, 6, 10 },
		maxCount = 3,
		required = true,
		floor = false,
		audience = 4,
	},
}

local function place(
	itemId: string,
	x: number,
	z: number,
	rotation: number?,
	placedId: number?
): BuildGrid.Placement
	return { placedId = placedId or 1, itemId = itemId, x = x, z = z, rotation = rotation or 0 }
end

local function context(layout: { BuildGrid.Placement }?, reserved: { [number]: boolean }?): BuildGrid.Context
	return {
		owned = START_TILES,
		occupancy = BuildGrid.occupancy(PARAMS, CATALOG, layout or {}),
		reserved = reserved or {},
	}
end

-- The greybox plot's guest entrance, guest exit and owner spawn
-- (Greybox.luau), as cells. The entrance and exit are on the street edge
-- (docs/20-GUEST-ARRIVALS.md). Before D-049 all three were kept clear
-- (BuildCatalog.settings.clearMarkers); now only the spawn is, but the
-- starter cinema still leaves the guests' old squares free.
local function greyboxReserved(): { [number]: boolean }
	local reserved = {}
	for _, spot in { { x = -30, z = -63 }, { x = 30, z = -63 }, { x = 0, z = -58 } } do
		local cx, cz = BuildGrid.cellAt(PARAMS, spot.x, spot.z)
		BuildGrid.reserveAround(PARAMS, reserved, cx, cz, BuildCatalog.settings.keepClear)
	end
	return reserved
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("grid", function()
		it("is 64 x 64 cells of 2 studs, 16 cells per land tile", function()
			expect(PARAMS.cols).toBe(64)
			expect(PARAMS.rows).toBe(64)
			expect(PARAMS.cellsPerTile).toBe(16)
		end)
		it("finds the tile under a cell", function()
			local col, row = BuildGrid.tileOf(PARAMS, 16, 15)
			expect(col).toBe(2)
			expect(row).toBe(1)
		end)
		it("converts studs to cells and back to the item's middle", function()
			local cx, cz = BuildGrid.cellAt(PARAMS, -14.5, -51)
			expect(cx).toBe(24)
			expect(cz).toBe(6)
			local x, z = BuildGrid.centreStuds(PARAMS, CATALOG.box, place("box", 24, 6))
			expect(x).toBe(-14)
			expect(z).toBe(-50)
		end)
	end)

	describe("rotation", function()
		it("swaps width and depth on quarter turns", function()
			local w, d = BuildGrid.size(CATALOG.long, 1)
			expect(w).toBe(1)
			expect(d).toBe(4)
			w, d = BuildGrid.size(CATALOG.long, 2)
			expect(w).toBe(4)
			expect(d).toBe(1)
		end)
		it("turns offsets like CFrame.Angles(0, r * pi / 2, 0)", function()
			-- The front (0, -1) faces -Z, then -X, then +Z, then +X.
			local x, z = BuildGrid.rotate(0, -1, 1)
			expect(x).toBe(-1)
			expect(z).toBe(0)
			x, z = BuildGrid.rotate(0, -1, 2)
			expect(x).toBe(0)
			expect(z).toBe(1)
			x, z = BuildGrid.rotate(0, -1, 3)
			expect(x).toBe(1)
			expect(z).toBe(0)
		end)
		it("keeps the lane in front of the counter at every rotation", function()
			-- Counter at cells x 30..33, z 20..21 (rotation 0): lane in front (-Z).
			expect(BuildGrid.laneRect(CATALOG.counter, place("counter", 30, 20, 0))).toEqual({
				x0 = 31,
				z0 = 16,
				x1 = 33,
				z1 = 20,
			})
			-- Rotation 2: front faces +Z.
			expect(BuildGrid.laneRect(CATALOG.counter, place("counter", 30, 20, 2))).toEqual({
				x0 = 31,
				z0 = 22,
				x1 = 33,
				z1 = 26,
			})
			-- Rotation 1: 2 wide, 4 deep; front faces -X.
			expect(BuildGrid.laneRect(CATALOG.counter, place("counter", 30, 20, 1))).toEqual({
				x0 = 26,
				z0 = 21,
				x1 = 30,
				z1 = 23,
			})
		end)
		it("rotates in place around the item's middle", function()
			local turned = BuildGrid.rotatedInPlace(CATALOG.long, place("long", 20, 10, 0, 5))
			-- 4 x 1 at x 20..23, z 10 -> 1 x 4 at x 22, z 9..12 (middle moves by half a cell at most).
			expect(turned).toEqual({ placedId = 5, itemId = "long", x = 22, z = 9, rotation = 1 })
		end)
		it("rotates in place by a half or three quarter turn around the same middle", function()
			local start = place("long", 20, 10, 0, 5)
			expect(BuildGrid.rotatedInPlace(CATALOG.long, start, 2)).toEqual({
				placedId = 5,
				itemId = "long",
				x = 20,
				z = 10,
				rotation = 2,
			})
			expect(BuildGrid.rotatedInPlace(CATALOG.long, start, 3)).toEqual({
				placedId = 5,
				itemId = "long",
				x = 22,
				z = 9,
				rotation = 3,
			})
		end)
		it("ROTATE skips a turn that would point a counter's line off the plot", function()
			-- Counter by the front edge of the plot (z 0), line toward +X. A quarter
			-- turn points the line at -Z, off the plot; the half turn (-X) fits.
			local counter = place("counter", 24, 1, 3, 7)
			local here = context({ counter })
			expect((BuildGrid.check(PARAMS, CATALOG, here, counter, 7))).toBe(true)
			local _, quarterReason =
				BuildGrid.check(PARAMS, CATALOG, here, BuildGrid.rotatedInPlace(CATALOG.counter, counter), 7)
			expect(quarterReason).toBe("OutOfBounds")
			local turned, reason = BuildGrid.nextTurnThatFits(PARAMS, CATALOG, here, CATALOG.counter, counter)
			expect(reason).toBe(nil)
			expect(turned).toEqual({ placedId = 7, itemId = "counter", x = 24, z = 1, rotation = 1 })
		end)
		it("ROTATE says why when no turn fits where the item stands", function()
			-- Same spot. Boxes block the -X and +Z lines, and -Z is off the plot.
			local counter = place("counter", 24, 1, 3, 7)
			local here = context({ counter, place("box", 20, 2, 0, 8), place("box", 24, 6, 0, 9) })
			expect((BuildGrid.check(PARAMS, CATALOG, here, counter, 7))).toBe(true)
			for turns, why in { "OutOfBounds", "BlocksLane", "BlocksLane" } do
				local _, turnReason = BuildGrid.check(
					PARAMS,
					CATALOG,
					here,
					BuildGrid.rotatedInPlace(CATALOG.counter, counter, turns),
					7
				)
				expect(turnReason).toBe(why)
			end
			local turned, reason = BuildGrid.nextTurnThatFits(PARAMS, CATALOG, here, CATALOG.counter, counter)
			expect(turned).toBe(nil)
			expect(reason).toBe("OutOfBounds") -- the quarter turn's reason
		end)
		it("centres an item on the pointer cell", function()
			local x, z = BuildGrid.anchorAt(CATALOG.counter, 0, 30, 20)
			expect(x).toBe(28)
			expect(z).toBe(19)
		end)
	end)

	describe("check", function()
		it("allows an item on owned, empty land", function()
			expect((BuildGrid.check(PARAMS, CATALOG, context(), place("box", 20, 4), nil))).toBe(true)
		end)
		it("refuses land the player has not bought", function()
			local ok, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 4, 4), nil)
			expect(ok).toBe(false)
			expect(reason).toBe("LandNotOwned")
		end)
		it("refuses an item that straddles bought and unbought land", function()
			local _, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 15, 4), nil)
			expect(reason).toBe("LandNotOwned")
		end)
		it("refuses the plot edge", function()
			local _, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 63, 4), nil)
			expect(reason).toBe("OutOfBounds")
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", -1, 4), nil)
			expect(reason).toBe("OutOfBounds")
		end)
		it("refuses overlaps, but an item may move onto its own old cells", function()
			local layout = { place("box", 20, 4, 0, 7) }
			local _, reason =
				BuildGrid.check(PARAMS, CATALOG, context(layout), place("box", 21, 5, 0, 8), nil)
			expect(reason).toBe("Overlap")
			expect((BuildGrid.check(PARAMS, CATALOG, context(layout), place("box", 21, 5, 0, 7), 7))).toBe(
				true
			)
		end)
		it("keeps every counter's lane clear", function()
			local layout = { place("counter", 30, 20, 0, 1) } -- lane x 31..32, z 16..19
			local _, reason =
				BuildGrid.check(PARAMS, CATALOG, context(layout), place("box", 31, 17, 0, 2), nil)
			expect(reason).toBe("BlocksLane")
		end)
		it("refuses a counter whose own lane is blocked or off the land", function()
			local layout = { place("box", 31, 17, 0, 2) }
			local _, reason =
				BuildGrid.check(PARAMS, CATALOG, context(layout), place("counter", 30, 20, 0, 1), nil)
			expect(reason).toBe("BlocksLane")
			-- Front row of the start land: the lane would run onto the street.
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("counter", 30, 1, 0, 1), nil)
			expect(reason).toBe("OutOfBounds")
			-- Facing the left edge of the start land: the lane is on land for sale.
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("counter", 17, 10, 1, 1), nil)
			expect(reason).toBe("LandNotOwned")
		end)
		it("keeps the guest entrance clear", function()
			local reserved = {}
			BuildGrid.reserveAround(PARAMS, reserved, 20, 10, 1)
			local _, reason =
				BuildGrid.check(PARAMS, CATALOG, context(nil, reserved), place("box", 20, 10), nil)
			expect(reason).toBe("Overlap")
		end)
		it("lets furniture stand on carpet, but not carpet on carpet", function()
			local layout = { place("carpet", 20, 4, 0, 1) }
			expect((BuildGrid.check(PARAMS, CATALOG, context(layout), place("box", 20, 4, 0, 2), nil))).toBe(
				true
			)
			local _, reason =
				BuildGrid.check(PARAMS, CATALOG, context(layout), place("carpet", 21, 4, 0, 3), nil)
			expect(reason).toBe("Overlap")
			-- Carpet can go under a lane and next to the entrance.
			local counterLayout = { place("counter", 30, 20, 0, 1) }
			expect(
				(BuildGrid.check(PARAMS, CATALOG, context(counterLayout), place("carpet", 31, 17, 0, 2), nil))
			).toBe(true)
		end)
		it("refuses junk from a client", function()
			local _, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 20.5, 4), nil)
			expect(reason).toBe("Invalid")
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 20, 4, 5), nil)
			expect(reason).toBe("Invalid")
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("nope", 20, 4), nil)
			expect(reason).toBe("Invalid")
			_, reason = BuildGrid.check(PARAMS, CATALOG, context(), place("box", 0 / 0, 4), nil)
			expect(reason).toBe("Invalid")
		end)
	end)

	describe("lines and seats", function()
		it("runs the line straight out of the counter's front, spot 1 nearest", function()
			-- Rotation 2 counter, middle at cells (32, 22) = studs (0, -20); front faces +Z.
			-- Its 8-stud lane holds 2 spots: 2 + 2 and 2 + 2 + 3.5 studs out.
			local spots = BuildGrid.lineSpots(PARAMS, CATALOG.counter, place("counter", 30, 21, 2), 2, 3.5, 2)
			expect(spots).toEqual({ { x = 0, z = -16 }, { x = 0, z = -12.5 } })
		end)
		it("folds the line back beside the lane once the lane is full", function()
			local spots = BuildGrid.lineSpots(PARAMS, CATALOG.counter, place("counter", 30, 21, 2), 6, 3.5, 2)
			expect(spots).toEqual({
				{ x = 0, z = -16 },
				{ x = 0, z = -12.5 },
				{ x = -3.5, z = -12.5 }, -- fold 1 walks back toward the counter
				{ x = -3.5, z = -16 },
				{ x = -7, z = -16 }, -- fold 2 walks out again
				{ x = -7, z = -12.5 },
			})
		end)
		it("folds toward the outside of the plot, or inward at the plot's edge", function()
			-- The two counters where the starter had them before D-102 (rotation 2, lane of
			-- 10 cells = 6 spots): spot 7 is the first one beside the lane, on the outer
			-- side of each counter. The snack bar is 3 deep, so it starts a cell further
			-- back (z 4) for the same front, as the save update moves it.
			local booth = BuildCatalog.byId.ticket_booth
			local spots = BuildGrid.lineSpots(PARAMS, booth, place("ticket_booth", 23, 5, 2), 13, 3.5, 2)
			expect(spots[6]).toEqual({ x = -14, z = -31.75 })
			expect(spots[7]).toEqual({ x = -17.5, z = -31.75 })
			expect(spots[12]).toEqual({ x = -17.5, z = -48 })
			expect(spots[13]).toEqual({ x = -21, z = -48 })
			local snack = BuildCatalog.byId.snack_bar
			spots = BuildGrid.lineSpots(PARAMS, snack, place("snack_bar", 37, 4, 2), 7, 3.5, 2)
			expect(spots[7]).toEqual({ x = 17.5, z = -31.75 })
			-- Against the -X edge of the plot the line folds toward the middle instead.
			spots = BuildGrid.lineSpots(PARAMS, CATALOG.counter, place("counter", 0, 21, 2), 5, 3.5, 2)
			expect(spots[3]).toEqual({ x = -56.5, z = -12.5 })
		end)
		it("keeps the last guest of a fold 1.75 studs inside the lane", function()
			-- The booth's lane runs 20 studs out from its front edge (z -50 to -30). Six
			-- spots 3.5 apart would put the 6th at z -30.5, half a stud from the end,
			-- where an item built right past the lane touches that guest (PR #14 test).
			-- So within a fold they stand 3.25 apart; folds stay 3.5 apart.
			local booth = BuildCatalog.byId.ticket_booth
			local spots = BuildGrid.lineSpots(PARAMS, booth, place("ticket_booth", 23, 5, 2), 7, 3.5, 2)
			expect(spots[1]).toEqual({ x = -14, z = -48 })
			expect(spots[2]).toEqual({ x = -14, z = -44.75 })
			expect(spots[6].z).toBe(-30 - 1.75)
			expect(spots[7].x - spots[6].x).toBe(-3.5)
		end)
		it("stands folded rows a guest's width apart (settings.lineFold)", function()
			-- Guests in two rows stand side by side: 3.5 studs apart they overlapped
			-- at the booth (playtest 2026-12-24, finding 6). Along a row nothing moves.
			local booth = BuildCatalog.byId.ticket_booth
			local fold = BuildCatalog.settings.lineFold
			expect(fold >= 4).toBe(true)
			local spots =
				BuildGrid.lineSpots(PARAMS, booth, place("ticket_booth", 23, 5, 2), 24, 3.5, 2, fold)
			expect(spots[1]).toEqual({ x = -14, z = -48 })
			expect(spots[12]).toEqual({ x = -14 - fold, z = -48 }) -- the 12th guest, beside the 1st
			expect(spots[13]).toEqual({ x = -14 - 2 * fold, z = -48 })
			expect(spots[24]).toEqual({ x = -14 - 3 * fold, z = -48 })
			expect(spots[7].z).toBe(spots[6].z)
			-- Without it, the rows stand `spacing` apart as before.
			local close = BuildGrid.lineSpots(PARAMS, booth, place("ticket_booth", 23, 5, 2), 12, 3.5, 2)
			expect(close[12]).toEqual({ x = -17.5, z = -48 })
		end)
		it("folds inward with the wider rows when the outside has no room", function()
			-- At the -X edge of the plot; this counter's lane holds 2 a row.
			local spots =
				BuildGrid.lineSpots(PARAMS, CATALOG.counter, place("counter", 0, 21, 2), 6, 3.5, 2, 4)
			expect(spots[1].x).toBe(-60)
			expect(spots[3].x).toBe(-56)
			expect(spots[6].x).toBe(-52)
		end)
		it("gives no line to items without a lane", function()
			expect(#BuildGrid.lineSpots(PARAMS, CATALOG.box, place("box", 20, 4), 3, 3.5, 2)).toBe(0)
		end)
		it("turns seats with their row", function()
			local seats = BuildGrid.seatSpots(PARAMS, CATALOG.row, place("row", 30, 21, 2))
			-- Middle at studs (0, -20); rotation 2 mirrors x.
			expect(seats).toEqual({ { x = 2, z = -20, rotation = 2 }, { x = -2, z = -20, rotation = 2 } })
		end)
	end)

	describe("line room", function()
		local booth = BuildCatalog.byId.ticket_booth

		local function starterContext(extra: { BuildGrid.Placement }?): BuildGrid.Context
			local layout = (BuildGrid.fromStarter(BuildCatalog.starter, 1))
			for _, placement in extra or {} do
				table.insert(layout, placement)
			end
			return {
				owned = START_TILES,
				occupancy = BuildGrid.occupancy(PARAMS, BuildCatalog.byId, layout),
				reserved = greyboxReserved(),
			}
		end

		-- The starter's own counter: its place in the layout and in the lobby.
		local function starterCounter(itemId: string): BuildGrid.Placement
			for _, placement in (BuildGrid.fromStarter(BuildCatalog.starter, 1)) do
				if placement.itemId == itemId then
					return placement
				end
			end
			error(`the starter cinema has no {itemId}`)
		end

		it("counts every spot when the lobby in front of the booth is empty", function()
			local counter = starterCounter("ticket_booth")
			local spots = BuildGrid.lineSpots(PARAMS, booth, counter, 24, 3.5, 2)
			expect(BuildGrid.lineRoom(PARAMS, starterContext(), spots, counter.placedId)).toBe(24)
		end)
		it("gives the starter snack bar a full line too (settings.lineSpots spots)", function()
			local snack = BuildCatalog.byId.snack_bar
			local counter = starterCounter("snack_bar")
			local count = BuildCatalog.settings.lineSpots
			local spots = BuildGrid.lineSpots(PARAMS, snack, counter, count, 3.5, 2)
			expect(#spots).toBe(count)
			expect(BuildGrid.lineRoom(PARAMS, starterContext(), spots, counter.placedId)).toBe(count)
		end)
		it("stops at the first spot under an item, but never inside the lane", function()
			-- A plant on spot 7, just beside the booth's lane.
			local counter = starterCounter("ticket_booth")
			local spots = BuildGrid.lineSpots(PARAMS, booth, counter, 24, 3.5, 2)
			local x, z = BuildGrid.cellAt(PARAMS, spots[7].x, spots[7].z)
			local context = starterContext({ place("plant", x, z, 0, 500) })
			expect(BuildGrid.lineRoom(PARAMS, context, spots, counter.placedId)).toBe(6)
		end)
		it("stops where the land you own ends", function()
			-- A counter at the left edge of the start land: its line folds outward, and the
			-- second fold (spots 5 and 6, at x -35) is on the land for sale.
			local spots =
				BuildGrid.lineSpots(PARAMS, CATALOG.counter, place("counter", 16, 10, 2, 1), 6, 3.5, 2)
			expect(spots[5]).toEqual({ x = -35, z = -38 })
			local context: BuildGrid.Context =
				{ owned = START_TILES, occupancy = BuildGrid.emptyOccupancy(), reserved = {} }
			expect(BuildGrid.lineRoom(PARAMS, context, spots, 1)).toBe(4)
		end)
	end)

	describe("limits and prices", function()
		local tiles = 4

		it("prices the next screen from its ladder, and has no price past the last", function()
			expect(BuildGrid.priceFor(CATALOG.screen, 0)).toBe(0)
			expect(BuildGrid.priceFor(CATALOG.screen, 1)).toBe(500)
			expect(BuildGrid.priceFor(CATALOG.screen, 2)).toBe(900)
			expect(BuildGrid.priceFor(CATALOG.screen, 3)).toBeNil()
			expect(BuildGrid.priceFor(CATALOG.box, 40)).toBe(10)
		end)
		it("asks for more land before the next screen", function()
			local layout = { place("screen", 20, 10, 0, 1) }
			local ok, reason = BuildGrid.canAdd(CATALOG, layout, "screen", tiles, 100)
			expect(ok).toBe(false)
			expect(reason).toBe("NeedsMoreLand")
			expect((BuildGrid.canAdd(CATALOG, layout, "screen", 6, 100))).toBe(true)
		end)
		it("stops at an item's own cap and at the cinema's cap", function()
			local layout = { place("counter", 30, 20, 0, 1) }
			local _, reason = BuildGrid.canAdd(CATALOG, layout, "counter", tiles, 100)
			expect(reason).toBe("LimitReached")
			_, reason = BuildGrid.canAdd(CATALOG, layout, "box", tiles, 1)
			expect(reason).toBe("LimitReached")
			_, reason = BuildGrid.canAdd(CATALOG, layout, "nope", tiles, 100)
			expect(reason).toBe("Invalid")
		end)
		it("allows seats only while the screens have room for them", function()
			-- One screen shows to 4 seats: two rows of 2 fit, a third does not.
			local layout = { place("screen", 20, 10, 0, 1), place("row", 20, 4, 0, 2) }
			expect((BuildGrid.canAdd(CATALOG, layout, "row", tiles, 100))).toBe(true)
			table.insert(layout, place("row", 26, 4, 0, 3))
			local _, reason = BuildGrid.canAdd(CATALOG, layout, "row", tiles, 100)
			expect(reason).toBe("LimitReached")
			expect((BuildGrid.canAdd(CATALOG, layout, "box", tiles, 100))).toBe(true)
		end)
		it("counts seats that bring guests: seats, up to what the screens show to", function()
			local layout = { place("row", 20, 4, 0, 2), place("row", 26, 4, 0, 3), place("row", 32, 4, 0, 4) }
			expect(BuildGrid.seatCount(CATALOG, layout)).toBe(6)
			expect(BuildGrid.guestSeats(CATALOG, layout)).toBe(0) -- no screen, no film
			table.insert(layout, place("screen", 20, 10, 0, 1))
			expect(BuildGrid.audience(CATALOG, layout)).toBe(4)
			expect(BuildGrid.guestSeats(CATALOG, layout)).toBe(4)
		end)
	end)

	describe("sanitize", function()
		it("keeps a valid saved layout as it was", function()
			local saved = { place("box", 20, 4, 0, 3), place("long", 24, 4, 1, 9) }
			local clean, nextId = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
			expect(clean).toEqual(saved)
			expect(nextId).toBe(10)
		end)
		it("drops junk, unknown items, overlaps and items over their limit", function()
			local saved: { any } = {
				place("box", 20, 4, 0, 1),
				"junk",
				{ itemId = "box", x = "20", z = 4, rotation = 0, placedId = 2 },
				place("ghost", 30, 4, 0, 3),
				place("box", 21, 5, 0, 4), -- overlaps the first box
				place("counter", 30, 20, 0, 5),
				place("counter", 40, 20, 0, 6), -- only 1 allowed
			}
			local clean = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
			expect(#clean).toBe(2)
			expect(clean[1].placedId).toBe(1)
			expect(clean[2].placedId).toBe(5)
		end)
		it("gives fresh ids to entries with missing or repeated ids", function()
			local saved: { any } = {
				{ itemId = "box", x = 20, z = 4, rotation = 0, placedId = 4 },
				{ itemId = "box", x = 24, z = 4, rotation = 0, placedId = 4 },
				{ itemId = "box", x = 28, z = 4, rotation = 0 },
			}
			local clean, nextId = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
			expect(clean[1].placedId).toBe(4)
			expect(clean[2].placedId).toBe(5)
			expect(clean[3].placedId).toBe(6)
			expect(nextId).toBe(7)
		end)
		it("stops at the item cap", function()
			local saved = { place("box", 20, 4, 0, 1), place("box", 24, 4, 0, 2), place("box", 28, 4, 0, 3) }
			expect(#BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 2)).toBe(2)
		end)
		it("returns an empty layout for a save with no layout", function()
			local clean, nextId = BuildGrid.sanitize(PARAMS, CATALOG, nil, START_TILES, {}, 100)
			expect(#clean).toBe(0)
			expect(nextId).toBe(1)
		end)
		-- An update made a counter deeper (D-102): it finds room, and nothing the
		-- player built goes for it. In these the counter was 2 deep (z 20, 21,
		-- its front at z 20) and is 3 deep now.
		describe("a counter that got deeper (D-102)", function()
			local deeper = table.clone(CATALOG)
			deeper.counter = table.clone(CATALOG.counter)
			deeper.counter.depth = 3

			local function load(saved: { any }, owned: { [string]: boolean }?)
				return BuildGrid.sanitize(PARAMS, deeper, saved, owned or START_TILES, {}, 100)
			end

			it("stays where it is with room behind it", function()
				local saved = { place("box", 20, 4, 0, 3), place("counter", 30, 20, 0, 5) }
				local clean, _, dropped, moved = load(saved)
				expect(clean).toEqual(saved)
				expect(#dropped).toBe(0)
				expect(moved).toBe(0)
			end)
			it("steps forward when something stands right behind it", function()
				local behind = place("box", 30, 22, 0, 6)
				local clean, _, dropped, moved =
					load({ place("counter", 30, 20, 0, 5), behind, place("box", 40, 4, 0, 7) })
				-- In the save's own order, everything else as it was.
				expect(clean).toEqual({ place("counter", 30, 19, 0, 5), behind, place("box", 40, 4, 0, 7) })
				expect(#dropped).toBe(0)
				expect(moved).toBe(1)
			end)
			it("steps aside when its line would then stand on something", function()
				-- A box past the end of its lane (8 studs = 4 cells: z 16 to 19) too.
				local behind, ahead = place("box", 30, 22, 0, 6), place("box", 31, 14, 0, 7)
				local clean, _, dropped, moved = load({ place("counter", 30, 20, 0, 5), behind, ahead })
				expect(#clean).toBe(3)
				expect(#dropped).toBe(0)
				expect(moved).toBe(1)
				expect(clean[1].z).toBe(20)
				expect(clean[1].rotation).toBe(0)
				expect(math.abs(clean[1].x - 30) <= 4).toBe(true)
			end)
			it("comes back inside at the edge of the plot", function()
				-- Turned round at the street edge, its back outside: the save update
				-- puts it a cell further back, off the plot.
				local clean, _, dropped, moved = load({ place("counter", 30, -1, 2, 5) })
				expect(clean).toEqual({ place("counter", 30, 0, 2, 5) })
				expect(#dropped).toBe(0)
				expect(moved).toBe(1)
			end)
			it("comes back onto the player's land at the edge of it", function()
				-- The start land ends at z 32, and the counter's back was on z 31.
				local clean, _, dropped, moved = load({ place("counter", 30, 30, 0, 5) })
				expect(clean).toEqual({ place("counter", 30, 29, 0, 5) })
				expect(#dropped).toBe(0)
				expect(moved).toBe(1)
			end)
			it("turns to fit when it can't as it stood", function()
				-- One free strip along the street: 4 deep, from side to side.
				local saved: { any } = { place("counter", 20, 1, 1, 1) }
				for z = 6, 30, 2 do
					for x = 16, 46, 2 do
						table.insert(saved, place("box", x, z, 0, #saved + 1))
					end
				end
				local clean, _, dropped = BuildGrid.sanitize(PARAMS, deeper, saved, START_TILES, {}, 1000)
				expect(#dropped).toBe(0)
				expect(#clean).toBe(#saved)
			end)
			it("stays, its back in what is behind it, in a cinema with no room at all", function()
				local saved: { any } = { place("counter", 30, 20, 0, 1) }
				for z = 0, 30, 2 do
					for x = 16, 46, 2 do
						local inCounter = x >= 30 and x < 34 and z == 20
						local inLane = x >= 30 and x < 34 and z >= 16 and z < 20
						if not inCounter and not inLane then
							table.insert(saved, place("box", x, z, 0, #saved + 1))
						end
					end
				end
				local clean, _, dropped, moved =
					BuildGrid.sanitize(PARAMS, deeper, saved, START_TILES, {}, 1000)
				expect(clean).toEqual(saved)
				expect(#dropped).toBe(0)
				expect(moved).toBe(0)
			end)
			it("comes in past the item cap: a cinema needs it", function()
				local saved =
					{ place("box", 20, 4, 0, 1), place("box", 24, 4, 0, 2), place("counter", 30, 20, 0, 3) }
				local clean = BuildGrid.sanitize(PARAMS, deeper, saved, START_TILES, {}, 2)
				expect(clean).toEqual(saved)
			end)
			it("is dropped when its place is junk", function()
				local saved: { any } =
					{ { itemId = "counter", x = "30", z = 20, rotation = 0, placedId = 1 } }
				local clean, _, dropped = load(saved)
				expect(#clean).toBe(0)
				expect(#dropped).toBe(1)
			end)
		end)
		it("keeps the paint of items that take paint, cleaned (D-030)", function()
			local palette = { colors = BuildCatalog.colorById, finishes = BuildCatalog.finishById }
			local function clean(color: unknown, finish: unknown): (string?, string?)
				local paint = BuildPaint.clean(palette, color, finish)
				return paint.color, paint.finish
			end
			local saved: { any } = {
				{
					placedId = 1,
					itemId = "box",
					x = 20,
					z = 4,
					rotation = 0,
					color = "blue",
					finish = "brick",
				},
				{ placedId = 2, itemId = "box", x = 24, z = 4, rotation = 0, color = "neon", finish = 5 },
				{ placedId = 3, itemId = "long", x = 28, z = 4, rotation = 0, color = "blue" }, -- takes no paint
			}
			local layout = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100, clean)
			expect(#layout).toBe(3)
			expect(layout[1]).toEqual({
				placedId = 1,
				itemId = "box",
				x = 20,
				z = 4,
				rotation = 0,
				color = "blue",
				finish = "brick",
			})
			expect(layout[2].color).toBeNil()
			expect(layout[2].finish).toBeNil()
			expect(layout[3].color).toBeNil()
			-- Without a cleaner every item gets its own look back.
			local plain = BuildGrid.sanitize(PARAMS, CATALOG, saved, START_TILES, {}, 100)
			expect(plain[1].color).toBeNil()
		end)
	end)

	describe("required items", function()
		it("puts a missing counter back on its starter spot", function()
			local starter = { { itemId = "counter", x = 30, z = 20, rotation = 0 } }
			local layout, nextId = BuildGrid.ensureRequired(
				PARAMS,
				CATALOG,
				{},
				{ "counter" },
				starter,
				START_TILES,
				{},
				7
			)
			expect(layout).toEqual({ place("counter", 30, 20, 0, 7) })
			expect(nextId).toBe(8)
		end)
		it("finds another free spot when the starter spot is taken", function()
			local starter = { { itemId = "counter", x = 30, z = 20, rotation = 0 } }
			local blocked = { place("box", 30, 20, 0, 1) }
			local layout = BuildGrid.ensureRequired(
				PARAMS,
				CATALOG,
				blocked,
				{ "counter" },
				starter,
				START_TILES,
				{},
				2
			)
			expect(#layout).toBe(2)
			local counter = layout[2]
			local others = { blocked[1] }
			local ctx: BuildGrid.Context = {
				owned = START_TILES,
				occupancy = BuildGrid.occupancy(PARAMS, CATALOG, others),
				reserved = {},
			}
			expect((BuildGrid.check(PARAMS, CATALOG, ctx, counter, nil))).toBe(true)
		end)
		-- Studio test of showtimes option A, finding 3: a 2nd screen could not be sold.
		it("sells anything but the last of an item every cinema keeps (D-027)", function()
			local layout =
				{ place("counter", 30, 20, 0, 1), place("screen", 30, 10, 0, 2), place("box", 20, 20, 0, 3) }
			local ok, reason = BuildGrid.canSell(CATALOG, layout, "counter")
			expect(ok).toBe(false)
			expect(reason).toBe("NotSellable")
			ok, reason = BuildGrid.canSell(CATALOG, layout, "screen")
			expect(ok).toBe(false) -- the last screen
			expect(reason).toBe("NotSellable")
			expect((BuildGrid.canSell(CATALOG, layout, "box"))).toBe(true)
			table.insert(layout, place("screen", 30, 30, 0, 4))
			expect((BuildGrid.canSell(CATALOG, layout, "screen"))).toBe(true) -- one of 2 screens can go
			ok, reason = BuildGrid.canSell(CATALOG, layout, "nope")
			expect(ok).toBe(false)
			expect(reason).toBe("Invalid")
		end)
		it("counts the seats a sold screen would leave with no film", function()
			-- Test screens show to 4 seats; a row has 2.
			local layout =
				{ place("screen", 30, 10, 0, 1), place("row", 0, 0, 0, 2), place("row", 0, 4, 0, 3) }
			expect(BuildGrid.seatsWithoutFilmIfSold(CATALOG, layout, "screen")).toBe(4) -- the only screen
			table.insert(layout, place("screen", 30, 30, 0, 4))
			expect(BuildGrid.seatsWithoutFilmIfSold(CATALOG, layout, "screen")).toBe(0) -- the other shows to 4
			table.insert(layout, place("row", 0, 8, 0, 5))
			expect(BuildGrid.seatsWithoutFilmIfSold(CATALOG, layout, "screen")).toBe(2) -- 6 seats, room for 4
			expect(BuildGrid.seatsWithoutFilmIfSold(CATALOG, layout, "row")).toBe(0) -- not a screen
		end)
		it("leaves a layout that already has the counter alone", function()
			local layout = { place("counter", 30, 20, 0, 1) }
			local result, nextId = BuildGrid.ensureRequired(
				PARAMS,
				CATALOG,
				layout,
				{ "counter" },
				{},
				START_TILES,
				{},
				2
			)
			expect(#result).toBe(1)
			expect(nextId).toBe(2)
		end)
	end)

	describe("the real catalog", function()
		it("keeps the owner spawn clear; guests come in wherever the way in is (D-049)", function()
			expect(BuildCatalog.settings.clearMarkers).toEqual({ "OwnerSpawn" })
			expect(BuildCatalog.settings.keepClear >= 1).toBe(true)
		end)
		it("has unique ids, known categories and sane sizes", function()
			local seen = {}
			local categories = {}
			for _, name in BuildCatalog.categories do
				categories[name] = true
			end
			for _, def in BuildCatalog.items do
				expect(seen[def.id]).toBeNil()
				seen[def.id] = true
				expect(categories[def.category]).toBe(true)
				expect(def.price >= 0).toBe(true)
				expect(def.width >= 1 and def.width % 1 == 0).toBe(true)
				expect(def.depth >= 1 and def.depth % 1 == 0).toBe(true)
				expect(BuildCatalog.byId[def.id]).toBe(def)
			end
		end)
		it("makes counters required, unsellable, one each, with a line", function()
			local kinds: { [string]: boolean } = {}
			for _, def in BuildCatalog.items do
				-- Only an item a cinema keeps exactly one of can never be sold.
				expect(def.sellable).toBe(not (def.required and def.maxCount == 1))
				if def.counterTag then
					expect(def.required).toBe(true)
					expect(def.maxCount).toBe(1)
					expect(def.lane ~= nil).toBe(true)
					expect(def.styleOf ~= nil).toBe(true) -- every counter comes in styles (D-043)
					kinds[def.styleOf :: string] = true
				end
			end
			expect(kinds).toEqual({ ticket_booth = true, snack_bar = true }) -- 2 counters (D-027)
		end)
		it("gives every style its base's size and rules, and a look of its own (D-043)", function()
			local styles = 0
			for _, def in BuildCatalog.items do
				local baseId = def.styleOf
				if baseId == nil then
					continue
				end
				local base = BuildCatalog.byId[baseId]
				expect(base ~= nil).toBe(true)
				expect(base.styleOf).toBe(base.id) -- the plain one names itself
				for _, field in
					{
						"category",
						"group",
						"width",
						"depth",
						"maxCount",
						"required",
						"sellable",
						"floor",
						"counterTag",
						"walkway",
						"audience",
						"stairs",
						"toCeiling",
					}
				do
					expect((def :: any)[field]).toEqual((base :: any)[field])
				end
				expect(def.lane).toEqual(base.lane)
				expect(def.seats).toEqual(base.seats)
				expect(def.landNeeded).toEqual(base.landNeeded)
				-- A style may take paint where its base takes none (the
				-- Curtain Screen's drapes), never the other way round.
				expect(def.paintable or not base.paintable).toBe(true)
				if def.id ~= base.id then
					styles += 1
					expect(def.price > base.price).toBe(true) -- a style costs more than the plain one
				end
				-- A ladder (the screen's) stays a ladder, the same amount
				-- dearer at every step: a swap costs that at any step.
				local basePrices, prices = base.prices, def.prices
				if basePrices == nil then
					expect(prices).toBeNil()
				else
					assert(prices, `{def.id} lost its base's price ladder`)
					expect(#prices).toBe(#basePrices)
					for index, price in prices do
						expect(price - basePrices[index]).toBe(def.price - base.price)
					end
				end
			end
			-- Wave 1: 2 ticket booths, 2 snack bars; wave 2: 2 + 1 more, a screen and a projector (docs/21).
			expect(styles).toBe(9)
		end)
		it("lists each tab's groups (its chips) in catalog order, every item in one", function()
			for _, def in BuildCatalog.items do
				expect(#def.group > 0 and #def.group <= 10).toBe(true) -- fits a chip
				expect(table.find(BuildCatalog.groups[def.category], def.group) ~= nil).toBe(true)
			end
			for _, category in BuildCatalog.categories do
				expect(#BuildCatalog.groups[category] >= 1).toBe(true)
			end
			expect(BuildCatalog.groups.Seating).toEqual({ "Rows", "Comfy", "Fun" })
			-- A group's items sit together, so ALL shows them group by group.
			local last: { [string]: string } = {}
			local done: { [string]: boolean } = {}
			for _, def in BuildCatalog.items do
				local previous = last[def.category]
				if previous ~= def.group then
					expect(done[`{def.category}/{def.group}`]).toBeNil()
					if previous then
						done[`{def.category}/{previous}`] = true
					end
					last[def.category] = def.group
				end
			end
		end)
		it("sells screens on the economy plan's ladder (D-022)", function()
			local screen = BuildCatalog.byId.screen
			expect(screen.required).toBe(true) -- the last one is moved, never sold
			expect(screen.sellable).toBe(true) -- the others can be sold
			expect(screen.maxCount).toBe(4)
			expect(screen.audience).toBe(24)
			expect(screen.prices).toEqual({ 0, 2500, 12000, 40000 })
			expect(screen.landNeeded).toEqual({ 4, 6, 10, 14 })
			expect(BuildCatalog.byId.seat.price).toBe(50)
			expect(BuildCatalog.byId.seat_row.price).toBe(50 * #(BuildCatalog.byId.seat_row.seats or {}))
		end)
		it("centres every lane on its counter (same odd/even width)", function()
			for _, def in BuildCatalog.items do
				local lane = def.lane
				if lane then
					expect(lane.width % 2 == def.width % 2).toBe(true)
				end
			end
		end)
		it("keeps every seat inside its item", function()
			local cell = BuildCatalog.settings.cellSize
			for _, def in BuildCatalog.items do
				for _, seat in def.seats or {} do
					expect(math.abs(seat.x) <= def.width * cell / 2).toBe(true)
					expect(math.abs(seat.z) <= def.depth * cell / 2).toBe(true)
				end
			end
		end)
		it(
			"has 105: D-030's 35, D-033 and the stairs, waves 1 and 2 (D-043), the awards (D-093), the Grand Entrance (D-102)",
			function()
				local perTab: { [string]: number } = {}
				for _, def in BuildCatalog.items do
					perTab[def.category] = (perTab[def.category] or 0) + 1
				end
				expect(#BuildCatalog.items).toBe(105)
				expect(perTab).toEqual({
					Counters = 9,
					Seating = 18,
					Screens = 5,
					Walls = 25,
					Floors = 14,
					Lights = 8,
					Decor = 26,
				})
				expect(BuildCatalog.categories).toEqual({
					"Counters",
					"Seating",
					"Screens",
					"Walls",
					"Floors",
					"Lights",
					"Decor",
				})
			end
		)
		it("has nine awards: free, one of each, small enough for any corner, with words (D-093)", function()
			local count = 0
			for _, def in BuildCatalog.items do
				if def.award then
					count += 1
					expect(def.price).toBe(0)
					expect(def.maxCount).toBe(1)
					expect(def.group).toBe("Awards")
					expect(def.width).toBe(2)
					expect(def.depth).toBe(2)
					expect(def.styleOf).toBeNil()
					expect(#(def.plaque or "") > 0).toBe(true)
					expect(#(def.wonFor or "") > 0 and #(def.wonFor or "") <= 30).toBe(true)
				else
					expect(def.plaque).toBeNil()
					expect(def.wonFor).toBeNil()
				end
			end
			expect(count).toBe(9)
		end)
		it("prices every seat at $50 a seat, whatever it looks like (D-022, D-030)", function()
			for _, def in BuildCatalog.items do
				local seats = def.seats
				if seats then
					expect(def.price).toBe(50 * #seats)
				end
			end
		end)
		it("leaves room behind every seat for its guest to walk up to (2.5 studs, off the item)", function()
			local cell = BuildCatalog.settings.cellSize
			for _, def in BuildCatalog.items do
				for _, seat in def.seats or {} do
					expect(seat.z + 2.5 > def.depth * cell / 2).toBe(true)
				end
			end
		end)
		it("keeps every doorway's opening centred and at least 6 studs wide", function()
			local cell = BuildCatalog.settings.cellSize
			for _, def in BuildCatalog.items do
				local walkway = def.walkway
				if walkway then
					expect(walkway % 2 == def.width % 2).toBe(true)
					expect(walkway < def.width).toBe(true)
					expect(def.width * cell - 2 >= 6).toBe(true) -- 1-stud posts at the ends (BuildItems)
				end
			end
		end)
		it("keeps floors cheap per square, and big tiles can floor the plot", function()
			-- A big tile and its small one cost the same per square (BuildDrag.spec).
			local biggest = 0
			for _, def in BuildCatalog.items do
				if def.floor then
					local perCell = def.price / (def.width * def.depth)
					expect(perCell >= 1 and perCell <= 4).toBe(true)
					biggest = math.max(biggest, def.width * def.depth)
				end
			end
			expect(PARAMS.cols * PARAMS.rows / biggest <= BuildCatalog.settings.maxItems).toBe(true)
		end)
		it("lets every item but the screen take paint (D-030)", function()
			for _, def in BuildCatalog.items do
				expect(def.paintable).toBe(def.id ~= "screen")
			end
		end)
		it("keeps names short enough for a card (14 letters; longer ones shrink to 11 px)", function()
			for _, def in BuildCatalog.items do
				expect(#def.name <= 14).toBe(true)
			end
		end)
		it("lists every reason code the rules can return", function()
			for _, code in
				{
					"Invalid",
					"OutOfBounds",
					"LandNotOwned",
					"Overlap",
					"BlocksLane",
					"LimitReached",
					"NeedsMoreLand",
				}
			do
				expect(BuildCatalog.Reasons[code]).toBe(code)
			end
		end)
	end)

	describe("the starter cinema", function()
		local function starterLayout(): { BuildGrid.Placement }
			return (BuildGrid.fromStarter(BuildCatalog.starter, 1))
		end

		it("fits the start land, item by item, with the owner's spawn clear", function()
			-- What Build keeps clear (settings.clearMarkers): the spawn. Guests walk
			-- in at the open front (Build.doors, StarterCinema.spec.luau).
			local reserved = {}
			local cx, cz = BuildGrid.cellAt(PARAMS, 0, -58)
			BuildGrid.reserveAround(PARAMS, reserved, cx, cz, BuildCatalog.settings.keepClear)
			local occupancy = BuildGrid.emptyOccupancy()
			for _, placement in starterLayout() do
				local ctx: BuildGrid.Context =
					{ owned = START_TILES, occupancy = occupancy, reserved = reserved }
				local ok, reason = BuildGrid.check(PARAMS, BuildCatalog.byId, ctx, placement, nil)
				if not ok then
					error(`{placement.itemId} at {placement.x},{placement.z}: {reason}`)
				end
				BuildGrid.occupy(PARAMS, BuildCatalog.byId, occupancy, placement)
			end
		end)
		it("survives sanitize unchanged: its paint, heights and gifts kept (D-056)", function()
			local layout = starterLayout()
			local palette = { colors = BuildCatalog.colorById, finishes = BuildCatalog.finishById }
			local function cleanPaint(color: unknown, finish: unknown): (string?, string?)
				local paint = BuildPaint.clean(palette, color, finish)
				return paint.color, paint.finish
			end
			local reserved = {}
			local cx, cz = BuildGrid.cellAt(PARAMS, 0, -58)
			BuildGrid.reserveAround(PARAMS, reserved, cx, cz, BuildCatalog.settings.keepClear)
			local clean =
				BuildGrid.sanitize(PARAMS, BuildCatalog.byId, layout, START_TILES, reserved, 200, cleanPaint)
			expect(clean).toEqual(layout)
		end)
		it("has one ticket booth, one snack bar, a screen and 12 seats (D-022)", function()
			local layout = starterLayout()
			expect(BuildGrid.count(layout, "ticket_booth")).toBe(1)
			expect(BuildGrid.count(layout, "snack_bar")).toBe(1)
			expect(BuildGrid.count(layout, "screen")).toBe(1)
			local seats = 0
			for _, placement in layout do
				seats += #BuildGrid.seatSpots(PARAMS, BuildCatalog.byId[placement.itemId], placement)
			end
			expect(seats).toBe(12)
			expect(BuildGrid.guestSeats(BuildCatalog.byId, layout)).toBe(12)
		end)
		it(
			"leaves room to grow: 12 more seats fit the first screen, the second needs 2 more tiles",
			function()
				local layout = starterLayout()
				expect((BuildGrid.canAdd(BuildCatalog.byId, layout, "seat_row", 4, 200))).toBe(true)
				local _, reason = BuildGrid.canAdd(BuildCatalog.byId, layout, "screen", 4, 200)
				expect(reason).toBe("NeedsMoreLand")
				expect(BuildGrid.priceFor(BuildCatalog.byId.screen, 1)).toBe(2500)
			end
		)
		it("faces both counters to the street, their lines through the lobby to the front (D-102)", function()
			local layout = starterLayout()
			local settings = BuildCatalog.settings
			local function first(index: number, itemId: string, middle: number)
				local counter = layout[index]
				expect(counter.itemId).toBe(itemId)
				expect(counter.rotation).toBe(0) -- the front to the street
				local def = BuildCatalog.byId[itemId]
				local x, z = BuildGrid.centreStuds(PARAMS, def, counter)
				expect(x).toBe(middle)
				-- Both fronts on one line, 22 studs in from the street.
				expect(z - def.depth * settings.cellSize / 2).toBe(-42)
				-- 3.25 studs apart within a fold (the last one stays inside the lane).
				local spots = BuildGrid.lineSpots(PARAMS, def, counter, 6, 3.5, 2)
				expect(spots[1]).toEqual({ x = middle, z = -44 })
				expect(spots[2]).toEqual({ x = middle, z = -47.25 })
				expect(spots[6]).toEqual({ x = middle, z = -60.25 }) -- just inside the door
			end
			first(1, "ticket_booth", -14)
			first(2, "snack_bar", 14)
		end)
	end)
end
