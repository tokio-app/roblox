--!strict
-- What the levels build with: parts, terrain along the run, the track's pieces, obstacles and
-- props. Positions come in the course's numbers (`d` along the run, `z = -d`).
-- Moving and hazard parts only get a `Hazard` attribute here; Hazards.luau runs them in a game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Course = require(ReplicatedStorage:WaitForChild("Runner"):WaitForChild("Course")) :: any

local Build = {}

-- `tile` and `platform`: how its crumbling tiles and moving platforms look.
export type Look = {
	material: Enum.Material,
	color: Color3,
	line: Color3?,
	edge: { material: Enum.Material, color: Color3 }?,
	tile: { material: Enum.Material, color: Color3 }?,
	platform: { material: Enum.Material, color: Color3 }?,
}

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
-- Terrain draws its surface about 2 studs over a voxel's filled share, so `top` shows that much higher.
function Build.fill(d0: number, y0: number, d1: number, y1: number, x0: number, x1: number, bottom: number, top: number, material: Enum.Material)
	local cf, len = Build.along((x0 + x1) / 2, d0, y0, d1, y1)
	terrain:FillBlock(cf * CFrame.new(0, (bottom + top) / 2, 0), Vector3.new(x1 - x0, top - bottom, len + 2), material)
end

-- A level box of terrain under a span, from `bottom` under its lower end to `top` over its
-- higher one, a stud past its ends. Unlike `fill` it doesn't tilt with a slope, which slides a
-- deep fill along the run.
function Build.drop(span: any, x0: number, x1: number, bottom: number, top: number, material: Enum.Material)
	local lo, hi = math.min(span.y0, span.y1) + bottom, math.max(span.y0, span.y1) + top
	local cf = CFrame.new((x0 + x1) / 2, (lo + hi) / 2, -(span.d0 + span.d1) / 2)
	terrain:FillBlock(cf, Vector3.new(x1 - x0, hi - lo, span.d1 - span.d0 + 2), material)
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

-- A cone of terrain rings on ground at `y`, `base` its radius and `height` tall, narrowing faster
-- near its top and leaning toward `lean`; `cap` above `from` of its height.
function Build.cone(x: number, y: number, d: number, base: number, height: number, lean: Vector2, body: Enum.Material, cap: Enum.Material, from: number)
	local step = 4 -- a voxel: thicker rings show as terraces
	local n = math.ceil(height / step)
	local sunk = base * 0.1 -- its foot goes into the ground, so a slope doesn't show under it
	for i = 0, n - 1 do
		local f = i / n
		local r = base * (1 - f) ^ 1.3 + 3
		local at = Vector3.new(x + lean.X * f, y - sunk + (height + sunk) * f + step / 2, -d + lean.Y * f)
		terrain:FillCylinder(CFrame.new(at), step + 1, r, if f >= from then cap else body)
	end
end

-- A mountain on ground at `y`: a peak about `r` high over a foot of `r`, leaning a little, a
-- lower shoulder beside it, and `cap` on the upper part of both.
function Build.mountain(x: number, y: number, d: number, r: number, body: Enum.Material, cap: Enum.Material)
	local a = (x * 0.37 + d * 0.11) % (2 * math.pi) -- its own turn, the same every build
	local lean = Vector2.new(math.cos(a), math.sin(a)) * r * 0.22
	Build.cone(x, y, d, r, r * 1.15, lean, body, cap, 0.62)
	Build.cone(x - math.cos(a) * r * 0.5, y, d + math.sin(a) * r * 0.5, r * 0.6, r * 0.62, lean * 0.5, body, cap, 0.72)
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
-- The hazard mark's yellow is plain: in Neon it bloomed into a glow that was too much (the user's call).
local MARK = Enum.Material.SmoothPlastic
Build.MARK = MARK -- Map.build lights them up in a level at night

-- A strip along a floor solid, `x` across it and `lift` over its top.
local function strip(s: any, x: number, width: number, lift: number, color: Color3, material: Enum.Material, parent: Instance, name: string)
	local cf, len = Build.along(x, s.d0, s.y0, s.d1, s.y1)
	Build.decor({
		Name = name,
		Size = Vector3.new(width, 0.1, len - 0.1), -- short of the ends: neighbours overlapped at slope changes
		CFrame = cf * CFrame.new(0, lift, 0),
		Material = material,
		Color = color,
		Parent = parent,
	})
end

-- A solid of the course: floor slabs, crumbling tiles and moving platforms. A floor's look
-- may give `line` (the marks between lanes) and `edge` (a curb along the track's sides).
-- `wide` widens it by 0.12: neighbours alternate, so their sides never share a plane where they
-- overlap at a change of slope (equal faces flicker).
function Build.solid(s: any, look: Look, parent: Instance, wide: boolean?): Part
	local piece = s.piece
	-- A bridge is a deck of planks, thin over the drop under it.
	local thick = if s.kind == "tile" then 1.5 elseif piece.width then 1.4 elseif s.kind == "floor" then 6 else 3
	local cf, len = Build.along((s.x0 + s.x1) / 2, s.d0, s.y0, s.d1, s.y1)
	local p = Build.part({
		Name = if s.kind == "floor" then "Floor" elseif s.kind == "tile" then "Tile" else "Platform",
		-- Exactly its length: tops meet flush at every seam, where overlapping ends flicker.
		Size = Vector3.new(s.x1 - s.x0 + (if wide then 0.12 else 0), thick, len), -- its curbs move out as much
		CFrame = cf * CFrame.new(0, -thick / 2, 0),
		Material = look.material,
		Color = look.color,
		Parent = parent,
	})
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
					-- Against the slab's side, never into it: a curb's end overlapping the slab's flickers.
					local ecf, elen = Build.along(x + side * (if wide then 1.26 else 1.2), s.d0, s.y0, s.d1, s.y1)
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
	if piece.width and s.kind == "floor" then
		-- Beams under its edges, and a post at each corner.
		for _, side in { -1, 1 } do
			local x = side * ((s.x1 - s.x0) / 2 - 0.5)
			local wood = Color3.fromRGB(92, 64, 42)
			Build.decor({ Name = "Beam", Size = Vector3.new(0.8, 1.2, len - 0.2), CFrame = cf * CFrame.new(x, -1.8, 0), Material = Enum.Material.Wood, Color = wood, Parent = parent })
			for _, e in { -1, 1 } do
				local at = cf * CFrame.new(x, 0.4, e * (len / 2 - 0.4))
				Build.decor({ Name = "Post", Size = Vector3.new(0.7, 3.6, 0.7), CFrame = at, Material = Enum.Material.Wood, Color = wood, Parent = parent })
			end
		end
	end
	if s.kind == "tile" then
		p:SetAttribute("Hazard", "crumble")
		local tile = look.tile or { material = Enum.Material.CrackedLava, color = Color3.fromRGB(255, 120, 50) }
		p.Material = tile.material
		p.Color = tile.color
	elseif s.kind == "platform" then
		local pl = s.platform
		p:SetAttribute("Hazard", "mover")
		p:SetAttribute("Axis", pl.axis)
		p:SetAttribute("Travel", pl.travel)
		p:SetAttribute("Period", pl.period)
		p:SetAttribute("Phase", pl.phase or 0)
		local raft = look.platform or { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(236, 232, 222) }
		p.Material = raft.material
		p.Color = raft.color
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
		Size = Vector3.new(s.x1 - s.x0 - 0.2, 0.1, len),
		CFrame = cf * CFrame.new(0, 0.15, 0),
		Material = MARK,
		Color = HAZARD,
		Parent = parent,
	})
