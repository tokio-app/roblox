--!strict
-- Level 5's look: a path of packed snow up a snowy valley, crevasses under the gaps, the
-- cracking ice and the bridge, snowy pine groves, mountains on both sides and a range of bigger
-- ones behind.

local M = Enum.Material

local WIDE = 460 -- the valley's half width

return {
	floor = {
		material = M.Snow,
		color = Color3.fromRGB(214, 224, 238),
		line = Color3.fromRGB(150, 176, 212),
		edge = { material = M.Slate, color = Color3.fromRGB(104, 108, 118) },
		tile = { material = M.Glacier, color = Color3.fromRGB(184, 220, 244) },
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
		-- Crevasses across the valley wherever the path has no ground: deeper than the fall line.
		for _, s in ctx.spans do
			if s.piece.kind == "gap" or s.piece.kind == "crumble" or s.piece.width then
				B.drop(s, -130, 130, -56, 40, M.Air)
				B.drop(s, -130, 130, -62, -56, M.Glacier)
			end
		end
		-- Mountains: a snowy foot, rock shoulders and snow above.
		local t = workspace.Terrain
		local function mountain(x: number, d: number, r: number)
			B.mountain(x, y(d), d, r, M.Rock, M.Snow)
			t:FillCylinder(CFrame.new(x, y(d) + r * 0.03, -d), r * 0.14, r * 1.02, M.Snow)
		end
		for _ = 1, 14 do
			local r = rng:NextNumber(60, 110)
			mountain(side() * rng:NextNumber(150 + r * 0.5, 320), rng:NextNumber(d0 + r * 0.7, d1 - r * 0.7), r)
		end
		for _ = 1, 8 do
			local r = rng:NextNumber(150, 230)
			mountain(side() * rng:NextNumber(420, 620), rng:NextNumber(math.min(d0 + r * 0.7, (d0 + d1) / 2), math.max(d1 - r * 0.7, (d0 + d1) / 2)), r)
		end
		local function on(kind: string, x: number, d: number, s: number)
			if math.abs(x) > C.HALF + 6 then
				B.prop(kind, x, d, s, ctx.parent, y(d) - 0.5)
			end
		end
		for _ = 1, 6 do
			-- Kept off the level's ends: the next land starts right after.
			local x, d = side() * rng:NextNumber(50, 200), rng:NextNumber(d0 + 45, d1 - 45)
			for _ = 1, 4 do
				on("snowpine", x + rng:NextNumber(-20, 20), d + rng:NextNumber(-20, 20), rng:NextNumber(0.9, 1.6))
			end
		end
		for _ = 1, 14 do
			on("snowpine", side() * rng:NextNumber(26, 150), rng:NextNumber(d0 + 25, d1 - 25), rng:NextNumber(0.9, 1.6))
		end
		for _ = 1, 12 do
			on("rock", side() * rng:NextNumber(26, 140), rng:NextNumber(d0 + 10, d1 - 10), rng:NextNumber(0.8, 1.8))
		end
	end,
}
