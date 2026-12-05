--!strict
-- Pure helper for numbered places: plots on a server, seats in an auditorium.

local Slots = {}

-- Returns the lowest index from 1 to `count` that is not in `taken`,
-- or nil when every slot is taken.
function Slots.firstFree(taken: { [number]: any }, count: number): number?
	for index = 1, count do
		if taken[index] == nil then
			return index
		end
	end
	return nil
end

return Slots
