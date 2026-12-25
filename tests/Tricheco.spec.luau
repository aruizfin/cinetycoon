--!strict
-- Glu Glu Tricheco, the third Legendary (D-090): its sheet, its gags with
-- their timeline of props (the slushies, the ice cap), the game-ready
-- model's numbers, and the rules it brought to species sheets: parts on the
-- root, hidden parts, cues, props and asset ids that wait for the upload.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Tricheco = require("../src/shared/Creatures/GluGluTricheco")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")
local Stellina = require("../src/shared/Creatures/MuahMuahStellina")

type Species = CreatureSpec.Species
type Vec3 = { number }

local ROOT = CreatureSpec.ROOT

local function near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

-- A deep copy, so a test can break a sheet without touching the real one.
local function copy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value :: any do
		result[key] = copy(item)
	end
	return result :: any
end

-- The sheet with other asset ids: all put in (stand-in numbers), or all 0,
-- as for a model that waits for its upload.
local function withIds(species: Species, ready: boolean): Species
	local changed = copy(species)
	local mesh = changed.mesh
	assert(mesh, "no mesh")
	mesh.meshId = if ready then 101 else 0
	mesh.textureId = if ready then 102 else 0
	for index, prop in CreatureSpec.propsOf(mesh) do
		prop.meshId = if ready then 102 + index else 0
	end
	return changed
end

-- Turns v like CFrame.Angles(rx, ry, rz) (radians): Rx * Ry * Rz.
local function rotate(v: Vec3, rx: number, ry: number, rz: number): Vec3
	local x, y, z = v[1], v[2], v[3]
	x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
	y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
	return { x, y, z }
end

-- Where a point of the rest pose is once `bone` and the bones above it are
-- posed, as the rig's Motor6Ds put it: pivot + offset + turn * (point - pivot).
local function posed(species: Species, pose: CreaturePose.Pose, bone: string, point: Vec3): Vec3
	local at, current = point, bone
	while current ~= ROOT do
		local joint = CreatureSpec.findJoint(species, current)
		assert(joint, current)
		local pivot, turn = joint.pivot, pose[current]
		local from =
			rotate({ at[1] - pivot[1], at[2] - pivot[2], at[3] - pivot[3] }, turn.pitch, turn.yaw, turn.roll)
		at = { pivot[1] + turn.x + from[1], pivot[2] + turn.y + from[2], pivot[3] + turn.z + from[3] }
		current = joint.parent
	end
	return at
end

local function distance(a: Vec3, b: Vec3): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
end

