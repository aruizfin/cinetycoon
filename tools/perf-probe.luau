--!strict
-- perf-probe: how smoothly the game runs while it plays in Studio
-- (docs/15-PERFORMANCE.md). It only reads numbers and disconnects everything
-- it connects: it changes nothing in the game.
--
-- How to run it, with the game playing in Studio (Play):
--   * Studio's command bar: paste this file, once with the command bar set
--     to Client and once set to Server.
--   * Studio MCP: execute_luau with this file, datamodel_type "Client", then
--     "Server".
-- Keep Studio's window in front while the client part runs: in the
-- background Studio draws only 15 frames a second, and the numbers say so.
--
-- Client: frame rate and frame times, render time, physics, triangles, and
-- how much of the script time is ours (ScriptProfilerService).
-- Server: heartbeat rate and time, physics, our script time, guests drawn.
-- Script times are milliseconds per frame, averaged over the run.

local SECONDS = 10
local PROFILER_HZ = 1000
local TOP = 8

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats") :: any
local Profiler = game:GetService("ScriptProfilerService") :: any

local isClient = RunService:IsClient()
local player = Players.LocalPlayer

-- A Stats number, or 0 where this context may not read it.
local function stat(name: string): number
	local ok, value = pcall(function()
		return Stats[name]
	end)
	return if ok and type(value) == "number" then value else 0
end

local lines: { string } = {}
local function say(text: string)
	table.insert(lines, text)
end

