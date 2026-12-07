--!strict
-- ScreenOff: turns a light or a particle emitter off on this screen only,
-- for one or more reasons ("low": Effects is Low; "hidden": it belongs to a
-- guest of another cinema while Other cinemas is Hide), and back on when the
-- last reason goes. It only turns back on what was on (or was switched on
-- while it held it off), and while a reason holds it keeps the thing off if
-- something switches it on again (the server's copy, an effect).
--
-- COSMETIC ONLY. Effects that switch their own emitter on and off should
-- also check PlayerSettings, so they don't fight this.

local ScreenOff = {}

type Held = {
	reasons: { [string]: boolean },
	wantsOn: boolean, -- what it goes back to when the last reason goes
	watch: RBXScriptConnection,
	gone: RBXScriptConnection,
}

local held: { [Instance]: Held } = {}

-- Things this can switch: they have Enabled.
function ScreenOff.handles(instance: Instance): boolean
	return instance:IsA("ParticleEmitter") or instance:IsA("Light")
end

-- Stops holding `instance`; switches it back on when `restore` and it was on.
local function release(instance: Instance, restore: boolean)
	local entry = held[instance]
	if entry == nil then
		return
	end
	held[instance] = nil
	entry.watch:Disconnect()
	entry.gone:Disconnect()
	if restore and entry.wantsOn then
		(instance :: any).Enabled = true
	end
end

-- Holds `instance` off for `reason` (off = true), or lets go of that
-- reason (off = false).
function ScreenOff.set(instance: Instance, reason: string, off: boolean)
	if not ScreenOff.handles(instance) then
		return
	end
	local entry = held[instance]
	if off then
		if entry then
			entry.reasons[reason] = true
			return
		end
		local switchable = instance :: any
		local made: Held = {
			reasons = { [reason] = true },
			wantsOn = switchable.Enabled == true,
			watch = switchable:GetPropertyChangedSignal("Enabled"):Connect(function()
				local current = held[instance]
				if current and switchable.Enabled then
					current.wantsOn = true
					switchable.Enabled = false
				end
			end),
			gone = instance.Destroying:Connect(function()
				release(instance, false)
			end),
		}
		held[instance] = made
		switchable.Enabled = false
	elseif entry and entry.reasons[reason] then
		entry.reasons[reason] = nil
		if next(entry.reasons) == nil then
			release(instance, true)
		end
	end
end

-- Whether `instance` is held off for `reason` right now.
function ScreenOff.isHeld(instance: Instance, reason: string): boolean
	local entry = held[instance]
	return entry ~= nil and entry.reasons[reason] == true
end

-- Lets go of `reason` on everything it holds (the setting went back).
function ScreenOff.releaseAll(reason: string)
	local list: { Instance } = {}
	for instance, entry in held do
		if entry.reasons[reason] then
			table.insert(list, instance)
		end
	end
	for _, instance in list do
		ScreenOff.set(instance, reason, false)
	end
end

return ScreenOff
