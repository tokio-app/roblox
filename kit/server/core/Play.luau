--!strict
-- Plays one run's steps through hooks and builds its results (PROTOCOL.md, "Heartbeat and
-- results"). Pure Luau: Roblox's side passes the hooks that act on the character.

local Play = {}

Play.SPAWN_GAP_MS = 250
Play.MAX_RESULTS = 10

export type Result = { ok: boolean, code: string?, params: { [string]: any }? }
export type Entry = { id: string, steps: { Result } }
export type Hooks = {
	-- One spawned copy (`index` from 1) or one instant step; nil means it went fine.
	spawn: (step: any, index: number) -> Result?,
	step: (step: any) -> Result?,
	sleep: (ms: number) -> (),
	stopped: () -> boolean,
	log: (message: string) -> (),
}

local OK: Result = { ok = true }

function Play.fail(code: string, params: { [string]: any }?): Result
	return { ok = false, code = code, params = params }
end

local function call(hooks: Hooks, fn: (...any) -> Result?, ...: any): Result
	local ok, result = pcall(fn, ...)
	if not ok then
		hooks.log(tostring(result))
		return Play.fail("failed")
	end
	return result or OK
end

local function one(step: any, hooks: Hooks): (Result, boolean)
	if step.type == "bad" then
		return Play.fail("bad_value", { field = step.field }), false
	elseif step.type == "unknown" then
		return Play.fail("unknown_step", { type = step.name }), false
	elseif step.type ~= "spawn" then
		return call(hooks, hooks.step, step), false
	end
	for i = 1, step.amount do
		if i > 1 then
			if hooks.stopped() then
				return OK, true
			end
			hooks.sleep(Play.SPAWN_GAP_MS)
			if hooks.stopped() then
				return OK, true
			end
		end
		local result = call(hooks, hooks.spawn, step, i)
		if not result.ok then
			return result, false
		end
	end
	return OK, false
end

-- Plays the run. Returns one result per step played, and whether a stop cut it short.
function Play.run(run: any, hooks: Hooks): ({ Result }, boolean)
	local results: { Result } = {}
	for i, step in run.steps do
		if i > 1 and hooks.stopped() then
			return results, true
		end
		local result, stopped = one(step, hooks)
		-- A live run skips a missing event quietly; only tests report it.
		if not run.test and result.code == "unknown_event" then
			result = OK
		end
		table.insert(results, result)
		if stopped then
			return results, true
		end
	end
	return results, false
end

function Play.failed(results: { Result }): boolean
	for _, r in results do
		if not r.ok then
			return true
		end
	end
	return false
end

-- Adds a run to the list the heartbeat carries when it's a test or failed. Returns whether it did.
function Play.record(list: { Entry }, run: any, results: { Result }): boolean
	if not run.test and not Play.failed(results) then
		return false
	end
	table.insert(list, { id = run.id, steps = results })
	while #list > Play.MAX_RESULTS do
		table.remove(list, 1)
	end
	return true
end

return Play
