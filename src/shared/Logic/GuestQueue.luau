--!strict
-- Pure model of the guest line at the box office.
-- MVP placeholder: guests are numbers, not NPCs yet. When the creature NPCs
-- arrive, they will read this same state to decide how many bodies to show,
-- so the economy does not change when the visuals do.

local GuestQueue = {}

export type State = {
	waiting: number, -- guests in line for a ticket
	snackOrders: number, -- ticket holders who want a snack
	arrivalTimer: number, -- seconds accumulated toward the next arrival
}

function GuestQueue.new(): State
	return { waiting = 0, snackOrders = 0, arrivalTimer = 0 }
end

-- Advances time by `dt` seconds. Guests arrive every `arrivalSeconds`,
-- never exceeding `maxWaiting`. Returns how many guests arrived.
function GuestQueue.tick(state: State, dt: number, arrivalSeconds: number, maxWaiting: number): number
	assert(arrivalSeconds > 0, "arrivalSeconds must be > 0")
	if state.waiting >= maxWaiting then
		state.arrivalTimer = 0
		return 0
	end
	state.arrivalTimer += dt
	local arrived = 0
	while state.arrivalTimer >= arrivalSeconds and state.waiting < maxWaiting do
		state.arrivalTimer -= arrivalSeconds
		state.waiting += 1
		arrived += 1
	end
	if state.waiting >= maxWaiting then
		state.arrivalTimer = 0
	end
	return arrived
end

-- Sells a ticket to the first guest in line. Each ticket holder places one
-- snack order. Returns false if nobody is waiting.
function GuestQueue.sellTicket(state: State): boolean
	if state.waiting <= 0 then
		return false
	end
	state.waiting -= 1
	state.snackOrders += 1
	return true
end

-- Serves one snack order. Returns false if there are no orders.
function GuestQueue.serveSnack(state: State): boolean
	if state.snackOrders <= 0 then
		return false
	end
	state.snackOrders -= 1
	return true
end

return GuestQueue
