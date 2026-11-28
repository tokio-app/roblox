--!strict
-- Level 5's look: stone slabs on grassy islands with rock hanging under them, crystals, more
-- islands near and far, clouds around and a sea of clouds far below.

local M = Enum.Material

return {
	floor = {
		material = M.Slate,
		color = Color3.fromRGB(204, 200, 190),
		line = Color3.fromRGB(150, 146, 138),
		edge = { material = M.Grass, color = Color3.fromRGB(112, 178, 86) },
	},
	rails = false,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local base = math.huge
		for _, s in ctx.spans do
			base = math.min(base, s.y0, s.y1)
			if (s.piece.kind or "floor") ~= "floor" then
				continue
			end
			local y = (s.y0 + s.y1) / 2
			local half = if s.piece.lanes then 8 else 22
			-- The island's grass top, drawn level with the path, and its rock underneath.
			B.fill(s.d0, s.y0, s.d1, s.y1, -half - 4, half + 4, -8, -2, M.Grass)
			for d = s.d0 + 6, s.d1 - 4, 10 do
				local r = rng:NextNumber(10, 16)
				B.ball(rng:NextNumber(-half / 2, half / 2), y - r - 4, d, r, M.Rock)
			end
			for _ = 1, math.ceil(s.piece.len / 25) do
				local r = rng:NextNumber(5, 9)
				local x, d = rng:NextNumber(-half / 2, half / 2), rng:NextNumber(s.d0 + 8, s.d1 - 8)
				B.ball(x, y - 20 - rng:NextNumber(0, 10), d, r, M.Rock)
				B.ball(x, y - 30 - rng:NextNumber(0, 8), d, r * 0.5, M.Rock)
			end
			if rng:NextNumber() < 0.7 then
				B.propAt("crystal", side() * (ctx.Course.HALF + 2), y - 3, (s.d0 + s.d1) / 2, 0.9, ctx.parent)
			end
		end
		-- Islands around: a flat grass top over rock that narrows to a point, some with a tree.
		local t = workspace.Terrain
		for _ = 1, 30 do
			local r = rng:NextNumber(12, 34)
			local x = side() * rng:NextNumber(40 + r, 420)
			local y, d = base + rng:NextNumber(-120, 50), rng:NextNumber(d0 - 60, d1 + 250)
			t:FillBall(Vector3.new(x, y - r * 0.9, -d), r, M.Rock)
			t:FillBall(Vector3.new(x, y - r * 1.6, -d), r * 0.45, M.Rock)
			t:FillCylinder(CFrame.new(x, y - 1, -d), 4, r * 0.95, M.Grass)
			if rng:NextNumber() < 0.4 then
				B.propAt("tree", x + rng:NextNumber(-r, r) * 0.4, y + 1, d + rng:NextNumber(-r, r) * 0.4, rng:NextNumber(0.9, 1.3), ctx.parent)
			end
		end
		for _ = 1, 22 do
			B.propAt("cloud", side() * rng:NextNumber(60, 380), base + rng:NextNumber(-70, 60), rng:NextNumber(d0, d1 + 250), rng:NextNumber(1, 2.4), ctx.parent)
		end
		-- The sea of clouds, far below.
		for _ = 1, 40 do
			local size = rng:NextNumber(90, 170)
			B.decor({
				Name = "CloudSea",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * size,
				CFrame = CFrame.new(rng:NextNumber(-520, 520), base - 240 + rng:NextNumber(-12, 12), -rng:NextNumber(d0 - 120, d1 + 320)),
				Material = Enum.Material.SmoothPlastic,
				Color = Color3.fromRGB(246, 248, 255),
				Parent = ctx.parent,
			})
		end
	end,
}
