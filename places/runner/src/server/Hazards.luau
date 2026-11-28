--!strict
-- Runs the map's moving and hazard parts in a game, found by their `Hazard` attribute (Build.luau
-- sets them; a map saved from Studio keeps them): platforms that move, swinging blades, sweeper
-- bars, crumbling tiles, lava and creeks, cacti that bounce you and sliding sand.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Hazards = {}

export type Hooks = {
	die: (Player, number?) -> (), -- kills, after that many seconds if given; respawns at the checkpoint
	push: (Player, Vector3) -> (),
}

type Swinging = { parts: { { part: BasePart, offset: CFrame } }, blade: BasePart?, model: Model }

local COOLDOWN = 0.8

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
				table.insert(swings, swinging(d, pivot, pivot.CFrame, "Blade"))
			end
		elseif kind == "sweeper" and d:IsA("Model") then
			local hub = d:FindFirstChild("Hub")
			if hub and hub:IsA("BasePart") then
				table.insert(sweepers, swinging(d, hub, CFrame.new(hub.Position), "Bar"))
			end
		elseif (kind == "lava" or kind == "water") and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					-- Lava burns at once; water lets the splash show before you drown.
					hooks.die(player, if kind == "water" then 0.8 else nil)
				end
			end)
		elseif kind == "bumper" and d:IsA("BasePart") then
			d.Touched:Connect(function(hit)
				local player = playerOf(hit)
				if player and ready(d, player) then
					hooks.push(player, Vector3.new(0, 28, 40)) -- up and back the way they came (+Z)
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
		if #swings == 0 and #sweepers == 0 then
			return
		end
		local players = roots()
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
			local blade = s.blade
			if blade then
				-- Pushed the way the blade moves: across the track.
				local side = if math.cos(a) > 0 then 1 else -1
				for player, root in players do
					if touching(blade, root) and ready(blade, player) then
						hooks.push(player, Vector3.new(side * 45, 30, 0))
					end
				end
			end
		end
		for _, s in sweepers do
			local hub = s.model:FindFirstChild("Hub") :: BasePart
			local period = tonumber(s.model:GetAttribute("Period")) or 3
			local frame = CFrame.new(hub.Position) * CFrame.Angles(0, 2 * math.pi * t / period, 0)
			for _, p in s.parts do
				p.part.CFrame = frame * p.offset
			end
			local bar = s.blade
			if bar then
				for player, root in players do
					if touching(bar, root) and ready(bar, player) then
						local away = root.Position - hub.Position
						away = Vector3.new(away.X, 0, away.Z)
						away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
						hooks.push(player, away * 30 + Vector3.new(0, 32, 0))
					end
				end
			end
		end
	end)
end

return Hazards