-- The two ends of a bar part (its local Z axis runs along it).
local function ends(part: CreatureSpec.PartSpec): (Vec3, Vec3)
	local turn = part.rotation or { 0, 0, 0 }
	local half = rotate({ 0, 0, part.size[3] / 2 }, math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
	local p = part.position
	return { p[1] - half[1], p[2] - half[2], p[3] - half[3] }, {
		p[1] + half[1],
		p[2] + half[2],
		p[3] + half[3],
	}
end

-- True if `point` is inside `part` (its box, turned), `margin` studs at most outside it.
local function isInside(point: Vec3, part: CreatureSpec.PartSpec, margin: number): boolean
	local x, y, z = point[1] - part.position[1], point[2] - part.position[2], point[3] - part.position[3]
	local rotation = part.rotation
	if rotation then
		-- Undo Rx * Ry * Rz: Rz' * Ry' * Rx', applied right to left.
		local rx, ry, rz = -math.rad(rotation[1]), -math.rad(rotation[2]), -math.rad(rotation[3])
		y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
		x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	end
	return math.abs(x) <= part.size[1] / 2 + margin
		and math.abs(y) <= part.size[2] / 2 + margin
		and math.abs(z) <= part.size[3] / 2 + margin
end

-- The box around some of a sheet's parts, turned as the sheet says: its low
-- and high corner. Box corners, so a little big for a turned cylinder.
local function boxOf(species: Species, names: { [string]: boolean }): (Vec3, Vec3)
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, part in species.parts do
		if not names[part.name] then
			continue
		end
		local turn = part.rotation or { 0, 0, 0 }
		for _, sx in { -0.5, 0.5 } do
			for _, sy in { -0.5, 0.5 } do
				for _, sz in { -0.5, 0.5 } do
					local corner = rotate(
						{ part.size[1] * sx, part.size[2] * sy, part.size[3] * sz },
						math.rad(turn[1]),
						math.rad(turn[2]),
						math.rad(turn[3])
					)
					for axis = 1, 3 do
						low[axis] = math.min(low[axis], part.position[axis] + corner[axis])
						high[axis] = math.max(high[axis], part.position[axis] + corner[axis])
					end
				end
			end
		end
	end
	return low, high
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect
	local species: Species = Tricheco
	local gags = CreatureSpec.gagsOf(species)
	local mesh = species.mesh
	assert(mesh, "the walrus has no mesh")
	local props: { [string]: CreatureSpec.MeshProp } = {}
	for _, prop in CreatureSpec.propsOf(mesh) do
		props[prop.name] = prop
	end

	-- Every problem of a sheet after `edit` broke a copy of it, in one text.
	local function problemsWith(edit: (Species) -> ()): string
		local broken = copy(species)
		edit(broken)
		return table.concat(CreatureSpec.validate(broken), "\n")
	end
	local function expectProblem(wanted: string, edit: (Species) -> ())
		local problems = problemsWith(edit)
		if string.find(problems, wanted, 1, true) == nil then
			error(`no "{wanted}" in: {problems}`)
		end
	end
	local function servedCues(sheet: Species): { CreatureSpec.Cue }
		return CreatureSpec.cuesOf(CreatureSpec.gagsOf(sheet).served)
	end

	describe("Glu Glu Tricheco sheet (D-090)", function()
		it("passes every rule, with its asset ids in or (all 0) before an upload", function()
			for _, sheet in { species, withIds(species, false), withIds(species, true) } do
				local problems = CreatureSpec.validate(sheet)
				if #problems > 0 then
					error(table.concat(problems, "\n"))
				end
			end
		end)

		it("is a Legendary with its own id and name", function()
			expect(species.id).toBe("GluGluTricheco")
			expect(species.displayName).toBe("Glu Glu Tricheco")
			expect(species.rarity).toBe("Legendary")
		end)

		it("stands on the floor, Legendary-sized, no wider than a seat and doorway allow", function()
			local low, high = CreatureSpec.height(species)
			expect(near(low, 0, 0.01)).toBe(true)
			expect(high - low >= 6.5 and high - low <= 8.5).toBe(true)
			local all: { [string]: boolean } = {}
			for _, part in species.parts do
				all[part.name] = true
			end
			local left, right = boxOf(species, all)
			expect(right[1] - left[1] <= 5.2).toBe(true)
		end)

		it("keeps the part count phone-friendly", function()
			expect(#species.parts <= 80).toBe(true)
		end)

		it("sits on its rump on the cushion, stand-in and model alike", function()
			local hips = CreatureSpec.findPart(species, "Hips")
			assert(hips, "no Hips")
			local bottom = hips.position[2] - hips.size[2] / 2 - species.sitDrop
			local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
			expect(near(bottom, cushion, 0.01)).toBe(true)
			-- The model's rump is its bottom, 0 in model space.
			expect(near(CreatureSpec.rootCentreY(species) - mesh.seatHeight - species.sitDrop, 0, 0.01)).toBe(
				true
			)
		end)

		it("puts every hinge where its two parts meet", function()
			for _, joint in species.joints do
				local child = CreatureSpec.findPart(species, joint.bone)
				assert(child, joint.bone)
				local touchesParent = joint.parent == ROOT
				if not touchesParent then
					local parent = CreatureSpec.findPart(species, joint.parent)
					assert(parent, joint.parent)
					touchesParent = isInside(joint.pivot, parent, 0.35)
				end
				if not (isInside(joint.pivot, child, 0.35) and touchesParent) then
					error(`{joint.bone} hinge is not where it meets {joint.parent}`)
				end
			end
		end)

		it("keeps exactly the bones of its game-ready model v01", function()
			-- Tricheco_specs_v01.json: the mesh's skin is bound to these pivots.
			local expected: { [string]: { any } } = {
				Hips = { ROOT, { 0, 1.6, 0.3 } },
				Spine = { "Hips", { 0, 3.0, 0.3 } },
				Neck = { "Spine", { 0, 4.7, -0.1 } },
				Head = { "Neck", { 0, 5.4, -0.45 } },
				Mouth = { "Head", { 0, 4.8, -1.6 } },
				LeftArm = { "Spine", { -1.72, 3.9, -0.25 } },
				RightArm = { "Spine", { 1.72, 3.9, -0.25 } },
				LeftLeg = { "Hips", { -1.4, 0.3, -0.5 } },
				RightLeg = { "Hips", { 1.4, 0.3, -0.5 } },
				Tail = { "Hips", { 0, 0.6, 1.8 } },
			}
			for bone, want in expected do
				local joint = CreatureSpec.findJoint(species, bone)
				assert(joint, `no {bone} joint`)
				expect(joint.parent).toBe(want[1])
				expect(joint.pivot).toEqual(want[2])
			end
			expect(#species.joints).toBe(10)
			expect(#CreatureSpec.meshBones(species)).toBe(11) -- the Root on top
		end)

		it("holds its snacks between its slushies: its paddles are full", function()
			-- GuestNpcs (attachSnacks) hangs a snack's middle 0.3 under a hand and
			-- 0.45 in front of it. How far each snack reaches from its middle, as
			-- built there: half its width, up and down.
			local snacks: { { name: string, side: number, up: number, down: number } } = {
				{ name = "Popcorn", side = 0.425, up = 0.925, down = 0.5 },
				{ name = "Soda", side = 0.34, up = 1.025, down = 0.5 },
				{ name = "HotDog", side = 0.225, up = 0.365, down = 0.16 },
				{ name = "Nachos", side = 0.475, up = 0.43, down = 0.07 },
				{ name = "Wings", side = 0.435, up = 0.73, down = 0.275 },
			}
			-- The model's rims are the closest its cups come: 0.505 from the middle.
			local RIM, BELLY = 0.505, -1.6
			local function middleOf(name: string): Vec3
				local hand = CreatureSpec.findPart(species, name)
				assert(hand, `no {name}`)
				-- Still, like the cups, whatever its paddles do; and never seen.
				expect(hand.attachTo).toBe(ROOT)
				expect(hand.hidden).toBe(true)
				return { hand.position[1], hand.position[2] - 0.3, hand.position[3] - 0.45 }
			end
			local first = middleOf("RightHand")
			-- The second stands on its hand's Palm (attachSnacks), just off the floor.
			expect(middleOf("LeftHand")[1]).toBe(0)
			local stand: Vec3? = nil
			for _, point in mesh.points do
				if point.name == "Palm" then
					expect(point.part).toBe("LeftHand")
					stand = point.position
				end
			end
			assert(stand, "no Palm")
			expect(stand[2] > 0 and stand[2] < 0.1).toBe(true)
			local strawBend = 3.45 -- under it the straws are 1 stud from the middle, in their cups
			for _, snack in snacks do
				for _, spot in { first, stand } do
					expect(math.abs(spot[1]) + snack.side < RIM).toBe(true)
					expect(spot[3] + snack.side < BELLY).toBe(true) -- in front of its belly
				end
				expect(first[2] + snack.up < strawBend).toBe(true)
				-- Any second item fits under any first one.
				for _, other in snacks do
					expect(stand[2] + other.down + other.up < first[2] - snack.down).toBe(true)
				end
			end
		end)

		it("stands its slushies and straw bottoms on the root; the straw tops go with its head", function()
			for _, name in { "CupsFull", "CupsFullLeft", "CupsEmpty", "LeftStraw", "RightStrawStripe" } do
				assert(CreatureSpec.findPart(species, name), name)
				expect(CreatureSpec.boneOf(species, name)).toBeNil() -- no bone moves it
			end
			for _, name in { "LeftStrawTop", "RightStrawTopStripe", "Freeze", "FreezeTeeth" } do
				expect(CreatureSpec.boneOf(species, name)).toBe("Head")
			end
		end)

		it("keeps its straws in its cups while it stands, waddles and sits", function()
			-- The model bends its straws between its mouth (Head) and the cups
			-- (Root): the less the mouth moves, the less they stretch. The
			-- stand-in's halves overlap at the bend, so they still touch.
			local body = CreatureSpec.body(species)
			local pose = CreaturePose.newPose()
			local mouthMoves, gap = 0, 0
			for _, side in { "Left", "Right" } do
				local top = CreatureSpec.findPart(species, `{side}StrawTopStripe`)
				local bottom = CreatureSpec.findPart(species, `{side}Straw`)
				assert(top and bottom, "no straw")
				local topStart, topEnd = ends(top)
				local bottomStart, bottomEnd = ends(bottom)
				for _, state in { "Idle", "Walk", "Sit" } do
					for step = 0, 1200 do
						local time = step / 20
						CreaturePose.base(pose, state :: CreaturePose.State, time, 1, body)
						local mouth = posed(species, pose, "Head", topStart)
						mouthMoves = math.max(mouthMoves, distance(mouth, topStart))
						-- The closest the two halves come, sampled along both.
						local a, b = mouth, posed(species, pose, "Head", topEnd)
						local closest = math.huge
						for i = 0, 10 do
							for j = 0, 10 do
								local p, q = {}, {}
								for axis = 1, 3 do
									p[axis] = a[axis] + (b[axis] - a[axis]) * i / 10
									q[axis] = bottomStart[axis]
										+ (bottomEnd[axis] - bottomStart[axis]) * j / 10
								end
								closest = math.min(closest, distance(p, q))
							end
						end
						gap = math.max(gap, closest)
					end
				end
			end
			if mouthMoves > 0.75 then
				error(`the mouth moves {mouthMoves} studs from the straws' cups`)
			end
			if gap > 0.4 then
				error(`the stand-in's straws open {gap} studs at the bend`)
			end
		end)

		it("has the effect points the client uses, and one over each slushie", function()
			local byName: { [string]: string } = {}
			for _, point in species.points do
				byName[point.name] = point.part
			end
			expect(byName.BeakTip).toBe("Mouth")
			expect(byName.AboveHead).toBe("Head")
			expect(byName.ChestFx).toBe("Spine")
			expect(byName.SlushL).toBe(ROOT)
			expect(byName.SlushR).toBe(ROOT)
		end)

		it("puts the stand-in's points where the model has them", function()
			for _, point in species.points do
				local found: Vec3? = nil
				for _, other in mesh.points do
					if other.name == point.name then
						found = other.position
					end
				end
				assert(found, `the model has no {point.name}`)
				local part = CreatureSpec.findPart(species, point.part)
				local from = if part then part.position else { 0, CreatureSpec.rootCentreY(species), 0 }
				local at = { from[1] + point.offset[1], from[2] + point.offset[2], from[3] + point.offset[3] }
				if distance(at, found) > 0.02 then
					error(`{point.name}: {table.concat(at, ", ")} on the stand-in`)
				end
			end
		end)

		it("has four sounds of its own: teeth, slurp, gulp and ice", function()
			local ids = CreatureSpec.soundIds(species)
			expect(#ids).toBe(4)
			for _, id in ids do
				expect(string.match(id, "^rbxassetid://%d+$") ~= nil).toBe(true)
			end
			expect(ids[1]).toBe(species.sounds.arrival)
			expect(ids[2]).toBe(species.sounds.snap)
		end)
	end)

	describe("BRRR! and GLU GLU! (D-090)", function()
		it("shivers in under a flurry of snow, and is served a BRAIN FREEZE", function()
			expect(gags.arrival.action).toBe("Brrr")
			expect(gags.arrival.text).toBe("BRRR!")
			expect(gags.arrival.effect).toBe("snow")
			expect(gags.served.action).toBe("BrainFreeze")
			expect(gags.served.text).toBe("GLU GLU!")
			expect(gags.served.point).toBe("BeakTip")
		end)

		it("stays at the counter for the whole freeze, turned to you, then takes its snacks", function()
			-- GuestNpcs (starMoment) holds it there for as long as its gag lasts
			-- and turns it to the owner if they are close (Gag.atYou, D-087).
			expect(gags.served.atYou).toBe(true)
			expect(CreaturePose.actionSeconds(gags.served.action)).toBe(CreaturePose.FREEZE_SECONDS)
			expect(gags.arrival.atYou).toBeNil()
		end)

		it("cues its props when the pose does: gulp, paddles landing, thaw, paddles back", function()
			local gulp = CreaturePose.FREEZE_GULP_TIME
			local frozen = gulp + CreaturePose.FREEZE_UP
			local thaw = CreaturePose.FREEZE_THAW_TIME
			local back = thaw + CreaturePose.FREEZE_DOWN
			local times: { number } = {}
			for _, cue in servedCues(species) do
				if #times == 0 or times[#times] ~= cue.at then
					table.insert(times, cue.at)
				end
				expect(cue.at < CreaturePose.actionSeconds("BrainFreeze")).toBe(true)
			end
			expect(#times).toBe(5)
			for index, wanted in { 0, gulp, frozen, thaw, back } do
				expect(near(times[index], wanted, 1e-9)).toBe(true)
			end
		end)

		-- What of its props shows `time` seconds into GLU GLU!.
		local function showing(time: number): string
			local hidden = CreatureSpec.hiddenAt(species, gags.served, time)
			local names: { string } = {}
			for _, name in { "CupsFull", "CupsEmpty", "Freeze" } do
				if not hidden[name] then
					table.insert(names, name)
				end
				-- Whatever is welded to a prop shows and hides with it.
				for _, part in CreatureSpec.propParts(species, name) do
					expect(hidden[part] == true).toBe(hidden[name] == true)
				end
			end
			return table.concat(names, " ")
		end

		it("swaps the full cups for crumpled ones, then freezes, thaws and fills them again", function()
			expect(showing(-1)).toBe("CupsFull") -- at rest
			expect(showing(0)).toBe("CupsFull")
			expect(showing(0.89)).toBe("CupsFull") -- slurping
			expect(showing(0.9)).toBe("CupsEmpty") -- GLU GLU!
			expect(showing(1.3)).toBe("CupsEmpty Freeze") -- BRAIN FREEZE
			expect(showing(2.19)).toBe("CupsEmpty Freeze")
			expect(showing(2.3)).toBe("CupsEmpty") -- thawed
			expect(showing(2.6)).toBe("CupsFull") -- for the next customer
			expect(showing(CreaturePose.FREEZE_SECONDS)).toBe("CupsFull")
		end)

		it("hides only its props: body, straws, paddles and flippers never go", function()
			local changed: { [string]: boolean } = {}
			for _, name in CreatureSpec.cueParts(species, gags.served) do
				expect(changed[name]).toBeNil() -- once each
				changed[name] = true
			end
			for _, part in species.parts do
				local isProp = string.sub(part.name, 1, 4) == "Cups"
					or string.sub(part.name, 1, 6) == "Freeze"
				expect(changed[part.name] == true).toBe(isProp)
			end
			expect(#CreatureSpec.cueParts(species, gags.arrival)).toBe(0)
		end)

		it("slurps blue up its left straw and cherry up its right", function()
			local slurps: { [string]: string } = {}
			for _, cue in servedCues(species) do
				if cue.effect == "slurp" then
					slurps[cue.point :: string] = cue.color :: string
				end
			end
			local left = CreatureSpec.findPart(species, "CupsFullLeft")
			local right = CreatureSpec.findPart(species, "CupsFull")
			assert(left and right, "no cups")
			expect(slurps.SlushL).toBe(left.color)
			expect(slurps.SlushR).toBe(right.color)
			expect(left.position[1] < 0 and right.position[1] > 0).toBe(true)
		end)

		it("cuts its long sounds short on time: the slurp by the gulp, the ice by the thaw", function()
			local ends: { [string]: number } = {}
			for _, cue in servedCues(species) do
				if cue.sound then
					assert(cue.play, `the sound at {cue.at} has no play`)
					ends[cue.effect :: string] = cue.at + cue.play
				end
			end
			local gulp, thaw = CreaturePose.FREEZE_GULP_TIME, CreaturePose.FREEZE_THAW_TIME
			expect(ends.slurp <= gulp and ends.slurp > gulp - 0.3).toBe(true)
			expect(ends.snow <= thaw and ends.snow > thaw - 0.3).toBe(true)
			-- And the client passes it on (SoundBank fades it out over 0.3 s).
			local client = fs.readFile("src/client/Controllers/CreatureController.luau")
			expect(string.find(client, "playSound(rig, sound, nil, cue.play)", 1, true) ~= nil).toBe(true)
			expect(string.find(client, "stopAfter = stopAfter", 1, true) ~= nil).toBe(true)
		end)
	end)

	describe("the walrus's game-ready model (D-090)", function()
		it("uses the four meshes and the one texture its import uploaded (2026-12-25)", function()
			expect(mesh.meshId).toBe(104020555044309)
			expect(mesh.textureId).toBe(97850532180991)
			expect(props.CupsFull.meshId).toBe(128211887790976)
			expect(props.CupsEmpty.meshId).toBe(93800163449076)
			expect(props.Freeze.meshId).toBe(131997259680296)
			expect(#CreatureSpec.propsOf(mesh)).toBe(3)
			expect(CreatureSpec.meshReady(mesh)).toBe(true)
		end)

		it("shows its stand-in with every id 0 (a model not uploaded yet), its model with them in", function()
			local waiting, ready = withIds(species, false), withIds(species, true)
			local waitingMesh, readyMesh = waiting.mesh, ready.mesh
			assert(waitingMesh and readyMesh)
			expect(CreatureSpec.meshReady(waitingMesh)).toBe(false)
			expect(CreatureSpec.meshReady(readyMesh)).toBe(true)
			expect(#CreatureSpec.textureIds({ waiting })).toBe(0) -- nothing to fetch
			expect(CreatureSpec.textureIds({ ready })).toEqual({ 102 })
			local _, high = CreatureSpec.height(species)
			expect(CreatureSpec.top(waiting)).toBe(high)
			expect(near(CreatureSpec.top(ready), 6.88, 1e-9)).toBe(true)
			-- The server asks Roblox for no mesh while it waits.
			expect(CreatureSpec.shownMesh(waiting)).toBeNil()
			expect(CreatureSpec.shownMesh(ready)).toBe(readyMesh)
			local build = fs.readFile("src/shared/Creatures/init.luau")
			expect(string.find(build, "if not CreatureSpec.meshReady(mesh) then", 1, true) ~= nil).toBe(true)
			expect(string.find(build, "local mesh = CreatureSpec.shownMesh(species)", 1, true) ~= nil).toBe(
				true
			)
		end)

		it("passes over a new model until it is uploaded: the one behind it shows (D-088's chain)", function()
			local waiting, ready = withIds(species, false), withIds(species, true)
			local newer, older = waiting.mesh, ready.mesh
			assert(newer and older)
			newer.version, older.version = "v02", "v01"
			newer.fallback = older
			expect(table.concat(CreatureSpec.validate(waiting), " | ")).toBe("")
			expect(CreatureSpec.shownMesh(waiting)).toBe(older)
			expect(CreatureSpec.textureIds({ waiting })).toEqual({ 102 })
			-- A model behind it needs every prop its cues show or hide.
			local props2 = CreatureSpec.propsOf(older)
			table.remove(props2, 3) -- the ice cap
			local problems = table.concat(CreatureSpec.validate(waiting), " | ")
			expect(
				string.find(problems, "mesh fallback v01: no prop Freeze, which the shown model has", 1, true)
					~= nil
			).toBe(true)
		end)

		it("is refused half uploaded: one id still 0, or not a whole number", function()
			expectProblem("must be asset ids (or all 0", function(s)
				local ready = withIds(s, true).mesh
				assert(ready)
				CreatureSpec.propsOf(ready)[2].meshId = 0
				s.mesh = ready
			end)
			expectProblem("must be asset ids (or all 0", function(s)
				local waiting = withIds(s, false).mesh
				assert(waiting)
				waiting.textureId = 12345
				s.mesh = waiting
			end)
			expectProblem("must be asset ids (or all 0", function(s)
				local ready = withIds(s, true).mesh
				assert(ready)
				ready.meshId = 101.5
				s.mesh = ready
			end)
		end)

		it("stands on the floor, about as big as its stand-in, with every bone in its box", function()
			expect(near(mesh.center[2] - mesh.size[2] / 2, 0, 0.001)).toBe(true)
			expect(mesh.size[2] >= 6.5 and mesh.size[2] <= 8.5 and mesh.size[1] <= 5.2).toBe(true)
			local low, high = CreatureSpec.height(species)
			expect(near(mesh.size[2], high - low, 0.1)).toBe(true)
			for _, bone in CreatureSpec.meshBones(species) do
				for axis = 1, 3 do
					expect(math.abs(bone.position[axis] - mesh.center[axis]) <= mesh.size[axis] / 2).toBe(
						true
					)
				end
			end
		end)

		it("turns its bones like the Pellicano's import, from the same exporter", function()
			local other = (Pellicano :: Species).mesh
			assert(other, "the Pellicano has no mesh")
			expect(mesh.boneTurn).toBe(other.boneTurn)
		end)

		it("has its cups on the floor on the root, and its ice cap over its eyes on its head", function()
			for _, name in { "CupsFull", "CupsEmpty" } do
				local cups = props[name]
				expect(cups.part).toBe(ROOT)
				expect(near(cups.center[2] - cups.size[2] / 2, 0, 0.001)).toBe(true)
			end
			expect(props.CupsFull.size).toEqual(props.CupsEmpty.size) -- they swap in place
			expect(props.CupsFull.center).toEqual(props.CupsEmpty.center)
			local freeze = props.Freeze
			expect(freeze.part).toBe("Head")
			local eye = CreatureSpec.findPart(species, "LeftEye")
			assert(eye, "no LeftEye")
			for axis = 1, 3 do
				expect(math.abs(eye.position[axis] - freeze.center[axis]) < freeze.size[axis] / 2).toBe(true)
			end
			expect(props.CupsFull.hidden).toBeNil()
			expect(props.CupsEmpty.hidden).toBe(true)
			expect(freeze.hidden).toBe(true)
		end)

		it("builds the stand-in's props about where the model's are", function()
			for name, prop in props do
				local names: { [string]: boolean } = {}
				for _, part in CreatureSpec.propParts(species, name) do
					names[part] = true
				end
				local low, high = boxOf(species, names)
				for axis = 1, 3 do
					local wantLow = prop.center[axis] - prop.size[axis] / 2
					local wantHigh = prop.center[axis] + prop.size[axis] / 2
					if math.abs(low[axis] - wantLow) > 0.45 or math.abs(high[axis] - wantHigh) > 0.45 then
						error(
							`{name} axis {axis}: stand-in {low[axis]} to {high[axis]}, model {wantLow} to {wantHigh}`
						)
					end
				end
			end
		end)

		it("lands its paddles on the sides of the ice cap", function()
			-- The paddle tips at the freeze (tests/CreaturePose.spec.luau): the
			-- cap's sides are half its width from the middle.
			local freeze = props.Freeze
			expect(near(freeze.size[1] / 2, 1.259, 0.15)).toBe(true)
			expect(math.abs(6.464 - freeze.center[2]) < freeze.size[2] / 2).toBe(true)
			expect(math.abs(-0.685 - freeze.center[3]) < freeze.size[3] / 2).toBe(true)
		end)
	end)

	describe("validate: hidden parts, parts on the root, cues and props (D-090)", function()
		it("lets decorations and points sit on the root, and still refuses a bad name", function()
			expectProblem("attachTo Floor is not a part", function(s)
				local cup = CreatureSpec.findPart(s, "CupsFull")
				assert(cup)
				cup.attachTo = "Floor"
			end)
			expectProblem("point SlushL: part Floor does not exist", function(s)
				for _, point in s.points do
					if point.name == "SlushL" then
						point.part = "Floor"
					end
				end
			end)
		end)

		it("never hides a bone, the nametag's Head among them", function()
			for _, bone in { "Spine", "Head" } do
				expectProblem(`{bone}: a bone cannot be hidden`, function(s)
					local part = CreatureSpec.findPart(s, bone)
					assert(part)
					part.hidden = true
				end)
			end
		end)

		it("hides what is welded to a hidden part, and leaves it out of the height", function()
			local hidden = CreatureSpec.hiddenParts(species)
			expect(hidden.Freeze).toBe(true)
			expect(hidden.FreezeCrystal1).toBe(true) -- welded to it
			expect(hidden.CupsEmptyLeftFrost).toBe(true) -- two welds away
			expect(hidden.CupsFull).toBeNil()
			expect(hidden.Head).toBeNil()
			-- The crystals are over its head, but not at rest.
			local crystal = CreatureSpec.findPart(species, "FreezeCrystal2")
			assert(crystal, "no crystal")
			local _, crystalTop = CreatureSpec.verticalExtent(crystal)
			local _, high = CreatureSpec.height(species)
			expect(crystalTop > high).toBe(true)
			-- A sheet with no hidden parts has none.
			expect(next(CreatureSpec.hiddenParts(Pellicano :: Species))).toBeNil()
			expect(next(CreatureSpec.hiddenParts(Stellina :: Species))).toBeNil()
		end)

		it("propParts: the part and everything welded to it, and nothing for an unknown name", function()
			local cap = CreatureSpec.propParts(species, "Freeze")
			expect(table.find(cap, "Freeze") ~= nil and table.find(cap, "FreezeTeeth") ~= nil).toBe(true)
			expect(table.find(cap, "Head")).toBeNil()
			expect(table.find(CreatureSpec.propParts(species, "CupsFull"), "CupsFullLeftFlake") ~= nil).toBe(
				true
			)
			expect(#CreatureSpec.propParts(species, "Hat")).toBe(0)
		end)

		it("cues: in time order, with parts, points, effects, colours and sounds that exist", function()
			expectProblem(
				"gags.served.cues[2]: at must be 0 or more, and cues must be in time order",
				function(s)
					servedCues(s)[1].at = 1
				end
			)
			expectProblem("gags.served.cues[1]: at must be 0 or more", function(s)
				servedCues(s)[1].at = -1
			end)
			expectProblem("Hat is not a part of the sheet", function(s)
				servedCues(s)[1].show = { "Hat" }
			end)
			expectProblem("Head is a bone or a part other code holds on to", function(s)
				servedCues(s)[1].hide = { "Head" }
			end)
			expectProblem("LeftHand is a bone or a part other code holds on to", function(s)
				servedCues(s)[1].hide = { "LeftHand" }
			end)
			expectProblem('unknown effect "confetti"', function(s)
				servedCues(s)[1].effect = "confetti"
			end)
			expectProblem("point Nowhere is not one of the sheet's points", function(s)
				servedCues(s)[1].point = "Nowhere"
			end)
			expectProblem('color "blue" is not a 6-digit hex colour', function(s)
				servedCues(s)[1].color = "blue"
			end)
			expectProblem('sound "slurp.ogg" is not', function(s)
				servedCues(s)[1].sound = "slurp.ogg"
			end)
			expectProblem("play is the seconds of its sound to play: above 0, with a sound", function(s)
				servedCues(s)[1].play = 0
			end)
			expectProblem("gags.served.cues[2]: play is the seconds of its sound to play", function(s)
				servedCues(s)[2].play = 1 -- it has no sound
			end)
			expect(problemsWith(function(s)
				servedCues(s)[1].sound = "" -- none yet
				servedCues(s)[2].sound = "rbxassetid://123" -- all of it
			end)).toBe("")
		end)

		it("props: one name each, not a bone's, the body's or the root's, on a part that stays", function()
			local function prop(s: Species, index: number): CreatureSpec.MeshProp
				local m = s.mesh
				assert(m)
				return CreatureSpec.propsOf(m)[index]
			end
			expectProblem("mesh prop CupsFull: two props have this name", function(s)
				prop(s, 2).name = "CupsFull"
			end)
			for _, name in { "Head", "LeftHand", "Body", ROOT } do
				expectProblem(`mesh prop {name}: another part of the model has this name`, function(s)
					prop(s, 1).name = name
				end)
			end
			expectProblem("mesh prop CupsFull: size must be above 0", function(s)
				prop(s, 1).size = { 1, 0, 1 }
			end)
			expectProblem("mesh prop CupsFull: size and center need 3 numbers", function(s)
				prop(s, 1).center = { 1, 2 }
			end)
			expectProblem("mesh prop Freeze: Muzzle is not a bone part, a kept part or the root", function(s)
				prop(s, 3).part = "Muzzle"
			end)
			expectProblem("mesh prop Freeze: hidden at rest on one model and not on the other", function(s)
				prop(s, 3).hidden = nil
			end)
		end)

		it("wants every cue's props and points on the game-ready model too", function()
			expectProblem("mesh: no prop Freeze for a cue", function(s)
				local m = s.mesh
				assert(m)
				table.remove(CreatureSpec.propsOf(m), 3)
			end)
			expectProblem("mesh: no point SlushR for a cue", function(s)
				local m = s.mesh
				assert(m)
				for index, point in m.points do
					if point.name == "SlushR" then
						table.remove(m.points, index)
						break
					end
				end
			end)
			expectProblem("mesh point SlushL: Muzzle is not a bone part or a kept part", function(s)
				local m = s.mesh
				assert(m)
				for _, point in m.points do
					if point.name == "SlushL" then
						point.part = "Muzzle"
					end
				end
			end)
		end)

		it("keeps every sound of a sheet loaded, its cues' too, once each", function()
			local loud = copy(species)
			loud.sounds.arrival = "rbxassetid://1"
			loud.sounds.snap = "rbxassetid://2"
			local cues = servedCues(loud)
			for _, cue in cues do
				cue.sound = nil
			end
			cues[1].sound = "rbxassetid://3"
			cues[2].sound = "rbxassetid://2" -- the same one again
			cues[3].sound = ""
			expect(CreatureSpec.soundIds(loud)).toEqual({
				"rbxassetid://1",
				"rbxassetid://2",
				"rbxassetid://3",
			})
			-- And the sheets that were here before keep theirs.
			expect(CreatureSpec.soundIds(Stellina :: Species)).toEqual({
				Stellina.sounds.arrival,
				Stellina.sounds.snap,
			})
		end)

		it("gives a sheet with no cues none, and a model with no props none", function()
			local plain = CreatureSpec.gagsOf(Pellicano :: Species)
			expect(#CreatureSpec.cuesOf(plain.served)).toBe(0)
			expect(#CreatureSpec.cueParts(Pellicano :: Species, plain.served)).toBe(0)
			local other = (Pellicano :: Species).mesh
			assert(other)
			expect(#CreatureSpec.propsOf(other)).toBe(0)
			expect(CreatureSpec.meshReady(other)).toBe(true)
		end)
	end)

	describe("in the game", function()
		local build = fs.readFile("src/shared/Creatures/init.luau")
		local client = fs.readFile("src/client/Controllers/CreatureController.luau")

		it("comes third, after the Pellicano and Stellina, and has no Mythic", function()
			expect(
				string.find(
					build,
					'Legendary = { "CiakCiakPellicano", "MuahMuahStellina", "GluGluTricheco" }',
					1,
					true
				) ~= nil
			).toBe(true)
			expect(string.find(build, 'Mythic = { "GoldenPellicano", "DiamondStellina" }', 1, true) ~= nil).toBe(
				true
			)
		end)

		it("leaves the Legendary chance at 1 in 400 (the rarity roll comes before the species)", function()
			-- tests/SpeciesPick.spec.luau rolls both ways with the same dice.
			local config = fs.readFile("src/shared/Config.luau")
			local tiers = string.match(config, "local RarityTiers: { RarityTier } = (%b{})")
			assert(tiers, "no RarityTiers")
			local total, legendary = 0, 0
			for id, weight in string.gmatch(tiers, 'id = "(%w+)".-weight = ([%d%.]+)') do
				total += tonumber(weight) :: number
				if id == "Legendary" then
					legendary = tonumber(weight) :: number
				end
			end
			expect(near(total / legendary, 400, 0.5)).toBe(true)
		end)

		it("shows and hides its props on the client, from the sheet's timeline", function()
			expect(string.find(client, "CreatureSpec.hiddenAt(rig.species, gag, time)", 1, true) ~= nil).toBe(
				true
			)
			-- GuestFadeController fades guests with LocalTransparencyModifier, so
			-- the props use Transparency and the two never fight.
			expect(string.find(client, "part.Transparency = if hidden[name] then 1 else 0", 1, true) ~= nil).toBe(
				true
			)
			expect(string.find(client, "part.LocalTransparencyModifier", 1, true)).toBeNil()
		end)

		it("draws every burst a sheet can ask for", function()
			local effects = fs.readFile("src/client/Controllers/CreatureFx.luau")
			for _, effect in CreatureSpec.EFFECTS do
				if not string.find(effects, `effect == "{effect}"`, 1, true) then
					error(`CreatureFx.play has no "{effect}"`)
				end
			end
			expect(string.find(client, "CreatureFx.play(rig, cue.effect", 1, true) ~= nil).toBe(true)
			expect(string.find(client, "CreatureFx.play(rig, gag.effect", 1, true) ~= nil).toBe(true)
		end)
	end)
end
