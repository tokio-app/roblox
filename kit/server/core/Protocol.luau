--!strict
-- Protocol v1 (PROTOCOL.md): decodes and validates what Tokio sends. Pure Luau, no Roblox globals.

local Protocol = {}

Protocol.VERSION = 1
Protocol.MAX_BYTES = 1024
Protocol.MAX_STEPS = 20

export type Step = { [string]: any, type: string }
export type Run = { id: string, action: string, gen: number, test: boolean, steps: { Step } }
export type Message = { gen: number, stop: boolean, runs: { Run }, skipped: { string } }

local EFFECTS = { speed = true, jump = true, low_gravity = true, freeze = true, giant = true, tiny = true }
Protocol.EFFECTS = EFFECTS

-- Cuts `text` to at most `maxBytes` bytes at a character boundary. Invalid UTF-8 is cut where it starts.
function Protocol.cap(text: string, maxBytes: number): string
	local len, bad = utf8.len(text)
	if len == nil then
		text = string.sub(text, 1, (bad :: number) - 1)
	end
	if #text <= maxBytes then
		return text
	end
	-- Back up over continuation bytes (0x80-0xBF) to the start of the character that doesn't fit.
	local cut = maxBytes + 1
	while cut > 1 and (string.byte(text, cut) :: number) >= 0x80 and (string.byte(text, cut) :: number) < 0xC0 do
		cut -= 1
	end
	return string.sub(text, 1, cut - 1)
end

local function isInteger(n: any): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n > -math.huge and n < math.huge
end

local function inRange(n: any, min: number, max: number): boolean
	return type(n) == "number" and n == n and n >= min and n <= max
end

-- A name or id: a string of 1 to `max` characters.
local function isName(s: any, max: number): boolean
	if type(s) ~= "string" then
		return false
	end
	local len = utf8.len(s)
	return len ~= nil and len >= 1 and len <= max
end

local function isArray(t: any): boolean
	return type(t) == "table" and #t >= 1
end

local function bad(field: string): Step
	return { type = "bad", field = field }
end

-- Normalizes one step, keeping only the fields its type knows.
function Protocol.step(raw: any): Step
	if type(raw) ~= "table" then
		return bad("steps")
	end
	local t = raw.type
	if type(t) ~= "string" then
		return bad("type")
	end
	if t == "spawn" then
		if not isName(raw.model, 40) then
			return bad("model")
		elseif not isInteger(raw.amount) or not inRange(raw.amount, 1, 100) then
			return bad("amount")
		elseif type(raw.name) ~= "string" then
			return bad("name")
		end
		return { type = t, model = raw.model, amount = raw.amount, name = Protocol.cap(raw.name, 60) }
	elseif t == "give" then
		if not isName(raw.tool, 40) then
			return bad("tool")
		elseif not isInteger(raw.amount) or not inRange(raw.amount, 1, 10) then
			return bad("amount")
		end
		return { type = t, tool = raw.tool, amount = raw.amount }
	elseif t == "explosion" then
		if type(raw.kill) ~= "boolean" then
			return bad("kill")
		end
		return { type = t, kill = raw.kill }
	elseif t == "launch" then
		if not inRange(raw.height, 5, 200) then
			return bad("height")
		end
		return { type = t, height = raw.height }
	elseif t == "effect" then
		if type(raw.effect) ~= "string" or not EFFECTS[raw.effect] then
			return bad("effect")
		elseif not inRange(raw.seconds, 1, 120) then
			return bad("seconds")
		end
		return { type = t, effect = raw.effect, seconds = raw.seconds }
	elseif t == "reset" or t == "heal" then
		return { type = t }
	elseif t == "message" then
		if type(raw.text) ~= "string" then
			return bad("text")
		end
		return { type = t, text = Protocol.cap(raw.text, 200) }
	elseif t == "event" then
		if not isName(raw.event, 40) then
			return bad("event")
		elseif type(raw.text) ~= "string" then
			return bad("text")
		end
		return { type = t, event = raw.event, text = Protocol.cap(raw.text, 200) }
	end
	return { type = "unknown", name = Protocol.cap(t, 40) }
end

-- Validates one run; returns nil and the reason when it can't play.
function Protocol.run(raw: any, gen: number): (Run?, string?)
	if type(raw) ~= "table" then
		return nil, "run is not an object"
	elseif not isName(raw.id, 32) then
		return nil, "bad id"
	elseif not isName(raw.action, 40) then
		return nil, `run {raw.id}: bad action`
	elseif not isArray(raw.steps) or #raw.steps > Protocol.MAX_STEPS then
		return nil, `run {raw.id}: bad steps`
	end
	local steps = {}
	for i, s in raw.steps do
		steps[i] = Protocol.step(s)
	end
	return {
		id = raw.id,
		action = raw.action,
		gen = gen,
		test = string.sub(raw.action, 1, 5) == "test:",
		steps = steps,
	}, nil
end

-- Validates a decoded message. Returns nil and the reason when it's ignored as a whole.
function Protocol.parse(raw: any): (Message?, string?)
	if type(raw) ~= "table" then
		return nil, "not an object"
	elseif raw.v ~= Protocol.VERSION then
		return nil, "unknown version"
	elseif not isInteger(raw.gen) then
		return nil, "bad gen"
	end
	local message: Message = { gen = raw.gen, stop = raw.stop == true, runs = {}, skipped = {} }
	if isArray(raw.runs) then
		for _, r in raw.runs do
			local run, why = Protocol.run(r, raw.gen)
			if run then
				table.insert(message.runs, run)
			else
				table.insert(message.skipped, why :: string)
			end
		end
	elseif not message.stop and raw.hello ~= true then
		-- A hello only says Tokio is there (PROTOCOL.md, "Hello").
		return nil, "no runs, stop or hello"
	end
	return message, nil
end

-- Decodes MessagingService's Data string with the given JSON decoder (HttpService:JSONDecode in Roblox).
function Protocol.decode(data: any, jsonDecode: (string) -> any): (Message?, string?)
	if type(data) ~= "string" then
		return nil, "data is not a string"
	elseif #data > Protocol.MAX_BYTES then
		return nil, "over 1024 bytes"
	end
	local ok, raw = pcall(jsonDecode, data)
	if not ok then
		return nil, "not JSON"
	end
	return Protocol.parse(raw)
end

return Protocol
