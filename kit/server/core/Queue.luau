--!strict
-- One player's runs: the same action plays in order, different actions side by side, and a
-- stop drops runs older than its gen (PROTOCOL.md, "Stop"). Pure Luau: the caller injects
-- `spawn` (task.spawn in Roblox) and `play`, which may yield and checks `stopped` at its gaps.

local Queue = {}
Queue.__index = Queue

type Run = { id: string, action: string, gen: number }
type Lane = { runs: { any }, busy: boolean }

export type Queue = typeof(setmetatable(
	{} :: {
		_spawn: (() -> ()) -> (),
		_play: (run: any, stopped: () -> boolean) -> (),
		_lanes: { [string]: Lane },
		_closed: boolean,
		stopGen: number?,
	},
	Queue
))

function Queue.new(spawn: (() -> ()) -> (), play: (run: any, stopped: () -> boolean) -> ()): Queue
	return setmetatable({ _spawn = spawn, _play = play, _lanes = {}, _closed = false, stopGen = nil }, Queue)
end

function Queue._old(self: Queue, run: Run): boolean
	return self._closed or (self.stopGen ~= nil and run.gen < self.stopGen)
end

function Queue._work(self: Queue, action: string, lane: Lane)
	lane.busy = true
	self._spawn(function()
		while #lane.runs > 0 do
			local run = table.remove(lane.runs, 1)
			if not self:_old(run) then
				self._play(run, function()
					return self:_old(run)
				end)
			end
		end
		lane.busy = false
		if self._lanes[action] == lane then
			self._lanes[action] = nil
		end
	end)
end

-- Queues a message's runs. Returns how many were dropped for an old gen.
function Queue.push(self: Queue, runs: { any }): number
	local dropped = 0
	local touched: { [string]: Lane } = {}
	for _, run in runs do
		if self:_old(run) then
			dropped += 1
		else
			local lane = self._lanes[run.action]
			if not lane then
				lane = { runs = {}, busy = false }
				self._lanes[run.action] = lane
			end
			table.insert(lane.runs, run)
			touched[run.action] = lane
		end
	end
	for action, lane in touched do
		if not lane.busy then
			self:_work(action, lane)
		end
	end
	return dropped
end

-- Keeps the largest stop gen and drops queued runs below it. Playing ones stop at their next gap.
function Queue.stop(self: Queue, gen: number)
	if self.stopGen == nil or gen > self.stopGen then
		self.stopGen = gen
	end
	for _, lane in self._lanes do
		for i = #lane.runs, 1, -1 do
			if self:_old(lane.runs[i]) then
				table.remove(lane.runs, i)
			end
		end
	end
end

-- The player left: nothing more plays.
function Queue.close(self: Queue)
	self._closed = true
	for _, lane in self._lanes do
		table.clear(lane.runs)
	end
end

function Queue.queued(self: Queue): number
	local n = 0
	for _, lane in self._lanes do
		n += #lane.runs
	end
	return n
end

return Queue
