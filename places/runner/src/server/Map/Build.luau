--!strict
-- What the levels build with: parts, terrain along the run, the track's pieces, obstacles and
-- props. Positions come in the course's numbers (`d` along the run, `z = -d`).
-- Moving and hazard parts only get a `Hazard` attribute here; Hazards.luau runs them in a game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Course = require(ReplicatedStorage:WaitForChild("Runner"):WaitForChild("Course")) :: any

local Build = {}

export type Look = { material: Enum.Material, color: Color3 }

local terrain = workspace.Terrain

function Build.part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local parent = props.Parent
	-- CanQuery can only turn off once CanCollide is off, and pairs has no order.
	if props.CanCollide ~= nil then
		p.CanCollide = props.CanCollide
	end
	if props.Shape then
		p.Shape = props.Shape -- before Size, so the shape doesn't reshape it
	end
	for k, v in props do
		if k ~= "Parent" and k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Scenery: seen, never stood on or hit by the spawns' ground check.
function Build.decor(props: { [string]: any }): Part
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = if props.CastShadow == nil then false else props.CastShadow
	return Build.part(props)
end

function Build.model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A frame halfway from (x, y0, d0) to (x, y1, d1), looking along the run, and the length between.
function Build.along(x: number, d0: number, y0: number, d1: number, y1: number): (CFrame, number)
	local a, c = Vector3.new(x, y0, -d0), Vector3.new(x, y1, -d1)
	return CFrame.lookAt((a + c) / 2, c), (c - a).Magnitude
end

-- Terrain along a stretch of the run, `x0` to `x1`, from `bottom` to `top` studs off its line.
function Build.fill(d0: number, y0: number, d1: number, y1: number, x0: number, x1: number, bottom: number, top: number, material: Enum.Material)
	local cf, len = Build.along((x0 + x1) / 2, d0, y0, d1, y1)
	terrain:FillBlock(cf * CFrame.new(0, (bottom + top) / 2, 0), Vector3.new(x1 - x0, top - bottom, len + 2), material)
end

function Build.ball(x: number, y: number, d: number, r: number, material: Enum.Material)
	terrain:FillBall(Vector3.new(x, y, -d), r, material)
end

-- Banks on both sides of a span, `height` over the track and `width` wide, on ground `depth` deep.
function Build.banks(span: any, height: number, width: number, depth: number, material: Enum.Material)
	for _, side in { -1, 1 } do
		local a, b = side * Course.HALF, side * (Course.HALF + width)
		Build.fill(span.d0, span.y0, span.d1, span.y1, math.min(a, b), math.max(a, b), -depth, height, material)
	end
end

-- Clears terrain off the track: over it, and `below` studs under its line.
function Build.carve(span: any, below: number)
	Build.fill(span.d0, span.y0, span.d1, span.y1, -Course.HALF - 0.5, Course.HALF + 0.5, -below, 40, Enum.Material.Air)
end

-- The ground's height at (x, d): terrain and the map's parts, from high above. Nil over nothing.
function Build.groundY(x: number, d: number, top: number?): number?
	local hit = workspace:Raycast(Vector3.new(x, top or 400, -d), Vector3.new(0, -800, 0))
	return if hit then hit.Position.Y else nil
end

-- Each lane center inside an X range.
local function lanesIn(x0: number, x1: number): { number }
	local list = {}
	for _, x in Course.LANES do
		if x > x0 and x < x1 then
			table.insert(list, x)
		end
	end
	return list
end

local function ice(p: BasePart)
	p.Material = Enum.Material.Ice
	p.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.02, 0, 100, 1)
end