end

-- Obstacles: `t` is a placed thing (Course.compile), across its X range, `t.tilt` the slope
-- it stands on (radians, up along the run). Each faces the runner, who comes from +Z.
local THINGS: { [string]: (t: any, parent: Instance) -> () } = {}
local TALL = Course.TALL
local M = Enum.Material

local UP = CFrame.Angles(0, 0, math.pi / 2) -- turns a cylinder's axis (X) up
local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- turns it along a frame's look

-- The level a placed thing is in, by id, for looks that change with the land.
local function levelOf(t: any): string
	return Course.ORDER[t.level] or ""
end

-- A frame at `x` on the thing's floor, `h` over it, tilted with the slope.
local function on(t: any, x: number, h: number): CFrame
	return CFrame.new(x, t.y, -t.d) * CFrame.Angles(t.tilt or 0, 0, 0) * CFrame.new(0, h, 0)
end

-- A cylinder from `a` to `b`, points in `f`'s space, `r` its radius.
local function rod(make: any, f: CFrame, a: Vector3, b: Vector3, r: number, props: { [string]: any }): Part
	local dir, mid = b - a, (a + b) / 2
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(dir.Magnitude, r * 2, r * 2)
	props.CFrame = f * (if math.abs(dir.Unit.Y) > 0.999 then CFrame.new(mid) * UP else CFrame.lookAt(mid, b) * ALONG)
	return make(props)
end

local function ball(make: any, f: CFrame, at: Vector3, r: number, props: { [string]: any }): Part
	props.Shape = Enum.PartType.Ball
	props.Size = Vector3.one * (r * 2)
	props.CFrame = f * CFrame.new(at)
	return make(props)
end

-- Half the height of a box of `size` turned by `turn` (a rotation only).
local function halfHeight(turn: CFrame, size: Vector3): number
	return (math.abs(turn.RightVector.Y) * size.X + math.abs(turn.UpVector.Y) * size.Y + math.abs(turn.LookVector.Y) * size.Z) / 2
end

-- A four-sided pyramid of corner wedges, `a` across its base and `h` tall, its base's center
-- at `f`, turned `turn` around its axis.
-- shortcut: takes a corner wedge's peak to stand over its (+X, -Z) corner; if Studio shows the
-- pieces' peaks at the rim instead of the middle, flip PEAK's signs.
local PEAK = Vector3.new(1, 0, -1)
local function pyramid(f: CFrame, a: number, h: number, turn: number, props: { [string]: any }, parent: Instance)
	for k = 0, 3 do
		local q = table.clone(props)
		q.Shape = Enum.PartType.CornerWedge
		q.Size = Vector3.new(a / 2, h, a / 2)
		q.CFrame = f * CFrame.Angles(0, turn + k * math.pi / 2, 0) * CFrame.new(-PEAK.X * a / 4, h / 2, -PEAK.Z * a / 4)
		q.Parent = parent
		Build.decor(q)
	end
end

local function disc(t: any, x: number, r: number, parent: Instance)
	Build.decor({
		Name = "Mark",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, r * 2, r * 2),
		CFrame = on(t, x, 0.07) * UP,
		Material = MARK,
		Color = HAZARD,
		Parent = parent,
	})
end

-- A fallen log across the lanes, bark outside and rings at its ends, yellow bands to jump.
function THINGS.hurdle(t, parent)
	local h, w = TALL.hurdle, t.x1 - t.x0 - 1
	local cx = (t.x0 + t.x1) / 2
	local f = on(t, cx, h / 2)
	Build.part({
		Name = "Hurdle",
		Shape = Enum.PartType.Cylinder, -- along X
		Size = Vector3.new(w, h, h),
		CFrame = f,
		Material = M.Wood,
		Color = Color3.fromRGB(122, 82, 52),
		CanCollide = false, -- round, it lifts a runner over like a ramp: the box below blocks
		Parent = parent,
	})
	Build.part({ Name = "HurdleBlock", Size = Vector3.new(w, h, h), CFrame = f, Transparency = 1, Parent = parent })
	for _, side in { -1, 1 } do
		Build.decor({
			Name = "Rings",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, h - 0.5, h - 0.5),
			CFrame = f * CFrame.new(side * w / 2, 0, 0),
			Material = M.Wood,
			Color = Color3.fromRGB(214, 172, 116),
			Parent = parent,
		})
	end
	-- A broken-off branch, so it reads as a log.
	rod(Build.decor, f, Vector3.new(w * 0.22, 0.6, -0.4), Vector3.new(w * 0.22 + 0.6, 1.9, -1.2), 0.35, {
		Name = "Branch",
		Material = M.Wood,
		Color = Color3.fromRGB(104, 70, 46),
		Parent = parent,
	})
	for _, x in lanesIn(t.x0, t.x1) do
		for _, dx in { -3, 3 } do
			Build.decor({
				Name = "Band",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.7, h + 0.15, h + 0.15),
				CFrame = f * CFrame.new(x + dx - cx, 0, 0),
				Material = MARK,
				Color = HAZARD,
				Parent = parent,
			})
		end
	end
end

-- A block `tall` over the floor across the thing's range: a body, a coping a little wider, and
-- its top half stud of Neon. Thicker piers at its ends.
local function block(t: any, name: string, tall: number, material: Enum.Material, color: Color3, cap: Color3, parent: Instance): Part
	local w, cx, top, coping, thick = t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2, 0.5, 0.4, 2.4
	local body = tall - top - coping
	local p = Build.part({
		Name = name,
		Size = Vector3.new(w, body, thick),
		CFrame = on(t, cx, body / 2),
		Material = material,
		Color = color,
		Parent = parent,
	})
	Build.part({
		Name = name .. "Coping",
		Size = Vector3.new(w + 0.4, coping, thick + 0.5),
		CFrame = on(t, cx, body + coping / 2),
		Material = material,
		Color = cap,
		Parent = parent,
	})
	for _, side in { -1, 1 } do
		Build.part({
			Name = name .. "Pier",
			-- 0.1 past the wall's end and into the coping: equal faces flicker
			Size = Vector3.new(1.6, body + 0.1, thick + 0.6),
			CFrame = on(t, cx + side * (w / 2 - 0.7), (body + 0.1) / 2),
			Material = material,
			Color = cap,
			Parent = parent,
		})
	end
	Build.part({
		Name = name .. "Top",
		Size = Vector3.new(w + 0.2, top, thick + 0.3),
		CFrame = on(t, cx, tall - top / 2),
		Material = MARK,
		Color = HAZARD,
		Parent = parent,
	})
	return p
