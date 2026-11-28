--!strict
-- Test helpers: a test list, asserts and a fake clock with coroutine sleepers.

local helper = {}

export type Test = { name: string, fn: () -> () }

function helper.suite(): ({ Test }, (name: string, fn: () -> ()) -> ())
	local tests: { Test } = {}
	return tests, function(name, fn)
		table.insert(tests, { name = name, fn = fn })
	end
end

local function show(v: any): string
	if type(v) ~= "table" then
		return if type(v) == "string" then `"{v}"` else tostring(v)
	end
	local parts = {}
	for k, x in v do
		table.insert(parts, `{tostring(k)}={show(x)}`)
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ", ") .. "}"
end
helper.show = show

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function helper.eq(actual: any, expected: any, what: string?)
	if not same(actual, expected) then
		error(`{what or "value"}: expected {show(expected)}, got {show(actual)}`, 2)
	end
end

-- A fake scheduler: `spawn` runs a function in a coroutine, `sleep` parks it until `advance`
-- moves the clock past its time.
function helper.clock()
	local c = { now = 0 }
	type Sleeper = { at: number, seq: number, co: thread }
	local sleepers: { Sleeper } = {}
	local seq = 0
	local function resume(co: thread)
		local ok, err = coroutine.resume(co)
		if not ok then
			error(err, 0)
		end
	end
	function c.spawn(fn: () -> ())
		resume(coroutine.create(fn))
	end
	function c.sleep(ms: number)
		seq += 1
		table.insert(sleepers, { at = c.now + ms, seq = seq, co = coroutine.running() })
		coroutine.yield()
	end
	function c.advance(ms: number)
		local target = c.now + ms
		while true do
			table.sort(sleepers, function(a: Sleeper, b: Sleeper): boolean
				return if a.at == b.at then a.seq < b.seq else a.at < b.at
			end)
			local next = sleepers[1]
			if not next or next.at > target then
				break
			end
			table.remove(sleepers, 1)
			c.now = next.at
			resume(next.co)
		end
		c.now = target
	end
	return c
end

return helper
