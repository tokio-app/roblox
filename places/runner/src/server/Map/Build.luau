--!strict
-- What the levels build with: parts, terrain along the run, the track's pieces, obstacles and
-- props. Positions come in the course's numbers (`d` along the run, `z = -d`).
-- Moving and hazard parts only get a `Hazard` attribute here; Hazards.luau runs them in a game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Course = require(ReplicatedStorage:WaitForChild("Runner"):WaitForChild("Course")) :: any

local Build = {}

export type Look = { material: Enum.Material, color: Color3, line: Color3?, edge: { material: Enum.Material, color: Color3 }? }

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

-- Clears terrain off the track: over it, and `below` studs under its line, a voxel past its
-- edges (terrain smooths a partly cleared voxel up into a lip).
function Build.carve(span: any, below: number)
	Build.fill(span.d0, span.y0, span.d1, span.y1, -Course.HALF - 2, Course.HALF + 2, -below, 200, Enum.Material.Air)
end

-- A mound of `r` on ground at `y`: only its top rises, so it sits on the land.
function Build.mound(x: number, y: number, d: number, r: number, material: Enum.Material)
	terrain:FillBall(Vector3.new(x, y - r * 0.62, -d), r, material)
end

-- A mountain on ground at `y`: a wide foot, a narrower shoulder and a peak of `cap`.
function Build.mountain(x: number, y: number, d: number, r: number, body: Enum.Material, cap: Enum.Material)
	terrain:FillBall(Vector3.new(x, y - r * 0.35, -d), r, body)
	terrain:FillBall(Vector3.new(x + r * 0.08, y + r * 0.42, -d), r * 0.6, body)
	terrain:FillBall(Vector3.new(x + r * 0.12, y + r * 0.88, -d), r * 0.3, cap)
end

-- The terrain's height at (x, d), read from its voxels: a raycast misses terrain written in the
-- same frame. Nil over nothing or water. Terrain draws its surface about 2 studs over a
-- voxel's filled share, so every fill's `top` lands that much higher on screen.
function Build.groundY(x: number, d: number): number?
	-- The voxel column holding the point: a zero-width region on a grid line reads no cells.
	local x0, z0 = math.floor(x / 4) * 4, math.floor(-d / 4) * 4
	local region = Region3.new(Vector3.new(x0, -400, z0), Vector3.new(x0 + 4, 400, z0 + 4))
	local materials, occupancy = terrain:ReadVoxels(region, 4)
	local bottom = region.CFrame.Position.Y - region.Size.Y / 2
	for i = occupancy.Size.Y, 1, -1 do
		local o, m = occupancy[1][i][1], materials[1][i][1]
		if o > 0 and m ~= Enum.Material.Air then
			return if m == Enum.Material.Water then nil else bottom + (i - 1 + o) * 4 + 2
		end
	end
	return nil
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

-- Every obstacle's mark, the same in every level: Neon edges on what you jump, a disc under
-- what you dodge.
Build.HAZARD = Color3.fromRGB(255, 196, 28)
local HAZARD = Build.HAZARD
local NEON = Enum.Material.Neon

-- A strip along a floor solid, `x` across it and `lift` over its top.
local function strip(s: any, x: number, width: number, lift: number, color: Color3, material: Enum.Material, parent: Instance, name: string)
	local cf, len = Build.along(x, s.d0, s.y0, s.d1, s.y1)
	Build.decor({
		Name = name,
		Size = Vector3.new(width, 0.1, len),
		CFrame = cf * CFrame.new(0, lift, 0),
		Material = material,
		Color = color,
		Parent = parent,
	})
end

-- A solid of the course: floor slabs, crumbling tiles and moving platforms. A floor's look
-- may give `line` (the marks between lanes) and `edge` (a curb along the track's sides).
function Build.solid(s: any, look: Look, parent: Instance): Part
	local thick = if s.kind == "tile" then 1.5 elseif s.kind == "floor" then 6 else 3
	local cf, len = Build.along((s.x0 + s.x1) / 2, s.d0, s.y0, s.d1, s.y1)
	local p = Build.part({
		Name = if s.kind == "floor" then "Floor" elseif s.kind == "tile" then "Tile" else "Platform",
		-- Exactly its length: tops meet flush at every seam, where overlapping ends flicker.
		Size = Vector3.new(s.x1 - s.x0, thick, len),
		CFrame = cf * CFrame.new(0, -thick / 2, 0),
		Material = look.material,
		Color = look.color,
		Parent = parent,
	})
	local piece = s.piece
	local line = look.line
	if piece.ice then
		ice(p)
		p.Color = Color3.fromRGB(124, 194, 244)
		line = Color3.fromRGB(70, 220, 255)
		-- Glowing sides, so the slide reads from afar.
		for _, x in { s.x0 + 0.4, s.x1 - 0.4 } do
			strip(s, x, 0.8, 0.06, line, NEON, parent, "IceEdge")
		end
	end
	if piece.drift then
		p:SetAttribute("Hazard", "drift")
		p:SetAttribute("Drift", piece.drift)
		p.Material = Enum.Material.Sand
		p.Color = look.color:Lerp(Color3.fromRGB(255, 240, 200), 0.5)
	end
	if s.kind == "floor" and not piece.width then
		if line then
			for _, x in { -Course.LANE_WIDTH / 2, Course.LANE_WIDTH / 2 } do
				if x > s.x0 + 1 and x < s.x1 - 1 then
					strip(s, x, 0.4, 0.06, line, Enum.Material.SmoothPlastic, parent, "Lane")
				end
			end
		end
		if look.edge then
			for _, x in { s.x0, s.x1 } do
				if math.abs(x) >= Course.HALF - 1e-6 then
					local side = math.sign(x)
					local ecf, elen = Build.along(x + side * 1.2, s.d0, s.y0, s.d1, s.y1)
					Build.decor({
						Name = "Edge",
						Size = Vector3.new(2.4, 1.4, elen),
						CFrame = ecf * CFrame.new(0, -0.45, 0),
						Material = look.edge.material,
						Color = look.edge.color,
						Parent = parent,
					})
				end
			end
		end
	end
	if s.kind == "tile" then
		p:SetAttribute("Hazard", "crumble")
		p.Material = Enum.Material.CrackedLava
		p.Color = Color3.fromRGB(255, 120, 50)
	elseif s.kind == "platform" then
		local pl = s.platform
		p:SetAttribute("Hazard", "mover")
		p:SetAttribute("Axis", pl.axis)
		p:SetAttribute("Travel", pl.travel)
		p:SetAttribute("Period", pl.period)
		p:SetAttribute("Phase", pl.phase or 0)
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(236, 232, 222)
	end
	return p
end

-- A yellow stripe across floor solid `s` at a gap's lip, centered `d` along the run. It follows
-- the floor's slope and tops out at 0.2, over the lane lines (0.11): equal tops flicker.
function Build.lip(s: any, d: number, parent: Instance)
	local function y(at: number): number
		return s.y0 + (s.y1 - s.y0) * (at - s.d0) / (s.d1 - s.d0)
	end
	local cf, len = Build.along((s.x0 + s.x1) / 2, d - 0.6, y(d - 0.6), d + 0.6, y(d + 0.6))
	Build.decor({
		Name = "Lip",
		Size = Vector3.new(s.x1 - s.x0, 0.1, len),
		CFrame = cf * CFrame.new(0, 0.15, 0),
		Material = NEON,
		Color = HAZARD,
		Parent = parent,
	})
end

-- Obstacles: `t` is a placed thing (Course.compile), across its X range, `t.tilt` the slope
-- it stands on (radians, up along the run).
local THINGS: { [string]: (t: any, parent: Instance) -> () } = {}
local TALL = Course.TALL

-- A frame at `x` on the thing's floor, `h` over it, tilted with the slope.
local function on(t: any, x: number, h: number): CFrame
	return CFrame.new(x, t.y, -t.d) * CFrame.Angles(t.tilt or 0, 0, 0) * CFrame.new(0, h, 0)
end

local function disc(t: any, x: number, r: number, parent: Instance)
	Build.decor({
		Name = "Mark",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, r * 2, r * 2),
		CFrame = on(t, x, 0.07) * CFrame.Angles(0, 0, math.rad(90)),
		Material = NEON,
		Color = HAZARD,
		Parent = parent,
	})
