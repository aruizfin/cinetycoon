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
TagCover.CLEAR = 16 -- px: a hidden tag shows again only this far from every picture, so it never flickers at an edge

-- The box a picture covers on the screen, from its 4 corners projected.
-- Nil when they are all behind the camera. When only some are, the picture
-- reaches past the camera's side and fills the view: the whole viewport.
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

return TagCover
