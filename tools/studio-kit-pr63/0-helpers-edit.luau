-- PR 63 sound test kit: helpers for the EDIT VM, kept in _G.sk. Run once in
-- EDIT mode (Play stopped); run again after a Studio restart. Nothing here
-- changes the place until a patch / commit / restore call.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local BACKUP_FOLDER = "SoundKitBackup" -- in ServerStorage: each changed script's text before the kit
local NEW_ATTRIBUTE = "SoundKitNew" -- on each script the kit made (restore deletes them)

local sk = _G.sk or {}
_G.sk = sk
sk.pieces = sk.pieces or {}

function sk.hash(s: string): number
	local h = 0
	local n = #s
	local i = 1
	while i <= n do
		local j = math.min(i + 3999, n)
		for _, b in { string.byte(s, i, j) } do
			h = (h * 31 + b) % 4294967296
		end
		i = j + 1
	end
	return h
end

local function root(name: string): Instance?
	if name == "Server" then
		return ServerScriptService:FindFirstChild("Server")
	end
	return ReplicatedStorage:FindFirstChild(name)
end

-- "Client.Controllers.BuildController" -> that script, or nil.
function sk.find(path: string): Instance?
	local parts = string.split(path, ".")
	local node = root(parts[1])
	for i = 2, #parts do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(parts[i])
	end
	return node
end