end

function THINGS.hurdle(t, parent)
	local h, w = TALL.hurdle, t.x1 - t.x0 - 1
	local cx = (t.x0 + t.x1) / 2
	Build.part({
		Name = "Hurdle",
		Shape = Enum.PartType.Cylinder, -- along X
		Size = Vector3.new(w, 2.6, 2.6),
		CFrame = on(t, cx, h - 1.3),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(188, 122, 66),
		Parent = parent,
	})
	for _, x in lanesIn(t.x0, t.x1) do
		for _, dx in { -3, 3 } do
			Build.decor({
				Name = "Band",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1, 2.8, 2.8),
				CFrame = on(t, x + dx, h - 1.3),
				Material = NEON,
				Color = HAZARD,
				Parent = parent,
			})
		end
	end
end

-- A block `tall` over the floor across the thing's range, its top half stud of Neon.
local function block(t: any, name: string, tall: number, thick: number, material: Enum.Material, color: Color3, parent: Instance): Part
	local w, cx, top = t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2, 0.5
	local p = Build.part({
		Name = name,
		Size = Vector3.new(w, tall - top, thick),
		CFrame = on(t, cx, (tall - top) / 2),
		Material = material,
		Color = color,
		Parent = parent,
	})
	Build.part({
		Name = name .. "Top",
		Size = Vector3.new(w, top, thick + 0.2),
		CFrame = on(t, cx, tall - top / 2),
		Material = NEON,
		Color = HAZARD,
		Parent = parent,
	})
	return p
end

function THINGS.wall(t, parent)
	block(t, "LowWall", TALL.wall, 2.4, Enum.Material.Brick, Color3.fromRGB(204, 62, 48), parent)
end

function THINGS.icewall(t, parent)
	local p = block(t, "IceWall", TALL.icewall, 2.4, Enum.Material.Ice, Color3.fromRGB(96, 178, 246), parent)
	ice(p)
end

function THINGS.fence(t, parent)
	local h, w, cx = TALL.fence, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local white = Color3.fromRGB(244, 240, 230)
	for i, y in { 1.1, 2.2 } do
		Build.part({
			Name = "Fence" .. i,
			Size = Vector3.new(w, 0.5, 0.5),
			CFrame = on(t, cx, y),
			Material = Enum.Material.WoodPlanks,
			Color = white,
			Parent = parent,
		})
	end
	Build.part({ Name = "FenceTop", Size = Vector3.new(w, 0.5, 0.7), CFrame = on(t, cx, h - 0.25), Material = NEON, Color = HAZARD, Parent = parent })
	for x = t.x0 + 1, t.x1 - 0.5, 4 do
		Build.part({
			Name = "Post",
			Size = Vector3.new(0.8, h - 0.5, 0.8),
			CFrame = on(t, x, (h - 0.5) / 2),
			Material = Enum.Material.WoodPlanks,
			Color = white,
			Parent = parent,
		})
	end
end

function THINGS.rocks(t, parent)
	local size = 4.6
	for i, x in lanesIn(t.x0, t.x1) do
		local rx = x + (i % 2) * 1.2 - 0.6
		Build.part({
			Name = "Rock",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size,
			CFrame = on(t, rx, TALL.rocks - size / 2),
			Material = Enum.Material.Slate,
			Color = Color3.fromRGB(178, 170, 160),
			Parent = parent,
		})
		disc(t, rx, 3.6, parent)
	end
end

local function cactus(x: number, y: number, d: number, scale: number, parent: Instance, bumper: boolean)
	local green = if bumper then Color3.fromRGB(40, 170, 64) else Color3.fromRGB(84, 134, 72)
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
		cactus(x, t.y, t.d, 1.25, parent, true)
		disc(t, x, 3.8, parent)
	end
end

