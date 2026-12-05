--!strict
-- Format: money as players read it (docs/05-UI.md section 4.1). The cash
-- pill and the prices in the panels use it, so they always match. Pure and
-- unit tested (tests/Format.spec.luau).
--
--   12,450   below 100,000: every digit, with commas
--   124.5K   from 100,000: one decimal at most, then K, M, B, T
--
-- The "+$" pop-ups use PayoutText, which writes every digit like the first
-- row: the same text for any sale below $100,000 (every sale in the MVP).

local Format = {}

local SHORT_FROM = 100000

type Unit = { size: number, suffix: string }

-- Largest first.
local UNITS: { Unit } = {
	{ size = 1e12, suffix = "T" },
	{ size = 1e9, suffix = "B" },
	{ size = 1e6, suffix = "M" },
	{ size = 1e3, suffix = "K" },
}

-- 1234567 -> "1,234,567" (a whole, non-negative number).
local function withCommas(whole: number): string
	local digits = string.format("%.0f", whole)
	local groups: { string } = {}
	local first = #digits % 3
	if first > 0 then
		table.insert(groups, string.sub(digits, 1, first))
	end
	for index = first + 1, #digits, 3 do
		table.insert(groups, string.sub(digits, index, index + 2))
	end
	return table.concat(groups, ",")
end

-- 124.5 -> "124.5", 100.0 -> "100".
local function oneDecimal(value: number): string
	if value == math.floor(value) then
		return string.format("%.0f", value)
	end
	return string.format("%.1f", value)
end

-- Cash as the HUD shows it: "12,450", "124.5K", "1.2M". Rounds to whole
-- dollars first; anything that is not a real number shows as "0".
function Format.cash(amount: number): string
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return "0"
	end
	local whole = math.floor(math.abs(amount) + 0.5)
	local sign = if amount < 0 and whole > 0 then "-" else ""
	if whole < SHORT_FROM then
		return sign .. withCommas(whole)
	end
	for index = #UNITS, 1, -1 do -- smallest unit first
		local unit = UNITS[index]
		local value = math.floor(whole / unit.size * 10 + 0.5) / 10
		-- 999,950 rounds to 1000.0K: that is 1M, so try the next unit up.
		if value < 1000 or index == 1 then
			return sign .. oneDecimal(value) .. unit.suffix
		end
	end
	return sign .. withCommas(whole) -- not reached: the loop ends at T
end

-- A price: "$750", "$12,000", "$124.5K".
function Format.price(amount: number): string
	return "$" .. Format.cash(amount)
end

return Format