local function percentile(sorted: { number }, p: number): number
	if #sorted == 0 then
		return 0
	end
	return sorted[math.clamp(math.ceil(#sorted * p), 1, #sorted)]
end

local function describe(name: string, values: { number }): string
	local sorted = table.clone(values)
	table.sort(sorted)
	local sum = 0
	for _, value in sorted do
		sum += value
	end
	local average = if #sorted > 0 then sum / #sorted else 0
	return string.format(
		"%s: avg %.2f, p50 %.2f, p95 %.2f, p99 %.2f, max %.2f",
		name,
		average,
		percentile(sorted, 0.5),
		percentile(sorted, 0.95),
		percentile(sorted, 0.99),
		percentile(sorted, 1)
	)
end

-- Our code: the scripts Rojo syncs (src/shared, src/client, src/server).
local function isOurs(source: string): boolean
	return string.find(source, "ReplicatedStorage.Shared", 1, true) ~= nil
		or string.find(source, "ReplicatedStorage.Client", 1, true) ~= nil
		or string.find(source, "ServerScriptService.Server", 1, true) ~= nil
end

-- Profiler data (ScriptProfilerService:DeserializeJSON, durations in seconds)
-- to the seconds spent in our functions and in everyone else's (Roblox's own
-- scripts, Studio plugins), each function counted without what it called,
-- plus our busiest functions with what they called. Each node of the call
-- tree has its own time (Duration), its time with its calls (TotalDuration)
-- and its calls (Children = { [functionId] = nodeId }); a category (Heartbeat,
-- delayedThreads, ...) points at the node its calls start from.
type Split = { ours: number?, others: number?, top: { string } } -- nil: the call tree was not readable
local function split(data: any): Split?
	local functions = data and data.Functions
	local nodes = data and data.Nodes
	local categories = data and data.Categories
	if type(functions) ~= "table" or type(nodes) ~= "table" or type(categories) ~= "table" then
		return nil
	end
	local ours, others = 0, 0
	local sawCalls = false
	local visited: { [number]: boolean } = {}
	local function walk(nodeId: number, functionId: number?)
		local node = nodes[nodeId]
		if type(node) ~= "table" or visited[nodeId] then
			return
		end
		visited[nodeId] = true
		local children = if type(node.Children) == "table" then node.Children else {}
		local childTime = 0
		for childFunction, childNode in children do
			sawCalls = true
			local child = nodes[childNode]
			if type(child) == "table" then
				childTime += child.TotalDuration or 0
			end
			walk(childNode, childFunction)
		end
		local own = if type(node.Duration) == "number"
			then node.Duration
			else (node.TotalDuration or 0) - childTime
		local fn = if functionId then functions[functionId] else nil
		local source = if type(fn) == "table" then tostring(fn.Source) else ""
		if isOurs(source) then
			ours += math.max(own, 0)
		else
			others += math.max(own, 0)
		end
	end
	for _, category in categories do
		if type(category) == "table" and type(category.NodeId) == "number" then
			walk(category.NodeId, nil)
		end
	end
	local result: Split = {
		ours = if sawCalls then ours else nil,
		others = if sawCalls then others else nil,
		top = {},
	}
	local mine = {}
	for _, fn in functions do
		if type(fn) == "table" and isOurs(tostring(fn.Source)) then
			table.insert(mine, fn)
		end
	end
	table.sort(mine, function(a: any, b: any): boolean
		return (a.TotalDuration or 0) > (b.TotalDuration or 0)
	end)
	for index = 1, math.min(TOP, #mine) do
		local fn = mine[index]
		local where = string.gsub(tostring(fn.Source), "^.*%.", "")
		table.insert(
			result.top,
			string.format(
				"%.3f s  %s (%s:%s)",
				fn.TotalDuration or 0,
				if fn.Name then tostring(fn.Name) else "(anonymous)",
				where,
				tostring(fn.Line)
			)
		)
	end
	return result
end

local function guestsDrawn(): string
	local plots = workspace:FindFirstChild("Plots", true) -- under Map since the island map (#25)
	local parts: { string } = {}
	local list: { Instance } = if plots then plots:GetChildren() else {}
	for _, plot in list do
		local guests = plot:FindFirstChild("Guests")
		local staff = plot:FindFirstChild("Staff")
		-- Seated figures (D-055) share the Guests folder; count them apart,
		-- since a figure costs a few parts, not a whole avatar.
		local guestCount, figureCount = 0, 0
		if guests then
			for _, child in guests:GetChildren() do
				if string.sub(child.Name, 1, 6) == "Seated" then
					figureCount += 1
				else
					guestCount += 1
				end
			end
		end
		local staffCount = if staff then #staff:GetChildren() else 0
		if guestCount + figureCount + staffCount > 0 then
			table.insert(
				parts,
				`{plot.Name}: {guestCount} guests, {figureCount} seated figures, {staffCount} staff`
			)
		end
	end
	return if #parts > 0 then table.concat(parts, "; ") else "no guests or staff drawn"
end

-- Collect one sample a frame while the profiler runs.
local frameMs: { number } = {}
local frameAt: { number } = {}
local heartbeatMs: { number } = {}
local physicsMs: { number } = {}
local renderMs: { number } = {}
local sampleStart = os.clock()
local sampler = RunService.Heartbeat:Connect(function(dt: number)
	table.insert(frameMs, dt * 1000)
	table.insert(frameAt, os.clock() - sampleStart)
	table.insert(heartbeatMs, stat("HeartbeatTimeMs"))
	table.insert(physicsMs, stat("PhysicsStepTimeMs"))
	if isClient then
		table.insert(renderMs, stat("RenderCPUFrameTime") * 1000)
	end
end)

local json: string? = nil
local received = Profiler.OnNewData:Connect(function(_from: Player?, data: string)
	json = data
end)
local profiling = pcall(function()
	if isClient then
		Profiler:ClientStart(player, PROFILER_HZ)
	else
		Profiler:ServerStart(PROFILER_HZ)
	end
end)

local started = os.clock()
task.wait(SECONDS)
local elapsed = os.clock() - started
sampler:Disconnect()

if profiling then
	pcall(function()
		if isClient then
			Profiler:ClientStop(player)
			Profiler:ClientRequestData(player)
		else
			Profiler:ServerStop()
			Profiler:ServerRequestData()
		end
	end)
	local waited = os.clock()
	while json == nil and os.clock() - waited < 10 do
		task.wait(0.1)
	end
end
received:Disconnect()

local frames = #frameMs
local fps = frames / elapsed
say(
	string.format(
		"%s, %.1f s, %d frames: %.1f fps",
		if isClient then "CLIENT" else "SERVER",
		elapsed,
		frames,
		fps
	)
)
if isClient and fps < 20 then
	say(
		"WARNING: about 15 fps means Studio's window was in the background. Click into the game view and run again."
	)
end
say(describe("frame ms", frameMs))
local over25, over50 = 0, 0
local slowAt: { string } = {}
for index, ms in frameMs do
	if ms > 25 then
		over25 += 1
		if #slowAt < 8 then
			table.insert(slowAt, string.format("%.1f s", frameAt[index]))
		end
	end
	if ms > 50 then
		over50 += 1
	end
end
say(
	string.format("frames over 25 ms: %d, over 50 ms: %d", over25, over50)
		.. if #slowAt > 0 then ` (at {table.concat(slowAt, ", ")} into the run)` else ""
)
say(describe("heartbeat ms", heartbeatMs))
say(describe("physics ms", physicsMs))
if isClient then
	say(describe("render CPU ms", renderMs))
	say(
		string.format(
			"in view: %d triangles, %d draw calls, %d UI draw calls",
			stat("SceneTriangleCount"),
			stat("SceneDrawcallCount"),
			stat("UI2DDrawcallCount")
		)
	)
end
say(
	string.format(
		"moving parts: %d of %d; instances: %d",
		stat("MovingPrimitivesCount"),
		stat("PrimitivesCount"),
		stat("InstanceCount")
	)
)
say(guestsDrawn())

local data = nil
if json then
	local ok, decoded = pcall(function()
		return Profiler:DeserializeJSON(json)
	end)
	data = if ok then decoded else nil
end
local scripts = split(data)
if scripts and frames > 0 then
	local ours, others = scripts.ours, scripts.others
	if ours and others then
		say(
			string.format(
				"script time per frame: ours %.3f ms, Roblox and Studio scripts %.3f ms",
				ours * 1000 / frames,
				others * 1000 / frames
			)
		)
	else
		say("script time per frame: the profiler's call tree was not readable; see the functions below")
	end
	if #scripts.top > 0 then
		say("our busiest functions (seconds in the run, with what they call):")
		for _, line in scripts.top do
			say("  " .. line)
		end
	end
else
	say("script time: no profiler data (ScriptProfilerService not available here)")
end

local report = table.concat(lines, "\n")
print(report)
return report
