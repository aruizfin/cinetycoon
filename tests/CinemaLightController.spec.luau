--!strict
-- Runs the REAL client/Controllers/CinemaLightController.luau frame by frame
-- against fake instances and a clock the test moves (D-085): two starter
-- cinemas built from the catalog (the second one turned round, across the
-- plaza), a character and the game's camera hanging behind it. The numbers
-- (12.5 studs, 15 degrees down) are the default camera's in Studio.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local CinemaLight = require("../src/shared/Logic/CinemaLight")
local Showtimes = require("../src/shared/Logic/Showtimes")

local CFrame: any = roblox.CFrame
local Color3: any = roblox.Color3
local Vector3: any = roblox.Vector3
local Enum: any = roblox.Enum

-- The game's own Config, which makes Color3 values as it loads.
local Config: any = luau.load(fs.readFile("src/shared/Config.luau"), {
	debugName = "Config",
	environment = { Color3 = Color3 },
})()

local SOURCE_PATH = "src/client/Controllers/CinemaLightController.luau"
local FRAME = 1 / 60
local CELL = BuildCatalog.settings.cellSize
local PLOT = 128 -- studs a side
local FILM_AT = Config.SHOW_CYCLE_SECONDS - Config.FILM_SECONDS -- seconds into a show its film starts

-- FAKE INSTANCES ----------------------------------------------------------------

local IS_A: { [string]: { string } } = {
	Part = { "BasePart" },
	Atmosphere = {},
	ColorCorrectionEffect = {},
	SurfaceLight = { "Light" },
	Model = {},
	Folder = {},
}

-- An instance with what the controller asks of one: children, attributes,
-- a model's pivot and bounding box, and properties as plain fields.
local function newInstance(className: string, name: string?): any
	local fields: { [string]: any } = { ClassName = className, Name = name or className }
	local children: { any } = {}
	local attributes: { [string]: any } = {}
	local parent: any = nil
	local instance: any = {}
	local methods: { [string]: any } = {}

	function methods.IsA(_, other: string): boolean
		return other == className or table.find(IS_A[className] or {}, other) ~= nil
	end
	function methods.GetChildren(_): { any }
		return table.clone(children)
	end
	function methods.FindFirstChild(_, wanted: string, recursive: boolean?): any
		for _, child in children do
			if child.Name == wanted then
				return child
			end
		end
		if recursive then
			for _, child in children do
				local found = child:FindFirstChild(wanted, true)
				if found then
					return found
				end
			end
		end
		return nil
	end
	function methods.FindFirstChildOfClass(_, wanted: string): any
		for _, child in children do
			if child.ClassName == wanted then
				return child
			end
		end
		return nil
	end
	function methods.IsDescendantOf(_, other: any): boolean
		local at = parent
		while at do
			if at == other then
				return true
			end
			at = at.Parent
		end
		return false
	end
	function methods.GetAttribute(_, key: string): any
		return attributes[key]
	end
	function methods.SetAttribute(_, key: string, value: any)
		attributes[key] = value
	end
	function methods.GetPivot(_): any
		return fields.Pivot
	end
	function methods.GetBoundingBox(_): (any, any)
		return fields.Pivot * CFrame.new(0, fields.Size.Y / 2, 0), fields.Size
	end
	function methods.Destroy(_)
		instance.Parent = nil
	end
	function methods.addChild(_, child: any)
		table.insert(children, child)
	end
	function methods.removeChild(_, child: any)
		local at = table.find(children, child)
		if at then
			table.remove(children, at)
		end
	end

	setmetatable(instance, {
		__index = function(_, key: string): any
			if key == "Parent" then
				return parent
			end
			return methods[key] or fields[key]
		end,
		__newindex = function(_, key: string, value: any)
			if key ~= "Parent" then
				fields[key] = value
				return
			end
			if parent then
				parent:removeChild(instance)
			end
			parent = value
			if parent then
				parent:addChild(instance)
			end
		end,
	})
	return instance
