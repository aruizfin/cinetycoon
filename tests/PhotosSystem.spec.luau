--!strict
-- Runs the REAL server/Systems/Photos.luau against fake systems (D-103,
-- "Catch it on camera"): a star's stop from its carpet to its ticket, and
-- that a client can only ask. The photo counts for what the server saw,
-- nobody shoots somebody else's star, and one tap works only on a Rare or an
-- Epic that really walks past.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local TestKit = require("./TestKit")
local Album = require("../src/shared/Logic/Photos")
local CarpetShow = require("../src/shared/Logic/CarpetShow")
local IslandLayout = require("../src/shared/Logic/IslandLayout")
local PhotoMoments = require("../src/shared/Logic/PhotoMoments")
local PhotoStop = require("../src/shared/Logic/PhotoStop")
local Rarity = require("../src/shared/Logic/Rarity")
local RateLimiter = require("../src/shared/Logic/RateLimiter")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local WALRUS, FOX, OPOSSUM = "GluGluTricheco", "MahMahVolpe", "BuBuOpossum"
local RARITIES: { [string]: string } = {
	[WALRUS] = "Legendary",
	[FOX] = "Epic",
	[OPOSSUM] = "Rare",
}

-- Config uses Roblox types (Color3): only the table asked for, from its text.
local function configTable(name: string): any
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, `\n\t{name} = (%b\{\})`)
	assert(block, `Config's {name} table not found`)
	return luau.load(`return {block}`)()
end

local function newSignal(): any
	local handlers: { (...any) -> () } = {}
	return {
		Connect = function(_, handler: (...any) -> ())
			table.insert(handlers, handler)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...: any)
			for _, handler in handlers do
				handler(...)
			end
		end,
	}
end

local function folder(children: { [string]: any }): any
	return {
		WaitForChild = function(_, name: string): any
			return assert(children[name], `fake instance has no child {name}`)
		end,
	}
end

-- A stand-in for an Instance: attributes, children by name, a place.
local function thing(name: string, class: string, at: any?): any
	local attributes: { [string]: any } = {}
	local self = { Name = name, children = {}, Parent = nil, gone = false, at = at } :: any
	function self.IsA(_, what: string): boolean
		return what == class or (what == "BasePart" and class == "Part")
	end
	function self.SetAttribute(_, key: string, value: any)
		attributes[key] = value
	end
	function self.GetAttribute(_, key: string): any
		return attributes[key]
	end
	function self.FindFirstChild(_, key: string): any
		return self.children[key]
	end
	function self.PivotTo(_, where: any)
		self.at = where
	end
	function self.GetPivot(_): any
		return self.at
	end
	function self.Destroy(_)
		self.gone = true
		self.Parent = nil
	end
	return self
end

type Server = {
	Photos: any,
	rules: any,
	join: (userId: number) -> any,
	news: (player: any, kind: string?) -> { any }, -- what the server told them since the last call
	ask: (player: any, action: unknown, first: unknown?, second: unknown?) -> (), -- their client's PhotoRequest
	run: (seconds: number) -> (),
	flashes: () -> number,
	album: (player: any) -> Album.Album,
	layout: (player: any) -> { any },
	star: (player: any, id: number) -> any, -- the walrus comes and stands on its mark: its model
	guest: (player: any, id: number, species: string?, studs: number) -> any, -- one who walks past them
	served: () -> { any },
	over: () -> { number }, -- ids of the stars who went on to the booth
	ticket: (player: any, species: string) -> (),
}

