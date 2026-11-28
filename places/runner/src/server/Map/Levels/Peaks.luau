--!strict
-- Level 3's look: snow banks, crevasses under the gaps, pines, snow-capped mountains.

local M = Enum.Material

return {
	floor = { material = M.Snow, color = Color3.fromRGB(236, 242, 248) },
	rails = true,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -110, 110, -16, 4, M.Snow)
			if s.piece.kind == "gap" then
				B.fill(s.d0 - 1, s.y0, s.d1 + 1, s.y1, -110, 110, -50, 14, M.Air)
				B.fill(s.d0 - 1, s.y0, s.d1 + 1, s.y1, -110, 110, -56, -50, M.Glacier)
			end
		end
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		for _ = 1, 16 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local r = rng:NextNumber(24, 50)
			B.ball(side * rng:NextNumber(110 + r * 0.4, 260), rng:NextNumber(-r * 0.6, -r * 0.2), rng:NextNumber(d0, d1), r, M.Snow)
		end
		for _ = 1, 6 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local r = rng:NextNumber(100, 150)
			local x, d = side * rng:NextNumber(320, 420), rng:NextNumber(d0, d1)
			B.ball(x, -r * 0.2, d, r, M.Rock)
			B.ball(x, r * 0.45, d, r * 0.55, M.Snow)
		end
		for _ = 1, 54 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.prop("pine", side * rng:NextNumber(26, 160), rng:NextNumber(d0, d1), rng:NextNumber(0.9, 1.6), ctx.parent, -40)
		end
	end,
}
