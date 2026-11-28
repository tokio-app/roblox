--!strict
-- The runner's screen: the level you're in, the run's time and your wins at the top left, a burst
-- at each checkpoint, and at the finish fireworks with your time and wins until the run starts
-- over. Each level tints the air.

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local shared = ReplicatedStorage:WaitForChild("Runner")
local Course = require(shared:WaitForChild("Course")) :: any
local Levels = require(shared:WaitForChild("Levels")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("Tokio"):WaitForChild("Theme")) :: any
local remote = shared:WaitForChild("Run") :: RemoteEvent
local player = Players.LocalPlayer
local layout = Course.compile(Levels)

local TEXTS = {
	en = { level = "Level %d · %s", won = "You won!", win = "1 win", wins = "%d wins" },
	es = { level = "Nivel %d · %s", won = "¡Ganaste!", win = "1 victoria", wins = "%d victorias" },
}
local lang = if string.sub(LocalizationService.RobloxLocaleId, 1, 2) == "es" then "es" else "en"
local t = TEXTS[lang]

local function winsText(n: number): string
	return if n == 1 then t.win else string.format(t.wins, n)
end

-- Roblox's Reduce Motion setting, where this client has it.
local calm = false
pcall(function()
	calm = (GuiService :: any).ReducedMotionEnabled == true
end)

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local i = Instance.new(className)
	for k, v in props do
		(i :: any)[k] = v
	end
	for _, c in children or {} do
		c.Parent = i
	end
	return i
end

local function pad(x: number, y: number): UIPadding
	return make("UIPadding", {
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
	})
end

local gui = make("ScreenGui", { Name = "Runner", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

local levelLabel = make("TextLabel", {
	LayoutOrder = 1,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMedium,
	TextSize = 18,
	TextColor3 = Theme.paper,
	Text = "",
})
local timeLabel = make("TextLabel", {
	LayoutOrder = 2,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMono,
	TextSize = 18,
	TextColor3 = Theme.secondary,
	Text = "0:00.0",
})
local winsLabel = make("TextLabel", {
	LayoutOrder = 3,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMedium,
	TextSize = 18,
	TextColor3 = Theme.paper,
	Text = winsText(0),
})
-- Hits left: three pips, one lost to each hit from a moving hazard, all back at a checkpoint. They
-- stand in for Roblox's health bar.
local pips: { Frame } = {}
local life = make("Frame", {
	LayoutOrder = 4,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
}, {
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 5),
	}),
})
for i = 1, 3 do
	pips[i] = make("Frame", {
		LayoutOrder = i,
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Theme.rose,
		Parent = life,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = Theme.rose, Thickness = 1.5 }),
	})
end
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)

local function showLife(health: number, max: number)
	local left = math.clamp(math.ceil(health / (max / 3) - 1e-6), 0, 3)
	for i, pip in pips do
		pip.BackgroundTransparency = if i <= left then 0 else 1
	end
end
local function watchLife(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	showLife(humanoid.Health, humanoid.MaxHealth)
	humanoid.HealthChanged:Connect(function(health: number)
		showLife(health, humanoid.MaxHealth)
	end)
end
player.CharacterAdded:Connect(watchLife)
if player.Character then
	task.spawn(watchLife, player.Character)
end

local stroke = make("UIStroke", { Color = Theme.border, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
make("Frame", {
	Name = "Hud",
	Position = UDim2.fromOffset(16, 16),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundColor3 = Theme.panel,
	Parent = gui,
}, {
	make("UICorner", { CornerRadius = Theme.radiusPanel }),
	stroke,
	pad(14, 10),
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}),
	levelLabel,
	timeLabel,
	winsLabel,
	life,
})

-- The finish: the win, the run's time and your wins, over a bar that runs out when the run starts
-- over.
local finalTime = make("TextLabel", {
	LayoutOrder = 2,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMono,
	TextSize = 30,
	TextColor3 = Theme.secondary,
	Text = "",
})
local finalWins = make("TextLabel", {
	LayoutOrder = 3,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMedium,
	TextSize = 20,
	TextColor3 = Theme.paper,
	Text = "",
})
local restartBar = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Theme.rose,
	BorderSizePixel = 0,
}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
local finishScale = make("UIScale", { Scale = 1 })
local finishPanel = make("Frame", {
	Name = "Finish",
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.4),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundColor3 = Theme.panel,
	Parent = gui,
}, {
	make("UICorner", { CornerRadius = Theme.radiusPanel }),
	make("UIStroke", { Color = Theme.rose, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	finishScale,
	pad(40, 26),
	make("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
	}),
	make("TextLabel", {
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Theme.fontTitle,
		TextSize = 52,
		TextColor3 = Theme.paper,
		Text = t.won,
	}),
	finalTime,
	finalWins,
	make("Frame", {
		LayoutOrder = 4,
		Size = UDim2.fromOffset(220, 4),
		BackgroundColor3 = Theme.border,
		BorderSizePixel = 0,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), restartBar }),
})

