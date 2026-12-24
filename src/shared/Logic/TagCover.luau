--!strict
-- TagCover: a staff name tag steps out of the way of a cinema screen's
-- picture. Seen from behind the Cleaner, "CLEANER Lv 1" sat right on the
-- film title, "Love in Row F" (playtest 2026-12-24, finding 5). PR 56 made
-- the tags smaller and shorter-sighted; this hides one while it would cover
-- a picture you are looking at, and shows it again once it is clear.
--
-- Pure and unit tested (tests/TagCover.spec.luau): no Roblox APIs. Boxes are
-- in viewport pixels, x to the right and y down, the space of
-- Camera:WorldToViewportPoint; a projected point's z is its depth in studs
-- in front of the camera (0 or less: behind it). StaffAnimationController
-- measures the tags and the pictures and hides the tags.

local TagCover = {}

export type Point = { x: number, y: number, z: number }
export type Box = { x0: number, y0: number, x1: number, y1: number }

TagCover.MARGIN = 6 -- px: a tag this close to a picture counts as on it
TagCover.CLEAR = 40 -- px: a hidden tag shows again only this far from every picture, so it never flickers at an edge
TagCover.NEAR = 0.1 -- studs: a picture passing the camera is cut this far in front of it (inFront)
TagCover.SHOW_AFTER = 0.5 -- s: a hidden tag shows again only once it has been clear this long (settle)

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
-- the whole viewport. StaffAnimationController cuts the picture at the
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

-- The box of a tag centred on `centre` (its middle, projected): `width` x
-- `height` studs at its depth, `pixelsAtOneStud` being how many px one stud
-- covers one stud away (viewport height / (2 tan(field of view / 2))), and
-- never bigger than `maxWidth` x `maxHeight` px, its text's size limit. Nil
-- when the tag is behind the camera.
function TagCover.tagBox(
	centre: Point,
	width: number,
	height: number,
	pixelsAtOneStud: number,
	maxWidth: number,
	maxHeight: number
): Box?
	if centre.z <= 0 then
		return nil
	end
	local scale = pixelsAtOneStud / centre.z
	local halfWidth = math.min(width * scale, maxWidth) / 2
	local halfHeight = math.min(height * scale, maxHeight) / 2
	return {
		x0 = centre.x - halfWidth,
		y0 = centre.y - halfHeight,
		x1 = centre.x + halfWidth,
		y1 = centre.y + halfHeight,
	}
end

local function near(a: Box, b: Box, margin: number): boolean
	return a.x0 < b.x1 + margin and b.x0 < a.x1 + margin and a.y0 < b.y1 + margin and b.y0 < a.y1 + margin
end

-- Whether the tag with box `tag` is hidden, given the boxes of the pictures
-- behind it: while it comes within MARGIN px of one; once hidden (`wasHidden`)
-- until it is CLEAR px from all of them.
function TagCover.hidden(tag: Box, pictures: { Box }, wasHidden: boolean): boolean
	local margin = if wasHidden then TagCover.CLEAR else TagCover.MARGIN
	for _, picture in pictures do
		if near(tag, picture, margin) then
			return true
		end
	end
	return false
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
-- 6 to 40 px and 0.5 s keep it hidden until it is well clear.
function TagCover.settle(
	hidden: boolean,
	covered: boolean,
	clearSince: number?,
	now: number
): (boolean, number?)
	if covered then
		return true, nil
	elseif not hidden then
		return false, nil
	end
	local since = clearSince or now
	-- A millisecond of slack: checks 0.1 s apart don't add up to exactly 0.3
	-- in floating point, and a tag shouldn't wait a fourth check for that.
	if now - since >= TagCover.SHOW_AFTER - 0.001 then
		return false, nil
	end
	return true, since
end

return TagCover
