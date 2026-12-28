--!strict
-- TagCover: a staff name tag steps out of the way of a cinema screen's
-- picture. Seen from behind the Cleaner, "CLEANER Lv 1" sat right on the
-- film title, "Love in Row F" (playtest 2026-12-24, finding 5). PR 56 made
-- the tags smaller and shorter-sighted; this says when one would cover a
-- picture you are looking at, and when it is clear again. Such a tag folds
-- to its icon or goes (StaffTag.shape); "hidden" and "shows" below are that.
--
-- Pure and unit tested (tests/TagCover.spec.luau): no Roblox APIs. Boxes are
-- in viewport pixels, x to the right and y down, the space of
-- Camera:WorldToViewportPoint; a projected point's z is its depth in studs
-- in front of the camera (0 or less: behind it). StaffController measures the
-- tags (Logic/StaffTag) and the pictures and hides the tags. A picture you
-- can't see from here covers nothing: StaffController looks past the tag at
-- each of its `looks`.

local TagCover = {}

export type Point = { x: number, y: number, z: number }
export type Box = { x0: number, y0: number, x1: number, y1: number }

TagCover.MARGIN = 6 -- px: a tag this close to a picture counts as on it
TagCover.SWAY = 4 -- px more than that for a folded name to be off a film: a head moves a little all the time
TagCover.CLEAR = 40 -- px: a hidden tag shows again only this far from every picture, so it never flickers at an edge
TagCover.HUD_CLEAR = 12 -- px: the same for the boxes of the game's own buttons, which never move
TagCover.NEAR = 0.1 -- studs: a picture passing the camera is cut this far in front of it (inFront)
TagCover.SHOW_AFTER = 0.5 -- s: a hidden tag shows again only once it has been clear this long (settle)
TagCover.CLOSE_AFTER = 2 -- s: the same while a film is off it but less than CLEAR px away (folds)