end

-- Each land's own wall: a dry stone wall in the meadow, adobe in the canyon, brick elsewhere.
local WALLS: { [string]: { any } } = {
	Meadow = { M.Cobblestone, Color3.fromRGB(150, 146, 136), Color3.fromRGB(118, 114, 106) },
	Canyon = { M.Sandstone, Color3.fromRGB(204, 146, 98), Color3.fromRGB(168, 108, 70) },
}
function THINGS.wall(t, parent)
	local look = WALLS[levelOf(t)] or { M.Brick, Color3.fromRGB(186, 78, 58), Color3.fromRGB(150, 144, 136) }
	block(t, "LowWall", TALL.wall, look[1], look[2], look[3], parent)
end

-- A wall of ice with shards leaning on its front.
function THINGS.icewall(t, parent)
	local p = block(t, "IceWall", TALL.icewall, M.Ice, Color3.fromRGB(120, 190, 246), Color3.fromRGB(188, 226, 252), parent)
	ice(p)
	for i, x in lanesIn(t.x0, t.x1) do
		for j, dx in { -2.6, 2.2 } do
			local turn = CFrame.Angles(-0.35, (i + j) * 0.7, (if j == 1 then 0.3 else -0.25))
			local size = Vector3.new(1.4, 2.6 - j * 0.4, 1.2)
			Build.decor({
				Name = "Shard",
				Size = size,
				CFrame = on(t, x + dx, halfHeight(turn, size) * 0.8) * CFrame.new(0, 0, 1.6) * turn,
				Material = M.Glass,
				Color = Color3.fromRGB(196, 234, 255),
				Transparency = 0.2,
				Parent = parent,
			})
		end
	end
end

-- A white picket fence: two rails, a picket every two studs and a Neon top rail.
function THINGS.fence(t, parent)
	local h, w, cx = TALL.fence, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local white = Color3.fromRGB(244, 240, 230)
	for i, y in { 1, 2.2 } do
		Build.part({
			Name = "Fence" .. i,
			Size = Vector3.new(w, 0.45, 0.4),
			CFrame = on(t, cx, y) * CFrame.new(0, 0, -0.45),
			Material = M.WoodPlanks,
			Color = white,
			Parent = parent,
		})
	end
	Build.part({ Name = "FenceTop", Size = Vector3.new(w, 0.5, 0.8), CFrame = on(t, cx, h - 0.25), Material = MARK, Color = HAZARD, Parent = parent })
	local n = math.floor(w / 2)
	for i = 0, n do
		local x = cx - w / 2 + 0.4 + (w - 0.8) * i / n
		local thick = if i == 0 or i == n then 0.9 else 0.55
		Build.part({
			Name = "Picket",
			Size = Vector3.new(thick, h - 0.5, thick),
			CFrame = on(t, x, (h - 0.5) / 2),
			Material = M.WoodPlanks,
			Color = white,
			Parent = parent,
		})
	end
end

-- Faceted boulders in each land's rock: a big one and two smaller at its foot.
local ROCKS: { [string]: { any } } = {
	Canyon = { M.Rock, Color3.fromRGB(170, 106, 74) },
	Peaks = { M.Slate, Color3.fromRGB(116, 124, 138) },
	Volcano = { M.Basalt, Color3.fromRGB(64, 60, 66) },
}
local BOULDERS = { -- size, turn, where at its foot (X, Z) and how much of it shows
	{ Vector3.new(4.4, 3.6, 3.8), Vector3.new(0.22, 0.6, 0.16), Vector2.new(0, 0), 1 },
	{ Vector3.new(2.6, 2.2, 2.4), Vector3.new(-0.3, 1.9, 0.25), Vector2.new(1.9, 1.3), 0.75 },
	{ Vector3.new(2, 1.6, 2), Vector3.new(0.35, 0.4, -0.3), Vector2.new(-1.8, -1), 0.7 },
}
function THINGS.rocks(t, parent)
	local look = ROCKS[levelOf(t)] or { M.Slate, Color3.fromRGB(158, 152, 144) }
	for i, x in lanesIn(t.x0, t.x1) do
		local rx = x + (i % 2) * 1.2 - 0.6
		for j, b in BOULDERS do
			local turn = CFrame.Angles(b[2].X, b[2].Y + i, b[2].Z)
			local half = halfHeight(turn, b[1])
			-- The big one tops out at TALL.rocks; the small ones sink into the ground.
			local y = if j == 1 then TALL.rocks - half else half * b[4]
			Build.part({
				Name = "Rock",
				Size = b[1],
				CFrame = on(t, rx + b[3].X, y) * CFrame.new(0, 0, b[3].Y) * turn,
				Material = look[1],
				Color = look[2]:Lerp(Color3.new(0, 0, 0), (j - 1) * 0.08),
				Parent = parent,
			})
		end
		disc(t, rx, 3.6, parent)
	end
end

-- A saguaro on ground at `f`: a rounded trunk with ribs, arms that bend up and a flower on top.
-- `arms` is 1 or 2; a bumper's trunk knocks runners back.
local function saguaro(f: CFrame, s: number, arms: number, parent: Instance, bumper: boolean)
	local make = if bumper then Build.part else Build.decor
	local green, rib = Color3.fromRGB(70, 138, 74), Color3.fromRGB(46, 104, 56)
	local R, H = 1.5 * s, 10 * s
	local function props(name: string, color: Color3): { [string]: any }
		return { Name = name, Material = M.SmoothPlastic, Color = color, CastShadow = true, Parent = parent }
	end
	local trunk = rod(make, f, Vector3.zero, Vector3.new(0, H - R, 0), R, props("Cactus", green))
	if bumper then
		trunk:SetAttribute("Hazard", "bumper")
	end
	ball(make, f, Vector3.new(0, H - R, 0), R, props("Top", green))
	for _, size in { Vector3.new(0.24 * s, H - R - 0.1, R * 2 + 0.16), Vector3.new(R * 2 + 0.16, H - R - 0.1, 0.24 * s) } do
		Build.decor({ Name = "Ribs", Size = size, CFrame = f * CFrame.new(0, (H - R - 0.1) / 2, 0), Material = M.SmoothPlastic, Color = rib, Parent = parent })
	end
	for i, side in { -1, 1 } do
		if i > arms then
			break
		end
		local r, out = 0.9 * s, R + 1.7 * s
		local low = H * (if side < 0 then 0.42 else 0.56)
		local high = low + H * 0.3
		rod(make, f, Vector3.new(0, low, 0), Vector3.new(side * out, low, 0), r, props("Arm", green))
		ball(make, f, Vector3.new(side * out, low, 0), r, props("Elbow", green))
		rod(make, f, Vector3.new(side * out, low, 0), Vector3.new(side * out, high, 0), r, props("Arm", green))
		ball(make, f, Vector3.new(side * out, high, 0), r, props("Tip", green))
	end
	ball(Build.decor, f, Vector3.new(0.3 * s, H - 0.1 * s, 0.2 * s), 0.55 * s, props("Flower", Color3.fromRGB(246, 120, 160)))
