--!strict
-- The runner: levels to the finish line, with a checkpoint halfway through each and at its gate.
-- Checkpoints count once you pass them, on the ground or in the air. Falls, lava and leaving the
-- track kill, and you respawn at the last checkpoint. The finish counts a win (kept in a
-- DataStore), sets off fireworks and, a few seconds later, starts the run over. Tokio's gifts add
-- obstacles and boosts through the kit and the events below.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Tokio = require(ServerScriptService:WaitForChild("Tokio")) :: any
local shared = ReplicatedStorage:WaitForChild("Runner")
local Course = require(shared:WaitForChild("Course")) :: any
local Map = require(script.Parent:WaitForChild("Map")) :: any
local Hazards = require(script.Parent:WaitForChild("Hazards")) :: any
local Spawns = require(script.Parent:WaitForChild("Spawns")) :: any

local AHEAD = Vector3.new(0, 0, -1)
local track = Map.get()
local layout = Map.layout()
-- A hand-built map has its own heights: only the generated one is checked for falls.
local generated = track:GetAttribute("Generated") == true
local start = track:FindFirstChild("Start") :: BasePart
local checkpoints = track:FindFirstChild("Checkpoints") :: Instance
local finish = track:FindFirstChild("Finish") :: BasePart

local CELEBRATE = 6 -- seconds of fireworks at the finish before the run starts over
-- A moving hazard's hit takes a third of a runner's health, rounded up, so the third one kills (the
-- user's call). Runners heal fully at each checkpoint; Roblox's slow regeneration is off.
local HIT = 34
-- A runner whose root is this far under the course line (feet about 7 studs under it) and who
-- stands or swims on something there has fallen and hit bottom: they die on the spot, in any level,
-- whatever its terrain. A fall with no bottom ends at Course.DIE.
local BELOW = 4
local AIRBORNE = {
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.Flying] = true,
}

-- Each checkpoint's distance along the run, in order, and the finish's.
local marks: { number } = {}
for _, cp in checkpoints:GetChildren() do
	local n = tonumber(cp.Name)
	if n and cp:IsA("BasePart") then
		marks[n] = -cp.Position.Z
	end
end
local finishAt = -finish.Position.Z

type State = {
	reached: number,
	finished: boolean,
	startedAt: number?,
	sentBack: number,
	dying: boolean,
	hits: { [Instance]: number }, -- when each hazard last hit them
	loaded: boolean, -- their wins came from the DataStore: only then are they saved
	dirty: boolean, -- wins changed since the last save
}
local states: { [Player]: State } = {}

Players.RespawnTime = 1.5

-- To the client: ("start", serverTime), ("gate", n), ("finish", seconds?, wins, celebrateSeconds),
-- ("reset"); to every client: ("fireworks", position).
local remote = Instance.new("RemoteEvent")
remote.Name = "Run"
remote.Parent = shared