-- A solid of the course: floor slabs, crumbling tiles and moving platforms.
function Build.solid(s: any, look: Look, parent: Instance): Part
	local thick = if s.kind == "tile" then 1.5 else 3
	local cf, len = Build.along((s.x0 + s.x1) / 2, s.d0, s.y0, s.d1, s.y1)
	local p = Build.part({
		Name = if s.kind == "floor" then "Floor" elseif s.kind == "tile" then "Tile" else "Platform",
		Size = Vector3.new(s.x1 - s.x0, thick, len + (if s.kind == "floor" then 0.6 else 0)),
		CFrame = cf * CFrame.new(0, -thick / 2, 0),
		Material = look.material,
		Color = look.color,
		Parent = parent,
	})
	local piece = s.piece
	if piece.ice then
		ice(p)
		p.Color = Color3.fromRGB(176, 214, 240)
	end
	if piece.drift then
		p:SetAttribute("Hazard", "drift")
		p:SetAttribute("Drift", piece.drift)
		p.Color = look.color:Lerp(Color3.new(1, 1, 1), 0.18)
	end
	if s.kind == "tile" then
		p:SetAttribute("Hazard", "crumble")
		p.Color = look.color:Lerp(Color3.fromRGB(255, 120, 40), 0.15)
	elseif s.kind == "platform" then
		local pl = s.platform
		p:SetAttribute("Hazard", "mover")
		p:SetAttribute("Axis", pl.axis)
		p:SetAttribute("Travel", pl.travel)
		p:SetAttribute("Period", pl.period)
		p:SetAttribute("Phase", pl.phase or 0)
	end
	return p
end

-- Obstacles: `t` is a placed thing (Course.compile), across its X range.
local THINGS: { [string]: (t: any, parent: Instance) -> () } = {}

function THINGS.hurdle(t, parent)
	Build.part({
		Name = "Hurdle",
		Shape = Enum.PartType.Cylinder, -- along X
		Size = Vector3.new(t.x1 - t.x0 - 1, 2, 2),
		CFrame = CFrame.new((t.x0 + t.x1) / 2, t.y + 1, -t.d),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(124, 84, 52),
		Parent = parent,
	})
end

function THINGS.wall(t, parent)
	Build.part({
		Name = "LowWall",
		Size = Vector3.new(t.x1 - t.x0 - 1, 4, 1.6),
		CFrame = CFrame.new((t.x0 + t.x1) / 2, t.y + 2, -t.d),
		Material = Enum.Material.Cobblestone,
		Color = Color3.fromRGB(150, 146, 138),
		Parent = parent,
	})
end

function THINGS.fence(t, parent)
	local w = t.x1 - t.x0 - 1
	for i, h in { 1, 2.4 } do
		Build.part({
			Name = "Fence" .. i,
			Size = Vector3.new(w, 0.5, 0.4),
			CFrame = CFrame.new((t.x0 + t.x1) / 2, t.y + h, -t.d),
			Material = Enum.Material.WoodPlanks,
			Color = Color3.fromRGB(214, 196, 160),
			Parent = parent,
		})
	end
	for x = t.x0 + 1, t.x1 - 0.5, 4 do
		Build.part({
			Name = "Post",
			Size = Vector3.new(0.6, 3, 0.6),
			CFrame = CFrame.new(x, t.y + 1.5, -t.d),
			Material = Enum.Material.WoodPlanks,
			Color = Color3.fromRGB(190, 170, 134),
			Parent = parent,
		})
	end
end

function THINGS.rocks(t, parent)
	for i, x in lanesIn(t.x0, t.x1) do
		Build.part({
			Name = "Rock",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3.4, 3.4, 3.4),
			CFrame = CFrame.new(x + (i % 2) * 1.2 - 0.6, t.y + 1.2, -t.d),
			Material = Enum.Material.Rock,
			Color = Color3.fromRGB(120, 116, 110),
			Parent = parent,
		})
	end
end

local function cactus(x: number, y: number, d: number, scale: number, parent: Instance, bumper: boolean)
	local green = Color3.fromRGB(74, 132, 70)
	local make = if bumper then Build.part else Build.decor
	local trunk = make({
		Name = "Cactus",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(9 * scale, 2.6 * scale, 2.6 * scale),
		CFrame = CFrame.new(x, y + 4.5 * scale, -d) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Grass,
		Color = green,
		Parent = parent,
	})
	if bumper then
		trunk:SetAttribute("Hazard", "bumper")
	end
	for _, side in { -1, 1 } do
		make({
			Name = "Arm",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.4 * scale, 1.4 * scale, 1.4 * scale),
			CFrame = CFrame.new(x + side * 1.9 * scale, y + (5 + side * 0.8) * scale, -d) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Grass,
			Color = green,
			Parent = parent,
		})
	end
end

function THINGS.cactus(t, parent)
	for _, x in lanesIn(t.x0, t.x1) do
		cactus(x, t.y, t.d, 1, parent, true)
	end
