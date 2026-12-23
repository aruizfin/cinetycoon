--!strict
-- CinemaName: the rules for the name a player gives their cinema (D-058,
-- docs/27-CINEMA-NAMES.md). [MVP]
--
-- The name goes on the cinema's marquee sign, which everyone on the server
-- reads, so the server is the only judge (Systems/CinemaNames): it cleans
-- the name with these rules, runs Roblox's text filter on it for everyone,
-- and keeps it only when the filter changes nothing. The naming card
-- (Ui/NameCard) runs the same rules as you type, so most problems show at
-- once, without a trip to the server.
--
-- A name is 3 to 24 characters: letters (A to Z and the accented Latin
-- letters, such as ñ, é, ü, ç, ł), digits, spaces and ' & - ! ? . , : ¡ ¿.
-- It needs a letter and has 4 digits at most (no phone numbers or codes on
-- a sign). No # (the filter's mark), no < > (rich text), no emoji (the
-- sign's font). Spaces at the ends go and a run of spaces becomes one; a
-- phone's curly ’ becomes '. Short names in a small alphabet keep a sign a
-- name, not a message board: games whose signs carried chats have been
-- limited or taken down (docs/27-CINEMA-NAMES.md, section 4).
--
-- Pure: tests/CinemaName.spec.luau.

local CinemaName = {}

CinemaName.MIN_LENGTH = 3 -- characters, spaces between words included
CinemaName.MAX_LENGTH = 24
CinemaName.MAX_DIGITS = 4
-- A request longer than this, in bytes, is refused before any other work:
-- 24 characters are 48 bytes at most.
CinemaName.MAX_BYTES = 256
-- Seconds between two renames. Roblox's own "temporary text limits" allow
-- one sign a minute in a game it caught chatting through signs.
CinemaName.RENAME_SECONDS = 60

