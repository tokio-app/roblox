--!strict
-- Level 5's look: rock islands hanging under each floor, crystals, clouds, nothing below.

local M = Enum.Material

return {
	floor = { material = M.Grass, color = Color3.fromRGB(122, 178, 92) },
	rails = false,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		for _, s in ctx.spans do
			if (s.piece.kind or "floor") ~= "floor" then
				continue
			end
			local y = (s.y0 + s.y1) / 2
			local half = if s.piece.lanes then 8 else 20
			for d = s.d0 + 6, s.d1 - 4, 10 do
				local r = rng:NextNumber(10, 16)
				B.ball(rng:NextNumber(-half / 2, half / 2), y - r * 0.75 - 2, d, r, M.Rock)
			end
			for _ = 1, math.ceil(s.piece.len / 25) do
				B.ball(rng:NextNumber(-half / 2, half / 2), y - 16 - rng:NextNumber(0, 10), rng:NextNumber(s.d0 + 8, s.d1 - 8), rng:NextNumber(5, 9), M.Rock)
			end
			if rng:NextNumber() < 0.7 then
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				B.propAt("crystal", side * (ctx.Course.HALF + 2), y - 3, (s.d0 + s.d1) / 2, 0.9, ctx.parent)
			end
		end
		for _ = 1, 26 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.propAt("cloud", side * rng:NextNumber(75, 260), rng:NextNumber(-80, 30), rng:NextNumber(d0, d1 + 150), rng:NextNumber(1, 2.4), ctx.parent)
		end
		-- Far islands, for depth.
		for _ = 1, 8 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local x, y, d = side * rng:NextNumber(120, 280), rng:NextNumber(-20, 40), rng:NextNumber(d0, d1 + 150)
			local r = rng:NextNumber(16, 30)
			B.ball(x, y, d, r, M.Rock)
			B.ball(x, y + r * 0.55, d, r * 0.7, M.Grass)
		end
	end,
}
