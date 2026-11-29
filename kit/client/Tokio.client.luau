--!strict
-- The pairing panel, the on-screen messages and the pushes (launch, knockback) the server asks for.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Tokio")
local Theme = require(shared:WaitForChild("Theme")) :: any
local player = Players.LocalPlayer

local TEXTS = {
	en = {
		pair = "Pair with Tokio",
		hint = "Type this code in Tokio's Games page within 10 minutes.",
		failed = "Couldn't make a code. Try again.",
		paired = "Paired with Tokio",
		expired = "The code expired. Press for a new one.",
		connected = "Connected to Tokio",
	},
	es = {
		pair = "Vincular con Tokio",
		hint = "Escribe este código en la página Juegos de Tokio en los próximos 10 minutos.",
		failed = "No se pudo crear un código. Vuelve a intentarlo.",
		paired = "Vinculado con Tokio",
		expired = "El código caducó. Pulsa para crear otro.",
		connected = "Conectado a Tokio",
	},
}
local t = if string.sub(LocalizationService.RobloxLocaleId, 1, 2) == "es" then TEXTS.es else TEXTS.en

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

local function corner(r: UDim): UICorner
	return make("UICorner", { CornerRadius = r })
end

local function stroke(): UIStroke
	return make("UIStroke", { Color = Theme.border, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return make("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

local gui = make("ScreenGui", { Name = "Tokio", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

-- Pairing: a button, and once pressed the code and where to type it. No links.
local codeLabel = make("TextLabel", {
	Name = "Code",
	LayoutOrder = 2,
	Visible = false,
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMono,
	TextSize = 32,
	TextColor3 = Theme.paper,
	Text = "",
})
local hintLabel = make("TextLabel", {
	Name = "Hint",
	LayoutOrder = 3,
	Visible = false,
	Size = UDim2.fromOffset(240, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	FontFace = Theme.font,
	TextSize = 14,
	TextColor3 = Theme.secondary,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
-- While Tokio is connected: a word in the button's place, at its height.
local statusLabel = make("TextLabel", {
	Name = "Status",
	LayoutOrder = 4,
	Visible = false,
	Size = UDim2.fromOffset(0, 36),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	FontFace = Theme.fontMedium,
	TextSize = 16,
	TextColor3 = Theme.paper,
	Text = t.connected,
})
local pairButton = make("TextButton", {
	Name = "Pair",
	LayoutOrder = 1,
	AutoButtonColor = false,
	Size = UDim2.fromOffset(0, 36),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Theme.roseStrong,
	FontFace = Theme.fontMedium,
	TextSize = 16,
	TextColor3 = Theme.paper,
	Text = t.pair,
}, {
	corner(Theme.radiusControl),
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
})
local panelStroke = stroke()
local panelPadding = padding(12)
local panel = make("Frame", {
	Name = "Pairing",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundColor3 = Theme.panel,
	Parent = gui,
}, {
	corner(Theme.radiusPanel),
	panelStroke,
	panelPadding,
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }),
	pairButton,
	codeLabel,
	hintLabel,
	statusLabel,
})

pairButton.MouseEnter:Connect(function()
	pairButton.BackgroundColor3 = Theme.roseStrongHover
end)
pairButton.MouseLeave:Connect(function()
	pairButton.BackgroundColor3 = Theme.roseStrong
end)

-- Once paired, the panel shrinks to a small button, so pairing from another PC stays possible.
local function compact(on: boolean)
	panel.BackgroundTransparency = if on then 1 else 0
	panelStroke.Enabled = not on
	local u = UDim.new(0, if on then 0 else 12)
	panelPadding.PaddingTop, panelPadding.PaddingBottom = u, u
	panelPadding.PaddingLeft, panelPadding.PaddingRight = u, u
	pairButton.Size = UDim2.fromOffset(0, if on then 28 else 36)
	pairButton.TextSize = if on then 14 else 16
end

local pairRemote = shared:WaitForChild("Pair") :: RemoteFunction
local busy = false
local shown = 0
pairButton.Activated:Connect(function()
	if busy then
		return
	end
	busy = true
	local ok, reply = pcall(function()
		return pairRemote:InvokeServer()
	end)
	busy = false
	if ok and type(reply) == "table" and reply.error == "wait" then
		return -- pressed again too soon: the code shown still works
	end
	shown += 1
	compact(false)
	if ok and type(reply) == "table" and type(reply.code) == "string" then
		codeLabel.Text = reply.code
		codeLabel.Visible = true
		hintLabel.Text = t.hint
		hintLabel.Visible = true
	else
		codeLabel.Visible = false
		hintLabel.Text = t.failed
		hintLabel.Visible = true
	end
end)

-- The server reads the code's item: gone means Tokio paired with it. It also says when it expired.
local linked = false
local stateRemote = shared:WaitForChild("PairState") :: RemoteEvent
stateRemote.OnClientEvent:Connect(function(what: any)
	if linked then
		return -- the panel stepped aside: Tokio is connected
	end
	shown += 1
	local mine = shown
	codeLabel.Visible = false
	if what == "paired" then
		hintLabel.Text = t.paired
		hintLabel.Visible = true
		task.delay(3, function()
			if shown == mine then
				hintLabel.Visible = false
				compact(true)
			end
		end)
	elseif what == "expired" then
		hintLabel.Text = t.expired
		hintLabel.Visible = true
	end
end)

-- While Tokio is connected (the server hears from it), the panel steps aside: a word when the link
-- starts, then nothing on the stream. It comes back, small, once Tokio goes quiet.
local linkedRemote = shared:WaitForChild("Linked") :: RemoteEvent
linkedRemote.OnClientEvent:Connect(function(on: any)
	linked = on == true
	shown += 1
	local mine = shown
	codeLabel.Visible = false
	hintLabel.Visible = false
	panel.Visible = true
	statusLabel.Visible = linked
	pairButton.Visible = not linked
	if linked then
		compact(false)
		task.delay(4, function()
			if shown == mine then
				panel.Visible = false
			end
		end)
	else
		compact(true)
	end
end)

-- Messages: a short stack at the top, each for a few seconds. The server already filtered them.
local stack = make("Frame", {
	Name = "Messages",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 16),
	Size = UDim2.fromOffset(480, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
	}),
})
local order = 0
local MAX_SHOWN = 4
local SECONDS = 6

local messageRemote = shared:WaitForChild("Message") :: RemoteEvent
messageRemote.OnClientEvent:Connect(function(text: any)
	if type(text) ~= "string" or text == "" then
		return
	end
	order += 1
	local toast = make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.panel,
		FontFace = Theme.fontMedium,
		TextSize = 18,
		TextColor3 = Theme.paper,
		TextWrapped = true,
		RichText = false,
		Text = text,
		Parent = stack,
	}, {
		corner(Theme.radiusPanel),
		stroke(),
		make("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 14),
		}),
		make("UISizeConstraint", { MaxSize = Vector2.new(480, math.huge) }),
	})
	local toasts = {}
	for _, c in stack:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(toasts, c)
		end
	end
	table.sort(toasts, function(a: TextLabel, b: TextLabel): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #toasts - MAX_SHOWN do
		toasts[i]:Destroy()
	end
	task.delay(SECONDS, function()
		toast:Destroy()
	end)
end)

-- Pushes: the client owns its character's physics. Y replaces the vertical speed, X and Z add.
local pushRemote = shared:WaitForChild("Push") :: RemoteEvent
pushRemote.OnClientEvent:Connect(function(v: any)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if typeof(v) ~= "Vector3" or not root or not root:IsA("BasePart") or root.Anchored then
		return
	end
	local now = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(now.X + v.X, v.Y, now.Z + v.Z)
end)

gui.Parent = player:WaitForChild("PlayerGui")
