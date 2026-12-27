--!strict
-- PhotoTaps: which Rares and Epics carry a "Photo" button right now (D-103,
-- "Catch it on camera"; docs/36-STAR-PHOTOS.md). [Release]
--
-- Pure: no requires, no Roblox APIs (tests/PhotoTaps.spec.luau).
--
--   1. One button for one photo: of two foxes, one carries it.
--   2. Only a few at once, the nearest first: a cinema is no wall of buttons.
--   3. Whoever has a button keeps it. Two guests who walk past each other
--      don't pass it back and forth under the player's finger.

local PhotoTaps = {}

export type Guest = {
	id: number,
	species: string,
	studs: number, -- from the player's avatar
	shown: boolean, -- it carries a button already
}

function PhotoTaps.choose(guests: { Guest }, most: number): { Guest }
	local inOrder = table.clone(guests)
	table.sort(inOrder, function(a: Guest, b: Guest): boolean
		if a.shown ~= b.shown then
			return a.shown
		end
		if a.studs ~= b.studs then
			return a.studs < b.studs
		end
		return a.id < b.id
	end)
	local chosen: { Guest } = {}
	local taken: { [string]: boolean } = {}
	for _, guest in inOrder do
		if #chosen < most and not taken[guest.species] then
			taken[guest.species] = true
			table.insert(chosen, guest)
		end
	end
	return chosen
end

return PhotoTaps