end

function THINGS.cactus(t, parent)
	for _, x in lanesIn(t.x0, t.x1) do
		saguaro(on(t, x, 0) * CFrame.Angles(0, 0.4, 0), 1.25, 2, parent, true)
		disc(t, x, 3.8, parent)
	end
end

-- A snowman facing the runner: coal eyes and buttons, a carrot nose, stick arms, a scarf with
-- a tail and a top hat.
function THINGS.snowman(t, parent)
	local coal, red = Color3.fromRGB(30, 30, 34), Color3.fromRGB(206, 40, 48)
	local function dec(name: string, color: Color3, material: Enum.Material?): { [string]: any }
		return { Name = name, Material = material or M.SmoothPlastic, Color = color, Parent = parent }
	end
	for _, x in lanesIn(t.x0, t.x1) do
		local f = on(t, x, 0)
		for i, b in { { 2.7, 3 }, { 7.1, 2.2 }, { 10.4, 1.6 } } do
			ball(Build.part, f, Vector3.new(0, b[1], 0), b[2], {
				Name = "Snowman" .. i,
				Material = M.Snow,
				Color = Color3.fromRGB(250, 252, 255),
				CastShadow = true,
				Parent = parent,
			})
		end
		for _, side in { -1, 1 } do
			ball(Build.decor, f, Vector3.new(side * 0.55, 10.7, 1.42), 0.25, dec("Eye", coal))
			-- Stick arms out and up from the middle, a twig near each hand.
			local hand = Vector3.new(side * 4.6, 9.4, 0.3)
			rod(Build.decor, f, Vector3.new(side * 1.9, 7.6, 0), hand, 0.16, dec("Arm", Color3.fromRGB(92, 62, 40), M.Wood))
			rod(Build.decor, f, Vector3.new(side * 3.7, 8.8, 0.2), Vector3.new(side * 4.1, 10.2, 0.2), 0.12, dec("Twig", Color3.fromRGB(92, 62, 40), M.Wood))
		end
		for _, dy in { 0.9, 0, -0.9 } do
			ball(Build.decor, f, Vector3.new(0, 7.1 + dy, math.sqrt(2.2 ^ 2 - dy ^ 2) - 0.1), 0.28, dec("Button", coal))
		end
		rod(Build.decor, f, Vector3.new(0, 10.35, 1.3), Vector3.new(0, 10.25, 2.6), 0.24, dec("Nose", Color3.fromRGB(255, 128, 28)))
		rod(Build.decor, f, Vector3.new(0, 10.25, 2.6), Vector3.new(0, 10.2, 3.2), 0.12, dec("Nose", Color3.fromRGB(255, 128, 28)))
		Build.decor({
			Name = "Scarf",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.8, 3.5, 3.5),
			CFrame = f * CFrame.new(0, 9.05, 0) * UP,
			Material = M.Fabric,
			Color = red,
			Parent = parent,
		})
		Build.decor({
			Name = "ScarfTail",
			Size = Vector3.new(0.7, 2.2, 0.25),
			CFrame = f * CFrame.new(0.9, 8, 2.05) * CFrame.Angles(-0.25, 0, 0.12),
			Material = M.Fabric,
			Color = red,
			Parent = parent,
		})
		local hat = f * CFrame.new(0, 11.75, 0) * CFrame.Angles(0.05, 0, 0.12)
		for _, c in { { 0.25, 3.4, 0, coal }, { 2, 2.3, 1.05, coal }, { 0.4, 2.36, 0.4, red } } do
			Build.decor({
				Name = "Hat",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(c[1], c[2], c[2]),
				CFrame = hat * CFrame.new(0, c[3], 0) * UP,
				Material = M.SmoothPlastic,
				Color = c[4],
				Parent = parent,
			})
		end
		disc(t, x, 4.2, parent)
	end
end

-- A double axe swinging across the track from a beam: its parts turn around `Pivot`, and the
-- invisible `Blade` box around its head knocks you aside. Its cutting edges glow.
function THINGS.swing(t, parent)
	local top = t.y + 18
	local frame = if levelOf(t) == "Peaks" then Color3.fromRGB(86, 62, 44) else Color3.fromRGB(46, 46, 54)
	local framing = if levelOf(t) == "Peaks" then M.Wood else M.Metal
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(2.4, 19, 2.4),
			CFrame = CFrame.new(side * (Course.HALF + 2), t.y + 9.5, -t.d),
			Material = framing,
			Color = frame,
			Parent = parent,
		})
	end
	Build.decor({
		Name = "Beam",
		Size = Vector3.new(Course.HALF * 2 + 6.4, 1.8, 1.8),
		CFrame = CFrame.new(0, top + 0.8, -t.d),
		Material = framing,
		Color = frame,
		Parent = parent,
	})
	Build.decor({
		Name = "BeamMark",
		Size = Vector3.new(Course.HALF * 2 + 6.6, 0.5, 2),
		CFrame = CFrame.new(0, top - 0.2, -t.d),
		Material = MARK,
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
		Size = Vector3.new(0.9, 12.5, 0.9),
		CFrame = CFrame.new(0, top - 6.25, -t.d),
		Material = M.Wood,
		Color = Color3.fromRGB(96, 66, 44),
		Parent = m,
	})
	local head = CFrame.new(0, top - 14, -t.d)
	Build.decor({ Name = "Blade", Size = Vector3.new(7, 5, 1.2), Transparency = 1, CFrame = head, Parent = m })
	local steel = Color3.fromRGB(170, 176, 186)
	Build.decor({ Name = "Head", Size = Vector3.new(7, 2.6, 0.8), CFrame = head, Material = M.Metal, Color = steel, CastShadow = true, Parent = m })
	Build.decor({ Name = "Eye", Size = Vector3.new(2.2, 3.2, 1.4), CFrame = head, Material = M.Metal, Color = Color3.fromRGB(60, 62, 70), Parent = m })
	-- The bits flare from the eye to the edges: a wedge over and under each side. A wedge turned
	-- this way stands full height at +X and slopes down to -X.
	for _, turn in { CFrame.new(), CFrame.Angles(0, math.pi, 0), CFrame.Angles(math.pi, 0, 0), CFrame.Angles(0, 0, math.pi) } do
		Build.decor({
			Name = "Bit",
			Shape = Enum.PartType.Wedge,
			Size = Vector3.new(0.8, 1.2, 2.4),
			CFrame = head * turn * CFrame.new(2.3, 1.9, 0) * ALONG,
			Material = M.Metal,
			Color = steel,
			Parent = m,
		})
	end
	for _, side in { -1, 1 } do
		Build.decor({
			Name = "Edge",
			Size = Vector3.new(0.5, 5, 1),
			CFrame = head * CFrame.new(side * 3.35, 0, 0),
			Material = MARK,
			Color = HAZARD,
			Parent = m,
		})
	end
