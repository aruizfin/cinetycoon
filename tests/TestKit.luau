--!strict
-- Tiny test framework (describe / it / expect) so tests run with zero
-- dependencies, both in CI (Lune) and on any teammate's PC.

export type Expectation = {
	toBe: (expected: any) -> (),
	toEqual: (expected: any) -> (),
	toBeNil: () -> (),
	toBeTruthy: () -> (),
	toBeFalsy: () -> (),
	toThrow: () -> (),
}

export type Kit = {
	describe: (name: string, body: () -> ()) -> (),
	it: (name: string, body: () -> ()) -> (),
	expect: (actual: any) -> Expectation,
}

local TestKit = {}

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function show(value: any): string
	if type(value) == "string" then
		return `"{value}"`
	end
	return tostring(value)
end

function TestKit.expect(actual: any): Expectation
	return {
		toBe = function(expected: any)
			if actual ~= expected then
				error(`expected {show(expected)}, got {show(actual)}`, 2)
			end
		end,
		toEqual = function(expected: any)
			if not deepEqual(actual, expected) then
				error("tables are not deeply equal", 2)
			end
		end,
		toBeNil = function()
			if actual ~= nil then
				error(`expected nil, got {show(actual)}`, 2)
			end
		end,
		toBeTruthy = function()
			if not actual then
				error(`expected truthy, got {show(actual)}`, 2)
			end
		end,
		toBeFalsy = function()
			if actual then
				error(`expected falsy, got {show(actual)}`, 2)
			end
		end,
		toThrow = function()
			if pcall(actual) then
				error("expected function to throw", 2)
			end
		end,
	}
end

export type Result = { passed: number, failed: { string } }

-- Runs one spec function and returns its results.
function TestKit.run(specName: string, spec: (Kit) -> ()): Result
	local result: Result = { passed = 0, failed = {} }
	local prefix: { string } = { specName }

	local kit: Kit = {
		describe = function(name, body)
			table.insert(prefix, name)
			body()
			table.remove(prefix)
		end,
		it = function(name, body)
			local ok, err = pcall(body)
			local fullName = `{table.concat(prefix, " > ")} > {name}`
			if ok then
				result.passed += 1
			else
				table.insert(result.failed, `{fullName}\n      {err}`)
			end
		end,
		expect = TestKit.expect,
	}

	spec(kit)
	return result
end

return TestKit