-- From the client: ("hit", part), a moving hazard's part touching the runner on their screen
-- (Hits.client). It's a hazard of the course near where the server sees them, once in 0.8 s.
remote.OnServerEvent:Connect(function(player: Player, what: any, part: any)
	if what ~= "hit" or typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return
	end
	if not CollectionService:HasTag(part, "RunnerHit") then
		return
	end
	local s = states[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart")
	if not s or s.dying or s.finished or not humanoid or humanoid.Health <= 0 or not r or not r:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if (r.Position - part.Position).Magnitude > 30 or now - (s.hits[part] or 0) < 0.8 then
		return
	end
	s.hits[part] = now
	humanoid:TakeDamage(HIT)
	if part:GetAttribute("Breaks") then
		local thing = part:FindFirstAncestorWhichIsA("Model")
		if thing then
			thing:Destroy()
		end
	end
end)

local walls = Instance.new("Folder")
walls.Name = "RunnerWalls"
walls.Parent = workspace

local function state(player: Player): State
	local s = states[player]
	if not s then
		s = {
			reached = 0,
			finished = false,
			startedAt = nil :: number?,
			sentBack = 0,
			dying = false,
			hits = {},
			loaded = false,
			dirty = false,
		}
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

-- Wins: the leaderboard's "Wins", kept per player in a DataStore. They load once on join, and
-- nothing is saved until they have, so a failed load never overwrites what's stored. Studio's
-- playtests reach the live game's DataStores, so they keep their own count apart.
local store = DataStoreService:GetDataStore(if RunService:IsStudio() then "RunnerWinsStudio" else "RunnerWins")

local function winsOf(player: Player): IntValue?
	local stats = player:FindFirstChild("leaderstats")
	local count = stats and stats:FindFirstChild("Wins")
	return if count and count:IsA("IntValue") then count else nil
end

local function addWins(player: Player, delta: number)
	local count = winsOf(player)
	if count then
		count.Value = math.max(0, count.Value + delta)
		state(player).dirty = true
	end
end

local function loadWins(player: Player, count: IntValue)
	for try = 1, 3 do
		local ok, stored = pcall(function()
			return store:GetAsync(tostring(player.UserId))
		end)
		local s = states[player]
		if not s then
			return -- they left
		end
		if ok then
			-- Wins counted while it loaded go on top.
			count.Value = math.max(0, (tonumber(stored) or 0) + count.Value)
			s.loaded = true
			return
		end
		warn("[Runner] couldn't load wins:", stored)
		task.wait(2 * try)
	end
end

local function saveWins(player: Player)
	local s, count = states[player], winsOf(player)
	if not (s and s.loaded and s.dirty and count) then
		return
	end
	s.dirty = false
	local ok, err = pcall(function()
		store:SetAsync(tostring(player.UserId), count.Value)
	end)
	if not ok then
		s.dirty = true
		warn("[Runner] couldn't save wins:", err)
	end
end

-- Saved every 15 s when they changed (a key takes a write every 6 s at most), on leaving and on
-- shutdown.
task.spawn(function()
	while true do
		task.wait(15)
		for _, player in Players:GetPlayers() do
			task.spawn(saveWins, player)
		end
	end
end)
game:BindToClose(function()
	local left = 0
	for _, player in Players:GetPlayers() do
		left += 1
		task.spawn(function()
			saveWins(player)
			left -= 1
		end)
	end
	local since = os.clock()
	while left > 0 and os.clock() - since < 20 do
		task.wait(0.1)
	end
end)

-- The finish: a win, fireworks for everyone, and a few seconds later the run starts over.
local function finishRun(player: Player)
	local s = state(player)
	s.finished = true
	local seconds = if s.startedAt then workspace:GetServerTimeNow() - s.startedAt else nil
	addWins(player, 1)
	local count = winsOf(player)
	remote:FireClient(player, "finish", seconds, if count then count.Value else 0, CELEBRATE)
	-- Ahead of the line, where the runner's camera looks.
	remote:FireAllClients("fireworks", finish.Position + AHEAD * 45)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed, humanoid.JumpHeight = 0, 0 -- celebrate at the line, not off the course's end
	end
	task.delay(CELEBRATE, function()
		if states[player] == s and s.finished and player.Parent then
			-- `dying` keeps the old character, still past every line, out of the checks until the
			-- new one stands at the start (onCharacter clears it).
			s.finished, s.reached, s.startedAt, s.dying = false, 0, nil, true
			remote:FireClient(player, "reset")
			player:LoadCharacter()
		end
	end)
end

-- Falls, leaving the track (thrown over a rail, say), checkpoints, the finish and the start line,
-- a few times a second.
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
			local under = Course.surface(layout, d) - r.Position.Y
			local humanoid = r.Parent and r.Parent:FindFirstChildOfClass("Humanoid")
			local hitBottom = under > BELOW and humanoid ~= nil and not AIRBORNE[humanoid:GetState()]
			local out = under > Course.DIE or hitBottom or math.abs(r.Position.X) > Course.OUT
			if generated and os.clock() - s.sentBack > 1 and out then
				die(player)
			elseif not s.dying and not s.finished then
				-- Passing a checkpoint's line counts, on the ground or in the air.
				while marks[s.reached + 1] and d >= marks[s.reached + 1] do
					s.reached += 1
					remote:FireClient(player, "gate", s.reached)
					if humanoid and humanoid.Health > 0 then
						humanoid.Health = humanoid.MaxHealth -- a checkpoint heals
					end
				end
				if d >= finishAt then
					finishRun(player)
				elseif not s.startedAt and d > 0 then
					s.startedAt = workspace:GetServerTimeNow()
					remote:FireClient(player, "start", s.startedAt)
				end
			end
		end
	end
end)

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = Course.SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Course.JUMP
	task.spawn(function()
		-- Everyone runs in Roblox's standard body (the user's call): the course's jumps and blocks
		-- are made for it, and long legs step right over a 3-stud crate.
		local ok, err = pcall(function()
			if not character:IsDescendantOf(workspace) then
				character.AncestryChanged:Wait()
			end
			local desc = humanoid:GetAppliedDescription()
			local scales = { desc.HeightScale, desc.WidthScale, desc.DepthScale, desc.HeadScale, desc.BodyTypeScale, desc.ProportionScale }
			local standard = { 1, 1, 1, 1, 0, 0 }
			for i, v in scales do
				if math.abs(v - standard[i]) > 1e-3 then
					desc.HeightScale, desc.WidthScale, desc.DepthScale, desc.HeadScale = 1, 1, 1, 1
					desc.BodyTypeScale, desc.ProportionScale = 0, 0
					humanoid:ApplyDescription(desc)
					return
				end
			end
		end)
		if not ok then
			warn(`[Runner] standard body for {player.UserId} not applied: {err}`)
		end
	end)
	task.spawn(function()
		-- Roblox's default Health script heals 1% a second: runners heal only at checkpoints, so
		-- three hits always kill.
		local regen = character:WaitForChild("Health", 5)
		if regen and regen:IsA("Script") then
			regen:Destroy()
		end
	end)
	character:WaitForChild("HumanoidRootPart")
	task.defer(function()
		local s = state(player)
		s.sentBack, s.dying = os.clock(), false
		character:PivotTo(backTo(player))
	end)