end

-- A bar that turns around a post just over the ground: jump it. Red tips, so its turn reads.
function THINGS.sweeper(t, parent)
	local m = Build.model("Sweeper", parent)
	m:SetAttribute("Hazard", "sweeper")
	m:SetAttribute("Period", 3.4)
	local bar, red = 1.6, Color3.fromRGB(214, 44, 40)
	Build.part({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 3, 3),
		CFrame = CFrame.new(0, t.y + 1.7, -t.d) * UP,
		Material = M.Metal,
		Color = red,
		Parent = m,
	})
	Build.decor({
		Name = "Base",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 5.4, 5.4),
		CFrame = CFrame.new(0, t.y + 0.15, -t.d) * UP,
		Material = M.Metal,
		Color = Color3.fromRGB(46, 46, 54),
		Parent = m,
	})
	Build.decor({
		Name = "Cap",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.6,
		CFrame = CFrame.new(0, t.y + 3.3, -t.d),
		Material = MARK,
		Color = HAZARD,
		Parent = m,
	})
	Build.decor({
		Name = "Bar",
		Size = Vector3.new(Course.HALF * 2 - 2, bar, bar),
		CFrame = CFrame.new(0, t.y + TALL.sweeper - bar / 2, -t.d),
		Material = MARK,
		Color = HAZARD,
		CastShadow = true,
		Parent = m,
	})
	for _, side in { -1, 1 } do
		Build.decor({
			Name = "Tip",
			Size = Vector3.new(2.2, bar + 0.2, bar + 0.2), -- past the bar's end: equal faces flicker
			CFrame = CFrame.new(side * (Course.HALF - 2), t.y + TALL.sweeper - bar / 2, -t.d),
			Material = M.SmoothPlastic,
			Color = red,
			Parent = m,
		})
	end
end

-- Lava is red, well off the hazard yellow, in a rim of dark crust with a few plates afloat.
Build.LAVA = Color3.fromRGB(206, 78, 16) -- Neon blooms: a redder one reads pink, a yellower one the hazard mark
function THINGS.lava(t, parent)
	local len = t.thing.len or 12
	local w, cx = t.x1 - t.x0, (t.x0 + t.x1) / 2
	local f = on(t, cx, 0) * CFrame.new(0, 0, -len / 2)
	local p = Build.part({
		Name = "Lava",
		Size = Vector3.new(w - 0.2, TALL.lava, len),
		CFrame = f * CFrame.new(0, TALL.lava / 2 - 0.05, 0),
		Material = NEON,
		Color = Build.LAVA,
		CanCollide = false,
		Parent = parent,
	})
	p:SetAttribute("Hazard", "lava")
	local crust = Color3.fromRGB(34, 30, 34)
	-- A rim a little outside the lava and the floor's edges: equal faces flicker.
	for _, r in { { 0, len / 2 - 0.3, w + 0.2, 0.8 }, { 0, -len / 2 + 0.3, w + 0.2, 0.8 }, { w / 2 - 0.3, 0, 0.8, len + 0.2 }, { -w / 2 + 0.3, 0, 0.8, len + 0.2 } } do
		Build.decor({
			Name = "Crust",
			Size = Vector3.new(r[3], 0.5, r[4]),
			CFrame = f * CFrame.new(r[1], 0.2, r[2]),
			Material = M.Basalt,
			Color = crust,
			Parent = parent,
		})
	end
	for i, o in { Vector3.new(-w * 0.2, 0, len * 0.15), Vector3.new(w * 0.18, 0, -len * 0.22) } do
		Build.decor({
			Name = "Plate",
			Size = Vector3.new(2.4, 0.2, 1.8 + i * 0.4),
			CFrame = f * CFrame.new(o + Vector3.new(0, 0.42, 0)) * CFrame.Angles(0, i * 0.9, 0),
			Material = M.Basalt,
			Color = crust,
			Parent = parent,
		})
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 76, 40)
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = p
end

function Build.thing(t: any, parent: Instance)
	local fn = THINGS[t.thing.kind]
	assert(fn, `no builder for {t.thing.kind}`)
	fn(t, parent)
end

-- Props beside the track, standing at (x, y, d), `s` their scale. Each turns its own way.
local PROPS: { [string]: (x: number, y: number, d: number, s: number, parent: Instance) -> () } = {}

local function stand(x: number, y: number, d: number): CFrame
	return CFrame.new(x, y, -d) * CFrame.Angles(0, (x * 7.3 + d * 3.1) % (2 * math.pi), 0)
end

local BARK = Color3.fromRGB(104, 74, 52)
local LEAVES = { Color3.fromRGB(58, 116, 50), Color3.fromRGB(84, 146, 60), Color3.fromRGB(110, 166, 68) }

-- A broadleaf: a trunk that narrows and leans, two branches, a crown of clusters at their ends.
function PROPS.tree(x, y, d, s, parent)
	local f = stand(x, y, d)
	local wood = { Name = "Trunk", Material = M.Wood, Color = BARK, CastShadow = true, Parent = parent }
	local function p(v: Vector3): Vector3
		return v * s
	end
	rod(Build.decor, f, p(Vector3.new(0, -0.5, 0)), p(Vector3.new(0.3, 4.8, 0)), 1 * s, table.clone(wood))
	rod(Build.decor, f, p(Vector3.new(0.3, 4.6, 0)), p(Vector3.new(0, 9, 0.2)), 0.7 * s, table.clone(wood))
	rod(Build.decor, f, p(Vector3.new(0.2, 5.6, 0)), p(Vector3.new(-3.2, 8.4, 0.4)), 0.45 * s, table.clone(wood))
	rod(Build.decor, f, p(Vector3.new(0.2, 6.6, 0)), p(Vector3.new(3, 9.6, -0.6)), 0.4 * s, table.clone(wood))
	for _, c in {
		{ Vector3.new(0, 11.2, 0), 3.6, 2 },
		{ Vector3.new(-3.4, 9.4, 0.6), 2.6, 1 },
		{ Vector3.new(3.2, 10.6, -0.6), 2.7, 3 },
		{ Vector3.new(0.6, 13.8, -0.4), 2.4, 3 },
		{ Vector3.new(-1.2, 11, 2.3), 2.4, 1 },
	} do
		local leaves = { Name = "Leaves", Material = M.Grass, Color = LEAVES[c[3]], CastShadow = c[3] == 2, Parent = parent }
		ball(Build.decor, f, p(c[1]), c[2] * s, leaves)
	end
