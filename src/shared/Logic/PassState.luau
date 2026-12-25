--!strict
-- PassState: who has which gamepass (D-059, docs/26-GAMEPASSES.md). The
-- server keeps one State per player (Systems/Passes) and feeds in what
-- Roblox answers; these are the rules it decides by. Pure, so the unit
-- tests (tests/PassState.spec.luau) run them in Lune.
--
--   * A pass counts while Roblox's last answer said the player owns it, or
--     once a purchase was reported in this session (`bought`). Systems/
--     Passes reports one only in Studio, whose test purchases Roblox's
--     check never sees; live servers wait for the check itself, as the
--     purchase event alone can be faked.
--   * A check that failed (Roblox down, a timeout) changes nothing: it
--     never grants a pass and never takes one away. The next check decides.
--   * A free trial (Roblox, 2 December 2026) is "owned" while it runs and
--     not after; no event says it ended, which is why the server asks again
--     every Config.PASS_CHECK_SECONDS. Nothing a pass gives is saved.
--   * A pass with id 0 is a placeholder (not on Roblox yet): nobody owns it.
--   * A test can switch a pass on or off (/pass in Studio), over everything.

local PassState = {}

-- One gamepass. The same shape as Config.PassDef (the passes themselves
-- live in Config.Passes, with what each field means), so a list from the
-- Config passes straight in.
export type Def = {
	key: string,
	id: number,
	name: string,
	pitch: string,
	icon: string,
	mark: string?,
	badge: string?,
	price: number,
	cashMultiplier: number?,
}

export type State = {
	owned: { [string]: boolean }, -- Roblox's last answer, per pass key
	bought: { [string]: boolean }, -- a purchase Roblox reported this session
	forced: { [string]: boolean }, -- a test's /pass on or off
}

function PassState.new(): State
	return { owned = {}, bought = {}, forced = {} }
end

-- Whether `def` is not on Roblox yet (id 0), so nobody can own or buy it.
function PassState.isPlaceholder(def: Def): boolean
	return not (def.id > 0)
end

-- Whether the player has pass `key` now.
function PassState.has(state: State, key: string): boolean
	local forced = state.forced[key]
	if forced ~= nil then
		return forced
	end
	return state.bought[key] == true or state.owned[key] == true
end

-- Applies one ownership check: `ok` false when the call failed (then
-- `owns` is the error and nothing changes). Returns whether `has` changed.
function PassState.check(state: State, key: string, ok: boolean, owns: unknown): boolean
	if not ok or type(owns) ~= "boolean" then
		return false
	end
	local before = PassState.has(state, key)
	state.owned[key] = owns
	return PassState.has(state, key) ~= before
end

-- Roblox reported a purchase of pass `key` in this session (its purchase
-- window closed with "bought"). Returns whether `has` changed.
function PassState.bought(state: State, key: string): boolean
	local before = PassState.has(state, key)
	state.bought[key] = true
	return PassState.has(state, key) ~= before
end

-- A test switches pass `key` on (true), off (false), or back to what Roblox
-- says (nil). Returns whether `has` changed.
function PassState.force(state: State, key: string, on: boolean?): boolean
	local before = PassState.has(state, key)
	if on == nil then
		state.forced[key] = nil
	else
		state.forced[key] = on
	end
	return PassState.has(state, key) ~= before
end

-- Whether cashMultiplier's answer is final: every pass on Roblox that
-- multiplies cash has been answered for (by Roblox's check, a purchase or a
-- test), not just "nothing known yet". Placeholders (id 0) need no answer.
-- Offline earnings wait for it at a join (D-078), so 2x Cash doubles them
-- even when Roblox's first answer is slower than the save's load.
function PassState.cashKnown(defs: { Def }, state: State): boolean
	for _, def in defs do
		local key = def.key
		local known = state.owned[key] ~= nil or state.bought[key] ~= nil or state.forced[key] ~= nil
		if def.cashMultiplier and not PassState.isPlaceholder(def) and not known then
			return false
		end
	end
	return true
end

-- What every sale is multiplied by: the product of the cash multipliers of
-- the passes the player has (1 with none).
function PassState.cashMultiplier(defs: { Def }, state: State): number
	local multiplier = 1
	for _, def in defs do
		local each = def.cashMultiplier
		if each and PassState.has(state, def.key) then
			multiplier *= each
		end
	end
	return multiplier
end

-- The pass whose Roblox id is `id`, or nil (another game's pass, or junk).
-- Placeholders (id 0) never match.
function PassState.byId(defs: { Def }, id: unknown): Def?
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for _, def in defs do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- The pass called `key`, matched without caring about capitals ("doublecash"
-- finds DoubleCash: typed in a dev command), or nil.
function PassState.byKey(defs: { Def }, key: string): Def?
	local wanted = string.lower(key)
	for _, def in defs do
		if string.lower(def.key) == wanted then
			return def
		end
	end
	return nil
end

-- Why a pass list can't be used, or nil when it is fine: every key a
-- name of letters, each key and real id used once, ids whole numbers of 0
-- or more, and multipliers above 1.
function PassState.problem(defs: { Def }): string?
	local keys: { [string]: boolean } = {}
	local ids: { [number]: boolean } = {}
	for index, def in defs do
		if type(def.key) ~= "string" or not string.match(def.key, "^%a+$") then
			return `pass {index}: its key must be letters only`
		end
		if keys[def.key] then
			return `pass {def.key}: the key is used twice`
		end
		keys[def.key] = true
		if type(def.id) ~= "number" or def.id < 0 or def.id % 1 ~= 0 then
			return `pass {def.key}: its id must be a whole number, 0 until it exists`
		end
		if def.id > 0 then
			if ids[def.id] then
				return `pass {def.key}: its id is used twice`
			end
			ids[def.id] = true
		end
		local each = def.cashMultiplier
		if each ~= nil and not (each > 1) then
			return `pass {def.key}: a cash multiplier must be above 1`
		end
	end
	return nil
end

-- The Player attribute that mirrors pass `key` for that player's client.
function PassState.attribute(key: string): string
	return `Pass_{key}`
end

return PassState