end

-- THE WORLD -----------------------------------------------------------------------

type Client = {
	Lighting: any,
	Workspace: any,
	bound: { [string]: boolean },
	-- The starter's screen on plot 1 or 2: film second -5 is 5 s before its film.
	film: (plot: number, second: number) -> (),
	-- You, `s` across and `a` ahead of a plot's picture, the camera behind you:
	-- turned `yaw` degrees from the screen, `pitch` down, `zoom` studs away,
	-- on the plot's ground floor or on `level`.
	stand: (
		plot: number,
		s: number,
		a: number,
		yaw: number?,
		pitch: number?,
		zoom: number?,
		level: number?
	) -> (),
	balcony: (plot: number) -> (), -- a row of seats one floor up, over the starter's last row
	noCharacter: () -> (),
	build: (open: boolean) -> (),
	run: (seconds: number) -> (),
	ceiling: () -> { any },
	filmLight: (plot: number) -> any,
	camera: () -> any,
	picture: (plot: number) -> any,
	lightsDown: () -> number, -- what the projectors' beams ask it
	isWatching: () -> boolean, -- what the NEXT GOAL chip asks it (D-098)
}

local function startClient(active: string?): Client
	local now, serverNow = 100, 1_800_000_000
	local building = false
	local step: ((number) -> ())? = nil
	local bound: { [string]: boolean } = {}
	local plots: { any } = {}
	local pictures: { any } = {}
	local screens: { any } = {}

	local workspace = newInstance("Folder", "Workspace")
	local camera = { CFrame = CFrame.new() }
	workspace.CurrentCamera = camera
	workspace.GetServerTimeNow = function(): number
		return serverNow
	end

	-- The light as the server sets it (IslandGreybox).
	local lighting = newInstance("Folder", "Lighting")
	local look = CinemaLight.active()
	local function rgb(value: CinemaLight.RGB): any
		return Color3.fromRGB(value[1], value[2], value[3])
	end
	lighting.Brightness = look.mix.brightness
	lighting.Ambient = rgb(look.mix.ambient)
	lighting.OutdoorAmbient = rgb(look.mix.outdoorAmbient)
	lighting.ColorShift_Top = rgb(look.mix.colorShiftTop)
	lighting.ExposureCompensation = look.mix.exposure
	lighting.EnvironmentDiffuseScale = look.mix.diffuseScale
	lighting.EnvironmentSpecularScale = look.mix.specularScale
	local color = newInstance("ColorCorrectionEffect", "IslandColor")
	color.TintColor = rgb(look.mix.tint)
	color.Saturation = look.mix.saturation
	color.Contrast = look.mix.contrast
	color.Parent = lighting
	local atmosphere = newInstance("Atmosphere")
	atmosphere.Color = rgb(look.mix.atmosphereColor)
	atmosphere.Haze = look.mix.haze
	atmosphere.Glare = look.mix.glare
	atmosphere.Parent = lighting

	-- A plot with the starter cinema, as Build puts it up.
	local function addPlot(frame: any)
		local plot = newInstance("Model", `Plot{#plots + 1}`)
		local base = newInstance("Part", "Base")
		base.CFrame = frame
		base.Position = frame.Position
		base.Size = Vector3.new(PLOT, 1, PLOT)
		base.Parent = plot
		plot.PrimaryPart = base
		local layout = newInstance("Folder", "Layout")
		layout.Parent = plot
		for _, entry in BuildCatalog.starter do
			local def = BuildCatalog.byId[entry.itemId]
			local turned = entry.rotation % 2 == 1
			local x = (entry.x + (if turned then def.depth else def.width) / 2) * CELL - PLOT / 2
			local z = (entry.z + (if turned then def.width else def.depth) / 2) * CELL - PLOT / 2
			local item = newInstance("Model", entry.itemId)
			item:SetAttribute("ItemId", entry.itemId)
			item.Pivot = frame * CFrame.new(x, 0.5, z) * CFrame.Angles(0, entry.rotation * math.pi / 2, 0)
			item.Size = Vector3.new(def.width * CELL, (entry :: any).tall or def.height, def.depth * CELL)
			item.Parent = layout
			if entry.itemId == "screen" then
				local picture = newInstance("Part", "Screen")
				picture.CFrame = item.Pivot * CFrame.new(0, 8, 0)
				picture.Position = picture.CFrame.Position
				picture.Size = Vector3.new(def.width * CELL, 12, 0.6)
				picture.Parent = item
				table.insert(pictures, picture)
				table.insert(screens, item)
			end
		end
		plot.Parent = workspace
		table.insert(plots, plot)
	end
	addPlot(CFrame.new(0, 0, 0))
	addPlot(CFrame.new(0, 0, -300) * CFrame.Angles(0, math.pi, 0)) -- across the plaza, facing it

	local character = newInstance("Model", "Character")
	local root = newInstance("Part", "HumanoidRootPart")
	root.Position = Vector3.new(0, 4, -100) -- on the plaza
	root.Parent = character
	character.PrimaryPart = root
	local player = { Character = character }

	local modules: { [any]: any } = {}
	local function token(module: any): any
		local key = {}
		modules[key] = module
		return key
	end
	local function folder(entries: { [string]: any }): any
		return {
			WaitForChild = function(_, name: string): any
				return assert(entries[name], `no fake {name}`)
			end,
		}
	end
	local services: { [string]: any } = {
		CollectionService = {
			GetTagged = function(_, tag: string): { any }
				return if tag == "Plot" then plots elseif tag == "CinemaScreen" then screens else {}
			end,
		},
		Lighting = lighting,
		Players = { LocalPlayer = player },
		ReplicatedStorage = folder({
			Shared = folder({
				BuildCatalog = token(BuildCatalog),
				Config = token(Config),
				Logic = folder({ CinemaLight = token(CinemaLight), Showtimes = token(Showtimes) }),
			}),
		}),
		RunService = {
			BindToRenderStep = function(_, name: string, _priority: number, callback: (number) -> ())
				bound[name] = true
				step = callback
			end,
		},
		Workspace = workspace,
	}
	local was = CinemaLight.ACTIVE
	CinemaLight.ACTIVE = active or was
	local controller = luau.load(fs.readFile(SOURCE_PATH), {
		debugName = "CinemaLightController",
		environment = {
			game = {
				GetService = function(_, name: string): any
					return assert(services[name], `no fake service {name}`)
				end,
			},
			script = {
				Parent = folder({
					BuildController = token({
						isOpen = function(): boolean
							return building
						end,
					}),
				}),
			},
			require = function(key: any): any
				return assert(modules[key], "unexpected require")
			end,
			os = {
				clock = function(): number
					return now
				end,
			},
			debug = { profilebegin = function() end, profileend = function() end },
			Instance = { new = newInstance },
			CFrame = CFrame,
			Color3 = Color3,
			Enum = Enum,
			Vector3 = Vector3,
		},
	})()
	controller.init()
	controller.start()
	CinemaLight.ACTIVE = was

	local function ahead(plot: number): (any, any)
		local d = pictures[plot].CFrame.LookVector
		return Vector3.new(d.X, 0, d.Z), Vector3.new(-d.Z, 0, d.X)
	end

	return {
		Lighting = lighting,
		Workspace = workspace,
		bound = bound,
		film = function(plot: number, second: number)
			screens[plot]:SetAttribute("ShowEpoch", serverNow - (FILM_AT + second))
		end,
		stand = function(
			plot: number,
			s: number,
			a: number,
			yaw: number?,
			pitch: number?,
			zoom: number?,
			level: number?
		)
			local forward, right = ahead(plot)
			local at = pictures[plot].Position
			local up = 3.5 + (level or 0) * BuildCatalog.settings.levelHeight
			local spot = Vector3.new(at.X, up, at.Z) + right * s + forward * a
			root.Position = spot
			player.Character = character
			-- Behind you as you face the screen, then turned by `yaw`.
			local turn, tilt = math.rad(yaw or 0), math.rad(pitch or 15)
			local back = forward * math.cos(turn) + right * math.sin(turn)
			local head = spot + Vector3.new(0, 1.5, 0)
			camera.CFrame = CFrame.new(
				head + (back * math.cos(tilt) + Vector3.new(0, math.sin(tilt), 0)) * (zoom or 12.5)
			)
		end,
		balcony = function(plot: number)
			local last: any, furthest = nil, 0
			local at = pictures[plot].Position
			for _, item in plots[plot]:FindFirstChild("Layout"):GetChildren() do
				local def = BuildCatalog.byId[item:GetAttribute("ItemId")]
				local away = (item.Pivot.Position - at).Magnitude
				if def.category == "Seating" and away > furthest then
					last, furthest = item, away
				end
			end
			local row = newInstance("Model", last.Name)
			row:SetAttribute("ItemId", last:GetAttribute("ItemId"))
			row:SetAttribute("Level", 1)
			row.Pivot = last.Pivot + Vector3.new(0, BuildCatalog.settings.levelHeight, 0)
			row.Size = last.Size
			row.Parent = last.Parent
		end,
		noCharacter = function()
			player.Character = nil :: any
		end,
		build = function(open: boolean)
			building = open
		end,
		run = function(seconds: number)
			local call = assert(step, "nothing bound to the frame")
			for _ = 1, math.ceil(seconds / FRAME) do
				now += FRAME
				serverNow += FRAME
				call(FRAME)
			end
		end,
		ceiling = function(): { any }
			local list = {}
			for _, child in workspace:GetChildren() do
				if child.Name == "CinemaCeiling" or child.Name == "CinemaSkirt" then
					table.insert(list, child)
				end
			end
			return list
		end,
		filmLight = function(plot: number): any
			return pictures[plot]:FindFirstChild("CinemaFilmLight")
		end,
		camera = function(): any
			return camera
		end,
		picture = function(plot: number): any
			return pictures[plot]
		end,
		lightsDown = controller.lightsDown,
		isWatching = controller.isWatching,
	}
