--!strict
local helper = require("./helper")
local Protocol = require("../kit/server/core/Protocol")

local tests, test = helper.suite()
local eq = helper.eq

local function msg(runs: any, extra: any?): any
	local m: any = { v = 1, gen = 1764300000000, runs = runs }
	for k, v in (extra or {}) :: any do
		m[k] = v
	end
	return m
end

local function heals(n: number): { any }
	local steps = {}
	for i = 1, n do
		steps[i] = { type = "heal" }
	end
	return steps
end

local function oneStep(step: any): any
	local m = Protocol.parse(msg({ { id = "r1", action = "a", steps = { step } } }))
	return (m :: any).runs[1].steps[1]
end

test("a run message parses with its gen on each run", function()
	local m = Protocol.parse(msg({ { id = "k2f9-41", action = "a1b2", steps = { { type = "message", text = "Ana sent a Rose" } } } }))
	eq(m, {
		gen = 1764300000000,
		stop = false,
		skipped = {},
		runs = {
			{ id = "k2f9-41", action = "a1b2", gen = 1764300000000, test = false, steps = { { type = "message", text = "Ana sent a Rose" } } },
		},
	})
end)

test("a stop message parses", function()
	eq(Protocol.parse({ v = 1, gen = 5, stop = true }), { gen = 5, stop = true, runs = {}, skipped = {} })
end)

test("a hello parses, with nothing to play", function()
	eq(Protocol.parse({ v = 1, gen = 5, hello = true }), { gen = 5, stop = false, runs = {}, skipped = {} })
end)

test("messages of another version, without gen or without runs are ignored", function()
	eq(Protocol.parse(msg({}, { v = 2 })), nil)
	eq(Protocol.parse({ v = "1", gen = 1, stop = true }), nil)
	eq(Protocol.parse({ v = 1, stop = true }), nil)
	eq(Protocol.parse({ v = 1, gen = 1.5, stop = true }), nil)
	eq(Protocol.parse({ v = 1, gen = 1 }), nil)
	eq(Protocol.parse({ v = 1, gen = 1, runs = {} }), nil)
	eq(Protocol.parse("hi"), nil)
end)

test("decode refuses non-strings, over 1024 bytes and bad JSON", function()
	local function json(s: string): any
		if s == "{}" then
			return { v = 1, gen = 1, stop = true }
		end
		error("bad json")
	end
	eq(Protocol.decode(5, json), nil)
	eq(Protocol.decode(string.rep("x", 1025), json), nil)
	eq(Protocol.decode("{", json), nil)
	eq((Protocol.decode("{}", json) :: any).stop, true)
	local _, why = Protocol.decode(string.rep(" ", 1025), json)
	eq(why, "over 1024 bytes")
end)

test("unknown fields are ignored", function()
	local m = Protocol.parse(msg({ { id = "r", action = "a", extra = 1, steps = { { type = "heal", nope = true } } } }, { more = {} }))
	eq((m :: any).runs[1].steps[1], { type = "heal" })
end)

test("a test run is marked by its action", function()
	local m = Protocol.parse(msg({ { id = "t", action = "test:abc", steps = { { type = "heal" } } } }))
	eq((m :: any).runs[1].test, true)
end)

