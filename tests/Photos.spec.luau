--!strict
-- The photos of the creatures who came (D-103, Logic/Photos): the best photo
-- stays, a star comes back to sign it, and its frame turns silver and gold.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local Photos = require("../src/shared/Logic/Photos")

-- The game's own Config, as the game loads it: it makes Color3 values, and may
-- ask for a module next to it.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = {
		Color3 = (roblox :: any).Color3,
		script = { Parent = setmetatable({}, {
			__index = function(_, name)
				return name
			end,
		}) },
		require = function(name: string): any
			return luau.load(fs.readFile(`src/shared/{name}.luau`))() -- a copy of its own
		end,
	},
})()
local RULES: Photos.Rules = Config.Photos

local STAR = "GluGluTricheco"

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function shot(stars: number, action: string?, at: number?): Photos.Shot
		return { stars = stars, action = action, at = at or 0 }
	end

	describe("the best photo (D-103)", function()
		it("is the first one, whatever it caught", function()
			local album: Photos.Album = {}
			expect(Photos.goal(album[STAR])).toBe("first")
			expect(Photos.keep(album, STAR, shot(1))).toBe("new")
			expect(album[STAR]).toEqual({ stars = 1, visits = 0 })
			expect(Photos.goal(album[STAR])).toBe("better")
		end)

		it("gives way to a better one or one as good, never to a worse one", function()
			local album: Photos.Album = {}
			Photos.keep(album, STAR, shot(2, "Brrr", 0.4))
			expect(Photos.keep(album, STAR, shot(2, "BrainFreeze", 0.5))).toBe("same")
			expect(album[STAR].action).toBe("BrainFreeze")
			expect(Photos.keep(album, STAR, shot(1))).toBe("worse")
			expect(album[STAR]).toEqual({ stars = 2, visits = 0, action = "BrainFreeze", at = 0.5 })
			expect(Photos.keep(album, STAR, shot(3, "BrainFreeze", 1.7))).toBe("better")
			expect(album[STAR]).toEqual({ stars = 3, visits = 0, action = "BrainFreeze", at = 1.7 })
		end)

		it("is signed the next time, once it is perfect", function()
			local album: Photos.Album = {}
			expect(Photos.keep(album, STAR, shot(3, "BrainFreeze", 1.7))).toBe("new")
			expect(album[STAR].signed).toBeNil()
			expect(Photos.goal(album[STAR])).toBe("sign")
			-- Any photo gets the signature; a worse one doesn't take its place.
			expect(Photos.keep(album, STAR, shot(2, "Brrr", 0.3))).toBe("signed")
			expect(album[STAR]).toEqual({
				stars = 3,
				visits = 0,
				action = "BrainFreeze",
				at = 1.7,
				signed = true,
			})
			expect(Photos.goal(album[STAR])).toBe("fun")
			-- A newer perfect one hangs there with the signature on it.
			expect(Photos.keep(album, STAR, shot(3, "BrainFreeze", 1.3))).toBe("same")
			expect(album[STAR].at).toBe(1.3)
			expect(album[STAR].signed).toBe(true)
		end)
	end)

	describe("the frame", function()
		local function frame(visits: number, rarity: string): string
			return Photos.frame({ stars = 1, visits = visits }, rarity, RULES)
		end

		it("turns silver and gold as a star comes back, with a camera or without", function()
			expect(frame(0, "Legendary")).toBe("wood")
			expect(frame(RULES.silverVisits - 1, "Legendary")).toBe("wood")
			expect(frame(RULES.silverVisits, "Legendary")).toBe("silver")
			expect(frame(RULES.goldVisits - 1, "Legendary")).toBe("silver")
			expect(frame(RULES.goldVisits, "Legendary")).toBe("gold")
			expect(frame(5000, "Legendary")).toBe("gold")
		end)

		it("is gold for a Mythic and wood for a Rare or an Epic", function()
			expect(frame(0, "Mythic")).toBe("gold")
			expect(frame(5000, "Rare")).toBe("wood")
			expect(frame(5000, "Epic")).toBe("wood")
		end)

		it("counts a visit before there is a photo", function()
			local album: Photos.Album = {}
			for _ = 1, 3 do
				Photos.visit(album, STAR)
			end
			expect(album[STAR]).toEqual({ stars = 0, visits = 3 })
			expect(Photos.count(album)).toBe(0)
			expect(Photos.appeal(album, RULES)).toBe(0)
			expect(Photos.goal(album[STAR])).toBe("first")
			Photos.keep(album, STAR, shot(2))
			expect(Photos.frame(album[STAR], "Legendary", RULES)).toBe("silver")
			expect(Photos.count(album)).toBe(1)
			expect(Photos.appeal(album, RULES)).toBe(2 * RULES.appealPerStar)
		end)
	end)

	describe("the camera", function()
		it("comes with the first star: a Rare has no photo before that", function()
			local function isStar(species: string): boolean
				return species == STAR
			end
			local album: Photos.Album = {}
			expect(Photos.metStar(album, isStar)).toBe(false)
			Photos.visit(album, "BuBuOpossum")
			expect(Photos.metStar(album, isStar)).toBe(false)
			Photos.visit(album, STAR)
			expect(Photos.metStar(album, isStar)).toBe(true)
			-- A photo counts too: its ticket comes after it.
			local early: Photos.Album = {}
			Photos.keep(early, STAR, shot(1))
			expect(Photos.metStar(early, isStar)).toBe(true)
		end)
	end)

	describe("one line of text for every screen", function()
		local album: Photos.Album = {
			GluGluTricheco = { stars = 3, visits = 12, action = "BrainFreeze", at = 1.62, signed = true },
			BuBuOpossum = { stars = 0, visits = 2 },
			MuahMuahStellina = { stars = 1, visits = 1 },
		}

		it("reads back what it wrote, in the same order each time", function()
			local text = Photos.encode(album)
			expect(text).toBe(
				"BuBuOpossum,0,2,,0.00,0;GluGluTricheco,3,12,BrainFreeze,1.62,1;MuahMuahStellina,1,1,,0.00,0"
			)
			expect(Photos.decode(text)).toEqual(album)
			expect(Photos.encode(Photos.decode(text))).toBe(text)
			expect(Photos.encode({})).toBe("")
		end)

		it("leaves out what it can't read", function()
			for _, junk in
				{ nil, 7, "", ";;", "GluGluTricheco", "GluGluTricheco,3", ",3,1,,0,0", "A,x,y,,0,0" } :: { any }
			do
				expect(Photos.decode(junk)).toEqual({})
			end
			expect(Photos.decode("junk;" .. Photos.encode(album))).toEqual(album)
		end)
	end)

	describe("a save's photos", function()
		it("are kept as they are when they are right", function()
			local album: Photos.Album = {
				GluGluTricheco = { stars = 3, visits = 12, action = "BrainFreeze", at = 1.62, signed = true },
				BuBuOpossum = { stars = 0, visits = 2 },
			}
			local clean = Photos.clean(album)
			expect(clean).toEqual(album)
			expect(clean ~= album and clean.BuBuOpossum ~= album.BuBuOpossum).toBe(true)
		end)

		it("are made whole numbers in range, without anything that isn't one", function()
			expect(Photos.clean(nil)).toEqual({})
			expect(Photos.clean("photos")).toEqual({})
			local clean = Photos.clean({
				[1] = { stars = 1, visits = 1 },
				["two words"] = { stars = 1, visits = 1 },
				Broken = "yes",
				Wild = { stars = 99, visits = -4, action = "a;b,c", at = 1, signed = 1 },
				Odd = { stars = 1.7, visits = 0 / 0, action = "Snap", at = 400 },
				Bare = {},
			})
			expect(clean).toEqual({
				Wild = { stars = 3, visits = 0 },
				Odd = { stars = 1, visits = 0, action = "Snap", at = 10 },
				Bare = { stars = 0, visits = 0 },
			})
		end)
	end)
end
