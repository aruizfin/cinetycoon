--!strict
-- How fast a walker's legs move for its speed, so its feet keep pace with
-- the ground (Logic/WalkPace; StaffAnimationController plays it).
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local WalkPace = require("../src/shared/Logic/WalkPace")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

-- Config uses Roblox types (Color3), so read its numbers from its text.
local function configSource(): string
	return fs.readFile("src/shared/Config.luau")
end

local function configNumber(name: string): number
	local value = string.match(configSource(), `\n%s*{name} = ([%d%.]+)`)
	assert(value, `Config {name} not found`)
	return tonumber(value) :: number
end

local function cleanerWalkSpeeds(): { number }
	local block = string.match(configSource(), "\n\tCleaner = (%b{})")
	assert(block, "Config.Upgrades.Cleaner not found")
	local list = string.match(block, "walkSpeeds = (%b{})")
	assert(list, "Config.Upgrades.Cleaner has no walkSpeeds")
	local speeds: { number } = {}
	for number in string.gmatch(list, "[%d%.]+") do
		table.insert(speeds, tonumber(number) :: number)
	end
	return speeds
end

-- Studs a second the stride WalkPace picks covers at the pace it gives.
local function covered(speed: number, heightScale: number): number
	local stride = WalkPace.stride(speed, heightScale)
	local atOne = if stride == "run" then WalkPace.RUN_SPEED else WalkPace.WALK_SPEED
	return WalkPace.playback(stride, speed, heightScale) * atOne * heightScale
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("which stride (WalkPace.stride)", function()
		it("walks when slow and runs from 9.6 studs a second, as a player's own avatar does", function()
			expect(WalkPace.stride(4, 1)).toBe("walk")
			expect(WalkPace.stride(9.5, 1)).toBe("walk")
			expect(WalkPace.stride(9.6, 1)).toBe("run")
			expect(WalkPace.stride(16, 1)).toBe("run")
			expect(WalkPace.stride(24, 1)).toBe("run")
		end)

		it("lets longer legs walk faster before they run", function()
			expect(WalkPace.stride(12, 1)).toBe("run")
			expect(WalkPace.stride(12, 1.5)).toBe("walk") -- like 8 studs a second on a rig with a hip height of 2
		end)
	end)

	describe("how fast it plays (WalkPace.playback)", function()
		it("plays each stride as made at the speed it covers at 1x", function()
			expect(WalkPace.WALK_SPEED).toBe(12.8)
			expect(WalkPace.RUN_SPEED).toBe(12.8)
			expect(near(WalkPace.playback("walk", 12.8, 1), 1)).toBe(true)
			expect(near(WalkPace.playback("run", 12.8, 1), 1)).toBe(true)
		end)

		it("plays as much faster as the body moves faster", function()
			expect(near(WalkPace.playback("run", 16, 1), 1.25)).toBe(true)
			expect(near(WalkPace.playback("run", 24, 1), 1.875)).toBe(true)
			expect(near(WalkPace.playback("walk", 6.4, 1), 0.5)).toBe(true)
		end)

		it("plays a longer stride slower", function()
			expect(near(WalkPace.playback("run", 24, 1.5), 1.25)).toBe(true)
			expect(near(WalkPace.playback("run", 16, 0.8), 1.5625)).toBe(true)
		end)

		it("keeps the feet with the ground from 4 to 30 studs a second", function()
			for _, heightScale in { 0.8, 1, 1.25 } do
				for tenths = 40, 300 do
					local speed = tenths / 10
					expect(near(covered(speed, heightScale), speed)).toBe(true)
				end
			end
		end)

		it("keeps the legs between a crawl and a blur", function()
			expect(WalkPace.playback("walk", 0.5, 1)).toBe(0.25)
			expect(WalkPace.playback("run", 100, 1)).toBe(3)
			expect(WalkPace.playback("run", math.huge, 1)).toBe(3)
		end)

		it("plays the slowest pace for no speed or a broken one", function()
			expect(WalkPace.playback("run", 0, 1)).toBe(0.25)
			expect(WalkPace.playback("run", -16, 1)).toBe(0.25)
			expect(WalkPace.playback("run", 0 / 0, 1)).toBe(0.25)
		end)
	end)

	describe("how far a rig's legs reach (WalkPace.heightScale)", function()
		it("is 1 at a hip height of 2, and grows with the legs", function()
			expect(WalkPace.heightScale(2)).toBe(1)
			expect(WalkPace.heightScale(3)).toBe(1.5)
			expect(WalkPace.heightScale(1.6)).toBe(0.8)
		end)

		it("never lets a missing or broken hip height stop or blur the legs", function()
			expect(WalkPace.heightScale(0)).toBe(0.25)
			expect(WalkPace.heightScale(-2)).toBe(0.25)
			expect(WalkPace.heightScale(0 / 0)).toBe(1)
			expect(WalkPace.playback("run", 16, 0)).toBe(3) -- as a rig a quarter as tall: the fastest pace
			expect(near(WalkPace.playback("run", 16, 0 / 0), 1.25)).toBe(true)
			expect(WalkPace.stride(16, 0 / 0)).toBe("run")
		end)
	end)

	-- What the foot probe read in Studio (docs/testing/PR-074-staff-stride.md):
	-- how many studs a second each stride covered at 1x on each rig, from the
	-- planted foot's speed back relative to the body. Roblox's Animate counts
	-- 6.4 for a walk; this walk covers twice that, and PR 74's first try
	-- (6.4) made guests' legs move twice as fast as they walked (-106%).
	describe("what Studio measured (PR 74's foot probe)", function()
		local readings = {
			{ stride = "walk", hipHeight = 2.192, covers = 13.80, rig = "the Cleaner, main's walk at 1x" },
			{ stride = "walk", hipHeight = 2.277, covers = 14.35, rig = "a guest, main's walk at 1x" },
			{ stride = "walk", hipHeight = 2.062, covers = 13.12, rig = "a guest, the walk at 1.516x" },
			{ stride = "walk", hipHeight = 2.141, covers = 14.07, rig = "a guest, the walk at 1.460x" },
			{ stride = "run", hipHeight = 2.192, covers = 14.49, rig = "the Cleaner, the run at 1.140x" },
		}

		it("covers each reading's ground within 5%", function()
			for _, reading in readings do
				local atOne = if reading.stride == "run" then WalkPace.RUN_SPEED else WalkPace.WALK_SPEED
				local predicted = atOne * WalkPace.heightScale(reading.hipHeight)
				local off = math.abs(predicted / reading.covers - 1)
				if off >= 0.05 then
					error(`{reading.rig}: {predicted} predicted, {reading.covers} measured`)
				end
			end
		end)

		it("leaves the feet within 5% of planted at the pace it plays", function()
			for _, reading in readings do
				for _, speed in { 10, 16, 24 } do
					local scale = WalkPace.heightScale(reading.hipHeight)
					local pace = WalkPace.playback(reading.stride :: WalkPace.Stride, speed, scale)
					local slip = 1 - reading.covers * pace / speed
					expect(math.abs(slip) < 0.05).toBe(true)
				end
			end
		end)
	end)

	describe("the staff (D-072) and the guests", function()
		it("runs the Cleaner at every level, its feet covering exactly its walk speed", function()
			local speeds = cleanerWalkSpeeds()
			expect(#speeds).toBe(10)
			for _, speed in speeds do
				expect(WalkPace.stride(speed, 1)).toBe("run")
				expect(near(WalkPace.playback("run", speed, 1) * WalkPace.RUN_SPEED, speed)).toBe(true)
			end
			expect(near(WalkPace.playback("run", speeds[1], 1), 1.25)).toBe(true) -- level 1: 16 studs a second
			expect(near(WalkPace.playback("run", speeds[10], 1), 1.875)).toBe(true) -- level 10: 24
		end)

		it("runs the Cashier and the Snack Worker at the staff speed too", function()
			local staff = configNumber("STAFF_WALK_SPEED")
			expect(WalkPace.stride(staff, 1)).toBe("run")
			expect(near(WalkPace.playback("run", staff, 1) * WalkPace.RUN_SPEED, staff)).toBe(true)
		end)

		-- Guests keep Roblox's walk (GuestNpcs asks for it), played as fast as
		-- they walk: their feet cover exactly GUEST_WALK_SPEED. At 1x their
		-- steps ran 40% ahead of the ground, so they now play slower.
		it("walks guests at their speed, calmer than as made", function()
			local guest = configNumber("GUEST_WALK_SPEED")
			expect(near(WalkPace.playback("walk", guest, 1) * WalkPace.WALK_SPEED, guest)).toBe(true)
			expect(near(WalkPace.playback("walk", 10, 1), 0.78125)).toBe(true)
			expect(WalkPace.playback("walk", guest, 1) < 1).toBe(true)
			-- a star avatar is scaled up (LEGENDARY_SCALE): longer legs, slower steps
			local star = configNumber("LEGENDARY_SCALE")
			expect(WalkPace.playback("walk", guest, star) < WalkPace.playback("walk", guest, 1)).toBe(true)
			expect(near(WalkPace.playback("walk", guest, star) * WalkPace.WALK_SPEED * star, guest)).toBe(
				true
			)
		end)

		-- Roblox's Animate plays a player's run at speed / 16 x 1.25 (its
		-- rootMotionCompensation): a top cleaner, as fast as a player,
		-- strides exactly like the player's own avatar.
		it("strides like a player's own avatar at a player's speed", function()
			local player = configNumber("PLAYER_WALK_SPEED")
			expect(near(WalkPace.playback("run", player, 1), player / 16 * 1.25)).toBe(true)
			expect(cleanerWalkSpeeds()[10]).toBe(player)
		end)
	end)
end