end

function THINGS.snowman(t, parent)
	for _, x in lanesIn(t.x0, t.x1) do
		local y = t.y
		for i, size in { 5, 3.6, 2.6 } do
			Build.part({
				Name = "Snowman" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(size, size, size),
				CFrame = CFrame.new(x, y + size / 2 - 0.3, -t.d),
				Material = Enum.Material.Snow,
				Color = Color3.fromRGB(240, 246, 250),
				Parent = parent,
			})
			y += size - 0.6
		end
		Build.decor({
			Name = "Nose",
			Size = Vector3.new(0.4, 0.4, 1.2),
			CFrame = CFrame.new(x, y - 1.3, -t.d + 1.6),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(240, 140, 40),
			Parent = parent,
		})
	end
end

function THINGS.icewall(t, parent)
	local p = Build.part({
		Name = "IceWall",
		Size = Vector3.new(t.x1 - t.x0 - 1, 3.5, 2),
		CFrame = CFrame.new((t.x0 + t.x1) / 2, t.y + 1.75, -t.d),
		Color = Color3.fromRGB(160, 210, 240),
		Transparency = 0.15,
		Parent = parent,
	})
	ice(p)
end

-- A pendulum across the track: its parts swing around `Pivot`; `Blade` knocks you aside.
function THINGS.swing(t, parent)
	local top = t.y + 18
	local frame = Color3.fromRGB(70, 74, 84)
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(2, 19, 2),
			CFrame = CFrame.new(side * (Course.HALF + 2), t.y + 9.5, -t.d),
			Material = Enum.Material.Metal,
			Color = frame,
			Parent = parent,
		})
	end
	Build.decor({
		Name = "Beam",
		Size = Vector3.new(Course.HALF * 2 + 6, 1.6, 1.6),
		CFrame = CFrame.new(0, top + 0.8, -t.d),
		Material = Enum.Material.Metal,
		Color = frame,
		Parent = parent,
	})
	local m = Build.model("Swing", parent)
	m:SetAttribute("Hazard", "swing")
	m:SetAttribute("Angle", 62)
	m:SetAttribute("Period", 3.2)
	m:SetAttribute("Phase", (t.d % 7) / 7) -- neighbours out of step
	Build.decor({ Name = "Pivot", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, top, -t.d), Parent = m })
	Build.decor({
		Name = "Arm",
		Size = Vector3.new(0.6, 12, 0.6),
		CFrame = CFrame.new(0, top - 6, -t.d),
		Material = Enum.Material.Metal,
		Color = frame,
		Parent = m,
	})
	Build.decor({
		Name = "Blade",
		Size = Vector3.new(6, 5, 1.4),
		CFrame = CFrame.new(0, top - 14, -t.d),
		Material = Enum.Material.Ice,
		Color = Color3.fromRGB(150, 196, 230),
		CastShadow = true,
		Parent = m,
	})
end

-- A bar that turns around a post just over the ground: jump it.
function THINGS.sweeper(t, parent)
	local m = Build.model("Sweeper", parent)
	m:SetAttribute("Hazard", "sweeper")
	m:SetAttribute("Period", 3.4)
	Build.part({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.2, 2.4, 2.4),
		CFrame = CFrame.new(0, t.y + 1.6, -t.d) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(60, 60, 66),
		Parent = m,
	})
	Build.decor({
		Name = "Bar",
		Size = Vector3.new(Course.HALF * 2 - 2, 1.1, 1.1),
		CFrame = CFrame.new(0, t.y + 1.5, -t.d),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 110, 50),
		CastShadow = true,
		Parent = m,
	})
end

function THINGS.lava(t, parent)
	local len = t.thing.len or 12
	local p = Build.part({
		Name = "Lava",
		Size = Vector3.new(t.x1 - t.x0, 0.4, len),
		CFrame = CFrame.new((t.x0 + t.x1) / 2, t.y + 0.15, -(t.d + len / 2)),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 96, 24),
		CanCollide = false,
		Parent = parent,
	})
	p:SetAttribute("Hazard", "lava")
end

function Build.thing(t: any, parent: Instance)
	local fn = THINGS[t.thing.kind]
	assert(fn, `no builder for {t.thing.kind}`)
	fn(t, parent)