end

local function onPlayer(player: Player)
	state(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- Roblox shows these on the player list
	local count = Instance.new("IntValue")
	count.Name = "Wins"
	count.Parent = stats
	stats.Parent = player
	task.spawn(loadWins, player, count)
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
	saveWins(player)
	states[player] = nil
end)

Tokio.configure({
	name = "Runner",
	spawnAhead = 40,
	aheadDirection = AHEAD,
	onSpawn = Spawns.start(track, layout, { effect = Tokio.effect }),
})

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

Tokio.event("add_win", { en = "Add a win", es = "Sumar una victoria" }, function(player: Player)
	addWins(player, 1)
end)

Tokio.event("remove_win", { en = "Remove a win", es = "Quitar una victoria" }, function(player: Player)
	addWins(player, -1)
end)

-- Viewers' own hits: a third of the runner's health, like a hazard's, and a knock back.
Tokio.event("hit", { en = "Take a hit", es = "Recibir un golpe" }, function(player: Player)
	local s = states[player]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if s and not s.finished and not s.dying and humanoid and humanoid.Health > 0 then
		Tokio.push(player, Vector3.new(0, 38, 50))
		humanoid:TakeDamage(HIT)
	end
end)

-- Jumps at 40% for 6 s: too low for walls and gaps until it wears off.
Tokio.event("heavy_feet", { en = "Heavy feet", es = "Pies de plomo" }, function(player: Player)
	Tokio.effect(player, "heavy_feet", 6, { jump = 0.4 })
end)

Tokio.start()

Hazards.start(track, { die = die, push = Tokio.push, effect = Tokio.effect })