end

-- What the client's Lighting holds, as a Mix.
local function lightOf(client: Client): CinemaLight.Mix
	local lighting = client.Lighting
	local color = lighting:FindFirstChild("IslandColor")
	local atmosphere = lighting:FindFirstChildOfClass("Atmosphere")
	local function rgb(value: any): CinemaLight.RGB
		return { value.R * 255, value.G * 255, value.B * 255 }
	end
	return {
		brightness = lighting.Brightness,
		ambient = rgb(lighting.Ambient),
		outdoorAmbient = rgb(lighting.OutdoorAmbient),
		colorShiftTop = rgb(lighting.ColorShift_Top),
		exposure = lighting.ExposureCompensation,
		diffuseScale = lighting.EnvironmentDiffuseScale,
		specularScale = lighting.EnvironmentSpecularScale,
		tint = rgb(color.TintColor),
		saturation = color.Saturation,
		contrast = color.Contrast,
		atmosphereColor = rgb(atmosphere.Color),
		haze = atmosphere.Haze,
		glare = atmosphere.Glare,
	}
end

local function sameLight(a: CinemaLight.Mix, b: CinemaLight.Mix): boolean
	for key, value in a :: any do
		local other = (b :: any)[key]
		if type(value) == "table" then
			for channel = 1, 3 do
				if math.abs(value[channel] - other[channel]) > 0.01 then
					return false
				end
			end
		elseif math.abs(value - other) > 1e-4 then
			return false
		end
	end
	return true
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local evening = CinemaLight.LOOKS.evening
	local up = evening.mix
	local dark = CinemaLight.mix(up, nil, 0, 1)
	local work = evening.work :: CinemaLight.Mix
	local seconds = CinemaLight.SECONDS

	-- The lights are all the way down, the ceiling out and over the camera.
	local function expectDark(client: Client, plot: number)
		expect(sameLight(lightOf(client), dark)).toBe(true)
		local parts = client.ceiling()
		expect(#parts).toBe(5)
		for _, part in parts do
			expect(part.Transparency).toBe(0)
			expect(part.CastShadow).toBe(true)
			expect(part.CanCollide or part.CanQuery or part.CanTouch).toBe(false)
		end
		expect(math.abs(client.filmLight(plot).Brightness - CinemaLight.SCREEN_LIGHT.brightness) < 1e-6).toBe(
			true
		)
		expect(math.abs(client.filmLight(plot).Range - 34) < 1e-6).toBe(true) -- the starter's depth
		local slab = parts[1]
		local eye = slab.CFrame:PointToObjectSpace(client.camera().CFrame.Position)
		expect(math.abs(eye.X) < slab.Size.X / 2 and math.abs(eye.Z) < slab.Size.Z / 2).toBe(true)
		expect(eye.Y < -slab.Size.Y / 2).toBe(true)
		-- No skirt between the camera and the picture's four corners.
		local picture = client.picture(plot)
		local from = client.camera().CFrame.Position
		for _, side in { -1, 1 } do
			for _, rise in { -1, 1 } do
				local corner = picture.CFrame:PointToWorldSpace(
					Vector3.new(side * 19.9, rise * 5.9, -picture.Size.Z / 2)
				)
				for index = 2, #parts do
					local skirt = parts[index]
					local p = skirt.CFrame:PointToObjectSpace(from)
					local q = skirt.CFrame:PointToObjectSpace(corner)
					if (p.Z > 0) ~= (q.Z > 0) and skirt.Size.X > skirt.Size.Z then
						error("a skirt hangs between the camera and the picture")
					end
				end
			end
		end
	end
	local function expectBright(client: Client)
		expect(sameLight(lightOf(client), up)).toBe(true)
		expect(#client.ceiling()).toBe(0)
		expect(client.filmLight(1)).toBeNil()
		expect(client.filmLight(2)).toBeNil()
	end

	describe("whether you watch a film (the NEXT GOAL chip folds then, D-098)", function()
		it("in the room, while its film is on, and not a moment longer", function()
			local client = startClient()
			client.film(1, -3)
			client.stand(1, 0, 13)
			client.run(2.5)
			expect(client.isWatching()).toBe(false) -- the doors are still open
			client.run(1)
			expect(client.isWatching()).toBe(true)
			client.run(Config.FILM_SECONDS)
			expect(client.isWatching()).toBe(false)
		end)

		it("not from the plaza, nor in a room whose film isn't on", function()
			local client = startClient()
			client.film(1, 5)
			client.film(2, -20)
			client.stand(1, 0, 120)
			client.run(0.5)
			expect(client.isWatching()).toBe(false)
			client.stand(2, 0, 13)
			client.run(0.5)
			expect(client.isWatching()).toBe(false)
			client.stand(1, 0, 13)
			client.run(0.5)
			expect(client.isWatching()).toBe(true)
		end)

		it("from a camera high over the walls too: you still stand in the room", function()
			local client = startClient()
			client.film(1, 5)
			client.stand(1, 0, 13, 0, 80, 60)
			client.run(0.5)
			expect(client.isWatching()).toBe(true)
			expect(client.lightsDown()).toBe(0)
		end)
	end)

	describe("lights down in the starter cinema (the real controller)", function()
		it("a film starts while you stand among the seats: dark in about 1.5 s", function()
			local client = startClient()
			client.film(1, -3)
			client.stand(1, 0, 13)
			client.run(2.5)
			expectBright(client)
			expect(client.lightsDown()).toBe(0)
			client.run(1)
			local halfway = lightOf(client).exposure
			expect(halfway < 0 and halfway > dark.exposure).toBe(true)
			expect(client.lightsDown() > 0 and client.lightsDown() < 1).toBe(true)
			client.run(seconds.down)
			expectDark(client, 1)
			expect(client.lightsDown()).toBe(1)
		end)
		it("wherever you stand in the room and look, the camera is under the ceiling", function()
			for _, spot in
				{ { 0, 1 }, { 0, 13 }, { 0, 24.5 }, { 30, 12 }, { -30, 20 }, { 30, 24 }, { -30, 1 } }
			do
				for _, yaw in { 0, 60, -60, 120, 180 } do
					local client = startClient()
					client.film(1, 5)
					client.stand(1, spot[1], spot[2], yaw)
					client.run(seconds.down + 0.5)
					expectDark(client, 1)
				end
			end
		end)
		it("on a balcony too, though it has no walls: at the usual camera angles, and steeper", function()
			for _, pitch in { 5, 15, 20, 30 } do
				local client = startClient()
				client.balcony(1)
				client.film(1, 5)
				client.stand(1, 4, 19, 0, pitch, nil, 1)
				client.run(2)
				expectDark(client, 1)
				client.stand(1, 4, 19, 0, pitch) -- and in the row under it
				client.run(2)
				expectDark(client, 1)
			end
		end)
		it("the ceiling reaches COVER studs past the room, which ends at its own walls", function()
			local client = startClient()
			client.film(1, 5)
			client.stand(1, 0, 13)
			client.run(2)
			local size = client.ceiling()[1].Size
			-- the wine walls stand 31 studs each side of the picture's middle; the
			-- last row is 19 ahead of it and nothing closes the room behind it
			local pad, past = CinemaLight.PAD, CinemaLight.COVER
			expect(math.abs(size.X - 2 * (31 + past)) < 1e-3).toBe(true)
			expect(math.abs(size.Z - (pad.back + 19 + pad.front + 2 * past)) < 1e-3).toBe(true)
		end)
		it("the film ends: the lights come up in under a second, every value back", function()
			local client = startClient()
			client.film(1, Config.FILM_SECONDS - 3)
			client.stand(1, 0, 13)
			client.run(2.8)
			expectDark(client, 1)
			client.run(0.4 + seconds.up)
			expectBright(client)
			expect(client.lightsDown()).toBe(0)
		end)
		it("you walk out to the lobby: the lights come up; back in, they go down again", function()
			local client = startClient()
			client.film(1, 2)
			client.stand(1, 0, 20)
			client.run(2)
			expectDark(client, 1)
			client.stand(1, 0, 34, 180)
			client.run(0.3 + seconds.up)
			expectBright(client)
			client.stand(1, 0, 20)
			client.run(0.3 + seconds.down)
			expectDark(client, 1)
		end)
		it("in the lobby, at the counters and on the street the film changes nothing", function()
			local client = startClient()
			client.film(1, 2)
			for _, spot in
				{ { 0, 30 }, { 24, 34 }, { -24, 34 }, { -18, 50 }, { 0, 56 }, { 0, 90 }, { 40, 12 } }
			do
				client.stand(1, spot[1], spot[2])
				client.run(2)
				expectBright(client)
			end
		end)
		it("you look from over the walls: the ceiling is gone at once, then the lights come up", function()
			local client = startClient()
			client.film(1, 2)
			client.stand(1, 0, 13)
			client.run(2)
			expectDark(client, 1)
			client.stand(1, 0, 13, 0, 60, 30)
			client.run(FRAME)
			for _, part in client.ceiling() do
				expect(part.Transparency).toBe(1)
			end
			client.run(seconds.up + 0.1)
			expectBright(client)
			client.stand(1, 0, 13)
			client.run(seconds.down + 0.1)
			expectDark(client, 1)
		end)
		it("a camera moving along the ceiling's height doesn't blink", function()
			local client = startClient()
			client.film(1, 2)
			client.stand(1, 0, 13)
			client.run(2)
			-- 42 degrees: over where the lights start down, under where they come up
			client.stand(1, 0, 13, 0, 42)
			client.run(3)
			expectDark(client, 1)
			client.stand(1, 0, 13, 0, 70)
			client.run(2)
			expectBright(client)
			client.stand(1, 0, 13, 0, 42)
			client.run(3)
			expectBright(client)
		end)
		it("the ceiling stays the same parts while the film runs", function()
			local client = startClient()
			client.film(1, 2)
			client.stand(1, 0, 13)
			client.run(2)
			local before = client.ceiling()
			client.run(10) -- the rooms are worked out again every 2 s
			local after = client.ceiling()
			for index, part in before do
				expect(after[index]).toBe(part)
			end
		end)
	end)

	describe("build mode (the real controller)", function()
		it("opens to the work light, in the dark room too, and closes back", function()
			local client = startClient()
			client.film(1, 2)
			client.stand(1, 0, 13)
			client.run(2)
			expectDark(client, 1)
			client.build(true)
			client.run(seconds.up + 0.1)
			expect(sameLight(lightOf(client), work)).toBe(true)
			expect(#client.ceiling()).toBe(0)
			client.build(false)
			client.run(seconds.down + 0.3)
			expectDark(client, 1)
		end)
		it("between films it goes back to the evening", function()
			local client = startClient()
			client.film(1, -30)
			client.stand(1, 0, 40)
			client.build(true)
			client.run(1)
			expect(sameLight(lightOf(client), work)).toBe(true)
			client.build(false)
			client.run(1)
			expectBright(client)
		end)
	end)

	describe("other cinemas and other cases (the real controller)", function()
		it("a friend's cinema has its own film, turned round or not", function()
			local client = startClient()
			client.film(1, -20)
			client.film(2, 5)
			client.stand(1, 0, 13)
			client.run(2)
			expectBright(client)
			client.stand(2, 4, 20)
			client.run(2)
			expectDark(client, 2)
			expect(client.filmLight(1)).toBeNil()
		end)
		it("from one dark room to another the lights come up in between", function()
			local client = startClient()
			client.film(1, 5)
			client.film(2, 5)
			client.stand(1, 0, 13)
			client.run(2)
			expectDark(client, 1)
			client.stand(2, 0, 13)
			local brightest = -math.huge
			for _ = 1, 10 do
				client.run(0.1)
				brightest = math.max(brightest, lightOf(client).exposure)
			end
			expect(math.abs(brightest - up.exposure) < 0.1).toBe(true)
			client.run(0.3 + seconds.down)
			expectDark(client, 2)
			expect(client.filmLight(1)).toBeNil()
		end)
		it("with no character, where the camera is counts", function()
			local client = startClient()
			client.film(1, 5)
			client.stand(1, 0, 8)
			client.noCharacter()
			client.run(2)
			expectDark(client, 1)
		end)
		it("the server changes the light while the lights are up: that is what comes back", function()
			local client = startClient()
			client.film(1, -10)
			client.stand(1, 0, 13)
			client.run(2)
			client.Lighting.Brightness = 3
			client.run(2)
			client.film(1, 2)
			client.run(2)
			expect(math.abs(client.Lighting.Brightness - 3 * CinemaLight.DOWN.brightness) < 1e-6).toBe(true)
			client.film(1, -20)
			client.run(2)
			expect(client.Lighting.Brightness).toBe(3)
		end)
		it("a screen without a show clock stays lit", function()
			local client = startClient()
			client.stand(1, 0, 13)
			client.run(2)
			expectBright(client)
		end)
		it("the classic look: nothing runs", function()
			local client = startClient("classic")
			expect(next(client.bound)).toBeNil()
		end)
	end)
end
