--!strict
-- StaffTeam: who works for you (D-101, docs/36-STAFF.md). Playtest
-- 2026-12-27: "there's not like a menu to see her name or to upgrade her".
-- Every worker is now a person: a name, a skin and a hair that belong
-- together and never change, picked from a hand-made cast of 8 for each job.
--
-- Nothing is saved: the pick comes from the owner's user id and the
-- worker's place in the team, so the server that draws the worker, the name
-- pill over them and the card in the Staff menu all say the same person, in
-- every session, and a friend's cinema has other people.
--
-- Pure and unit tested (tests/StaffTeam.spec.luau): no Roblox APIs. What a
-- job wears is in Shared/StaffOutfit.

local StaffTeam = {}

-- A job: "Cashier", "SnackWorker" or "Cleaner".
export type Role = string

export type Person = {
	name: string,
	hair: number, -- a Config.GuestOutfits.hair id; 0 = bald (a cap covers it)
	skin: number, -- 1 to 5, an index into Config.GuestOutfits.skinTones
}

-- A place in the team: `id` is its Config.Upgrades id (that upgrade's level
-- is this worker's level), `place` its number among those with its job.
export type Member = { id: string, role: Role, place: number }

-- The game's hairs that a hat sits well on (Config.GuestOutfits.hair has
-- three more: spikes and a bun that poke through one).
local SIDE_SHAVE = 3814474927 -- short, black
local PAL = 63690008 -- short, golden brown
local STRAIGHT = 376526888 -- long, blonde
local PONYTAIL = 376527350 -- long, black
local LONG_RED = 2956239660
local CHARMER = 376548738 -- short, brown
local AFRO = 7193450455 -- curly, black
local BALD = 0

local function person(name: string, hair: number, skin: number): Person
	return { name = name, hair = hair, skin = skin }
end

-- Names that go with the job: money at the booth, food at the snack bar,
-- brooms and dust for the cleaners. The Staff menu's card has room for 9
-- letters.
StaffTeam.CAST = table.freeze({
	Cashier = table.freeze({
		person("Penny", LONG_RED, 4),
		person("Bill", SIDE_SHAVE, 3),
		person("Tilly", PONYTAIL, 1),
		person("Buck", CHARMER, 2),
		person("Goldie", STRAIGHT, 1),
		person("Rich", PAL, 3),
		person("Dolly", AFRO, 5),
		person("Mark", BALD, 2),
	}),
	SnackWorker = table.freeze({
		person("Basil", AFRO, 4),
		person("Olive", PONYTAIL, 3),
		person("Frank", PAL, 1),
		person("Ginger", LONG_RED, 1),
		person("Pepper", SIDE_SHAVE, 5),
		person("Brie", STRAIGHT, 2),
		person("Colby", CHARMER, 2),
		person("Graham", BALD, 4),
	}),
	Cleaner = table.freeze({
		person("Dusty", CHARMER, 1),
		person("Misty", STRAIGHT, 3),
		person("Rusty", LONG_RED, 2),
		person("Sandy", PAL, 2),
		person("Buffy", AFRO, 3),
		person("Dash", SIDE_SHAVE, 4),
		person("Daisy", PONYTAIL, 1),
		person("Webb", BALD, 5),
	}),
} :: { [Role]: { Person } })

-- Everyone you can hire, in the Staff menu's order.
StaffTeam.MEMBERS = table.freeze({
	table.freeze({ id = "Cashier", role = "Cashier", place = 1 }),
	table.freeze({ id = "SnackWorker", role = "SnackWorker", place = 1 }),
	table.freeze({ id = "Cleaner", role = "Cleaner", place = 1 }),
} :: { Member })

-- Where a job reads the owner's id: each its own digit (base 8, the size of
-- a cast), so one player's cashier says nothing about their cleaner.
local DIGIT: { [Role]: number } = { Cashier = 0, SnackWorker = 1, Cleaner = 2 }
local PLACE_STEP = 3 -- to the next one with that job: 3 shares no factor with 8, so they are all different

local byId: { [string]: Member } = {}
for _, member in StaffTeam.MEMBERS do
	byId[member.id] = member
end

-- The place in the team that upgrade `id` hires; nil for any other upgrade.
function StaffTeam.member(id: string): Member?
	return byId[id]
end

-- Who works at each place, by its id, in the cinema of player `ownerUserId`:
-- always the same people for the same owner. Each has a hair nobody before
-- them has, as long as there is one left, so a small team never looks like
-- twins. The first ones of each job are picked first: more places later
-- never change who is there already.
function StaffTeam.team(ownerUserId: number): { [string]: Person }
	local seed = math.floor(math.abs(ownerUserId))
	local order: { Member } = table.clone(StaffTeam.MEMBERS)
	table.sort(order, function(a: Member, b: Member): boolean
		if a.place ~= b.place then
			return a.place < b.place
		end
		return DIGIT[a.role] < DIGIT[b.role]
	end)
	local team: { [string]: Person } = {}
	local hairs: { [number]: boolean } = {}
	local names: { [string]: boolean } = {}
	for _, member in order do
		local cast = StaffTeam.CAST[member.role]
		local size = #cast
		local first = seed // size ^ DIGIT[member.role] % size + (member.place - 1) * PLACE_STEP
		local pick: Person? = nil
		for step = 0, size - 1 do
			local candidate = cast[(first + step) % size + 1]
			if not names[candidate.name] then
				pick = pick or candidate -- everyone's hair is taken: this one anyway
				if not hairs[candidate.hair] then
					pick = candidate
					break
				end
			end
		end
		local chosen = pick or cast[1]
		team[member.id] = chosen
		hairs[chosen.hair] = true
		names[chosen.name] = true
	end
	return team
end

-- Who works at place `id` in the cinema of player `ownerUserId`.
function StaffTeam.person(ownerUserId: number, id: string): Person?
	return StaffTeam.team(ownerUserId)[id]
end

return StaffTeam
