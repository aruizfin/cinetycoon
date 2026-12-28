--!strict
-- Panels: the centred panels (Upgrades and Staff, D-041; Settings; the Shop
-- later), one open at a time (docs/05-UI.md section 2). Opening one closes
-- the other; tapping the dark area around it, or its X, closes it.
--
-- Panels live in their own ScreenGui ("Panels", DisplayOrder 3): over build
-- mode, under toasts and the rarity banner. The HUD's rail and cash pill
-- draw over the dark area (DisplayOrder 4), so a rail button switches
-- panels in one tap.

local Players = game:GetService("Players")

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local player = Players.LocalPlayer

local Panels = {}

local SCRIM_TRANSPARENCY = 0.45
local SCRIM_PAST = 300 -- px the dark area reaches past the safe area: under the notch and Roblox's bar

local gui: ScreenGui? = nil
local scrim: TextButton? = nil
local panels: { [string]: Kit.Panel } = {}
local openName: string? = nil
local listeners: { (name: string?) -> () } = {}

local function screen(): (ScreenGui, TextButton)
	local existingGui, existingScrim = gui, scrim
	if existingGui and existingScrim then
		return existingGui, existingScrim
	end
	local newGui = Kit.screenGui("Panels", 3)
	newGui.ClipToDeviceSafeArea = false -- the dark area covers the whole screen
	-- The dark area behind a panel: it takes the taps (the world and the
	-- thumbstick stay still) and closes the panel.
	local newScrim = Instance.new("TextButton")
	newScrim.Name = "Scrim"
	newScrim.AutoButtonColor = false
	newScrim.Text = ""
	newScrim.BackgroundColor3 = Theme.Colors.night -- a warm dark, not grey
	newScrim.BackgroundTransparency = 1
	newScrim.Position = UDim2.fromOffset(-SCRIM_PAST, -SCRIM_PAST)
	newScrim.Size = UDim2.new(1, 2 * SCRIM_PAST, 1, 2 * SCRIM_PAST)
	newScrim.Visible = false
	newScrim.ZIndex = 1
	newScrim.Parent = newGui
	newScrim.Activated:Connect(function()
		Panels.close()
	end)
	newGui.Parent = player:WaitForChild("PlayerGui")
	gui, scrim = newGui, newScrim
	return newGui, newScrim
end

local function changed()
	for _, listener in listeners do
		task.spawn(listener, openName)
	end
end

-- Makes a panel called `name` (closed). Fill its `body`.
function Panels.add(name: string, title: string): Kit.Panel
	assert(panels[name] == nil, `panel {name} exists`)
	local parent = screen()
	local panel = Kit.panel(parent, name, title, function()
		Panels.close()
	end)
	panels[name] = panel
	return panel
end

function Panels.open(name: string)
	local panel = panels[name]
	if panel == nil or openName == name then
		return
	end
	local current = if openName then panels[openName] else nil
	if current then
		current.hide()
	end
	local _, dark = screen()
	dark.Visible = true
	Kit.tween(dark, "fade", Theme.Tweens.slide, { BackgroundTransparency = SCRIM_TRANSPARENCY })
	openName = name
	panel.show()
	changed()
end

function Panels.close()
	local current = if openName then panels[openName] else nil
	if current == nil then
		return
	end
	openName = nil
	current.hide()
	local _, dark = screen()
	local fade = Kit.tween(dark, "fade", Theme.Tweens.close, { BackgroundTransparency = 1 })
	fade.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and openName == nil then
			dark.Visible = false
		end
	end)
	changed()
end

function Panels.toggle(name: string)
	if openName == name then
		Panels.close()
	else
		Panels.open(name)
	end
end

-- Another screen takes over from the menus (the photo camera and its card,
-- D-103): the open one closes, and everything that waits for a menu to close
-- (the banners, the goal chip) waits for this too, until `release`.
function Panels.occupy(name: string)
	Panels.close()
	openName = name
	changed()
end

function Panels.release(name: string)
	if openName == name and panels[name] == nil then
		openName = nil
		changed()
	end
end

-- The open panel's name (or of the screen that took over), or nil.
function Panels.current(): string?
	return openName
end

-- Where the letters on the open panel's sign are, in px on the screen (top
-- left, bottom right), or nil. Not before its opening bounce is over.
function Panels.letters(): (Vector2?, Vector2?)
	local current = if openName then panels[openName] else nil
	if current == nil then
		return nil, nil
	end
	return current.letters()
end

-- `listener(name)` runs whenever a panel opens or closes (nil = none open).
function Panels.onChanged(listener: (name: string?) -> ())
	table.insert(listeners, listener)
end

return Panels
