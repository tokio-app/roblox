--!strict
-- Hits from the course's moving hazards (swing blades, sweeper bars, rollers and cannonballs),
-- judged here, on the runner's own screen: the server's view of a runner trails it, so a boulder
-- could pass right through them there. A hit knocks the runner at once, hard enough to feel, and
-- tells the server, which takes a third of their health (Runner.server: the third hit kills).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local remote = ReplicatedStorage:WaitForChild("Runner"):WaitForChild("Run") :: RemoteEvent
local player = Players.LocalPlayer

local COOLDOWN = 0.8 -- one hit per hazard in this long, as the server counts them
local parts: { [BasePart]: boolean } = {} -- tagged by Hazards.luau, as they stream in
local was: { [BasePart]: Vector3 } = {} -- each part's position last frame: which way it moves
local last: { [BasePart]: number } = {}

local function add(i: Instance)
	if i:IsA("BasePart") then
		parts[i] = true
	end
end
for _, i in CollectionService:GetTagged("RunnerHit") do
	add(i)
end
CollectionService:GetInstanceAddedSignal("RunnerHit"):Connect(add)
CollectionService:GetInstanceRemovedSignal("RunnerHit"):Connect(function(i: Instance)
	if i:IsA("BasePart") then
		parts[i], was[i], last[i] = nil, nil, nil
	end
end)

-- Whether the root is inside the part's box grown by a character's size (as in Hazards.luau).
local function touching(part: BasePart, root: BasePart): boolean
	local p = part.CFrame:PointToObjectSpace(root.Position)
	local s = part.Size
	return math.abs(p.X) < s.X / 2 + 1.2 and math.abs(p.Y) < s.Y / 2 + 2.6 and math.abs(p.Z) < s.Z / 2 + 1.2
end

-- The knock: a blade sends you across the track the way it swings, a sweeper away from its hub, a
-- roller or cannonball back the way you came.
local function knock(part: BasePart, root: BasePart, moved: Vector3): Vector3
	local kind = part:GetAttribute("Hit")
	if kind == "swing" then
		return Vector3.new(if moved.X >= 0 then 55 else -55, 38, 0)
	elseif kind == "sweeper" then
		local hub = part.Parent and part.Parent:FindFirstChild("Hub")
		local away = if hub and hub:IsA("BasePart") then root.Position - hub.Position else Vector3.zAxis
		away = Vector3.new(away.X, 0, away.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		return away * 50 + Vector3.new(0, 38, 0)
	end
	local push = part.Parent and part.Parent:GetAttribute("Push")
	return if typeof(push) == "Vector3" then push else Vector3.new(0, 38, 50)
end

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	for part in parts do
		local at = part.Position
		local moved = at - (was[part] or at)
		was[part] = at
		if root and humanoid and humanoid.Health > 0 and not part:GetAttribute("Off") then
			if now - (last[part] or 0) > COOLDOWN and touching(part, root) then
				last[part] = now
				-- Off the ground at once, so the humanoid doesn't brake the knock away.
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				root.AssemblyLinearVelocity = knock(part, root, moved)
				remote:FireServer("hit", part)
			end
		end
	end
end)