function THINGS.snowman(t, parent)
	for _, x in lanesIn(t.x0, t.x1) do
		local y = 0
		for i, size in { 6, 4.4, 3.2 } do
			Build.part({
				Name = "Snowman" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * size,
				CFrame = on(t, x, y + size / 2 - 0.3),
				Material = Enum.Material.Snow,
				Color = Color3.fromRGB(250, 252, 255),
				Parent = parent,
			})
			y += size - 0.7
		end
		Build.decor({
			Name = "Scarf",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.9, 4, 4),
			CFrame = on(t, x, 5.4) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(214, 36, 44),
			Parent = parent,
		})
		Build.decor({
			Name = "Hat",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2.4, 2.4, 2.4),
			CFrame = on(t, x, y + 0.6) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(30, 30, 34),
			Parent = parent,
		})
		Build.decor({
			Name = "Nose",
			Size = Vector3.new(0.5, 0.5, 1.6),
			CFrame = on(t, x, y - 1.4) * CFrame.new(0, 0, 1.9),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(255, 130, 30),
			Parent = parent,
		})
		disc(t, x, 4.2, parent)
	end
end

-- A pendulum across the track: its parts swing around `Pivot`; `Blade` knocks you aside.
function THINGS.swing(t, parent)
	local top = t.y + 18
	local frame = Color3.fromRGB(46, 46, 54)
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(2.4, 19, 2.4),
			CFrame = CFrame.new(side * (Course.HALF + 2), t.y + 9.5, -t.d),
			Material = Enum.Material.Metal,
			Color = frame,
			Parent = parent,
		})
	end
	Build.decor({
		Name = "Beam",
		Size = Vector3.new(Course.HALF * 2 + 6.4, 1.8, 1.8),
		CFrame = CFrame.new(0, top + 0.8, -t.d),
		Material = Enum.Material.Metal,
		Color = frame,
		Parent = parent,
	})
	Build.decor({
		Name = "BeamMark",
		Size = Vector3.new(Course.HALF * 2 + 6.6, 0.5, 2),
		CFrame = CFrame.new(0, top - 0.2, -t.d),
		Material = NEON,
		Color = HAZARD,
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
		Size = Vector3.new(0.9, 11, 0.9),
		CFrame = CFrame.new(0, top - 5.5, -t.d),
		Material = Enum.Material.Metal,
		Color = frame,
		Parent = m,
	})
	Build.decor({
		Name = "Blade",
		Size = Vector3.new(7, 6, 1.6),
		CFrame = CFrame.new(0, top - 14, -t.d),
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(220, 44, 40),
		CastShadow = true,
		Parent = m,
	})
	for _, dy in { -3, 3 } do
		Build.decor({
			Name = "Edge",
			Size = Vector3.new(7.2, 0.6, 1.8),
			CFrame = CFrame.new(0, top - 14 + dy, -t.d),
			Material = NEON,
			Color = HAZARD,
			Parent = m,
		})
	end
end

-- A bar that turns around a post just over the ground: jump it.
function THINGS.sweeper(t, parent)
	local m = Build.model("Sweeper", parent)
	m:SetAttribute("Hazard", "sweeper")
	m:SetAttribute("Period", 3.4)
	local bar = 1.6
	Build.part({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 3, 3),
		CFrame = CFrame.new(0, t.y + 1.7, -t.d) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(214, 44, 40),
		Parent = m,
	})
	Build.decor({
		Name = "Bar",
		Size = Vector3.new(Course.HALF * 2 - 2, bar, bar),
		CFrame = CFrame.new(0, t.y + TALL.sweeper - bar / 2, -t.d),
		Material = NEON,
		Color = HAZARD,
		CastShadow = true,
		Parent = m,
	})
	-- Red ends, so its turn reads.
	for _, side in { -1, 1 } do
		Build.decor({
			Name = "Tip",
			Size = Vector3.new(2, bar + 0.2, bar + 0.2),
			CFrame = CFrame.new(side * (Course.HALF - 2), t.y + TALL.sweeper - bar / 2, -t.d),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(214, 44, 40),
			Parent = m,
		})
	end
end

function THINGS.lava(t, parent)
	local len = t.thing.len or 12
	local p = Build.part({
		Name = "Lava",
		Size = Vector3.new(t.x1 - t.x0, TALL.lava, len),
		CFrame = on(t, (t.x0 + t.x1) / 2, TALL.lava / 2 - 0.05) * CFrame.new(0, 0, -len / 2),
		Material = NEON,
		Color = Color3.fromRGB(255, 92, 20),
		CanCollide = false,
		Parent = parent,
	})
	p:SetAttribute("Hazard", "lava")
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 110, 40)
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = p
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
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(11 * s, 2.2 * s, 2.2 * s),
		CFrame = CFrame.new(x, y + 4.5 * s, -d) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(104, 74, 52),
		CastShadow = true,
		Parent = parent,
	})
	-- A crown of four balls, darker inside.
	local greens = { Color3.fromRGB(62, 120, 50), Color3.fromRGB(84, 146, 60), Color3.fromRGB(100, 160, 66), Color3.fromRGB(76, 136, 56) }
	for i, o in { { 0, 12, 0, 9 }, { 2.6, 10.4, 1.4, 6.6 }, { -2.4, 10.8, -1.2, 6.8 }, { 0.4, 14.6, -0.6, 6 } } do
		Build.decor({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * o[4] * s,
			CFrame = CFrame.new(x + o[1] * s, y + o[2] * s, -d + o[3] * s),
			Material = Enum.Material.Grass,
			Color = greens[i],
			CastShadow = true,
			Parent = parent,
		})
	end
end

