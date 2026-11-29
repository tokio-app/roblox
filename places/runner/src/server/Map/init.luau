--!strict
-- The runner's map, built from the levels' data (ReplicatedStorage.Runner.Levels) and their
-- looks (Levels/ here). A game builds it when the place has no `Workspace.Track`; to build it in
-- edit mode, look around and save it with the place, run in Studio's command bar:
--
--   require(game.ServerScriptService.Runner.Map).build()
--
-- It replaces `Workspace.Track`, all the terrain, the Baseplate template's Baseplate and
-- SpawnLocation, Lighting's Atmosphere and the terrain's Clouds. A map keeps the names the runner needs:
-- `Track.Start` (a SpawnLocation), `Track.Checkpoints` (parts named 1, 2, 3...) and `Track.Finish`.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Runner")
local Course = require(shared:WaitForChild("Course")) :: any
local Levels = require(shared:WaitForChild("Levels")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("Tokio"):WaitForChild("Theme")) :: any
local Build = require(script:WaitForChild("Build")) :: any

local Map = {}

local SEED = 20261128

local layout: any = nil
function Map.layout(): any
	layout = layout or Course.compile(Levels)
	return layout
end

local function lighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(70, 72, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 132, 144)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	local old = Lighting:FindFirstChildOfClass("Atmosphere")
	if old then
		old:Destroy()
	end
	local air = Levels[1].air
	local a = Instance.new("Atmosphere")
	a.Density = air.density
	a.Offset = 0.2
	a.Color = Color3.fromRGB(table.unpack(air.color))
	a.Decay = Color3.fromRGB(table.unpack(air.decay))
	a.Glare = air.glare
	a.Haze = air.haze
	a.Parent = Lighting
	if not Lighting:FindFirstChildOfClass("Sky") then
		local sky = Instance.new("Sky") -- Roblox's own default sky
		sky.SunAngularSize = 14
		sky.Parent = Lighting
	end
	local t = workspace.Terrain
	local clouds = t:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	-- The first level's; each level has its own (`air.clouds`) for the client to turn to.
	local cover = air.clouds or { 0.55, 0.6 }
	clouds.Cover = cover[1]
	clouds.Density = cover[2]
	clouds.Parent = t
	local M = Enum.Material
	for material, rgb in {
		[M.Grass] = { 104, 160, 76 },
		[M.Sand] = { 214, 178, 122 },
		[M.Sandstone] = { 196, 128, 84 },
		[M.Limestone] = { 226, 184, 138 }, -- the canyon's pale strata
		[M.Snow] = { 236, 242, 248 },
		[M.Glacier] = { 160, 206, 232 },
		[M.Rock] = { 120, 118, 116 },
		[M.Basalt] = { 36, 34, 38 },
		[M.CrackedLava] = { 200, 52, 34 },
		[M.Mud] = { 92, 74, 56 },
	} :: { [Enum.Material]: { number } } do
		t:SetMaterialColor(material, Color3.fromRGB(table.unpack(rgb)))
	end
	t.WaterColor = Color3.fromRGB(56, 130, 160)
	t.WaterTransparency = 0.4
	t.WaterWaveSize = 0.08
end

