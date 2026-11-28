--!strict
local helper = require("./helper")
local Queue = require("../kit/server/core/Queue")
local Play = require("../kit/server/core/Play")

local tests, test = helper.suite()
local eq = helper.eq

local function run(id: string, action: string, gen: number, amount: number?): any
	return {
		id = id,
		action = action,
		gen = gen,
		test = string.sub(action, 1, 5) == "test:",
		steps = { { type = "spawn", model = "M", amount = amount or 1, name = "" } },
	}
end

-- A queue whose runs play through Play with a fake clock; `log` gets "<run id>#<copy>" per spawn.
local function setup()
	local clock = helper.clock()
	local log: { string } = {}
	local finished: { any } = {}
	local q = Queue.new(clock.spawn, function(r, stopped)
		local results, wasStopped = Play.run(r, {
			spawn = function(_, i)
				table.insert(log, `{r.id}#{i}`)
				return nil
			end,
			step = function()
				return nil
			end,
			sleep = clock.sleep,
			stopped = stopped,
			log = function() end,
		})
		table.insert(finished, { id = r.id, results = results, stopped = wasStopped })
	end)
	return q, clock, log, finished
end

test("runs of one action play in order, one after another", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 1, 3), run("a2", "a", 1, 2) })
	eq(log, { "a1#1" })
	clock.advance(500)
	eq(log, { "a1#1", "a1#2", "a1#3", "a2#1" })
	q:push({ run("a3", "a", 1, 1) })
	clock.advance(250)
	eq(log, { "a1#1", "a1#2", "a1#3", "a2#1", "a2#2", "a3#1" })
	eq(q:queued(), 0)
end)

test("different actions play side by side", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 1, 2) })
	q:push({ run("b1", "b", 1, 2) })
	eq(log, { "a1#1", "b1#1" })
	clock.advance(250)
	eq(log, { "a1#1", "b1#1", "a1#2", "b1#2" })
end)

test("a test action never waits behind a playing backlog", function()
	local q, _, log = setup()
	q:push({ run("a1", "a", 1, 100), run("a2", "a", 1, 100) })
	q:push({ run("t1", "test:x", 1, 1) })
	eq(log, { "a1#1", "t1#1" })
end)

test("a stop drops queued runs below its gen and later old runs, keeps newer ones", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 1, 3), run("a2", "a", 1, 1), run("b1", "b", 1, 3) })
	q:stop(10)
	eq(q:queued(), 0)
	q:push({ run("a3", "a", 5, 1) }) -- older than the stop: dropped
	q:push({ run("a4", "a", 10, 1) }) -- the stop's own gen (sent after a Resume): plays
	clock.advance(1000)
	eq(log, { "a1#1", "b1#1", "a4#1" })
end)

test("a stop that arrives before older runs still drops them", function()
	local q, clock, log = setup()
	q:stop(10)
	eq(q:push({ run("a1", "a", 9, 1), run("a2", "a", 11, 1) }), 1)
	q:stop(5) -- a smaller stop doesn't lower stopGen
	eq(q.stopGen, 10)
	clock.advance(0)
	eq(log, { "a2#1" })
end)

test("a playing run stops only at a gap between spawns", function()
	local q, clock, log, finished = setup()
	q:push({ run("a1", "a", 1, 5) })
	clock.advance(250)
	eq(log, { "a1#1", "a1#2" })
	q:stop(2)
	clock.advance(1000)
	eq(log, { "a1#1", "a1#2" })
	eq(finished[1].stopped, true)
	eq(#finished[1].results, 1)
end)

test("a newer run is not stopped", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 5, 3) })
	q:stop(5)
	clock.advance(500)
	eq(log, { "a1#1", "a1#2", "a1#3" })
end)

test("close drops everything and stops the playing run", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 1, 3), run("a2", "a", 1, 1) })
	q:close()
	clock.advance(1000)
	eq(log, { "a1#1" })
	q:push({ run("a3", "a", 9, 1) })
	eq(log, { "a1#1" })
end)

test("a lane starts again after it went idle", function()
	local q, clock, log = setup()
	q:push({ run("a1", "a", 1, 1) })
	clock.advance(1000)
	q:push({ run("a2", "a", 1, 1) })
	eq(log, { "a1#1", "a2#1" })
end)

return tests
