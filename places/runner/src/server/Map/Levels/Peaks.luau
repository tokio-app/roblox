--!strict
-- Level 3's look: a path of packed snow up a snowy valley, crevasses under the gaps, pine
-- groves, snow-capped mountains on both sides and a range of bigger ones behind.

local M = Enum.Material

local WIDE = 460 -- the valley's half width

return {
	floor = {
		material = M.Snow,
		color = Color3.fromRGB(214, 224, 238),
		line = Color3.fromRGB(150, 176, 212),
		edge = { material = M.Slate, color = Color3.fromRGB(104, 108, 118) },
	},
	rails = true,
	scenery = function(ctx: any)
		local B, rng, C = ctx.Build, ctx.rng, ctx.Course
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function y(d: number): number
			return C.surface(ctx.layout, d)
		end
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		-- The valley floor, drawn a stud over the path.
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -WIDE, WIDE, -30, -1, M.Snow)
		end
		-- Snowy foot, rock shoulders, a snow cap.
		local function mountain(x: number, d: number, r: number)
			B.mountain(x, y(d), d, r, M.Rock, M.Snow)
			B.mound(x, y(d), d, r * 1.1, M.Snow)
		end
		for _ = 1, 16 do
			local r = rng:NextNumber(60, 110)
			mountain(side() * rng:NextNumber(150 + r * 0.5, 320), rng:NextNumber(d0, d1), r)
		end
		for _ = 1, 10 do
			mountain(side() * rng:NextNumber(400, 620), rng:NextNumber(d0 - 100, d1 + 100), rng:NextNumber(150, 240))
		end
		for _, s in ctx.spans do
			if s.piece.kind == "gap" then
				B.fill(s.d0 - 1, s.y0, s.d1 + 1, s.y1, -130, 130, -50, 40, M.Air)
				B.fill(s.d0 - 1, s.y0, s.d1 + 1, s.y1, -130, 130, -56, -50, M.Glacier)
			end
		end
		local function on(kind: string, x: number, d: number, s: number)
			if math.abs(x) > C.HALF + 6 then
				B.prop(kind, x, d, s, ctx.parent, y(d) - 0.5)
			end
		end
		for _ = 1, 9 do
			local x, d = side() * rng:NextNumber(50, 200), rng:NextNumber(d0, d1)
			for _ = 1, 5 do
				on("pine", x + rng:NextNumber(-20, 20), d + rng:NextNumber(-20, 20), rng:NextNumber(0.9, 1.6))
			end
		end
		for _ = 1, 26 do
			on("pine", side() * rng:NextNumber(26, 150), rng:NextNumber(d0, d1), rng:NextNumber(0.9, 1.6))
		end
		for _ = 1, 12 do
			on("rock", side() * rng:NextNumber(26, 140), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.8))
		end
	end,
}
