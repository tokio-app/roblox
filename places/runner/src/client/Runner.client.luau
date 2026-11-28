--!strict
-- The runner's screen: the level you're in and the run's time at the top left, a burst at each
-- gate, and at the finish your time with a button to run again. Each level tints the air.

local Lighting = game:GetService("Lighting")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local shared = ReplicatedStorage:WaitForChild("Runner")
local Course = require(shared:WaitForChild("Course")) :: any
local Levels = require(shared:WaitForChild("Levels")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("Tokio"):WaitForChild("Theme")) :: any
local remote = shared:WaitForChild("Run") :: RemoteEvent
local player = Players.LocalPlayer
local layout = Course.compile(Levels)

local TEXTS = {
	en = { level = "Level %d · %s", finished = "Finished", again = "Run again" },
	es = { level = "Nivel %d · %s", finished = "¡Llegaste!", again = "Correr otra vez" },
}
local lang = if string.sub(LocalizationService.RobloxLocaleId, 1, 2) == "es" then "es" else "en"
local t = TEXTS[lang]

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
})

-- The finish: the time, and a button back to the start.
local finalTime = make("TextLabel", {
	LayoutOrder = 2,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMono,
	TextSize = 40,
	TextColor3 = Theme.paper,
	Text = "",
})
local againButton = make("TextButton", {
	LayoutOrder = 3,
	AutoButtonColor = false,
	Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Theme.roseStrong,
	FontFace = Theme.fontMedium,
	TextSize = 18,
	TextColor3 = Theme.paper,
	Text = t.again,
}, {
	make("UICorner", { CornerRadius = Theme.radiusControl }),
	make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
})
local finishPanel = make("Frame", {
	Name = "Finish",
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundColor3 = Theme.panel,
	Parent = gui,
}, {
	make("UICorner", { CornerRadius = Theme.radiusPanel }),
	make("UIStroke", { Color = Theme.border, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	pad(28, 22),
	make("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
	}),
	make("TextLabel", {
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Theme.fontTitle,
		TextSize = 24,
		TextColor3 = Theme.secondary,
		Text = t.finished,
	}),
	finalTime,
	againButton,
})
againButton.MouseEnter:Connect(function()
	againButton.BackgroundColor3 = Theme.roseStrongHover
end)
againButton.MouseLeave:Connect(function()
	againButton.BackgroundColor3 = Theme.roseStrong
end)
againButton.Activated:Connect(function()
	remote:FireServer("again")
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

-- A burst of sparks over a gate, and a sound.
local function burst(at: Vector3, big: boolean)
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
	e:Emit(if big then 220 else 90)
	local sound = make("Sound", {
		SoundId = if big then "rbxasset://sounds/victory.wav" else "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.6,
		Parent = gui,
	})
	sound:Play()
	task.delay(4, function()
		a:Destroy()
		sound:Destroy()
	end)
	-- The level label flashes rose.
	stroke.Color = Theme.rose
	stroke.Thickness = 2
	task.delay(1.2, function()
		stroke.Color = Theme.border
		stroke.Thickness = 1
	end)
end

local function gatePart(name: string): BasePart?
	local track = workspace:FindFirstChild("Track")
	local holder = if name == "Finish" then track else track and track:FindFirstChild("Checkpoints")
	local p = holder and holder:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

remote.OnClientEvent:Connect(function(what: any, value: any)
	if what == "start" and type(value) == "number" then
		startedAt, stoppedAt = value, nil
	elseif what == "gate" then
		local p = gatePart(tostring(value))
		if p then
			burst(p.Position + Vector3.new(0, 10, 0), false)
		end
	elseif what == "finish" then
		stoppedAt = workspace:GetServerTimeNow()
		finalTime.Text = if type(value) == "number" then clock(value) else "–"
		finishPanel.Visible = true
		local p = gatePart("Finish")
		if p then
			burst(p.Position + Vector3.new(0, 10, 0), true)
		end
	elseif what == "reset" then
		startedAt, stoppedAt = nil, nil
		timeLabel.Text = clock(0)
		finishPanel.Visible = false
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
