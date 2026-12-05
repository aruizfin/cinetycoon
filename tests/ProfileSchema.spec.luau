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
		it("v1 -> v2 gives old players an empty list of purchased land", function()
			local v1 = {
				version = 1,
				cash = 250,
				upgrades = { TicketBooth = 2 },
				stats = { ticketsSold = 10, snacksSold = 4 },
			}
			local ok, result = ProfileSchema.migrate(v1)
			expect(ok).toBe(true)
			expect(result).toEqual({
				version = 2,
				cash = 250,
				upgrades = { TicketBooth = 2 },
				land = {},
				stats = { ticketsSold = 10, snacksSold = 4 },
			})
		end)
		it("fails loudly when a migration step is missing", function()
			local ok = ProfileSchema.migrateWith({ version = 1 }, {}, 2)
			expect(ok).toBe(false)
		end)
	end)
end
