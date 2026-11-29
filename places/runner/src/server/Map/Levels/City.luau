--!strict
-- Level 8's look: rooftops of dark towers with lit windows, a long drop to the street between
-- them, belts over the conveyors, a girder under the skybridge, neon signs over the track and a
-- skyline on both sides.

local M = Enum.Material

local DROP = 150 -- from the rooftops down to the street
local GLOW = { Color3.fromRGB(255, 214, 140), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 110, 200), Color3.fromRGB(140, 255, 210) }
local TOWER = Color3.fromRGB(34, 36, 48)
local CYAN = Color3.fromRGB(80, 220, 255)

return {
	floor = {
		material = M.Concrete,
		color = Color3.fromRGB(66, 68, 82),
		line = CYAN,
		edge = { material = M.Metal, color = Color3.fromRGB(34, 36, 46) },
	},
	rails = true,
	scenery = function(ctx: any)
		local B, rng, C = ctx.Build, ctx.rng, ctx.Course
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local base = math.huge
		for _, s in ctx.spans do
			base = math.min(base, s.y0, s.y1)
		end
		local street = base - DROP

		-- Lit windows on a tower's face: bands of light `n` deep from `top`, across `w` at the
		-- face's frame `face` (looking out of it).
		local function windows(face: CFrame, w: number, top: number, n: number)
			for k = 1, n do
				B.decor({
					Name = "Windows",
					Size = Vector3.new(w, 1.6, 0.2),
					CFrame = face * CFrame.new(0, top - 4 - k * 10, -0.1),
					Material = Enum.Material.Neon,
					Color = GLOW[(k + math.floor(w)) % #GLOW + 1],
					Parent = ctx.parent,
				})
			end
		end

		-- A tower under each run of full-width rooftop, its top under the curbs.
		local runs: { { number } } = {}
		for _, s in ctx.spans do
			local roof = (s.piece.kind or "floor") == "floor" and not s.piece.lanes
			local last = runs[#runs]
			if roof and last and last[2] == s.d0 then
				last[2] = s.d1
			elseif roof then
				table.insert(runs, { s.d0, s.d1, s.y0 })
			end
		end
		for _, r in runs do
			local a, b, top = r[1], r[2], r[3] - 0.4
			local w, len = (C.HALF + 1.8) * 2, b - a
			B.decor({
				Name = "Tower",
				Size = Vector3.new(w, top - street, len - 0.2), -- behind the rooftop's ends: equal faces flicker
				CFrame = CFrame.new(0, (top + street) / 2, -(a + b) / 2),
				Material = M.Concrete,
				Color = TOWER,
				Parent = ctx.parent,
			})
			local depth = math.min(8, math.floor((top - street) / 10) - 1)
			-- Its front, seen across the drop before it, and both sides.
			windows(CFrame.new(0, 0, -a) * CFrame.Angles(0, math.pi, 0), w - 4, top, depth)
			for _, sx in { -1, 1 } do
				windows(CFrame.new(sx * w / 2, 0, -(a + b) / 2) * CFrame.Angles(0, -sx * math.pi / 2, 0), len - 4, top, depth)
			end
		end

		-- A girder under the skybridge; belts with arrows over the conveyors.
		local li = ctx.spans[1].level
		for _, s in ctx.layout.solids do
			if s.level ~= li or s.kind ~= "floor" then
				continue
			end
			local cx = (s.x0 + s.x1) / 2
			if s.piece.lanes then
				local cf, len = B.along(cx, s.d0, s.y0, s.d1, s.y1)
				B.decor({ Name = "Girder", Size = Vector3.new(s.x1 - s.x0 - 2, 4, len), CFrame = cf * CFrame.new(0, -8, 0), Material = M.Metal, Color = Color3.fromRGB(52, 56, 70), Parent = ctx.parent })
				for _, x in { s.x0 + 0.2, s.x1 - 0.2 } do
					local ecf = B.along(x, s.d0, s.y0, s.d1, s.y1)
					B.decor({ Name = "Glow", Size = Vector3.new(0.3, 0.3, len), CFrame = ecf * CFrame.new(0, -6.2, 0), Material = Enum.Material.Neon, Color = CYAN, Parent = ctx.parent })
				end
			end
			local drift = s.piece.drift
			if drift then
				-- Clear of the lips, under which the course's own stripes sit.
				local cf, len = B.along(cx, s.d0 + 1.5, s.y0, s.d1 - 1.5, s.y1)
				B.decor({ Name = "Belt", Size = Vector3.new(s.x1 - s.x0 - 0.2, 0.3, len), CFrame = cf * CFrame.new(0, 0.09, 0), Material = M.DiamondPlate, Color = Color3.fromRGB(44, 44, 54), Parent = ctx.parent })
				-- Chevrons the way it carries you, their bars meeting square at the tip (the signs' too).
				local dir, k, w, bar = math.sign(drift), math.sqrt(0.5), 0.5, 2.26
				for d = s.d0 + 6, s.d1 - 6, 12 do
					for _, x in C.LANES do
						for _, dz in { -1, 1 } do
							local at = Vector3.new(x, s.y0 + 0.29, -d + dz * k * (bar - w) / 2)
							B.decor({
								Name = "Arrow",
								Size = Vector3.new(w, 0.1, bar),
								CFrame = CFrame.lookAt(at, at + Vector3.new(dir, 0, -dz)),
								Material = Enum.Material.Neon,
								Color = CYAN,
								Parent = ctx.parent,
							})
						end
					end
				end
			end
		end

		-- The street far below.
		B.decor({
			Name = "Street",
			Size = Vector3.new(900, 2, d1 - d0 + 40),
			CFrame = CFrame.new(0, street - 1, -(d0 + d1) / 2),
			Material = M.Asphalt,
			Color = Color3.fromRGB(26, 26, 32),
			Parent = ctx.parent,
		})

		-- The skyline: towers on both sides, some with a sign, each with a red light on top. They
		-- rise from the street as the city goes on, so none stands over the level before it.
		for _ = 1, 28 do
			local w, deep = rng:NextNumber(24, 60), rng:NextNumber(24, 60)
			local sx = side()
			local x = sx * rng:NextNumber(30 + w / 2, 260)
			local d = rng:NextNumber(d0 + 60 + deep / 2, d1 - deep / 2)
			local grown = math.clamp((d - d0) / 420, 0, 1)
			local top = base + rng:NextNumber(-40, 70) * grown - 80 * (1 - grown)
			B.decor({ Name = "Tower", Size = Vector3.new(w, top - street, deep), CFrame = CFrame.new(x, (top + street) / 2, -d), Material = M.Concrete, Color = TOWER, Parent = ctx.parent })
			windows(CFrame.new(x, 0, -(d - deep / 2)) * CFrame.Angles(0, math.pi, 0), w - 4, top, 5)
			windows(CFrame.new(x - sx * w / 2, 0, -d) * CFrame.Angles(0, sx * math.pi / 2, 0), deep - 4, top, 5)
			B.decor({ Name = "Beacon", Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(x, top + 0.6, -d), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 40, 40), Parent = ctx.parent })
			if rng:NextNumber() < 0.45 then
				local color = GLOW[rng:NextInteger(1, #GLOW)]
				local sign = CFrame.new(x, top - 14, -(d - deep / 2) + 0.6)
				B.decor({ Name = "Sign", Size = Vector3.new(w * 0.7, 7, 0.6), CFrame = sign, Material = M.SmoothPlastic, Color = Color3.fromRGB(16, 16, 22), Parent = ctx.parent })
				for _, dy in { -3.1, 3.1 } do
					B.decor({ Name = "SignGlow", Size = Vector3.new(w * 0.7 - 0.2, 0.5, 0.7), CFrame = sign * CFrame.new(0, dy, 0), Material = Enum.Material.Neon, Color = color, Parent = ctx.parent })
				end
				B.decor({ Name = "SignGlow", Size = Vector3.new(w * 0.4, 1.4, 0.7), CFrame = sign, Material = Enum.Material.Neon, Color = color, Parent = ctx.parent })
			end
		end

		-- Signs over the conveyors, an arrow the way they carry you.
		for _, s in ctx.spans do
			local drift = s.piece.drift
			if drift then
				local d = (s.d0 + s.d1) / 2
				local h = s.y0 + 15
				for _, sx in { -1, 1 } do
					B.decor({ Name = "Post", Size = Vector3.new(1.2, 17, 1.2), CFrame = CFrame.new(sx * (C.HALF + 3), s.y0 + 8, -d), Material = M.Metal, Color = Color3.fromRGB(40, 42, 52), Parent = ctx.parent })
				end
				local board = CFrame.new(0, h, -d)
				B.decor({ Name = "Board", Size = Vector3.new(C.HALF * 2 + 6, 5, 0.6), CFrame = board, Material = M.SmoothPlastic, Color = Color3.fromRGB(16, 16, 22), Parent = ctx.parent })
				-- The head's bars meet square at the tip (their outer edges end there) and the shaft
				-- ends inside them, so nothing crosses or sticks out; all of it well inside the board.
				local dir, w, bar, tip, k = math.sign(drift), 0.6, 2.6, 6.5, math.sqrt(0.5)
				for _, dy in { -1, 1 } do
					B.decor({
						Name = "Arrow",
						Size = Vector3.new(bar, w, 0.7),
						CFrame = board * CFrame.new(dir * (tip - k * (w + bar) / 2), dy * k * (bar - w) / 2, 0) * CFrame.Angles(0, 0, -dy * dir * math.pi / 4),
						Material = Enum.Material.Neon,
						Color = CYAN,
						Parent = ctx.parent,
					})
				end
				local shaft = 2 * tip - w -- from the tail to a bar's width short of the tip
				B.decor({ Name = "Arrow", Size = Vector3.new(shaft, w, 0.7), CFrame = board * CFrame.new(dir * (shaft / 2 - tip), 0, 0), Material = Enum.Material.Neon, Color = CYAN, Parent = ctx.parent })
			end
		end
	end,
}
