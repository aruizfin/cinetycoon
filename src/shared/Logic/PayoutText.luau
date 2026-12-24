--!strict
-- Pure helper: the "+$5" text that floats up after a sale (Decision D-018).

local PayoutText = {}

-- 1234567 -> "1,234,567". Rounds to a whole number first.
function PayoutText.withCommas(amount: number): string
	local whole = math.floor(math.abs(amount) + 0.5)
	local digits = tostring(whole)
	local groups: { string } = {}
	local first = #digits % 3
	if first > 0 then
		table.insert(groups, string.sub(digits, 1, first))
	end
	for index = first + 1, #digits, 3 do
		table.insert(groups, string.sub(digits, index, index + 2))
	end
	local text = table.concat(groups, ",")
	return if amount < 0 and whole > 0 then "-" .. text else text
end

-- "+$5", or "+$75 (x15)" when a rarity multiplier above 1 applied. With a
-- cash pass (`boost` 2: 2x Cash, D-059) it ends in "2X": "+$10 2X",
-- "+$150 (x15) 2X". The amount is already the doubled one.
function PayoutText.format(amount: number, multiplier: number, boost: number?): string
	local text = `+${PayoutText.withCommas(amount)}`
	if multiplier > 1 then
		text ..= ` (x{PayoutText.withCommas(multiplier)})`
	end
	if boost and boost > 1 then
		text ..= ` {PayoutText.withCommas(boost)}X`
	end
	return text
end

return PayoutText
