--!strict
-- TextFit: how big words can be in a box (D-104, docs/14-UI-STYLE.md
-- section 3). Pure; tests/TextFit.spec.luau checks it.
--
-- Roblox scales every TextScaled label to its own box. In a list that makes
-- "Buy $40" half again as big as "Add $25,000" on the next key, and nobody
-- writes a menu like that. Ui/Kit.oneSize writes the words that do the same
-- job in one size, the biggest that fits all of them; this says what fits.
-- And a line that is too long breaks at any word: "Pick something to build,
-- or tap what you built. Slide two / fingers to look around.", or "Hire a
-- Cashier in the Staff / menu." Ours end where a sentence does, or are about
-- as long as each other, so no word is left alone on the last one: `block`
-- for words that may be smaller (Ui/Kit.note and Kit.write), `lines` for
-- words of one size (notices, Kit.oneSize). And a card over words hides them
-- whole or not at all (`cover`).

local TextFit = {}

-- How much of a line's room words that are broken to fit it may take.
-- Roblox rounds a text's size up to a whole pixel of the screen (at 125%,
-- 14 px is drawn as 14.4), and a word that then no longer fits would stand
-- alone after all.
TextFit.LINE = 0.95

-- How much room each letter of Nunito at its heaviest takes, " " to "~", in
-- thousandths of the text's size (for Roblox that is the height of a line).
-- From the font file; the lighter Nunito is 2% narrower, so it fits too.
-- stylua: ignore
local LETTERS = {
	210, 199, 378, 440, 440, 707, 562, 197, 298, 298, 334, 440, 199, 326, 199, 256, --  !"#$%&'()*+,-./
	440, 440, 440, 440, 440, 440, 440, 440, 440, 440, 199, 199, 440, 440, 440, 350, -- 0123456789:;<=>?
	699, 559, 515, 504, 576, 450, 424, 548, 576, 229, 286, 522, 429, 648, 556, 592, -- @ABCDEFGHIJKLMNO
	496, 592, 518, 477, 472, 548, 544, 827, 512, 473, 458, 294, 256, 294, 440, 367, -- PQRSTUVWXYZ[\]^_
	293, 416, 455, 355, 455, 407, 295, 459, 444, 206, 210, 425, 255, 661, 444, 441, -- `abcdefghijklmno
	455, 455, 318, 364, 312, 441, 397, 636, 419, 397, 357, 321, 232, 321, 440, -- pqrstuvwxyz{|}~
}
local FIRST = 32 -- " "
local SPACE = LETTERS[1] / 1000
local OTHER = 0.6 -- a letter that is not in the list: as wide as the widest of them that we use ("…")

-- Rich text as it is drawn: without the tags that colour it.
function TextFit.plain(text: string): string
	return (string.gsub(text, "<[^>]*>", ""))
end

-- How wide `text` is on one line, in px per px of its size.
function TextFit.width(text: string): number
	local width = 0
	for _, code in utf8.codes(text) do
		local letter = LETTERS[code - FIRST + 1]
		width += if letter then letter / 1000 else OTHER
	end
	return width
end

-- The words of `text`, line break by line break: how wide each is.
local function measure(text: string): ({ { number } }, number)
	local lines: { { number } } = {}
	local widest = 0
	for _, line in string.split(text, "\n") do
		local words: { number } = {}
		for _, word in string.split(line, " ") do
			local width = TextFit.width(word)
			widest = math.max(widest, width)
			table.insert(words, width)
		end
		table.insert(lines, words)
	end
	return lines, widest
end

-- How many lines those words take, `room` px wide per px of their size: like
-- Roblox, each word goes on the line it still fits on.
local function count(lines: { { number } }, room: number): number
	local total = 0
	for _, words in lines do
		local taken = -1 -- nothing on this line yet
		total += 1
		for _, width in words do
			if taken < 0 then
				taken = width
			elseif taken + SPACE + width <= room then
				taken += SPACE + width
			else
				total += 1
				taken = width
			end
		end
	end
	return total
end

-- The biggest size, in whole px from `most` down to `least`, at which `text`
-- fits a box of `wide` x `tall` px, on as many lines as that takes and with
-- no word broken. `least` when nothing fits.
function TextFit.size(text: string, wide: number, tall: number, least: number, most: number): number
	local lines, widest = measure(text)
	local size = math.floor(math.min(most, tall))
	if widest > 0 then
		size = math.min(size, math.floor(wide / widest))
	end
	while size > least and count(lines, wide / size) * size > tall do
		size -= 1
	end
	return math.max(size, least)
end

-- Its sentences, each with the mark that ends it.
local function sentences(text: string): { string }
	local found: { string } = {}
	local from = 1
	while true do
		local _, gap = string.find(text, "[%.!?] ", from)
		if gap == nil then
			break
		end
		table.insert(found, string.sub(text, from, gap - 1))
		from = gap + 1
	end
	table.insert(found, string.sub(text, from))
	return found
end

-- The lines `text` takes, `room` px wide per px of its size.
local function wrap(text: string, room: number): { string }
	local lines: { string } = {}
	local line, taken = "", 0
	for _, word in string.split(text, " ") do
		local width = TextFit.width(word)
		if line == "" then
			line, taken = word, width
		elseif taken + SPACE + width <= room then
			line, taken = `{line} {word}`, taken + SPACE + width
		else
			table.insert(lines, line)
			line, taken = word, width
		end
	end
	table.insert(lines, line)
	return lines
end

local EVENER = 0.03 -- how much narrower each try at even lines is, of their room

-- The same number of lines, about as wide as each other: no last word alone
-- on the last one.
local function wrapEven(text: string, room: number): { string }
	local lines = wrap(text, room)
	if #lines == 1 or room <= 0 then
		return lines -- with no room at all, narrower by a share of it would never end
	end
	for narrower = room * (1 - EVENER), room / 2, -room * EVENER do
		local tried = wrap(text, narrower)
		if #tried > #lines then
			break
		end
		lines = tried
	end
	return lines
end

-- The same, but a sentence stays in one piece where it can.
local function wrapSentences(text: string, room: number): { string }
	local lines: { string } = {}
	local line = ""
	for _, sentence in sentences(text) do
		local longer = if line == "" then sentence else `{line} {sentence}`
		if TextFit.width(longer) <= room then
			line = longer
			continue
		end
		if line ~= "" then
			table.insert(lines, line)
			line = ""
		end
		if TextFit.width(sentence) <= room then
			line = sentence
		else
			for _, part in wrapEven(sentence, room) do
				table.insert(lines, part)
			end
		end
	end
	if line ~= "" then
		table.insert(lines, line)
	end
	return lines
end

export type Block = {
	size: number, -- the words' size, px
	text: string, -- the words, with a line break where each line ends
	wide: number, -- the room they take, px
	tall: number,
	fits: boolean, -- false: even at the smallest size there is no room for them
}

local WHOLE = 0.8 -- sentences stay in one piece unless that takes more lines, or makes the words smaller than this share

-- How `text` is written in a box of `wide` x `tall` px: the biggest size, in
-- whole px from `most` down to `least`, and where its lines end. `side` and
-- `over`: the room to keep at its ends, and over and under it, per px of its
-- size. A line break in `text` stays.
function TextFit.block(
	text: string,
	wide: number,
	tall: number,
	least: number,
	most: number,
	side: number?,
	over: number?
): Block
	local ends, edges = 2 * (side or 0), 2 * (over or 0)

	-- The biggest size at which `break_` leaves lines that fit, no more than
	-- `mostLines` of them.
	local function fit(break_: (text: string, room: number) -> { string }, mostLines: number): (Block, number)
		local size = math.floor(most)
		while true do
			local room = math.max(wide / size - ends, 0)
			local lines: { string } = {}
			for _, part in string.split(text, "\n") do
				local broken = break_(part, room)
				table.move(broken, 1, #broken, #lines + 1, lines)
			end
			local widest = 0
			for _, line in lines do
				widest = math.max(widest, TextFit.width(line))
			end
			local fits = widest <= room and #lines <= mostLines and (#lines + edges) * size <= tall
			if size <= least or fits then
				local broken = table.concat(lines, "\n")
				return { size = size, text = broken, wide = widest * size, tall = #lines * size, fits = fits },
					#lines
			end
			size -= 1
		end
	end

	local even, lines = fit(wrapEven, math.huge)
	local whole = fit(wrapSentences, lines)
	return if whole.fits and whole.size >= even.size * WHOLE then whole else even
end

-- `text` in lines of at most `room` px per px of its size: on no more of them
-- than it needs. A sentence stays in one piece where that takes no more
-- lines; else they are about as long as each other. A line break in `text`
-- stays.
function TextFit.lines(text: string, room: number): string
	local lines: { string } = {}
	for _, part in string.split(text, "\n") do
		local even, whole = wrapEven(part, room), wrapSentences(part, room)
		local broken = if #whole <= #even then whole else even
		table.move(broken, 1, #broken, #lines + 1, lines)
	end
	return table.concat(lines, "\n")
end

-- Rich text with the line breaks of `broken`, which is the same words
-- without their tags (`plain`) in lines.
function TextFit.carry(rich: string, broken: string): string
	if #TextFit.plain(rich) ~= #broken then
		return rich -- not the same words
	end
	local parts: { string } = {}
	local from, at = 1, 1
	while true do
		local first, last = string.find(rich, "<[^>]*>", from)
		local words = (first or #rich + 1) - from -- up to the next tag
		table.insert(parts, string.sub(broken, at, at + words - 1))
		at += words
		if first == nil or last == nil then
			break
		end
		table.insert(parts, string.sub(rich, first, last))
		from = last + 1
	end
	return table.concat(parts)
end

-- Where a card `tall` px high stands that may come down on words: its top
-- edge. At `usual` while it leaves them alone there, else right over their
-- middle. Half over them it cuts the letters in two, like a notice on the
-- sign of a menu did on an iPhone 7 (seen in Studio, 2026-12-27).
function TextFit.cover(usual: number, tall: number, wordsTop: number, wordsBottom: number): number
	if usual + tall <= wordsTop or usual >= wordsBottom then
		return usual
	end
	return math.max(usual, (wordsTop + wordsBottom - tall) / 2)
end

return TextFit
