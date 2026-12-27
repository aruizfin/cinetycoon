--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local StaffTeam = require("../src/shared/Logic/StaffTeam")

-- Config uses Roblox types (Color3), so read what the cast needs from its text.
local CONFIG = fs.readFile("src/shared/Config.luau")

local function block(pattern: string): string
	local found = string.match(CONFIG, pattern)
	assert(found, `{pattern} not found in Config.luau`)
	return found
end

-- The hairs guests wear (Config.GuestOutfits), by id.
local function gameHairs(): { [number]: boolean }
	local hairs: { [number]: boolean } = {}
	for id in string.gmatch(block("\n\thair = (%b{})"), "id = (%d+)") do
		hairs[tonumber(id) :: number] = true
	end
	return hairs
end

local function skinCount(): number
	local _, count = string.gsub(block("\n\tskinTones = (%b{})"), "Color3%.fromRGB", "")
	return count
end

-- Every upgrade's id, and whether it is in the Staff menu.
local function upgrades(): { [string]: boolean }
	local ids: { [string]: boolean } = {}
	for entry in string.gmatch(CONFIG, "\n\t%w+ = (%b{})") do
		local id, category = string.match(entry, 'id = "(%w+)"'), string.match(entry, 'category = "(%w+)"')
		if id and category then
			ids[id] = category == "Staff"
		end
	end
	return ids
end

-- Real user ids are up to 11 digits today; the dev test players are -1, -2.
local function owners(): { number }
	local ids = { -2, -1, 0, 1, 2, 7, 8, 9, 63, 64, 511, 512, 255269757, 99999999999 }
	local random = 12345
	for _ = 1, 600 do
		random = (random * 48271) % 2147483647
		table.insert(ids, random)
	end
	return ids
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the cast", function()
		it("has 8 people for each job, 24 names, none twice", function()
			local names: { [string]: boolean } = {}
			for _, role in { "Cashier", "SnackWorker", "Cleaner" } do
				expect(#StaffTeam.CAST[role]).toBe(8)
				for _, person in StaffTeam.CAST[role] do
					expect(names[person.name]).toBeNil()
					names[person.name] = true
				end
			end
		end)
		it("has names short enough for a name tag and a card", function()
			for _, cast in StaffTeam.CAST do
				for _, person in cast do
					expect(#person.name <= 9).toBe(true)
					expect(string.match(person.name, "^%u%l+$") ~= nil).toBe(true)
				end
			end
		end)
		it("wears the game's own hairs and skins", function()
			local hairs = gameHairs()
			hairs[0] = true -- bald
			local skins = skinCount()
			expect(skins).toBe(5)
			for _, cast in StaffTeam.CAST do
				local seen: { [number]: boolean } = {}
				for _, person in cast do
					expect(hairs[person.hair]).toBe(true)
					expect(person.skin >= 1 and person.skin <= skins).toBe(true)
					expect(seen[person.hair]).toBeNil() -- two with one job never share a hair
					seen[person.hair] = true
				end
			end
		end)
	end)

	describe("members", function()
		it("are the Staff upgrades, each once", function()
			local count, total = 0, 0
			for id, staff in upgrades() do
				local member = StaffTeam.member(id)
				expect(member ~= nil).toBe(staff)
				count += if member then 1 else 0
				total += 1
			end
			expect(#StaffTeam.MEMBERS).toBe(count)
			expect(total > count).toBe(true) -- the counters and snacks were read too
		end)
		it("know no one else", function()
			expect(StaffTeam.member("TicketBooth")).toBeNil()
			expect(StaffTeam.member("Cook")).toBeNil()
		end)
	end)

	describe("team", function()
		it("is the same people every time for the same owner", function()
			for _, owner in owners() do
				expect(StaffTeam.team(owner)).toEqual(StaffTeam.team(owner))
			end
		end)
		it("gives every place someone from its own job's cast", function()
			for _, owner in owners() do
				local team = StaffTeam.team(owner)
				for _, member in StaffTeam.MEMBERS do
					expect(table.find(StaffTeam.CAST[member.role], team[member.id]) ~= nil).toBe(true)
					expect(StaffTeam.person(owner, member.id)).toEqual(team[member.id])
				end
			end
		end)
		it("never has two with the same name or the same hair", function()
			for _, owner in owners() do
				local names: { [string]: boolean } = {}
				local hairs: { [number]: boolean } = {}
				for _, person in StaffTeam.team(owner) do
					expect(names[person.name]).toBeNil()
					expect(hairs[person.hair]).toBeNil()
					names[person.name] = true
					hairs[person.hair] = true
				end
			end
		end)
		it("uses the whole cast, about evenly", function()
			local counts: { [string]: number } = {}
			local total = 0
			for _, owner in owners() do
				total += 1
				for _, person in StaffTeam.team(owner) do
					counts[person.name] = (counts[person.name] or 0) + 1
				end
			end
			local seen = 0
			for _, count in counts do
				seen += 1
				expect(count >= total / 8 / 3).toBe(true) -- nobody is rare
				expect(count <= total / 8 * 2.5).toBe(true)
			end
			expect(seen).toBe(24)
		end)
		it("has nobody at a place it doesn't know", function()
			expect(StaffTeam.person(255269757, "TicketBooth")).toBeNil()
		end)
	end)
end
