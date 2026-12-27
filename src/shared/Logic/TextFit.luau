--!strict
-- TextFit: how big words can be in a box (D-104, docs/14-UI-STYLE.md
-- section 3). Pure; tests/TextFit.spec.luau checks it.
--
-- Roblox scales every TextScaled label to its own box. In a list that makes
-- "Buy $40" half again as big as "Add $25,000" on the next key, and nobody
-- writes a menu like that. Ui/Kit.oneSize writes the words that do the same
-- job in one size, the biggest that fits all of them; this says what fits.

local TextFit = {}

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

return TextFit
