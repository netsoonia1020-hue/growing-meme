-- Lune test runner: lune run tests/run
local fs = require("@lune/fs")
local process = require("@lune/process")

-- Make `require("../src/shared/...")` style paths unnecessary: specs use the helper `use(path)`.
local passed, failed = 0, 0
local failures = {}

local function makeT(file)
	local t = {}
	function t.test(name, fn)
		local ok, err = pcall(fn)
		if ok then
			passed += 1
		else
			failed += 1
			table.insert(failures, file .. " :: " .. name .. "\n    " .. tostring(err))
		end
	end
	function t.eq(a, b, msg)
		if a ~= b then
			error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "", tostring(b), tostring(a)), 2)
		end
	end
	function t.near(a, b, tol, msg)
		if math.abs(a - b) > tol then
			error(string.format("%sexpected %s ±%s, got %s", msg and (msg .. ": ") or "", tostring(b), tostring(tol), tostring(a)), 2)
		end
	end
	function t.ok(cond, msg)
		if not cond then
			error(msg or "assertion failed", 2)
		end
	end
	return t
end

local files = {}
for _, name in fs.readDir("tests") do
	if string.match(name, "%.spec%.luau$") then
		table.insert(files, name)
	end
end
table.sort(files)

for _, name in files do
	local ok, specOrErr = pcall(require, "./" .. string.gsub(name, "%.luau$", ""))
	if not ok then
		failed += 1
		table.insert(failures, name .. " :: (load)\n    " .. tostring(specOrErr))
	else
		specOrErr(makeT(name))
	end
end

for _, f in failures do
	print("FAIL " .. f)
end
print(string.format("%d passed, %d failed", passed, failed))
process.exit(if failed > 0 then 1 else 0)