end

-- Props beside the track, standing at (x, y, d).
local PROPS: { [string]: (x: number, y: number, d: number, s: number, parent: Instance) -> () } = {}

function PROPS.tree(x, y, d, s, parent)
	Build.decor({
		Name = "Trunk",
		Size = Vector3.new(1.6 * s, 8 * s, 1.6 * s),
		CFrame = CFrame.new(x, y + 4 * s, -d),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(112, 80, 56),
		Parent = parent,
	})
	for i, r in { 7, 5 } do
		Build.decor({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * r * s,
			CFrame = CFrame.new(x + (i - 1.5) * s, y + (7 + i * 2.4) * s, -d),
			Material = Enum.Material.Grass,
			Color = if i == 1 then Color3.fromRGB(86, 150, 64) else Color3.fromRGB(110, 170, 72),
			CastShadow = true,
			Parent = parent,
		})
	end
end

function PROPS.pine(x, y, d, s, parent)
	Build.decor({
		Name = "Trunk",
		Size = Vector3.new(1.2 * s, 4 * s, 1.2 * s),
		CFrame = CFrame.new(x, y + 2 * s, -d),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(96, 70, 50),
		Parent = parent,
	})
	for i = 1, 3 do
		local r = (8 - i * 1.8) * s
		local h = (2.6 + i * 3) * s
		Build.decor({
			Name = "Needles",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.2 * s, r, r),
			CFrame = CFrame.new(x, y + h, -d) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Grass,
			Color = Color3.fromRGB(44, 92, 66),
			CastShadow = true,
			Parent = parent,
		})
		Build.decor({
			Name = "Snow",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5 * s, r * 0.8, r * 0.8),
			CFrame = CFrame.new(x, y + h + 1.7 * s, -d) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Snow,
			Color = Color3.fromRGB(240, 246, 250),
			Parent = parent,
		})
	end
end

function PROPS.cactus(x, y, d, s, parent)
	cactus(x, y, d, s, parent, false)
end

function PROPS.rock(x, y, d, s, parent)
	Build.decor({
		Name = "Rock",
		Size = Vector3.new(4, 3, 5) * s,
		CFrame = CFrame.new(x, y + 1 * s, -d) * CFrame.Angles(0.3 * s, x % 3, 0.2),
		Material = Enum.Material.Rock,
		Color = Color3.fromRGB(128, 124, 118),
		CastShadow = true,
		Parent = parent,
	})
end

function PROPS.spire(x, y, d, s, parent)
	Build.decor({
		Name = "Spire",
		Size = Vector3.new(5 * s, 18 * s, 5 * s),
		CFrame = CFrame.new(x, y + 8 * s, -d) * CFrame.Angles(0.08, x % 2, -0.06),
		Material = Enum.Material.Basalt,
		Color = Color3.fromRGB(54, 50, 52),
		CastShadow = true,
		Parent = parent,
	})
end

function PROPS.crystal(x, y, d, s, parent)
	for i = 1, 3 do
		Build.decor({
			Name = "Crystal",
			Size = Vector3.new(1.4, 5 + i, 1.4) * s,
			CFrame = CFrame.new(x + (i - 2) * 1.2 * s, y + 2 * s, -d) * CFrame.Angles(0, i, (i - 2) * 0.35),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(190, 160, 255),
			Parent = parent,
		})
	end
end

function PROPS.cloud(x, y, d, s, parent)
	for i = 1, 3 do
		Build.decor({
			Name = "Cloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (10 + i * 4) * s,
			CFrame = CFrame.new(x + (i - 2) * 9 * s, y + (i % 2) * 3 * s, -d),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(248, 250, 255),
			Transparency = 0.15,
			Parent = parent,
		})
	end
end

-- A prop at (x, d) on whatever ground is there; skipped over nothing or under the track's height.
function Build.prop(kind: string, x: number, d: number, s: number, parent: Instance, minY: number?)
	local y = Build.groundY(x, d)
	if y and (not minY or y >= minY) then
		PROPS[kind](x, y, d, s, parent)
	end
end

-- A prop at a given height, for floating things.
function Build.propAt(kind: string, x: number, y: number, d: number, s: number, parent: Instance)
	PROPS[kind](x, y, d, s, parent)
end

return Build