end

function PROPS.bush(x, y, d, s, parent)
	local f = stand(x, y, d)
	for i, o in { { 0, 0.8, 0, 2.6 }, { 2, 0.5, 0.8, 1.8 }, { -1.7, 0.4, -0.6, 1.6 } } do
		ball(Build.decor, f, Vector3.new(o[1], o[2], o[3]) * s, o[4] * s, {
			Name = "Bush",
			Material = M.Grass,
			Color = LEAVES[if i == 1 then 1 else 2],
			Parent = parent,
		})
	end
	if (x + d) % 3 < 1 then -- some flower
		for _, o in { Vector3.new(0.8, 3.2, 1.6), Vector3.new(-1.2, 2.6, 1.4) } do
			ball(Build.decor, f, o * s, 0.35 * s, { Name = "Flower", Material = M.SmoothPlastic, Color = Color3.fromRGB(250, 246, 236), Parent = parent })
		end
	end
end

-- A pine: a trunk and three tiers of needles, pyramids turned against each other.
local function pine(x: number, y: number, d: number, s: number, parent: Instance, snowy: boolean)
	local f = stand(x, y, d)
	rod(Build.decor, f, Vector3.zero, Vector3.new(0, 3.2 * s, 0), 0.6 * s, { Name = "Trunk", Material = M.Wood, Color = Color3.fromRGB(96, 70, 50), Parent = parent })
	for i = 1, 3 do
		local a, h, base = (8.4 - 2.2 * (i - 1)) * s, (4.8 - 0.6 * (i - 1)) * s, (2 + 3 * (i - 1)) * s
		local top = snowy and i == 3
		pyramid(f * CFrame.new(0, base, 0), a, h, (i % 2) * math.pi / 4, {
			Name = "Needles",
			Material = if top then M.Snow else M.Grass,
			Color = if top then Color3.fromRGB(240, 246, 252) else Color3.fromRGB(40 + i * 6, 88 + i * 8, 62),
			CastShadow = i == 1,
		}, parent)
	end
end

function PROPS.pine(x, y, d, s, parent)
	pine(x, y, d, s, parent, false)
end

function PROPS.snowpine(x, y, d, s, parent)
	pine(x, y, d, s, parent, true)
end

function PROPS.cactus(x, y, d, s, parent)
	saguaro(stand(x, y, d), s, if (x * 3 + d) % 2 < 1 then 1 else 2, parent, false)
end

-- A cluster of faceted stones.
local function stones(x: number, y: number, d: number, s: number, material: Enum.Material, color: Color3, parent: Instance)
	local f = stand(x, y, d)
	for j, b in BOULDERS do
		local turn = CFrame.Angles(b[2].X, b[2].Y, b[2].Z)
		Build.decor({
			Name = "Rock",
			Size = b[1] * s,
			CFrame = f * CFrame.new(b[3].X * s, halfHeight(turn, b[1] * s) * 0.7, b[3].Y * s) * turn,
			Material = material,
			Color = color:Lerp(Color3.new(0, 0, 0), (j - 1) * 0.08),
			CastShadow = j == 1,
			Parent = parent,
		})
	end
end

function PROPS.rock(x, y, d, s, parent)
	stones(x, y, d, s, M.Rock, Color3.fromRGB(132, 128, 122), parent)
end

function PROPS.redrock(x, y, d, s, parent)
	stones(x, y, d, s, M.Rock, Color3.fromRGB(168, 102, 70), parent)
end

-- A basalt spire: two leaning faceted columns.
function PROPS.spire(x, y, d, s, parent)
	local f = stand(x, y, d) * CFrame.Angles(0.06, 0, -0.05)
	for i, c in { { Vector3.new(5, 14, 5), 6 }, { Vector3.new(3.2, 9, 3.2), 16 } } do
		Build.decor({
			Name = "Spire",
			Size = c[1] * s,
			CFrame = f * CFrame.new(0, c[2] * s, 0) * CFrame.Angles(0.05 * i, math.pi / 4 * i, 0),
			Material = M.Basalt,
			Color = Color3.fromRGB(42, 40, 44),
			CastShadow = true,
			Parent = parent,
		})
	end
end

function PROPS.crystal(x, y, d, s, parent)
	for i = 1, 3 do
		Build.decor({
			Name = "Crystal",
			Size = Vector3.new(1.4, 5 + i, 1.4) * s,
			CFrame = CFrame.new(x + (i - 2) * 1.2 * s, y + 2 * s, -d) * CFrame.Angles(0, i, (i - 2) * 0.35),
			Material = NEON,
			Color = Color3.fromRGB(190, 160, 255),
			Parent = parent,
		})
	end
end

