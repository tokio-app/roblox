--!strict
-- Studio's dev panel: a button for every built-in step and the place's events, run on you.
-- Results print in Studio's Output.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local shared = ReplicatedStorage:WaitForChild("Tokio")
local Theme = require(shared:WaitForChild("Theme")) :: any
local remote = shared:WaitForChild("Dev", 10) :: RemoteFunction?
if not remote then
	return
end
local dev = remote :: RemoteFunction

local KINDS = { "short", "emoji", "long" }
local kind = 1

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

local function button(text: string, order: number, accent: boolean?): TextButton
	local color = if accent then Theme.roseStrong else Theme.field
	local hover = if accent then Theme.roseStrongHover else Theme.iron
	local b = make("TextButton", {
		LayoutOrder = order,
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = color,
		FontFace = Theme.fontMedium,
		TextSize = 14,
		TextColor3 = Theme.paper,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = text,
	}, {
		make("UICorner", { CornerRadius = Theme.radiusControl }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	})
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = hover
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = color
	end)
	return b
end

local gui = make("ScreenGui", { Name = "TokioDev", ResetOnSpawn = false })
local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.new(0, 220, 0.7, 0),
	BackgroundColor3 = Theme.panel,
	Parent = gui,
}, {
	make("UICorner", { CornerRadius = Theme.radiusPanel }),
	make("UIStroke", { Color = Theme.border, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	make("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}),
	make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		FontFace = Theme.fontTitle,
		TextSize = 16,
		TextColor3 = Theme.paper,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Tokio dev panel",
	}),
})

local top = make("Frame", {
	Position = UDim2.fromOffset(0, 28),
	Size = UDim2.new(1, 0, 0, 92),
	BackgroundTransparency = 1,
	Parent = panel,
}, { make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }) })
local textButton = button(`Text: {KINDS[kind]}`, 1)
textButton.Parent = top
local burst = button("Burst: 20 runs", 2)
burst.Parent = top
local stop = button("Stop", 3, true)
stop.Parent = top

local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 128),
	Size = UDim2.new(1, 0, 1, -128),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = Theme.iron,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = panel,
}, { make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }) })

local function refresh()
	for _, c in list:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	local ok, items = pcall(function()
		return dev:InvokeServer("list", nil, KINDS[kind])
	end)
	if not ok or type(items) ~= "table" then
		return
	end
	for i, item in items do
		local b = button(item.label, i)
		b.Parent = list
		b.Activated:Connect(function()
			dev:InvokeServer("run", item.key, KINDS[kind])
		end)
	end
end

textButton.Activated:Connect(function()
	kind = kind % #KINDS + 1
	textButton.Text = `Text: {KINDS[kind]}`
end)
burst.Activated:Connect(function()
	dev:InvokeServer("burst", nil, KINDS[kind])
end)
stop.Activated:Connect(function()
	dev:InvokeServer("stop")
end)

gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
refresh()
