--!strict
-- Every file under src compiles with Luau's own compiler. The other specs only
-- load the modules they test, so a script no test loads (the client and the
-- server systems) could hold an error that only shows once Studio runs it.
-- That happened in PR #24: BuildController's main chunk went past Luau's limit
-- of 200 locals in one function, and the whole client stopped loading
-- (docs/testing/PR-024-easier-building.md, finding 1). Lune's compiler is a
-- little stricter about that limit than Studio's, so this fails first.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("./TestKit")

local function luauFiles(dir: string, into: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			luauFiles(path, into)
		elseif string.match(name, "%.luau$") then
			table.insert(into, path)
		end
	end
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local files: { string } = {}
	luauFiles("src", files)
	table.sort(files)

	describe("every file under src compiles", function()
		it("finds the source files", function()
			expect(#files >= 50).toBe(true)
		end)
		for _, path in files do
			it(path, function()
				local ok, err = pcall(luau.compile, fs.readFile(path), { optimizationLevel = 1 })
				if not ok then
					-- The first line says what and where; the rest is Lune's traceback.
					error(string.match(tostring(err), "^[^\n]*"), 0)
				end
			end)
		end
	end)
end
