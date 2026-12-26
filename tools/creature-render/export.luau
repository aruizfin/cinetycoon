--!strict
-- Exports creature species sheets as JSON for the concept renderer
-- (render.js), after the same checks tests/CreatureSpec.spec.luau runs on the
-- game's creatures. Each creature is posed with Logic/CreaturePose (idle,
-- walk, sit, and the actions of its gags: the Pellicano's Honk and Snap,
-- Stellina's StarPose and Kiss, the walrus's Brrr and BrainFreeze, the
-- opossum's Tiptoe and PlayDead, with its props as its gag's cues show, hide
-- and drop them) and with render-only poses for concept gags that have no
-- code yet (poses.luau).
--
-- Usage, from the repo root:
--   lune run tools/creature-render/export -- /tmp/creatures.json
-- Then: node tools/creature-render/render.js /tmp/creatures.json docs/creatures/img/roster
--
-- Concept sheets live in tools/creature-render/concepts/. They use the exact
-- format of src/shared/Creatures/<Species>.luau, so a concept becomes a game
-- creature by moving its file into src and adding it to Creatures/init.luau.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local CreatureSpec = require("../../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../../src/shared/Logic/CreaturePose")
local RenderPoses = require("./poses")

type Species = CreatureSpec.Species
type Pose = CreaturePose.Pose

-- Every sheet to export, in roster order. `status` is shown on the renders.
-- A variant sheet (a Mythic) names the sheet it recolours in `base`.
local SHEETS: { { path: string, status: string, base: string? } } = {
	{ path = "../../src/shared/Creatures/CiakCiakPellicano", status = "MVP, in game" },
	{ path = "../../src/shared/Creatures/OcchioOcchioTarsio", status = "in game, blocky stand-in" },
	{ path = "../../src/shared/Creatures/BuBuOpossum", status = "in game, blocky stand-in" },
	{ path = "../../src/shared/Creatures/MahMahVolpe", status = "in game, blocky stand-in" },
	{ path = "../../src/shared/Creatures/HopHopScoiattolo", status = "in game, blocky stand-in" },
	{ path = "./concepts/RonfRonfBradipo", status = "concept" },
	{ path = "./concepts/ClicClicLucciola", status = "concept" },
	{ path = "./concepts/BeBePecorcorn", status = "concept" },
	{ path = "./concepts/TadaTadaFalena", status = "concept" },
	{ path = "../../src/shared/Creatures/MuahMuahStellina", status = "in game, blocky stand-in" },
	{
		path = "../../src/shared/Creatures/DiamondStellina",
		base = "../../src/shared/Creatures/MuahMuahStellina",
		status = "in game, blocky stand-in",
	},
	{ path = "../../src/shared/Creatures/GluGluTricheco", status = "in game, blocky stand-in" },
}

-- Height range per tier, in studs (an avatar is about 5; doorways are 8+).
-- A Mythic is a Legendary in a new finish.
local HEIGHTS: { [string]: { number } } = {
	Rare = { 4, 6.5 },
	Epic = { 5, 7.5 },
	Legendary = { 6.5, 8.5 },
	Mythic = { 6.5, 8.5 },
}

-- When to show each action of a gag: its most telling moment, in seconds.
local ACTION_SHOTS: { [string]: { { name: string, time: number } } } = {
	Honk = { { name = "Arrival: honk", time = 0.6 } },
	Snap = { { name = 'Served: "CIAK!"', time = 0.25 } },
	StarPose = {
		{ name = "Arrival: the red carpet pose", time = 0.5 },
		{ name = "Arrival: peeks over the shades and winks", time = 1.2 },
	},
	Kiss = {
		{ name = 'Served: "MUAH!" (glove to lips)', time = 0.38 },
		{ name = "Served: the kiss thrown to you", time = 0.7 },
	},
	Brrr = { { name = 'Arrival: "BRRR!"', time = 0.5 } },
	BrainFreeze = {
		{ name = "Served: both slushies up the straws", time = 0.5 },
		{ name = "Served: paddles on their way up", time = 1.05 },
		{ name = 'Served: "GLU GLU!", then BRAIN FREEZE', time = 1.7 },
	},
	Blink = { { name = "Arrival: its glasses hop on its face", time = 0.2 } },
	Occhio = {
		{ name = 'Served: "OCCHIO!" (the glasses jump at you)', time = 0.2 },
		{ name = "Served: and fly back on", time = 0.8 },
	},
	Tiptoe = { { name = "Arrival: a glance over each shoulder", time = 0.5 } },
	PlayDead = {
		{ name = 'Served: "BU!"', time = 0.27 },
		{ name = "Served: it plays dead", time = 0.8 },
	},
	Review = { { name = 'Arrival: "HMM..."', time = 0.7 } },
	Mah = {
		{ name = 'Served: "MAH!"', time = 0.45 },
		{ name = "Served: the secret sniffle", time = 1.5 },
	},
	Posters = { { name = 'Arrival: "HOP HOP!" (both screens open)', time = 0.2 } },
	Hop = {
		{ name = "Served: it ducks", time = 0.3 },
		{ name = 'Served: "HOP!" (popcorn out of both cheeks)', time = 0.75 },
		{ name = "Served: it lands", time = 1.28 },
	},
}
local MAX_WIDTH = 5.2 -- seats are 4 studs apart; a doorway opening is 6
local MAX_PARTS = 80

