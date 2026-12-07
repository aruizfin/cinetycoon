--!strict
-- HoldToBuy: holding a menu card's button buys one level after another
-- (docs/19-MENUS.md section 4), the way tycoon and idle games let you hold
-- to upgrade instead of tapping ten times. A tap is still one buy: the
-- repeats only start once the button has been held FIRST_DELAY seconds.
--
-- Each repeat is the same RequestUpgrade a tap sends, and it waits for the
-- server's answer to the last one, then gap(n) more: slower at first, so you
-- can let go in time, then steady. The server keeps its own limit (one
-- request per 0.25 s, Systems/Upgrades); tests/HoldToBuy.spec checks that no
-- gap is shorter than it, so a hold never has a request thrown away.
--
-- Pure: no Roblox APIs. The menus (Ui/UpgradesPanel) do the timing.

local HoldToBuy = {}

HoldToBuy.FIRST_DELAY = 0.45 -- seconds held before the first buy (a tap is about 0.1 s)
HoldToBuy.GAPS = { 0.4, 0.35, 0.3 } -- the wait after the 1st, 2nd and 3rd buy of a hold
HoldToBuy.MIN_GAP = 0.28 -- the wait after every later buy
HoldToBuy.SLOP = 12 -- px a finger may slide and still hold (more: it is scrolling the menu)

-- The wait (seconds) after the `count`-th buy of a hold, once the server has
-- answered it.
function HoldToBuy.gap(count: number): number
	return HoldToBuy.GAPS[count] or HoldToBuy.MIN_GAP
end

-- Whether a hold buys again: you can afford the next level, there is one
-- (not MAX), and the card's menu is still open.
function HoldToBuy.canRepeat(affordable: boolean, maxed: boolean, open: boolean): boolean
	return affordable and not maxed and open
end

return HoldToBuy
