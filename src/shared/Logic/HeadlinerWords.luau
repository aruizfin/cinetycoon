--!strict
-- What the game says about its headliner (D-103; Logic/Headliner): the star
-- guest who only visits a cinema with enough cinema stars. A player should
-- know what he wants long before he comes, and why he came when he does, so
-- the banner of each star earned, the Cinema stars card, the goal's tag,
-- the statue's plaque and a notice in build mode all say it.
-- Pure: no Roblox APIs and no requires. tests/Headliner.spec.luau checks
-- that every line fits where it stands.

local HeadlinerWords = {}

-- How he stands with the cinema (Logic/Headliner.Status), as the server
-- shows it on the player ("Headliner"): anything else counts as "away".
export type Status = "away" | "coming" | "visits"

export type Star = {
	name: string, -- "Ciak Ciak Pellicano"
	stars: number, -- the cinema stars he wants
	status: Status,
}

function HeadlinerWords.statusOf(value: unknown): Status
	if value == "coming" then
		return "coming"
	elseif value == "visits" then
		return "visits"
	end
	return "away"
end

-- His last name: "Pellicano".
function HeadlinerWords.short(name: string): string
	return string.match(name, "(%S+)%s*$") or name
end

-- The banner for the cinema's star number `stars`; `percent` is its sales
-- bonus ("15%"). Nil once he visits: the banner says what it always said.
function HeadlinerWords.banner(star: Star, stars: number, percent: string): string?
	if star.status == "visits" then
		return nil
	elseif stars >= star.stars then
		-- The server may say "coming" a moment after the stars.
		return `Sales +{percent}. {star.name} is on the way!`
	elseif stars == star.stars - 1 then
		return `Sales +{percent}. One more star and {star.name} visits!`
	end
	return `Sales +{percent}. Earn {star.stars} stars and {star.name} visits!`
end

-- The notice in build mode while his first visit is on its way: he waits
-- until its owner has closed it (Logic/StarWait). Nil at any other time.
function HeadlinerWords.waits(star: Star): string?
	return if star.status == "coming" then `{star.name} is on the way! Press Done.` else nil
end

-- On his first visit his own banner says what brought him, after his name
-- (BoxOffice): "came for your 3 stars!". Short: with his name and what he
-- pays it is one line on a phone.
function HeadlinerWords.came(stars: number): string
	return `came for your {stars} stars!`
end

-- What the meter on the Cinema stars card leads to ("260 more for ..."):
-- "2 stars (+10%)", or "3 stars and the Pellicano!" for his.
function HeadlinerWords.reward(star: Star, next: number, percent: string): string
	local stars = if next == 1 then "1 star" else `{next} stars`
	if star.status == "away" and next == star.stars then
		return `{stars} and the {HeadlinerWords.short(star.name)}!`
	end
	return `{stars} (+{percent})`
end

-- His line on that card.
function HeadlinerWords.card(star: Star): string
	if star.status == "coming" then
		return `{star.name} is on the way!`
	elseif star.status == "visits" then
		return `{star.name} visits your cinema.`
	end
	return `{star.name} only visits {star.stars}-star cinemas.`
end

-- The tag on the goal that asks for his stars; nil once he comes.
function HeadlinerWords.pill(star: Star): string?
	return if star.status == "away" then HeadlinerWords.short(star.name) else nil
end

-- The strip on his statue's plaque, for the player who reads it. While he
-- is away it has their stars beside it, one place for each he wants.
function HeadlinerWords.plaque(status: Status): string
	if status == "coming" then
		return "ON THE WAY TO YOU!"
	elseif status == "visits" then
		return "A FAN OF YOUR CINEMA"
	end
	return "YOUR CINEMA"
end

return HeadlinerWords