-- Rotates v like CFrame.Angles(rx, ry, rz) (degrees): Rx * Ry * Rz.
local function rotate(v: { number }, rotation: { number }?): { number }
	if rotation == nil then
		return v
	end
	local rx, ry, rz = math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])
	local x, y, z = v[1], v[2], v[3]
	x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
	y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
	return { x, y, z }
end

-- The box of the whole creature in the rest pose: min and max on each axis.
-- Parts hidden until a gag shows them (its props) are left out.
local function bounds(species: Species): ({ number }, { number })
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	local hidden = CreatureSpec.hiddenParts(species)
	for _, part in species.parts do
		if hidden[part.name] then
			continue
		end
		for _, sx in { -0.5, 0.5 } do
			for _, sy in { -0.5, 0.5 } do
				for _, sz in { -0.5, 0.5 } do
					local corner =
						rotate({ part.size[1] * sx, part.size[2] * sy, part.size[3] * sz }, part.rotation)
					for axis = 1, 3 do
						local value = part.position[axis] + corner[axis]
						low[axis] = math.min(low[axis], value)
						high[axis] = math.max(high[axis], value)
					end
				end
			end
		end
	end
	return low, high
end

local function isInside(point: { number }, part: CreatureSpec.PartSpec, margin: number): boolean
	local local3 = { point[1] - part.position[1], point[2] - part.position[2], point[3] - part.position[3] }
	-- Undo the part's rotation (transpose of Rx * Ry * Rz = Rz' * Ry' * Rx').
	local rotation = part.rotation
	if rotation then
		local rx, ry, rz = -math.rad(rotation[1]), -math.rad(rotation[2]), -math.rad(rotation[3])
		local x, y, z = local3[1], local3[2], local3[3]
		y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
		x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
		local3 = { x, y, z }
	end
	for axis = 1, 3 do
		if math.abs(local3[axis]) > part.size[axis] / 2 + margin then
			return false
		end
	end
	return true
end

type Check = { name: string, ok: boolean, detail: string }

