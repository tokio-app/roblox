--!strict
-- Level 1's look: grass with low banks, rolling hills, trees and rocks, a creek under each gap.

local M = Enum.Material

return {
	floor = { material = M.Grass, color = Color3.fromRGB(104, 160, 76) },
	rails = true,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -90, 90, -16, 3, M.Grass)
			if s.piece.kind == "gap" then
				-- A creek across the meadow, shallow enough to climb out of.
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -90, 90, -7, 12, M.Air)
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -90, 90, -9, -7, M.Mud)
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -90, 90, -7, -2.5, M.Water)
			end
		end
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		for _ = 1, 26 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local r = rng:NextNumber(18, 42)
			B.ball(side * rng:NextNumber(60 + r * 0.5, 240), rng:NextNumber(-r, -r * 0.45), rng:NextNumber(d0, d1), r, M.Grass)
		end
		for _ = 1, 5 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local r = rng:NextNumber(90, 140)
			B.ball(side * rng:NextNumber(330, 420), -r * 0.35, rng:NextNumber(d0, d1), r, M.Rock)
		end
		for _ = 1, 46 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.prop("tree", side * rng:NextNumber(28, 150), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.4), ctx.parent, -20)
		end
		for _ = 1, 18 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.prop("rock", side * rng:NextNumber(23, 90), rng:NextNumber(d0, d1), rng:NextNumber(0.6, 1.6), ctx.parent, -20)
		end
	end,
}
