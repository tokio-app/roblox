--!strict
-- The runner: run to the finish; checkpoints keep your place, and you respawn at the last one.
-- Tokio's gifts add obstacles and boosts through the kit and the events below.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Tokio = require(ServerScriptService:WaitForChild("Tokio")) :: any
local Track = require(script.Parent:WaitForChild("Track")) :: any

local RUN_SPEED = 24
local track = Track.get()
local start = track:FindFirstChild("Start") :: BasePart
local checkpoints = track:FindFirstChild("Checkpoints") :: Instance
local finish = track:FindFirstChild("Finish") :: BasePart
local reached: { [Player]: number } = {}

Players.RespawnTime = 1

local function root(player: Player): BasePart?
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Where the player goes back to: the last checkpoint reached, else the start.
local function backTo(player: Player): CFrame
	local cp = checkpoints:FindFirstChild(tostring(reached[player] or 0))
	local at = if cp and cp:IsA("BasePart") then cp.Position else start.Position
	return CFrame.lookAt(at + Vector3.new(0, 4, 0), at + Vector3.new(0, 4, 0) + Track.AHEAD)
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
			if (reached[player] or 0) < n then
				reached[player] = n
			end
		end)
	end
end

local finishing: { [Player]: boolean } = {}
onTouch(finish, function(player)
	if finishing[player] then
		return
	end
	finishing[player] = true
	reached[player] = 0
	task.delay(2, function()
		finishing[player] = nil
		local character = player.Character
		if character then
			character:PivotTo(backTo(player))
		end
	end)
end)

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = RUN_SPEED
	character:WaitForChild("HumanoidRootPart")
	task.defer(function()
		character:PivotTo(backTo(player))
	end)
end

local function onPlayer(player: Player)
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
	reached[player] = nil
	finishing[player] = nil
end)

Tokio.configure({ name = "Runner", spawnAhead = 40, aheadDirection = Track.AHEAD })

Tokio.event("wall", { en = "Wall ahead", es = "Muro adelante" }, function(player: Player, text: string)
	local r = root(player)
	if not r then
		return
	end
	local x = Track.LANES[Track.lane(r.Position.X)]
	local wall = Instance.new("Part")
	wall.Name = "Wall"
	wall.Anchored = true
	wall.Size = Vector3.new(Track.LANE_WIDTH - 1, 5, 1.5)
	-- The root is about 3 studs above the ground: the wall stands on it, low enough to jump.
	wall.CFrame = CFrame.new(x, r.Position.Y - 0.5, r.Position.Z) + Track.AHEAD * 50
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
	wall.Parent = workspace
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
	local lane = Track.lane(r.Position.X)
	local other = (lane - 1 + math.random(1, #Track.LANES - 1)) % #Track.LANES + 1
	character:PivotTo(character:GetPivot() + Vector3.new(Track.LANES[other] - r.Position.X, 0, 0))
end)

Tokio.event("checkpoint", { en = "Back to checkpoint", es = "Volver al punto de control" }, function(player: Player)
	local character = player.Character
	if character then
		character:PivotTo(backTo(player))
	end
end)

Tokio.start()
