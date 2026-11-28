--!strict
-- Level 6's look: a pink frosting path over mint ground, chocolate rivers under the gaps and
-- the licorice bridge, gumdrop hills, lollipops, candy canes and gumdrops.

local M = Enum.Material

local WIDE = 440 -- the land's half width
local CHOCOLATE = Color3.fromRGB(110, 60, 28)

return {
	floor = {
		material = M.SmoothPlastic,
		color = Color3.fromRGB(255, 192, 220),
		line = Color3.fromRGB(255, 250, 252),
		edge = { material = M.SmoothPlastic, color = Color3.fromRGB(240, 96, 140) },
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
		local t = workspace.Terrain
		t:SetMaterialColor(M.Concrete, Color3.fromRGB(176, 234, 204)) -- mint; colors are global per material, and no other level fills Concrete
		t:SetMaterialColor(M.Salt, Color3.fromRGB(250, 186, 216)) -- strawberry
		-- The land, drawn a stud over the path.
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -WIDE, WIDE, -30, -1, M.Concrete)
		end

		-- Gumdrop hills near and far.
		for _ = 1, 24 do
			local r = rng:NextNumber(18, 46)
			local d = rng:NextNumber(d0, d1)
			B.mound(side() * rng:NextNumber(70 + r * 0.4, 340), y(d), d, r, if rng:NextNumber() < 0.5 then M.Salt else M.Concrete)
		end
		for _ = 1, 10 do
			local d = rng:NextNumber(d0, d1)
			B.mound(side() * rng:NextNumber(420, 560), y(d), d, rng:NextNumber(110, 170), M.Salt)
		end

		-- A chocolate river across the land under every gap and the licorice bridge. Its bed is
		-- the ground under it; the chocolate drowns you before you reach it (Hazards.luau).
		for _, s in ctx.spans do
			if s.piece.kind == "gap" or s.piece.lanes then
				B.fill(s.d0 - 2, s.y0, s.d1 + 2, s.y1, -WIDE, WIDE, -10, 40, M.Air)
				local cf, len = B.along(0, s.d0 - 2, s.y0, s.d1 + 2, s.y1)
				B.decor({
					Name = "Chocolate",
					Size = Vector3.new(WIDE * 2, 1, len),
					CFrame = cf * CFrame.new(0, -6.5, 0),
					Material = M.SmoothPlastic,
					Color = CHOCOLATE,
					Reflectance = 0.1,
					Parent = ctx.parent,
				})
				local river = B.part({
					Name = "River",
					Size = Vector3.new(WIDE * 2, 6, len),
					CFrame = cf * CFrame.new(0, -8.5, 0),
					Transparency = 1,
					CanCollide = false,
					CanQuery = false,
					Parent = ctx.parent,
				})
				river:SetAttribute("Hazard", "water")
			end
		end

		-- The licorice bridge's black sides.
		local li = ctx.spans[1].level
		for _, s in ctx.layout.solids do
			if s.level == li and s.kind == "floor" and s.piece.lanes then
				for _, x in { s.x0 - 0.4, s.x1 + 0.4 } do
					local cf, len = B.along(x, s.d0, s.y0, s.d1, s.y1)
					B.decor({ Name = "Licorice", Size = Vector3.new(0.8, 1.6, len), CFrame = cf * CFrame.new(0, -0.6, 0), Material = M.SmoothPlastic, Color = Color3.fromRGB(28, 24, 30), Parent = ctx.parent })
				end
			end
		end

		-- Sweets by the path; none over the rivers.
		local function on(kind: string, x: number, d: number, s: number)
			if math.abs(x) > C.HALF + 6 then
				B.prop(kind, x, d, s, ctx.parent, y(d) - 0.5)
			end
		end
		for _ = 1, 22 do
			on("lolly", side() * rng:NextNumber(26, 140), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.5))
		end
		for _ = 1, 14 do
			on("candycane", side() * rng:NextNumber(24, 90), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.3))
		end
		for _ = 1, 20 do
			on("gumdrop", side() * rng:NextNumber(24, 80), rng:NextNumber(d0, d1), rng:NextNumber(0.6, 1.4))
		end
	end,
}