-- The part of a flat shape in front of the camera: `points` in order round
-- it (any space, as {x, y, z}), `depths` how far in front of the camera each
-- one is (studs along the view; 0 or less: behind it). Where an edge passes
-- `near` studs in front, the shape is cut, and the points there are added
-- (in the same space). A picture seen from beside its screen, half behind the
-- camera, then covers only the part of the view it shows in; counted whole,
-- it hid every tag in front of it (PR 66 Studio test). Empty when every point
-- is behind.
function TagCover.inFront(points: { Point }, depths: { number }, near: number): { Point }
	local out: { Point } = {}
	local count = #points
	for i = 1, count do
		local j = i % count + 1
		local a, b = points[i], points[j]
		local da, db = depths[i], depths[j]
		if da >= near then
			table.insert(out, a)
		end
		if (da >= near) ~= (db >= near) then
			local t = (near - da) / (db - da)
			table.insert(
				out,
				{ x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
			)
		end
	end
	return out
end

-- The box a picture covers on the screen, from its corners projected.
-- Nil when they are all behind the camera (or there are none). When only
-- some are, the picture reaches past the camera's side and fills the view:
-- the whole viewport. StaffController cuts the picture at the
-- camera first (inFront), so the corners it projects are all in front.
function TagCover.pictureBox(corners: { Point }, viewWidth: number, viewHeight: number): Box?
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	local behind = 0
	for _, corner in corners do
		if corner.z <= 0 then
			behind += 1
		else
			x0 = math.min(x0, corner.x)
			y0 = math.min(y0, corner.y)
			x1 = math.max(x1, corner.x)
			y1 = math.max(y1, corner.y)
		end
	end
	if behind == #corners then
		return nil
	end
	if behind > 0 then
		return { x0 = 0, y0 = 0, x1 = viewWidth, y1 = viewHeight }
	end
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
end

-- Whether two boxes touch, or are less than `margin` px apart.
function TagCover.near(a: Box, b: Box, margin: number): boolean
	return a.x0 < b.x1 + margin and b.x0 < a.x1 + margin and a.y0 < b.y1 + margin and b.y0 < a.y1 + margin
end

-- Whether the tag with box `tag` is hidden, given the boxes of the pictures
-- behind it: while it comes within MARGIN px of one; once hidden (`wasHidden`)
-- until it is `clear` px (CLEAR) from all of them.
function TagCover.hidden(tag: Box, pictures: { Box }, wasHidden: boolean, clear: number?): boolean
	local margin = if wasHidden then clear or TagCover.CLEAR else TagCover.MARGIN
	for _, picture in pictures do
		if TagCover.near(tag, picture, margin) then
			return true
		end
	end
	return false
end

-- Where to look past the tag for the film: the points of a grid over it and
-- `margin` px round it, as many across as down, its edges included. A
-- picture's box on this screen is more than the picture: it goes on where a
-- wall hides the film, and round a picture seen at a slant. By boxes alone a
-- four-screen cinema folded the names at the booths nearly everywhere, over
-- films nobody could see from there (PR 114's Studio test).
TagCover.GRID = 3
export type Look = { x: number, y: number }
function TagCover.looks(tag: Box, margin: number): { Look }
	local points: { Look } = {}
	local last = TagCover.GRID - 1
	for down = 0, last do
		for across = 0, last do
			table.insert(points, {
				x = tag.x0 - margin + (tag.x1 - tag.x0 + 2 * margin) * across / last,
				y = tag.y0 - margin + (tag.y1 - tag.y0 + 2 * margin) * down / last,
			})
		end
	end
	return points
end

-- Whether a tag is hidden after this check, and when it was first seen clear
-- while hidden (nil once it shows, or while it is covered). `hidden`: hidden
-- now; `covered`: what TagCover.hidden says for it now; `clearSince`: the
-- time this returned last; `now`: seconds, any clock. A covered tag hides at
-- once, so a title is never covered; a hidden one shows again only after
-- SHOW_AFTER seconds clear in a row. Up close a worker's walk moves its tag
-- more than the MARGIN-to-CLEAR gap in one check, and a tag showed and hid
-- again 0.1 s apart (PR 66 Studio test, twice in 45 minutes). With a 6-to-16
-- px gap and 0.3 s, a tag swinging 40 px across the picture's edge once a
-- second still came back for 0.1 to 0.25 s each swing (PR 71 Studio test);
-- 6 to 40 px and 0.5 s keep it hidden until it is well clear. `after`: other
-- than SHOW_AFTER seconds.
function TagCover.settle(
	hidden: boolean,
	covered: boolean,
	clearSince: number?,
	now: number,
	after: number?
): (boolean, number?)
	if covered then
		return true, nil
	elseif not hidden then
		return false, nil
	end
	local since = clearSince or now
	-- A millisecond of slack: checks 0.1 s apart don't add up to exactly 0.3
	-- in floating point, and a tag shouldn't wait a fourth check for that.
	if now - since >= (after or TagCover.SHOW_AFTER) - 0.001 then
		return false, nil
	end
	return true, since
end

-- The same for a name and the films behind it. `on`: one is behind it or
-- touches it (MARGIN, and SWAY once folded); `by`: one is less than CLEAR px
-- away. It folds at once, and opens SHOW_AFTER seconds after it is well
-- clear, or CLOSE_AFTER seconds after it is just off the film: nothing
-- swings then. Without that, a name 30 px from a film seen through a window
-- stayed folded for as long as you stood there (PR 114's Studio test).
-- `clocks` keeps the two times from check to check.
export type Clocks = { well: number?, just: number? }
function TagCover.folds(hidden: boolean, on: boolean, by: boolean, clocks: Clocks, now: number): boolean
	local close, well = TagCover.settle(hidden, on or by, clocks.well, now)
	local still, just = TagCover.settle(hidden, on, clocks.just, now, TagCover.CLOSE_AFTER)
	clocks.well = well
	clocks.just = just
	return close and still
end

return TagCover
