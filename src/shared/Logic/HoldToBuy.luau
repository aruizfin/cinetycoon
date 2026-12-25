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
-- A hold spends at most HOLD_SHARE of the cash you had when you pressed: a
-- late price is many times an early one, so without it two seconds could
-- spend everything (playtest 2026-12-25, round 4 run 2: the Cashier went from
-- Lv 2 to 8 for $29,063 of $30,720). Its first level is always bought, as a
-- tap's would be; let go and press again to go on.
--
-- A mouse that slides off the button stops buying until it is back on it
-- (`inside`); a finger that slides more than SLOP px is scrolling the menu,
-- and ends the hold.
--
-- Pure: no Roblox APIs. The menus (Ui/UpgradesPanel) do the timing.

local HoldToBuy = {}

HoldToBuy.FIRST_DELAY = 0.45 -- seconds held before the first buy (a tap is about 0.1 s)
HoldToBuy.GAPS = { 0.4, 0.35, 0.3 } -- the wait after the 1st, 2nd and 3rd buy of a hold
HoldToBuy.MIN_GAP = 0.28 -- the wait after every later buy
HoldToBuy.HOLD_SHARE = 0.5 -- of the cash at the press: the most one hold spends (its first level aside)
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

-- Whether a hold may buy one more level at `price`: it has bought `count`
-- levels for `spent` in all, and you had `cash` when you pressed.
function HoldToBuy.withinShare(cash: number, spent: number, count: number, price: number): boolean
	return count == 0 or spent + price <= cash * HoldToBuy.HOLD_SHARE
end

-- Whether the point (x, y) is on a button `width` x `height` px with its top
-- left corner at (left, top), edges included. A mouse hold buys only while
-- its pointer is on the button: slide off to stop, back on to go on, like a
-- scroll arrow (PR 47's Studio test: a hold kept buying 180 px away).
function HoldToBuy.inside(
	x: number,
	y: number,
	left: number,
	top: number,
	width: number,
	height: number
): boolean
	return x >= left and x <= left + width and y >= top and y <= top + height
end

return HoldToBuy