-- A flat cloud of layered slabs, a shaded base under lighter ones.
function PROPS.cloud(x, y, d, s, parent)
	local f = stand(x, y, d)
	for i, c in { { 0, 0, 0, 34, 3 }, { -12, 1, 3, 16, 2.6 }, { 3, 2.6, -2, 24, 3 }, { -2, 5, 1, 13, 2.6 } } do
		Build.decor({
			Name = "Cloud",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(c[5], c[4], c[4]) * s,
			CFrame = f * CFrame.new(Vector3.new(c[1], c[2], c[3]) * s) * UP,
			Material = M.SmoothPlastic,
			Color = if i == 1 then Color3.fromRGB(226, 232, 246) else Color3.fromRGB(255, 255, 255),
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

local waiting: { any } = {}

-- A prop at (x, d) on whatever ground is there once the land is done (Build.placeProps).
function Build.prop(kind: string, x: number, d: number, s: number, parent: Instance, minY: number?)
	table.insert(waiting, { kind = kind, x = x, d = d, s = s, parent = parent, minY = minY })
end

-- Puts the waiting props on the land once all of it is written: terrain written after a prop
-- (a creek, the course's carving) would leave it in the air. Each stands on the lowest ground
-- under its foot, a stud into it, so neither a slope nor the coarser terrain drawn far off shows
-- a gap under it. One is skipped over water or nothing, across a drop (a bank's edge), or on
-- ground under its `minY` (the track's height). It waits a frame first: a raycast misses terrain
-- written in the same frame.
function Build.placeProps(): number
	task.wait()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	local placed = 0
	for _, p in waiting do
		local r = 2 * p.s
		local low, high, ok = math.huge, -math.huge, true
		for _, o in { Vector2.zero, Vector2.new(r, 0), Vector2.new(-r, 0), Vector2.new(0, r), Vector2.new(0, -r) } do
			local hit = workspace:Raycast(Vector3.new(p.x + o.X, 1000, -p.d + o.Y), Vector3.new(0, -2000, 0), params)
			if not hit or hit.Material == Enum.Material.Water then
				ok = false
				break
			end
			low, high = math.min(low, hit.Position.Y), math.max(high, hit.Position.Y)
		end
		if ok and high - low < 6 * p.s and (not p.minY or low >= p.minY) then
			PROPS[p.kind](p.x, low - 1, p.d, p.s, p.parent)
			placed += 1
		end
	end
	table.clear(waiting)
	return placed
end

-- A prop at a given height, for floating things.
function Build.propAt(kind: string, x: number, y: number, d: number, s: number, parent: Instance)
	PROPS[kind](x, y, d, s, parent)
end

-- The newer zones' obstacles and props: jungle ruins, a pirate beach, candy land and a neon
-- city. They keep their own small helpers, so this block stands apart from the ones above.

local CYLINDER, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local FACING = CFrame.Angles(0, math.rad(90), 0) -- a cylinder along the run

-- A frame at `x` on a thing's floor, `h` over it, tilted with the slope.
local function onThing(t: any, x: number, h: number): CFrame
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
		CFrame = onThing(t, x, 0.07) * UPRIGHT,
		Material = MARK,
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
		CFrame = onThing(t, cx, (tall - top) / 2),
		Material = material,
		Color = color,
		Parent = parent,
	})
	Build.part({ Name = name .. "Top", Size = Vector3.new(w, top, thick + 0.2), CFrame = onThing(t, cx, tall - top / 2), Material = MARK, Color = HAZARD, Parent = parent })
	return p
end

-- Something that rolls or flies from `from` to `to` in `seconds`, then waits `rest` hidden, again
-- and again (Hazards.luau moves it): its parts go in the model, built at `from`, and the one
-- named `Body` knocks you back. `roll` is its radius when it rolls: then it first rises out of a
-- hole and at the end sinks into one, RISE seconds each, out of its rest.
local RISE = 0.25
local function shuttle(name: string, from: Vector3, to: Vector3, seconds: number, rest: number, roll: number?, parent: Instance): Model
	local m = Build.model(name, parent)
	local out = if roll then seconds + 2 * RISE else seconds
	m:SetAttribute("Hazard", "shuttle")
	m:SetAttribute("From", from)
	m:SetAttribute("To", to)
	m:SetAttribute("Period", seconds + rest)
	m:SetAttribute("Move", out / (seconds + rest))
	m:SetAttribute("Phase", (from.Z % 11) / 11) -- neighbours out of step
	m:SetAttribute("Push", Vector3.new(0, 38, 50)) -- up and back the way you came, hard enough to feel
	if roll then
		m:SetAttribute("Roll", roll)
		m:SetAttribute("Rise", RISE / out) -- the share of its time out spent rising, and sinking
	end
	return m
end

-- Yellow lines along the edges of a rolling thing's lane, `len` on from the thing, and a hole at
-- each end of each lane, wide enough for all of a thing that reaches `r` from its center: it
-- rises straight out of one and sinks into the other (Hazards.luau).
local function trail(t: any, len: number, r: number, parent: Instance)
	for _, x in { t.x0 + 0.8, t.x1 - 0.8 } do
		Build.decor({
			Name = "Trail",
			Size = Vector3.new(0.6, 0.1, len),
			CFrame = onThing(t, x, 0.15) * CFrame.new(0, 0, -len / 2),
			Material = MARK,
			Color = HAZARD,
			Parent = parent,
		})
	end
	for _, x in centers(t) do
		for _, dz in { 0, len } do
			-- Black Neon, which no light shades, reads as a way down; the rim, as its edge.
			local at = onThing(t, x, 0) * CFrame.new(0, 0, -dz)
			Build.decor({ Name = "Rim", Shape = CYLINDER, Size = Vector3.new(0.1, r * 2 + 2, r * 2 + 2), CFrame = at * CFrame.new(0, 0.07, 0) * UPRIGHT, Material = M.Slate, Color = Color3.fromRGB(62, 58, 54), Parent = parent })
			Build.decor({ Name = "Hole", Shape = CYLINDER, Size = Vector3.new(0.1, r * 2 + 0.8, r * 2 + 0.8), CFrame = at * CFrame.new(0, 0.14, 0) * UPRIGHT, Material = NEON, Color = Color3.new(0, 0, 0), Parent = parent })
		end
	end
end

-- Jungle ruins.

function THINGS.log(t, parent)
	local h, w = TALL.log, t.x1 - t.x0 - 1
	Build.part({
		Name = "Log",
		Shape = CYLINDER,
		Size = Vector3.new(w, h, h),
		CFrame = onThing(t, (t.x0 + t.x1) / 2, h / 2),
		Material = M.Wood,
		Color = Color3.fromRGB(104, 76, 50),
		Parent = parent,
	})
	for _, x in centers(t) do
		for _, dx in { -3, 3 } do
			Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(1, h + 0.2, h + 0.2), CFrame = onThing(t, x + dx, h / 2), Material = MARK, Color = HAZARD, Parent = parent })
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
	Build.decor({ Name = "LintelMark", Size = Vector3.new(Course.HALF * 2 + 6, 0.5, 4.1), CFrame = CFrame.new(0, top + 0.05, -t.d), Material = MARK, Color = HAZARD, Parent = parent })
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
	for _, dx in { -3.4, 3.4 } do -- past the log's ends: equal faces flicker
		Build.decor({ Name = "Edge", Shape = CYLINDER, Size = Vector3.new(0.4, 3.6, 3.6), CFrame = at * CFrame.new(dx, 0, 0), Material = MARK, Color = HAZARD, Parent = m })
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
				Material = MARK,
				Color = HAZARD,
				Parent = m,
			})
		end
	end
	trail(t, len, r, parent)
end

-- Pirate beach.

function THINGS.crate(t, parent)
	for _, x in centers(t) do
		capped(t, "Crate", TALL.crate, 4, M.WoodPlanks, Color3.fromRGB(176, 128, 78), parent, x, 9)
		Build.decor({ Name = "Plank", Size = Vector3.new(9.2, 0.7, 4.2), CFrame = onThing(t, x, 1.8), Material = M.WoodPlanks, Color = Color3.fromRGB(122, 84, 50), Parent = parent })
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
			Build.decor({ Name = "Hoop", Shape = CYLINDER, Size = Vector3.new(0.5, r * 2 + 0.2, r * 2 + 0.2), CFrame = at * CFrame.new(dx, 0, 0), Material = MARK, Color = HAZARD, Parent = m })
		end
	end
	trail(t, len, math.sqrt(2.5 ^ 2 + r ^ 2), parent) -- out to its body's corners
end

