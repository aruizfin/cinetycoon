--!nocheck
-- film-render/host: loads the game's film drawing code
-- (src/client/Ui/FilmPlayer.luau) in Lune, outside Studio, with stand-ins
-- for the few Roblox things it asks for: Lune's own Roblox types, and a
-- ReplicatedStorage that hands it FilmReels and Logic/FilmReel. Used by
-- export.luau (pictures of the films) and tests/FilmShapes.spec.luau (every
-- shape a film draws stays inside its budget).
--
-- Paths are from the repo root, where `lune run` starts.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local FilmReels = require("../../src/shared/FilmReels")
local FilmReel = require("../../src/shared/Logic/FilmReel")

local Host = {}

Host.FILM_SECONDS = 40 -- Config.FILM_SECONDS (FilmMoments' test keeps them equal)
Host.FILM_FPS = 15 -- Config.FILM_FPS
-- The picture on a Cinema Screen: 40 x 12 studs at 20 pixels a stud, the
-- film on its top 85% (ShowController FILM_SHARE): 800 x 204 pixels.
Host.PICTURE_W, Host.PICTURE_H = 800, 204
Host.ASPECT = Host.PICTURE_W / Host.PICTURE_H

-- Lune's two-value ColorSequence.new(a, b) and NumberSequence.new(a, b)
-- keep `a` at both ends; Roblox goes from a to b. Mend them here.
local ColorSequence = setmetatable({
	new = function(a, b, ...)
		if b ~= nil and typeof(a) == "Color3" and typeof(b) == "Color3" then
			return roblox.ColorSequence.new({
				roblox.ColorSequenceKeypoint.new(0, a),
				roblox.ColorSequenceKeypoint.new(1, b),
			})
		end
		return roblox.ColorSequence.new(a, b, ...)
	end,
}, { __index = roblox.ColorSequence })
local NumberSequence = setmetatable({
	new = function(a, b, ...)
		if type(a) == "number" and type(b) == "number" then
			return roblox.NumberSequence.new({
				roblox.NumberSequenceKeypoint.new(0, a),
				roblox.NumberSequenceKeypoint.new(1, b),
			})
		end
		return roblox.NumberSequence.new(a, b, ...)
	end,
}, { __index = roblox.NumberSequence })

local modules = { FilmReels = FilmReels, FilmReel = FilmReel }
local function moduleRef(name: string)
	local ref = { __module = name }
	function ref.WaitForChild(_, child: string)
		return moduleRef(child)
	end
	ref.FindFirstChild = ref.WaitForChild
	return ref
end
local replicatedStorage = {
	WaitForChild = function(_, name)
		assert(name == "Shared", `film-render: unexpected ReplicatedStorage child {name}`)
		return moduleRef("Shared")
	end,
}
local fakeGame = {
	GetService = function(_, name)
		assert(name == "ReplicatedStorage", `film-render: no stand-in for service {name}`)
		return replicatedStorage
	end,
}

local function load(path: string): any
	local env = {
		game = fakeGame,
		require = function(ref)
			local name = type(ref) == "table" and ref.__module
			local found = name and modules[name]
			assert(found, `film-render: can't require {tostring(name)}`)
			return found
		end,
		Instance = roblox.Instance,
		Vector2 = roblox.Vector2,
		Color3 = roblox.Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequence = NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		typeof = typeof,
		warn = function(...)
			print("[warn]", ...)
		end,
	}
	return luau.load(fs.readFile(path), { debugName = path, environment = env, injectGlobals = true })()
end

Host.FilmPlayer = load("src/client/Ui/FilmPlayer.luau")
Host.Instance = roblox.Instance
Host.Enum = roblox.Enum

-- A player drawing into a new holder frame, at the screens' picture shape.
function Host.newPlayer()
	local holder = roblox.Instance.new("Frame")
	return Host.FilmPlayer.new(holder, Host.ASPECT, Host.FILM_SECONDS, Host.FILM_FPS, 1)
end

-- How many GUI shapes the film is drawing (the budget, docs/12 section 4):
-- the stage's, not the film look's own overlays, and not the actors'
-- containers. Hidden ones count too: they are still made.
function Host.shapesOnStage(frame): number
	local stage = frame:FindFirstChild("Stage")
	local count = 0
	for _, item in stage:GetDescendants() do
		if item:IsA("GuiObject") and item.Parent ~= stage then
			count += 1
		end
	end
	return count
end

return Host