function PROPS.bush(x, y, d, s, parent)
	for i, o in { { 0, 0, 5 }, { 2, 0.8, 3.6 } } do
		Build.decor({
			Name = "Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * o[3] * s,
			CFrame = CFrame.new(x + o[1] * s, y + (o[3] * 0.3 - o[2] * 0.2) * s, -d + o[2] * s),
			Material = Enum.Material.Grass,
			Color = if i == 1 then Color3.fromRGB(70, 128, 54) else Color3.fromRGB(96, 156, 62),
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
	-- A long puff: a big ball in the middle, smaller ones lower toward its ends.
	for i, o in { { -14, -2.5, 9 }, { -7, -0.5, 13 }, { 0, 1, 16 }, { 7, -0.5, 12 }, { 14, -2.5, 8 } } do
		Build.decor({
			Name = "Cloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * o[3] * s,
			CFrame = CFrame.new(x + o[1] * s, y + o[2] * s, -d + (i % 2) * 3 * s),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(255, 255, 255),
			Parent = parent,
		})
	end
end

-- A wooden fence along a span at `x`: posts every 10 studs, two rails between.
function Build.fence(x: number, span: any, parent: Instance)
	local wood = Color3.fromRGB(200, 178, 140)
	local n = math.max(1, math.round((span.d1 - span.d0) / 10))
	for i = 0, n do
		local d = span.d0 + (span.d1 - span.d0) * i / n
		local y = span.y0 + (span.y1 - span.y0) * i / n
		Build.decor({ Name = "Post", Size = Vector3.new(0.8, 5, 0.8), CFrame = CFrame.new(x, y + 1.5, -d), Material = Enum.Material.WoodPlanks, Color = wood, Parent = parent })
	end
	for _, h in { 1.6, 3.2 } do
		local cf, len = Build.along(x, span.d0, span.y0 + h, span.d1, span.y1 + h)
		Build.decor({ Name = "Rail", Size = Vector3.new(0.4, 0.5, len), CFrame = cf, Material = Enum.Material.WoodPlanks, Color = wood, Parent = parent })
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

-- The newer zones' obstacles and props: jungle ruins, a pirate beach, candy land and a neon
-- city. They keep their own small helpers, so this block stands apart from the ones above.

local M = Enum.Material
local CYLINDER, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local FACING = CFrame.Angles(0, math.rad(90), 0) -- a cylinder along the run

-- A frame at `x` on a thing's floor, `h` over it, tilted with the slope.
local function stand(t: any, x: number, h: number): CFrame
	return CFrame.new(x, t.y, -t.d) * CFrame.Angles(t.tilt or 0, 0, 0) * CFrame.new(0, h, 0)
end

-- The lane centers a thing covers.
local function centers(t: any): { number }
	local list = {}
	for _, x in Course.LANES do
		if x > t.x0 and x < t.x1 then
			table.insert(list, x)
		end
	end
	return list
end

-- The yellow disc under something to dodge.
local function spot(t: any, x: number, r: number, parent: Instance)
	Build.decor({
		Name = "Mark",
		Shape = CYLINDER,
		Size = Vector3.new(0.1, r * 2, r * 2),
		CFrame = stand(t, x, 0.07) * UPRIGHT,
		Material = NEON,
		Color = HAZARD,
		Parent = parent,
	})
end

-- Something to jump, `tall` over the floor and `width` wide at `x` (default: the thing's lanes),
-- its top half stud Neon.
local function capped(t: any, name: string, tall: number, thick: number, material: Enum.Material, color: Color3, parent: Instance, x: number?, width: number?): Part
	local cx, w, top = x or (t.x0 + t.x1) / 2, width or (t.x1 - t.x0 - 1), 0.5
	local p = Build.part({
		Name = name,
		Size = Vector3.new(w, tall - top, thick),
		CFrame = stand(t, cx, (tall - top) / 2),
		Material = material,
		Color = color,
		Parent = parent,
	})
	Build.part({ Name = name .. "Top", Size = Vector3.new(w, top, thick + 0.2), CFrame = stand(t, cx, tall - top / 2), Material = NEON, Color = HAZARD, Parent = parent })
	return p
end

-- Something that rolls or flies from `from` to `to` in `seconds`, then waits `rest` hidden, again
-- and again (Hazards.luau moves it): its parts go in the model, built at `from`, and the one
-- named `Body` knocks you back. `roll` is its radius when it rolls.
local function shuttle(name: string, from: Vector3, to: Vector3, seconds: number, rest: number, roll: number?, parent: Instance): Model
	local m = Build.model(name, parent)
	m:SetAttribute("Hazard", "shuttle")
	m:SetAttribute("From", from)
	m:SetAttribute("To", to)
	m:SetAttribute("Period", seconds + rest)
	m:SetAttribute("Move", seconds / (seconds + rest))
	m:SetAttribute("Phase", (from.Z % 11) / 11) -- neighbours out of step
	m:SetAttribute("Push", Vector3.new(0, 30, 42)) -- up and back the way you came
	if roll then
		m:SetAttribute("Roll", roll)
	end
	return m
end

-- Yellow lines along the edges of a rolling thing's lane, `len` on from the thing.
local function trail(t: any, len: number, parent: Instance)
	for _, x in { t.x0 + 0.8, t.x1 - 0.8 } do
		Build.decor({
			Name = "Trail",
			Size = Vector3.new(0.6, 0.1, len),
			CFrame = stand(t, x, 0.15) * CFrame.new(0, 0, -len / 2),
			Material = NEON,
			Color = HAZARD,
			Parent = parent,
		})
	end
end

-- Jungle ruins.

function THINGS.log(t, parent)
	local h, w = TALL.log, t.x1 - t.x0 - 1
	Build.part({
		Name = "Log",
		Shape = CYLINDER,
		Size = Vector3.new(w, h, h),
		CFrame = stand(t, (t.x0 + t.x1) / 2, h / 2),
		Material = M.Wood,
		Color = Color3.fromRGB(104, 76, 50),
		Parent = parent,
	})
	for _, x in centers(t) do
		for _, dx in { -3, 3 } do
			Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(1, h + 0.2, h + 0.2), CFrame = stand(t, x + dx, h / 2), Material = NEON, Color = HAZARD, Parent = parent })
		end
	end
end

function THINGS.ruin(t, parent)
	capped(t, "Ruin", TALL.ruin, 3, M.Cobblestone, Color3.fromRGB(132, 134, 118), parent)
end

-- A log swinging across the track from a temple gate: Hazards.luau swings it like the blades.
function THINGS.swinglog(t, parent)
	local top = t.y + 17
	local stone = Color3.fromRGB(122, 124, 108)
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Pillar",
			Size = Vector3.new(3.4, 19, 3.4),
			CFrame = CFrame.new(side * (Course.HALF + 2.8), t.y + 9.5, -t.d),
			Material = M.Cobblestone,
			Color = stone,
			Parent = parent,
		})
	end
	Build.decor({
		Name = "Lintel",
		Size = Vector3.new(Course.HALF * 2 + 10, 2.6, 4),
		CFrame = CFrame.new(0, top + 1.5, -t.d),
		Material = M.Cobblestone,
		Color = stone,
		CastShadow = true,
		Parent = parent,
	})
	Build.decor({ Name = "LintelMark", Size = Vector3.new(Course.HALF * 2 + 6, 0.5, 4.1), CFrame = CFrame.new(0, top + 0.05, -t.d), Material = NEON, Color = HAZARD, Parent = parent })
	local m = Build.model("Swing", parent)
	m:SetAttribute("Hazard", "swing")
	m:SetAttribute("Angle", 58)
	m:SetAttribute("Period", 3.4)
	m:SetAttribute("Phase", (t.d % 7) / 7)
	Build.decor({ Name = "Pivot", Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(0, top, -t.d), Parent = m })
	for _, dz in { -2.6, 2.6 } do
		Build.decor({
			Name = "Vine",
			Size = Vector3.new(0.5, 13, 0.5),
			CFrame = CFrame.new(0, top - 6.5, -t.d + dz),
			Material = M.Grass,
			Color = Color3.fromRGB(58, 102, 44),
			Parent = m,
		})
	end
	local at = CFrame.new(0, top - 13, -t.d) * FACING
	Build.decor({ Name = "Blade", Shape = CYLINDER, Size = Vector3.new(7, 3.4, 3.4), CFrame = at, Material = M.Wood, Color = Color3.fromRGB(110, 80, 52), CastShadow = true, Parent = m })
	for _, dx in { -3.3, 3.3 } do
		Build.decor({ Name = "Edge", Shape = CYLINDER, Size = Vector3.new(0.4, 3.6, 3.6), CFrame = at * CFrame.new(dx, 0, 0), Material = NEON, Color = HAZARD, Parent = m })
	end
