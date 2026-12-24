--!strict
-- SettingsRules: the player's settings (docs/05-UI.md section 8): what each
-- one holds, its default, and what the server accepts.
--
--   sounds        how loud the game's sounds are, 0 (off) to 10 (as the game
--                 is mixed), in steps of 10%. Default 10.
--   music         how loud the music is (the lobby's tracks and each film's
--                 sting and score, D-063), the same 0 to 10. Default 10. At
--                 0 no music plays at all (players who stream or play their
--                 own music).
--   effects       "full", or "low": no particles and no coin bursts.
--   otherCinemas  "show", or "hide": other players' guests are not drawn on
--                 your screen (the cheapest big win on a weak phone).
--
-- A new setting needs no save version: `clean` keeps the known ones and
-- the rest come from their defaults (music came that way, without one).
--
-- Pure and shared: the server checks every RequestSetting with `check`, the
-- client reads values through `value`. Settings change only what one
-- player's own screen draws and plays; they never touch money.

local SettingsRules = {}

export type Value = number | string
export type Saved = { [string]: Value }
export type Rule = {
	kind: "volume" | "choice",
	default: Value,
	choices: { string }?, -- a choice's options, in the order the panel shows them
}

-- Volume levels: 0 is off, STEPS is the game's own mix.
SettingsRules.STEPS = 10

-- The panel's rows, top to bottom.
SettingsRules.ORDER = table.freeze({ "sounds", "music", "effects", "otherCinemas" })

local RULES: { [string]: Rule } = {
	sounds = { kind = "volume", default = 10 },
	music = { kind = "volume", default = 10 },
	effects = { kind = "choice", default = "full", choices = table.freeze({ "full", "low" }) },
	otherCinemas = { kind = "choice", default = "show", choices = table.freeze({ "show", "hide" }) },
}
for _, rule in RULES do
	table.freeze(rule)
end
SettingsRules.RULES = table.freeze(RULES)

-- The Player attribute the server mirrors a setting onto ("Setting_sounds").
function SettingsRules.attribute(key: string): string
	return `Setting_{key}`
end

-- What to save when a client asks to set `key` to `value`, or nil when that
-- is not allowed (an unknown key, a wrong type, a volume that is not a whole
-- step from 0 to STEPS, a choice that is not one of the options).
function SettingsRules.check(key: unknown, value: unknown): Value?
	if type(key) ~= "string" then
		return nil
	end
	local rule = RULES[key]
	if rule == nil then
		return nil
	end
	if rule.kind == "volume" then
		-- NaN and infinities fail `% 1 == 0`; -0 is saved as 0.
		if type(value) ~= "number" or value % 1 ~= 0 or value < 0 or value > SettingsRules.STEPS then
			return nil
		end
		return if value == 0 then 0 else value
	end
	local choices = rule.choices
	if type(value) ~= "string" or choices == nil then
		return nil
	end
	for _, choice in choices do
		if choice == value then
			return choice
		end
	end
	return nil
end

-- The saved settings worth keeping: every known key with an allowed value.
-- Junk (a broken save, a setting this version does not know) is dropped.
function SettingsRules.clean(saved: unknown): Saved
	local kept: Saved = {}
	if type(saved) ~= "table" then
		return kept
	end
	for key in RULES do
		local value = SettingsRules.check(key, (saved :: any)[key])
		if value ~= nil then
			kept[key] = value
		end
	end
	return kept
end

-- A setting's value: the saved one when it is allowed, else its default.
function SettingsRules.value(saved: unknown, key: string): Value
	local rule = RULES[key]
	assert(rule, `unknown setting {key}`)
	if type(saved) == "table" then
		local value = SettingsRules.check(key, (saved :: any)[key])
		if value ~= nil then
			return value
		end
	end
	return rule.default
end

-- A volume level as a loudness factor: 0 to 1 (1 = the game's own mix).
-- Anything that is not an allowed level counts as the game's own mix.
function SettingsRules.volume(level: unknown): number
	local allowed = SettingsRules.check("sounds", level)
	if type(allowed) ~= "number" then
		return 1
	end
	return allowed / SettingsRules.STEPS
end

return table.freeze(SettingsRules)