-- A cannon off the dock's left side firing a ball across it, its line dashed on the planks.
function THINGS.cannon(t, parent)
	local y, z = t.y + 3, -t.d
	local m = shuttle("Cannonball", Vector3.new(-27, y, z), Vector3.new(27, y, z), 0.9, 1.7, nil, parent)
	Build.decor({ Name = "Body", Shape = BALL, Size = Vector3.one * 3, CFrame = CFrame.new(-27, y, z), Material = M.Metal, Color = Color3.fromRGB(34, 34, 38), CastShadow = true, Parent = m })
	Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(0.4, 3.4, 3.4), CFrame = CFrame.new(-27, y, z) * FACING, Material = MARK, Color = HAZARD, Parent = m })
	local wood = Color3.fromRGB(110, 74, 46)
	Build.decor({ Name = "Stand", Size = Vector3.new(9, 1, 8), CFrame = CFrame.new(-29.5, t.y - 0.5, z), Material = M.WoodPlanks, Color = wood, Parent = parent })
	Build.decor({ Name = "Carriage", Size = Vector3.new(4, 1.6, 2.6), CFrame = CFrame.new(-30.4, t.y + 1.3, z), Material = M.Wood, Color = wood, Parent = parent })
	Build.decor({ Name = "Gun", Shape = CYLINDER, Size = Vector3.new(6, 2.4, 2.4), CFrame = CFrame.new(-29.6, y, z), Material = M.Metal, Color = Color3.fromRGB(44, 44, 50), CastShadow = true, Parent = parent })
	Build.decor({ Name = "Muzzle", Shape = CYLINDER, Size = Vector3.new(0.5, 2.9, 2.9), CFrame = CFrame.new(-26.6, y, z), Material = MARK, Color = HAZARD, Parent = parent })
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
		Build.decor({ Name = "Mark", Size = Vector3.new(3, 0.1, 0.8), CFrame = onThing(t, x, 0.15), Material = MARK, Color = HAZARD, Parent = parent })
	end
end

-- Candy land.

-- A pad that throws you up over the gap after it (Course.BOUNCE, tested to land on floor).
function THINGS.pad(t, parent)
	local len, w, cx = t.thing.len or 5, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local pad = Build.decor({
		Name = "Pad",
		Size = Vector3.new(w, 0.3, len),
		CFrame = onThing(t, cx, 0.1) * CFrame.new(0, 0, -len / 2),
		Material = NEON,
		Color = Color3.fromRGB(255, 70, 190),
		Parent = parent,
	})
	for i = 1, 3 do
		Build.decor({
			Name = "Stripe",
			Size = Vector3.new(w, 0.1, 0.5),
			CFrame = onThing(t, cx, 0.3) * CFrame.new(0, 0, -len * i / 4),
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
		CFrame = onThing(t, cx, 5) * CFrame.new(0, 0, -len / 2),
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
			CFrame = onThing(t, x, 2.2),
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
		Material = MARK,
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
		CFrame = onThing(t, cx, 0.03) * CFrame.new(0, 0, -len / 2),
		Material = M.SmoothPlastic,
		Color = Color3.fromRGB(186, 112, 40),
		Reflectance = 0.2,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	p:SetAttribute("Hazard", "sticky")
	for _, dz in { 0.4, len - 0.4 } do
		Build.decor({ Name = "Mark", Size = Vector3.new(w, 0.1, 0.8), CFrame = onThing(t, cx, 0.23) * CFrame.new(0, 0, -dz), Material = MARK, Color = HAZARD, Parent = parent })
	end
end

function THINGS.wafer(t, parent)
	capped(t, "Wafer", TALL.wafer, 2.4, M.SmoothPlastic, Color3.fromRGB(230, 186, 120), parent)
	for _, h in { 1.2, 2.4 } do
		Build.decor({
			Name = "Cream",
			Size = Vector3.new(t.x1 - t.x0 - 0.9, 0.35, 2.5),
			CFrame = onThing(t, (t.x0 + t.x1) / 2, h),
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
			CFrame = onThing(t, x, 1.8) * CFrame.new(0, 0, 2.25) * FACING,
			Material = M.DiamondPlate,
			Color = Color3.fromRGB(60, 62, 70),
			Parent = parent,
		})
	end
end

function THINGS.pipe(t, parent)
	local d, w, cx = 2.4, t.x1 - t.x0 - 1, (t.x0 + t.x1) / 2
	local h = TALL.pipe - d / 2
	-- Round, it lifts a runner over like a ramp: the box under it blocks instead.
	Build.part({ Name = "Pipe", Shape = CYLINDER, Size = Vector3.new(w, d, d), CFrame = onThing(t, cx, h), Material = M.Metal, Color = Color3.fromRGB(120, 128, 140), CanCollide = false, Parent = parent })
	Build.part({ Name = "PipeBlock", Size = Vector3.new(w, TALL.pipe, d), CFrame = onThing(t, cx, TALL.pipe / 2), Transparency = 1, Parent = parent })
	for _, x in centers(t) do
		for _, dx in { -3, 3 } do
			Build.decor({ Name = "Band", Shape = CYLINDER, Size = Vector3.new(1, d + 0.2, d + 0.2), CFrame = onThing(t, x + dx, h), Material = MARK, Color = HAZARD, Parent = parent })
		end
	end
	for _, x in { t.x0 + 1.1, t.x1 - 1.1 } do -- inside the pipe's ends: equal faces flicker
		Build.decor({ Name = "Foot", Size = Vector3.new(1, h, 1.4), CFrame = onThing(t, x, h / 2), Material = M.Metal, Color = Color3.fromRGB(60, 62, 70), Parent = parent })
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
		Build.decor({ Name = "Post", Size = Vector3.new(0.8, 8.6, 0.8), CFrame = onThing(t, x, 4.3), Material = M.Metal, Color = Color3.fromRGB(40, 42, 52), Parent = m })
		Build.decor({ Name = "Cap", Size = Vector3.new(1, 0.6, 1), CFrame = onThing(t, x, 8.9), Material = MARK, Color = HAZARD, Parent = m })
	end
	for _, h in { 0.9, 2.5, 4.1, 5.7, 7.3 } do
		Build.decor({ Name = "Beam", Size = Vector3.new(w - 1.6, 0.3, 0.3), CFrame = onThing(t, cx, h), Material = NEON, Color = Color3.fromRGB(255, 28, 28), Parent = m })
	end
	-- Where a runner's middle burns: Hazards.luau's touch check adds a body's width around it.
	Build.decor({ Name = "Zone", Size = Vector3.new(math.max(w - 2.4, 1), 9, 0.6), CFrame = onThing(t, cx, 4.5), Transparency = 1, Parent = m })
	Build.decor({ Name = "Mark", Size = Vector3.new(w - 0.6, 0.1, 1.2), CFrame = onThing(t, cx, 0.15), Material = MARK, Color = HAZARD, Parent = m })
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
			CFrame = CFrame.new(top) * CFrame.Angles(0, k * math.pi / 3 + x % 1, 0) * CFrame.Angles(-0.4, 0, 0) * CFrame.new(0, 0, -4.6 * s), -- short of the crown: opposite leaves share a plane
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
	Build.decor({ Name = "Tip", Size = Vector3.new(1.3, 2.6, 1.3) * s, CFrame = CFrame.new(x, y + 13.3 * s, -d - 2.9 * s), Material = M.SmoothPlastic, Color = white, Parent = parent })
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
