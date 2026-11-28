--!strict
-- Level 3's look: a path of packed sandstone between cliffs of red and pale strata, chasms
-- down to the desert floor under the gaps and the bridge, saguaros and red rocks on the rims,
-- banded mesas behind.

local M = Enum.Material

local BANDS = { M.Sandstone, M.Limestone } -- the strata, in turn up the cliffs and mesas

return {
	floor = {
		material = M.Sandstone,
		color = Color3.fromRGB(232, 200, 150),
		line = Color3.fromRGB(190, 146, 98),
		edge = { material = M.Sandstone, color = Color3.fromRGB(170, 104, 66) },
	},
	rails = true,
	scenery = function(ctx: any)
		local B, rng, C = ctx.Build, ctx.rng, ctx.Course
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local function open(s: any): boolean
			return s.piece.kind == "gap" or s.piece.width ~= nil
		end
		local low = math.huge
		for _, s in ctx.spans do
			low = math.min(low, s.y0, s.y1)
		end
		-- The desert floor, well under the fall line of every chasm.
		local floorY = low - 64
		B.fill(d0, floorY, d1, floorY, -400, 400, -6, 0, M.Sand)

		for _, s in ctx.spans do
			-- The land stops 4 studs short of the level's ends (a fill reaches a stud past its
			-- ends, and terrain rounds to its 4-stud voxels), so no cliff stands in the next land.
			local a, b = math.max(s.d0, d0 + 4), math.min(s.d1, d1 - 4)
			local function at(d: number): number
				return s.y0 + (s.y1 - s.y0) * (d - s.d0) / (s.d1 - s.d0)
			end
			local ya, yb = at(a), at(b)
			if not open(s) then
				B.fill(a, ya, b, yb, -18, 18, -16, -3, M.Sandstone)
			end
			-- The cliffs: from the desert floor up to 30 over the path, in bands that step back
			-- a little as they rise.
			local bottom = floorY - math.max(s.y0, s.y1)
			local h, j = -14, 0
			for _, sd in { -1, 1 } do
				local x0, x1 = sd * C.HALF, sd * (C.HALF + 36)
				B.fill(a, ya, b, yb, math.min(x0, x1), math.max(x0, x1), bottom, h, M.Sandstone)
			end
			while h < 30 do
				local h1 = math.min(30, h + 6)
				local inset = math.max(0, h1) * 0.12
				for _, sd in { -1, 1 } do
					local x0, x1 = sd * (C.HALF + inset), sd * (C.HALF + 36)
					B.fill(a, ya, b, yb, math.min(x0, x1), math.max(x0, x1), h, h1, BANDS[j % 2 + 1])
				end
				h, j = h1, j + 1
			end
			-- Broken rims on the cliff tops.
			for _ = 1, math.ceil(s.piece.len / 30) do
				local r = rng:NextNumber(6, 13)
				local d = math.clamp(rng:NextNumber(s.d0, s.d1), d0 + r + 4, d1 - r - 4)
				B.ball(side() * rng:NextNumber(30, 54), (s.y0 + s.y1) / 2 + 30 + rng:NextNumber(-r, 0), d, r, M.Sandstone)
			end
		end

		-- Mesas out on the desert: banded columns over a sandy foot.
		local t = workspace.Terrain
		for _ = 1, 8 do
			local r, h = rng:NextNumber(30, 55), rng:NextNumber(90, 140)
			local x, d = side() * rng:NextNumber(150, 300), rng:NextNumber(d0 + r * 1.4, d1 - r * 1.4)
			t:FillCylinder(CFrame.new(x, floorY + 5, -d), 10, r * 1.4, M.Sand)
			local y, k = floorY, 0
			while y < floorY + h do
				local hh = math.min(9, floorY + h - y)
				t:FillCylinder(CFrame.new(x, y + hh / 2, -d), hh + 0.5, r * (1 - 0.05 * (k % 2)), BANDS[k % 2 + 1])
				y, k = y + hh, k + 1
			end
		end

		-- Last, so nothing fills them back: the chasms, clear from a little over the path to
		-- 60 under it, wider than the track.
		for _, s in ctx.spans do
			if open(s) then
				B.drop(s, -20, 20, -60, 2, M.Air)
			end
		end

		for _ = 1, 20 do
			B.prop("cactus", side() * rng:NextNumber(26, 50), rng:NextNumber(d0 + 8, d1 - 8), rng:NextNumber(0.6, 1), ctx.parent)
		end
		for _ = 1, 10 do
			B.prop("redrock", side() * rng:NextNumber(26, 54), rng:NextNumber(d0 + 8, d1 - 8), rng:NextNumber(0.7, 1.6), ctx.parent)
		end
	end,
}
