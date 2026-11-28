--!strict
-- Timed effects on a character. Effects combine (speed and slow motion multiply), the same
-- effect again restarts its time, and everything ends with the character.

local Effects = {}

export type Def = { walk: number?, jump: number?, gravity: number?, freeze: boolean?, scale: number? }

Effects.DEFS = {
	speed = { walk = 2 },
	jump = { jump = 2 },
	low_gravity = { gravity = 0.25 }, -- a quarter of the place's gravity
	freeze = { freeze = true },
	giant = { scale = 2 },
	tiny = { scale = 0.5 },
} :: { [string]: Def }

type Active = { def: Def, token: number }
type State = {
	active: { [string]: Active },
	walk: number,
	jumpHeight: number,
	jumpPower: number,
	scale: number,
	force: VectorForce?,
	connections: { RBXScriptConnection },
}

local states: { [Model]: State } = {}
local tokens = 0

local function parts(character: Model): (Humanoid?, BasePart?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

local function mass(character: Model): number
	local total = 0
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and not d.Massless then
			total += d:GetMass()
		end
	end
	return total
end

local function finish(character: Model)
	local state = states[character]
	if state then
		states[character] = nil
		for _, c in state.connections do
			c:Disconnect()
		end
	end
end

-- The share of the place's gravity the character feels now.
function Effects.gravity(character: Model): number
	local state = states[character]
	local g = 1
	if state then
		for _, a in state.active do
			g *= a.def.gravity or 1
		end
	end
	return g
end

local function apply(character: Model, state: State)
	local humanoid, root = parts(character)
	if not humanoid or not root then
		return
	end
	local walk, jump, scale, freeze = 1, 1, 1, false
	for _, a in state.active do
		walk *= a.def.walk or 1
		jump *= a.def.jump or 1
		scale *= a.def.scale or 1
		freeze = freeze or a.def.freeze == true
	end
	if math.abs(character:GetScale() - state.scale * scale) > 1e-3 then
		character:ScaleTo(state.scale * scale)
	end
	humanoid.WalkSpeed = state.walk * walk
	humanoid.JumpHeight = state.jumpHeight * jump
	humanoid.JumpPower = state.jumpPower * math.sqrt(jump)
	root.Anchored = freeze

	local g = Effects.gravity(character)
	if g < 1 then
		local force = state.force
		if not force then
			local attachment = Instance.new("Attachment")
			attachment.Name = "TokioGravity"
			attachment.Parent = root
			local f = Instance.new("VectorForce")
			f.Name = "TokioGravity"
			f.Attachment0 = attachment
			f.RelativeTo = Enum.ActuatorRelativeTo.World
			f.ApplyAtCenterOfMass = true
			f.Parent = root
			state.force = f
			force = f
		end
		(force :: VectorForce).Force = Vector3.new(0, mass(character) * workspace.Gravity * (1 - g), 0)
	elseif state.force then
		local attachment = state.force.Attachment0
		state.force:Destroy()
		if attachment then
			attachment:Destroy()
		end
		state.force = nil
	end

	if next(state.active) == nil then
		finish(character)
	end
end

-- Starts (or restarts) an effect for `seconds`. `def` defines a place's own effect.
function Effects.start(character: Model, name: string, seconds: number, def: Def?): boolean
	local d = def or Effects.DEFS[name]
	local humanoid, root = parts(character)
	if not d or not humanoid or not root or humanoid.Health <= 0 then
		return false
	end
	local state = states[character]
	if not state then
		local s: State = {
			active = {},
			walk = humanoid.WalkSpeed,
			jumpHeight = humanoid.JumpHeight,
			jumpPower = humanoid.JumpPower,
			scale = character:GetScale(),
			force = nil,
			connections = {},
		}
		table.insert(s.connections, humanoid.Died:Connect(function()
			finish(character)
		end))
		table.insert(s.connections, character.Destroying:Connect(function()
			finish(character)
		end))
		states[character] = s
		state = s
	end
	local st = state :: State
	tokens += 1
	local token = tokens
	st.active[name] = { def = d, token = token }
	apply(character, st)
	task.delay(seconds, function()
		local a = st.active[name]
		if states[character] == st and a and a.token == token then
			st.active[name] = nil
			apply(character, st)
		end
	end)
	return true
end

return Effects
