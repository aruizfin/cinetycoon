--!strict
-- SettingsController: puts the player's settings to work on this screen
-- (docs/05-UI.md section 8; the panel is Ui/SettingsPanel, opened from the
-- gear at the top right):
--   Sounds        -> SoundBank's volume (every sound of ours plays through it).
--   Music         -> SoundBank's music volume (MusicController's tracks; at 0
--                    MusicController stops them all).
--   Effects: Low  -> every particle emitter in the world stops on this screen
--                    (ScreenOff, reason "low"), and the effects skip their own
--                    bursts (PlayerSettings.lowEffects).
--   Other cinemas -> GuestFadeController leaves other cinemas' guests out, and
--                    the effects skip those cinemas (PlayerSettings.hidden).
--
-- COSMETIC ONLY: nothing here is sent anywhere.

local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local ScreenOff = require(Client:WaitForChild("ScreenOff"))
local SoundBank = require(Client:WaitForChild("SoundBank"))

local LOW = "low" -- ScreenOff's reason

local SettingsController = {}

local watching: RBXScriptConnection? = nil

local function hold(instance: Instance)
	if instance:IsA("ParticleEmitter") then
		ScreenOff.set(instance, LOW, true)
	end
end

-- Low: every emitter now in the world, and each one added later, stops.
-- Full: they all go back to what they were.
local function applyEffects()
	local low = PlayerSettings.lowEffects()
	local current = watching
	if low and current == nil then
		watching = Workspace.DescendantAdded:Connect(hold)
		for _, descendant in Workspace:GetDescendants() do
			hold(descendant)
		end
	elseif not low and current then
		current:Disconnect()
		watching = nil
		ScreenOff.releaseAll(LOW)
	end
end

function SettingsController.init() end

function SettingsController.start()
	SoundBank.setVolume(PlayerSettings.volume())
	SoundBank.setMusicVolume(PlayerSettings.musicVolume())
	applyEffects()
	PlayerSettings.onChanged(function(key: string)
		if key == "sounds" then
			SoundBank.setVolume(PlayerSettings.volume())
		elseif key == "music" then
			SoundBank.setMusicVolume(PlayerSettings.musicVolume())
		elseif key == "effects" then
			applyEffects()
		end
	end)
end

return SettingsController
