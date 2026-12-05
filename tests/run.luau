--!strict
-- Runs every tests/*.spec.luau file. Usage (from the repo root):
--   lune run tests/run
-- Exit code 1 if any test fails, so CI turns red.

local fs = require("@lune/fs")
local process = require("@lune/process")
local TestKit = require("./TestKit")

local specFiles = {}
for _, name in fs.readDir("tests") do
	if string.match(name, "%.spec%.luau$") then
		table.insert(specFiles, name)
	end
end
table.sort(specFiles)

local totalPassed = 0
local allFailures: { string } = {}

for _, file in specFiles do
	local moduleName = string.gsub(file, "%.luau$", "")
	local spec = (require :: any)(`./{moduleName}`)
	local result = TestKit.run(moduleName, spec)
	totalPassed += result.passed
	for _, failure in result.failed do
		table.insert(allFailures, failure)
	end
	print(
		`{if #result.failed == 0 then "PASS" else "FAIL"}  {moduleName} ({result.passed} passed, {#result.failed} failed)`
	)
end

print("")
for _, failure in allFailures do
	print(`  x {failure}`)
end
print(`{totalPassed} passed, {#allFailures} failed`)

if #allFailures > 0 then
	process.exit(1)
end