test("bad runs are skipped, the good ones kept", function()
	local steps = { { type = "heal" } }
	local tooMany = heals(21)
	local m = Protocol.parse(msg({
		{ id = "", action = "a", steps = steps },
		{ id = string.rep("x", 33), action = "a", steps = steps },
		{ id = "ok", action = string.rep("a", 41), steps = steps },
		{ id = "ok2", action = "a", steps = {} },
		{ id = "ok3", action = "a", steps = tooMany },
		{ id = string.rep("x", 32), action = string.rep("a", 40), steps = heals(20) },
		"nope",
	})) :: any
	eq(#m.runs, 1)
	eq(m.runs[1].id, string.rep("x", 32))
	eq(#m.skipped, 6)
end)

test("ids count characters, not bytes", function()
	local m = Protocol.parse(msg({ { id = string.rep("é", 32), action = "a", steps = { { type = "heal" } } } })) :: any
	eq(#m.runs, 1)
end)

test("every step type parses", function()
	eq(oneStep({ type = "spawn", model = "Barrel", amount = 3, name = "Ana" }), { type = "spawn", model = "Barrel", amount = 3, name = "Ana" })
	eq(oneStep({ type = "give", tool = "Boost", amount = 10 }), { type = "give", tool = "Boost", amount = 10 })
	eq(oneStep({ type = "explosion", kill = false }), { type = "explosion", kill = false })
	eq(oneStep({ type = "launch", height = 5 }), { type = "launch", height = 5 })
	eq(oneStep({ type = "effect", effect = "low_gravity", seconds = 120 }), { type = "effect", effect = "low_gravity", seconds = 120 })
	eq(oneStep({ type = "reset" }), { type = "reset" })
	eq(oneStep({ type = "message", text = "" }), { type = "message", text = "" })
	eq(oneStep({ type = "event", event = "wall", text = "" }), { type = "event", event = "wall", text = "" })
end)

test("fields out of range or missing are bad values", function()
	local cases = {
		{ { type = "spawn", amount = 1, name = "" }, "model" },
		{ { type = "spawn", model = "B", amount = 0, name = "" }, "amount" },
		{ { type = "spawn", model = "B", amount = 101, name = "" }, "amount" },
		{ { type = "spawn", model = "B", amount = 1.5, name = "" }, "amount" },
		{ { type = "spawn", model = "B", amount = 1 }, "name" },
		{ { type = "spawn", model = string.rep("m", 41), amount = 1, name = "" }, "model" },
		{ { type = "give", tool = "T", amount = 11 }, "amount" },
		{ { type = "give", tool = "", amount = 1 }, "tool" },
		{ { type = "explosion" }, "kill" },
		{ { type = "explosion", kill = "yes" }, "kill" },
		{ { type = "launch", height = 4 }, "height" },
		{ { type = "launch", height = 201 }, "height" },
		{ { type = "launch", height = 0 / 0 }, "height" },
		{ { type = "effect", effect = "fly", seconds = 5 }, "effect" },
		{ { type = "effect", effect = "speed", seconds = 0.5 }, "seconds" },
		{ { type = "effect", effect = "speed", seconds = 121 }, "seconds" },
		{ { type = "message" }, "text" },
		{ { type = "event", text = "" }, "event" },
		{ { type = "event", event = "wall" }, "text" },
		{ { type = 5 }, "type" },
		{ "heal", "steps" },
	}
	for i, c in cases do
		eq(oneStep(c[1]), { type = "bad", field = c[2] }, `case {i}`)
	end
end)

test("an unknown step type is kept as unknown, so it's skipped and reported", function()
	eq(oneStep({ type = "dance", speed = 2 }), { type = "unknown", name = "dance" })
end)

test("texts are cut to their caps", function()
	eq(#oneStep({ type = "message", text = string.rep("a", 300) }).text, 200)
	eq(#oneStep({ type = "event", event = "e", text = string.rep("a", 300) }).text, 200)
	eq(#oneStep({ type = "spawn", model = "B", amount = 1, name = string.rep("a", 61) }).name, 60)
end)

test("cap cuts at a character boundary, emoji included", function()
	local rose = "🌹" -- 4 bytes
	eq(Protocol.cap("abc", 3), "abc")
	eq(Protocol.cap("abcd", 3), "abc")
	eq(Protocol.cap("a" .. rose, 4), "a")
	eq(Protocol.cap("a" .. rose, 5), "a" .. rose)
	eq(Protocol.cap(string.rep("a", 198) .. rose, 200), string.rep("a", 198))
	eq(Protocol.cap(string.rep("a", 196) .. rose .. rose, 200), string.rep("a", 196) .. rose)
	eq(Protocol.cap("é", 1), "")
	eq(Protocol.cap("", 0), "")
end)

test("cap drops invalid UTF-8 from where it starts", function()
	eq(Protocol.cap("ab\xffcd", 10), "ab")
	eq(Protocol.cap("ab\xed\xa0\x80", 10), "ab") -- a lone surrogate encoded as UTF-8
end)

test("a message's stop and runs are both kept", function()
	local m = Protocol.parse(msg({ { id = "r", action = "a", steps = { { type = "heal" } } } }, { stop = true })) :: any
	eq(m.stop, true)
	eq(#m.runs, 1)
end)

return tests
