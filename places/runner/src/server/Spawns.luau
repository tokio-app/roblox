--!strict
-- What the kit's spawns do in the runner (the user's call). A crate lands fixed in its lane, to
-- jump or go around: running into it stops you. A cone tips over when you run through it and
-- slows you for 2 s. A barrel rolls at you down its lane and hits like the beach's: a third of
-- your health and a knock back (judged on the runner's screen, Hits.client).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Course = require(ReplicatedStorage:WaitForChild("Runner"):WaitForChild("Course")) :: any

local Spawns = {}

local ROLL_SPEED = 14 -- studs a second, as the beach's barrels
local ROLL_DISTANCE = 90 -- from where it lands, 40 ahead of the runner, to 50 behind
local CONE_SECONDS, CONE_WALK = 2, 0.6

type Hooks = { effect: (Player, string, number, any) -> boolean }

local function parts(copy: Instance): { BasePart }
	local list = {}
	for _, p in copy:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(list, p)
		end
	end
	return list
end

-- Moves `copy` so its part `main` sits at `cf`.
local function place(copy: Model, main: BasePart, cf: CFrame)
	copy:PivotTo(cf * copy:GetPivot():ToObjectSpace(main.CFrame):Inverse())
end

-- The handler for Tokio.configure's onSpawn.
function Spawns.start(track: Instance, layout: any, hooks: Hooks): (Player, Instance, string) -> ()
	local floors = track:FindFirstChild("Course")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if floors then { floors } else {}

	-- The top of the course's floor at (x, d), nil over a gap or beside a one-lane piece.
	local function floorAt(x: number, d: number): number?
		local hit = workspace:Raycast(Vector3.new(x, Course.surface(layout, d) + 6, -d), Vector3.new(0, -14, 0), params)
		return if hit then hit.Position.Y else nil
	end

	local function crate(copy: Model)
		local box = copy:FindFirstChildWhichIsA("BasePart", true)
		local at = copy:GetPivot().Position
		local x, d = Course.LANES[Course.lane(at.X)], -at.Z
		local floor = floorAt(x, d)
		if not box or not floor then
			return -- over a gap: it falls
		end
		for _, p in parts(copy) do
			p.Anchored = true
		end
		place(copy, box, CFrame.new(x, floor + box.Size.Y / 2, -d))
	end

	-- Cones slow whoever comes near where one landed, once each: knocked away, a cone moves
	-- before the server's view of the runner gets there.
	local cones: { { at: Vector3, copy: Instance, slowed: { [Player]: boolean } } } = {}
	RunService.Heartbeat:Connect(function()
		for i = #cones, 1, -1 do
			local c = cones[i]
			if not c.copy.Parent then
				table.remove(cones, i)
				continue
			end
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and not c.slowed[player] then
					local off = root.Position - c.at
					if Vector2.new(off.X, off.Z).Magnitude < 2.8 and math.abs(off.Y) < 5 then
						c.slowed[player] = true
						hooks.effect(player, "cone", CONE_SECONDS, { walk = CONE_WALK })
					end
				end
			end
		end
	end)

	local function barrel(copy: Model)
		local body = copy:FindFirstChild("Body", true)
		if not body or not body:IsA("BasePart") then
			return
		end
		local at = copy:GetPivot().Position
		local x, from = Course.LANES[Course.lane(at.X)], -at.Z
		local r = math.min(body.Size.Y, body.Size.Z) / 2
		for _, p in parts(copy) do
			p.Anchored = true
			p.CanCollide = false -- the runner's screen judges the hit
		end
		body:SetAttribute("Hit", "roller")
		-- It breaks on the runner it hits (Runner.server): the knock throws them back the way it
		-- rolls, so it would catch them again and again.
		body:SetAttribute("Breaks", true)
		CollectionService:AddTag(body, "RunnerHit")
		local rolled = 0
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt: number)
			if not copy.Parent then
				connection:Disconnect()
				return
			end
			rolled += ROLL_SPEED * dt
			local floor = floorAt(x, from - rolled)
			if rolled > ROLL_DISTANCE or not floor then
				connection:Disconnect()
				CollectionService:RemoveTag(body, "RunnerHit")
				if not floor then
					-- Off the floor's edge: it drops.
					for _, p in parts(copy) do
						p.Anchored = false
					end
					Debris:AddItem(copy, 3)
				else
					copy:Destroy()
				end
				return
			end
			-- Lying across its lane, turning about its own axis toward the runner.
			place(copy, body, CFrame.new(x, floor + r, -(from - rolled)) * CFrame.Angles(rolled / r, 0, 0))
		end)
	end

	return function(_player: Player, copy: Instance, model: string)
		if not copy:IsA("Model") then
			return
		elseif model == "Crate" then
			crate(copy)
		elseif model == "Cone" then
			table.insert(cones, { at = copy:GetPivot().Position, copy = copy, slowed = {} })
		elseif model == "Barrel" then
			barrel(copy)
		end
	end
end

return Spawns
