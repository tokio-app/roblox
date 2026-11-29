--!strict
-- Level 4's look: a sandy beach with palms, then wooden docks on pilings over the sea, rope
-- along the plank bridges, sandbanks with palms, rocks, and a pirate ship at anchor.

local M = Enum.Material

local WIDE = 460 -- the sea's half width
local SHORE = 40 -- the beach's length, from the level's start

return {
	floor = {
		material = M.WoodPlanks,
		color = Color3.fromRGB(186, 142, 98),
		line = Color3.fromRGB(146, 104, 68),
		edge = { material = M.Wood, color = Color3.fromRGB(106, 74, 48) },
	},
	rails = false,
	scenery = function(ctx: any)
		local B, rng, C = ctx.Build, ctx.rng, ctx.Course
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function y(d: number): number
			return C.surface(ctx.layout, d)
		end
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local base = math.huge
		for _, s in ctx.spans do
			base = math.min(base, s.y0, s.y1)
		end
		local sea = base - 7 -- the water's surface, a stud under the docks' bottoms

		-- The sea on a sandy bottom.
		B.fill(d0, sea, d1, sea, -WIDE, WIDE, -24, -16, M.Sand)
		B.fill(d0, sea, d1, sea, -WIDE, WIDE, -16, -1.5, M.Water)
		-- Falling in drowns you: a gap's fall ends in the water first (Hazards.luau).
		local drown = B.part({
			Name = "Sea",
			Size = Vector3.new(WIDE * 2, 12, d1 - d0 + 4),
			CFrame = CFrame.new(0, sea - 5.5, -(d0 + d1) / 2),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Parent = ctx.parent,
		})
		drown:SetAttribute("Hazard", "water")

		-- The beach, drawn a stud over the path, sloping into the sea before the first gap.
		local by = y(d0)
		B.fill(d0, by, d0 + SHORE, by, -WIDE, WIDE, -20, -1, M.Sand)
		for x = -WIDE, WIDE, 36 do
			B.ball(x, by - 27, d0 + SHORE, 26, M.Sand)
		end

		-- Pilings under the docks' edges, rope along the bridges.
		local li = ctx.spans[1].level
		local wood = Color3.fromRGB(96, 70, 48)
		for _, s in ctx.layout.solids do
			if s.level ~= li or s.kind ~= "floor" then
				continue
			end
			local n = math.max(1, math.floor((s.d1 - s.d0) / 14))
			-- Up into what they hold: a dock's thick slab, or a bridge's thin deck (Build.solid).
			local top = if s.piece.width then 0.9 else 5
			for i = 0, n do
				local d = s.d0 + 1 + (s.d1 - s.d0 - 2) * i / n
				for _, x in if d > d0 + SHORE + 6 then { s.x0 + 0.8, s.x1 - 0.8 } else {} do
					B.decor({
						Name = "Piling",
						Shape = Enum.PartType.Cylinder,
						Size = Vector3.new(23 - top, 1.6, 1.6),
						CFrame = CFrame.new(x, y(d) - (23 + top) / 2, -d) * CFrame.Angles(0, 0, math.rad(90)),
						Material = M.Wood,
						Color = wood,
						Parent = ctx.parent,
					})
				end
			end
			if s.piece.width then
				-- Rope tied between the bridge's own corner posts (Build.solid's), and a post like them
				-- at its middle.
				local mid = (s.d0 + s.d1) / 2
				for _, side in { -1, 1 } do
					local x = (s.x0 + s.x1) / 2 + side * ((s.x1 - s.x0) / 2 - 0.5)
					local cf, len = B.along(x, s.d0 + 0.4, s.y0 + 1.9, s.d1 - 0.4, s.y1 + 1.9)
					B.decor({ Name = "Rope", Size = Vector3.new(0.3, 0.3, len), CFrame = cf, Material = M.Fabric, Color = Color3.fromRGB(214, 194, 150), Parent = ctx.parent })
					B.decor({ Name = "Post", Size = Vector3.new(0.7, 3.6, 0.7), CFrame = CFrame.new(x, y(mid) + 0.4, -mid), Material = M.Wood, Color = Color3.fromRGB(92, 64, 42), Parent = ctx.parent })
				end
			end
		end

		-- The pirate ship at anchor off the left side, its bow along the run.
		local sx, sd = -130, (d0 + d1) / 2
		local hull = Color3.fromRGB(96, 62, 38)
		local function ship(name: string, size: Vector3, x: number, h: number, d: number, color: Color3, material: Enum.Material?, turn: number?)
			B.decor({
				Name = name,
				Size = size,
				CFrame = CFrame.new(sx + x, sea + h, -(sd + d)) * CFrame.Angles(0, turn or 0, 0),
				Material = material or M.WoodPlanks,
				Color = color,
				CastShadow = true,
				Parent = ctx.parent,
			})
		end
		ship("Hull", Vector3.new(18, 10, 60), 0, 2, 0, hull)
		ship("Bow", Vector3.new(12.7, 10, 12.7), 0, 2, 30, hull, nil, math.rad(45))
		ship("Stripe", Vector3.new(18.4, 1.2, 60.4), 0, 6, 0, Color3.fromRGB(150, 40, 32), M.Wood)
		ship("Stern", Vector3.new(18, 7, 14), 0, 10.5, -23, hull)
		for _, m in { { -6, 34 }, { 12, 40 } } do
			ship("Mast", Vector3.new(1.6, m[2], 1.6), 0, 7 + m[2] / 2, m[1], Color3.fromRGB(80, 56, 36), M.Wood)
			ship("Sail", Vector3.new(22, m[2] * 0.4, 0.5), 0, 7 + m[2] * 0.55, m[1] + 0.8, Color3.fromRGB(236, 228, 206), M.Fabric)
		end
		ship("Flag", Vector3.new(0.2, 4, 6), 0, 7 + 40 + 1, 15.5, Color3.fromRGB(24, 24, 28), M.Fabric)

		-- Sandbanks in the sea, most with a palm or two, and rocks.
		for _ = 1, 8 do
			local r = rng:NextNumber(10, 20)
			local x, d = side() * rng:NextNumber(60, 320), rng:NextNumber(d0 + SHORE + 20, d1)
			if math.abs(x - sx) < 40 + r and math.abs(d - sd) < 50 + r then
				continue -- not under the ship
			end
			B.mound(x, sea + 1, d, r, M.Sand)
			for _ = 1, rng:NextInteger(0, 2) do
				B.propAt("palm", x + rng:NextNumber(-r, r) * 0.3, sea + 1 + r * 0.38 - 0.8, d + rng:NextNumber(-r, r) * 0.3, rng:NextNumber(0.9, 1.3), ctx.parent)
			end
		end
		for _ = 1, 10 do
			B.propAt("rock", side() * rng:NextNumber(30, 260), sea - 1.5, rng:NextNumber(d0 + SHORE, d1), rng:NextNumber(1.2, 2.6), ctx.parent)
		end
		-- Palms on the beach.
		for _ = 1, 12 do
			local x = side() * rng:NextNumber(26, 140)
			B.prop("palm", x, rng:NextNumber(d0, d0 + SHORE - 4), rng:NextNumber(0.9, 1.4), ctx.parent, by - 1)
		end
	end,
}
