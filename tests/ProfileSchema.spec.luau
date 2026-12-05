--!strict
local TestKit = require("./TestKit")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")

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
		it("v1 -> v3 gives old players no purchased land and an empty layout", function()
			local v1 = {
				version = 1,
				cash = 250,
				upgrades = { TicketBooth = 2 },
				stats = { ticketsSold = 10, snacksSold = 4 },
			}
			local ok, result = ProfileSchema.migrate(v1)
			expect(ok).toBe(true)
			expect(result).toEqual({
				version = 3,
				cash = 250,
				upgrades = { TicketBooth = 2 },
				land = {},
				layout = {},
				nextPlacedId = 1,
				stats = { ticketsSold = 10, snacksSold = 4 },
			})
		end)
		it("v2 -> v3 keeps bought land and adds an empty layout", function()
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
				version = 3,
				cash = 346,
				upgrades = {},
				land = { "1,1", "4,2" },
				layout = {},
				nextPlacedId = 1,
				stats = { ticketsSold = 1, snacksSold = 0 },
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
		it("fails loudly when a migration step is missing", function()
			local ok = ProfileSchema.migrateWith({ version = 1 }, {}, 2)
			expect(ok).toBe(false)
		end)
	end)
end