-- A gate over the track at `spot`: posts outside the lanes, a beam high over them and a strip
-- on the floor that counts the touch.
local function gate(spot: any, strip: string, stripParent: Instance, parent: Instance, checkered: boolean): Part
	local z = -spot.d
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(2.4, 17, 2.4),
			CFrame = CFrame.new(side * (Course.HALF + 2), spot.y + 8.5, z),
			Material = Enum.Material.SmoothPlastic,
			Color = Theme.panel,
			Parent = parent,
		})
	end
	Build.decor({
		Name = "Beam",
		Size = Vector3.new(Course.HALF * 2 + 7, 2.6, 2.4),
		CFrame = CFrame.new(0, spot.y + 17, z),
		Material = Enum.Material.SmoothPlastic,
		Color = Theme.panel,
		Parent = parent,
	})
	if checkered then
		for i = 0, 15 do
			Build.decor({
				Name = "Check",
				Size = Vector3.new(2.6, 1.2, 0.2),
				CFrame = CFrame.new(-19.5 + i * 2.6, spot.y + 17 + (if i % 2 == 0 then 0.6 else -0.6), z + 1.3),
				Material = Enum.Material.SmoothPlastic,
				Color = Theme.paper,
				Parent = parent,
			})
		end
	else
		Build.decor({
			Name = "Glow",
			Size = Vector3.new(Course.HALF * 2 + 6.6, 0.5, 2.5), -- shorter than the beam: equal faces flicker
			CFrame = CFrame.new(0, spot.y + 15.5, z),
			Material = Enum.Material.Neon,
			Color = Theme.rose,
			Parent = parent,
		})
	end
	return Build.part({
		Name = strip,
		-- Thin and unlit: checkpoints count by distance, so it only marks the line, and a glowing
		-- stripe right under the camera (at a respawn, or the finish) fills the screen's bottom.
		Size = Vector3.new(Course.HALF * 2, 0.2, 1.2),
		CFrame = CFrame.new(0, spot.y + 0.1, z),
		Material = Enum.Material.SmoothPlastic,
		Color = Theme.rose,
		CanCollide = false,
		Parent = stripParent,
	})
end

-- A halfway checkpoint, lighter than a gate: the same rose stripe, and a pole on each side with a
-- flag that faces the runner.
local function flag(spot: any, strip: string, stripParent: Instance, parent: Instance): Part
	local z = -spot.d
	for _, side in { -1, 1 } do
		Build.part({
			Name = "Pole",
			Size = Vector3.new(0.8, 10, 0.8),
			CFrame = CFrame.new(side * (Course.HALF + 2.3), spot.y + 5, z), -- past the curb's outer face
			Material = Enum.Material.SmoothPlastic,
			Color = Theme.panel,
			Parent = parent,
		})
		Build.decor({
			Name = "Flag",
			Size = Vector3.new(3.6, 2.4, 0.2),
			CFrame = CFrame.new(side * (Course.HALF + 2.3 - 2.2), spot.y + 8.6, z),
			Material = Enum.Material.Neon,
			Color = Theme.rose,
			Parent = parent,
		})
	end
	return Build.part({
		Name = strip,
		Size = Vector3.new(Course.HALF * 2, 0.2, 1.2),
		CFrame = CFrame.new(0, spot.y + 0.1, z),
		Material = Enum.Material.SmoothPlastic,
		Color = Theme.rose,
		CanCollide = false,
		Parent = stripParent,
	})
end

