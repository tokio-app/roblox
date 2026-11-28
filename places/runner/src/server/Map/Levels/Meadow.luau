--!strict
-- Level 1's look: a dirt path through wide grassland, fenced on both sides, a creek under each
-- gap and under the plank bridge, ponds, grounded hills, trees and bushes, and a horizon of
-- hills and snow-capped mountains.

local M = Enum.Material

local WIDE = 460 -- the land's half width

return {
	floor = {
		material = M.Ground,
		color = Color3.fromRGB(164, 126, 86),
		line = Color3.fromRGB(196, 164, 122),
		edge = { material = M.Cobblestone, color = Color3.fromRGB(150, 146, 136) },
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
		-- The land, drawn a stud over the path (Build.groundY), and behind the start.
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -WIDE, WIDE, -30, -1, M.Grass)
		end
		B.fill(d0 - 320, y(d0), d0, y(d0), -WIDE, WIDE, -30, -1, M.Grass)

		-- Ponds on the two longest flat stretches, one on each side.
		local flats: { any } = {}
		for _, s in ctx.spans do
			if (s.piece.kind or "floor") == "floor" and (s.piece.rise or 0) == 0 and s.piece.len >= 60 and not s.piece.lanes then
				table.insert(flats, s)
			end
		end
		table.sort(flats, function(a: any, b: any)
			return a.piece.len > b.piece.len
		end)
		local ponds = {}
		for i = 1, math.min(2, #flats) do
			local s = flats[i]
			local x = (if i == 1 then -1 else 1) * rng:NextNumber(62, 80)
			table.insert(ponds, { x = x, d = (s.d0 + s.d1) / 2, y = s.y0, r = rng:NextNumber(20, 26) })
		end
		local function nearPond(x: number, d: number, room: number): boolean
			for _, p in ponds do
				if (Vector2.new(x, d) - Vector2.new(p.x, p.d)).Magnitude < p.r + room then
					return true
				end
			end
			return false
		end

		-- Hills on the land, and a horizon of bigger ones and mountains, inside the meadow's stretch
		-- (the next land starts at its end).
		for _ = 1, 22 do
			local r = rng:NextNumber(20, 52)
			local x, d = side() * rng:NextNumber(90 + r * 0.4, 360), rng:NextNumber(d0 - 260, d1 - r)
			if not nearPond(x, d, r * 0.8 + 8) then
				B.mound(x, y(d), d, r, M.Grass)
			end
		end
		for _ = 1, 10 do
			local r = rng:NextNumber(110, 160)
			local d = rng:NextNumber(d0 - 300, d1 - r * 0.6)
			B.mound(side() * rng:NextNumber(430, 560), y(d), d, r, M.Grass)
		end
		for _ = 1, 5 do
			local r = rng:NextNumber(150, 200)
			local d = rng:NextNumber(d0 - 300, d1 - r * 0.5)
			B.mountain(side() * rng:NextNumber(640, 760), y(d) - 30, d, r, M.Rock, M.Snow)
		end

		-- Each creek runs across the whole land: under the gaps and under the bridge.
		for _, s in ctx.spans do
			if s.piece.kind == "gap" or s.piece.width then
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -WIDE, WIDE, -7, 40, M.Air)
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -WIDE, WIDE, -9, -7, M.Mud)
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -WIDE, WIDE, -7, -2.5, M.Water)
				-- Falling in is a fall: the water sends you back (Hazards.luau), before you can swim off.
				-- Its top stays under the bridge's deck and beams.
				local cf, len = B.along(0, s.d0 - 2, s.y0, s.d1 + 2, s.y1)
				local creek = B.part({
					Name = "Creek",
					Size = Vector3.new(WIDE * 2, 6, len),
					CFrame = cf * CFrame.new(0, -5.6, 0),
					Transparency = 1,
					CanCollide = false,
					CanQuery = false,
					Parent = ctx.parent,
				})
				creek:SetAttribute("Hazard", "water")
			end
		end
		local t = workspace.Terrain
		for _, p in ponds do
			t:FillCylinder(CFrame.new(p.x, p.y - 10, -p.d), 4, p.r + 1, M.Mud)
			t:FillCylinder(CFrame.new(p.x, p.y + 5, -p.d), 26, p.r, M.Air)
			t:FillCylinder(CFrame.new(p.x, p.y - 5.25, -p.d), 5.5, p.r, M.Water)
		end

		-- The fences along the path, outside its curbs.
		for _, s in ctx.spans do
			if (s.piece.kind or "floor") == "floor" and not s.piece.lanes then
				for _, x in { -(C.HALF + 3.4), C.HALF + 3.4 } do
					B.fence(x, s, ctx.parent)
				end
			end
		end

		-- Woods: a few groves and trees on their own, bushes near the path, rocks by the ponds.
		local function on(kind: string, x: number, d: number, s: number)
			if math.abs(x) > C.HALF + 6 and not nearPond(x, d, 3) and d < d1 - 10 then
				B.prop(kind, x, d, s, ctx.parent, y(d) - 0.5)
			end
		end
		for _ = 1, 7 do
			local x, d = side() * rng:NextNumber(60, 260), rng:NextNumber(d0 - 160, d1 - 30)
			for _ = 1, 4 do
				on("tree", x + rng:NextNumber(-20, 20), d + rng:NextNumber(-20, 20), rng:NextNumber(0.9, 1.4))
			end
		end
		for _ = 1, 12 do
			on("tree", side() * rng:NextNumber(30, 150), rng:NextNumber(d0 - 100, d1), rng:NextNumber(0.9, 1.3))
		end
		for _ = 1, 26 do
			on("bush", side() * rng:NextNumber(26, 70), rng:NextNumber(d0 - 60, d1), rng:NextNumber(0.7, 1.3))
		end
		for _ = 1, 10 do
			on("rock", side() * rng:NextNumber(26, 120), rng:NextNumber(d0, d1), rng:NextNumber(0.5, 1.2))
		end
		for _, p in ponds do
			for _ = 1, 3 do
				local a = rng:NextNumber(0, 2 * math.pi)
				B.prop("rock", p.x + math.cos(a) * (p.r + 3), p.d + math.sin(a) * (p.r + 3), rng:NextNumber(0.5, 0.9), ctx.parent, p.y)
			end
		end
	end,
}
