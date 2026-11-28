--!strict
-- Level 2's look: a mossy stone path through the jungle, deep pits under the gaps and beside
-- the bridges, giant trees hung with vines, broken pillars and walls, and stepped temples
-- behind.

local M = Enum.Material

local WIDE = 420 -- the jungle's half width
local DEEP = 80 -- the pits, under the path
local STONE = Color3.fromRGB(116, 118, 100)

return {
	floor = {
		material = M.Cobblestone,
		color = Color3.fromRGB(128, 130, 114),
		line = Color3.fromRGB(160, 164, 138),
		edge = { material = M.Slate, color = Color3.fromRGB(82, 100, 64) },
	},
	rails = true,
	scenery = function(ctx: any)
		local B, rng, C = ctx.Build, ctx.rng, ctx.Course
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local edge = C.HALF + 1.5 -- a pit's sides
		local function y(d: number): number
			return C.surface(ctx.layout, d)
		end
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		workspace.Terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(70, 122, 50))
		-- The jungle floor, drawn a stud over the path: rock deep around the pits, mud, leaves.
		for _, s in ctx.spans do
			B.fill(s.d0, s.y0, s.d1, s.y1, -70, 70, -DEEP - 10, -30, M.Rock)
			B.fill(s.d0, s.y0, s.d1, s.y1, -WIDE, WIDE, -30, -4, M.Mud)
			B.fill(s.d0, s.y0, s.d1, s.y1, -WIDE, WIDE, -4, -1, M.LeafyGrass)
		end
		-- The pits: under every gap, and beside the causeway and the rope bridges. The causeway
		-- stands on stone pillars; the rope bridges hang over nothing.
		for _, s in ctx.spans do
			local p = s.piece
			if p.kind == "gap" or p.lanes then
				B.fill(s.d0, s.y0, s.d1, s.y1, -edge, edge, -DEEP, 0, M.Air)
			end
			-- Stone pillars under the causeway, narrower than it: a fall off it drops clear.
			if p.lanes and not p.width then
				for _, r in C.ranges(p.lanes) do
					for _, f in { 0.25, 0.75 } do
						local d = s.d0 + (s.d1 - s.d0) * f
						B.decor({
							Name = "Pier",
							Size = Vector3.new(r[2] - r[1] - 6, DEEP, 6),
							CFrame = CFrame.new((r[1] + r[2]) / 2, y(d) - 6 - DEEP / 2, -d),
							Material = M.Cobblestone,
							Color = STONE,
							Parent = ctx.parent,
						})
					end
				end
			end
		end

		-- Ropes along the bridges, posts at their ends.
		local li = ctx.spans[1].level
		for _, s in ctx.layout.solids do
			if s.level == li and s.piece.width then
				for _, x in { s.x0 - 0.3, s.x1 + 0.3 } do
					local cf, len = B.along(x, s.d0, s.y0 + 2.4, s.d1, s.y1 + 2.4)
					B.decor({ Name = "Rope", Size = Vector3.new(0.3, 0.3, len), CFrame = cf, Material = M.Fabric, Color = Color3.fromRGB(196, 170, 120), Parent = ctx.parent })
					for _, d in { s.d0 + 0.5, s.d1 - 0.5 } do
						B.decor({ Name = "Post", Size = Vector3.new(0.6, 3.4, 0.6), CFrame = CFrame.new(x, y(d) + 1.2, -d), Material = M.Wood, Color = Color3.fromRGB(96, 70, 48), Parent = ctx.parent })
					end
				end
			end
		end

		-- A temple gate where the jungle starts.
		local gy = y(d0)
		for _, sx in { -1, 1 } do
			B.decor({ Name = "Gate", Size = Vector3.new(5, 24, 5), CFrame = CFrame.new(sx * (C.HALF + 5), gy + 11, -(d0 + 10)), Material = M.Cobblestone, Color = STONE, CastShadow = true, Parent = ctx.parent })
		end
		B.decor({ Name = "Gate", Size = Vector3.new(C.HALF * 2 + 18, 4, 6), CFrame = CFrame.new(0, gy + 24, -(d0 + 10)), Material = M.Cobblestone, Color = STONE, CastShadow = true, Parent = ctx.parent })

		-- Stepped temples far off, one on each side.
		for _, sx in { -1, 1 } do
			local x, d = sx * rng:NextNumber(230, 300), rng:NextNumber(d0 + 150, d1 - 150)
			local base = y(d) - 4
			for i = 0, 5 do
				local w = 96 - i * 14
				B.decor({
					Name = "Temple",
					Size = Vector3.new(w, 10, w),
					CFrame = CFrame.new(x, base + i * 10 + 5, -d),
					Material = M.Cobblestone,
					Color = STONE:Lerp(Color3.fromRGB(90, 110, 70), (i % 2) * 0.3),
					Parent = ctx.parent,
				})
			end
			B.decor({ Name = "Shrine", Size = Vector3.new(14, 10, 14), CFrame = CFrame.new(x, base + 65, -d), Material = M.Cobblestone, Color = STONE, Parent = ctx.parent })
		end

		-- Hills on the horizon.
		for _ = 1, 10 do
			local d = rng:NextNumber(d0, d1)
			B.mound(side() * rng:NextNumber(360, 520), y(d), d, rng:NextNumber(90, 150), M.LeafyGrass)
		end

		-- Giant trees, bushes, and ruins by the path.
		local function on(kind: string, x: number, d: number, s: number)
			if math.abs(x) > C.HALF + 6 then
				B.prop(kind, x, d, s, ctx.parent, y(d) - 0.5)
			end
		end
		for _ = 1, 18 do
			on("jungletree", side() * rng:NextNumber(32, 150), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.3))
		end
		for _ = 1, 26 do
			on("bush", side() * rng:NextNumber(25, 70), rng:NextNumber(d0, d1), rng:NextNumber(0.8, 1.5))
		end
		for _ = 1, 14 do
			on("pillar", side() * rng:NextNumber(25, 70), rng:NextNumber(d0, d1), rng:NextNumber(0.7, 1.3))
		end
		for _ = 1, 8 do
			on("ruinwall", side() * rng:NextNumber(30, 90), rng:NextNumber(d0 + 10, d1 - 20), rng:NextNumber(0.8, 1.2))
		end
	end,
}
