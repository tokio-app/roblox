--!strict
-- The runner's track: three lanes along -Z, from the start to the finish. Until the real map is
-- built in Studio, a placeholder track is built here when the place has no `Workspace.Track`.
-- A real map keeps the same names: `Track.Start` (a SpawnLocation), `Track.Checkpoints` (parts
-- named 1, 2, 3...) and `Track.Finish`, and the lanes below.

local Track = {}

Track.LANES = { -12, 0, 12 } -- each lane's X
Track.LANE_WIDTH = 12
Track.AHEAD = Vector3.new(0, 0, -1)
local LENGTH = 600
local CHECKPOINTS = { -150, -300, -450 }

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function placeholder(): Model
	local track = Instance.new("Model")
	track.Name = "Track"
	local width = Track.LANE_WIDTH * #Track.LANES

	part({
		Name = "Floor",
		Size = Vector3.new(width, 2, LENGTH + 40),
		CFrame = CFrame.new(0, -1, -LENGTH / 2 + 20),
		Color = Color3.fromRGB(63, 63, 70),
		Material = Enum.Material.Concrete,
		Parent = track,
	})
	for _, side in { -1, 1 } do
		part({
			Name = "Rail",
			Size = Vector3.new(2, 6, LENGTH + 40),
			CFrame = CFrame.new(side * (width / 2 + 1), 3, -LENGTH / 2 + 20),
			Color = Color3.fromRGB(39, 39, 42),
			Parent = track,
		})
	end
	for i = 1, #Track.LANES - 1 do
		part({
			Name = "LaneLine",
			Size = Vector3.new(0.4, 0.1, LENGTH + 40),
			CFrame = CFrame.new(Track.LANES[i] + Track.LANE_WIDTH / 2, 0.05, -LENGTH / 2 + 20),
			Color = Color3.fromRGB(161, 161, 170),
			CanCollide = false,
			Parent = track,
		})
	end

	local start = Instance.new("SpawnLocation")
	start.Name = "Start"
	start.Anchored = true
	start.Size = Vector3.new(width, 1, 8)
	start.CFrame = CFrame.new(0, 0.5, 10)
	start.Color = Color3.fromRGB(34, 197, 94)
	start.Neutral = true
	start.Duration = 0
	start.TopSurface = Enum.SurfaceType.Smooth
	start.Parent = track

	local checkpoints = Instance.new("Folder")
	checkpoints.Name = "Checkpoints"
	checkpoints.Parent = track
	for i, z in CHECKPOINTS do
		part({
			Name = tostring(i),
			Size = Vector3.new(width, 0.2, 4),
			CFrame = CFrame.new(0, 0.1, z),
			Color = Color3.fromRGB(96, 165, 250),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = checkpoints,
		})
	end

	part({
		Name = "Finish",
		Size = Vector3.new(width, 0.2, 6),
		CFrame = CFrame.new(0, 0.1, -LENGTH),
		Color = Color3.fromRGB(244, 63, 94),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = track,
	})
	track.Parent = workspace
	return track
end

function Track.get(): Instance
	return workspace:FindFirstChild("Track") or placeholder()
end

-- The lane (its index) nearest to `x`.
function Track.lane(x: number): number
	local best, distance = 1, math.huge
	for i, laneX in Track.LANES do
		if math.abs(x - laneX) < distance then
			best, distance = i, math.abs(x - laneX)
		end
	end
	return best
end

return Track