-- Why a name was not taken. The first ones come from the rules, the rest
-- from the server: "filtered" (Roblox's text filter hid part of it), "busy"
-- (the filter could not answer: try again), "wait" (renamed less than
-- RENAME_SECONDS ago), "slow" (asked again too soon).
export type Problem =
	"empty"
	| "short"
	| "long"
	| "chars"
	| "letters"
	| "digits"
	| "filtered"
	| "busy"
	| "wait"
	| "slow"

-- What the card says while nothing is wrong.
CinemaName.HINT = "Everyone sees this name on your sign."

local MESSAGES: { [string]: string } = {
	empty = "Type a name for your cinema.",
	short = `Too short: {CinemaName.MIN_LENGTH} letters at least.`,
	long = `Too long: {CinemaName.MAX_LENGTH} letters at most.`,
	chars = "Use letters, numbers, spaces and ' & - ! ? . , :",
	letters = "Put a letter in it.",
	digits = `{CinemaName.MAX_DIGITS} numbers at most.`,
	filtered = "Roblox's filter blocked that name. Try another!",
	busy = "Couldn't check that name. Try again!",
	wait = "You can rename it again in a minute.",
	slow = "One moment...",
}

-- Typed instead of the characters the rules take.
local SWAPS: { [number]: number } = {
	[0x2018] = 0x27, -- ‘
	[0x2019] = 0x27, -- ’ (phones type it for ')
	[0x02BC] = 0x27, -- ʼ
	[0x00B4] = 0x27, -- ´
	[0x0060] = 0x27, -- `
	[0x2010] = 0x2D, -- ‐
	[0x2011] = 0x2D, -- non-breaking hyphen
	[0x2013] = 0x2D, -- –
	[0x2014] = 0x2D, -- —
}

-- Count as a space: a run of them is one, at the ends none.
local SPACES: { [number]: true } = {
	[0x09] = true, -- tab (a paste)
	[0x20] = true,
	[0xA0] = true, -- no-break space
	[0x2002] = true,
	[0x2003] = true,
	[0x2007] = true,
	[0x2009] = true,
	[0x202F] = true,
	[0x3000] = true,
}

-- Invisible characters, dropped: a paste may carry them, and they could
-- split a word for the filter.
local INVISIBLE: { [number]: true } = {
	[0x200B] = true,
	[0x200C] = true,
	[0x200D] = true,
	[0x2060] = true,
	[0xFEFF] = true,
}

local PUNCTUATION: { [number]: true } = {
	[0x27] = true, -- '
	[0x26] = true, -- &
	[0x2D] = true, -- -
	[0x21] = true, -- !
	[0x3F] = true, -- ?
	[0x2E] = true, -- .
	[0x2C] = true, -- ,
	[0x3A] = true, -- :
	[0xA1] = true, -- ¡
	[0xBF] = true, -- ¿
}

-- A to Z, a to z, and the letters of Latin-1 and Latin Extended-A
-- (À to ÿ less × and ÷, Ā to ſ).
local function isLetter(code: number): boolean
	return (code >= 0x41 and code <= 0x5A)
		or (code >= 0x61 and code <= 0x7A)
		or (code >= 0xC0 and code <= 0x17F and code ~= 0xD7 and code ~= 0xF7)
end

local function isDigit(code: number): boolean
	return code >= 0x30 and code <= 0x39
end

-- The name a cinema has until its owner picks one (Roblox moderates
-- display names, so it needs no filter).
function CinemaName.default(displayName: string): string
	return `{displayName}'s Cinema`
end

-- `raw` as a name: spaces tidied, curly quotes straightened, invisible
-- characters dropped. Returns the name, or nil and why it can't be one.
-- `raw` may be anything (a remote's argument, a save).
function CinemaName.clean(raw: unknown): (string?, Problem?)
	if type(raw) ~= "string" then
		return nil, "empty"
	end
	if #raw > CinemaName.MAX_BYTES then
		return nil, "long"
	end
	if utf8.len(raw) == nil then
		return nil, "chars" -- not UTF-8
	end
	local parts: { string } = {}
	local count, letters, digits = 0, 0, 0
	local space = false -- a space waits for the next word
	for _, typed in utf8.codes(raw) do
		local code = SWAPS[typed] or typed
		if SPACES[code] then
			space = count > 0
		elseif not INVISIBLE[code] then
			local letter = isLetter(code)
			local digit = isDigit(code)
			if not (letter or digit or PUNCTUATION[code]) then
				return nil, "chars"
			end
			if space then
				table.insert(parts, " ")
				count += 1
				space = false
			end
			table.insert(parts, utf8.char(code))
			count += 1
			if letter then
				letters += 1
			elseif digit then
				digits += 1
			end
		end
	end
	if count == 0 then
		return nil, "empty"
	elseif count < CinemaName.MIN_LENGTH then
		return nil, "short"
	elseif count > CinemaName.MAX_LENGTH then
		return nil, "long"
	elseif letters == 0 then
		return nil, "letters"
	elseif digits > CinemaName.MAX_DIGITS then
		return nil, "digits"
	end
	return table.concat(parts), nil
end

-- What the naming card's box starts with: the cinema's own name while its
-- sign shows it, else nothing (the box's placeholder asks for a name). Never
-- the default: a display name can make it longer than a name may be, or
-- hold characters a name can't, so the card opened cut off and in red (the
-- PR 59 Studio test).
function CinemaName.startText(shown: string, named: boolean, displayName: string): string
	if named and shown ~= CinemaName.default(displayName) and CinemaName.clean(shown) == shown then
		return shown
	end
	return ""
end

-- What Roblox's text filter made of `name` for everyone (nil when it could
-- not answer). Nil when the name can go on the sign: the filter changed
-- nothing. An empty answer is a filter that failed, not a name it hid.
function CinemaName.judge(name: string, filtered: string?): Problem?
	if filtered == nil or filtered == "" then
		return "busy"
	elseif filtered ~= name then
		return "filtered"
	end
	return nil
end

-- Whole seconds left before a cinema renamed at `renamedAt` (nil: not this
-- session) can be renamed again, at time `now` (same clock).
function CinemaName.waitLeft(renamedAt: number?, now: number): number
	if renamedAt == nil then
		return 0
	end
	return math.max(0, math.ceil(CinemaName.RENAME_SECONDS - (now - renamedAt)))
end

-- `text` cut to the longest a name can be, in characters (the card's text
-- box has no limit of its own). Spaces count: a run of them may still be
-- tidied into one.
function CinemaName.clamp(text: string): string
	local length = utf8.len(text)
	if length == nil or length <= CinemaName.MAX_LENGTH then
		return text
	end
	local cut = utf8.offset(text, CinemaName.MAX_LENGTH + 1)
	return if cut then string.sub(text, 1, cut - 1) else text
end

-- Characters in `text` (bytes, if it is not UTF-8).
function CinemaName.length(text: string): number
	return utf8.len(text) or #text
end

-- What the card says about `problem`. `seconds`: how long until a rename
-- (problem "wait").
function CinemaName.message(problem: Problem, seconds: number?): string
	if problem == "wait" and seconds and seconds > 0 then
		return `You can rename it again in {math.ceil(seconds)} s.`
	end
	return MESSAGES[problem] or MESSAGES.busy
end

-- Whether `value` is a Problem the card knows (a reply from the server).
function CinemaName.isProblem(value: unknown): boolean
	return type(value) == "string" and MESSAGES[value] ~= nil
end

return CinemaName