-- Your wins, from the leaderboard; a change lights the count up for a moment.
task.spawn(function()
	local count = player:WaitForChild("leaderstats"):WaitForChild("Wins") :: IntValue
	winsLabel.Text = winsText(count.Value)
	count.Changed:Connect(function(value: number)
		winsLabel.Text = winsText(value)
		winsLabel.TextColor3 = Theme.rose
		TweenService:Create(winsLabel, TweenInfo.new(1.2), { TextColor3 = Theme.paper }):Play()
	end)
end)

local function clock(seconds: number): string
	local s = math.max(0, seconds)
	return string.format("%d:%04.1f", s // 60, s % 60)
end

-- The run's time, from the server's clock.
local startedAt: number? = nil
local stoppedAt: number? = nil
RunService.RenderStepped:Connect(function()
	if startedAt then
		timeLabel.Text = clock((stoppedAt or workspace:GetServerTimeNow()) - startedAt)
	end
end)

-- Each level's air: the Atmosphere and a light tint, eased in.
local tint = make("ColorCorrectionEffect", { Name = "RunnerTint", Parent = Lighting })
local current = 0
local function enter(n: number)
	if n == current then
		return
	end
	current = n
	local level = Levels[n]
	levelLabel.Text = string.format(t.level, n, level.name[lang])
	local ease = TweenInfo.new(2.5, Enum.EasingStyle.Sine)
	local rgb = function(c: { number }): Color3
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		TweenService:Create(air, ease, {
			Color = rgb(level.air.color),
			Decay = rgb(level.air.decay),
			Density = level.air.density,
			Haze = level.air.haze,
			Glare = level.air.glare,
		}):Play()
	end
	TweenService:Create(tint, ease, { TintColor = rgb(level.air.tint) }):Play()
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	local cover = level.air.clouds
	if clouds and cover then
		TweenService:Create(clouds, ease, { Cover = cover[1], Density = cover[2] }):Play()
	end
	-- The time of day: the Neon city runs at dusk, the rest in the afternoon.
	TweenService:Create(Lighting, ease, { ClockTime = level.air.clock or 14.5 }):Play()
end
task.spawn(function()
	while true do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			enter(Course.levelAt(layout, -root.Position.Z))
		end
		task.wait(0.25)
	end
end)
enter(1)

-- A burst of sparks over a checkpoint. Silent: the sounds it played aren't in Roblox anymore.
local function burst(at: Vector3)
	local a = make("Attachment", { WorldPosition = at, Parent = workspace.Terrain })
	local e = make("ParticleEmitter", {
		Rate = 0,
		Lifetime = NumberRange.new(1.2, 2.2),
		Speed = NumberRange.new(28, 52),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -40, 0),
		Drag = 1.5,
		LightEmission = 0.7,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(Theme.rose, Theme.paper),
		Parent = a,
	})
	e:Emit(90)
	Debris:AddItem(a, 4)
	-- The level label flashes rose.
	stroke.Color = Theme.rose
	stroke.Thickness = 2
	task.delay(1.2, function()
		stroke.Color = Theme.border
		stroke.Thickness = 1
	end)