end

-- A boulder rolling down its lane toward you, from the far end of `len`.
function THINGS.boulder(t, parent)
	local len, r = t.thing.len or 30, 3
	for _, x in centers(t) do
		local at = CFrame.new(x, t.y + r, -(t.d + len))
		local m = shuttle("Boulder", at.Position, Vector3.new(x, t.y + r, -t.d), len / 16, 0.9, r, parent)
		Build.decor({ Name = "Body", Shape = BALL, Size = Vector3.one * r * 2, CFrame = at, Material = M.Slate, Color = Color3.fromRGB(146, 140, 124), CastShadow = true, Parent = m })
		for _, turn in { 0, 90 } do
			Build.decor({
				Name = "Band",
				Shape = CYLINDER,
				Size = Vector3.new(0.6, r * 2 + 0.3, r * 2 + 0.3),
				CFrame = at * CFrame.Angles(0, math.rad(turn), 0),
				Material = NEON,
				Color = HAZARD,
				Parent = m,
			})
		end
	end
	trail(t, len, parent)
end

-- Pirate beach.

function THINGS.crate(t, parent)
	for _, x in centers(t) do
		capped(t, "Crate", TALL.crate, 4, M.WoodPlanks, Color3.fromRGB(176, 128, 78), parent, x, 9)
		Build.decor({ Name = "Plank", Size = Vector3.new(9.2, 0.7, 4.2), CFrame = stand(t, x, 1.8), Material = M.WoodPlanks, Color = Color3.fromRGB(122, 84, 50), Parent = parent })
	end
end

-- A barrel rolling down its lane toward you, from the far end of `len`.
function THINGS.barrel(t, parent)
	local len, r = t.thing.len or 30, 2.2
	for _, x in centers(t) do
		local at = CFrame.new(x, t.y + r, -(t.d + len))
		local m = shuttle("Barrel", at.Position, Vector3.new(x, t.y + r, -t.d), len / 14, 0.9, r, parent)
		Build.decor({ Name = "Body", Shape = CYLINDER, Size = Vector3.new(5, r * 2, r * 2), CFrame = at, Material = M.Wood, Color = Color3.fromRGB(138, 90, 52), CastShadow = true, Parent = m })
		for _, dx in { -1.7, 1.7 } do
			Build.decor({ Name = "Hoop", Shape = CYLINDER, Size = Vector3.new(0.5, r * 2 + 0.2, r * 2 + 0.2), CFrame = at * CFrame.new(dx, 0, 0), Material = NEON, Color = HAZARD, Parent = m })
		end
	end
	trail(t, len, parent)
end

-- A cannon off the dock's left side firing a ball across it, its line dashed on the planks.
function THINGS.cannon(t, parent)
	local y, z = t.y + 3, -t.d
	local m = shuttle("Cannonball", Vector3.new(-27, y, z), Vector3.new(27, y, z), 0.9, 1.7, nil, parent)
	Build.decor({ Name = "Body", Shape = BALL, Size = Vector3.one * 3, CFrame = CFrame.new(-27, y, z), Material = M.Metal, Color = Color3.fromRGB(34, 34, 38), CastShadow = true, Parent = m })
	Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(0.4, 3.4, 3.4), CFrame = CFrame.new(-27, y, z) * FACING, Material = NEON, Color = HAZARD, Parent = m })
	local wood = Color3.fromRGB(110, 74, 46)
	Build.decor({ Name = "Stand", Size = Vector3.new(9, 1, 8), CFrame = CFrame.new(-29.5, t.y - 0.5, z), Material = M.WoodPlanks, Color = wood, Parent = parent })
	Build.decor({ Name = "Carriage", Size = Vector3.new(4, 1.6, 2.6), CFrame = CFrame.new(-30.4, t.y + 1.3, z), Material = M.Wood, Color = wood, Parent = parent })
	Build.decor({ Name = "Gun", Shape = CYLINDER, Size = Vector3.new(6, 2.4, 2.4), CFrame = CFrame.new(-29.6, y, z), Material = M.Metal, Color = Color3.fromRGB(44, 44, 50), CastShadow = true, Parent = parent })
	Build.decor({ Name = "Muzzle", Shape = CYLINDER, Size = Vector3.new(0.5, 2.9, 2.9), CFrame = CFrame.new(-26.6, y, z), Material = NEON, Color = HAZARD, Parent = parent })
	for _, dz in { -1.6, 1.6 } do
		Build.decor({
			Name = "Wheel",
			Shape = CYLINDER,
			Size = Vector3.new(0.6, 2.4, 2.4),
			CFrame = CFrame.new(-30.4, t.y + 1.2, z + dz) * FACING,
			Material = M.Wood,
			Color = Color3.fromRGB(80, 54, 34),
			Parent = parent,
		})
	end
	for x = -15, 15, 6 do
		Build.decor({ Name = "Mark", Size = Vector3.new(3, 0.1, 0.8), CFrame = stand(t, x, 0.15), Material = NEON, Color = HAZARD, Parent = parent })
	end
