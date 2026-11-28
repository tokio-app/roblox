--!strict
-- Runs every test file: .tools/luau.exe tests/run.luau

local files = { "./protocol.test", "./queue.test", "./play.test", "./paircode.test", "./course.test" }

local passed, failed = 0, 0
for _, file in files do
	local tests = (require :: any)(file)
	for _, t in tests do
		local ok, err = pcall(t.fn)
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {file}: {t.name}\n  {err}`)
		end
	end
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("tests failed", 0)
end