local function startServer(): Server
	local rules = configTable("Photos")
	local now = 1000
	local profiles: { [any]: any } = {}
	local plots: { [any]: any } = {}
	local told: { [any]: { any } } = {}
	local flashes = 0
	local served: { any } = {}
	local over: { number } = {}
	local loaded: { (any) -> () } = {}
	local heartbeat, request, removing = newSignal(), newSignal(), newSignal()
	local released: { (any) -> () } = {}

	local modules: { [any]: any } = {}
	local function token(name: string, module: any): any
		local key = { name = name }
		modules[key] = module
		return key
	end

	local serial = 0
	local Creatures = {
		TAG = "Creature",
		getSpecies = function(id: string): any
			return if RARITIES[id] then { id = id, rarity = RARITIES[id], displayName = id } else nil
		end,
		isCreature = function(model: any): boolean
			return model:GetAttribute("Species") ~= nil
		end,
		build = function(): any
			return nil -- no meshes in here
		end,
		playAction = function(model: any, action: string): number
			serial += 1
			model.action, model.serial, model.startedAt = action, serial, now
			return serial
		end,
		playServed = function(model: any)
			table.insert(served, model)
		end,
	}
	local base = { CFrame = CFrame.new(), Size = Vector3.new(120, 1, 120) }
	local systems = folder({
		PlayerData = token("PlayerData", {
			get = function(player: any): any
				return profiles[player]
			end,
			onLoaded = function(callback: (any) -> ())
				table.insert(loaded, callback)
			end,
		}),
		Remotes = token("Remotes", {
			get = function(name: string): any
				if name == "PhotoRequest" then
					return { OnServerEvent = request }
				elseif name == "PhotoNews" then
					return {
						FireClient = function(_, player: any, news: any)
							table.insert(told[player], news)
						end,
					}
				end
				assert(name == "PhotoFlash", `unexpected remote {name}`)
				return {
					FireAllClients = function()
						flashes += 1
					end,
				}
			end,
		}),
		Greybox = token("Greybox", {
			islandParams = function(): any
				return { sidewalk = 10, roadWidth = 28 }
			end,
		}),
		Plots = token("Plots", {
			getPlot = function(player: any): any
				return plots[player]
			end,
			cinemaName = function(): string
				return "The Test Palace"
			end,
			onReleased = function(callback: (any) -> ())
				table.insert(released, callback)
			end,
		}),
		Build = token("Build", {
			doors = function(): any
				return {
					waysIn = { { Vector3.new(0, 1, -90), Vector3.new(0, 1, -60) } },
					entrance = Vector3.new(0, 1, -50),
				}
			end,
			lineSpots = function(): any
				return { Vector3.new(0, 1, -40) }
			end,
		}),
	})
	local carpets = newSignal()
	local RedCarpet = {
		TAG = "RedCarpet",
		OWNER = "OwnerUserId",
		GUEST = "GuestId",
		RARITY = "Rarity",
		SINCE = "Since",
		CLOSING = "Closing",
		KERB = 0.25,
		CAMERA_HEIGHT = 5.6,
		build = function(): any
			local carpet = thing("RedCarpet", "Model")
			carpets:Fire(carpet)
			return carpet
		end,
	}
	local services: { [string]: any } = {
		Players = { PlayerRemoving = removing },
		RunService = { Heartbeat = heartbeat },
		CollectionService = { AddTag = function() end, RemoveTag = function() end },
		Workspace = {
			GetServerTimeNow = function(): number
				return now
			end,
		},
		ReplicatedStorage = folder({
			Shared = folder({
				Config = token("Config", {
					Photos = rules,
					RarityTiers = {
						{ id = "Common" },
						{ id = "Rare" },
						{ id = "Epic" },
						{ id = "Legendary", announce = true },
						{ id = "Mythic", announce = true },
					},
					GUEST_WALK_SPEED = 10,
				}),
				BuildCatalog = token("BuildCatalog", {
					byId = { star_wall = { id = "star_wall", photos = true }, lamp = { id = "lamp" } },
				}),
				Creatures = token("Creatures", Creatures),
				RedCarpet = token("RedCarpet", RedCarpet),
				Logic = folder({
					CarpetShow = token("CarpetShow", CarpetShow),
					CreaturePose = token("CreaturePose", {}),
					IslandLayout = token("IslandLayout", IslandLayout),
					PhotoMoments = token("PhotoMoments", PhotoMoments),
					Photos = token("Album", Album),
					PhotoStop = token("PhotoStop", PhotoStop),
					ProfileSchema = token("ProfileSchema", {}),
					Rarity = token("Rarity", Rarity),
					RateLimiter = token("RateLimiter", RateLimiter),
				}),
			}),
		}),
	}
	local environment = {
		game = {
			GetService = function(_, name: string): any
				return assert(services[name], `no fake service {name}`)
			end,
		},
		script = { Parent = systems },
		os = {
			clock = function(): number
				return now
			end,
		},
		task = {
			spawn = function(call: (...any) -> (), ...: any)
				assert(coroutine.resume(coroutine.create(call), ...))
			end,
		},
		Instance = {
			new = function(class: string): any
				return thing(class, class)
			end,
		},
		-- Always the same dice: the move to catch every time, one in a row.
		Random = {
			new = function(): any
				return {
					NextNumber = function(): number
						return 0.5
					end,
				}
			end,
		},
		Vector3 = Vector3,
		CFrame = CFrame,
		Enum = { ModelStreamingMode = { Atomic = "Atomic" } },
		require = function(key: any): any
			return assert(modules[key], "unexpected require")
		end,
	}
	local Photos = luau.load(fs.readFile("src/server/Systems/Photos.luau"), {
		debugName = "Photos",
		environment = environment,
	})()
	Photos.init()
	Photos.start()
	Photos.onOver(function(_: any, guestId: number)
		table.insert(over, guestId)
	end)

	local function run(seconds: number)
		local stop = now + seconds
		while now < stop - 1e-6 do
			now = math.min(now + 0.05, stop)
			heartbeat:Fire()
		end
	end

	local server: Server
	server = {
		Photos = Photos,
		rules = rules,
		join = function(userId: number): any
			local player = thing(`Player{userId}`, "Player")
			player.UserId = userId
			local character = thing("Character", "Model")
			local root = thing("HumanoidRootPart", "Part")
			root.Position = Vector3.new(0, 3, -30)
			character.children.HumanoidRootPart = root
			player.Character = character
			local plot = thing(`Plot{userId}`, "Model")
			plot.PrimaryPart = base
			plot.children.Guests = thing("Guests", "Folder")
			plots[player], told[player] = plot, {}
			profiles[player] = { photos = {}, layout = { { itemId = "lamp" } } }
			for _, callback in loaded do
				callback(player)
			end
			return player
		end,
		news = function(player: any, kind: string?): { any }
			local all: { any } = {}
			for _, news in told[player] do
				if kind == nil or news.kind == kind then
					table.insert(all, news)
				end
			end
			told[player] = {}
			return all
		end,
		ask = function(player: any, action: unknown, first: unknown?, second: unknown?)
			run(0.2) -- nobody asks twice in the same moment
			request:Fire(player, action, first, second)
		end,
		run = run,
		flashes = function(): number
			return flashes
		end,
		album = function(player: any): Album.Album
			return profiles[player].photos
		end,
		layout = function(player: any): { any }
			return profiles[player].layout
		end,
		star = function(player: any, id: number): any
			assert(Photos.begin(player, id, WALRUS, "Legendary"), "it gets its carpet")
			local model = thing(`Guest{id}`, "Model", CFrame.new(0, 3, -90))
			model:SetAttribute("Species", WALRUS)
			model.Parent = plots[player].children.Guests
			plots[player].children.Guests.children[model.Name] = model
			run(3)
			Photos.onMark(player, id, model)
			return model
		end,
		guest = function(player: any, id: number, species: string?, studs: number): any
			local root = player.Character.children.HumanoidRootPart
			local model = thing(`Guest{id}`, "Model", CFrame.new(root.Position + Vector3.new(studs, 0, 0)))
			model.PrimaryPart = { Anchored = false }
			model:SetAttribute("Species", species)
			plots[player].children.Guests.children[model.Name] = model
			return model
		end,
		served = function(): { any }
			return served
		end,
		over = function(): { number }
			return over
		end,
		ticket = function(player: any, species: string)
			Photos.visited(player, species)
		end,
	}
	return server