end

-- Candy land.

-- A pad that throws you up over the gap after it (Course.BOUNCE, tested to land on floor).
function THINGS.pad(t, parent)
	local len, w, cx = t.thing.len or 5, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local pad = Build.decor({
		Name = "Pad",
		Size = Vector3.new(w, 0.3, len),
		CFrame = stand(t, cx, 0.1) * CFrame.new(0, 0, -len / 2),
		Material = NEON,
		Color = Color3.fromRGB(255, 70, 190),
		Parent = parent,
	})
	for i = 1, 3 do
		Build.decor({
			Name = "Stripe",
			Size = Vector3.new(w, 0.1, 0.5),
			CFrame = stand(t, cx, 0.3) * CFrame.new(0, 0, -len * i / 4),
			Material = NEON,
			Color = Color3.fromRGB(255, 255, 255),
			Parent = parent,
		})
	end
	local sparkle = Instance.new("ParticleEmitter") -- the emitter's own texture
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.Rate = 24
	sparkle.Lifetime = NumberRange.new(0.6, 1.2)
	sparkle.Speed = NumberRange.new(10, 16)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 110, 210))
	sparkle.Parent = pad
	local trigger = Build.part({
		Name = "Bounce",
		Size = Vector3.new(w, 10, len),
		CFrame = stand(t, cx, 5) * CFrame.new(0, 0, -len / 2),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	trigger:SetAttribute("Hazard", "bounce")
	trigger:SetAttribute("Launch", Course.BOUNCE)
end

local SWEETS = { Color3.fromRGB(255, 76, 116), Color3.fromRGB(110, 214, 90), Color3.fromRGB(168, 96, 236) }

-- A gumdrop in each lane that bounces you back, like the cacti.
function THINGS.gumdrop(t, parent)
	for _, x in centers(t) do
		local p = Build.part({
			Name = "Gumdrop",
			Shape = BALL,
			Size = Vector3.one * 7,
			CFrame = stand(t, x, 2.2),
			Material = M.Sand,
			Color = SWEETS[Course.lane(x)],
			Parent = parent,
		})
		p:SetAttribute("Hazard", "bumper")
		spot(t, x, 4.6, parent)
	end
end

-- A candy-cane sweeper bar to jump (Hazards.luau turns it like the sweepers).
function THINGS.cane(t, parent)
	local m = Build.model("Cane", parent)
	m:SetAttribute("Hazard", "sweeper")
	m:SetAttribute("Period", 3.2)
	local red, white = Color3.fromRGB(226, 40, 60), Color3.fromRGB(252, 250, 246)
	local bar, edge = 1.4, 0.3
	local y = t.y + TALL.cane - edge - bar / 2
	Build.part({
		Name = "Hub",
		Shape = CYLINDER,
		Size = Vector3.new(3.4, 3, 3),
		CFrame = CFrame.new(0, t.y + 1.7, -t.d) * UPRIGHT,
		Material = M.SmoothPlastic,
		Color = red,
		Parent = m,
	})
	Build.decor({ Name = "Bar", Size = Vector3.new(Course.HALF * 2 - 2, bar, bar), CFrame = CFrame.new(0, y, -t.d), Material = M.SmoothPlastic, Color = white, CastShadow = true, Parent = m })
	for i = -7, 7, 2 do
		Build.decor({ Name = "Stripe", Size = Vector3.new(1.1, bar + 0.1, bar + 0.1), CFrame = CFrame.new(i * 2.2, y, -t.d), Material = M.SmoothPlastic, Color = red, Parent = m })
	end
	Build.decor({
		Name = "Edge",
		Size = Vector3.new(Course.HALF * 2 - 2, edge, bar + 0.2),
		CFrame = CFrame.new(0, y + bar / 2 + edge / 2, -t.d),
		Material = NEON,
		Color = HAZARD,
		Parent = m,
	})
end

-- A caramel patch `len` long that slows you while you're on it.
function THINGS.caramel(t, parent)
	local len, w, cx = t.thing.len or 12, t.x1 - t.x0 - 0.6, (t.x0 + t.x1) / 2
	local p = Build.part({
		Name = "Caramel",
		Size = Vector3.new(w, 0.3, len),
		CFrame = stand(t, cx, 0.03) * CFrame.new(0, 0, -len / 2),
		Material = M.SmoothPlastic,
		Color = Color3.fromRGB(186, 112, 40),
		Reflectance = 0.2,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	p:SetAttribute("Hazard", "sticky")
	for _, dz in { 0.4, len - 0.4 } do
		Build.decor({ Name = "Mark", Size = Vector3.new(w, 0.1, 0.8), CFrame = stand(t, cx, 0.23) * CFrame.new(0, 0, -dz), Material = NEON, Color = HAZARD, Parent = parent })
	end
end

function THINGS.wafer(t, parent)
	capped(t, "Wafer", TALL.wafer, 2.4, M.SmoothPlastic, Color3.fromRGB(230, 186, 120), parent)
	for _, h in { 1.2, 2.4 } do
		Build.decor({
			Name = "Cream",
			Size = Vector3.new(t.x1 - t.x0 - 0.9, 0.35, 2.5),
			CFrame = stand(t, (t.x0 + t.x1) / 2, h),
			Material = M.SmoothPlastic,
			Color = Color3.fromRGB(255, 170, 204),
			Parent = parent,
		})
	end
end

-- Neon city.

function THINGS.vent(t, parent)
	for _, x in centers(t) do
		capped(t, "Vent", TALL.vent, 4.4, M.Metal, Color3.fromRGB(148, 154, 164), parent, x, 9)
		Build.decor({
			Name = "Fan",
			Shape = CYLINDER,
			Size = Vector3.new(0.2, 2.8, 2.8),
			CFrame = stand(t, x, 1.8) * CFrame.new(0, 0, 2.25) * FACING,
			Material = M.DiamondPlate,
			Color = Color3.fromRGB(60, 62, 70),
			Parent = parent,
		})
	end
end

function THINGS.pipe(t, parent)
	local d, w, cx = 2.4, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local h = TALL.pipe - d / 2
	Build.part({ Name = "Pipe", Shape = CYLINDER, Size = Vector3.new(w, d, d), CFrame = stand(t, cx, h), Material = M.Metal, Color = Color3.fromRGB(120, 128, 140), Parent = parent })
	for _, x in centers(t) do
		for _, dx in { -3, 3 } do
			Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(1, d + 0.2, d + 0.2), CFrame = stand(t, x + dx, h), Material = NEON, Color = HAZARD, Parent = parent })
		end
	end
	for _, x in { t.x0 + 1, t.x1 - 1 } do
		Build.decor({ Name = "Foot", Size = Vector3.new(1, h, 1.4), CFrame = stand(t, x, h / 2), Material = M.Metal, Color = Color3.fromRGB(60, 62, 70), Parent = parent })
	end
end

-- A laser gate across its lanes: beams on for `On` of every `Period` seconds, blinking for `Warn`
-- before (Hazards.luau). A gate over the middle lane and one beside it take turns.
function THINGS.laser(t, parent)
	local w, cx = t.x1 - t.x0, (t.x0 + t.x1) / 2
	local m = Build.model("Laser", parent)
	m:SetAttribute("Hazard", "laser")
	m:SetAttribute("Period", 2.4)
	m:SetAttribute("On", 1)
	m:SetAttribute("Warn", 0.6)
	m:SetAttribute("Phase", if t.x0 < 0 and t.x1 > 0 then 0 else 0.5)
	for _, x in { t.x0 + 0.4, t.x1 - 0.4 } do
		Build.decor({ Name = "Post", Size = Vector3.new(0.8, 8.6, 0.8), CFrame = stand(t, x, 4.3), Material = M.Metal, Color = Color3.fromRGB(40, 42, 52), Parent = m })
		Build.decor({ Name = "Cap", Size = Vector3.new(1, 0.6, 1), CFrame = stand(t, x, 8.9), Material = NEON, Color = HAZARD, Parent = m })
	end
	for _, h in { 0.9, 2.5, 4.1, 5.7, 7.3 } do
		Build.decor({ Name = "Beam", Size = Vector3.new(w - 1.6, 0.3, 0.3), CFrame = stand(t, cx, h), Material = NEON, Color = Color3.fromRGB(255, 40, 120), Parent = m })
	end
	-- Where a runner's middle burns: Hazards.luau's touch check adds a body's width around it.
	Build.decor({ Name = "Zone", Size = Vector3.new(math.max(w - 2.4, 1), 9, 0.6), CFrame = stand(t, cx, 4.5), Transparency = 1, Parent = m })
	Build.decor({ Name = "Mark", Size = Vector3.new(w - 0.6, 0.1, 1.2), CFrame = stand(t, cx, 0.15), Material = NEON, Color = HAZARD, Parent = m })
end

-- Props.

function PROPS.jungletree(x, y, d, s, parent)
	local bark = Color3.fromRGB(92, 70, 50)
	Build.decor({
		Name = "Trunk",
		Shape = CYLINDER,
		Size = Vector3.new(36 * s, 4.4 * s, 4.4 * s),
		CFrame = CFrame.new(x, y + 17 * s, -d) * UPRIGHT,
		Material = M.Wood,
		Color = bark,
		CastShadow = true,
		Parent = parent,
	})
	for i = 0, 2 do
		Build.decor({
			Name = "Root",
			Size = Vector3.new(1.2 * s, 6 * s, 6 * s),
			CFrame = CFrame.new(x, y + 1.6 * s, -d) * CFrame.Angles(0, i * 2.1 + x % 1, 0) * CFrame.new(0, 0, 2.6 * s) * CFrame.Angles(0.5, 0, 0),
			Material = M.Wood,
			Color = bark,
			Parent = parent,
		})
	end
	local greens = { Color3.fromRGB(46, 96, 40), Color3.fromRGB(64, 118, 46), Color3.fromRGB(54, 108, 52) }
	for i, o in { { 0, 37, 0, 26 }, { 7, 33, 4, 18 }, { -6, 34, -5, 20 } } do
		Build.decor({
			Name = "Leaves",
			Shape = BALL,
			Size = Vector3.one * o[4] * s,
			CFrame = CFrame.new(x + o[1] * s, y + o[2] * s, -d + o[3] * s),
			Material = M.LeafyGrass,
			Color = greens[i],
			Parent = parent,
		})
	end
	for _, o in { { 6, 3 }, { -5, -4 } } do
		Build.decor({
			Name = "Vine",
			Size = Vector3.new(0.4 * s, 14 * s, 0.4 * s),
			CFrame = CFrame.new(x + o[1] * s, y + 22 * s, -d + o[2] * s),
			Material = M.Grass,
			Color = Color3.fromRGB(58, 102, 44),
			Parent = parent,
		})
	end
end

-- A broken temple pillar with moss on top.
function PROPS.pillar(x, y, d, s, parent)
	local stone = Color3.fromRGB(122, 124, 108)
	local h = 12 * s
	Build.decor({
		Name = "Pillar",
		Size = Vector3.new(3.4 * s, h, 3.4 * s),
		CFrame = CFrame.new(x, y + h / 2 - 0.5, -d),
		Material = M.Cobblestone,
		Color = stone,
		CastShadow = true,
		Parent = parent,
	})
	Build.decor({
		Name = "Broken",
		Size = Vector3.new(3.6 * s, 2.4 * s, 3.6 * s),
		CFrame = CFrame.new(x, y + h + 0.4 * s, -d) * CFrame.Angles(0.25, x % 1, 0.3),
		Material = M.Cobblestone,
		Color = stone,
		Parent = parent,
	})
	Build.decor({ Name = "Moss", Shape = BALL, Size = Vector3.one * 2.6 * s, CFrame = CFrame.new(x, y + h + 1.4 * s, -d), Material = M.LeafyGrass, Color = Color3.fromRGB(70, 122, 50), Parent = parent })
end

-- What's left of a temple wall, along the run.
function PROPS.ruinwall(x, y, d, s, parent)
	local stone = Color3.fromRGB(116, 118, 102)
	for i, o in { { 0, 9, 8 }, { 7, 6, 6 }, { 12.5, 3, 5 } } do
		Build.decor({
			Name = "Wall" .. i,
			Size = Vector3.new(2.4, o[2], o[3]) * s,
			CFrame = CFrame.new(x, y + o[2] * s / 2 - 0.5, -d - o[1] * s),
			Material = M.Cobblestone,
			Color = stone,
			CastShadow = true,
			Parent = parent,
		})
	end
end

-- A palm leaning toward the track.
function PROPS.palm(x, y, d, s, parent)
	local lean = -math.sign(x)
	local top = Vector3.zero
	for i = 0, 2 do
		local p = Vector3.new(x + lean * i * i * 0.6 * s, y + (2.4 + i * 4.6) * s, -d)
		Build.decor({
			Name = "Trunk",
			Shape = CYLINDER,
			Size = Vector3.new(5 * s, (1.9 - i * 0.25) * s, (1.9 - i * 0.25) * s),
			CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90 - lean * i * 7)),
			Material = M.Wood,
			Color = Color3.fromRGB(150, 116, 76),
			CastShadow = true,
			Parent = parent,
		})
		top = p + Vector3.new(lean * i * 0.4 * s, 2.4 * s, 0)
	end
	for k = 0, 5 do
		Build.decor({
			Name = "Leaf",
			Size = Vector3.new(1.8 * s, 0.3 * s, 9 * s),
			CFrame = CFrame.new(top) * CFrame.Angles(0, k * math.pi / 3 + x % 1, 0) * CFrame.Angles(-0.4, 0, 0) * CFrame.new(0, 0, -4.3 * s),
			Material = M.LeafyGrass,
			Color = if k % 2 == 0 then Color3.fromRGB(70, 150, 60) else Color3.fromRGB(90, 168, 70),
			CastShadow = true,
			Parent = parent,
		})
	end
	Build.decor({ Name = "Coconuts", Shape = BALL, Size = Vector3.one * 1.6 * s, CFrame = CFrame.new(top - Vector3.new(0, 0.8 * s, 0)), Material = M.Wood, Color = Color3.fromRGB(96, 66, 40), Parent = parent })
