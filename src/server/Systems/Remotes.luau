--!strict
-- Remotes: creates every RemoteEvent in one place, so the full list of things
-- a client can ask the server to do is visible at a glance.
--
-- SECURITY RULE: anything a client sends is a request, never a fact.
-- Every handler must check: argument types, the player's data is loaded,
-- rate limit, and that the request is allowed (cost, distance, ownership).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local folder: Folder? = nil

local REMOTE_NAMES = {
	"RequestUpgrade", -- client -> server: (upgradeId: string)
	"Announce", -- server -> clients (everyone, or one player): (text: string, kind: string?, topic: string?), kind = "info" (default), "success", "warning", "error", "rarity" (gold toast), "legendary" (the banner) or "mythic" (the banner, titled MYTHIC GUEST!); topic names a kind of notice the client may keep quiet (ToastController.mute: "turnedAway" during the guide) or one with its own sound ("land": land bought, a floor unlocked, a basement dug; D-063); docs/05-UI.md section 9. The server never listens to it.
	"StarArrival", -- server -> all clients: { cframe: CFrame (a cinema's guest entrance, looking out to the street), rarity: string, ownerUserId: number }, a star guest is walking in: roll out the red carpet (D-045). Never listened to.
	"ServiceFx", -- server -> all clients: a confirmed sale to animate (see BoxOffice). Never listened to.
	-- Build mode (Build.luau; contract in docs/05-UI.md section 9):
	"RequestPlace", -- client -> server: (requestId: number, itemId: string, x: number, z: number, rotation: number, color: string?, finish: string?, level: number?, lift: number?, tall: number?), the paint it comes in (D-030), the floor (docs/16-FLOORS.md), the studs it is raised (D-049; a wall piece on top of another: the top of that one) and a wall piece's height (D-053)
	"RequestMove", -- client -> server: (requestId: number, placedId: number, x: number, z: number, rotation: number, level: number?, lift: number?, tall: number?), lift nil = as high as it was (D-049), tall nil = as tall as it was, 0 = its own height (D-053)
	"RequestSell", -- client -> server: (requestId: number, placedId: number)
	"RequestPaint", -- client -> server: (requestId: number, placedIds: { number }, color: string, finish: string, floors: { number }?), color and finish each "" (keep), "original" or an id (D-030, BuildPaint); floors: level, x0, z0, x1, z1 per rectangle of floor laid upstairs (D-044, FloorAreas.readRects)
	"RequestPlaceMany", -- client -> server: (requestId: number, entries: { { itemId: string, x: number, z: number, rotation: number, level: number?, lift: number?, tall: number? } }, color: string?, finish: string?), a whole line or floor area, all or nothing (D-031)
	"RequestSwap", -- client -> server: (requestId: number, placedId: number, itemId: string), a wall piece into another in place (D-031)
	"RequestUndo", -- client -> server: (requestId: number), takes back the newest build action (D-031)
	"RequestFloor", -- client -> server: (requestId: number, action: "lay" | "erase", level: number, x0: number, z0: number, x1: number, z1: number), the floor over cells [x0, x1) x [z0, z1) upstairs, less the cells at fault (D-044)
	"RequestFloorRoom", -- client -> server: (requestId: number, level: number, x: number, z: number, action: "lay" | "walls" | "erase"), the floor on `level` over the room round cell (x, z) below: laid, laid with the room's walls copied up onto it, or taken up (D-044)
	"BuildResult", -- server -> one client: (requestId: number, ok: boolean, reason: string?, info: { kind: string, count: number, cash: number, cells: number? }?), info = what an undo took back, or what the floor tool did (kind "floor": cells laid or taken up; kind "room": walls copied up, cash spent as a negative, `cells` laid or taken up)
	"RequestBuyLand", -- client -> server: (col: number, row: number), same rules as the FOR SALE signs
	"RequestBuyFloor", -- client -> server: (col: number, row: number, level: number), a floor tile over land (docs/16-FLOORS.md)
	"CleanFx", -- server -> all clients: { position: Vector3, actorUserId: number (0 = the hired cleaner) }, a seat just cleaned (Cleaning). Never listened to.
	"RequestSetting", -- client -> server: (key: string, value: number | string), one of the player's settings (Settings, SettingsRules; docs/05-UI.md section 8)
	"GoalDone", -- server -> one client: { id: string, reward: number }, a NEXT GOAL just done and paid (Goals, D-054): the chip celebrates. Never listened to.
	"FilmUnlocked", -- server -> one client: { title: string, owned: number, total: number }, a film the player just won (Films, D-083): the NEW FILM banner; it premieres on their next show. Never listened to.
	"WelcomeBack", -- server -> one client: { amount: number, away: number, counted: number, capped: boolean, boost: number, share: number, maxSeconds: number }, what the staff earned while the player was away, ALREADY PAID (OfflineEarnings, D-023, D-078): the Welcome Back card shows it. Never listened to.
	"RequestCinemaName", -- client -> server: (requestId: number, name: string), the name for your cinema's sign (CinemaNames, D-058): the server cleans it (Logic/CinemaName), runs Roblox's text filter for everyone and saves it
	"CinemaNameResult", -- server -> one client: (requestId: number, ok: boolean, problem: string?, seconds: number?), problem = a Logic/CinemaName.Problem ("short", "filtered", "wait", ...), seconds = how long until a rename is allowed (problem "wait")
	"StreetInView", -- client -> server: (free: boolean), whether the player can see the street now: out of build mode, with the guide done (StarWaitController, D-103). A star guest waits outside until they can (StarWait), two minutes at most
	"PhotoRequest", -- client -> server: (action: "open" | "snap" | "close" | "tap", ...), the owner's camera (Photos, D-103): take it out for the star on their carpet, take a photo ("snap", serial: number?, seconds: number: the star's move on their screen and how long ago it began there), put it away (or send the star on without one), or take the photo of a Rare or an Epic in their cinema ("tap", guestId: number). The server scores every photo itself
	"PhotoNews", -- server -> one client: { kind: "stop" | "open" | "taken" | "over" | "kept" | "frame", ... }, what happens with their photos (Photos, PhotoController). Never listened to.
	"PhotoFlash", -- server -> all clients: { position: Vector3, ownerUserId: number }, a photo was just taken on a red carpet: a flash there. Never listened to.
	"BuildOpened", -- client -> server: (), build mode just opened (FunnelController): a hint for the new-player funnel only (Funnel, D-069). It changes nothing in the game; the server reads no arguments, one a second at most
}

function Remotes.get(name: string): RemoteEvent
	assert(folder ~= nil, "Remotes.get called before Remotes.init")
	local remote = folder:FindFirstChild(name)
	assert(remote ~= nil and remote:IsA("RemoteEvent"), `unknown remote {name}`)
	return remote
end

function Remotes.init()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Remotes"
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = newFolder
	end
	newFolder.Parent = ReplicatedStorage
	folder = newFolder
end

function Remotes.start() end

return Remotes
