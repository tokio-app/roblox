--!strict
-- Level 2's look: a path of packed sandstone between red cliffs, chasms between them, mesas
-- behind.

local M = Enum.Material

return {
	floor = {
		material = M.Sandstone,
		color = Color3.fromRGB(232, 200, 150),
		line = Color3.fromRGB(190, 146, 98),
		edge = { material = M.Sandstone, color = Color3.fromRGB(170, 104, 66) },
	},
	rails = true,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -18, 18, -16, -3, M.Sandstone)
			B.banks(s, 30, 36, 36, M.Sandstone)
			if s.piece.kind == "gap" or s.piece.width then
				-- The chasm under a gap or the bridge, down to the desert floor.
				B.fill(s.d0, s.y0, s.d1, s.y1, -18.5, 18.5, -60, 0, M.Air)
			end
			-- Broken rims on the cliff tops.
			for _ = 1, math.ceil(s.piece.len / 30) do
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local r = rng:NextNumber(6, 13)
				local d = rng:NextNumber(s.d0, s.d1)
				B.ball(side * rng:NextNumber(30, 54), (s.y0 + s.y1) / 2 + 30 + rng:NextNumber(-r, 0), d, r, M.Sandstone)
			end
		end
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		B.fill(d0, -30, d1, -30, -400, 400, -6, 0, M.Sand)
		for _ = 1, 8 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local cf = CFrame.new(side * rng:NextNumber(140, 300), 10, -rng:NextNumber(d0, d1))
			workspace.Terrain:FillCylinder(cf, rng:NextNumber(60, 110), rng:NextNumber(30, 60), M.Sandstone)
		end
		for _ = 1, 24 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.prop("cactus", side * rng:NextNumber(26, 50), rng:NextNumber(d0, d1), rng:NextNumber(0.6, 1), ctx.parent)
		end
	end,
}
