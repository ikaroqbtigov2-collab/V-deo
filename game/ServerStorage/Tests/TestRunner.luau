--!strict
-- Tiny edit-mode test runner. Run from the command bar / run_luau (edit):
--   local s = game.ServerStorage.Tests
--   local c = s.TestRunner:Clone(); c.Parent = s; local r = require(c); c:Destroy(); return r.runAll()
-- Every module under test is required through `fresh`, which requires a CLONE placed next to the
-- original (so its relative requires still resolve) and then destroys the clone. No stale cache.

local TestRunner = {}

-- Captured at require time: the clone that loaded this module is destroyed right after.
local testsFolder = script.Parent

export type T = {
	test: (name: string, fn: () -> ()) -> (),
	eq: (actual: any, expected: any, message: string?) -> (),
	ok: (condition: any, message: string?) -> (),
	fresh: (module: Instance) -> any,
}

function TestRunner.fresh(module: Instance): any
	assert(module:IsA("ModuleScript"), `{module:GetFullName()} is not a ModuleScript`)
	local clone = module:Clone()
	clone.Name = module.Name .. "_TestClone"
	clone.Parent = module.Parent
	local ok, result = pcall(require, clone)
	clone:Destroy()
	if not ok then
		error(`require {module:GetFullName()} failed: {result}`, 0)
	end
	return result
end

local function describe(v: any): string
	if type(v) == "table" then
		local parts = {}
		for k, x in v do
			table.insert(parts, `{tostring(k)}={tostring(x)}`)
		end
		table.sort(parts)
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

function TestRunner.runSpec(specModule: ModuleScript): { passed: number, failed: { string } }
	local passed, failed = 0, {}
	local t: T = {
		test = function(name: string, fn: () -> ())
			local ok, err = pcall(fn)
			if ok then
				passed += 1
			else
				table.insert(failed, `{specModule.Name} › {name}: {tostring(err)}`)
			end
		end,
		eq = function(actual: any, expected: any, message: string?)
			if actual ~= expected then
				error(`{message or "eq"}: esperado {describe(expected)}, veio {describe(actual)}`, 0)
			end
		end,
		ok = function(condition: any, message: string?)
			if not condition then
				error(message or "condição falsa", 0)
			end
		end,
		fresh = TestRunner.fresh,
	}
	local ok, specFn = pcall(TestRunner.fresh, specModule)
	if not ok then
		table.insert(failed, `{specModule.Name}: {tostring(specFn)}`)
	else
		local ran, err = pcall(specFn, t)
		if not ran then
			table.insert(failed, `{specModule.Name}: crashed: {tostring(err)}`)
		end
	end
	return { passed = passed, failed = failed }
end

function TestRunner.runAll(): { [string]: any }
	local specs = {}
	for _, child in testsFolder:GetChildren() do
		if child:IsA("ModuleScript") and child.Name:match("Spec$") then
			table.insert(specs, child)
		end
	end
	table.sort(specs, function(a, b)
		return a.Name < b.Name
	end)
	local summary = { passed = 0, failedCount = 0, failures = {}, specs = {} }
	for _, spec in specs do
		local result = TestRunner.runSpec(spec)
		summary.passed += result.passed
		summary.failedCount += #result.failed
		summary.specs[spec.Name] = `{result.passed} ok, {#result.failed} falhas`
		for _, f in result.failed do
			table.insert(summary.failures, f)
		end
	end
	return summary
end

return TestRunner