local function check(species: Species): { Check }
	local checks: { Check } = {}
	local function add(name: string, ok: boolean, detail: string)
		table.insert(checks, { name = name, ok = ok, detail = detail })
	end

	local problems = CreatureSpec.validate(species)
	add("sheet rules (CreatureSpec.validate)", #problems == 0, table.concat(problems, "; "))
	if #problems > 0 then
		return checks
	end

	local low, high = CreatureSpec.height(species)
	add("stands on the floor", math.abs(low) < 0.01, string.format("lowest point %.2f", low))
	local range = HEIGHTS[species.rarity] or { 0, 99 }
	local height = high - low
	add(
		`{species.rarity}-sized ({range[1]} to {range[2]} studs)`,
		height >= range[1] and height <= range[2],
		string.format("%.2f studs tall", height)
	)
	local boxLow, boxHigh = bounds(species)
	local width = boxHigh[1] - boxLow[1]
	add(
		`fits a seat and a doorway (at most {MAX_WIDTH} wide)`,
		width <= MAX_WIDTH,
		string.format("%.2f studs wide", width)
	)
	add(`phone-friendly (at most {MAX_PARTS} parts)`, #species.parts <= MAX_PARTS, `{#species.parts} parts`)

	local hips = CreatureSpec.findPart(species, "Hips")
	if hips then
		local seatedBottom = hips.position[2] - hips.size[2] / 2 - species.sitDrop
		local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
		add(
			"sits on the cushion",
			math.abs(seatedBottom - cushion) <= 0.05,
			string.format("seated body bottom %.2f, cushion %.2f", seatedBottom, cushion)
		)
	end

	local badHinges: { string } = {}
	for _, joint in species.joints do
		local child = CreatureSpec.findPart(species, joint.bone)
		local touchesChild = child ~= nil and isInside(joint.pivot, child, 0.35)
		local touchesParent = joint.parent == CreatureSpec.ROOT
		if not touchesParent then
			local parent = CreatureSpec.findPart(species, joint.parent)
			touchesParent = parent ~= nil and isInside(joint.pivot, parent, 0.35)
		end
		if not (touchesChild and touchesParent) then
			table.insert(badHinges, joint.bone)
		end
	end
	add("every hinge sits where its two parts meet", #badHinges == 0, table.concat(badHinges, ", "))

	-- When its paws are full, a spot of its own that is never seen: between
	-- the walrus's slushies (D-090), on the opossum's head (D-094).
	local hand = CreatureSpec.findPart(species, "RightHand")
	add(
		"holds snacks in RightHand, which moves with RightArm or is a hidden spot",
		hand ~= nil and (CreatureSpec.boneOf(species, "RightHand") == "RightArm" or hand.hidden == true),
		""
	)
	return checks
end

local function copyPose(pose: Pose): { [string]: { [string]: number } }
	local out = {}
	for joint, value in pose do
		out[joint] = {
			pitch = value.pitch,
			yaw = value.yaw,
			roll = value.roll,
			x = value.x,
			y = value.y,
			z = value.z,
		}
	end
	return out
end

type PoseOut = {
	name: string,
	seated: boolean,
	joints: { [string]: { [string]: number } },
	hidden: { string }, -- parts not drawn: props its gag hasn't shown (or has hidden)
	dropped: { [string]: CreatureSpec.Drop }?, -- props its gag has let fall on the floor
}

local function namesOf(set: { [string]: boolean }): { string }
	local names: { string } = {}
	for name in set do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

local function poses(species: Species): { PoseOut }
	local body = CreatureSpec.body(species)
	local list: { PoseOut } = {}
	local function base(state: CreaturePose.State, time: number, walk: number): Pose
		return CreaturePose.base(CreaturePose.newPose(), state, time, walk, body)
	end
	local atRest = CreatureSpec.hiddenParts(species)
	local function add(
		name: string,
		seated: boolean,
		pose: Pose,
		hidden: { [string]: boolean }?,
		dropped: { [string]: CreatureSpec.Drop }?
	)
		table.insert(list, {
			name = name,
			seated = seated,
			joints = copyPose(pose),
			hidden = namesOf(hidden or atRest),
			dropped = dropped,
		})
	end

	add("Idle", false, base("Walk", 1.2, 0))
	-- A full stride: sin(time * 2 pi * 1.7) = 1.
	local walk = base("Walk", 0.147, 1)
	CreaturePose.liftFeet(walk, body)
	add("Walk", false, walk)
	add("Seated", true, base("Sit", 3, 0))

	local custom = RenderPoses[species.id]
	if custom then
		for _, entry in custom do
			local pose = base(entry.state, entry.time, 0)
			entry.edit(pose)
			if not entry.seated then
				CreaturePose.liftFeet(pose, body)
			end
			add(entry.name, entry.seated, pose)
		end
	else
		-- A game creature's own gags, straight from CreaturePose.
		local gags = CreatureSpec.gagsOf(species)
		for _, gag in { gags.arrival, gags.served } do
			local action = gag.action
			for _, shot in ACTION_SHOTS[action] or {} do
				local pose =
					CreaturePose.overlay(CreaturePose.newPose(), base("Walk", 1.2, 0), action, shot.time)
				add(
					shot.name,
					false,
					pose,
					CreatureSpec.hiddenAt(species, gag, shot.time),
					CreatureSpec.droppedAt(gag, shot.time)
				)
			end
		end
	end
	return list
end

local outPath = "/tmp/creatures.json"
for _, arg in process.args do
	if arg ~= "--" then
		outPath = arg
		break
	end
end
local exported = {}
local failed = false
for _, entry in SHEETS do
	local species: Species = (require :: any)(entry.path)
	local basePath = entry.base
	if basePath then
		species = CreatureSpec.variant((require :: any)(basePath), species :: any)
	end
	local checks = check(species)
	print(`{species.displayName} ({species.rarity}, {entry.status})`)
	for _, item in checks do
		print(
			`  {if item.ok then "ok  " else "FAIL"} {item.name}{if item.detail ~= ""
				then ": " .. item.detail
				else ""}`
		)
		failed = failed or not item.ok
	end
	table.insert(exported, {
		species = species,
		status = entry.status,
		rootCentreY = CreatureSpec.rootCentreY(species),
		checks = checks,
		poses = if checks[1].ok then poses(species) else {},
	})
end
fs.writeFile(outPath, serde.encode("json", exported, true))
print(`Wrote {outPath}`)
if failed then
	process.exit(1)
end
