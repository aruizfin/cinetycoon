--!strict
-- Everything the game says about photos of star guests (D-103, "Catch it on
-- camera"; docs/38-STAR-PHOTOS.md). [Release]
-- Pure: no Roblox APIs and no requires; the kinds below are the ones of
-- Logic/Photos and Logic/PhotoStop. tests/PhotoWords.spec.luau checks that
-- every line fits where it stands and that every creature has its words.
--
-- Names: a creature's full name is three words ("Glu Glu Tricheco"). Its
-- cry, the first two, is short enough for a phone and is what it signs its
-- photo with. A Mythic's name is two words ("Golden Pellicano"), all of it
-- is said.

local PhotoWords = {}

export type Goal = "first" | "better" | "sign" | "fun"
export type Outcome = "new" | "better" | "signed" | "same" | "worse"
export type Verdict = "perfect" | "early" | "late" | "other" | "still"
export type Frame = "wood" | "silver" | "gold"

-- The rest of what a line depends on (Logic/Photos.Photo).
export type Photo = { stars: number, visits: number, signed: boolean? }
export type Rules = { silverVisits: number, goldVisits: number }

local PERFECT = 3

local function plural(count: number, one: string, many: string): string
	return if count == 1 then `1 {one}` else `{count} {many}`
end

-- "Glu Glu" of "Glu Glu Tricheco"; "Golden Pellicano" stays whole.
function PhotoWords.short(name: string): string
	return string.match(name, "^(%a+ %a+) %a") or name
end

-- THE INVITATION -------------------------------------------------------------
-- The star stands on its mark: a card at the bottom of the screen.

function PhotoWords.invite(name: string): string
	return `{PhotoWords.short(name)} poses for you!`
end

-- The same while the player builds or reads a menu: a small notice to tap,
-- over what they are looking at.
function PhotoWords.notice(name: string): string
	return `Take {PhotoWords.short(name)}'s photo!`
end

-- What this visit's photo is for.
function PhotoWords.inviteLine(goal: Goal): string
	if goal == "first" then
		return "Take a photo for your Star Wall."
	elseif goal == "better" then
		return "Try for a better photo."
	elseif goal == "sign" then
		return "One more photo and it signs yours."
	end
	return "Your photo is signed. One more for fun?"
end

-- The star went on in the very moment its owner came.
function PhotoWords.missed(name: string): string
	return `{PhotoWords.short(name)} had to go. Next time!`
end

-- THE CAMERA -----------------------------------------------------------------

function PhotoWords.left(count: number): string
	return if count <= 0 then "No photos left" else plural(count, "photo left", "photos left")
end

-- What a photo caught, over the picture right after it.
function PhotoWords.verdict(verdict: Verdict): string
	if verdict == "perfect" then
		return "Perfect!"
	elseif verdict == "early" then
		return "Too early!"
	elseif verdict == "late" then
		return "Too late!"
	elseif verdict == "other" then
		return "Cute! But wait for it."
	end
	return "Wait for its move!"
end

-- THE CARD AFTERWARDS ----------------------------------------------------------

-- `first`: the player had no photo at all before this one.
function PhotoWords.title(outcome: Outcome, stars: number, first: boolean?): string
	if outcome == "signed" then
		return "It signed your photo!"
	elseif stars >= PERFECT then
		return "Perfect photo!"
	elseif outcome == "new" then
		return if first then "Your first photo!" else "A new photo!"
	elseif outcome == "better" then
		return "Better photo!"
	end
	return "Nice photo!"
end

-- Where it goes. `stands`: the player's Star Wall stands in the cinema.
function PhotoWords.outcome(outcome: Outcome, stands: boolean): string
	if not stands then
		return "Hang it on your Star Wall!"
	elseif outcome == "new" then
		return "It's on your Star Wall now!"
	elseif outcome == "better" or outcome == "same" then
		return "It takes the old one's place."
	elseif outcome == "signed" then
		return "See it on your Star Wall."
	end
	return "Your best one stays on the wall."
end

-- What the next visit of a star can bring; nil when there is nothing left,
-- and for a Rare or an Epic, whose one photo is all there is. Two lines of
-- one length: left alone, the last word of one often stands by itself.
function PhotoWords.nextTime(photo: Photo, rarity: string, rules: Rules): string?
	if rarity ~= "Legendary" and rarity ~= "Mythic" then
		return nil
	elseif photo.stars < PERFECT then
		return "Next time: catch its big\nmoment for 3 stars!"
	elseif not photo.signed then
		return "Next time: one more photo\nand it signs."
	elseif rarity == "Mythic" then
		return nil -- its frame is gold from the start
	elseif photo.visits < rules.silverVisits then
		return `{rules.silverVisits} visits turn its frame silver.`
	elseif photo.visits < rules.goldVisits then
		return `{rules.goldVisits} visits turn its frame gold.`
	end
	return nil
end

-- Its frame turned: a toast.
function PhotoWords.framed(name: string, frame: Frame, visits: number): string
	return `{PhotoWords.visits(visits)}! {PhotoWords.short(name)}'s frame turned {frame}.`
end

-- ON THE STAR WALL -------------------------------------------------------------

-- Beside a star's photo: how often it came.
function PhotoWords.visits(count: number): string
	return plural(count, "visit", "visits")
end

-- Under an empty frame. `wants`: the cinema stars it wants before it ever
-- comes (the headliner, Logic/Headliner), if it does; `oneIn`: a Mythic is
-- one guest in this many.
function PhotoWords.empty(photo: Photo?, wants: number?, oneIn: number?): string
	if photo and photo.visits > 0 then
		return "No photo yet"
	elseif wants then
		return `Wants a {wants}-star cinema`
	elseif oneIn then
		return `1 guest in {PhotoWords.thousands(oneIn)}`
	end
	return "Not met yet"
end

-- "4,000"
function PhotoWords.thousands(value: number): string
	local digits = tostring(math.floor(value + 0.5))
	local out = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

function PhotoWords.plate(count: number, total: number): string
	return if count >= total then `All {total} photos!` else `{count} of {total} photos`
end

-- What a star writes on its photo: its cry.
function PhotoWords.signature(name: string): string
	return `{PhotoWords.short(name)}!`
end

return PhotoWords
