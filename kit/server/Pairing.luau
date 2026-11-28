--!strict
-- "Pair with Tokio" (PROTOCOL.md, "Pairing"): a fresh code per press, written to `tokio-pair`.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")

local PairCode = require(script.Parent.core.PairCode)

local Pairing = {}

Pairing.ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
Pairing.EXPIRY = 600
Pairing.COOLDOWN = 5 -- seconds between presses, per player

local rng = Random.new()

function Pairing.code(): string
	local chars = table.create(6)
	for i = 1, 6 do
		local n = rng:NextInteger(1, #Pairing.ALPHABET)
		chars[i] = string.sub(Pairing.ALPHABET, n, n)
	end
	return table.concat(chars)
end

function Pairing.start(remotes: Instance)
	local map = MemoryStoreService:GetSortedMap("tokio-pair")
	local codes: { [Player]: string } = {}
	local pressed: { [Player]: number } = {}
	local shown: { [Player]: PairCode.PairCode } = {}

	-- Tells the client its code was "paired" or has "expired", so the panel can step aside.
	local state = Instance.new("RemoteEvent")
	state.Name = "PairState"
	state.Parent = remotes

	local remote = Instance.new("RemoteFunction")
	remote.Name = "Pair"
	-- shortcut: a code another player holds is overwritten (1 in 10^9 per press); use UpdateAsync if it ever matters.
	remote.OnServerInvoke = function(player: Player): any
		local now = os.clock()
		if pressed[player] and now - pressed[player] < Pairing.COOLDOWN then
			return { error = "wait" }
		end
		pressed[player] = now
		local code = Pairing.code()
		local ok, err = pcall(function()
			map:SetAsync(code, { v = 1, userId = player.UserId, name = player.Name }, Pairing.EXPIRY)
		end)
		if not ok then
			warn(`[Tokio] pairing code for {player.UserId} not saved: {err}`)
			return { error = "failed" }
		end
		local old = codes[player]
		codes[player] = code
		local p = shown[player] or PairCode.new(Pairing.EXPIRY)
		shown[player] = p
		p:show(code, os.clock())
		if old then
			task.spawn(function()
				pcall(function()
					map:RemoveAsync(old)
				end)
			end)
		end
		return { code = code, seconds = Pairing.EXPIRY }
	end
	remote.Parent = remotes

	Players.PlayerRemoving:Connect(function(player)
		-- The code stays until it expires: the streamer may type it after leaving.
		codes[player] = nil
		pressed[player] = nil
		shown[player] = nil
	end)

	-- While a code is on screen, read its item every few seconds: the relay deletes it on pairing.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, p in shown do
				local what, code, token = p:step(os.clock())
				if what == "expired" then
					state:FireClient(player, "expired")
				elseif what == "check" then
					task.spawn(function()
						local ok, item = pcall(function()
							return map:GetAsync(code :: string)
						end)
						local outcome = p:result(token :: number, if ok then item ~= nil else nil, os.clock())
						if outcome and shown[player] == p then
							state:FireClient(player, outcome)
						end
					end)
				end
			end
		end
	end)
end

return Pairing
