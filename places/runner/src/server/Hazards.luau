--!strict
-- Runs the map's moving and hazard parts in a game, found by their `Hazard` attribute (Build.luau
-- sets them; a map saved from Studio keeps them): platforms that move, swinging blades, sweeper
-- bars, crumbling tiles, lava and creeks, cacti that bounce you and sliding sand, rolling boulders
-- and barrels, cannonballs, laser gates, bounce pads and caramel.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Hazards = {}

export type Hooks = {
	die: (Player, number?) -> (), -- kills, after that many seconds if given; respawns at the checkpoint
	push: (Player, Vector3) -> (),
	effect: (Player, string, number, { [string]: number }) -> (), -- the kit's Tokio.effect
}

type Swinging = { parts: { { part: BasePart, offset: CFrame } }, blade: BasePart?, model: Model }
-- Rollers and cannonballs (Build.luau's `shuttle`) and laser gates.
type Shuttle = {
	from: Vector3,
	to: Vector3,
	period: number,
	move: number,
	phase: number,
	roll: number?,
	rise: number,
	parts: { { part: BasePart, offset: CFrame, shown: number } },
	body: BasePart?,
	shown: boolean,
}
type Laser = { zone: BasePart, beams: { BasePart }, period: number, on: number, warn: number, phase: number, look: number }

local COOLDOWN = 0.8

-- The moving parts that hit (swing blades, sweeper bars, rollers and cannonballs) are judged on the
-- runner's own screen, by Hits.client: the server's view of a runner trails it, so a boulder could
-- pass through them here. Tagged, with the kind of knock they give.
local function mark(part: BasePart?, kind: string)
	if part then
		part:SetAttribute("Hit", kind)
		CollectionService:AddTag(part, "RunnerHit")
	end
end

local function playerOf(hit: BasePart): Player?
	return Players:GetPlayerFromCharacter(hit.Parent)
end

local function roots(): { [Player]: BasePart }
	local list = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			list[p] = r
		end
	end
	return list
end

function Hazards.start(track: Instance, hooks: Hooks)
	local last: { [any]: { [Player]: number } } = {}
	-- Once per player per thing every COOLDOWN seconds.
	local function ready(thing: any, player: Player): boolean
		local now = os.clock()
		local seen = last[thing] or {}
		last[thing] = seen
		if seen[player] and now - seen[player] < COOLDOWN then
			return false
		end
		seen[player] = now
		return true
	end

	local movers: { { part: BasePart, origin: CFrame, axis: Vector3, travel: number, period: number, phase: number } } = {}
	local swings: { Swinging } = {}
	local sweepers: { Swinging } = {}
	local shuttles: { Shuttle } = {}
	local lasers: { Laser } = {}

	-- Every part but `center` turns with `frame`; the one named `hit` knocks players.
	local function swinging(model: Model, center: BasePart, frame: CFrame, hit: string): Swinging
		local s: Swinging = { parts = {}, blade = nil, model = model }
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p ~= center then
				table.insert(s.parts, { part = p, offset = frame:ToObjectSpace(p.CFrame) })
				if p.Name == hit then
					s.blade = p
				end
			end
		end
		return s
	end

	for _, d in track:GetDescendants() do
		local kind = d:GetAttribute("Hazard")
		if kind == nil then
			continue
		end
		if kind == "mover" and d:IsA("BasePart") then
			table.insert(movers, {
				part = d,
				origin = d.CFrame,
				axis = if d:GetAttribute("Axis") == "y" then Vector3.yAxis else Vector3.xAxis,
				travel = tonumber(d:GetAttribute("Travel")) or 8,
				period = tonumber(d:GetAttribute("Period")) or 4,
				phase = tonumber(d:GetAttribute("Phase")) or 0,
			})
		elseif kind == "swing" and d:IsA("Model") then
			local pivot = d:FindFirstChild("Pivot")
			if pivot and pivot:IsA("BasePart") then
				local s = swinging(d, pivot, pivot.CFrame, "Blade")
				table.insert(swings, s)
				mark(s.blade, "swing")
			end
		elseif kind == "sweeper" and d:IsA("Model") then
			local hub = d:FindFirstChild("Hub")
			if hub and hub:IsA("BasePart") then
				local s = swinging(d, hub, CFrame.new(hub.Position), "Bar")
				table.insert(sweepers, s)
				mark(s.blade, "sweeper")
			end
		elseif (kind == "lava" or kind == "water") and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					-- On touch, both: a jump out of the water must not buy time (the user's call).
					hooks.die(player)
				end
			end)
		elseif kind == "bumper" and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					hooks.push(player, Vector3.new(0, 40, 55)) -- up and back the way they came (+Z)
				end
			end)
		elseif kind == "drift" and d:IsA("BasePart") then
			-- An anchored part with a velocity carries what stands on it, like a conveyor.
			d.AssemblyLinearVelocity = Vector3.new(tonumber(d:GetAttribute("Drift")) or 0, 0, 0)
		elseif kind == "crumble" and d:IsA("BasePart") then
			local color, busy = d.Color, false
			d.Touched:Connect(function(hit)
				if busy or not playerOf(hit) then
					return
				end
				busy = true
				TweenService:Create(d, TweenInfo.new(0.5), { Color = Color3.fromRGB(255, 120, 40) }):Play()
				task.delay(0.55, function()
					d.CanCollide = false
					d.Transparency = 0.85
					task.delay(3, function()
						d.CanCollide = true
						d.Transparency = 0
						d.Color = color
						busy = false
					end)
				end)
			end)
		elseif kind == "bounce" and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					hooks.push(player, Vector3.new(0, tonumber(d:GetAttribute("Launch")) or 90, 0))
				end
			end)
		elseif kind == "sticky" and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					hooks.effect(player, "caramel", 1, { walk = 0.5 }) -- each touch keeps it on a second more
				end
			end)
		elseif kind == "shuttle" and d:IsA("Model") then
			local from, to = d:GetAttribute("From"), d:GetAttribute("To")
			if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
				local s: Shuttle = {
					from = from,
					to = to,
					period = tonumber(d:GetAttribute("Period")) or 3,
					move = tonumber(d:GetAttribute("Move")) or 1,
					phase = tonumber(d:GetAttribute("Phase")) or 0,
					roll = tonumber(d:GetAttribute("Roll")),
					rise = tonumber(d:GetAttribute("Rise")) or 0,
					parts = {},
					body = nil,
					shown = true,
				}
				local start = CFrame.new(from)
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") then
						table.insert(s.parts, { part = p, offset = start:ToObjectSpace(p.CFrame), shown = p.Transparency })
						if p.Name == "Body" then
							s.body = p
						end
					end
				end
				table.insert(shuttles, s)
				mark(s.body, "roller")
			end
		elseif kind == "laser" and d:IsA("Model") then
			local zone = d:FindFirstChild("Zone")
			if zone and zone:IsA("BasePart") then
				local beams = {}
				for _, p in d:GetChildren() do
					if p.Name == "Beam" and p:IsA("BasePart") then
						table.insert(beams, p)
					end
				end
				table.insert(lasers, {
					zone = zone,
					beams = beams,
					period = tonumber(d:GetAttribute("Period")) or 2.4,
					on = tonumber(d:GetAttribute("On")) or 1,
					warn = tonumber(d:GetAttribute("Warn")) or 0.6,
					phase = tonumber(d:GetAttribute("Phase")) or 0,
					look = -1,
				})
			end
		end
	end

	-- Whether a root is inside `part`'s box grown by the character's size.
	local function touching(part: BasePart, root: BasePart): boolean
		local p = part.CFrame:PointToObjectSpace(root.Position)
		local s = part.Size
		return math.abs(p.X) < s.X / 2 + 1.2 and math.abs(p.Y) < s.Y / 2 + 2.6 and math.abs(p.Z) < s.Z / 2 + 1.2
	end

	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, m in movers do
			local w = 2 * math.pi / m.period
			local a = w * t + 2 * math.pi * m.phase
			m.part.CFrame = m.origin + m.axis * (m.travel * math.sin(a))
			m.part.AssemblyLinearVelocity = m.axis * (m.travel * w * math.cos(a))
		end
		for _, s in swings do
			local model = s.model
			local pivot = model:FindFirstChild("Pivot") :: BasePart
			local amplitude = math.rad(tonumber(model:GetAttribute("Angle")) or 60)
			local w = 2 * math.pi / (tonumber(model:GetAttribute("Period")) or 3)
			local a = w * t + 2 * math.pi * (tonumber(model:GetAttribute("Phase")) or 0)
			local frame = pivot.CFrame * CFrame.Angles(0, 0, amplitude * math.sin(a))
			for _, p in s.parts do
				p.part.CFrame = frame * p.offset
			end
		end
		for _, s in sweepers do
			local hub = s.model:FindFirstChild("Hub") :: BasePart
			local period = tonumber(s.model:GetAttribute("Period")) or 3
			local frame = CFrame.new(hub.Position) * CFrame.Angles(0, 2 * math.pi * t / period, 0)
			for _, p in s.parts do
				p.part.CFrame = frame * p.offset
			end
		end
	end)

	-- Rollers and cannonballs on their way, and laser gates on, blinking or off.
	RunService.Heartbeat:Connect(function()
		if #shuttles == 0 and #lasers == 0 then
			return
		end
		local t = os.clock()
		local players = roots()
		for _, s in shuttles do
			local k = (t / s.period + s.phase) % 1
			local shown = k < s.move
			if shown ~= s.shown then
				s.shown = shown
				for _, p in s.parts do
					p.part.Transparency = if shown then p.shown else 1
				end
				if s.body then
					s.body:SetAttribute("Off", not shown) -- out of the way: no hits
				end
			end
			if not shown then
				continue
			end
			local u = k / s.move
			local roll, along, drop = s.roll, u, 0
			if roll and s.rise > 0 then
				-- Straight up out of its hole at the far end, then rolling, then straight down into the
				-- one at the near end: moving along under the floor, it would show through it.
				local e = s.rise
				along = math.clamp((u - e) / (1 - 2 * e), 0, 1)
				drop = 2 * roll * math.max(0, 1 - u / e, (u - 1 + e) / e)
			end
			local frame = CFrame.new(s.from:Lerp(s.to, along) - Vector3.new(0, drop, 0))
			if roll then
				-- Rolling on the ground: turning about the axis across its way.
				frame *= CFrame.fromAxisAngle(Vector3.yAxis:Cross((s.to - s.from).Unit), (s.to - s.from).Magnitude * along / roll)
			end
			for _, p in s.parts do
				p.part.CFrame = frame * p.offset
			end
		end
		for _, l in lasers do
			local k = ((t / l.period + l.phase) % 1) * l.period -- seconds into its round
			local on = k < l.on
			local look = if on then 0 elseif k > l.period - l.warn then (if math.floor(t * 8) % 2 == 0 then 0.2 else 0.85) else 0.9
			if look ~= l.look then
				l.look = look
				for _, b in l.beams do
					b.Transparency = look
				end
			end
			-- A tenth of a second's grace once they light, for what the server sees late.
			if on and k > 0.1 then
				for player, root in players do
					if touching(l.zone, root) and ready(l.zone, player) then
						hooks.die(player)
					end
				end
			end
		end
	end)
end

return Hazards