end

-- Runs until the star makes the move everybody waits for, `seconds` into it.
local function untilMoment(server: Server, model: any, seconds: number)
	local before = model.serial
	for _ = 1, 400 do
		if model.serial ~= before and model.action == "BrainFreeze" then
			break
		end
		server.run(0.05)
	end
	server.run(seconds - 0.2) -- asking takes the rest
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Photos: a star's stop", function()
		it("a carpet, an invitation, three photos at most, and on to the booth", function()
			local server = startServer()
			local ann = server.join(1)
			local star = server.star(ann, 7)
			expect(server.Photos.busy(ann)).toBe(true)
			local invited = server.news(ann, "stop")[1]
			expect(invited.guestId).toBe(7)
			expect(invited.goal).toBe("first")
			expect(invited.seconds).toBe(server.rules.waitSeconds)

			server.ask(ann, "open")
			expect(server.news(ann, "open")[1].left).toBe(3)
			untilMoment(server, star, 1.6)
			server.ask(ann, "snap", star.serial, 1.6)
			local taken = server.news(ann, "taken")[1]
			expect(taken.verdict).toBe("perfect")
			expect(taken.stars).toBe(3)
			expect(server.flashes()).toBe(1)

			server.run(server.rules.byeSeconds + 0.2)
			local news = server.news(ann)
			expect(news[1].kind).toBe("over")
			expect(news[2].kind).toBe("kept")
			expect(news[2].outcome).toBe("new")
			expect(server.album(ann)[WALRUS].stars).toBe(3)
			expect(server.over()).toEqual({ 7 })
			server.run(CarpetShow.DOWN_SECONDS + 2)
			expect(server.Photos.busy(ann)).toBe(false)
		end)

		it("says what the photo adds, and whether a wall is there to hang it", function()
			local server = startServer()
			local ann = server.join(1)
			for _, wall in { false, true } do
				if wall then
					table.insert(server.layout(ann), { itemId = "star_wall" })
				end
				local star = server.star(ann, if wall then 9 else 7)
				server.ask(ann, "open")
				untilMoment(server, star, 0.6) -- too early the first time, then right
				server.ask(ann, "snap", star.serial, 0.6)
				if wall then
					server.run(0.8)
					server.ask(ann, "snap", star.serial, 1.6)
				end
				server.ask(ann, "close")
				local kept = server.news(ann, "kept")[1]
				expect(kept.stars).toBe(if wall then 3 else 2)
				expect(kept.outcome).toBe(if wall then "better" else "new")
				expect(kept.appeal).toBe(server.rules.appealPerStar * (if wall then 1 else 2))
				expect(kept.hangs).toBe(wall)
				server.run(CarpetShow.DOWN_SECONDS + 2)
			end
		end)

		it("goes on by itself when nobody comes, and nobody gets a photo", function()
			local server = startServer()
			local ann = server.join(1)
			server.star(ann, 7)
			server.run(server.rules.waitSeconds + 0.5)
			local over = server.news(ann, "over")[1]
			expect(over.kept).toBe(false)
			expect(server.over()).toEqual({ 7 })
			expect(server.album(ann)[WALRUS]).toBeNil()
		end)

		it("is over when its owner leaves or its cinema goes: nothing stays", function()
			local server = startServer()
			local ann = server.join(1)
			server.star(ann, 7)
			server.ask(ann, "open")
			server.ask(ann, "close")
			server.run(CarpetShow.DOWN_SECONDS + 2)
			expect(server.Photos.busy(ann)).toBe(false)
			server.ask(ann, "snap", 1, 0.5) -- there is no star any more
			expect(#server.news(ann, "taken")).toBe(0)
		end)
	end)

	describe("Photos: a client can only ask", function()
		it("the photo is what the server saw, whatever the client says", function()
			local server = startServer()
			local cheat = server.join(1)
			local star = server.star(cheat, 7)
			server.ask(cheat, "open")
			-- The move began a moment ago; the client swears it was perfect.
			untilMoment(server, star, 0.3)
			server.ask(cheat, "snap", star.serial, 1.6)
			local taken = server.news(cheat, "taken")[1]
			expect(taken.verdict).toBe("early")
			expect(taken.stars).toBe(2)
			-- Long after the move, it says so again: too long ago to believe.
			server.run(1.2 + server.rules.lagSeconds + 1.2)
			server.ask(cheat, "snap", star.serial, 1.6)
			expect(server.news(cheat, "taken")[1].stars < 3).toBe(true)
		end)

		it("rubbish does nothing, and nobody shoots faster than a camera", function()
			local server = startServer()
			local cheat = server.join(1)
			server.star(cheat, 7)
			server.news(cheat)
			server.ask(cheat, "snap", 1, 0.5) -- before the camera is out
			server.ask(cheat, "open")
			for _, value in { "1", true, 0 / 0, {} } :: { any } do
				server.ask(cheat, "snap", 1, value)
			end
			server.ask(cheat, 5)
			server.ask(cheat, "money", 1000000)
			server.ask(cheat, "tap", "Guest7")
			server.ask(cheat, "tap", 7) -- a star's photo is taken on its carpet
			expect(#server.news(cheat, "taken")).toBe(0)
			for _ = 1, 8 do
				server.ask(cheat, "snap", nil, 0)
			end
			expect(#server.news(cheat, "taken")).toBe(3)
		end)

		it("nobody touches somebody else's star or guests", function()
			local server = startServer()
			local ann, bob = server.join(1), server.join(2)
			server.star(ann, 7)
			server.guest(ann, 8, FOX, 5)
			server.album(bob)[WALRUS] = { stars = 1, visits = 1 }
			server.ask(bob, "open")
			server.ask(bob, "snap", 1, 1.6)
			server.ask(bob, "close")
			server.ask(bob, "tap", 8)
			expect(#server.news(bob)).toBe(0)
			expect(server.Photos.busy(ann)).toBe(true)
			server.ask(ann, "open")
			expect(#server.news(ann, "open")).toBe(1)
		end)
	end)

	describe("Photos: one tap on a Rare or an Epic", function()
		it("only once a star has come, once each, and it does its thing", function()
			local server = startServer()
			local ann = server.join(1)
			local fox = server.guest(ann, 8, FOX, 10)
			server.ask(ann, "tap", 8)
			expect(#server.news(ann, "kept")).toBe(0)

			server.ticket(ann, WALRUS)
			server.ask(ann, "tap", 8)
			local kept = server.news(ann, "kept")[1]
			expect(kept.species).toBe(FOX)
			expect(kept.appeal).toBe(server.rules.appealPerStar)
			expect(server.served()).toEqual({ fox })
			server.ask(ann, "tap", 8)
			expect(#server.news(ann, "kept")).toBe(0)
			expect(server.album(ann)[FOX].stars).toBe(1)
		end)

		it("not from far away, not on a seat, not a person", function()
			local server = startServer()
			local ann = server.join(1)
			server.ticket(ann, WALRUS)
			server.guest(ann, 8, FOX, server.rules.tapStuds + 1)
			local seated = server.guest(ann, 9, OPOSSUM, 5)
			seated.PrimaryPart.Anchored = true
			server.guest(ann, 10, nil, 5)
			for _, id in { 8, 9, 10, 11 } do
				server.ask(ann, "tap", id)
			end
			expect(#server.news(ann, "kept")).toBe(0)
			seated.PrimaryPart.Anchored = false
			server.ask(ann, "tap", 9)
			expect(#server.news(ann, "kept")).toBe(1)
		end)
	end)

	describe("Photos: who came", function()
		it("a frame turns silver and gold with its visits, and only with a photo in it", function()
			local server = startServer()
			local ann = server.join(1)
			for _ = 1, server.rules.silverVisits do
				server.ticket(ann, WALRUS)
			end
			expect(#server.news(ann, "frame")).toBe(0)
			server.album(ann)[WALRUS].stars = 1
			for _ = server.rules.silverVisits + 1, server.rules.goldVisits do
				server.ticket(ann, WALRUS)
			end
			local frames = server.news(ann, "frame")
			expect(#frames).toBe(1)
			expect(frames[1].frame).toBe("gold")
			server.ticket(ann, "NobodyKnowsIt")
			expect(server.album(ann).NobodyKnowsIt).toBeNil()
		end)

		it("every screen can read whose photos hang where", function()
			local server = startServer()
			local ann = server.join(1)
			server.ticket(ann, WALRUS)
			local shown = Album.decode(ann:GetAttribute("Photos"))
			expect(shown[WALRUS].visits).toBe(1)
			expect(server.Photos.any(ann)).toBe(false)
			expect(server.Photos.appeal(ann)).toBe(0)
			server.guest(ann, 8, FOX, 10)
			server.ask(ann, "tap", 8)
			expect(Album.decode(ann:GetAttribute("Photos"))[FOX].stars).toBe(1)
			expect(server.Photos.any(ann)).toBe(true)
			expect(server.Photos.appeal(ann)).toBe(server.rules.appealPerStar)
		end)
	end)
end
