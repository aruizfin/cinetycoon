--!strict
-- CameraFlash: one camera flash in the world (StarArrivalController beside a
-- star's carpet, RedCarpetController in the crowd and at the photo camera):
-- a white pop and a burst of light, for a blink. On this screen only.
--
-- Whoever calls it keeps the pace under three a second and leaves it out
-- when the player turned on Reduced Motion (D-045).

local SECONDS = 0.08

local CameraFlash = {}

export type Look = {
	size: number?, -- studs across
	range: number?, -- studs the light reaches; 0: no light (weak phones)
	brightness: number?,
}

function CameraFlash.pop(parent: Instance, position: Vector3, look: Look?)
	local size = if look and look.size then look.size else 0.5
	local range = if look and look.range then look.range else 14
	local pop = Instance.new("Part")
	pop.Name = "Flash"
	pop.Anchored = true
	pop.CanCollide = false
	pop.CanQuery = false
	pop.CanTouch = false
	pop.CastShadow = false
	pop.Shape = Enum.PartType.Ball
	pop.Material = Enum.Material.Neon
	pop.Color = Color3.new(1, 1, 1)
	pop.Size = Vector3.new(size, size, size)
	pop.CFrame = CFrame.new(position)
	if range > 0 then
		local light = Instance.new("PointLight")
		light.Brightness = if look and look.brightness then look.brightness else 6
		light.Range = range
		light.Shadows = false
		light.Parent = pop
	end
	pop.Parent = parent
	task.delay(SECONDS, function()
		pop:Destroy()
	end)
end

return CameraFlash
