--!strict
-- HudReveal: which of the HUD's buttons a new player sees (D-100,
-- docs/37-EARLY-GAME.md). [MVP]
--
-- A new cinema opened with every button on screen: Build, Upgrades, Staff,
-- Shop and the stars chip, before its owner had sold a ticket ("a lot of
-- things that I'm seeing, and I can't understand what's happening", Andres's
-- playtest of 2026-12-27). Now the screen starts with your cash and the
-- settings gear, and each button comes in when you first need it:
--
--   Upgrades  the guide's upgrade step, once you can afford one
--   Build     the guide's build step, once you can afford a seat
--   Staff     the first goal that wants somebody hired
--   Stars     the first goal that wants decorations, or your first star
--   Shop      a while later, when nothing else is new
--
-- Skipping the guide brings Upgrades and Build at once. Somebody who never
-- gets to those goals sees every button all the same, a number of tickets
-- sold later (`Rules`), and a save from before D-100 has sold more than that.
-- A button that came in stays: HudController keeps it. Pure:
-- tests/HudReveal.spec.luau checks it.

local HudReveal = {}

export type Name = "Upgrades" | "Build" | "Staff" | "Shop" | "Stars"

export type Rules = {
	staffFrom: number, -- tickets sold when Staff comes in at the latest
	shopFrom: number,
	starsFrom: number,
}

export type Facts = {
	tickets: number?, -- sold in all; nil while the save isn't in
	-- The new-player guide's step now (Logic/Tutorial), "over" when it is
	-- done, skipped or not needed, nil while the client doesn't know yet.
	guide: string?,
	guideReady: boolean, -- that step can be done now
	upgrades: boolean, -- an upgrade is owned
	hired: boolean, -- somebody works here
	stars: number, -- the cinema's stars
	goal: number, -- the place in the chain of the goal shown now (0: not known yet)
	staffGoal: number, -- the place of the first goal that wants somebody hired
	starsGoal: number, -- the place of the first goal that wants decorations
}

local NAMES: { Name } = { "Build", "Upgrades", "Staff", "Shop", "Stars" }
HudReveal.NAMES = table.freeze(NAMES)

-- Whether the guide is out of the way: over, or it never came (a client
-- that doesn't know by the time a ticket is sold shows everything).
local function guideOver(facts: Facts, tickets: number): boolean
	return facts.guide == "over" or (facts.guide == nil and tickets > 0)
end

-- Whether `name` belongs on screen now.
function HudReveal.shows(name: Name, facts: Facts, rules: Rules): boolean
	local tickets = facts.tickets
	if tickets == nil then
		return false
	end
	local over = guideOver(facts, tickets)
	if name == "Upgrades" then
		return over
			or facts.upgrades
			or facts.guide == "build"
			or (facts.guide == "upgrade" and facts.guideReady)
	elseif name == "Build" then
		return over or (facts.guide == "build" and facts.guideReady)
	elseif name == "Staff" then
		return facts.hired or (over and (facts.goal >= facts.staffGoal or tickets >= rules.staffFrom))
	elseif name == "Stars" then
		return over and (facts.stars > 0 or facts.goal >= facts.starsGoal or tickets >= rules.starsFrom)
	end
	return over and tickets >= rules.shopFrom
end

return HudReveal
