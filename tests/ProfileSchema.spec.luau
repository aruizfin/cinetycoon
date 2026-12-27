--!strict
local TestKit = require("./TestKit")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local BuildCatalog = require("../src/shared/BuildCatalog")
local GoalChain = require("../src/shared/Logic/GoalChain")

-- Every film when films became something you win (save v18, D-083): a save
-- from before keeps them all.
local FILMS_V18 = {
	"Popcorn Planet 3",
	"Captain Shush",
	"The Popcorn Heist",
	"Rex Can't Reach",
	"Night of the Sticky Floor",
	"One Adult, Please",
	"The Last Usher",
	"Don't Feed the Shark",
	"Ciak Ciak in Space",
	"The Butter Did It",
	"Love in Row F",
	"Rescue Me Later",
	"Revenge of the Nachos",
	"Granny's Grand Prix",
}

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("new", function()
		it("starts at the current version with no cash", function()
			local profile = ProfileSchema.new()
			expect(profile.version).toBe(ProfileSchema.CURRENT_VERSION)
			expect(profile.cash).toBe(0)
		end)
		it("returns a fresh table every time (no shared state between players)", function()
			local a = ProfileSchema.new()
			local b = ProfileSchema.new()
			a.upgrades.TicketBooth = 3
			expect(b.upgrades.TicketBooth).toBeNil()
		end)
	end)

	describe("migrate", function()
		it("accepts a current-version save unchanged", function()
			local ok, result = ProfileSchema.migrate(ProfileSchema.new())
			expect(ok).toBe(true)
			expect(result).toEqual(ProfileSchema.new())
		end)
		it("rejects garbage", function()
			expect((ProfileSchema.migrate("hello"))).toBe(false)
			expect((ProfileSchema.migrate({ cash = 5 }))).toBe(false)
		end)
		it("refuses saves from a newer version (old server during an update)", function()
			local ok = ProfileSchema.migrate({ version = ProfileSchema.CURRENT_VERSION + 1 })
			expect(ok).toBe(false)
		end)
		it("runs migrations in order", function()
			local migrations = {
				[1] = function(data: any)
					data.settings = { music = true }
					return data
				end,
				[2] = function(data: any)
					data.cash *= 2
					return data
				end,
			}
			local ok, result = ProfileSchema.migrateWith({ version = 1, cash = 10 }, migrations, 3)
			expect(ok).toBe(true)
			expect(result).toEqual({ version = 3, cash = 20, settings = { music = true } })
		end)
		it(
			"v1 -> v22 gives old players no purchased land, no floors, an empty layout and default settings",
			function()
				local v1 = {
					version = 1,
					cash = 250,
					upgrades = { TicketBooth = 2 },
					stats = { ticketsSold = 10, snacksSold = 4 },
				}
				local ok, result = ProfileSchema.migrate(v1)
				expect(ok).toBe(true)
				expect(result).toEqual({
					version = 23,
					cash = 250,
					upgrades = { TicketBooth = 2 },
					land = {},
					floors = {},
					floorAreas = {},
					layout = {},
					nextPlacedId = 1,
					stats = { ticketsSold = 10, snacksSold = 4 },
					settings = {},
					goals = {},
					goalsCatchUp = true,
					films = FILMS_V18,
					photos = {},
				})
			end
		)
		it("v2 -> v22 keeps bought land and adds an empty layout", function()
			local v2 = {
				version = 2,
				cash = 346,
				upgrades = {},
				land = { "1,1", "4,2" },
				stats = { ticketsSold = 1, snacksSold = 0 },
			}
			local ok, result = ProfileSchema.migrate(v2)
			expect(ok).toBe(true)
			expect(result).toEqual({
				version = 23,
				cash = 346,
				upgrades = {},
				land = { "1,1", "4,2" },
				floors = {},
				floorAreas = {},
				layout = {},
				nextPlacedId = 1,
				stats = { ticketsSold = 1, snacksSold = 0 },
				settings = {},
				goals = {},
				goalsCatchUp = true,
				films = FILMS_V18,
				photos = {},
			})
		end)
		it("v2 -> v3 refunds the Bigger Lobby at what each level cost and removes it", function()
			local v2 = {
				version = 2,
				cash = 100,
				upgrades = { TicketBooth = 3, Lobby = 3 },
				land = {},
				stats = { ticketsSold = 0, snacksSold = 0 },
			}
			local ok, result = ProfileSchema.migrate(v2)
			expect(ok).toBe(true)
			local profile = result :: ProfileSchema.Profile
			expect(profile.cash).toBe(100 + 120 + 216 + 389)
			expect(profile.upgrades).toEqual({ TicketBooth = 3 })
		end)
		it("v2 -> v3 refunds a maxed lobby (5 levels, $2,685) and caps junk levels at the max", function()
			local _, maxed =
				ProfileSchema.migrate({ version = 2, cash = 0, upgrades = { Lobby = 5 }, land = {} })
			expect((maxed :: ProfileSchema.Profile).cash).toBe(120 + 216 + 389 + 700 + 1260)
			local _, junk =
				ProfileSchema.migrate({ version = 2, cash = 0, upgrades = { Lobby = 99 }, land = {} })
			expect((junk :: ProfileSchema.Profile).cash).toBe(2685)
		end)
		it("v2 -> v3 drops a broken lobby level without paying anything", function()
			local _, result =
				ProfileSchema.migrate({ version = 2, cash = 7, upgrades = { Lobby = "lots" }, land = {} })
			local profile = result :: ProfileSchema.Profile
			expect(profile.cash).toBe(7)
			expect(profile.upgrades).toEqual({})
		end)
		it(
			"v3 -> v4 turns Red and Blue Carpet into one Carpet, the blue one painted Royal Blue (D-030)",
			function()
				local v3 = {
					version = 3,
					cash = 50,
					upgrades = {},
					land = {},
					layout = {
						{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
						{ placedId = 7, itemId = "carpet_red", x = 20, z = 10, rotation = 0 },
						{ placedId = 8, itemId = "carpet_blue", x = 22, z = 10, rotation = 1 },
					},
					nextPlacedId = 9,
					stats = { ticketsSold = 3, snacksSold = 1 },
				}
				local ok, result = ProfileSchema.migrate(v3)
				expect(ok).toBe(true)
				expect(result).toEqual({
					version = 23,
					cash = 50,
					upgrades = {},
					land = {},
					floors = {},
					floorAreas = {},
					layout = {
						{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
						{ placedId = 7, itemId = "carpet", x = 20, z = 10, rotation = 0 },
						{ placedId = 8, itemId = "carpet", x = 22, z = 10, rotation = 1, color = "blue" },
					},
					nextPlacedId = 9,
					stats = { ticketsSold = 3, snacksSold = 1 },
					settings = {},
					goals = {},
					goalsCatchUp = true,
					films = FILMS_V18,
					photos = {},
				})
			end
		)
		it("v3 -> v4 leaves a broken layout for Build to clean", function()
			local ok, result = ProfileSchema.migrate({ version = 3, cash = 0, layout = "junk" })
			expect(ok).toBe(true)
			expect((result :: any).layout).toBe("junk")
			local ok2, result2 =
				ProfileSchema.migrate({ version = 3, cash = 0, layout = { 5, "x", { itemId = 4 } } })
			expect(ok2).toBe(true)
			expect((result2 :: any).layout).toEqual({ 5, "x", { itemId = 4 } })
		end)
		it(
			"v3 -> v4 matches the catalog: Carpet exists, the old carpets don't, Royal Blue is the old blue",
			function()
				expect(BuildCatalog.byId.carpet ~= nil).toBe(true)
				expect(BuildCatalog.byId.carpet_red).toBeNil()
				expect(BuildCatalog.byId.carpet_blue).toBeNil()
				local blue = BuildCatalog.colorById.blue
				expect(blue.r).toBe(40)
				expect(blue.g).toBe(70)
				expect(blue.b).toBe(160)
			end
		)
		it("v4 -> v5 changes nothing: it only stops older servers dropping projectors (D-033)", function()
			local v4 = {
				version = 4,
				cash = 8807,
				upgrades = { TicketBooth = 1 },
				land = { "4,1" },
				layout = {
					{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
					{
						placedId = 9,
						itemId = "carpet",
						x = 20,
						z = 10,
						rotation = 0,
						color = "blue",
						finish = "wood",
					},
				},
				nextPlacedId = 10,
				stats = { ticketsSold = 40, snacksSold = 12 },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v4))
			expect(ok).toBe(true)
			local expected = table.clone(v4)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expected.floors = {} -- v5 -> v6 (floors) adds this
			expected.floorAreas = {} -- and v6 -> v7 (laid floors) this; v7 -> v10 (the catalog, lift) add nothing
			expected.settings = {} -- v10 -> v11: default settings
			expect(result).toEqual(expected)
			expect(BuildCatalog.byId.projector ~= nil).toBe(true)
		end)
		it("v5 -> v6 adds no bought floors and keeps every item on the ground (docs/16-FLOORS.md)", function()
			local v5 = {
				version = 5,
				cash = 1200,
				upgrades = {},
				land = { "3,2" },
				layout = { { placedId = 4, itemId = "seat_row", x = 10, z = 12, rotation = 0 } },
				nextPlacedId = 5,
				stats = { ticketsSold = 3, snacksSold = 1 },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v5))
			expect(ok).toBe(true)
			local expected = table.clone(v5)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expected.floors = {}
			expected.floorAreas = {}
			expected.settings = {}
			expect(result).toEqual(expected)
			expect(ProfileSchema.new().floors).toEqual({})
		end)
		it(
			"v6 -> v7 lays a floor over every tile bought above the ground, a level to an area (D-044)",
			function()
				local v6 = {
					version = 6,
					cash = 29150,
					upgrades = {},
					land = { "4,1" },
					floors = { "2,1,1", "3,1,1", "2,1,2", "3,2,-1", "junk", "0,1,1", 7 },
					layout = {
						{ placedId = 4, itemId = "seat_row", x = 20, z = 4, rotation = 0, level = 1 },
					},
					nextPlacedId = 5,
					stats = { ticketsSold = 30, snacksSold = 9 },
				}
				local ok, result = ProfileSchema.migrate(table.clone(v6))
				expect(ok).toBe(true)
				local expected = table.clone(v6)
				expected.version = 23 -- and on through v7 -> v10 (the catalog's waves, then lift), which add nothing
				expected.photos = {}
				expected.films = FILMS_V18
				expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
				expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
				expected.settings = {} -- v10 -> v11: default settings
				expected.floorAreas = {
					{ level = 1, cells = { 16, 0, 32, 16, 32, 0, 48, 16 } },
					{ level = 2, cells = { 16, 0, 32, 16 } },
				}
				expect(result).toEqual(expected)
				expect(ProfileSchema.CURRENT_VERSION).toBe(23)
				expect(ProfileSchema.new().floorAreas).toEqual({})
			end
		)
		it("v6 -> v7 copes with no floors or broken ones", function()
			local ok, result = ProfileSchema.migrate({ version = 6, cash = 0, floors = "junk" })
			expect(ok).toBe(true)
			expect((result :: any).floorAreas).toEqual({})
			local ok2, result2 = ProfileSchema.migrate({ version = 6, cash = 0 })
			expect(ok2).toBe(true)
			expect((result2 :: any).floorAreas).toEqual({})
		end)
		it("v7 -> v8 keeps everything as it was: the catalog's first wave only adds items (D-043)", function()
			local v7 = {
				version = 7,
				cash = 29150,
				upgrades = { TicketBooth = 3 },
				land = { "3,2", "4,1" },
				floors = { "2,1,1" },
				floorAreas = { { level = 1, cells = { 16, 0, 32, 16 } } },
				layout = {
					{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2, color = "wine" },
					{ placedId = 7, itemId = "seat_row", x = 10, z = 12, rotation = 0, level = 1 },
				},
				nextPlacedId = 8,
				stats = { ticketsSold = 300, snacksSold = 120 },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v7))
			expect(ok).toBe(true)
			local expected = table.clone(v7)
			expected.version = 23 -- and on through v8 -> v10 (the second wave, then lift), which add nothing too
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expected.settings = {} -- v10 -> v11: default settings
			expect(result).toEqual(expected)
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
			expect(BuildCatalog.byId.ticket_glass ~= nil).toBe(true)
		end)
		it(
			"v8 -> v9 keeps everything as it was: the catalog's second wave only adds items (D-043)",
			function()
				local v8 = {
					version = 8,
					cash = 41200,
					upgrades = { TicketBooth = 4, SnackBar = 2 },
					land = { "3,2", "4,1" },
					floors = { "2,1,1" },
					floorAreas = { { level = 1, cells = { 16, 0, 32, 16 } } },
					layout = {
						{
							placedId = 1,
							itemId = "ticket_glass",
							x = 23,
							z = 5,
							rotation = 2,
							color = "wine",
						},
						{ placedId = 2, itemId = "screen", x = 4, z = 30, rotation = 0 },
						{ placedId = 9, itemId = "love_pod", x = 10, z = 12, rotation = 1, level = 1 },
					},
					nextPlacedId = 10,
					stats = { ticketsSold = 900, snacksSold = 410 },
				}
				local ok, result = ProfileSchema.migrate(table.clone(v8))
				expect(ok).toBe(true)
				local expected = table.clone(v8)
				expected.version = 23
				expected.photos = {}
				expected.films = FILMS_V18
				expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
				expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
				expected.settings = {} -- v10 -> v11: default settings
				expect(result).toEqual(expected)
				expect(ProfileSchema.CURRENT_VERSION).toBe(23)
				expect(BuildCatalog.byId.screen_curtain.styleOf).toBe("screen")
			end
		)
		it("v9 -> v10 keeps everything as it was: items may now carry a height (D-049)", function()
			local v9 = {
				version = 9,
				cash = 52000,
				upgrades = { TicketBooth = 5 },
				land = { "3,2" },
				floors = { "2,1,1", "2,1,2" },
				floorAreas = { { level = 1, cells = { 16, 0, 32, 16 } } },
				layout = {
					{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
					{ placedId = 2, itemId = "wall", x = 20, z = 4, rotation = 0, level = 2 },
					{ placedId = 3, itemId = "sign_tickets", x = 23, z = 8, rotation = 2 },
				},
				nextPlacedId = 4,
				stats = { ticketsSold = 1200, snacksSold = 500 },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v9))
			expect(ok).toBe(true)
			local expected = table.clone(v9)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expected.settings = {} -- and v10 -> v11 adds default settings
			expect(result).toEqual(expected)
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
			-- A v10 layout entry may say how high it is; nothing else changed.
			local entry: ProfileSchema.LayoutEntry =
				{ placedId = 5, itemId = "sign_tickets", x = 23, z = 8, rotation = 2, lift = 3 }
			expect(entry.lift).toBe(3)
		end)
		it("v10 -> v11 adds settings with nothing changed (all defaults) and keeps the rest", function()
			local v10 = {
				version = 10,
				cash = 52000,
				upgrades = { TicketBooth = 5 },
				land = { "3,2" },
				floors = {},
				floorAreas = {},
				layout = {
					{ placedId = 1, itemId = "screen_curtain", x = 4, z = 30, rotation = 0 },
					{ placedId = 2, itemId = "sign_tickets", x = 23, z = 8, rotation = 2, lift = 3 },
				},
				nextPlacedId = 3,
				stats = { ticketsSold = 1200, snacksSold = 640 },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v10))
			expect(ok).toBe(true)
			local expected = table.clone(v10)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expected.settings = {}
			expect(result).toEqual(expected)
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
			expect(ProfileSchema.new().settings).toEqual({})
		end)
		it("v11 -> v12 keeps everything as it was: wall pieces may now carry a height (D-053)", function()
			local v11 = {
				version = 11,
				cash = 9000,
				upgrades = {},
				land = { "2,1" },
				floors = {},
				floorAreas = {},
				layout = {
					{ placedId = 1, itemId = "wall", x = 10, z = 4, rotation = 0 },
					{ placedId = 2, itemId = "sign_tickets", x = 23, z = 8, rotation = 2, lift = 3 },
				},
				nextPlacedId = 3,
				stats = { ticketsSold = 50, snacksSold = 20 },
				settings = { sounds = "off" },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v11))
			expect(ok).toBe(true)
			local expected = table.clone(v11)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expected.goals = {} -- v12 -> v13: no goal done yet (D-054)
			expected.goalsCatchUp = true -- and a save from before the chain catches up on its first load
			expect(result).toEqual(expected)
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
		end)
		it(
			"v12 -> v13 adds an empty goal list, marks the save to catch up, keeps the rest (D-054)",
			function()
				local v12 = {
					version = 12,
					cash = 31000,
					upgrades = { TicketBooth = 4, Cleaner = 1 },
					land = { "2,1", "3,1" },
					floors = {},
					floorAreas = {},
					layout = {
						{ placedId = 1, itemId = "wall", x = 10, z = 4, rotation = 0, tall = 2 },
						{ placedId = 2, itemId = "seat_row", x = 12, z = 20, rotation = 0 },
					},
					nextPlacedId = 3,
					stats = { ticketsSold = 400, snacksSold = 150 },
					settings = {},
				}
				local ok, result = ProfileSchema.migrate(table.clone(v12))
				expect(ok).toBe(true)
				local expected = table.clone(v12)
				expected.version = 23
				expected.photos = {}
				expected.films = FILMS_V18
				expected.goals = {}
				expected.goalsCatchUp = true -- its first load marks what its cinema already meets, unpaid
				expect(result).toEqual(expected)
				expect(ProfileSchema.CURRENT_VERSION).toBe(23)
				expect(ProfileSchema.new().goals).toEqual({})
				expect(ProfileSchema.new().goalsCatchUp).toBeNil() -- a new save pays every goal
			end
		)
		it("v13 -> v14 keeps the cinema as it was: no piece becomes a gift (D-056)", function()
			local v13 = {
				version = 13,
				cash = 5200,
				upgrades = { TicketBooth = 3 },
				land = {},
				floors = {},
				floorAreas = {},
				layout = {
					{ placedId = 1, itemId = "ticket_booth", x = 23, z = 5, rotation = 2 },
					{ placedId = 9, itemId = "plant", x = 18, z = 2, rotation = 0 },
				},
				nextPlacedId = 10,
				stats = { ticketsSold = 120, snacksSold = 40 },
				settings = {},
				goals = { "seats16" },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v13))
			expect(ok).toBe(true)
			local expected = table.clone(v13)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expect(result).toEqual(expected)
			expect((result :: any).layout[2].gift).toBeNil() -- the old starter's plant still sells as before
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
		end)
		it("v14 -> v15 keeps everything and names no cinema: the sign says whose it is (D-058)", function()
			local v14 = {
				version = 14,
				cash = 812,
				upgrades = { Cleaner = 1 },
				land = { "2,1" },
				floors = {},
				floorAreas = {},
				layout = {},
				nextPlacedId = 1,
				stats = { ticketsSold = 12, snacksSold = 9 },
				settings = { effects = "low" },
				goals = { "seats16", "booth3" },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v14))
			expect(ok).toBe(true)
			local expected = table.clone(v14)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expect(result).toEqual(expected)
			expect((result :: ProfileSchema.Profile).cinemaName).toBeNil()
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
			expect(ProfileSchema.new().cinemaName).toBeNil() -- a new cinema has no name of its own yet
		end)
		it("keeps a cinema's name through a load: a v15 save with a name comes back as it was", function()
			local named = ProfileSchema.new()
			named.cinemaName = "Popcorn Palace"
			local ok, result = ProfileSchema.migrate(named)
			expect(ok).toBe(true)
			expect((result :: ProfileSchema.Profile).cinemaName).toBe("Popcorn Palace")
		end)
		it("v15 -> v16 keeps everything as it was: Star Paint only adds finishes (D-059)", function()
			local v15 = {
				version = 15,
				cash = 52000,
				upgrades = { TicketBooth = 5 },
				land = { "2,1" },
				floors = {},
				floorAreas = { { level = 1, cells = { 16, 0, 32, 16 }, color = "gold", finish = "marble" } },
				layout = {
					{
						placedId = 1,
						itemId = "wall",
						x = 10,
						z = 4,
						rotation = 0,
						color = "wine",
						finish = "brick",
					},
				},
				nextPlacedId = 2,
				stats = { ticketsSold = 900, snacksSold = 300 },
				settings = {},
				goals = { "first_ticket" },
			}
			local ok, result = ProfileSchema.migrate(table.clone(v15))
			expect(ok).toBe(true)
			local expected = table.clone(v15)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expect(result).toEqual(expected)
			expect(ProfileSchema.CURRENT_VERSION).toBe(23)
			expect(BuildCatalog.finishById.foil ~= nil).toBe(true)
		end)
		it("v16 -> v17 keeps everything as it was and pays no time before the update (D-078)", function()
			local v16 = {
				version = 16,
				cash = 9000,
				upgrades = { Cashier = 3, Cleaner = 2 },
				land = {},
				floors = {},
				floorAreas = {},
				layout = { { placedId = 1, itemId = "seat", x = 4, z = 4, rotation = 0, gift = true } },
				nextPlacedId = 2,
				stats = { ticketsSold = 400, snacksSold = 120 },
				settings = { music = 0 },
				goals = { "first_ticket" },
				cinemaName = "Popcorn Palace",
			}
			local ok, result = ProfileSchema.migrate(table.clone(v16))
			expect(ok).toBe(true)
			local expected = table.clone(v16)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expect(result).toEqual(expected)
			-- No lastOnline yet: the first join on a v17 server pays nothing.
			expect((result :: ProfileSchema.Profile).lastOnline).toBeNil()
			expect(ProfileSchema.new().lastOnline).toBeNil()
		end)
		it("keeps lastOnline through a load: a v17 save comes back as it was", function()
			local saved = ProfileSchema.new()
			saved.lastOnline = 1_800_000_000
			local ok, result = ProfileSchema.migrate(saved)
			expect(ok).toBe(true)
			expect((result :: ProfileSchema.Profile).lastOnline).toBe(1_800_000_000)
		end)
		it("v17 -> v18 keeps every film a save could already see: nobody loses one (D-083)", function()
			local v17 = {
				version = 17,
				cash = 1200,
				upgrades = { Cashier = 1 },
				land = { "2,1" },
				floors = {},
				floorAreas = {},
				layout = { { placedId = 1, itemId = "seat", x = 4, z = 4, rotation = 0 } },
				nextPlacedId = 2,
				stats = { ticketsSold = 90, snacksSold = 30 },
				settings = {},
				goals = { "name", "seats16" },
				lastOnline = 1_800_000_000,
			}
			local ok, result = ProfileSchema.migrate(table.clone(v17))
			expect(ok).toBe(true)
			local expected = table.clone(v17)
			expected.version = 23
			expected.photos = {}
			expected.films = FILMS_V18
			expect(result).toEqual(expected)
			-- Each save gets its own list (one save's films never leak into another's).
			local _, other = ProfileSchema.migrate(table.clone(v17))
			expect((other :: ProfileSchema.Profile).films ~= (result :: ProfileSchema.Profile).films).toBe(
				true
			)
		end)
		it(
			"v18 -> v19 keeps everything as it was: the late goals start where a save stands (D-093)",
			function()
				local v18 = {
					version = 18,
					cash = 4807,
					upgrades = { Cashier = 7, Cleaner = 5, TicketBooth = 5 },
					land = { "2,1" },
					floors = {},
					floorAreas = {},
					layout = { { placedId = 1, itemId = "seat", x = 4, z = 4, rotation = 0 } },
					nextPlacedId = 2,
					stats = { ticketsSold = 1100, snacksSold = 700 },
					settings = {},
					-- The whole list as v18 had it, and D-100's new ones in it.
					goals = GoalChain.firstIds(GoalChain.number("screen3") :: number),
					films = FILMS_V18,
					photos = {},
					lastOnline = 1_800_000_000,
				}
				local ok, result = ProfileSchema.migrate(table.clone(v18))
				expect(ok).toBe(true)
				local expected = table.clone(v18)
				expected.version = 23
				expected.photos = {}
				expect(result).toEqual(expected)
				-- "Every goal done!" before the update, a next step after it.
				local goal, index = GoalChain.current((result :: ProfileSchema.Profile).goals)
				expect(index).toBe(GoalChain.number("screen3") :: number + 1)
				expect(goal and goal.id).toBe("seats72")
			end
		)
		-- A save from before a goal joined the chain: past "Earn all 5 cinema
		-- stars" with every goal before it done but the ones in `missing`.
		local function pastStars5(version: number, missing: { string }): any
			local done: { string } = {}
			for _, id in GoalChain.firstIds(GoalChain.number("stars5") :: number) do
				if table.find(missing, id) == nil then
					table.insert(done, id)
				end
			end
			return {
				version = version,
				cash = 5910,
				upgrades = { Cashier = 8, Cleaner = 7, TicketBooth = 10 },
				land = { "2,1" },
				floors = {},
				floorAreas = {},
				layout = { { placedId = 1, itemId = "award_broom", x = 4, z = 4, rotation = 0 } },
				nextPlacedId = 2,
				stats = { ticketsSold = 3100, snacksSold = 1700 },
				settings = {},
				goals = done,
				films = FILMS_V18,
				photos = {},
				lastOnline = 1_800_000_000,
			}
		end
		-- The ids of the goals a save still gets, in order, up to `last`.
		local function goalsToCome(goals: { string }, last: string): { string }
			local done = table.clone(goals)
			local coming: { string } = {}
			while true do
				local goal = GoalChain.current(done)
				if goal == nil or goal.id == last then
					return coming
				end
				table.insert(coming, goal.id)
				table.insert(done, goal.id)
				done = GoalChain.clean(done)
			end
		end
		it("v19 -> v20 keeps everything: a save past the new goal gets it next, once (D-095)", function()
			local v19 = pastStars5(19, { "cashier8", "cleaner8", "cashier9", "cleaner9" })
			local ok, result = ProfileSchema.migrate(table.clone(v19))
			expect(ok).toBe(true)
			local expected = table.clone(v19)
			expected.version = 23
			expected.photos = {}
			expect(result).toEqual(expected)
			local goals = (result :: ProfileSchema.Profile).goals
			-- Then the chip goes on where it was.
			expect(goalsToCome(goals, "upstairs")).toEqual({ "cashier8", "cleaner8", "cashier9", "cleaner9" })
		end)
		it("v20 -> v21 keeps every goal done and award won: the new ones come next (D-097)", function()
			-- "Train your Cleaner to Lv 8" was done where v20 had it, after the
			-- 4th screen: it stays done at its new place, not asked for again.
			local v20 = pastStars5(20, { "cashier8", "cashier9", "cleaner9" })
			local ok, result = ProfileSchema.migrate(table.clone(v20))
			expect(ok).toBe(true)
			local expected = table.clone(v20)
			expected.version = 23
			expected.photos = {}
			expect(result).toEqual(expected)
			local goals = (result :: ProfileSchema.Profile).goals
			expect(#GoalChain.clean(goals)).toBe(#v20.goals) -- none dropped on load
			expect(table.find(GoalChain.clean(goals), "cleaner8") ~= nil).toBe(true)
			expect(GoalChain.awards(goals)).toEqual({
				"award_broom",
				"award_nacho",
				"award_pellicano",
				"award_wing",
				"award_stellina",
			})
			expect(goalsToCome(goals, "upstairs")).toEqual({ "cashier8", "cashier9", "cleaner9" })
		end)
		it("v21 -> v22 keeps every goal done: the six new ones come first, once each (D-100)", function()
			local new = { "tickets25", "tickets100", "star1", "staff3", "stars2", "staff4" }
			local v21 = pastStars5(21, new)
			local ok, result = ProfileSchema.migrate(table.clone(v21))
			expect(ok).toBe(true)
			local expected = table.clone(v21)
			expected.version = 23
			expected.photos = {} -- (D-103)
			expect(result).toEqual(expected)
			local goals = (result :: ProfileSchema.Profile).goals
			expect(#GoalChain.clean(goals)).toBe(#v21.goals) -- none dropped on load
			expect(goalsToCome(goals, "upstairs")).toEqual(new)
		end)
		it("keeps what a save did in the old order: every goal done stays done (D-100)", function()
			-- The first goals as v21 had them: the Cleaner came sixth there.
			local old = { "name", "seats16", "booth3", "decor5", "popcorn3", "cleaner", "seats20" }
			local kept = GoalChain.clean(table.clone(old))
			expect(#kept).toBe(#old)
			for _, id in old do
				expect(table.find(kept, id) ~= nil).toBe(true)
			end
			expect(goalsToCome(kept, "seats24")).toEqual({
				"tickets25",
				"cashier",
				"soda",
				"snackworker",
				"tickets100",
				"star1",
			})
		end)
		it("v22 -> v23 adds an empty album: nobody counted who came before (D-103)", function()
			local v22: any = ProfileSchema.new()
			v22.version = 22
			v22.photos = nil
			v22.stats.ticketsSold = 5000
			local ok, result = ProfileSchema.migrate(table.clone(v22))
			expect(ok).toBe(true)
			local expected = table.clone(v22)
			expected.version = 23
			expected.photos = {}
			expect(result).toEqual(expected)
		end)
		it("keeps the photos of a save (D-103)", function()
			local saved = ProfileSchema.new()
			expect(saved.photos).toEqual({})
			saved.photos.GluGluTricheco = { stars = 3, visits = 4, action = "BrainFreeze", at = 1.6 }
			local ok, result = ProfileSchema.migrate(table.clone(saved))
			expect(ok).toBe(true)
			expect((result :: ProfileSchema.Profile).photos).toEqual(saved.photos)
			-- Never one table for two players.
			expect(ProfileSchema.new().photos).toEqual({})
		end)
		it("starts a new save with no film won: the opening reel isn't saved (D-083)", function()
			expect(ProfileSchema.new().films).toEqual({})
			local saved = ProfileSchema.new()
			saved.films = { "Love in Row F" }
			local ok, result = ProfileSchema.migrate(saved)
			expect(ok).toBe(true)
			expect((result :: ProfileSchema.Profile).films).toEqual({ "Love in Row F" })
		end)
		it("refuses a save from a newer version than it knows", function()
			local ok, reason = ProfileSchema.migrate({ version = ProfileSchema.CURRENT_VERSION + 1 })
			expect(ok).toBe(false)
			expect(type(reason)).toBe("string")
		end)
		it("fails loudly when a migration step is missing", function()
			local ok = ProfileSchema.migrateWith({ version = 1 }, {}, 2)
			expect(ok).toBe(false)
		end)
	end)
end
