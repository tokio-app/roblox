--!strict
-- The built-in steps, played on the target player's character (PROTOCOL.md, "Steps").

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

local Effects = require(script.Parent.Effects)
local Play = require(script.Parent.core.Play)
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("Tokio"):WaitForChild("Theme"))

local Steps = {}

export type Context = {
	config: {
		spawnAhead: number,
		aheadDirection: Vector3?,
		spawnLifetime: number,
		onSpawn: ((Player, Instance, string) -> ())?,
	},
	events: { [string]: { handler: (Player, string) -> () } },
	message: RemoteEvent,
	push: RemoteEvent,
}

local rng = Random.new()

-- Every text from Tokio goes through Roblox's filter as coming from the target player. A failure shows nothing.
function Steps.filter(text: string, userId: number): string
	if text == "" then
		return ""
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and type(result) == "string" then result else ""
end

local function body(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return character, humanoid, root
end

local function folder(name: string): Instance?
	local tokio = ServerStorage:FindFirstChild("Tokio")
	return tokio and tokio:FindFirstChild(name)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- Welds a part-built model that has no joints of its own, so it falls as one piece.
local function weld(model: Instance)
	local main: BasePart? = if model:IsA("Model") then model.PrimaryPart else nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if not main then
				main = d
			elseif #d:GetJoints() == 0 then
				local w = Instance.new("WeldConstraint")
				w.Part0 = main
				w.Part1 = d
				w.Parent = d
			end
		end
	end
end

local function label(copy: Instance, text: string)
	local adornee = if copy:IsA("Model") then copy.PrimaryPart or copy:FindFirstChildWhichIsA("BasePart", true) else copy
	if not adornee then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TokioName"
	gui.Adornee = adornee :: BasePart
	gui.Size = UDim2.fromOffset(200, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	gui.MaxDistance = 120
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = Theme.fontMedium
	t.TextSize = 18
	t.TextColor3 = Theme.paper
	t.TextStrokeColor3 = Theme.ink
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = gui
	gui.Parent = copy
end

local function spawnFolder(): Folder
	local f = workspace:FindFirstChild("TokioSpawns")
	if f and f:IsA("Folder") then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "TokioSpawns"
	new.Parent = workspace
	return new
end

-- The top of the ground under `position`, from 40 studs above it to 60 below, skipping
-- characters, spawned models and `ignore`. Nil over a gap.
function Steps.ground(position: Vector3, ignore: { Instance }?): number?
	local skip: { Instance } = { spawnFolder() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, i in ignore or {} do
		table.insert(skip, i)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	local hit = workspace:Raycast(position + Vector3.new(0, 40, 0), Vector3.new(0, -100, 0), params)
	return if hit then hit.Position.Y else nil
end

-- The hooks Play needs to play one run for `player`.
function Steps.hooks(player: Player, stopped: () -> boolean, ctx: Context): Play.Hooks
	local names: { [any]: string } = {} -- each spawn step's filtered name, filtered once

	local function spawnOne(step: any, index: number): Play.Result?
		local templates = folder("Spawns")
		local template = templates and templates:FindFirstChild(step.model)
		if not template or not (template:IsA("Model") or template:IsA("BasePart")) then
			return Play.fail("unknown_model", { name = step.model })
		end
		local _, _, root = body(player)
		if not root then
			return Play.fail("no_character")
		end
		if index == 1 then
			names[step] = Steps.filter(step.name, player.UserId)
		end
		local copy = template:Clone()
		local name = names[step] or ""
		if name ~= "" then
			copy.Name = name
			label(copy, name)
		end
		weld(copy)
		local size = if copy:IsA("Model") then copy:GetExtentsSize() else (copy :: BasePart).Size
		local ahead = flat(ctx.config.aheadDirection or root.CFrame.LookVector)
		local side = Vector3.new(-ahead.Z, 0, ahead.X)
		local at = root.Position + ahead * ctx.config.spawnAhead + side * rng:NextNumber(-3, 3)
		-- Dropped from just above the ground there, so a hill ahead doesn't swallow it.
		local ground = Steps.ground(at)
		at = Vector3.new(at.X, (ground or at.Y) + size.Y / 2 + 1, at.Z)
		local rotation = if copy:IsA("Model") then copy:GetPivot().Rotation else (copy :: BasePart).CFrame.Rotation
		if copy:IsA("Model") then
			copy:PivotTo(CFrame.new(at) * rotation)
		else
			(copy :: BasePart).CFrame = CFrame.new(at) * rotation
		end
		copy.Parent = spawnFolder()
		Debris:AddItem(copy, ctx.config.spawnLifetime)
		if ctx.config.onSpawn then
			task.spawn(ctx.config.onSpawn, player, copy, step.model)
		end
		return nil
	end

	local function step(s: any): Play.Result?
		if s.type == "message" then
			local text = Steps.filter(s.text, player.UserId)
			if text ~= "" then
				ctx.message:FireAllClients(text)
			end
			return nil
		elseif s.type == "event" then
			local event = ctx.events[s.event]
			if not event then
				return Play.fail("unknown_event", { event = s.event })
			end
			event.handler(player, Steps.filter(s.text, player.UserId))
			return nil
		elseif s.type == "give" then
			local templates = folder("Tools")
			local template = templates and templates:FindFirstChild(s.tool)
			if not template or not template:IsA("Tool") then
				return Play.fail("unknown_tool", { name = s.tool })
			end
			local backpack = player:FindFirstChildOfClass("Backpack")
			if not backpack or not body(player) then
				return Play.fail("no_character")
			end
			for _ = 1, s.amount do
				template:Clone().Parent = backpack
			end
			return nil
		end

		local character, humanoid, root = body(player)
		if not character or not humanoid or not root then
			return Play.fail("no_character")
		end
		if s.type == "explosion" then
			local e = Instance.new("Explosion")
			e.Position = root.Position
			e.BlastRadius = 8
			e.DestroyJointRadiusPercent = 0 -- never kills anyone else nearby
			e.ExplosionType = Enum.ExplosionType.NoCraters
			e.Parent = workspace
			if s.kill then
				humanoid.Health = 0
			else
				-- The client owns its character's physics, so it applies the knockback.
				ctx.push:FireClient(player, -flat(root.CFrame.LookVector) * 40 + Vector3.new(0, 45, 0))
			end
		elseif s.type == "launch" then
			local g = workspace.Gravity * Effects.gravity(character)
			ctx.push:FireClient(player, Vector3.new(0, math.sqrt(2 * g * s.height), 0))
		elseif s.type == "effect" then
			Effects.start(character, s.effect, s.seconds)
		elseif s.type == "reset" then
			humanoid.Health = 0
		elseif s.type == "heal" then
			humanoid.Health = humanoid.MaxHealth
		else
			error(`no handler for step {s.type}`)
		end
		return nil
	end

	return {
		spawn = spawnOne,
		step = step,
		sleep = function(ms: number)
			task.wait(ms / 1000)
		end,
		stopped = stopped,
		log = function(m: string)
			warn(`[Tokio] {player.UserId}: {m}`)
		end,
	}
end

return Steps