end

-- A lollipop on its stick, facing the track.
function PROPS.lolly(x, y, d, s, parent)
	local i = math.floor(math.abs(x + d)) % #SWEETS + 1
	local white = Color3.fromRGB(252, 250, 246)
	Build.decor({ Name = "Stick", Shape = CYLINDER, Size = Vector3.new(10 * s, 0.6 * s, 0.6 * s), CFrame = CFrame.new(x, y + 5 * s, -d) * UPRIGHT, Material = M.SmoothPlastic, Color = white, Parent = parent })
	for j, o in { { 1.2, 7, SWEETS[i] }, { 1.3, 4.4, white }, { 1.4, 1.8, SWEETS[i % #SWEETS + 1] } } do
		Build.decor({
			Name = "Candy" .. j,
			Shape = CYLINDER,
			Size = Vector3.new(o[1] :: number, o[2] :: number, o[2] :: number) * s,
			CFrame = CFrame.new(x, y + 12.5 * s, -d) * FACING,
			Material = M.SmoothPlastic,
			Color = o[3],
			CastShadow = j == 1,
			Parent = parent,
		})
	end
end

-- A candy cane stuck in the ground, its hook toward the run.
function PROPS.candycane(x, y, d, s, parent)
	local red, white = Color3.fromRGB(226, 40, 60), Color3.fromRGB(252, 250, 246)
	Build.decor({
		Name = "Cane",
		Shape = CYLINDER,
		Size = Vector3.new(14 * s, 1.4 * s, 1.4 * s),
		CFrame = CFrame.new(x, y + 7 * s, -d) * UPRIGHT,
		Material = M.SmoothPlastic,
		Color = white,
		CastShadow = true,
		Parent = parent,
	})
	for _, h in { 2, 5, 8, 11 } do
		Build.decor({ Name = "Stripe", Shape = CYLINDER, Size = Vector3.new(0.9, 1.5, 1.5) * s, CFrame = CFrame.new(x, y + h * s, -d) * UPRIGHT, Material = M.SmoothPlastic, Color = red, Parent = parent })
	end
	Build.decor({ Name = "Hook", Size = Vector3.new(1.4, 1.4, 3.6) * s, CFrame = CFrame.new(x, y + 14.3 * s, -d - 1.1 * s), Material = M.SmoothPlastic, Color = red, Parent = parent })
	Build.decor({ Name = "Tip", Size = Vector3.new(1.4, 2.6, 1.4) * s, CFrame = CFrame.new(x, y + 13.3 * s, -d - 2.9 * s), Material = M.SmoothPlastic, Color = white, Parent = parent })
end

-- A gumdrop sunk in the ground, for scenery.
function PROPS.gumdrop(x, y, d, s, parent)
	Build.decor({
		Name = "Gumdrop",
		Shape = BALL,
		Size = Vector3.one * 6 * s,
		CFrame = CFrame.new(x, y + 1.2 * s, -d),
		Material = M.Sand,
		Color = SWEETS[math.floor(math.abs(x * 3 + d)) % #SWEETS + 1],
		CastShadow = true,
		Parent = parent,
	})
end

return Build
