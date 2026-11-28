--!strict
-- Level 9's look: stone slabs on grassy islands whose rock narrows away beneath them, crystals,
-- more islands near and far, flat layered clouds around and a sea of clouds far below.

local M = Enum.Material

return {
	floor = {
		material = M.Slate,
		color = Color3.fromRGB(204, 200, 190),
		line = Color3.fromRGB(150, 146, 138),
		edge = { material = M.Grass, color = Color3.fromRGB(112, 178, 86) },
		tile = { material = M.Cobblestone, color = Color3.fromRGB(176, 168, 156) },
	},
	rails = false,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local t = workspace.Terrain
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local base = math.huge
		for _, s in ctx.spans do
			base = math.min(base, s.y0, s.y1)
			if (s.piece.kind or "floor") ~= "floor" or s.piece.width then
				continue
			end
			local y = (s.y0 + s.y1) / 2
			-- Under the one-lane ledge, the island stays under its slab: no ground beside it.
			local half = if s.piece.lanes then 1.5 else 22
			-- Kept 2 studs inside the floor's ends: terrain spills a little, and nothing may stand
			-- under a gap.
			local a, b = s.d0 + 2, s.d1 - 2
			-- The island's grass top, drawn level with the path, and its rock in layers that
			-- narrow away beneath it, all within its own length.
			B.fill(a, s.y0, b, s.y1, -half - 4, half + 4, -8, -2, M.Grass)
			local len, mid = b - a, (a + b) / 2
			for k = 1, 5 do
				local w, l = (half + 3) * (1 - k / 6), len * (1 - k / 7)
				local dx = rng:NextNumber(-2, 2) * k / 5
				B.fill(mid - l / 2, y, mid + l / 2, y, dx - w, dx + w, -8 - k * 6, -8 - (k - 1) * 6 + 1, M.Rock)
			end
			if rng:NextNumber() < 0.7 then
				B.propAt("crystal", side() * (ctx.Course.HALF + 2), y - 3, mid, 0.9, ctx.parent)
			end
		end
		-- Islands around: a flat grass top over rock that narrows to a point, some with a tree.
		for _ = 1, 26 do
			local r = rng:NextNumber(12, 34)
			local x = side() * rng:NextNumber(40 + r, 420)
			local y, d = base + rng:NextNumber(-120, 50), rng:NextNumber(d0, d1)
			t:FillCylinder(CFrame.new(x, y - 3, -d), 5, r * 0.95, M.Grass)
			for k = 1, 4 do
				local h = r * 0.32
				t:FillCylinder(CFrame.new(x, y - 5 - h * (k - 0.5), -d), h + 1, r * (1 - k / 5) + 2, M.Rock)
			end
			if rng:NextNumber() < 0.4 then
				B.propAt("tree", x + rng:NextNumber(-r, r) * 0.4, y - 0.5, d + rng:NextNumber(-r, r) * 0.4, rng:NextNumber(0.9, 1.3), ctx.parent)
			end
		end
		for _ = 1, 22 do
			local s = rng:NextNumber(1, 2.4)
			B.propAt("cloud", side() * rng:NextNumber(60, 380), base + rng:NextNumber(-70, 60), rng:NextNumber(d0 + 20 * s, d1 - 20 * s), s, ctx.parent)
		end
		-- The sea of clouds, far below: a flat deck, and slabs on it in two layers.
		local below = base - 240
		B.decor({
			Name = "CloudSea",
			Size = Vector3.new(1200, 2, d1 - d0),
			CFrame = CFrame.new(0, below, -(d0 + d1) / 2),
			Material = M.SmoothPlastic,
			Color = Color3.fromRGB(226, 232, 248),
			Parent = ctx.parent,
		})
		for i = 1, 28 do
			local size = rng:NextNumber(80, 200)
			local thick = rng:NextNumber(6, 12)
			B.decor({
				Name = "CloudSea",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(thick, size, size),
				CFrame = CFrame.new(rng:NextNumber(-520, 520), below + (if i % 3 == 0 then 9 else 3), -rng:NextNumber(d0 + size * 0.3, d1 - size * 0.3))
					* CFrame.Angles(0, 0, math.pi / 2),
				Material = M.SmoothPlastic,
				Color = if i % 3 == 0 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(242, 245, 255),
				Parent = ctx.parent,
			})
		end
	end,
}