end

local function checkpointPart(n: number): BasePart?
	local track = workspace:FindFirstChild("Track")
	local holder = track and track:FindFirstChild("Checkpoints")
	local p = holder and holder:FindFirstChild(tostring(n))
	return if p and p:IsA("BasePart") then p else nil
end

-- Fireworks over the finish, seen by everyone in the server: rockets that rise with a trail and
-- burst into sparks, each with a pop.
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3" -- ships with Roblox
local SPARKS = { Theme.rose, Theme.paper, Color3.fromRGB(255, 196, 28), Color3.fromRGB(80, 200, 255), Color3.fromRGB(170, 130, 255) }

local function rocket(from: Vector3, to: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false -- before CanQuery, which can only turn off once this is off
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * 0.7
	p.Material = Enum.Material.Neon
	p.Color = color
	p.CFrame = CFrame.new(from)
	make("Trail", {
		Attachment0 = make("Attachment", { Position = Vector3.new(-0.25, 0, 0), Parent = p }),
		Attachment1 = make("Attachment", { Position = Vector3.new(0.25, 0, 0), Parent = p }),
		FaceCamera = true,
		Lifetime = 0.45,
		LightEmission = 1,
		Color = ColorSequence.new(color),
		Transparency = NumberSequence.new(0, 1),
		Parent = p,
	})
	p.Parent = workspace
	local fly = TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(to) })
	fly:Play()
	fly.Completed:Wait()
	p.Transparency = 1
	Debris:AddItem(p, 0.5)

	local spot = make("Attachment", { WorldPosition = to, Parent = workspace.Terrain })
	make("ParticleEmitter", {
		Rate = 0,
		Lifetime = NumberRange.new(1.1, 1.8),
		Speed = NumberRange.new(30, 46),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -12, 0),
		Drag = 2,
		LightEmission = 1,
		-- Big sparks: small ones vanish against a daytime sky.
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(color),
		Parent = spot,
	}):Emit(160)
	local light = make("PointLight", { Color = color, Range = 40, Brightness = 4, Parent = spot })
	TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
	make("Sound", { SoundId = BOOM, Volume = 0.35, PlaybackSpeed = 1.3 + math.random() * 0.5, Parent = spot }):Play()
	Debris:AddItem(spot, 3)
end

local function fireworks(at: Vector3)
	for i = 1, if calm then 3 else 9 do
		task.delay((i - 1) * 0.3, function()
			-- From below the course, bursting 16 to 32 studs over it: inside the runner's view.
			local from = at + Vector3.new(math.random(-40, 40), -20, math.random(-8, 8)) -- wider than the panel
			local to = from + Vector3.new(math.random(-5, 5), math.random(36, 52), math.random(-5, 5))
			rocket(from, to, SPARKS[(i - 1) % #SPARKS + 1])
		end)
	end
end

remote.OnClientEvent:Connect(function(what: any, value: any, wins: any, seconds: any)
	if what == "start" and type(value) == "number" then
		startedAt, stoppedAt = value, nil
	elseif what == "gate" and type(value) == "number" then
		local p = checkpointPart(value)
		if p then
			burst(p.Position + Vector3.new(0, 10, 0))
		end
	elseif what == "finish" then
		stoppedAt = workspace:GetServerTimeNow()
		finalTime.Text = if type(value) == "number" then clock(value) else "–"
		finalWins.Text = winsText(if type(wins) == "number" then wins else 0)
		finishPanel.Visible = true
		restartBar.Size = UDim2.fromScale(1, 1)
		local restartIn = if type(seconds) == "number" then seconds else 6
		TweenService:Create(restartBar, TweenInfo.new(restartIn, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
		if not calm then
			finishScale.Scale = 0.85
			TweenService:Create(finishScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	elseif what == "fireworks" and typeof(value) == "Vector3" then
		fireworks(value)
	elseif what == "reset" then
		startedAt, stoppedAt = nil, nil
		timeLabel.Text = clock(0)
		finishPanel.Visible = false
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