function Map.build(): Model
	local started = os.clock()
	for _, name in { "Track", "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	workspace.Terrain:Clear()
	lighting()

	local course = Map.layout()
	local track = Instance.new("Model")
	track.Name = "Track"
	track:SetAttribute("Generated", true) -- the runner's fall check follows the course's heights
	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = track
		return f
	end
	local floors, things, scenery, checkpoints = folder("Course"), folder("Things"), folder("Scenery"), folder("Checkpoints")
	local gates = folder("Gates")
	local looks = {}
	for _, id in Course.ORDER do
		table.insert(looks, require(script.Levels:WaitForChild(id)) :: any)
	end

	for i, entry in course.levels do
		local spans = {}
		for _, s in course.spans do
			if s.level == i then
				table.insert(spans, s)
			end
		end
		looks[i].scenery({
			Build = Build,
			Course = Course,
			entry = entry,
			layout = course,
			spans = spans,
			rng = Random.new(SEED + i),
			parent = scenery,
		})
		if looks[i].rails then
			-- Invisible side walls keep runners on the track where the banks are low.
			for _, s in spans do
				if (s.piece.kind or "floor") == "floor" then
					for _, side in { -1, 1 } do
						local cf, len = Build.along(side * (Course.HALF + 0.5), s.d0, s.y0, s.d1, s.y1)
						Build.part({ Name = "Rail", Size = Vector3.new(1, 16, len + 1), CFrame = cf * CFrame.new(0, 8, 0), Transparency = 1, Parent = floors })
					end
				end
			end
		end
	end
	-- After every level's terrain: nothing may rise over the running surface, grass blades
	-- included. A floor's slab is thicker than this, so no hole shows under it; a gap keeps
	-- what's under it (the meadow's creeks).
	for _, s in course.spans do
		Build.carve(s, if s.piece.kind == "gap" then 0.5 else 7)
	end
	local props = Build.placeProps() -- the land is done

	local gapAt: { [number]: boolean } = {}
	for _, s in course.spans do
		if s.piece.kind == "gap" then
			gapAt[s.d0], gapAt[s.d1] = true, true
		end
	end
	for i, s in course.solids do
		local look = looks[s.level].floor
		if s.piece.width then
			look = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(150, 108, 70) }
		end
		Build.solid(s, look, floors, i % 2 == 0)
		-- A stripe at each lip of a jump.
		if s.kind == "floor" then
			if gapAt[s.d1] then
				Build.lip(s, s.d1 - 0.8, floors)
			end
			if gapAt[s.d0] then
				Build.lip(s, s.d0 + 0.8, floors)
			end
		end
	end
	for _, t in course.things do
		t.tilt = math.atan((Course.surface(course, t.d + 1) - Course.surface(course, t.d - 1)) / 2)
		Build.thing(t, things)
	end

	local start = Instance.new("SpawnLocation")
	start.Name = "Start"
	start.Anchored = true
	start.Size = Vector3.new(Course.HALF * 2, 1, 8)
	start.CFrame = CFrame.new(0, course.start.y + 0.5, -course.start.d)
	start.Color = Theme.iron
	start.Material = Enum.Material.SmoothPlastic
	start.Neutral = true
	start.Duration = 0
	start.TopSurface = Enum.SurfaceType.Smooth
	start.Parent = track
	-- An invisible wall where the track begins, as tall as the rails' ends are far apart: the land
	-- behind the start is scenery, not a way off the course.
	Build.part({
		Name = "BackWall",
		Size = Vector3.new(Course.HALF * 2 + 4, 40, 2),
		CFrame = CFrame.new(0, 20, -(Course.ORIGIN - 1)),
		Transparency = 1,
		Parent = floors,
	})
	Build.decor({
		Name = "StartLine",
		Size = Vector3.new(Course.HALF * 2, 0.2, 1.2),
		CFrame = CFrame.new(0, 0.1, 0),
		Material = Enum.Material.Neon,
		Color = Theme.paper,
		Parent = track,
	})
	for n, spot in course.checkpoints do
		if spot.mid then
			flag(spot, tostring(n), checkpoints, gates)
		else
			gate(spot, tostring(n), checkpoints, gates, false)
		end
	end
	gate(course.finish, "Finish", track, gates, true)

	-- The hazard marks are plain yellow (Build.MARK), but in a level at night (its air's clock
	-- before 6 or after 18) plain yellow goes dark against the sky: there they glow.
	for _, p in track:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Build.MARK and p.Color == Build.HAZARD then
			local entry = course.levels[Course.levelAt(course, -p.Position.Z)]
			local clock = entry and entry.level.air.clock
			if clock and (clock < 6 or clock > 18) then
				p.Material = Enum.Material.Neon
			end
		end
	end

	track.Parent = workspace
	print(`[Runner] map built in {math.floor((os.clock() - started) * 1000)} ms, {props} props`)
	return track
end

-- The place's own map if it has one, else this one.
function Map.get(): Instance
	return workspace:FindFirstChild("Track") or Map.build()
end

return Map
