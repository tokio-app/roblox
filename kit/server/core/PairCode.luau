--!strict
-- One player's pairing code on screen: shown, then paired, expired or replaced (PROTOCOL.md,
-- "Pairing"). The relay deletes the code's item when a Tokio install pairs with it, so an item
-- gone before its expiry means paired. Pure Luau: the caller reads the item and passes the time.

local PairCode = {}
PairCode.__index = PairCode

PairCode.EVERY = 2 -- seconds between reads of the item
PairCode.MARGIN = 3 -- an item gone this close to its expiry has expired, not paired

export type Outcome = "paired" | "expired"

export type PairCode = typeof(setmetatable(
	{} :: {
		expiry: number,
		code: string?,
		at: number,
		token: number,
		checking: boolean,
		checked: number,
	},
	PairCode
))

function PairCode.new(expiry: number): PairCode
	return setmetatable({ expiry = expiry, code = nil, at = 0, token = 0, checking = false, checked = 0 }, PairCode)
end

-- A new code on screen; it replaces the old one, whose reads still out are ignored.
function PairCode.show(self: PairCode, code: string, now: number)
	self.token += 1
	self.code, self.at, self.checking, self.checked = code, now, false, now
end

-- No code on screen any more (the player left).
function PairCode.clear(self: PairCode)
	self.token += 1
	self.code, self.checking = nil, false
end

-- What to do at `now`: "expired" (the code is cleared), "check" with the code and a token to
-- pass back to `result` (one read at a time), or nil.
function PairCode.step(self: PairCode, now: number): ("expired" | "check" | nil, string?, number?)
	local code = self.code
	if not code then
		return nil, nil, nil
	end
	if now >= self.at + self.expiry then
		self:clear()
		return "expired", nil, nil
	end
	if self.checking or now - self.checked < PairCode.EVERY then
		return nil, nil, nil
	end
	self.checking, self.checked = true, now
	return "check", code, self.token
end

-- A read's answer: `exists` is whether the item is still there, nil when the read failed.
function PairCode.result(self: PairCode, token: number, exists: boolean?, now: number): Outcome?
	if token ~= self.token or not self.code then
		return nil -- replaced or cleared while the read was out
	end
	self.checking, self.checked = false, now
	if exists ~= false then
		return nil
	end
	local outcome: Outcome = if now >= self.at + self.expiry - PairCode.MARGIN then "expired" else "paired"
	self:clear()
	return outcome
end

return PairCode
