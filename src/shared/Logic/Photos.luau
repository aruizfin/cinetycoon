--!strict
-- The photos of the creatures who came to a cinema (D-103, "Catch it on
-- camera"; docs/38-STAR-PHOTOS.md). [Release]
-- Pure: no Roblox APIs and no requires. The server keeps them in the save
-- (`photos`, one per species, Systems/Photos) and writes them on the player
-- (`encode`), so every screen can draw everybody's Star Wall (`decode`).
-- tests/Photos.spec.luau checks the rules:
--
--   1. One photo a species: the best one. An equal one takes its place, so
--      the wall shows the newest; a worse one never does.
--   2. A star comes back, so its photo goes on growing. With a perfect photo
--      on the wall, the next one makes the star sign it. The frame turns
--      silver at `silverVisits` visits and gold at `goldVisits`, with a
--      camera or without.
--   3. A Mythic's frame is gold from the start: nobody waits for 10 of them.
--   4. A Rare or an Epic is one tap: no stars to rate, always in wood.
--   5. A visit is a ticket sold: who only stood outside didn't come.
--   6. The camera comes with the first star. Until then nobody asks for a
--      Rare's photo: a new player's first minutes are about selling tickets.

local Photos = {}

export type Photo = {
	stars: number, -- its best photo's, 1 to 3; 0: it came, but there is no photo of it yet
	visits: number, -- how many times it came (tickets sold to it)
	action: string?, -- the move in the picture; nil: it just stands there
	at: number?, -- how many seconds into the move
	signed: boolean?, -- the star signed it
}

export type Album = { [string]: Photo } -- by species

-- Same shape as Config.Photos (the rest of it is Logic/PhotoStop's).
export type Rules = {
	silverVisits: number,
	goldVisits: number,
	appealPerStar: number,
}

-- What a visit's photo is for: the first one, a better one, its signature,
-- or only for fun.
export type Goal = "first" | "better" | "sign" | "fun"

-- What a photo did to the wall.
export type Outcome = "new" | "better" | "signed" | "same" | "worse"

export type Frame = "wood" | "silver" | "gold"

-- What this module needs of a photo just taken (Logic/PhotoStop.Shot).
export type Shot = { stars: number, action: string?, at: number }

local PERFECT = 3
local MOST_VISITS = 9999

function Photos.goal(photo: Photo?): Goal
	if photo == nil or photo.stars < 1 then
		return "first"
	elseif photo.stars < PERFECT then
		return "better"
	end
	return if photo.signed then "fun" else "sign"
end

local function entry(album: Album, species: string): Photo
	local known = album[species]
	if known then
		return known
	end
	local photo: Photo = { stars = 0, visits = 0 }
	album[species] = photo
	return photo
end

-- It came: it bought a ticket. Returns its photo's entry.
function Photos.visit(album: Album, species: string): Photo
	local photo = entry(album, species)
	photo.visits = math.min(photo.visits + 1, MOST_VISITS)
	return photo
end

-- A visit's best photo goes on the wall, or doesn't (rules 1 and 2).
function Photos.keep(album: Album, species: string, shot: Shot): Outcome
	local photo = entry(album, species)
	local before = photo.stars
	local signs = Photos.goal(photo) == "sign"
	if shot.stars >= before then
		photo.stars = math.clamp(shot.stars, 1, PERFECT)
		photo.action = shot.action
		photo.at = if shot.action then shot.at else nil
	end
	if signs then
		photo.signed = true
		return "signed"
	elseif before < 1 then
		return "new"
	elseif shot.stars > before then
		return "better"
	end
	return if shot.stars == before then "same" else "worse"
end

-- The frame round a photo (rules 2 to 4).
function Photos.frame(photo: Photo, rarity: string, rules: Rules): Frame
	if rarity == "Mythic" then
		return "gold"
	elseif rarity ~= "Legendary" then
		return "wood"
	elseif photo.visits >= rules.goldVisits then
		return "gold"
	end
	return if photo.visits >= rules.silverVisits then "silver" else "wood"
end

-- Has a star come yet (rule 6)? `isStar` says which species are stars.
function Photos.metStar(album: Album, isStar: (species: string) -> boolean): boolean
	for species, photo in album do
		if (photo.visits > 0 or photo.stars > 0) and isStar(species) then
			return true
		end
	end
	return false
end

-- How many species have their photo on the wall.
function Photos.count(album: Album): number
	local count = 0
	for _, photo in album do
		if photo.stars > 0 then
			count += 1
		end
	end
	return count
end

-- What the photos add to a cinema's appeal while its Star Wall stands.
function Photos.appeal(album: Album, rules: Rules): number
	local stars = 0
	for _, photo in album do
		stars += photo.stars
	end
	return stars * rules.appealPerStar
end

-- AS ONE LINE OF TEXT ------------------------------------------------------
-- "species,stars,visits,move,second,signed;...": the player attribute every
-- screen reads. In the species' order, so it only changes when a photo does.

function Photos.encode(album: Album): string
	local names: { string } = {}
	for species in album do
		table.insert(names, species)
	end
	table.sort(names)
	local lines: { string } = {}
	for _, species in names do
		local photo = album[species]
		table.insert(
			lines,
			string.format(
				"%s,%d,%d,%s,%.2f,%d",
				species,
				photo.stars,
				photo.visits,
				photo.action or "",
				photo.at or 0,
				if photo.signed then 1 else 0
			)
		)
	end
	return table.concat(lines, ";")
end

-- Anything that can't be read is left out.
function Photos.decode(text: unknown): Album
	local album: Album = {}
	if type(text) ~= "string" then
		return album
	end
	for _, line in string.split(text, ";") do
		local bits = string.split(line, ",")
		local stars, visits = tonumber(bits[2]), tonumber(bits[3])
		if #bits == 6 and bits[1] ~= "" and stars and visits then
			album[bits[1]] = {
				stars = stars,
				visits = visits,
				action = if bits[4] ~= "" then bits[4] else nil,
				at = if bits[4] ~= "" then tonumber(bits[5]) else nil,
				signed = if bits[6] == "1" then true else nil,
			}
		end
	end
	return album
end

-- A save's photos, made safe to use: whole numbers in range, nothing else.
-- Returns a new album.
function Photos.clean(raw: unknown): Album
	local album: Album = {}
	if type(raw) ~= "table" then
		return album
	end
	local function whole(value: unknown, most: number): number
		if type(value) ~= "number" or value ~= value then
			return 0
		end
		return math.clamp(math.floor(value), 0, most)
	end
	for species, saved in raw :: { [unknown]: unknown } do
		if type(species) ~= "string" or string.match(species, "^%a+$") == nil or type(saved) ~= "table" then
			continue
		end
		local photo = saved :: { [string]: unknown }
		local action = photo.action
		local at = photo.at
		local moves = type(action) == "string" and string.match(action, "^%a+$") ~= nil
		album[species] = {
			stars = whole(photo.stars, PERFECT),
			visits = whole(photo.visits, MOST_VISITS),
			action = if moves then action :: string else nil,
			at = if moves and type(at) == "number" and at == at then math.clamp(at, 0, 10) else nil,
			signed = if photo.signed == true then true else nil,
		}
	end
	return album
end

return Photos
