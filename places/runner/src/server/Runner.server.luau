--!strict
-- The runner: five levels to the finish; each level's gate keeps your place, and falls, lava and
-- respawns send you back to the last one. Tokio's gifts add obstacles and boosts through the kit
-- and the events below.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Tokio = require(ServerScriptService:WaitForChild("Tokio")) :: any
local shared = ReplicatedStorage:WaitForChild("Runner")
local Course = require(shared:WaitForChild("Course")) :: any
local Map = require(script.Parent:WaitForChild("Map")) :: any
local Hazards = require(script.Parent:WaitForChild("Hazards")) :: any

local AHEAD = Vector3.new(0, 0, -1)
local track = Map.get()
local layout = Map.layout()
-- A hand-built map has its own heights: only the generated one is checked for falls.
local generated = track:GetAttribute("Generated") == true
local start = track:FindFirstChild("Start") :: BasePart
local checkpoints = track:FindFirstChild("Checkpoints") :: Instance
local finish = track:FindFirstChild("Finish") :: BasePart

type State = { reached: number, finished: boolean, startedAt: number?, sentBack: number, dying: boolean }
local states: { [Player]: State } = {}

Players.RespawnTime = 1.5

-- To the client: ("start", serverTime), ("gate", n), ("finish", seconds?), ("reset").
-- From it: ("again") after the finish.
local remote = Instance.new("RemoteEvent")
remote.Name = "Run"
remote.Parent = shared

local walls = Instance.new("Folder")
walls.Name = "RunnerWalls"
walls.Parent = workspace

local function state(player: Player): State
	local s = states[player]
	if not s then
		s = { reached = 0, finished = false, startedAt = nil :: number?, sentBack = 0, dying = false }
		states[player] = s
	end
	return s
end

local function root(player: Player): BasePart?
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Where the player goes back to: the finish once there, else the last checkpoint reached, else the start.
local function backTo(player: Player): CFrame
	local s = state(player)
	local cp = checkpoints:FindFirstChild(tostring(s.reached))
	local at = if s.finished then finish.Position elseif cp and cp:IsA("BasePart") then cp.Position else start.Position
	return CFrame.lookAt(at + Vector3.new(0, 4, 0), at + Vector3.new(0, 4, 0) + AHEAD)
end

local function sendBack(player: Player)
	local character = player.Character
	if character then
		state(player).sentBack = os.clock()
		character:PivotTo(backTo(player))
		local r = root(player)
		if r then
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

-- Kills the runner, `after` seconds from now if given, once per life: they respawn at backTo.
local function die(player: Player, after: number?)
	local s = state(player)
	local character = player.Character
	if s.dying or not character then
		return
	end
	s.dying = true
	task.delay(after or 0, function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if player.Character == character and humanoid and humanoid.Health > 0 then
			humanoid.Health = 0
		end
	end)
end

local function onTouch(part: BasePart, fn: (Player) -> ())
	part.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then
			fn(player)
		end
	end)
end

for _, cp in checkpoints:GetChildren() do
	local n = tonumber(cp.Name)
	if n and cp:IsA("BasePart") then
		onTouch(cp, function(player)
			local s = state(player)
			if not s.finished and s.reached < n then
				s.reached = n
				remote:FireClient(player, "gate", n)
			end
		end)
	end
end

onTouch(finish, function(player)
	local s = state(player)
	if s.finished then
		return
	end
	s.finished = true
	local seconds = if s.startedAt then workspace:GetServerTimeNow() - s.startedAt else nil
	remote:FireClient(player, "finish", seconds)
end)

remote.OnServerEvent:Connect(function(player, what)
	local s = state(player)
	if what == "again" and s.finished then
		s.finished, s.reached, s.startedAt = false, 0, nil
		sendBack(player)
		remote:FireClient(player, "reset")
	end
end)

-- Falls, leaving the track (thrown over a rail, say) and the start line, a few times a second.
task.spawn(function()
	while true do
		task.wait(0.15)
		for _, player in Players:GetPlayers() do
			local r = root(player)
			local s = states[player]
			if not r or not s then
				continue
			end
			local d = -r.Position.Z
			local out = r.Position.Y < Course.surface(layout, d) - Course.DIE or math.abs(r.Position.X) > Course.OUT
			if generated and os.clock() - s.sentBack > 1 and out then
				die(player)
			elseif not s.startedAt and not s.finished and d > 0 then
				s.startedAt = workspace:GetServerTimeNow()
				remote:FireClient(player, "start", s.startedAt)
			end
		end
	end
end)

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = Course.SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Course.JUMP
	character:WaitForChild("HumanoidRootPart")
	task.defer(function()
		local s = state(player)
		s.sentBack, s.dying = os.clock(), false
		character:PivotTo(backTo(player))
	end)
end

local function onPlayer(player: Player)
	state(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

Tokio.configure({ name = "Runner", spawnAhead = 40, aheadDirection = AHEAD })

Tokio.event("wall", { en = "Wall ahead", es = "Muro adelante" }, function(player: Player, text: string)
	local r = root(player)
	if not r then
		return
	end
	-- In the runner's lane on the ground ahead; a little nearer or further when that's a gap.
	local x, z, ground = 0, 0, nil
	for _, ahead in Course.WALL_AHEAD do
		local wx, wd = Course.wallSpot(r.Position.X, -r.Position.Z, ahead)
		x, z = wx, -wd
		ground = Tokio.ground(Vector3.new(x, r.Position.Y, z), { walls })
		if ground then
			break
		end
	end
	if not ground then
		return
	end
	local wall = Instance.new("Part")
	wall.Name = "Wall"
	wall.Anchored = true
	wall.Size = Vector3.new(Course.LANE_WIDTH - 1, 5, 1.5) -- low enough to jump
	wall.CFrame = CFrame.new(x, Course.standY(ground, 5), z)
	wall.Color = Color3.fromRGB(161, 98, 76)
	wall.Material = Enum.Material.Brick
	if text ~= "" then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- the side that faces the runner
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(241, 245, 249)
		label.Text = text
		label.Parent = gui
		gui.Parent = wall
	end
	wall.Parent = walls
	Debris:AddItem(wall, 20)
end)

Tokio.event("slow_motion", { en = "Slow motion", es = "Cámara lenta" }, function(player: Player)
	Tokio.effect(player, "slow_motion", 5, { walk = 0.4 })
end)

Tokio.event("swap_lanes", { en = "Swap lanes", es = "Cambio de carril" }, function(player: Player)
	local r = root(player)
	local character = player.Character
	if not r or not character then
		return
	end
	-- Only to a lane with ground under it at about the same height, never off a bridge.
	local lane = Course.lane(r.Position.X)
	local options = {}
	for i, x in Course.LANES do
		local ground = if i ~= lane then Tokio.ground(Vector3.new(x, r.Position.Y, r.Position.Z), { walls }) else nil
		if ground and math.abs(ground - (r.Position.Y - 3)) < 6 then
			table.insert(options, x)
		end
	end
	if #options > 0 then
		local x = options[math.random(1, #options)]
		character:PivotTo(character:GetPivot() + Vector3.new(x - r.Position.X, 0, 0))
	end
end)

Tokio.event("checkpoint", { en = "Back to checkpoint", es = "Volver al punto de control" }, function(player: Player)
	sendBack(player)
end)

Tokio.start()

Hazards.start(track, { die = die, push = Tokio.push })
