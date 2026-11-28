--!strict
local helper = require("./helper")
local Play = require("../kit/server/core/Play")

local tests, test = helper.suite()
local eq = helper.eq

local function hooks(overrides: any?): any
	local h: any = {
		spawn = function()
			return nil
		end,
		step = function()
			return nil
		end,
		sleep = function() end,
		stopped = function()
			return false
		end,
		log = function() end,
	}
	for k, v in (overrides or {}) :: any do
		h[k] = v
	end
	return h
end

local function run(steps: { any }, test: boolean?): any
	return { id = "r1", action = if test then "test:x" else "a", gen = 1, test = test == true, steps = steps }
end

test("one result per step, in order", function()
	local results, stopped = Play.run(run({ { type = "heal" }, { type = "reset" } }), hooks())
	eq(results, { { ok = true }, { ok = true } })
	eq(stopped, false)
end)

test("bad values and unknown steps fail without calling the hooks", function()
	local called = false
	local results = Play.run(
		run({ { type = "bad", field = "amount" }, { type = "unknown", name = "dance" } }),
		hooks({
			step = function()
				called = true
				return nil
			end,
		})
	)
	eq(results, {
		{ ok = false, code = "bad_value", params = { field = "amount" } },
		{ ok = false, code = "unknown_step", params = { type = "dance" } },
	})
	eq(called, false)
end)

test("a step that errors is failed, logged, and the run goes on", function()
	local logged: { string } = {}
	local results = Play.run(
		run({ { type = "heal" }, { type = "reset" } }),
		hooks({
			step = function(s: any)
				if s.type == "heal" then
					error("boom")
				end
				return nil
			end,
			log = function(m: string)
				table.insert(logged, m)
			end,
		})
	)
	eq(results, { { ok = false, code = "failed" }, { ok = true } })
	eq(#logged, 1)
end)

test("a spawn sleeps 250 ms between copies, not after the last", function()
	local sleeps: { number } = {}
	Play.run(
		run({ { type = "spawn", model = "M", amount = 3, name = "" } }),
		hooks({
			sleep = function(ms: number)
				table.insert(sleeps, ms)
			end,
		})
	)
	eq(sleeps, { 250, 250 })
end)

test("a spawn that fails stops its copies and reports why", function()
	local copies = 0
	local results = Play.run(
		run({ { type = "spawn", model = "Zombie", amount = 5, name = "" }, { type = "heal" } }),
		hooks({
			spawn = function(s: any)
				copies += 1
				return Play.fail("unknown_model", { name = s.model })
			end,
		})
	)
	eq(copies, 1)
	eq(results, { { ok = false, code = "unknown_model", params = { name = "Zombie" } }, { ok = true } })
end)

test("a stop cuts the run between steps and between copies", function()
	local stop = false
	local results, stopped = Play.run(
		run({ { type = "spawn", model = "M", amount = 5, name = "" }, { type = "heal" } }),
		hooks({
			spawn = function(_, i: number)
				if i == 2 then
					stop = true
				end
				return nil
			end,
			stopped = function()
				return stop
			end,
		})
	)
	eq(stopped, true)
	eq(results, { { ok = true } })
end)

test("a missing event is reported in tests and quiet in live runs", function()
	local h = hooks({
		step = function(s: any)
			return Play.fail("unknown_event", { event = s.event })
		end,
	})
	local step = { type = "event", event = "nope", text = "" }
	eq(Play.run(run({ step }, true), h), { { ok = false, code = "unknown_event", params = { event = "nope" } } })
	eq(Play.run(run({ step }), h), { { ok = true } })
end)

test("the list keeps the last 10 failed or test runs, oldest first", function()
	local list = {}
	eq(Play.record(list, run({}), { { ok = true } }), false)
	eq(Play.record(list, run({}, true), { { ok = true } }), true)
	for i = 1, 12 do
		Play.record(list, { id = `f{i}`, test = false }, { { ok = false, code = "failed" } })
	end
	eq(#list, 10)
	eq(list[1].id, "f3")
	eq(list[10].id, "f12")
	eq(list[10].steps, { { ok = false, code = "failed" } })
end)

return tests