-- The parent a script at `path` goes in, and its name.
local function parentOf(path: string): (Instance?, string)
	local parts = string.split(path, ".")
	local node = root(parts[1])
	for i = 2, #parts - 1 do
		if node == nil then
			return nil, ""
		end
		node = node:FindFirstChild(parts[i])
	end
	return node, parts[#parts]
end

local function short(s: string): string
	return `{#s}|{sk.hash(s)}`
end

-- Keeps the script's text as it was before the kit first changed it.
local function backup(path: string, inst: Instance)
	local folder = ServerStorage:FindFirstChild(BACKUP_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = BACKUP_FOLDER
		folder.Parent = ServerStorage
	end
	if folder:FindFirstChild(path) then
		return -- the first text is the one to go back to
	end
	local copy = inst:Clone()
	for _, child in copy:GetChildren() do
		child:Destroy()
	end
	copy.Name = path
	copy.Parent = folder
	assert((copy :: any).Source == (inst :: any).Source, "backup of " .. path .. " differs")
end

local function write(inst: Instance, text: string)
	ScriptEditorService:UpdateSourceAsync(inst :: any, function()
		return text
	end)
end

-- Changes a script by exact text edits: checks it is the `before` text (or
-- already the `after` text), makes each {old, new} edit in order (each `old`
-- found exactly once), checks the result, keeps a backup, writes, re-reads.
function sk.patch(path: string, beforeLen: number, beforeHash: number, edits: { { string } }, afterLen: number, afterHash: number): string
	local inst = sk.find(path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return path .. ": NOT FOUND"
	end
	local src = (inst :: any).Source
	if #src == afterLen and sk.hash(src) == afterHash then
		return path .. ": already done"
	end
	if #src ~= beforeLen or sk.hash(src) ~= beforeHash then
		return `{path}: UNEXPECTED {short(src)} (want {beforeLen}|{beforeHash}); nothing changed`
	end
	for i, edit in edits do
		local old, new = edit[1], edit[2]
		local a, b = string.find(src, old, 1, true)
		if a == nil then
			return `{path}: edit {i} not found; nothing changed`
		end
		if string.find(src, old, b + 1, true) then
			return `{path}: edit {i} found twice; nothing changed`
		end
		src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	end
	if #src ~= afterLen or sk.hash(src) ~= afterHash then
		return `{path}: RESULT {short(src)} (want {afterLen}|{afterHash}); nothing changed`
	end
	backup(path, inst)
	write(inst, src)
	local now = (inst :: any).Source
	return `{path}: written {short(now)}` .. (if now == src then "" else " MISMATCH")
end

-- One piece of a whole file. `text` is "|" followed by the piece (the "|"
-- keeps a leading newline, which a long string would drop).
function sk.put(path: string, index: number, text: string, len: number, h: number): string
	local s = string.sub(text, 2)
	if #s ~= len or sk.hash(s) ~= h then
		return `{path} piece {index}: BAD {short(s)} (want {len}|{h}); send it again`
	end
	sk.pieces[path] = sk.pieces[path] or {}
	sk.pieces[path][index] = s
	return `{path} piece {index}: ok`
end

-- Puts the `count` pieces together as the whole script: made (a
-- ModuleScript) if missing, otherwise backed up and replaced. A script that
-- already holds exactly this text needs no pieces: "already done".
function sk.commit(path: string, count: number, len: number, h: number): string
	local existing = sk.find(path)
	if existing and existing:IsA("LuaSourceContainer") then
		local now = (existing :: any).Source
		if #now == len and sk.hash(now) == h then
			sk.pieces[path] = nil
			return path .. ": already done"
		end
	end
	local list = sk.pieces[path]
	local parts = {}
	for i = 1, count do
		if list == nil or list[i] == nil then
			return `{path}: piece {i} missing`
		end
		table.insert(parts, list[i])
	end
	local text = table.concat(parts)
	if #text ~= len or sk.hash(text) ~= h then
		return `{path}: WHOLE {short(text)} (want {len}|{h})`
	end
	local inst = sk.find(path)
	if inst == nil then
		local parent, name = parentOf(path)
		if parent == nil then
			return path .. ": PARENT NOT FOUND"
		end
		local made = Instance.new("ModuleScript")
		made.Name = name
		made:SetAttribute(NEW_ATTRIBUTE, true)
		made.Parent = parent
		inst = made
	else
		backup(path, inst)
	end
	write(inst :: Instance, text)
	sk.pieces[path] = nil
	local now = ((inst :: Instance) :: any).Source
	return `{path}: written {short(now)}` .. (if now == text then "" else " MISMATCH")
end

-- The code's fingerprint: scripts and a hash of the sorted
-- "<path> <len>|<hash>" lines (same as the gamepasses kit's listing-hash).
function sk.listing(): string
	local out = {}
	local function walk(inst: Instance, path: string)
		if inst:IsA("LuaSourceContainer") then
			local src = (inst :: any).Source
			table.insert(out, `{path} {#src}|{sk.hash(src)}`)
		end
		for _, child in inst:GetChildren() do
			walk(child, path .. "." .. child.Name)
		end
	end
	for _, name in { "Shared", "Client", "Server" } do
		local r = root(name)
		assert(r, "missing root " .. name)
		walk(r :: Instance, name)
	end
	table.sort(out)
	local joined = table.concat(out, "\n")
	local store = sk.find("Server.Systems.PlayerData")
	local line = if store then string.match((store :: any).Source, 'local STORE_NAME = "[^"]+"') else nil
	return `{#out} scripts, listing hash {sk.hash(joined)}; {line or "STORE LINE NOT FOUND"}`
end

-- Back to before the kit: deletes the scripts it made, puts back the text of
-- the ones it changed, and removes the backups once each is back.
function sk.restore(): string
	local out = {}
	local made = {}
	for _, name in { "Shared", "Client", "Server" } do
		local r = root(name)
		if r then
			for _, d in r:GetDescendants() do
				if d:IsA("LuaSourceContainer") and d:GetAttribute(NEW_ATTRIBUTE) == true then
					table.insert(made, d)
				end
			end
		end
	end
	for _, d in made do
		table.insert(out, "deleted " .. d:GetFullName())
		d:Destroy()
	end
	local folder = ServerStorage:FindFirstChild(BACKUP_FOLDER)
	if folder then
		for _, copy in folder:GetChildren() do
			local inst = sk.find(copy.Name)
			local text = (copy :: any).Source
			if inst == nil then
				table.insert(out, copy.Name .. ": NOT FOUND (backup kept)")
			else
				write(inst, text)
				if (inst :: any).Source == text then
					table.insert(out, `restored {copy.Name} {short(text)}`)
					copy:Destroy()
				else
					table.insert(out, copy.Name .. ": RESTORE FAILED (backup kept)")
				end
			end
		end
		if #folder:GetChildren() == 0 then
			folder:Destroy()
		end
	end
	table.insert(out, sk.listing())
	return table.concat(out, "\n")
end

return "sk ready: " .. sk.listing()
